// lib/features/exams/proctor/proctor_link.dart
// The teacher's link to a locked attempt (D-2494): the lock e-mail holds
// `/exams/<exam>/attempts/<attempt>/proctor?student=<id>` (under `/app/` on the web). It opens the exam's
// proctoring list with that attempt's report on top, where «فتح الاختبار له» lets the student back in; Back lands
// on the list. The server checks the teacher's rights on every call, the link carries no secret.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_page.dart' show WsProctorPage, showProctorAttempt;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;

/// What a proctoring link names.
class ProctorLink {
  const ProctorLink({required this.examId, required this.attemptId, this.studentId});
  final int examId, attemptId;
  final int? studentId;
}

/// `/exams/7/attempts/9/proctor?student=21` (or `/app/exams/…`) → its ids; anything else → null.
ProctorLink? proctorLinkFromRoute(String? name) {
  if (name == null || name.isEmpty) return null;
  final uri = Uri.tryParse(name);
  if (uri == null) return null;
  var seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (seg.length == 6 && seg[0] == 'app') seg = seg.sublist(1);
  if (seg.length != 5 || seg[0] != 'exams' || seg[2] != 'attempts' || seg[4] != 'proctor') return null;
  final exam = int.tryParse(seg[1]), attempt = int.tryParse(seg[3]);
  if (exam == null || attempt == null || exam <= 0 || attempt <= 0) return null;
  final student = int.tryParse(uri.queryParameters['student'] ?? '');
  return ProctorLink(examId: exam, attemptId: attempt, studentId: student);
}

/// The page a proctoring link opens: the exam's list, the attempt's report pushed over it once.
class ProctorLinkOpener extends StatefulWidget {
  const ProctorLinkOpener({super.key, required this.link});
  final ProctorLink link;

  @override
  State<ProctorLinkOpener> createState() => _ProctorLinkOpenerState();
}

class _ProctorLinkOpenerState extends State<ProctorLinkOpener> {
  final bool _off = AppConfig.disableList.contains('exam.proctor.report');

  @override
  void initState() {
    super.initState();
    if (!_off) WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  Future<void> _report() async {
    final l = widget.link;
    final names = <int, String>{};
    final sid = l.studentId;
    if (sid != null) await loadExamStudentNames(l.examId, {sid}, names);
    if (!mounted) return;
    final name = names[sid] ?? t('الطالب', 'The student');
    if (examWorkspaceOn()) return showProctorAttempt(context, attemptId: l.attemptId, name: name);
    await Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/exam-proctoring-report'),
        builder: (_) => ProctorReportScreen(attemptId: l.attemptId, studentName: name)));
  }

  @override
  Widget build(BuildContext context) {
    if (_off) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: AppEmpty(
              icon: Icons.shield_outlined,
              title: t('تقرير المراقبة غير متاح الآن', 'The proctoring report is not available now'),
            ),
          ),
        ),
      );
    }
    if (examWorkspaceOn()) return WsProctorPage(examId: widget.link.examId);
    return ProctorAttemptsScreen(examId: widget.link.examId, examTitle: t('تقرير المراقبة', 'Proctoring report'));
  }
}
