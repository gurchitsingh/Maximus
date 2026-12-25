// Chat with a leader. Empty until its session fills it (docs/LEADERS_CONTRACT.md).
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';

class LeaderChatScreen extends StatelessWidget {
  const LeaderChatScreen({super.key, required this.leaderId});

  final String leaderId;

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: MxPushedTopBar(title: 'Ask a leader')),
  );
}
