// Grade papers (D-660): the Exam Hub's way to grade a pile of papers without opening an exam first. One sheet: the
// course (a run belongs to a course: its students, its results) - or, for bubble sheets, students in no course
// (D-672: the correction's own students) - then how the papers were answered:
//
//   Bubble sheets    the bubble run (`deferredBubbleHome`), kill switches `exam.bubble` + `exam.auto_correct`
//   Written papers   the essay run (`openEssayRun`, D-662), kill switch `exam.essay_run`
//
// What is offered is decided in `hub_logic.dart` (`hubGradeKinds`, `hubGradePlaces`); `GradePapersBody` is plain values
// (the layout harness pumps it).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredBubbleHome;
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzDashedBox;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/hub/grade/essay_run_entry.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;

/// A way to grade that starts from no course: a quiet row under the chooser.
typedef GradePapersExtra = ({String id, IconData icon, String label, String line, Future<void> Function(BuildContext context) open});

/// Opens the chooser, then the run picked. [initialCourseId]: the course the hub is filtered to, preselected.
Future<void> openGradePapers(BuildContext context, {required List<NewExamPlace> courses, Map<int, String> orgNames = const {}, int? initialCourseId, List<GradePapersExtra> extras = const []}) async {
  final kinds = hubGradeKinds();
  if (kinds.isEmpty && extras.isEmpty) return;
  final pick = await showAppSheet<Object>(
      context,
      (ctx) => T2Scope(child: AppSheetContent(icon: Icons.document_scanner_outlined, title: t('تصحيح أوراق', 'Grade papers'), children: [
            if (kinds.isNotEmpty)
              GradePapersBody(
              courses: courses,
              orgNames: orgNames,
              kinds: kinds,
              initial: courses.where((p) => p.courseId == initialCourseId).firstOrNull ?? (courses.length == 1 ? courses.first : null),
              onPick: (p, k) => Navigator.pop(ctx, (p, k)),
            ),
            if (kinds.isNotEmpty && extras.isNotEmpty) ...[AppSpace.gapMd, const Divider(), AppSpace.gapXs],
            for (final x in extras)
              AppTile(key: ValueKey('grade.extra.${x.id}'), icon: x.icon, title: x.label, subtitle: x.line.isEmpty ? null : x.line, onTap: () => Navigator.pop(ctx, x)),
          ])));
  if (!context.mounted) return;
  if (pick is GradePapersExtra) return pick.open(context);
  if (pick is! (NewExamPlace, GradeKind)) return;
  final (place, kind) = pick;
  switch (kind) {
    case GradeKind.bubble:
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => deferredBubbleHome(courseId: place.courseId, courseTitle: place.name, orgId: place.orgId)));
    case GradeKind.essay:
      final id = place.courseId;
      if (id != null) await openEssayRun(context, courseId: id, courseTitle: place.name, orgId: place.orgId);
  }
}

IconData gradeKindIcon(GradeKind k) => switch (k) {
      GradeKind.bubble => Icons.adjust_rounded,
      GradeKind.essay => Icons.edit_outlined,
    };

/// Tea2Exams papers: the course, how the papers were answered, the capture box and Start; nothing opens until Start (or
/// the box) is pressed.
class GradePapersBody extends StatefulWidget {
  const GradePapersBody({super.key, required this.courses, required this.kinds, required this.onPick, this.orgNames = const {}, this.initial});
  final List<NewExamPlace> courses;
  final List<GradeKind> kinds;
  final Map<int, String> orgNames;
  final NewExamPlace? initial;
  final void Function(NewExamPlace, GradeKind) onPick;

  @override
  State<GradePapersBody> createState() => _GradePapersBodyState();
}

/// Students in no course (D-672): bubble sheets only, the correction keeps its own students.
NewExamPlace gradeNoCoursePlace() => (courseId: null, orgId: null, name: t('طلاب بلا مقرر', 'Students in no course'));

class _GradePapersBodyState extends State<GradePapersBody> {
  bool get _noCourseOffered => widget.kinds.contains(GradeKind.bubble);

