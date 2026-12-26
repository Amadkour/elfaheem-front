// lib/features/parent/pa_report_body.dart — one child's report for one period under the hero (Pa2Reports
// `screen=child`): what stands out · the figures · the teachers' marks · the trend beside the homework ring · attendance
// beside the courses · the study habits (kept from before the redesign) · every line in one card with tabs.
// Plain values from GET /parent/children/{id}/report; nothing is loaded here.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/master_detail/entity_chip.dart' show EntityLink;
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart' show DlProfile;

import '../../config/app_config.dart';
import 'pa_child_tabs.dart' show paShortTime;
import 'pa_kit.dart';
import 'parent_child_marks.dart';
import 'parent_overview.dart' show parentUtc;
import 'parent_report_widgets.dart';
import 'parent_widgets.dart';

num _n(Map m, String k) => (m[k] as num?) ?? 0;

/// A report finding as its sentence, in the app's digits.
String plInsightText(Map i) {
  final params = Map<String, dynamic>.from(i['params'] as Map? ?? const {});
  if (params.containsKey('slot')) params['slot'] = 'pl_slot_${params['slot']}'.tr;
  return appDigits(plFmt('pl_ins_${i['code']}', plCounted(params)));
}

/// The finding's own icon (Pa2Reports: a flame for a streak, a clock for lateness …).
IconData plInsightIcon(Map i) => switch ('${i['code']}') {
      'streak' => Icons.local_fire_department_outlined,
      'exam_up' || 'time_up' => Icons.keyboard_arrow_up_rounded,
      'exam_down' || 'time_down' => Icons.keyboard_arrow_down_rounded,
      'often_late' || 'leaves_early' || 'peak_time' || 'inactive_for' => Icons.schedule_rounded,
      'late_homework' || 'missing_homework' || 'homework_on_time' => Icons.description_outlined,
      'low_attendance' || 'missed_sessions' || 'failed_exams' => Icons.warning_amber_rounded,
      'excellent_exams' => Icons.star_outline_rounded,
      'review_weak' => Icons.bookmark_border_rounded,
      _ => switch ('${i['level']}') { 'good' => Icons.check_rounded, 'warn' || 'bad' => Icons.warning_amber_rounded, _ => Icons.info_outline_rounded },
    };

/// A change against the period before: ▲ / ▼ and the figure, green for good news and red for bad.
class PaDelta extends StatelessWidget {
  const PaDelta({super.key, required this.up, required this.text, this.good});

  final bool up;
  final String text;
  final bool? good;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final ink = (good ?? up) ? kit.ok.ink : kit.live.ink;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      CustomPaint(size: const Size.square(AppSpace.xs), painter: _Triangle(ink, up)),
      const SizedBox(width: AppSpace.xxs),
      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
    ]);
  }
}

class _Triangle extends CustomPainter {
  const _Triangle(this.color, this.up);
  final Color color;
  final bool up;

  @override
  void paint(Canvas canvas, Size s) {
    final p = up ? (Path()..moveTo(s.width / 2, 0)..lineTo(s.width, s.height)..lineTo(0, s.height)) : (Path()..lineTo(s.width, 0)..lineTo(s.width / 2, s.height));
    canvas.drawPath(p..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Triangle old) => old.color != color || old.up != up;
}

/// One figure on the well (Pa2Reports `.rp-fig`): its name, the value, one line, the change.
class PaFigure extends StatelessWidget {
  const PaFigure({super.key, required this.label, required this.value, this.note, this.delta, this.large = false});

  final String label, value;
  final String? note;
  final Widget? delta;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = large && paWide(context) ? AppType.headline(context) : AppType.section(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? AppSpace.md : AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(value, maxLines: 1, style: style.copyWith(fontWeight: FontWeight.w800)),
        ),
        if (note != null) Text(note!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ?delta,
      ]),
    );
  }
}

/// What the figures say in words, shared by the summary card and the full report.
class PaReportFigures {
  const PaReportFigures(this.report);
  final Map<String, dynamic> report;

