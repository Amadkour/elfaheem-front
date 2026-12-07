// lib/features/courses/teacher/course_panel.dart — a course card's panel on My courses (Tea1Courses panel): the cover
// band, four figures, the attendance of the last sessions, the first enrolled students, "about the course", and
// Previous / Next, Edit, Open course at the foot. A side panel on a wide window, a sheet on a phone.
//
//   showTeacherCoursePanel   loads the course's summary and its first students (EntitiesApi, cached)
//   TeacherCoursePanel       plain values (test/ui/t1_courses_layout_test.dart)
//
// The full record (every figure, withdrawals, content, grades, reviews) stays one tap away: "All" of the students and
// "Full statistics" open the shared entity panel on the page under it.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart' show entityErrorText;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/home/teacher/classroom/teacher_space_page.dart' show TeacherProgressBar;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;

/// What the panel was left for.
enum TeacherCoursePanelExit { open, edit, details, student }

typedef TeacherCoursePanelResult = ({TeacherCoursePanelExit exit, TeacherCourse course, EntityRef? student});

/// One enrolled student's line.
typedef PanelStudent = ({EntityRef ref, double? progress, DateTime? lastAt});

/// The panel over [courses], opened on [index]; null when it was closed.
Future<TeacherCoursePanelResult?> showTeacherCoursePanel(
  BuildContext context, {
  required List<TeacherCourse> courses,
  required int index,
  required String Function(TeacherCourse c) price,
  bool canEdit = true,
}) =>
    showAppSheet<TeacherCoursePanelResult>(
      context,
      (_) => T2Scope(child: _PanelHost(courses: courses, index: index, price: price, canEdit: canEdit)),
      mode: AppSheetMode.side,
      width: TeacherCoursePanel.width,
    );

class _PanelHost extends StatefulWidget {
  const _PanelHost({required this.courses, required this.index, required this.price, required this.canEdit});
  final List<TeacherCourse> courses;
  final int index;
  final String Function(TeacherCourse c) price;
  final bool canEdit;

  @override
  State<_PanelHost> createState() => _PanelHostState();
}

class _PanelHostState extends State<_PanelHost> {
  late int _i = widget.index;
  EntitySummary? _summary;
  List<PanelStudent>? _students;
  int _total = 0;
  Object? _error;

  TeacherCourse get _c => widget.courses[_i];
  EntityRef get _ref => EntityRef(EntityKind.course, _c.id, label: _c.titleAr, labelEn: _c.titleEn, imageUrl: _c.imageUrl);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = _c.id;
    setState(() {
      _summary = null;
      _students = null;
      _error = null;
    });
    try {
      final (s, p) = await (
        EntitiesApi.instance.summary(_ref),
        EntitiesApi.instance.page(_ref, 'students', query: const EntityListQuery(size: 4)),
      ).wait;
      if (!mounted || _c.id != id) return;
      setState(() {
        _summary = s;
        _total = p.total;
        _students = [for (final r in p.items.whereType<EnrollmentRow>()) (ref: r.subject, progress: r.enrollment.progress, lastAt: r.enrollment.lastActivityAt)];
      });
    } on ParallelWaitError catch (e) {
      if (mounted && _c.id == id) setState(() => _error = (e.errors as (AsyncError?, AsyncError?)).$1?.error ?? (e.errors as (AsyncError?, AsyncError?)).$2?.error ?? e);
    } catch (e) {
      if (mounted && _c.id == id) setState(() => _error = e);
    }
  }

  void _go(int i) {
    _i = i;
    _load();
  }

  void _leave(TeacherCoursePanelExit exit, [EntityRef? student]) => Navigator.of(context).pop((exit: exit, course: _c, student: student));

  @override
  Widget build(BuildContext context) => TeacherCoursePanel(
        course: _c,
        price: widget.price(_c),
        summary: _summary,
        students: _students,
        studentsTotal: _total,
        error: _error == null ? null : entityErrorText(_error),
        onRetry: _load,
        onPrev: _i > 0 ? () => _go(_i - 1) : null,
        onNext: _i < widget.courses.length - 1 ? () => _go(_i + 1) : null,
        onEdit: widget.canEdit ? () => _leave(TeacherCoursePanelExit.edit) : null,
        onOpen: () => _leave(TeacherCoursePanelExit.open),
        onDetails: () => _leave(TeacherCoursePanelExit.details),
        onStudent: (s) => _leave(TeacherCoursePanelExit.student, s),
        onClose: () => Navigator.of(context).pop(),
      );
}

