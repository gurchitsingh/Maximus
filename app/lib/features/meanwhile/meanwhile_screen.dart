// The same year in other places. Empty until its session fills it (docs/LEADERS_CONTRACT.md).
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';

class MeanwhileScreen extends StatelessWidget {
  const MeanwhileScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: MxPushedTopBar(title: 'Meanwhile in the world')),
  );
}