  Map get _s => report['summary'] as Map;
  Map get _prev => report['previous_summary'] as Map;
  Map get _att => report['attendance'] as Map;
  Map get _hw => report['homework'] as Map;

  static String pct(dynamic v) => v == null ? '—' : appPercent((v as num).round());

  String get attendance => pct(_att['rate']);
  String get attendanceNote {
    if (_n(_att, 'scheduled') == 0) return 'pl_att_none_short'.tr;
    final missed = (_n(_att, 'scheduled') - _n(_att, 'attended')).toInt();
    return countText(missed,
        ar0: 'ما فاتت أي حصة', ar1: 'فاتت حصة وحدة', ar2: 'فاتت حصتين', arFew: 'فاتت {n} حصص', arMany: 'فاتت {n} حصة', en0: 'None missed', en1: '1 class missed', en: '{n} classes missed');
  }

  Widget? get attendanceDelta => _delta(_att['rate'] as num?, (_prev['attendance_rate'] ?? _prev['attendance_percentage']) as num?);

  num? get _exam => _s['exams_avg_percentage'] as num?;
  String get exams => pct(_exam);
  String get examsNote {
    final taken = _n(_s, 'exams_taken').toInt();
    if (taken == 0) return 'pl_k_exams_none'.tr;
    final count = countText(taken, ar1: 'اختبار واحد', ar2: 'اختبارين', arFew: '{n} اختبارات', arMany: '{n} اختبار', en1: '1 exam', en: '{n} exams');
    final passed = appNumber(_n(_s, 'exams_passed'));
    return paT('$count، النجاح في $passed', '$count, $passed passed');
  }

  Widget? get examsDelta => _delta(_exam, _prev['exams_avg_percentage'] as num?);

  int get missingHw => _n(_hw, 'missing').toInt();
  String get homework => _n(_hw, 'due') > 0
      ? paFmt('pa_n_of_m', {'n': appNumber(_n(_hw, 'on_time') + _n(_hw, 'late')), 'm': appNumber(_n(_hw, 'due'))})
      : (_n(_s, 'assignments_submitted') > 0 ? appNumber(_n(_s, 'assignments_submitted')) : '—');
  String get homeworkNote => _n(_hw, 'due') == 0
      ? paT('ما فيه واجبات مطلوبة', 'None due')
      : countText(missingHw,
          ar0: 'كلها تسلّمت', ar1: 'واجب واحد ما تسلّم', ar2: 'واجبين ما تسلّمت', arFew: '{n} واجبات ما تسلّمت', arMany: '{n} واجب ما تسلّم', en0: 'All handed in', en1: '1 not handed in', en: '{n} not handed in');
  Widget? get homeworkDelta => missingHw == 0 ? null : PaDelta(up: false, text: appNumber(missingHw));

  String get study => paShortTime(_n(_s, 'study_minutes').toInt());
  Widget? get studyDelta {
    final now = _n(_s, 'study_minutes').toInt(), old = _n(_prev, 'study_minutes').toInt();
    if (!_prev.containsKey('study_minutes') || now == old) return null;
    return PaDelta(up: now > old, text: paShortTime((now - old).abs()));
  }

  static Widget? _delta(num? now, num? old) {
    if (now == null || old == null || now.round() == old.round()) return null;
    return PaDelta(up: now > old, text: appPercent((now - old).abs().round()));
  }
}

class PaReportBody extends StatelessWidget {
  const PaReportBody({super.key, this.childId, required this.name, required this.report, required this.period, this.profile, this.teachers = const {}});

  /// The child (null from an older server): a course row opens that course in the child's context.
  final int? childId;
  final String name;
  final Map<String, dynamic> report;
  final String period;

  /// The child's analytics profile (published marks + class averages) — null when not available.
  final DlProfile? profile;

  /// Course id → its teacher's name, when the overview is at hand.
  final Map<int, String> teachers;

