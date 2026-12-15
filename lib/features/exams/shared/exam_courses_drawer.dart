// The «الدورات» drawer of an existing exam (SHARED_EXAM_PLAN §4): the picker in a drawer, saved through
// `PUT /exams/{id}/courses`. A 409 `shared_course_has_attempts` asks once, then retries with `confirm_unlink`.
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show authoringError;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, ExamEngineApi, engineCall;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart';

typedef ExamCoursesSaver = Future<EngineResult> Function(int examId, Map<String, dynamic> body);

Future<EngineResult> _defaultSaver(int examId, Map<String, dynamic> body) =>
    engineCall(() => ApiClient().put('${ExamEngineApi.base}/exams/$examId/courses', body: body));

/// The courses [exam] could also be on: the courses of its own space ([names] / [orgs] are the hub's lists), home first.
List<SharedCourse> sharedCandidatesFor(AllExam exam, Map<int, String> names, Map<int, int?> orgs) {
  final home = exam.courseId;
  if (home == null) return const [];
  final out = <SharedCourse>[
    for (final e in names.entries)
      if (e.key == home || (orgs.containsKey(e.key) ? orgs[e.key] : exam.orgId) == exam.orgId)
        SharedCourse(id: e.key, title: e.value, home: e.key == home),
  ];
  if (!out.any((c) => c.id == home)) out.insert(0, SharedCourse(id: home, title: t('مقرر #$home', 'Course #$home'), home: true));
  return out;
}

/// Whether the hub row offers «الدورات»: the switch is on, an online non-entry exam of a course, managed by this person,
/// with another course to add or links to take off.
bool examCoursesMenuOn(AllExam e, int candidates) =>
    examSharedCoursesOn() && e.courseId != null && e.type == AllExamType.online && !e.isEntry && e.canManage && e.status != 'archived' && (candidates >= 2 || e.shared);

/// Opens the drawer; [onSaved] after a successful save (the hub reads its list again).
Future<void> openExamCoursesDrawer(
  BuildContext context, {
  required AllExam exam,
  required List<SharedCourse> candidates,
  required Future<void> Function() onSaved,
  ExamCoursesSaver? saver,
}) {
  if (!examSharedCoursesAllowed()) return Future.value();
  return showAppDrawer<void>(
    context,
    title: t('الدورات', 'Courses'),
    icon: Icons.hub_outlined,
    builder: (ctx) => ExamCoursesEditor(exam: exam, candidates: candidates, saver: saver ?? _defaultSaver, onSaved: () async {
      Navigator.of(ctx).pop();
      await onSaved();
    }),
  );
}

class ExamCoursesEditor extends StatefulWidget {
  const ExamCoursesEditor({super.key, required this.exam, required this.candidates, required this.saver, required this.onSaved});
  final AllExam exam;
  final List<SharedCourse> candidates;
  final ExamCoursesSaver saver;
  final Future<void> Function() onSaved;

  @override
  State<ExamCoursesEditor> createState() => _ExamCoursesEditorState();
}

class _ExamCoursesEditorState extends State<ExamCoursesEditor> {
  late Set<int> _ids = {...widget.exam.courseIds, ?widget.exam.courseId};
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    final home = widget.exam.courseId!;
    setState(() {
      _busy = true;
      _error = null;
    });
    var r = await widget.saver(widget.exam.id, sharedCoursesBody(homeId: home, extraIds: _ids.where((x) => x != home)));
    if (!r.ok && r.code == 'shared_course_has_attempts' && mounted) {
      final go = await appConfirm(context, message: t('إزالة الدورة من الاختبار؟ تبقى نتائج طلابها محفوظة.', 'Remove the course from the exam? Its students\' results are kept.'), danger: true);
      if (!go) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      r = await widget.saver(widget.exam.id, sharedCoursesBody(homeId: home, extraIds: _ids.where((x) => x != home), confirmUnlink: true));
    }
    if (!mounted) return;
    if (r.ok) {
      await widget.onSaved();
      return;
    }
    setState(() {
      _busy = false;
      _error = examSharedCodeText(r.code) ?? authoringError(r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(t('يؤدي الطالب الاختبار مرة واحدة، وتُحتسب نتيجته في كل دورة مسجَّل فيها.', 'A student takes the exam once; the result counts in every course they are enrolled in.'), style: AppType.meta(context)),
      const SizedBox(height: AppSpace.sm),
      SharedCoursesPicker(courses: widget.candidates, homeId: widget.exam.courseId!, selected: _ids, onChanged: (v) => setState(() => _ids = v)),
      if (_error != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(_error!, key: const ValueKey('shx.error'), style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      const SizedBox(height: AppSpace.sm),
      AppButton.primary(key: const ValueKey('shx.save'), label: t('حفظ', 'Save'), expand: true, busy: _busy, onPressed: _busy ? null : _save),
    ]);
  }
}
