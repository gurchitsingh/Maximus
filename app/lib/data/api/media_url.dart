import 'api_client.dart' show apiBaseUrl;

/// The ingest writes dev image URLs with the emulator's name for the host
/// PC, which nothing but the Android emulator can reach. Those are moved to
/// [base], the address this build already reaches the API at (a real phone
/// over USB, the web build). Any other URL is returned unchanged.
String resolveMediaUrl(String url, {String base = apiBaseUrl}) {
  const emulatorMedia = 'http://10.0.2.2:8000/media/';
  if (!url.startsWith(emulatorMedia)) return url;
  final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  return '$root/media/${url.substring(emulatorMedia.length)}';
}
