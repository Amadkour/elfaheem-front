// lib/features/parent/pa_child_activity.dart — what a child did lately, from GET /parent/children/{id}/report
// (`period=all`): the week's figures for the child's page and the dated events of one course (Pa2Kids `.kd-tl`). A
// failed read leaves the cards out; it never fails the page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'pa_kit.dart';
import 'parent_overview.dart' show parentUtc;
import 'parent_widgets.dart' show plDate;
import 'package:flutter_education_app/features/attendance/student_ui/student_attend_view.dart' show kStudentLateAfterMinutes, studentLateLabel;

enum PaEventKind { attended, missed, exam, homework }

/// One dated thing in a course.
class PaCourseEvent {
  const PaCourseEvent({required this.kind, required this.title, required this.at, this.courseId, this.minutes, this.percent, this.passed, this.marks, this.total, this.late = 0, this.onTime});

  /// Minutes late to the class (0 = on time or not measured).
  final int late;

  /// Homework: handed in before its date; null without one.
  final bool? onTime;

  final PaEventKind kind;
  final String title;
  final DateTime at;
  final int? courseId, minutes;
  final double? percent, marks, total;
  final bool? passed;
}

double? _dbl(dynamic v) => v is num ? v.toDouble() : null;
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<Map<String, dynamic>> _rows(dynamic v) => v is List ? [for (final x in v) if (x is Map) Map<String, dynamic>.from(x)] : const [];

class PaActivity {
  const PaActivity({this.streak, this.studyMinutes, this.certificates, this.events = const []});

  /// Days in a row, this week's study time, this month's certificates; null = not sent.
  final int? streak, studyMinutes, certificates;

  /// The month's events, newest first.
  final List<PaCourseEvent> events;

  List<PaCourseEvent> of(int courseId) => [for (final e in events) if (e.courseId == courseId) e];

  static PaActivity fromReport(Map<String, dynamic> j) {
    final week = _map(j['weekly']), month = _map(j['monthly']);
    final weekSum = _map(week['summary']), monthSum = _map(month['summary']);
    final events = <PaCourseEvent>[];
    void add(PaEventKind kind, Map<String, dynamic> r, String title, {int? minutes}) {
      final at = parentUtc(r['at']);
      if (at == null || title.isEmpty) return;
      events.add(PaCourseEvent(
        kind: kind,
        title: title,
        at: at,
        courseId: (r['course_id'] as num?)?.toInt(),
        minutes: minutes,
        percent: _dbl(r['percentage']),
        passed: r['passed'] is bool ? r['passed'] as bool : null,
        marks: _dbl(r['marks']),
        total: _dbl(r['total']),
        late: kind == PaEventKind.attended ? (r['late_minutes'] as num?)?.toInt() ?? 0 : 0,
        onTime: r['on_time'] is bool ? r['on_time'] as bool : null,
      ));
    }

    for (final r in _rows(month['attendance_log'])) {
      add(PaEventKind.attended, r, '${r['session'] ?? ''}', minutes: (r['minutes'] as num?)?.toInt());
    }
    for (final r in _rows(_map(month['attendance'])['missed'])) {
      add(PaEventKind.missed, r, '${r['session'] ?? ''}');
    }
    for (final r in _rows(month['exams'])) {
      add(PaEventKind.exam, r, '${r['exam'] ?? ''}');
    }
    for (final r in _rows(month['assignments'])) {
      add(PaEventKind.homework, r, '${r['title'] ?? ''}');
    }
    events.sort((a, b) => b.at.compareTo(a.at));
    return PaActivity(
      streak: (_map(week['behavior'])['streak'] as num?)?.toInt(),
      studyMinutes: (weekSum['study_minutes'] as num?)?.toInt(),
      certificates: (monthSum['certificates_earned'] as num?)?.toInt(),
      events: events,
    );
  }

