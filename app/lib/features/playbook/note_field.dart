import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';

/// A private note on a habit, saved as it is typed. It stays in the record:
/// never logged, never sent to the chat.
class NoteField extends StatefulWidget {
  const NoteField({
    super.key,
    required this.initial,
    required this.onChanged,
    this.fill,
  });

  final String initial;
  final ValueChanged<String> onChanged;
  final Color? fill;

  static const maxLength = 500;

  @override
  State<NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<NoteField> {
  late final _text = TextEditingController(text: widget.initial);

  final _focus = FocusNode();

  /// A note changed elsewhere (the edit sheet) shows here too.
  @override
  void didUpdateWidget(NoteField old) {
    super.didUpdateWidget(old);
    if (old.initial != widget.initial && !_focus.hasFocus) {
      _text.text = widget.initial;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(MxRadius.option),
      borderSide: BorderSide(color: color, width: 2),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _text,
          focusNode: _focus,
          onChanged: widget.onChanged,
          minLines: 2,
          maxLines: 5,
          inputFormatters: [
            LengthLimitingTextInputFormatter(NoteField.maxLength),
          ],
          textCapitalization: TextCapitalization.sentences,
          style: MxText.body.copyWith(color: c.text),
          decoration: InputDecoration(
            hintText: 'What happened?',
            hintStyle: MxText.body.copyWith(color: c.textMuted),
            filled: true,
            fillColor: widget.fill ?? c.surfaceRaised,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            enabledBorder: border(Colors.transparent),
            focusedBorder: border(c.accentOnLight),
          ),
        ),
        const SizedBox(height: 6),
        // Outside the field, so it is still read once something is typed.
        Text(
          'Only you can see this.',
          style: MxText.caption.copyWith(color: c.textMuted),
        ),
      ],
    );
  }
}
