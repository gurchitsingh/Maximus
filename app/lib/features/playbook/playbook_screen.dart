// Habits the person tried. Empty until its session fills it (docs/LEADERS_CONTRACT.md).
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';

class PlaybookScreen extends StatelessWidget {
  const PlaybookScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: MxPushedTopBar(title: 'My playbook')),
  );
}
