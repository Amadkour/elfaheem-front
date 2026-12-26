// lib/features/home/teacher/teacher_today.dart — the teacher's day as the home's hero counts it (teacher UI round 2).
//
// Pure: no widgets, no network. The /me/home `today[]` (sessions, timetable slots, exams, meetings) is the source;
// a declined invitation or a cancelled date is not an appointment. An older server sends no `today[]`: the count
// then falls back to the weekly schedule's sessions of today, as the hero drew them before.
library;

import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show ScheduleSession;

/// UTC instant of a weekly session on its scheduled date ("HH:MM" is UTC on the server).
DateTime teacherSessionUtc(ScheduleSession s, String hhmm) {
  final p = hhmm.split(':');
  final d = s.scheduledDate;
  return DateTime.utc(d.year, d.month, d.day, int.tryParse(p[0]) ?? 0, p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

/// Today's sessions in the order of the day, plus one still running from another day (carried over midnight).
List<ScheduleSession> teacherTodaySessions(List<ScheduleSession> schedule) =>
    [...schedule.where((s) => s.isToday || s.isOngoing || s.isLive)]..sort((a, b) => a.startMin.compareTo(b.startMin));

/// The events that count as today's appointments: no declined invitation, no cancelled date, by start time.
List<CalEvent> teacherTodayEvents(List<CalEvent> today) =>
    [...today.where((e) => !e.declined && !e.cancelled)]..sort((a, b) => a.start.compareTo(b.start));

/// The next [max] events after today from `upcoming[]` (declined and cancelled left out), by start time.
List<CalEvent> teacherComingUp(List<CalEvent> upcoming, {int max = 3}) =>
    teacherTodayEvents(upcoming).take(max).toList();

/// How many appointments today, the first start and the last end (UTC). [today] null = an older server: the
/// weekly schedule's sessions of today ([fallback]) are counted instead.
({int count, DateTime? first, DateTime? last}) teacherTodayFacts(List<CalEvent>? today, {List<ScheduleSession> fallback = const []}) {
  if (today != null) {
    final xs = teacherTodayEvents(today);
    if (xs.isEmpty) return (count: 0, first: null, last: null);
    final last = xs.map((e) => e.end).reduce((a, b) => b.isAfter(a) ? b : a);
    return (count: xs.length, first: xs.first.start, last: last);
  }
  final xs = teacherTodaySessions(fallback);
  if (xs.isEmpty) return (count: 0, first: null, last: null);
  final starts = xs.map((s) => teacherSessionUtc(s, s.startTime)).toList();
  final ends = xs.map((s) => teacherSessionUtc(s, s.endTime)).toList();
  return (
    count: xs.length,
    first: starts.reduce((a, b) => b.isBefore(a) ? b : a),
    last: ends.reduce((a, b) => b.isAfter(a) ? b : a),
  );
}

/// The kind of an event as its tag names it: `session` (a course session or a timetable slot), `exam` or
/// `meeting`.
String teacherEventKind(CalEvent e) => switch (e.source) {
      'exam' => 'exam',
      'meeting' when !e.isPackageClass => 'meeting',
      _ => 'session',
    };
