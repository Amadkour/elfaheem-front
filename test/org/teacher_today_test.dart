// The teacher home's day (teacher UI round 2): the count of today's appointments from /me/home `today[]` (declined
// and cancelled left out), the span from the first start to the last end, and the older-server fallback to the
// weekly schedule; the real teacher payload parses into it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_today.dart';
import 'package:flutter_test/flutter_test.dart';

CalEvent ev(String id, String source, String start, String end, {String? status, bool cancelled = false}) => CalEvent.fromJson({
      'id': id,
      'source': source,
      'title': id,
      'starts_at': start,
      'ends_at': end,
      'my_status': status,
      'cancelled': cancelled,
    })!;

void main() {
  test('count, first start and last end; declined and cancelled left out', () {
    final today = [
      ev('session:2', 'course_session', '2026-12-15T12:00:00Z', '2026-12-15T16:30:00Z'),
      ev('m:1', 'meeting', '2026-12-15T06:00:00Z', '2026-12-15T07:00:00Z', status: 'declined'),
      ev('session:1', 'course_session', '2026-12-15T09:00:00Z', '2026-12-15T10:00:00Z'),
      ev('t:1', 'timetable', '2026-12-15T05:00:00Z', '2026-12-15T06:00:00Z', cancelled: true),
      ev('e:1', 'exam', '2026-12-15T10:00:00Z', '2026-12-15T11:00:00Z'),
    ];
    final f = teacherTodayFacts(today);
    expect(f.count, 3);
    expect(f.first, DateTime.utc(2026, 12, 15, 9));
    expect(f.last, DateTime.utc(2026, 12, 15, 16, 30));
    expect(teacherTodayEvents(today).map((e) => e.id).toList(), ['session:1', 'e:1', 'session:2']);
    expect(teacherEventKind(today[3]), 'session');
    expect(teacherEventKind(today[4]), 'exam');
    expect(teacherEventKind(today[1]), 'meeting');
  });

  test('an empty day: zero and no span', () {
    final f = teacherTodayFacts(const []);
    expect(f.count, 0);
    expect(f.first, isNull);
    expect(f.last, isNull);
  });

  test('older server (no today[]): the weekly schedule of today is counted', () {
    final d = DateTime.now().toUtc();
    final s = ScheduleSession(
      scheduleId: 1,
      courseId: 1,
      courseName: 'A',
      day: 'monday',
      dayLabel: 'monday',
      startTime: '08:00',
      endTime: '09:30',
      durationMinutes: 90,
      isToday: true,
      isOngoing: false,
      scheduledDate: DateTime.utc(d.year, d.month, d.day),
      dayLabelStr: 'monday',
    );
    final f = teacherTodayFacts(null, fallback: [s]);
    expect(f.count, 1);
    expect(f.first, DateTime.utc(d.year, d.month, d.day, 8));
    expect(f.last, DateTime.utc(d.year, d.month, d.day, 9, 30));
    expect(TeacherHomeExtra.fromJson(const {}).today, isNull);
  });

  test('coming up: the next three, declined left out', () {
    final up = [
      for (var i = 1; i <= 5; i++) ev('session:$i', 'course_session', DateTime.utc(2026, 12, 15 + i, 9).toIso8601String(), DateTime.utc(2026, 12, 15 + i, 10).toIso8601String(),
          status: i == 2 ? 'declined' : null),
    ];
    expect(teacherComingUp(up).map((e) => e.id).toList(), ['session:1', 'session:3', 'session:4']);
  });

  test('the real teacher payload: today[] (with teaching_today[] merged by id) and upcoming[]', () {
    final raw = jsonDecode(File('test/fixtures/payloads/me_home_teacher.json').readAsStringSync()) as Map<String, dynamic>;
    final p = Map<String, dynamic>.from(raw['payload'] as Map);
    final x = TeacherHomeExtra.fromJson(p);
    final expected = (p['today'] as List).where((e) => (e as Map)['my_status'] != 'declined').length;
    expect(x.today, isNotNull);
    expect(teacherTodayFacts(x.today).count, expected);
    expect(x.upcoming, hasLength((p['upcoming'] as List).length));
    // only teaching_today[] (no today[]): still counted
    final only = TeacherHomeExtra.fromJson({'teaching_today': p['teaching_today']});
    expect(only.today, hasLength((p['teaching_today'] as List).length));
  });
}
