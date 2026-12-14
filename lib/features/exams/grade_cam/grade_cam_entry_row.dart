// The two Grade Cam entries as one row of glass buttons, for the Exam Hub's hero (the "control room"). Hidden for a
// student, a guest and while the kill switch `exam.grade_cam` is on.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

import '../hub/tea_kit.dart' show TeaGlass;
import 'grade_cam_entry.dart';

class GradeCamEntryRow extends StatelessWidget {
  const GradeCamEntryRow({super.key, required this.role, this.onOpen});

  /// The signed-in account's role (`MyAuthProvider.currentUser?.role`).
  final String? role;

  /// Tests hand their own; the default opens [GradeCamEntryScreen].
  final void Function(BuildContext context, GcEntryMode mode)? onOpen;

  @override
  Widget build(BuildContext context) {
    if (!gradeCamAllowedFor(role)) return const SizedBox.shrink();
    return ParentComponent(
      featureKey: kGradeCamFeatureKey,
      child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final m in GcEntryMode.values)
          TeaGlass(
            key: ValueKey('exam.hub.gradecam.${m.name}'),
            label: gradeCamEntryTitle(m),
            icon: gradeCamEntryIcon(m),
            onTap: () => (onOpen ?? openGradeCam)(context, m),
          ),
      ]),
    );
  }
}