  /// Null when it cannot be read.
  static Future<PaActivity?> load(int childId) async {
    try {
      final r = await ApiClient().get('/api/v1/parent/children/$childId/report', queryParams: {'period': 'all', 'date': plDate(DateTime.now())});
      return r is Map ? fromReport(Map<String, dynamic>.from(r)) : null;
    } catch (_) {
      return null;
    }
  }
}

/// The events on a rail (Pa2Kids `.kd-tl`): a ring in the event's tone, what happened, when. [tags]: the result as a tag
/// at the end (the course page); without it the result is part of the sentence (the child's page).
class PaTimeline extends StatelessWidget {
  const PaTimeline({super.key, required this.events, this.tags = false});

  final List<PaCourseEvent> events;
  final bool tags;

  static const double _ring = AppIconSize.sm, _railInset = _ring / 2 - AppBorder.hairline;

  String _title(PaCourseEvent e) => switch (e.kind) {
        PaEventKind.attended => paT('حضور حصة «${e.title}»', 'Attended “${e.title}”'),
        PaEventKind.missed => tags ? paT('حصة «${e.title}»', 'Class “${e.title}”') : paT('غياب عن حصة «${e.title}»', 'Missed “${e.title}”'),
        PaEventKind.exam => tags || e.percent == null ? e.title : '${e.title}: ${appPercent(e.percent!.round())}',
        PaEventKind.homework => tags ? e.title : paT('تسليم «${e.title}»', 'Handed in “${e.title}”'),
      };

  String _sub(PaCourseEvent e) {
    final min = e.minutes ?? 0;
    return [
      AppTime.date(e.at, pattern: 'EEEE d MMMM'),
      if (min > 0)
        countText(min, ar1: 'دقيقة واحدة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes'),
      if (tags && e.marks != null && e.total != null)
        paFmt('pa_n_of_m', {'n': appNumber(e.marks!, decimals: 1), 'm': appNumber(e.total!, decimals: 1)}),
    ].join(paT('، ', ', '));
  }

  Widget? _tag(PaCourseEvent e) {
    switch (e.kind) {
      case PaEventKind.attended:
        if (e.late > kStudentLateAfterMinutes) return AppStatusBadge(label: studentLateLabel(e.late), tone: AppTone.warning);
        return AppStatusBadge(label: paT('حاضر', 'Present'), tone: AppTone.success);
      case PaEventKind.missed:
        return AppStatusBadge(label: paT('غياب', 'Absent'), tone: AppTone.danger);
      case PaEventKind.homework:
        if (e.onTime == false) return AppStatusBadge(label: paT('سُلِّم متأخرًا', 'Handed in late'), tone: AppTone.warning);
        return AppStatusBadge(label: paT('مُسلَّم', 'Handed in'), tone: AppTone.success);
      case PaEventKind.exam:
        final p = e.percent;
        if (p == null) return null;
        final ok = e.passed ?? p >= 50;
        return AppStatusBadge(label: appPercent(p.round()), tone: !ok ? AppTone.danger : (p >= 75 ? AppTone.success : AppTone.warning));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    return Stack(children: [
      PositionedDirectional(
        start: _railInset,
        top: AppSpace.xs,
        bottom: AppSpace.xs,
        child: Container(width: AppBorder.focus, color: kit.line),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, e) in events.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: _ring,
              height: _ring,
              margin: const EdgeInsetsDirectional.only(top: AppSpace.xxs, end: AppSpace.sm),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.cardBg,
                border: Border.all(
                  width: AppBorder.focus * 1.5,
                  color: switch (e.kind) {
                    PaEventKind.missed => kit.live.color,
                    PaEventKind.exam => kit.warn.color,
                    _ => kit.ok.color,
                  },
                ),
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_title(e), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                Text(_sub(e), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
            if (tags && _tag(e) != null) ...[const SizedBox(width: AppSpace.xs), _tag(e)!],
          ]),
        ],
      ]),
    ]);
  }
}