  Map get _s => report['summary'] as Map;
  Map get _prev => report['previous_summary'] as Map;
  Map get _att => report['attendance'] as Map;
  Map get _hw => report['homework'] as Map;
  Map get _beh => report['behavior'] as Map;
  Map get _trend => report['trend'] as Map;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scaled = box.maxWidth / MediaQuery.textScalerOf(context).scale(1);
        final wide = scaled >= Breakpoints.mobile * 1.3;
        final insights = plList(report['insights']);
        final courses = plList(report['courses']);
        final attendance = PlSection(
          flush: true,
          icon: Icons.schedule_rounded,
          title: 'pl_sec_attendance'.tr,
          hint: paT('الحصص المجدولة في هالفترة', 'The scheduled classes of this period'),
          child: _attendance(context),
        );
        final courseCard = courses.isEmpty
            ? null
            : PlSection(
                flush: true,
                icon: Icons.menu_book_outlined,
                title: 'sv_pl_sec_courses'.tr,
                hint: paT('اضغط على أي دورة عشان تفتح تفاصيلها', 'Tap a course for its details'),
                child: PaStack(gap: AppSpace.xs, children: [for (final x in courses) _courseRow(context, x)]),
              );
        final trend = PlSection(
          flush: true,
          icon: Icons.bar_chart_rounded,
          title: 'pl_sec_trend'.tr,
          hint: switch ('${_trend['unit']}') { 'month' => paT('شهر بشهر', 'Month by month'), 'week' => paT('أسبوع بأسبوع', 'Week by week'), _ => paT('يوم بيوم', 'Day by day') },
          child: PaTrendBars(unit: '${_trend['unit']}', points: plList(_trend['points'])),
        );
        final homework = _n(_hw, 'due') <= 0
            ? null
            : PlSection(
                flush: true,
                icon: Icons.description_outlined,
                title: 'pl_sec_homework'.tr,
                hint: paT('في الموعد ومتأخر وما تسلّم', 'On time, late and not handed in'),
                child: _homework(context),
              );
        return PaStack(children: [
          if (insights.isNotEmpty)
            PlSection(
              flush: true,
              icon: Icons.star_outline_rounded,
              title: 'pa_highlights'.tr,
              hint: 'pa_highlights_hint'.tr,
              child: PaGrid(
                columns: wide ? math.min(3, insights.length) : 1,
                gap: AppSpace.xs,
                children: [for (final i in insights) PlInsightTile(level: '${i['level']}', text: plInsightText(i), icon: plInsightIcon(i))],
              ),
            ),
          PlSection(
            flush: true,
            icon: Icons.bar_chart_rounded,
            title: paT('الأرقام', 'The figures'),
            hint: paT('السهم يقارن مع الفترة اللي قبلها', 'The arrow compares with the period before'),
            child: _figures(context, scaled),
          ),
          if (profile != null) ParentChildMarksSection.maybe(profile: profile!, teachers: teachers),
          if (wide && homework != null) _pair(context, trend, homework, 2, 1) else ...[trend, ?homework],
          if (wide && courseCard != null) _pair(context, attendance, courseCard, 1, 1) else ...[attendance, ?courseCard],
          PlSection(
            flush: true,
            icon: Icons.psychology_outlined,
            title: 'pl_sec_habits'.tr,
            hint: 'pl_sec_habits_hint'.tr,
            child: _habits(context),
          ),
          _Details(
            exams: plList(report['exams']),
            log: plList(report['attendance_log']),
            assignments: plList(report['assignments']),
            link: (x, kind, row) => _childCourseLink(context, x, kind, row),
            wide: wide,
          ),
        ].whereType<Widget>().toList());
      });

  Widget _pair(BuildContext context, Widget a, Widget b, int fa, int fb) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: fa, child: a),
          const SizedBox(width: AppSpace.md),
          Expanded(flex: fb, child: b),
        ]),
      );

  // ── pieces ────────────────────────────────────────────────────────────────

  Widget _figures(BuildContext context, double width) {
    final f = PaReportFigures(report);
    final days = (report['days'] as List).length;
    final active = _n(_s, 'active_days').round(), activeOld = _n(_prev, 'active_days').round();
    final done = (_n(_s, 'materials_completed') + _n(_s, 'videos_completed')).round();
    final doneOld = (_n(_prev, 'materials_completed') + _n(_prev, 'videos_completed')).round();
    final small = [
      PaFigure(
        label: 'pl_k_active_days'.tr,
        value: paFmt('pa_n_of_m', {'n': appNumber(active), 'm': appNumber(days)}),
        delta: !_prev.containsKey('active_days') || active == activeOld ? null : PaDelta(up: active > activeOld, text: appNumber((active - activeOld).abs())),
      ),
      PaFigure(
        label: 'pl_k_content'.tr,
        value: appNumber(done),
        delta: !_prev.containsKey('materials_completed') || done == doneOld ? null : PaDelta(up: done > doneOld, text: appNumber((done - doneOld).abs())),
      ),
      if (_n(_s, 'weak_questions_open') > 0) PaFigure(label: 'pl_k_weak'.tr, value: appNumber(_n(_s, 'weak_questions_open'))),
      if (_n(_s, 'certificates_earned') > 0) PaFigure(label: 'pl_k_certs'.tr, value: appNumber(_n(_s, 'certificates_earned'))),
    ];
    final cols = width >= Breakpoints.mobile * 1.3 ? 4 : (width >= 300 ? 2 : 1);
    return PaStack(gap: AppSpace.xs, children: [
      PaGrid(columns: cols, gap: AppSpace.xs, children: [
        PaFigure(large: true, label: 'pl_k_attendance'.tr, value: f.attendance, note: f.attendanceNote, delta: f.attendanceDelta),
        PaFigure(large: true, label: 'pa_exams'.tr, value: f.exams, note: f.examsNote, delta: f.examsDelta),
        PaFigure(large: true, label: 'pl_k_homework'.tr, value: f.homework, note: f.homeworkNote, delta: f.homeworkDelta),
        PaFigure(
          large: true,
          label: 'pl_k_study'.tr,
          value: f.study,
          note: switch (period) { 'daily' => paT('خلال اليوم', 'In the day'), 'monthly' => paT('خلال الشهر', 'In the month'), _ => paT('خلال الأسبوع', 'In the week') },
          delta: f.studyDelta,
        ),
      ]),
      // what the report already counted beyond the design's four
      PaGrid(columns: math.min(cols, small.length), gap: AppSpace.xs, children: small),
    ]);
  }

  static const double _donut = 170, _donutStroke = 26;

  Widget _homework(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final parts = [
      ('pl_hw_on_time'.tr, _n(_hw, 'on_time'), kit.ok.color),
      ('pl_hw_late'.tr, _n(_hw, 'late'), kit.warn.color),
      ('pl_hw_missing'.tr, _n(_hw, 'missing'), kit.live.color),
    ];
    return Column(children: [
      AppDonut(
        size: _donut,
        thickness: _donutStroke,
        legend: false,
        title: 'pl_sec_homework'.tr,
        center: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${appNumber(_n(_hw, 'on_time'))}/${appNumber(_n(_hw, 'due'))}', textDirection: TextDirection.ltr, style: AppType.headline(context)),
          Text('pl_hw_on_time'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
        parts: [for (final p in parts) AppChartPart(p.$1, p.$2.toDouble(), color: p.$3)],
      ),
      const SizedBox(height: AppSpace.lg - AppSpace.xxs),
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, alignment: WrapAlignment.center, children: [
        for (final p in parts) _Legend(color: p.$3, label: '${p.$1} ${appNumber(p.$2)}'),
      ]),
    ]);
  }

  Widget _line(BuildContext context, Color dot, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm - AppBorder.focus),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs - AppBorder.focus),
            child: SizedBox.square(dimension: AppSpace.xs + AppBorder.focus, child: DecoratedBox(decoration: BoxDecoration(color: dot, shape: BoxShape.circle))),
          ),
          const SizedBox(width: AppSpace.xs + AppBorder.focus),
          Expanded(child: Text(appDigits(text), style: AppType.row(context).copyWith(fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _attendance(BuildContext context) {
    final kit = context.colors.kit;
    final scheduled = _n(_att, 'scheduled').toInt();
    final missed = plList(_att['missed']);
    if (scheduled == 0 && _n(_s, 'sessions_attended') == 0) return Text('pl_att_none'.tr, style: AppType.body(context));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (scheduled > 0) _line(context, kit.primaryTone.color, plFmt('pl_att_attended', {'a': _att['attended'], 'b': scheduled})),
      if (_n(_att, 'late_count') > 0)
        _line(context, kit.warn.color, plFmt('pl_att_late', plAttLate(_n(_att, 'late_count'), _n(_att, 'avg_late_minutes'))))
      else if (_n(_s, 'sessions_attended') > 0)
        _line(context, kit.ok.color, 'pl_att_on_time'.tr),
      if (_n(_att, 'short_stays') > 0)
        _line(context, kit.warn.color, plFmt('pl_att_short', {'n': _att['short_stays'], 'sessions': plSessionsText(_n(_att, 'short_stays'))}))
      else if (_n(_s, 'sessions_attended') > 0)
        _line(context, kit.ok.color, paT('ما طلع من أي حصة بدري.', 'Left no class early.')),
      if (_att['avg_presence_percentage'] != null)
        _line(context, kit.primaryTone.color, paT('متوسط البقاء في الحصة ${PaReportFigures.pct(_att['avg_presence_percentage'])}', 'In class ${PaReportFigures.pct(_att['avg_presence_percentage'])} of the time on average')),
      if (missed.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text('pl_att_missed_title'.tr, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: context.colors.textDark)),
        const SizedBox(height: AppSpace.sm),
        PaStack(gap: AppSpace.xs, children: [
          for (final m in missed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs + AppBorder.focus),
              decoration: BoxDecoration(
                color: kit.live.tint,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: kit.live.color.withValues(alpha: .25), width: AppBorder.hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text([plLabel(m, 'course'), '${m['session']}'].where((x) => x.isNotEmpty).join(paT('، ', ', ')),
                    style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                if (parentUtc(m['at']) case final DateTime at) Text('${AppTime.date(at, pattern: 'EEEE d MMMM')}${paT('، ', ', ')}${AppTime.time(at)}', style: AppType.meta(context)),
              ]),
            ),
        ]),
      ],
    ]);
  }

  Widget _habits(BuildContext context) {
    final c = context.colors;
    final slots = Map<String, dynamic>.from(_beh['time_of_day'] as Map);
    final maxV = slots.values.fold<int>(0, (a, b) => (b as int) > a ? b : a);
    final peak = _beh['peak_slot'] as String?;
    const icons = {
      'morning': Icons.wb_twilight_rounded,
      'afternoon': Icons.wb_sunny_outlined,
      'evening': Icons.wb_cloudy_outlined,
      'night': Icons.nightlight_outlined,
    };
    final since = _beh['days_since_last_activity'] as int?;
    final counts = (_beh['weekday'] as List).map((e) => e as int).toList();
    Widget head(String t) => Text(t, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark));
    final time = maxV == 0
        ? Text('pl_no_activity'.tr, style: AppType.body(context))
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            head('pl_habits_time'.tr),
            const SizedBox(height: AppSpace.xxs),
            for (final k in const ['morning', 'afternoon', 'evening', 'night'])
              PlBarRow(
                icon: icons[k]!,
                label: 'pl_slot_$k'.tr,
                fraction: (slots[k] as int) / maxV,
                value: appNumber(slots[k] as int),
                highlight: k == peak,
              ),
          ]);
    final week = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (period != 'daily' && maxV > 0) ...[
        head('pl_habits_days'.tr),
        const SizedBox(height: AppSpace.xs),
        PlWeekdayStrip(counts: counts, weekStart: (_beh['week_start'] as num).toInt()),
        const SizedBox(height: AppSpace.md),
      ],
      PaGrid(columns: MediaQuery.textScalerOf(context).scale(1) > 1.2 && !paWide(context) ? 1 : 3, gap: AppSpace.xs, children: [
        PaFigure(label: 'pl_streak_now'.tr, value: appNumber(_n(_beh, 'streak'))),
        PaFigure(label: 'pl_streak_best'.tr, value: appNumber(_n(_beh, 'longest_streak'))),
        PaFigure(label: 'pl_last_active'.tr, value: since == null ? '—' : (since == 0 ? 'pl_today'.tr : appNumber(since))),
      ]),
    ]);
    return PaColumns(start: [time], end: [week], startFlex: 1, endFlex: 1);
  }

  /// [row] as a link to its course, opened as the child sees it (an exam / session row of an older server, which
  /// sends no `course_id`, stays plain).
  Widget _childCourseLink(BuildContext context, Map<String, dynamic> x, String keyKind, Widget row, {String labelField = 'course'}) {
    final courseId = (x['course_id'] as num?)?.toInt();
    final childId = this.childId;
    if (courseId == null || childId == null) return row;
    final course = EntityRef(EntityKind.course, courseId, label: plLabel(x, labelField));
    final child = EntityRef(EntityKind.student, childId, label: name);
    return EntityLink(
      course,
      key: keyKind == 'course' ? ValueKey('md.parent_report.course.$courseId') : null,
      onOpen: () {
        // the child first, then their course: the course reads as the child sees it, the breadcrumb leads back
        final panel = MasterDetailScope.maybeOf(context)?.controller;
        if (panel == null) {
          EntityNavigator.openFullPage(context, course, from: child);
          return;
        }
        panel
          ..open(child)
          ..push(course);
      },
      child: row,
    );
  }

  Widget _courseRow(BuildContext context, Map<String, dynamic> x) {
    final c = context.colors;
    final progress = (x['progress'] as num).toDouble();
    final missed = _n(x, 'missed').toInt();
    final attended = _n(x, 'sessions').toInt();
    final exam = x['exam_avg'] as num?;
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Row(children: [
        AppProgressRing(
          value: progress / 100,
          size: AppDashSize.ringSm,
          stroke: AppSpace.xs - AppBorder.hairline,
          label: appPercent(progress.round()),
          labelStyle: AppType.overline(context).copyWith(color: c.textDark, letterSpacing: 0),
          semanticLabel: appPercent(progress.round()),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(plLabel(x, 'name'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xxs),
            Wrap(spacing: AppSpace.xxs + AppBorder.focus, runSpacing: AppSpace.xxs, children: [
              AppStatusBadge(
                label: countText(attended, ar0: 'ما حضر', ar1: 'حضر حصة', ar2: 'حضر حصتين', arFew: 'حضر {n} حصص', arMany: 'حضر {n} حصة', en0: 'None attended', en1: '1 class', en: '{n} classes'),
              ),
              AppStatusBadge(label: paShortTime(_n(x, 'minutes').toInt())),
              if (exam != null)
                AppStatusBadge(
                  label: '${'pa_exams'.tr} ${appPercent(exam.round())}',
                  tone: exam >= 75 ? AppTone.success : (exam >= 50 ? AppTone.warning : AppTone.danger),
                ),
              if (missed > 0)
                AppStatusBadge(
                  label: countText(missed, ar1: 'فاتت حصة', ar2: 'فاتت حصتين', arFew: 'فاتت {n} حصص', arMany: 'فاتت {n} حصة', en1: '1 missed', en: '{n} missed'),
                  tone: AppTone.danger,
                ),
            ]),
          ]),
        ),
      ]),
    );
    return _childCourseLink(context, x, 'course', row, labelField: 'name');
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: AppSpace.sm - AppBorder.hairline, height: AppSpace.sm - AppBorder.hairline, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSpace.xxs))),
        const SizedBox(width: AppSpace.xxs + AppBorder.focus),
        Flexible(child: Text(label, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600))),
      ]);
}

