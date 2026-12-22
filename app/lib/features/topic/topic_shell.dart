// Frame for the screens inside a topic: journey, lesson, quiz, chat. Each has
// its own way back, so there is no bar at the foot; the lesson has the page.
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';

class TopicShell extends StatelessWidget {
  const TopicShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.mx.bg,
    body: SafeArea(child: child),
  );
}
