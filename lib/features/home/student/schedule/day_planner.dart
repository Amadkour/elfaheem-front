// The student's smart day: ONE pure function, no widgets, no clock, no network.
//
//   generateSchedule(input, date) -> SchedulePlan { items, conflicts, warnings }
//
// Rules (the owner's brief, home v2):
//   1. Fixed events (exam, live lecture, meeting) keep their time. They are NEVER moved. Two that overlap are a
//      conflict the student settles by choosing which one to attend; the other stays in the calendar, only
//      leaves this plan.
//   2. The lessons an exam needs are placed on the days BEFORE it, earliest exam first.
//   3. The rest of the day's budget is filled with the remaining lessons, starting from the course the student
//      was in ("continue where you left off": the first study item of the day).
//   4. Games take what is left, up to a small daily cap.
//   5. A day never holds more than its budget (default 4 h, the student's own number from the profile). The one
//      exception is a day whose FIXED events alone are longer than the budget: they stay (rule 1) and the plan
//      says so in a warning.
//
// A missed day needs no special case: the plan is built again every day from the lessons that are still not
// done, so what was missed flows to the next days.
//
// Texts are not made here. A conflict carries a reason CODE and its numbers (PlanReason); the card turns it into
// a sentence in the app's language.
import 'dart:math' as math;

/// The default daily budget (minutes), the cap on games in one day, and the least a lesson part or a game slot
/// may be (shorter leftovers stay empty).
const int kPlanDefaultBudget = 240, kPlanGamesCap = 30, kPlanMinSlot = 5;

/// A day can be raised to this at most when an exam needs more time.
const int kPlanMaxBudget = 12 * 60;

enum PlanKind { exam, live, meeting, lesson, game }

/// An event with a fixed time. [start] and [end] are wall-clock times in the student's zone.
class PlanFixed {
  const PlanFixed({required this.id, required this.kind, required this.title, required this.start, required this.end, this.courseId});
  final String id;
  final PlanKind kind;
  final String title;
  final DateTime start, end;
  final int? courseId;
  int get minutes => math.max(0, end.difference(start).inMinutes);
}

/// One lesson that is not done yet.
class PlanLesson {
  const PlanLesson({required this.id, required this.title, required this.minutes});
  final int id;
  final String title;
  final int minutes;
}

/// A course with its remaining lessons, in teaching order.
class PlanCourse {
  const PlanCourse({required this.id, required this.title, required this.remaining});
  final int id;
  final String title;
  final List<PlanLesson> remaining;
}

/// An exam and what it needs: the course's remaining lessons up to [gateLessonId] (all of them when null).
class PlanExam {
  const PlanExam({required this.id, required this.title, required this.start, required this.minutes, this.courseId, this.gateLessonId});
  final String id;
  final String title;
  final DateTime start;
  final int minutes;
  final int? courseId, gateLessonId;
}

class ScheduleInput {
  const ScheduleInput({
    required this.today,
    this.budgetMinutes = kPlanDefaultBudget,
    this.fixed = const [],
    this.courses = const [],
    this.exams = const [],
    this.continueCourseId,
    this.gamesCapMinutes = kPlanGamesCap,
    this.gamesDoneToday = 0,
    this.choices = const {},
  });

  /// The student's today (only the date part is read).
  final DateTime today;
  final int budgetMinutes;

  /// Live lectures and meetings (and exams that are already calendar events: give those in [exams], not here).
  final List<PlanFixed> fixed;
  final List<PlanCourse> courses;
  final List<PlanExam> exams;

  /// The course of "continue where you left off".
  final int? continueCourseId;
  final int gamesCapMinutes, gamesDoneToday;

  /// What the student already chose: conflict id -> option id.
  final Map<String, String> choices;
}

/// One line of the day.
class PlanItem {
  const PlanItem({
    required this.kind,
    required this.title,
    required this.minutes,
    this.subtitle,
    this.start,
    this.end,
    this.courseId,
    this.lessonId,
    this.refId,
    this.isContinue = false,
    this.forExamId,
    this.part = false,
  });
  final PlanKind kind;
  final String title;
  final String? subtitle;
  final int minutes;

