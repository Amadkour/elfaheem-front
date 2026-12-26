// lib/design/assistant_quiet.dart — "no floating assistant here" (QA29 D8).
//
// Wrap a bar of actions pinned to the bottom of a page (a wizard's Back / Next, a form's Save): while one is on screen
// the floating assistant (features/rag/app_assistant.dart) leaves. Pages with a Form or two text fields need nothing:
// the host sees them by itself, and everywhere else it keeps off the controls it finds under it.
library;

import 'package:flutter/widgets.dart';

class AssistantQuiet extends StatelessWidget {
  const AssistantQuiet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