class TeacherCoursePanel extends StatelessWidget {
  const TeacherCoursePanel({
    super.key,
    required this.course,
    required this.price,
    required this.onOpen,
    required this.onDetails,
    required this.onStudent,
    required this.onClose,
    this.summary,
    this.students,
    this.studentsTotal = 0,
    this.error,
    this.onRetry,
    this.onPrev,
    this.onNext,
    this.onEdit,
  });

  final TeacherCourse course;
  final String price;

  /// null while it loads: the card's own figures show meanwhile.
  final EntitySummary? summary;
  final List<PanelStudent>? students;
  final int studentsTotal;
  final String? error;
  final VoidCallback? onRetry, onPrev, onNext, onEdit;
  final VoidCallback onOpen, onDetails, onClose;
  final ValueChanged<EntityRef> onStudent;

  static const double width = 560;

  String get _title => (AppConfig.lang == 'ar' ? course.titleAr ?? course.titleEn : course.titleEn ?? course.titleAr) ?? '';

  List<TeaStat> _figures() {
    final s = summary;
    final rating = s?.stat('rating_avg') ?? course.rateSummary?.average;
    final votes = s?.stat('rating_count')?.toInt();
    final money = s?.revenue.firstOrNull;
    return [
      (value: appNumber(s?.stat('enrolled') ?? course.studentsCount), label: t('طلاب', 'Students')),
      (value: appNumber(s?.stat('sessions') ?? course.sessionsCount), label: course.type == 'live' ? t('حصة', 'Sessions') : t('درس', 'Lessons')),
      if (rating != null && rating > 0)
        (value: appNumber(rating, decimals: 1, fixed: true), label: votes == null ? t('التقييم', 'Rating') : t('التقييم (${appNumber(votes)})', 'Rating ($votes)')),
      if (money != null) (value: appNumber(money.amount.round()), label: t('أرباح (${money.currency})', 'Earned (${money.currency})')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final about = ((AppConfig.lang == 'ar' ? course.descriptionAr ?? course.descriptionEn : course.descriptionEn ?? course.descriptionAr) ?? '').trim();
    final body = <Widget>[
      TeaGrid(min: 110, columns: 4, gap: AppSpace.sm, children: [for (final f in _figures()) TeaFigure(value: f.value, label: f.label)]),
      if (error != null) AppErrorState(message: error, onRetry: onRetry),
      if (error == null && summary == null) const AppListSkeleton(items: 3, padding: EdgeInsets.zero),
      if (summary != null) ?_bars(context, summary!),
      if (students != null && students!.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Head(t('الطلاب المسجّلون', 'Enrolled students'),
              trailing: TeaLink(key: const ValueKey('course.panel.students'), t('الكل (${appNumber(studentsTotal)})', 'All ($studentsTotal)'), onTap: onDetails)),
          for (final (i, s) in students!.indexed) ...[
            if (i > 0) const TeaDash(),
            TeaRow(
              key: ValueKey('course.panel.student.${s.ref.id}'),
              leading: TeaFace(name: s.ref.name, url: s.ref.imageUrl),
              title: s.ref.name,
              subtitle: s.lastAt == null ? 'md_no_activity'.tr : t('آخر نشاط ${appDigits(mdAgo(s.lastAt))}', 'Last active ${mdAgo(s.lastAt)}'),
              trailing: SizedBox(width: _progress, child: Align(alignment: AlignmentDirectional.centerEnd, child: TeacherProgressBar(s.progress))),
              last: true,
              onTap: () => onStudent(s.ref),
            ),
          ],
        ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Head(t('عن الدورة', 'About the course'), trailing: onEdit == null ? null : TeaLink(t('تعديل', 'Edit'), onTap: onEdit)),
        if (about.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: Text(about, maxLines: 6, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(height: 1.8))),
        _tags(context),
        AppSpace.gapXs,
        Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeaLink(key: const ValueKey('course.panel.details'), t('كل الإحصاءات والمحتوى والدرجات', 'All statistics, content and grades'), onTap: onDetails)),
      ]),
    ];
    final list = Padding(
      padding: const EdgeInsets.all(AppSpace.md + AppSpace.xxs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < body.length; i++) ...[if (i > 0) AppSpace.gapMd, body[i]],
      ]),
    );
    return LayoutBuilder(builder: (context, box) {
      final cover = _Cover(course: course, title: _title, price: price, onClose: onClose);
      final foot = _foot(context);
      if (!box.maxHeight.isFinite) return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [cover, list, foot]);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cover, list]))),
        foot,
      ]);
    });
  }

  static const double _progress = 130;

  /// The attendance of the last sessions when the server sends it (`stats.attendance`: percentages, oldest first);
  /// until then the enrolments of the last twelve weeks, which it does send.
  Widget? _bars(BuildContext context, EntitySummary s) {
    final raw = s.stats['attendance'];
    final att = [if (raw is List) for (final v in raw) if (v is num) v.toDouble()];
    if (att.isNotEmpty) {
      final avg = att.reduce((a, b) => a + b) / att.length;
      return _Bars(
        title: t('حضور الحصص، آخر ${appNumber(att.length)}', 'Attendance, last ${att.length} sessions'),
        tag: t('المتوسط ${appPercent(avg.round())}', 'Average ${appPercent(avg.round())}'),
        values: att,
        top: 100,
        label: appPercent(avg.round()),
      );
    }
    final weeks = [for (final p in s.trend) p.count.toDouble()];
    final sum = weeks.fold<double>(0, (a, b) => a + b);
    if (sum == 0) return null;
    return _Bars(
      title: t('المسجّلون في آخر ${appNumber(weeks.length)} أسبوعًا', 'Enrolments in the last ${weeks.length} weeks'),
      tag: t('المجموع ${appNumber(sum.round())}', '${sum.round()} in all'),
      values: weeks,
      label: appNumber(sum.round()),
    );
  }

  Widget _tags(BuildContext context) {
    final area = AppAreaScope.of(context);
    final c = context.colors;
    Widget tag(IconData icon, String label, {bool tinted = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: tinted ? area.tint : c.kit.well, borderRadius: BorderRadius.circular(AppRadius.chip)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: AppIconSize.xs, color: tinted ? area.ink : c.textMedium),
            const SizedBox(width: AppSpace.xxs),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tinted ? area.ink : c.textMedium, fontWeight: FontWeight.w700))),
          ]),
        );
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final s in course.schedules) tag(Icons.calendar_today_outlined, '${s.dayLabel} ${AppTime.clock(s.startTime)}', tinted: true),
      if (course.certificates.isNotEmpty) tag(Icons.workspace_premium_outlined, t('شهادة إتمام', 'Certificate')),
      tag(
          Icons.public_rounded,
          switch (course.setup.deliveryMode) {
            'in_person' => t('حضوري', 'In person'),
            'both' => t('حضوري وعن بُعد', 'In person and online'),
            _ => t('عن بُعد', 'Online'),
          }),
    ]);
  }

  Widget _foot(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md + AppSpace.xxs, vertical: AppSpace.md),
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.strong))),
      child: LayoutBuilder(
        builder: (context, box) => Row(children: [
          if (box.maxWidth >= 440) ...[
            TeaRound(key: const ValueKey('course.panel.prev'), icon: Icons.chevron_left_rounded, tooltip: t('الدورة السابقة', 'Previous course'), onTap: onPrev),
            TeaRound(key: const ValueKey('course.panel.next'), icon: Icons.chevron_right_rounded, tooltip: t('الدورة التالية', 'Next course'), onTap: onNext),
            AppSpace.gapXs,
          ],
          if (onEdit != null) ...[
            AppButton.secondary(key: const ValueKey('md.edit_course'), label: t('تعديل', 'Edit'), icon: Icons.edit_outlined, onPressed: onEdit),
            AppSpace.gapXs,
          ],
          Expanded(
            child: AppButton.primary(
                key: const ValueKey('course.panel.open'), label: t('افتح الدورة', 'Open the course'), trailingIcon: Icons.arrow_forward_rounded, expand: true, onPressed: onOpen),
          ),
        ]),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.title, {this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: AppType.section(context)))),
          ?trailing,
        ]),
      );
}

