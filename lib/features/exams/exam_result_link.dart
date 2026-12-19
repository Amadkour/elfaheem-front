// lib/features/exams/exam_result_link.dart
// The «answer key sent» e-mail of a signed-in student (D-2785) links to `/exams/<id>/result` (under `/app/` on the
// web; parser `examResultLinkFromRoute` in utils/web_entry_route.dart). It opens the student's own result, as the
// in-app notice does (module `exam_result`), never the exam itself: `/exams/<id>` starts a sitting. The result is
// pushed over this page, which goes away once the student leaves it; a result that is not out yet says so.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_notice.dart' deferred as exam_notice;

class ExamResultLinkOpener extends StatefulWidget {
  const ExamResultLinkOpener({super.key, required this.examId, this.attemptId});

  final int examId;
  final int? attemptId;

  @override
  State<ExamResultLinkOpener> createState() => _ExamResultLinkOpenerState();
}

class _ExamResultLinkOpenerState extends State<ExamResultLinkOpener> {
  bool _none = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _go());
  }

  Future<void> _go() async {
    if (!await loadDeferredShown('exam_notice', exam_notice.loadLibrary) || !mounted) return;
    final nav = Navigator.of(context);
    final shown = await exam_notice.openStudentResultLink(
      nav,
      widget.examId,
      attemptId: widget.attemptId,
    );
    if (!mounted) return;
    if (shown && nav.canPop()) {
      nav.pop();
      return;
    }
    setState(() => _none = !shown);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: SafeArea(
          child: Center(
            child: !_none
                ? const AppListSkeleton(items: 2)
                : Padding(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: AppEmpty(
                      icon: Icons.hourglass_empty_rounded,
                      title: t('النتيجة للحين ما طلعت', 'The result is not out yet'),
                      message: t(
                        'بتوصلك رسالة أول ما يعلنها معلمك',
                        'You will get a notice when your teacher releases it',
                      ),
                      // opened from an e-mail there is nothing behind this page: a way on to the exams
                      actionLabel: t('اختباراتي', 'My exams'),
                      onAction: () => Navigator.of(context).pushReplacementNamed('/exams'),
                    ),
                  ),
          ),
        ),
      );
}
