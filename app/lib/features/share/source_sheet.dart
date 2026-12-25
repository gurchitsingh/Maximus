// "Where this comes from": the pages a fact was checked against (picture 16).
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';

typedef SourceLink = ({String name, String url});

/// Opens one page outside the app; false when nothing could. Tests swap it.
@visibleForTesting
Future<bool> Function(Uri url) openSourceLink = (url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

Future<void> showSourceSheet(BuildContext context, List<SourceLink> sources) =>
    showMxBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (_) => _SourceSheet(sources),
    );

bool _isWikipedia(String url) {
  final host = Uri.tryParse(url)?.host ?? '';
  return host == 'wikipedia.org' || host.endsWith('.wikipedia.org');
}

class _SourceSheet extends StatefulWidget {
  const _SourceSheet(this.sources);

  final List<SourceLink> sources;

  @override
  State<_SourceSheet> createState() => _SourceSheetState();
}

class _SourceSheetState extends State<_SourceSheet> {
  bool _failed = false;

  Future<void> _open(String url) async {
    var ok = false;
    try {
      final uri = Uri.parse(url);
      ok = uri.hasScheme && await openSourceLink(uri);
    } catch (_) {
      // Told below.
    }
    if (mounted) setState(() => _failed = !ok);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final sources = widget.sources;
    final body = MxText.bodyL.copyWith(color: c.text);
    // Only claim Wikipedia when every page listed is one.
    final from = sources.every((s) => _isWikipedia(s.url))
        ? 'The history is from Wikipedia, rewritten in our own words.'
        : 'The history is rewritten in our own words from these pages.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Where this comes from',
            style: MxText.emptyTitle.copyWith(color: c.text),
          ),
        ),
        const SizedBox(height: 12),
        if (sources.isEmpty)
          Text('No sources are listed for this yet.', style: body)
        else ...[
          Text(
            '$from Lines marked “Our take” are our advice, not history.',
            style: body,
          ),
          const SizedBox(height: 8),
          for (final s in sources)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _SourceRow(source: s, onTap: () => _open(s.url)),
            ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  'That page would not open.',
                  style: MxText.body.copyWith(color: c.error),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.source, required this.onTap});

  final SourceLink source;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final detail = _isWikipedia(source.url)
        ? 'Wikipedia, CC BY-SA 4.0'
        : Uri.tryParse(source.url)?.host ?? '';
    return MxPressable(
      onPressed: onTap,
      semanticLabel: '${source.name}, $detail, opens in your browser',
      fill: c.surfaceRaised,
      borderRadius: BorderRadius.circular(MxRadius.card),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    source.name,
                    style: MxText.rowTitle.copyWith(color: c.text),
                  ),
                  Text(detail, style: MxText.sub.copyWith(color: c.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            MxIcon(MxIcons.chevronRight, size: 18, color: c.text),
          ],
        ),
      ),
    );
  }
}