/// The band on top: the status and kind chips, Close, the title and one line.
class _Cover extends StatelessWidget {
  const _Cover({required this.course, required this.title, required this.price, required this.onClose});
  final TeacherCourse course;
  final String title, price;
  final VoidCallback onClose;

  static const double _disc = 160, _out = 40;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final ar = AppConfig.lang == 'ar';
    final where = course.org?.name ?? (course.category == null ? null : (ar ? course.category!.nameAr : course.category!.nameEn));
    Widget chip(String label, {KitTone? tone}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.hair),
          decoration: BoxDecoration(color: tone?.tint ?? c.heroShade.withValues(alpha: .35), borderRadius: BorderRadius.circular(AppRadius.chip)),
          child: Text(label, style: AppType.meta(context).copyWith(color: tone?.ink ?? c.onHero, fontWeight: FontWeight.w700)),
        );
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.bottomEnd, colors: [area.a, area.b, c.kit.warmTone.color], stops: const [0, .55, 1.2]),
      ),
      child: Stack(children: [
        PositionedDirectional(
          end: -_out,
          top: -_out,
          width: _disc,
          height: _disc,
          child: DecoratedBox(decoration: BoxDecoration(color: c.onHero.withValues(alpha: .14), shape: BoxShape.circle)),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpace.md + AppSpace.xxs),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
                  chip(course.isPublished ? 'status_published'.tr : 'status_draft'.tr, tone: course.isPublished ? c.kit.ok : c.kit.warn),
                  chip(course.type == 'live' ? 'course_list_live'.tr : 'course_list_recorded'.tr),
                ]),
              ),
              IconButton(
                key: const ValueKey('course.panel.close'),
                tooltip: t('إغلاق', 'Close'),
                onPressed: onClose,
                icon: Container(
                  width: TeaRound.disc,
                  height: TeaRound.disc,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.heroGlass, border: Border.all(color: c.heroGlassBorder)),
                  child: Icon(Icons.close_rounded, size: AppIconSize.md, color: c.onHero),
                ),
              ),
            ]),
            AppSpace.gapSm,
            Text(title, style: AppType.headline(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xxs),
            Text([?where, price].where((s) => s.isNotEmpty).join(t('، ', ', ')), style: AppType.label(context).copyWith(color: c.onHeroMuted)),
          ]),
        ),
      ]),
    );
  }
}

/// A title, a green tag and a row of bars fading downward.
class _Bars extends StatelessWidget {
  const _Bars({required this.title, required this.tag, required this.values, required this.label, this.top});
  final String title, tag, label;
  final List<double> values;

  /// The value of a full bar; default: the highest one.
  final double? top;

  static const double _height = 90;

  @override
  Widget build(BuildContext context) {
    final area = AppAreaScope.of(context);
    final max = top ?? values.fold<double>(1, (a, b) => b > a ? b : a);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Head(title, trailing: TeaTag(tag, tone: context.colors.kit.ok)),
      Semantics(
        label: '$title: $label',
        child: SizedBox(
          height: _height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xxs + AppSpace.hair),
              Expanded(
                child: Container(
                  height: (_height * values[i] / max).clamp(AppSpace.xxs, _height),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpace.xs)),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [area.b, area.tint]),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }
}
