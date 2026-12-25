// "What is on your mind?" Empty until its session fills it (docs/LEADERS_CONTRACT.md).
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';

class LeaderProblemsScreen extends StatelessWidget {
  const LeaderProblemsScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: MxPushedTopBar(title: 'Start from my problem')),
  );
}
