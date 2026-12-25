// "Share this idea" (picture 21): the picture, then the phone's share sheet.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../ideas/ideas.dart';
import 'idea_picture.dart';
import 'picture_out.dart';

Future<void> showShareIdeaSheet(BuildContext context, Idea idea) =>
    showMxBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (_) => _ShareSheet(idea),
    );

class _ShareSheet extends ConsumerStatefulWidget {
  const _ShareSheet(this.idea);

  final Idea idea;

  @override
  ConsumerState<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends ConsumerState<_ShareSheet> {
  final _picture = GlobalKey();
  bool _canSave = false;
  bool _busy = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    ref.read(gallerySaverProvider).supported().then((yes) {
      if (mounted && yes) setState(() => _canSave = true);
    });
  }

  Future<void> _draw(Future<String?> Function(Uint8List png) use) async {
    setState(() {
      _busy = true;
      _note = null;
    });
    String? note;
    try {
      // The poster has to be on the picture before it is taken.
      await precacheImage(
        ideaPosterImage(widget.idea),
        context,
        onError: (_, _) {},
      );
      await WidgetsBinding.instance.endOfFrame;
      note = await use(await renderIdeaPicture(_picture));
    } catch (_) {
      note = 'That did not work. Try again.';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _note = note;
      });
    }
  }

  void _share() => _draw((png) async {
    await ref.read(pictureSharerProvider)(png);
    return null;
  });

  void _save() => _draw(
    (png) async => await ref.read(gallerySaverProvider).save(png)
        ? 'Saved to your gallery.'
        : 'That did not save. Try again.',
  );

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Semantics(
      label: 'Share this idea',
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Semantics(
              image: true,
              label: 'Picture of the idea: ${widget.idea.text}',
              excludeSemantics: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: MxElevation.l2,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  // Square corners in the file; rounded only here.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RepaintBoundary(
                      key: _picture,
                      child: IdeaPicture(idea: widget.idea),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),
          PrimaryButton(
            label: 'Share picture',
            onPressed: _busy ? null : _share,
          ),
          if (_canSave)
            MxTextButton(
              label: 'Save to gallery',
              style: MxTextButtonStyle.plain,
              onPressed: _busy ? null : _save,
            ),
          if (_note case final n?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  n,
                  textAlign: TextAlign.center,
                  style: MxText.body.copyWith(color: c.textMuted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
