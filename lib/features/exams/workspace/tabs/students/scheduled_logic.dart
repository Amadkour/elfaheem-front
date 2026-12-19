// The scheduled exam's Students view (exams redesign P3, T04): its decisions. Pure.
//
//   wsCountdown(start, now)        «بعد يومين» + «و٣ ساعات» for the now card
//   wsWaiting(board)               who still has to check their device (failed first, then never checked)
//   wsReadyPill(row)               the row's pill: «لم يفحص» · «الكاميرا محجوبة» …
//   wsMoveBody / wsMoveProblem     «غيّر الموعد» → the live-settings PUT; «افتحه الآن» = [wsOpenNowBody]
library;

import 'package:flutter_education_app/features/exams/exam_authoring.dart' show engineIso;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// The time left in its two biggest units: (main, rest); rest is '' when there is nothing to add. Null once open.
({String main, String rest})? wsCountdown(DateTime start, {DateTime? now}) {
  final left = start.difference(now ?? DateTime.now().toUtc());
  if (left.inSeconds <= 0) return null;
  final minutes = (left.inSeconds / 60).ceil();
  final days = minutes ~/ (24 * 60), hours = (minutes % (24 * 60)) ~/ 60, mins = minutes % 60;
  String after(String span) => xwFill('xw_s_after', {'span': span});
  String and(String span) => xwFill('xw_s_and', {'span': span});
  if (days > 0) return (main: after(xwCount(days, 'xw_n_days')), rest: hours == 0 ? '' : and(xwCount(hours, 'xw_n_hours')));
  if (hours > 0) return (main: after(xwCount(hours, 'xw_n_hours')), rest: mins == 0 ? '' : and(xwCount(mins, 'xw_n_minutes')));
  return (main: after(xwCount(mins, 'xw_n_minutes')), rest: '');
}

/// Failed the check first (they tried and need help), then who never opened it; by name.
List<BoardRow> wsWaiting(ExamBoard b) {
  final rows = [for (final r in b.rows) if (r.ready != true) r];
  rows.sort((x, y) {
    final a = x.ready == false ? 0 : 1, c = y.ready == false ? 0 : 1;
    if (a != c) return a.compareTo(c);
    final n = x.name.compareTo(y.name);
    return n != 0 ? n : x.no.compareTo(y.no);
  });
  return rows;
}

/// What the student's check says; null = ready.
String? wsReadyPill(BoardRow r) {
  if (r.ready == true) return null;
  if (r.ready == null) return xw('xw_s_unchecked');
  return xw(switch (r.readyMissing.firstOrNull) {
    'camera' => 'xw_s_no_camera',
    'mic' => 'xw_s_no_mic',
    'face' => 'xw_s_no_face',
    _ => 'xw_s_check_failed',
  });
}

String wsSourceLabel(BoardRow r) => xw(r.guest || r.source == 'guest'
    ? 'xw_s_guest'
    : switch (r.source) {
        'invite' || 'audience' => 'xw_s_invited',
        _ => 'xw_s_course',
      });

/// The new window against the exam's own; only what moved is sent. Empty = nothing changed.
Map<String, dynamic> wsMoveBody({required int version, DateTime? start, DateTime? end, DateTime? newStart, DateTime? newEnd}) {
  bool same(DateTime? a, DateTime? b) => a == null ? b == null : (b != null && a.isAtSameMomentAs(b));
  final out = <String, dynamic>{
    if (!same(start, newStart)) 'starts_at': engineIso(newStart),
    if (!same(end, newEnd)) 'ends_at': engineIso(newEnd),
  };
  return out.isEmpty ? out : {...out, 'expected_version': version};
}

/// Moving the start moves the end with it, so the window keeps its length.
DateTime? wsShiftedEnd({DateTime? start, DateTime? end, required DateTime newStart}) =>
    start == null || end == null ? end : newStart.add(end.difference(start));

/// What the server would refuse (null: fine). [duration]: the exam's minutes; null = the window is the only clock.
String? wsMoveProblem({DateTime? start, DateTime? end, int? duration, DateTime? now}) {
  final at = now ?? DateTime.now().toUtc();
  if (end != null && start != null && !end.isAfter(start)) return xw('xw_w_bad_window');
  if (end != null && !end.isAfter(at)) return xw('xw_w_end_past');
  if (end == null && (duration ?? 0) <= 0) return xw('xw_w_needs_end');
  return null;
}

Map<String, dynamic> wsOpenNowBody({required int version, DateTime? now}) =>
    {'starts_at': engineIso(now ?? DateTime.now().toUtc()), 'expected_version': version};