  /// Set on fixed events only.
  final DateTime? start, end;
  final int? courseId, lessonId;

  /// The fixed event's or the exam's id.
  final String? refId;

  /// The "continue where you left off" lesson.
  final bool isContinue;

  /// The exam this lesson is placed for.
  final String? forExamId;

  /// A part of a lesson longer than a whole day.
  final bool part;
  bool get isFixed => kind == PlanKind.exam || kind == PlanKind.live || kind == PlanKind.meeting;
}

enum PlanReasonCode {
  /// An exam outranks a lecture or a meeting.
  examFirst,

  /// A live lecture outranks a meeting.
  liveFirst,

  /// Same kind: the one that starts first.
  startsFirst,

  /// "The exam is in [days] days and [units] lessons are left."
  examSoon,

  /// No number of hours fits before the exam.
  noRoom,
}

class PlanReason {
  const PlanReason(this.code, {this.days = 0, this.units = 0, this.minutes = 0});
  final PlanReasonCode code;
  final int days, units, minutes;
}

class PlanOption {
  const PlanOption({required this.id, required this.kind, this.recommended = false, this.reason, this.refId, this.minutes = 0});
  final String id;
  final PlanOptionKind kind;
  final bool recommended;

  /// Set on the recommended option.
  final PlanReason? reason;

  /// attend: the event to attend.
  final String? refId;

  /// raise: minutes added to each day before the exam.
  final int minutes;
}

enum PlanOptionKind { attend, raise, keep }

enum PlanConflictKind { overlap, examTight }

class PlanConflict {
  const PlanConflict({required this.id, required this.kind, required this.options, this.refIds = const [], this.missingUnits = 0, this.missingMinutes = 0, this.days = 0});
  final String id;
  final PlanConflictKind kind;
  final List<PlanOption> options;

  /// overlap: the two events. examTight: the exam.
  final List<String> refIds;
  final int missingUnits, missingMinutes, days;
  PlanOption get recommended => options.firstWhere((o) => o.recommended);
}

enum PlanWarningCode {
  /// The day's fixed events alone are longer than the budget.
  fixedOverBudget,

  /// An exam is today and lessons it needs are not done.
  examToday,

  /// The student chose to keep the hours: some lessons will not be done before the exam.
  examShort,
}

class PlanWarning {
  const PlanWarning(this.code, {this.refId, this.units = 0, this.minutes = 0});
  final PlanWarningCode code;
  final String? refId;
  final int units, minutes;
}

class SchedulePlan {
  const SchedulePlan({required this.items, required this.conflicts, required this.warnings, required this.budgetMinutes, required this.usedMinutes});
  final List<PlanItem> items;
  final List<PlanConflict> conflicts;
  final List<PlanWarning> warnings;

  /// The day's budget (with what an accepted "raise" added) and what the plan uses of it.
  final int budgetMinutes, usedMinutes;
  int get studyMinutes => items.where((i) => i.kind == PlanKind.lesson).fold(0, (a, i) => a + i.minutes);
  int get freeMinutes => math.max(0, budgetMinutes - usedMinutes);
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
// whole days from today to d (rounded: a daylight-saving day is 23 or 25 hours long)
int _idx(DateTime today, DateTime d) => (_day(d).difference(_day(today)).inHours / 24).round();

int _rank(PlanKind k) => switch (k) { PlanKind.exam => 0, PlanKind.live => 1, PlanKind.meeting => 2, _ => 3 };

/// The id of the conflict between two overlapping events.
String planOverlapId(String a, String b) => a.compareTo(b) <= 0 ? 'overlap:$a|$b' : 'overlap:$b|$a';

/// The id of an exam's "not enough time" conflict.
String planExamId(String examId) => 'exam:$examId';

/// Minutes covered by [events], overlaps counted once.
int planUnionMinutes(Iterable<PlanFixed> events) {
  final list = events.where((e) => e.end.isAfter(e.start)).toList()..sort((a, b) => a.start.compareTo(b.start));
  var total = 0;
  DateTime? s, e;
  for (final f in list) {
    if (e == null || f.start.isAfter(e)) {
      if (s != null) total += e!.difference(s).inMinutes;
      s = f.start;
      e = f.end;
    } else if (f.end.isAfter(e)) {
      e = f.end;
    }
  }
  if (s != null) total += e!.difference(s).inMinutes;
  return total;
}

class _Slot {
  _Slot(this.course, this.lesson) : left = lesson.minutes;
  final PlanCourse course;
  final PlanLesson lesson;
  int left;

