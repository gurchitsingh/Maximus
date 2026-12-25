// Where a finished picture goes: the phone's share sheet, or the gallery.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

const pictureName = 'maximus-idea.png';

typedef PictureSharer = Future<void> Function(Uint8List png);

final pictureSharerProvider = Provider<PictureSharer>(
  (ref) => (png) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: const [pictureName],
      ),
    );
  },
);

/// MainActivity.kt. Android 10 and later only, where saving your own picture
/// needs no storage permission.
class GallerySaver {
  const GallerySaver();

  static const _channel = MethodChannel('maximus/gallery');

  Future<bool> supported() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('supported') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> save(Uint8List png) async {
    final name = 'maximus-${DateTime.now().millisecondsSinceEpoch}.png';
    try {
      return await _channel.invokeMethod<bool>('save', {
            'bytes': png,
            'name': name,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

final gallerySaverProvider = Provider<GallerySaver>(
  (ref) => const GallerySaver(),
);
