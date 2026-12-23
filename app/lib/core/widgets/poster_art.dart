// Bundled poster paintings (CONTRACTS 21). Every topic in
// assets/posters/manifest.json has two pictures: `<id>.day.webp` for the light
// themes and `<id>.evening.webp` for dark. A title with no poster, or whose
// file is missing, draws a flat tile from its own colours.
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

/// App-side crops of the 200 x 300 artboard (DESIGN_SPEC 8.1).
enum PosterCrop {
  poster(0, 0, 200, 300),
  banner(0, 50, 200, 100, lead: 0.5),
  hero(0, 50, 200, 150, lead: 0.42),
  square(20, 40, 160, 160);

  const PosterCrop(this.x, this.y, this.width, this.height, {this.lead});
  final double x;
  final double y;
  final double width;
  final double height;

  /// Set on wide crops, which move with the subject: how far down the window
  /// the subject's centre sits (0 top, 1 bottom).
  final double? lead;

  double get aspectRatio => width / height;

  /// Artboard y of each bundled poster's most recognisable part.
  static const focusY = <String, double>{
    'american-civil-war': 160,
    'american-revolution': 150,
    'ancient-egypt': 155,
    'ancient-greece': 150,
    'ancient-india': 155,
    'black-death': 160,
    'british-empire': 150,
    'cold-war': 160,
    'french-revolution': 145,
    'great-depression': 135,
    'green-revolution': 150,
    'indian-independence': 150,
    'industrial-revolution': 140,
    'maratha-empire': 145,
    'mongol-empire': 140,
    'napoleon': 155,
    'ottoman-empire': 145,
    'rajput-history': 140,
    'renaissance': 145,
    'roman-history': 150,
    'russian-revolution': 160,
    'sikh-history': 145,
    'space-history': 120,
    'vikings': 160,
    'ww1': 160,
    'ww2': 170,
  };

  /// The part of the artboard this crop shows for [titleId].
  Rect windowFor(String titleId) {
    final focus = focusY[titleId];
    final at = lead;
    final top = focus == null || at == null
        ? y
        : (focus - at * height).clamp(0.0, 300 - height);
    return Rect.fromLTWH(x, top, width, height);
  }
}

@immutable
class PosterEntry {
  const PosterEntry({
    required this.bg,
    required this.tint,
    this.lettering,
    this.lines = const [],
  });

  final Color bg;
  final Color tint;
  final String? lettering;
  final List<String> lines;
}

Color _hex(String s) =>
    Color(0xFF000000 | int.parse(s.replaceFirst('#', ''), radix: 16));

/// Parsed `assets/posters/manifest.json`.
class PosterManifest {
  PosterManifest(this.entries);

  final Map<String, PosterEntry> entries;

  PosterEntry? operator [](String titleId) => entries[titleId];

  static const assetPath = 'assets/posters/manifest.json';

  factory PosterManifest.parse(String json) {
    final raw = jsonDecode(json) as Map<String, dynamic>;
    return PosterManifest({
      for (final e in raw.entries)
        e.key: () {
          final m = e.value as Map<String, dynamic>;
          return PosterEntry(
            bg: _hex(m['bg'] as String),
            tint: _hex(m['tint'] as String),
            lettering: m['lettering'] as String?,
            lines: [
              for (final l in (m['lines'] as List<dynamic>? ?? const []))
                l as String,
            ],
          );
        }(),
    });
  }

  static final Map<AssetBundle, Future<PosterManifest>> _cache = {};

  static Future<PosterManifest> load(AssetBundle bundle) => _cache.putIfAbsent(
    bundle,
    () => bundle.loadString(assetPath).then(PosterManifest.parse),
  );
}

class BundledPosterArt extends StatelessWidget {
  const BundledPosterArt({
    super.key,
    required this.titleId,
    this.crop = PosterCrop.poster,
    this.brightness,
    this.fallbackBg,
    this.fallbackTint,
    this.manifest,
  });

  final String titleId;
  final PosterCrop crop;

  /// Defaults to the ambient theme: light shows day, dark shows evening.
  final Brightness? brightness;

  /// Used when the title has no manifest entry.
  final Color? fallbackBg;
  final Color? fallbackTint;

  /// Preloaded manifest; when null it is read from the ambient asset bundle.
  final PosterManifest? manifest;

  @override
  Widget build(BuildContext context) {
    final m = manifest;
    if (m != null) return _build(context, m);
    return FutureBuilder<PosterManifest>(
      future: PosterManifest.load(DefaultAssetBundle.of(context)),
      builder: (context, snap) {
        final loaded = snap.data;
        if (loaded == null) return _tile(context, null);
        return _build(context, loaded);
      },
    );
  }

  Widget _build(BuildContext context, PosterManifest m) {
    final entry = m[titleId];
    if (entry == null) return _tile(context, null);
    final dark =
        (brightness ?? Theme.of(context).brightness) == Brightness.dark;
    final asset = 'assets/posters/$titleId.${dark ? 'evening' : 'day'}.webp';
    return AspectRatio(
      aspectRatio: crop.aspectRatio,
      child: LayoutBuilder(
        builder: (context, c) {
          final window = crop.windowFor(titleId);
          final scale = c.maxWidth / window.width;
          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: -window.left * scale,
                  top: -window.top * scale,
                  width: 200 * scale,
                  height: 300 * scale,
                  child: Image.asset(
                    asset,
                    fit: BoxFit.fill,
                    excludeFromSemantics: true,
                    gaplessPlayback: true,
                    frameBuilder: (_, child, frame, sync) =>
                        sync || frame != null ? child : _fill(entry.bg),
                    errorBuilder: (context, _, _) => _tileBody(entry),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, PosterEntry? entry) {
    return AspectRatio(aspectRatio: crop.aspectRatio, child: _tileBody(entry));
  }

  Widget _fill(Color c) => ColoredBox(color: c);

  Widget _tileBody(PosterEntry? entry) {
    final bg = entry?.bg ?? fallbackBg ?? const Color(0xFF2A2A33);
    final tint = entry?.tint ?? fallbackTint ?? const Color(0xFF8A8AA0);
    return DecoratedBox(
      key: const ValueKey('poster-fallback'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.alphaBlend(tint.withValues(alpha: .35), bg), bg],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}