  /// The day index of the earliest exam that needs this lesson, and that exam.
  int? deadline;
  String? examId;

  /// The day the lesson's last minute is placed (null = not placed inside the horizon).
  int? doneDay;
}

class _Sim {
  final Map<int, List<PlanItem>> study = {};
  final Map<int, int> studyMinutes = {};
}

/// Every fixed event of the input, exams included, with the ones the student chose to skip removed.
List<PlanFixed> _fixedOf(ScheduleInput input) {
  final all = <PlanFixed>[
    ...input.fixed,
    for (final e in input.exams)
      PlanFixed(id: e.id, kind: PlanKind.exam, title: e.title, start: e.start, end: e.start.add(Duration(minutes: e.minutes)), courseId: e.courseId),
  ];
  final dropped = <String>{};
  for (var i = 0; i < all.length; i++) {
    for (var j = i + 1; j < all.length; j++) {
      final a = all[i], b = all[j];
      if (!(a.start.isBefore(b.end) && b.start.isBefore(a.end))) continue;
      final pick = input.choices[planOverlapId(a.id, b.id)];
      if (pick == 'attend:${a.id}') dropped.add(b.id);
      if (pick == 'attend:${b.id}') dropped.add(a.id);
    }
  }
  return [for (final f in all) if (!dropped.contains(f.id)) f];
}

List<_Slot> _slotsOf(ScheduleInput input) {
  final slots = <_Slot>[for (final c in input.courses) for (final l in c.remaining) if (l.minutes > 0) _Slot(c, l)];
  final exams = [...input.exams]..sort((a, b) => a.start.compareTo(b.start));
  for (final e in exams) {
    if (e.courseId == null) continue;
    final d = _idx(input.today, e.start);
    if (d < 0) continue;
    final own = slots.where((s) => s.course.id == e.courseId).toList();
    var until = own.length;
    if (e.gateLessonId != null) {
      final g = own.indexWhere((s) => s.lesson.id == e.gateLessonId);
      until = g < 0 ? 0 : g + 1; // the gate lesson is done already: nothing of this course is needed
    }
    for (final s in own.take(until)) {
      if (s.deadline == null || d < s.deadline!) {
        s.deadline = d;
        s.examId = e.id;
      }
    }
  }
  return slots;
}

_Sim _simulate(ScheduleInput input, List<PlanFixed> fixed, List<_Slot> slots, Map<int, int> extra, int horizon) {
  final sim = _Sim();
  final order = <int>[for (final c in input.courses) c.id];
  for (var d = 0; d <= horizon; d++) {
    final budget = input.budgetMinutes + (extra[d] ?? 0);
    var cap = math.max(0, budget - planUnionMinutes(fixed.where((f) => _idx(input.today, f.start) == d)));
    final items = <PlanItem>[];
    void take(_Slot s, {required bool forExam}) {
      final whole = s.left <= cap;
      final m = whole ? s.left : cap;
      items.add(PlanItem(
        kind: PlanKind.lesson,
        title: s.lesson.title,
        subtitle: s.course.title,
        minutes: m,
        courseId: s.course.id,
        lessonId: s.lesson.id,
        isContinue: s.course.id == input.continueCourseId && !items.any((i) => i.isContinue),
        forExamId: forExam ? s.examId : null,
        part: !whole || s.left != s.lesson.minutes,
      ));
      s.left -= m;
      cap -= m;
      if (s.left == 0) s.doneDay = d;
    }

    // a course's lessons go in order: only its first unfinished lesson can be taken
    _Slot? head(int courseId) {
      for (final s in slots) {
        if (s.course.id == courseId && s.left > 0) return s;
      }
      return null;
    }

    bool fits(_Slot s) => s.left <= cap || (s.lesson.minutes > budget && cap >= kPlanMinSlot);

    // 1. what an exam needs, earliest exam first
    final urgent = order.where((id) => (head(id)?.deadline ?? -1) > d).toList()
      ..sort((a, b) => head(a)!.deadline!.compareTo(head(b)!.deadline!));
    for (final id in urgent) {
      for (var s = head(id); s != null && (s.deadline ?? -1) > d && fits(s); s = head(id)) {
        take(s, forExam: true);
      }
    }
    // 2. the rest, from the course the student was in
    final rest = [...order]..sort((a, b) => (a == input.continueCourseId ? 0 : 1).compareTo(b == input.continueCourseId ? 0 : 1));
    for (final id in rest) {
      for (var s = head(id); s != null && fits(s); s = head(id)) {
        take(s, forExam: (s.deadline ?? -1) > d);
      }
    }
    sim.study[d] = items;
    sim.studyMinutes[d] = items.fold(0, (a, i) => a + i.minutes);
  }
  return sim;
}

/// What an exam still misses: its lessons that are not finished on a day before it.
(int units, int minutes) _missing(List<_Slot> slots, String examId, int examDay) {
  var units = 0, minutes = 0;
  for (final s in slots) {
    if (s.examId != examId) continue;
    if (s.doneDay == null || s.doneDay! >= examDay) {
      units++;
      minutes += s.left > 0 ? s.left : s.lesson.minutes;
    }
  }
  return (units, minutes);
}

int _round5(int m) => ((m + 4) ~/ 5) * 5;

/// The day of [date] for this student.
SchedulePlan generateSchedule(ScheduleInput input, DateTime date) {
  final target = _idx(input.today, date);
  final budget0 = input.budgetMinutes;
  if (target < 0) {
    return SchedulePlan(items: const [], conflicts: const [], warnings: const [], budgetMinutes: budget0, usedMinutes: 0);
  }
  final fixed = _fixedOf(input);
  final exams = [...input.exams]..sort((a, b) => a.start.compareTo(b.start));
  var horizon = target;
  for (final e in exams) {
    horizon = math.max(horizon, _idx(input.today, e.start));
  }
  horizon = math.min(horizon, 90);

  final extra = <int, int>{};
  final conflicts = <PlanConflict>[];
  final warnings = <PlanWarning>[];

  _Sim run() => _simulate(input, fixed, _slotsOf(input), extra, horizon);
  (int, int) missingOf(PlanExam e, int day) {
    final slots = _slotsOf(input);
    _simulate(input, fixed, slots, extra, horizon);
    return _missing(slots, e.id, day);
  }

  // exams that do not get their lessons in time, earliest first: an accepted "raise" changes the days before
  for (final e in exams) {
    final day = _idx(input.today, e.start);
    if (day < 0 || day > horizon || e.courseId == null) continue;
    final (units, minutes) = missingOf(e, day);
    if (units == 0) continue;
    if (day == 0) {
      if (target == 0) warnings.add(PlanWarning(PlanWarningCode.examToday, refId: e.id, units: units, minutes: minutes));
      continue;
    }
    // the smallest raise (per day, to the day before the exam) that gets every lesson in
    int? raise;
    final saved = Map<int, int>.from(extra);
    var add = _round5((minutes / day).ceil());
    for (var tries = 0; tries < 8; tries++) {
      var over = false;
      for (var d = 0; d < day; d++) {
        extra[d] = (saved[d] ?? 0) + add;
        if (budget0 + extra[d]! > kPlanMaxBudget) over = true;
      }
      if (over) break;
      final (left, leftMinutes) = missingOf(e, day);
      if (left == 0) {
        raise = add;
        break;
      }
      add += _round5((leftMinutes / day).ceil());
    }
    extra
      ..clear()
      ..addAll(saved);
    final id = planExamId(e.id);
    final choice = input.choices[id];
    if (choice == 'raise' && raise != null) {
      for (var d = 0; d < day; d++) {
        extra[d] = (extra[d] ?? 0) + raise;
      }
      continue;
    }
    if (choice == 'keep') {
      warnings.add(PlanWarning(PlanWarningCode.examShort, refId: e.id, units: units, minutes: minutes));
      continue;
    }
    conflicts.add(PlanConflict(
      id: id,
      kind: PlanConflictKind.examTight,
      refIds: [e.id],
      missingUnits: units,
      missingMinutes: minutes,
      days: day,
      options: [
        if (raise != null)
          PlanOption(id: 'raise', kind: PlanOptionKind.raise, minutes: raise, recommended: true, reason: PlanReason(PlanReasonCode.examSoon, days: day, units: units, minutes: raise)),
        PlanOption(
          id: 'keep',
          kind: PlanOptionKind.keep,
          recommended: raise == null,
          reason: raise == null ? PlanReason(PlanReasonCode.noRoom, days: day, units: units) : null,
        ),
      ],
    ));
  }

  // fixed events that overlap on the target day and are not settled yet
  final todays = fixed.where((f) => _idx(input.today, f.start) == target).toList()..sort((a, b) => a.start.compareTo(b.start));
  for (var i = 0; i < todays.length; i++) {
    for (var j = i + 1; j < todays.length; j++) {
      final a = todays[i], b = todays[j];
      if (!(a.start.isBefore(b.end) && b.start.isBefore(a.end))) continue;
      final first = _rank(a.kind) <= _rank(b.kind) ? a : b; // a starts first, so a tie goes to a
      final code = _rank(a.kind) == _rank(b.kind)
          ? PlanReasonCode.startsFirst
          : (first.kind == PlanKind.exam ? PlanReasonCode.examFirst : PlanReasonCode.liveFirst);
      conflicts.add(PlanConflict(
        id: planOverlapId(a.id, b.id),
        kind: PlanConflictKind.overlap,
        refIds: [a.id, b.id],
        options: [
          for (final f in [a, b])
            PlanOption(id: 'attend:${f.id}', kind: PlanOptionKind.attend, refId: f.id, recommended: identical(f, first), reason: identical(f, first) ? PlanReason(code) : null),
        ],
      ));
    }
  }

  final sim = run();
  final budget = budget0 + (extra[target] ?? 0);
  final fixedMinutes = planUnionMinutes(todays);
  if (fixedMinutes > budget) warnings.add(PlanWarning(PlanWarningCode.fixedOverBudget, minutes: fixedMinutes - budget));

  final study = [...?sim.study[target]];
  // "continue where you left off" opens the day's study
  final cont = study.indexWhere((i) => i.isContinue);
  if (cont > 0) study.insert(0, study.removeAt(cont));
  final studyMinutes = study.fold(0, (a, i) => a + i.minutes);
  final left = math.max(0, budget - fixedMinutes - studyMinutes);
  final gamesCap = math.max(0, input.gamesCapMinutes - (target == 0 ? input.gamesDoneToday : 0));
  final games = math.min(left, gamesCap);
  final items = <PlanItem>[
    for (final f in todays) PlanItem(kind: f.kind, title: f.title, minutes: f.minutes, start: f.start, end: f.end, courseId: f.courseId, refId: f.id),
    ...study,
    if (games >= kPlanMinSlot) PlanItem(kind: PlanKind.game, title: '', minutes: games),
  ];
  return SchedulePlan(
    items: items,
    conflicts: conflicts,
    warnings: warnings,
    budgetMinutes: budget,
    usedMinutes: fixedMinutes + studyMinutes + (games >= kPlanMinSlot ? games : 0),
  );
}