/// Study minutes beside activities (and the exam average when the period has one) for every step of the period, each
/// against its own highest value (Pa2Reports `.rp-bars`): the shape is the message, the figures are in the tooltip.
class PaTrendBars extends StatelessWidget {
  const PaTrendBars({super.key, required this.unit, required this.points});

  final String unit; // day | week | month
  final List<Map<String, dynamic>> points;

  static const double _plot = 160, _bar = 18;

  String _label(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final at = DateTime.utc(d.year, d.month, d.day, 12);
    return switch (unit) { 'day' => AppTime.date(at, pattern: 'EEEE'), 'month' => AppTime.date(at, pattern: 'MMMM'), _ => AppTime.date(at, pattern: 'd/M') };
  }

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    double v(Map p, String k) => ((p[k] as num?) ?? 0).toDouble();
    final accent = (kit.sparkFor(AppAreaScope.of(context)) ?? kit.warmTone).color;
    final hasExams = points.any((p) => p['exam_avg'] != null);
    final series = [
      ('minutes', paT('دقائق المذاكرة', 'Study minutes'), accent, (double x) => paShortTime(x.round())),
      ('activities', 'pl_trend_activities'.tr, AppAreaScope.of(context).tone.color, (double x) => appNumber(x.round())),
      if (hasExams) ('exam_avg', 'pl_trend_exam_avg'.tr, kit.warn.color, (double x) => appPercent(x.round())),
    ];
    final tops = [for (final s in series) s.$1 == 'exam_avg' ? 100.0 : points.fold<double>(0, (a, p) => math.max(a, v(p, s.$1)))];
    // a period with nothing in it says so, instead of drawing an empty chart
    if (points.every((p) => series.every((s) => v(p, s.$1) <= 0))) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.md), child: Text('pl_no_activity'.tr, style: AppType.meta(context)));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xxs, children: [for (final s in series) _Legend(color: s.$3, label: s.$2)]),
      const SizedBox(height: AppSpace.md),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final p in points)
          Expanded(
            child: Builder(builder: (context) {
              final says = [for (final s in series) if (p[s.$1] != null) '${s.$2}: ${s.$4(v(p, s.$1))}'].join('\n');
              final label = _label('${p['label']}');
              return Semantics(
                label: '$label: ${says.replaceAll('\n', paT('، ', ', '))}',
                child: ExcludeSemantics(
                  child: Tooltip(
                    message: says,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        height: _plot,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          for (final (i, s) in series.indexed)
                            Flexible(
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: _bar),
                                margin: const EdgeInsets.symmetric(horizontal: AppBorder.hairline),
                                height: tops[i] <= 0 ? 0 : math.max(v(p, s.$1) > 0 ? AppSpace.xxs : 0, _plot * (v(p, s.$1) / tops[i]).clamp(0.0, 1.0)),
                                decoration: BoxDecoration(color: s.$3, borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpace.xxs + AppBorder.focus))),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ]),
                  ),
                ),
              );
            }),
          ),
      ]),
    ]);
  }
}

