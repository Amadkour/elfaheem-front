// Grade Cam entry points (D-2341): who sees the two entries, and the screen they open. The screen is a placeholder
// until the controller is wired: it draws the mode's home with nothing in it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'grade_cam_session.dart' show GcMode;
import 'ui/gc_home.dart';

/// The kill switch (and the per-user access key the super admin can set).
const kGradeCamFeatureKey = 'exam.grade_cam';

enum GcEntryMode { entry, review }

/// Everyone who is signed in and is not a student: teacher, admin, super admin, organization admin / staff, parent.
bool gradeCamAllowedFor(String? role) => role != null && role.isNotEmpty && role != 'student';

String gradeCamEntryTitle(GcEntryMode m) => m == GcEntryMode.entry ? t('رصد الدرجات', 'Enter grades') : t('مراجعة الدرجات', 'Review grades');

IconData gradeCamEntryIcon(GcEntryMode m) => m == GcEntryMode.entry ? Icons.edit_note_rounded : Icons.fact_check_outlined;

Future<void> openGradeCam(BuildContext context, GcEntryMode mode) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GradeCamEntryScreen(mode: mode)));

class GradeCamEntryScreen extends StatelessWidget {
  const GradeCamEntryScreen({super.key, required this.mode});
  final GcEntryMode mode;

  @override
  Widget build(BuildContext context) => BasePage(
        key: const ValueKey(kGradeCamFeatureKey),
        appBar: AppHeader(title: gradeCamEntryTitle(mode)),
        child: GcHomeBody(
          mode: mode == GcEntryMode.entry ? GcMode.entry : GcMode.review,
          onStart: () {},
          onResume: (_) {},
          onOpenPast: (_) {},
        ),
      );
}