  late NewExamPlace? _course = widget.initial ?? (widget.courses.isEmpty && _noCourseOffered ? gradeNoCoursePlace() : widget.courses.firstOrNull);
  late GradeKind? _kind = widget.kinds.firstOrNull;

  /// Students in no course shade bubble sheets only.
  bool _fits(GradeKind k) => k == GradeKind.bubble || _course?.courseId != null;

  String _label(NewExamPlace p) {
    final org = p.orgId == null ? '' : widget.orgNames[p.orgId] ?? '';
    return org.isEmpty ? p.name : '${p.name} · $org';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (widget.courses.isEmpty && !_noCourseOffered) {
      return AppEmpty(
        icon: Icons.menu_book_outlined,
        title: t('لا مقررات بعد', 'No courses yet'),
        message: t('التصحيح يكون داخل مقرر: طلابه ونتائجه. أنشئ مقررًا أو اطلب أن تُضاف إلى واحد.',
            'Grading happens inside a course: its students and its results. Create a course or ask to be added to one.'),
      );
    }
    final course = _course;
    final kind = _kind != null && _fits(_kind!) ? _kind : widget.kinds.where(_fits).firstOrNull;
    final start = course == null || kind == null ? null : () => widget.onPick(course, kind);
    final places = [...widget.courses, if (_noCourseOffered) gradeNoCoursePlace()];
    final at = course == null ? -1 : places.indexWhere((p) => p.courseId == course.courseId && p.orgId == course.orgId);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppFieldLabel(t('أي مقرر؟', 'Which course?')),
      AppDropdown<int>(
        key: const ValueKey('grade.course'),
        value: at < 0 ? null : at,
        items: [for (var i = 0; i < places.length; i++) DropdownMenuItem<int>(value: i, child: Text(_label(places[i]), overflow: TextOverflow.ellipsis))],
        onChanged: (i) => setState(() => _course = i == null ? null : places[i]),
      ),
      AppSpace.gapMd,
      AppFieldLabel(t('ماذا تصحّح؟', 'What are you grading?')),
      TeaGrid(min: 180, children: [
        for (final k in widget.kinds)
          TeaOption(
            key: ValueKey('grade.kind.${k.name}'),
            icon: gradeKindIcon(k),
            tone: k == GradeKind.bubble ? AppAreaScope.of(context).tone : c.kit.warmTone,
            title: gradeKindLabel(k),
            hint: _fits(k) ? gradeKindHint(k) : t('تحتاج إلى مقرر', 'Needs a course'),
            selected: kind == k,
            onTap: _fits(k) ? () => setState(() => _kind = k) : null,
          ),
      ]),
      AppSpace.gapMd,
      Semantics(
        button: true,
        child: InkWell(
          key: const ValueKey('grade.capture'),
          onTap: start,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          child: WzDashedBox(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.lg),
              child: Column(children: [
                Icon(Icons.photo_camera_outlined, size: AppIconSize.lg, color: c.textDark),
                AppSpace.gapXs,
                Text(t('صوّر الأوراق بهاتفك أو ارفعها', 'Photograph the papers or upload them'),
                    textAlign: TextAlign.center, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpace.xxs),
                Text(t('PDF من الماسح أو صور', 'A PDF from a scanner, or photos'), textAlign: TextAlign.center, style: AppType.meta(context)),
              ]),
            ),
          ),
        ),
      ),
      AppSpace.gapMd,
      TeaNote(
          text: t('يمكنك التوقف في أي وقت، وإكمال التصحيح لاحقاً من صفحة الاختبارات.', 'You can stop at any time and continue the grading later from the Exams page.')),
      AppSpace.gapLg,
      Row(children: [
        Expanded(child: AppButton.primary(key: const ValueKey('grade.start'), label: t('ابدأ التصحيح', 'Start grading'), expand: true, onPressed: start)),
        AppSpace.gapXs,
        AppButton.secondary(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.maybePop(context)),
      ]),
    ]);
  }
}
