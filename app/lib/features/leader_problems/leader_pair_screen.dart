// Two leaders, one problem. Empty until its session fills it (docs/LEADERS_CONTRACT.md).
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';

class LeaderPairScreen extends StatelessWidget {
  const LeaderPairScreen({super.key, required this.pairId});

  final String pairId;

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: MxPushedTopBar(title: 'Two leaders')),
  );
}
