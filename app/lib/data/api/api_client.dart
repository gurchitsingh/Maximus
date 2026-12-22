// The /v1 HTTP client (CONTRACTS 3, 8.1): dio, base URL from the build,
// conditional GETs with If-None-Match, error bodies mapped to ApiException.
// It holds no keys: the base URL is the only compiled-in value (11).
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import 'api_error.dart';
import 'auth_tokens.dart';

/// Build-time base URL. Dev default is the host machine as the Android
/// emulator sees it; release builds pass
/// `--dart-define=API_BASE_URL=https://...`.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

/// Throws when a release build's base URL [url], set by the define [name],
/// is not https. Debug and profile builds accept anything.
void requireHttpsInRelease(String name, String url, {required bool isRelease}) {
  if (!isRelease) return;
  final uri = Uri.tryParse(url);
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) return;
  throw StateError(
    '$name must be an https:// URL in a release build, got "$url". '
    'Build with --dart-define=$name=https://...',
  );
}

/// Result of a GET: a body, or "not modified" when the ETag still matches.
sealed class ApiResult {
  const ApiResult();
}

@immutable
class ApiBody extends ApiResult {
  const ApiBody(this.body, this.etag);

  /// Raw JSON text, stored as is in the drift cache.
  final String body;

  /// The response `ETag`, null when the endpoint sends none (feed).
  final String? etag;
}

class ApiNotModified extends ApiResult {
  const ApiNotModified();
}

/// The free server sleeps when idle and takes about a minute to wake: how long
/// a GET keeps trying, and the longest quiet spell it is still awake after.
const wakeBudget = Duration(seconds: 60);
const _wakeRetryDelay = Duration(seconds: 3);
const _awakeFor = Duration(minutes: 14);

class ApiClient {
  /// With [auth], calls that need a bearer get one and a 401 refreshes the
  /// token once and retries once (CONTRACTS 14.5).
  ApiClient({
    Dio? dio,
    String baseUrl = apiBaseUrl,
    AuthTokens? auth,
    DateTime Function()? now,
    Future<void> Function(Duration)? wait,
  }) : _now = now ?? DateTime.now,
       _wait = wait ?? Future<void>.delayed,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: const Duration(seconds: 8),
               receiveTimeout: const Duration(seconds: 20),
             ),
           ) {
    // Bodies stay text so the cache keeps exactly what the server sent;
    // every status reaches us so the 304 and error mapping happen here.
    _dio.options
      ..responseType = ResponseType.plain
      ..validateStatus = ((_) => true)
      ..headers['Accept'] = 'application/json';
    if (auth != null) _dio.interceptors.add(AuthInterceptor(auth, this, _dio));
  }

  final Dio _dio;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;

  /// When the server last answered; null until it has.
  DateTime? _answeredAt;

  bool get _mayBeAsleep {
    final at = _answeredAt;
    return at == null || _now().difference(at) > _awakeFor;
  }

  String get baseUrl => _dio.options.baseUrl;

  /// GET [path]. With [etag], sends `If-None-Match` and returns
  /// [ApiNotModified] on 304. Throws [ApiException] for anything else
  /// that is not a 200.
  Future<ApiResult> get(
    String path, {
    Map<String, String>? query,
    String? etag,
  }) async {
    final r = await _getWaking(path, query, etag);
    final status = r.statusCode ?? 0;
    if (status == 200) return ApiBody(r.data ?? '', r.headers.value('etag'));
    if (status == 304) {
      if (etag == null) {
        throw const ApiException(
          code: ApiException.badResponse,
          status: 304,
          message: '304 without If-None-Match',
        );
      }
      return const ApiNotModified();
    }
    throw ApiException.fromResponse(
      status,
      r.data,
      retryAfterHeader: r.headers.value('retry-after'),
    );
  }

  /// One GET, or several while the server may be waking: timeouts and gateway
  /// errors are retried within [wakeBudget]. Anything else (no network, DNS,
  /// refused) fails at once, so offline stays fast.
  Future<Response<String>> _getWaking(
    String path,
    Map<String, String>? query,
    String? etag,
  ) async {
    final waking = _mayBeAsleep;
    final deadline = _now().add(wakeBudget);
    while (true) {
      // Read before the attempt: is there room for another one after it?
      bool canRetry() =>
          waking && deadline.difference(_now()) > _wakeRetryDelay;
      try {
        final r = await _dio.get<String>(
          path,
          queryParameters: query,
          options: Options(
            headers: {'If-None-Match': ?etag},
            receiveTimeout: waking ? deadline.difference(_now()) : null,
          ),
        );
        if (!_isGatewayError(r)) {
          _answeredAt = _now();
          return r;
        }
        if (!canRetry()) return r;
      } on DioException catch (e) {
        final timedOut =
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout;
        if (!timedOut || !canRetry()) throw ApiException.fromDio(e);
      }
      await _wait(_wakeRetryDelay);
    }
  }

  /// A 502, 503 or 504 from the host's proxy. The API's own 503s carry the
  /// contract's `error` object and are real answers.
  static bool _isGatewayError(Response<String> r) {
    if (!const {502, 503, 504}.contains(r.statusCode)) return false;
    try {
      final json = jsonDecode(r.data ?? '');
      return json is! Map || json['error'] is! Map;
    } on FormatException {
      return true;
    }
  }

  /// A JSON call (auth, /v1/me). Returns the decoded object, or null for an
  /// empty body (202, 204). Throws [ApiException] for anything not 2xx.
  Future<Map<String, dynamic>?> send(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    final Response<String> r;
    try {
      r = await _dio.request<String>(
        path,
        data: body == null ? null : jsonEncode(body),
        options: Options(
          method: method,
          // Never repeated (a refresh token works once), only waited for.
          receiveTimeout: _mayBeAsleep ? wakeBudget : null,
          contentType: body == null ? null : Headers.jsonContentType,
        ),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
    if (!_isGatewayError(r)) _answeredAt = _now();
    final status = r.statusCode ?? 0;
    if (status < 200 || status > 299) {
      throw ApiException.fromResponse(
        status,
        r.data,
        retryAfterHeader: r.headers.value('retry-after'),
      );
    }
    final text = r.data ?? '';
    if (text.trim().isEmpty) return null;
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw ApiException(code: ApiException.badResponse, status: status);
    }
    if (json is! Map<String, dynamic>) {
      throw ApiException(code: ApiException.badResponse, status: status);
    }
    return json;
  }
}
