// lib/features/home/student/schedule/day_plan_data.dart — the day planner's input from /me/home, and what the
// student set on this device (home v2).
//
//   dayPlanDataOf(home, now)   MeHome → ScheduleInput (plain values) + the fixed events' real instants. The server's
//                              `planner` block is read when it is there (remaining lessons with their minutes, the
//                              exams of the next 14 days, today's game minutes); an older server gives the calendar
//                              events and ONE next lesson per unfinished course (30 minutes), which is still a plan.
//   DayPlanStore               the done marks of today, the conflict choices and the daily budget, on this device,
//                              per account. A new day starts with no done marks. Tests pass MemoryDayPlanStore.
//   planItemKey(item)          a line's stable id (the done marks are stored by it).
//
// No request here: the home stays ONE call.
library;

import 'dart:convert';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:shared_preferences/shared_preferences.dart';

import 'day_planner.dart';

/// A lesson with no known length counts as this many minutes.
const int kPlanDefaultLesson = 30;

/// The hours a student may pick for a day.
const List<int> kPlanBudgetChoices = [60, 120, 180, 240, 300, 360, 480];

class DayPlanData {
  const DayPlanData({required this.input, this.startsUtc = const {}, this.serverBudget});

  /// Today, the fixed events, the courses and the exams (budget and choices are the store's).
  final ScheduleInput input;

  /// A fixed event's or an exam's real start (UTC) by its id: the clock on its line is drawn by AppTime.
  final Map<String, DateTime> startsUtc;

  /// The budget kept on the account (`planner.daily_minutes`), null when the student never set one.
  final int? serverBudget;
}

String _name(Map<String, dynamic> m) {
  final ar = '${m['title'] ?? m['name_ar'] ?? m['name'] ?? ''}'.trim();
  final en = '${m['title_en'] ?? m['name_en'] ?? ''}'.trim();
  return AppConfig.lang == 'ar' ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar);
}

PlanKind _kindOf(CalEvent e) {
  final k = '${e.kind ?? ''} ${e.source}'.toLowerCase();
  if (k.contains('exam')) return PlanKind.exam;
  if (e.meetingId != null || k.contains('meeting') || k.contains('appointment')) return PlanKind.meeting;
  return PlanKind.live;
}

/// The planner's input from the home payload. [nowUtc] is UTC; the plan's days are the platform zone's.
DayPlanData dayPlanDataOf(MeHome home, DateTime nowUtc) {
  final today = AppTime.toZone(nowUtc);
  final starts = <String, DateTime>{};
  final fixed = <PlanFixed>[];
  final exams = <PlanExam>[];
  final seen = <String>{};
  for (final e in [...home.today, ...home.upcoming]) {
    final id = '${e.source}:${e.id}';
    if (e.cancelled || e.declined || !seen.add(id)) continue;
    final kind = _kindOf(e);
    starts[id] = e.start;
    final start = AppTime.toZone(e.start), end = AppTime.toZone(e.end);
    if (kind == PlanKind.exam) {
      exams.add(PlanExam(id: id, title: e.title, start: start, minutes: end.difference(start).inMinutes.clamp(5, 600), courseId: e.courseId));
    } else {
      fixed.add(PlanFixed(id: id, kind: kind, title: e.title, start: start, end: end, courseId: e.courseId));
    }
  }

  final raw = home.raw['planner'];
  final planner = raw is Map ? Map<String, dynamic>.from(raw) : null;
  final courses = <PlanCourse>[];
  if (planner != null) {
    for (final m in meHomeMapList(planner['courses'])) {
      final lessons = [
        for (final l in meHomeMapList(m['remaining']))
          PlanLesson(id: meHomeInt(l['id']), title: _name(l), minutes: meHomeInt(l['minutes'], kPlanDefaultLesson).clamp(kPlanMinSlot, 600)),
      ];
      if (lessons.isNotEmpty) courses.add(PlanCourse(id: meHomeInt(m['id']), title: _name(m), remaining: lessons));
    }
    for (final m in meHomeMapList(planner['exams'])) {
      final at = DateTime.tryParse('${m['start'] ?? ''}');
      if (at == null) continue;
      final utc = at.isUtc ? at : DateTime.utc(at.year, at.month, at.day, at.hour, at.minute, at.second);
      final xid = 'exam:${m['id']}';
      if (starts.containsKey(xid)) continue;
      starts[xid] = utc;
      exams.add(PlanExam(
        id: xid,
        title: _name(m),
        start: AppTime.toZone(utc),
        minutes: meHomeInt(m['minutes'], 60).clamp(5, 600),
        courseId: m['course_id'] == null ? null : meHomeInt(m['course_id']),
        gateLessonId: m['gate_lesson_id'] == null ? null : meHomeInt(m['gate_lesson_id']),
      ));
    }
  }
  // one next lesson for a course the planner did not list: an older server (no planner), or a course whose next
  // lecture has nothing to tick off yet (a live session, a lesson without material) and is still what comes next
  {
    for (final x in home.coursesProgress) {
      if (x.progress >= 100 || courses.any((c) => c.id == x.courseId)) continue;
      if (planner != null && x.nextLecture == null) continue;
      final course = AppConfig.lang == 'ar' ? x.nameAr : x.nameEn;
      final next = (x.nextLecture?.name ?? '').trim();
      final mins = x.nextLecture?.durationMinutes ?? 0;
      courses.add(PlanCourse(
        id: x.courseId,
        title: course,
        remaining: [PlanLesson(id: x.nextLecture?.id ?? -x.courseId, title: next.isNotEmpty ? next : course, minutes: mins > 0 ? mins.clamp(kPlanMinSlot, 600) : kPlanDefaultLesson)],
      ));
    }
  }
  // "continue where you left off": the course opened last (the payload's order), when it still has a lesson
  final cont = home.coursesProgress.where((x) => courses.any((c) => c.id == x.courseId)).firstOrNull?.courseId;
  return DayPlanData(
    input: ScheduleInput(
      today: today,
      fixed: fixed,
      courses: courses,
      exams: exams,
      continueCourseId: cont,
      gamesDoneToday: planner == null ? 0 : meHomeInt(planner['games_minutes_today']),
    ),
    startsUtc: starts,
    serverBudget: planner != null && planner['daily_minutes'] is num ? (planner['daily_minutes'] as num).round() : null,
  );
}

