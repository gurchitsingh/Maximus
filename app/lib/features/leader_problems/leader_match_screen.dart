// Leaders who faced the problem. Empty until its session fills it (docs/LEADERS_CONTRACT.md).
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';

class LeaderMatchScreen extends StatelessWidget {
  const LeaderMatchScreen({super.key, required this.problemId});

  final String problemId;

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: MxPushedTopBar(title: 'Start from my problem')),
  );
}
