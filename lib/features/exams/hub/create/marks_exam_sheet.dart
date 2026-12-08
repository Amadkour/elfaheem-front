// "Marks from Excel" (Tea2Exams how): an exam that was held outside the app. The teacher names it and gives its full
// mark; the app makes a closed paper exam of the course with nothing to sit, then opens the ONE totals import
// (hub_degrees_import_sheet.dart). Left without a file, the exam waits on the Exams page with "Import grades".
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_quick.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show TeaNote;

/// The exam made, or null when the teacher closed the sheet.
typedef MarksExam = ({int id, String title});

Future<MarksExam?> openMarksExamSheet(BuildContext context, {required ExamAuthoringApi api, required int courseId, int? orgId, String title = ''}) =>
    showAppSheet<MarksExam>(context, (_) => MarksExamSheet(api: api, courseId: courseId, orgId: orgId, title: title));

class MarksExamSheet extends StatefulWidget {
  const MarksExamSheet({super.key, required this.api, required this.courseId, this.orgId, this.title = ''});
  final ExamAuthoringApi api;
  final int courseId;
  final int? orgId;
  final String title;

  @override
  State<MarksExamSheet> createState() => _MarksExamSheetState();
}

class _MarksExamSheetState extends State<MarksExamSheet> {
  late final _title = TextEditingController(text: widget.title);
  final _mark = TextEditingController(text: '20');
  bool _busy = false;
  String? _error;

  /// Made by an earlier press that failed later: the next press goes on with it instead of making a second exam.
  int? _made;

  @override
  void dispose() {
    _title.dispose();
    _mark.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _title.text.trim(), mark = double.tryParse(_mark.text.trim());
    if (title.isEmpty) return setState(() => _error = quickCodeText('title_required'));
    if (mark == null || mark <= 0) return setState(() => _error = quickCodeText('points_positive'));
    setState(() {
      _busy = true;
      _error = null;
    });
    final made = _made;
    final r = made != null
        ? await closeMarksExam(widget.api, made)
        : await createMarksExam(widget.api, title: title, courseId: widget.courseId, orgId: widget.orgId, fullMark: mark);
    if (!mounted) return;
    if (r.ok) return Navigator.of(context).pop((id: r.examId!, title: title));
    setState(() {
      _busy = false;
      _made = r.ready ? r.examId : null;
      _error = r.error;
    });
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(title: t('درجات من Excel', 'Marks from Excel'), children: [
        AppField(key: const ValueKey('create.marks.title'), controller: _title, label: t('اسم الاختبار', 'Exam name')),
        AppSpace.gapSm,
        AppNumberField(key: const ValueKey('create.marks.full'), controller: _mark, label: t('الدرجة الكاملة', 'Full mark'), min: 1, decimals: 2),
        AppSpace.gapSm,
        TeaNote(
            text: t('تظهر في الخطوة التالية قائمة طلاب المقرر لتنزيلها وكتابة الدرجات فيها، أو ارفع ملفك كما هو.',
                'Next you can download the course\'s student list to fill in, or upload your own file as it is.')),
        if (_error != null) ...[AppSpace.gapSm, AppBanner(icon: Icons.error_outline_rounded, color: context.colors.danger, text: _error!)],
        AppSpace.gapMd,
        AppButton.primary(
            key: const ValueKey('create.marks.go'), label: t('التالي: ملف الدرجات', 'Next: the marks file'), expand: true, busy: _busy, onPressed: _busy ? null : _create),
      ]);
}
