// One chapter, card by card. Empty until its session fills it
// (docs/LEADERS_CONTRACT.md).
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';

class ChapterScreen extends StatelessWidget {
  const ChapterScreen({
    super.key,
    required this.leaderId,
    required this.chapterId,
  });

  final String leaderId;
  final String chapterId;

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: MxPushedTopBar(title: 'Chapter')),
  );
}
