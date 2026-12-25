// "Where this comes from": the pages a fact was checked against.
import 'package:material_ui/material_ui.dart';

typedef SourceLink = ({String name, String url});

/// Opens the sheet. Empty until the share and reminder session fills it.
Future<void> showSourceSheet(
  BuildContext context,
  List<SourceLink> sources,
) async {}