/// Keeps the daily budget on the account (PATCH /me/ui-prefs merges the key, the display blob stays). True when taken.
Future<bool> pushPlanBudget(int minutes) async {
  await ApiClient().patch('/api/v1/me/ui-prefs', body: {
    'prefs': {'daily_study_minutes': minutes},
  });
  return true;
}

/// A line's stable id: the event, the lesson (a part of a long lesson is the lesson) or the game.
String planItemKey(PlanItem i) => switch (i.kind) {
      PlanKind.game => 'game',
      PlanKind.lesson => 'lesson:${i.courseId ?? 0}:${i.lessonId ?? i.title}',
      _ => '${i.kind.name}:${i.refId ?? i.title}',
    };

/// What the student set on this device.
class DayPlanPrefs {
  const DayPlanPrefs({this.day = '', this.done = const {}, this.choices = const {}, this.budget = kPlanDefaultBudget, this.dirty = false});

  /// yyyy-mm-dd of [done]: another day starts clean.
  final String day;
  final Set<String> done;

  /// conflict id → option id.
  final Map<String, String> choices;
  final int budget;

  /// [budget] was changed here and the account does not hold it yet (offline): this device's value wins until it does.
  final bool dirty;

  DayPlanPrefs copyWith({String? day, Set<String>? done, Map<String, String>? choices, int? budget, bool? dirty}) => DayPlanPrefs(
      day: day ?? this.day, done: done ?? this.done, choices: choices ?? this.choices, budget: budget ?? this.budget, dirty: dirty ?? this.dirty);

  /// These prefs on [day]: yesterday's done marks are dropped.
  DayPlanPrefs onDay(String day) => day == this.day ? this : copyWith(day: day, done: const {});

  Map<String, dynamic> toJson() => {'day': day, 'done': done.toList(), 'choices': choices, 'budget': budget, if (dirty) 'dirty': true};

  static DayPlanPrefs fromJson(Object? j) {
    if (j is! Map) return const DayPlanPrefs();
    final b = j['budget'];
    return DayPlanPrefs(
      day: '${j['day'] ?? ''}',
      done: {for (final x in (j['done'] is List ? j['done'] as List : const [])) '$x'},
      choices: {for (final e in (j['choices'] is Map ? j['choices'] as Map : const {}).entries) '${e.key}': '${e.value}'},
      budget: (b is num ? b.round() : kPlanDefaultBudget).clamp(kPlanMinSlot, kPlanMaxBudget),
      dirty: j['dirty'] == true,
    );
  }
}

String planDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

abstract class DayPlanStore {
  Future<DayPlanPrefs> load();
  Future<void> save(DayPlanPrefs prefs);
}

class MemoryDayPlanStore implements DayPlanStore {
  MemoryDayPlanStore([this.prefs = const DayPlanPrefs()]);
  DayPlanPrefs prefs;
  @override
  Future<DayPlanPrefs> load() async => prefs;
  @override
  Future<void> save(DayPlanPrefs p) async => prefs = p;
}

/// On this device, one entry per account ([userKey]: the user's id).
class DeviceDayPlanStore implements DayPlanStore {
  const DeviceDayPlanStore(this.userKey);
  final String userKey;
  String get _key => 'hv2.day_plan.$userKey';

  @override
  Future<DayPlanPrefs> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      return raw == null ? const DayPlanPrefs() : DayPlanPrefs.fromJson(jsonDecode(raw));
    } catch (_) {
      return const DayPlanPrefs();
    }
  }

  @override
  Future<void> save(DayPlanPrefs p) async {
    try {
      // old choices never pile up: the newest 40 stay
      final keep = p.choices.length <= 40 ? p.choices : Map.fromEntries(p.choices.entries.skip(p.choices.length - 40));
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(p.copyWith(choices: keep).toJson()));
    } catch (_) {/* a full or missing store only loses the marks */}
  }
}