/// Every line of the period in one card: Exams · Attendance · Homework.
class _Details extends StatefulWidget {
  const _Details({required this.exams, required this.log, required this.assignments, required this.link, required this.wide});

  final List<Map<String, dynamic>> exams, log, assignments;
  final Widget Function(Map<String, dynamic> x, String kind, Widget row) link;
  final bool wide;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  int _tab = 0;

  static const double _tabs = 290;

  String _when(dynamic at, [String course = '']) {
    final d = parentUtc(at);
    return [course, if (d != null) AppTime.date(d, pattern: 'd MMMM')].where((x) => x.isNotEmpty).join(paT('، ', ', '));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final wide = widget.wide;
    final tabs = AppTabs(
      key: const ValueKey('pa.report.details'),
      expand: true,
      items: [AppTabItem('pl_exams_list'.tr), AppTabItem('pl_attendance_list'.tr), AppTabItem('pl_assignments_list'.tr)],
      index: _tab,
      onChanged: (i) => setState(() => _tab = i),
    );
    final (String head, List<(Map<String, dynamic>, bool, String, String, String)> rows, String empty) = switch (_tab) {
      1 => (
          paT('الحصة', 'Class'),
          [for (final x in widget.log) (x, true, '${x['session']}', _when(x['at'], plLabel(x, 'course')), paShortTime(_n(x, 'minutes').toInt()))],
          paT('ما فيه حصص في هالفترة.', 'No classes in this period.')
        ),
      2 => (
          paT('الواجب', 'Homework'),
          [
            for (final x in widget.assignments)
              (x, true, '${x['title']}', _when(x['at']), x['marks'] == null ? '—' : '${appNumber(x['marks'] as num, decimals: 1)}/${x['total'] is num ? appNumber(x['total'] as num, decimals: 1) : '—'}'),
          ],
          paT('ما فيه واجبات في هالفترة.', 'No homework in this period.')
        ),
      _ => (
          paT('الاختبار', 'Exam'),
          [for (final x in widget.exams) (x, x['passed'] != false, '${x['exam']}', _when(x['at'], plLabel(x, 'course')), PaReportFigures.pct(x['percentage']))],
          'pl_k_exams_none'.tr
        ),
    };
    Widget check(bool ok) => Container(
          width: AppTouch.min - AppSpace.lg + AppBorder.focus,
          height: AppTouch.min - AppSpace.lg + AppBorder.focus,
          decoration: BoxDecoration(color: ok ? kit.ok.tint : kit.live.tint, shape: BoxShape.circle),
          child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: AppIconSize.sm, color: ok ? kit.ok.ink : kit.live.ink),
        );
    final th = AppType.meta(context).copyWith(fontWeight: FontWeight.w700);
    final strong = AppType.row(context).copyWith(fontWeight: FontWeight.w700);
    Widget line(Widget child, {bool last = false}) => DecoratedBox(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: kit.line, width: AppBorder.hairline))),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.xxs), child: child),
          ),
        );
    final table = rows.isEmpty
        ? Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.sm), child: Text(empty, style: AppType.body(context)))
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (wide)
              line(Row(children: [
                const SizedBox(width: AppTouch.min - AppSpace.sm),
                Expanded(flex: 3, child: Text(head, style: th)),
                Expanded(flex: 3, child: Text(_tab == 2 ? paT('التاريخ', 'Date') : paT('الدورة، التاريخ', 'Course, date'), style: th)),
                Expanded(child: Text(_tab == 1 ? paT('المدة', 'Time') : paT('النتيجة', 'Result'), textAlign: TextAlign.end, style: th)),
              ])),
            for (final r in rows)
              widget.link(
                r.$1,
                'detail',
                line(Row(crossAxisAlignment: wide ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
                  check(r.$2),
                  const SizedBox(width: AppSpace.sm - AppBorder.focus),
                  if (wide) ...[
                    Expanded(flex: 3, child: Text(r.$3, maxLines: 2, overflow: TextOverflow.ellipsis, style: strong)),
                    Expanded(flex: 3, child: Text(r.$4, style: AppType.meta(context))),
                    Expanded(child: Text(r.$5, textAlign: TextAlign.end, style: strong)),
                  ] else ...[
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.$3, maxLines: 2, overflow: TextOverflow.ellipsis, style: strong),
                        Text(r.$4, style: AppType.meta(context)),
                      ]),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Text(r.$5, style: strong),
                  ],
                ])),
              ),
          ]);
    return PlSection(
      flush: true,
      icon: Icons.grid_view_rounded,
      title: paT('التفاصيل', 'Details'),
      hint: paT('كل اللي تسجّل في هالفترة', 'Everything recorded in this period'),
      trailing: wide ? SizedBox(width: _tabs, child: tabs) : null,
      child: PaStack(gap: AppSpace.sm, children: [if (!wide) tabs, table]),
    );
  }
}
