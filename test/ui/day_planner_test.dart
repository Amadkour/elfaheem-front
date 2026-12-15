// The student's smart day (home v2): the pure planner. Budget, exam deadlines, fixed events, conflicts.
import 'package:flutter_education_app/features/home/student/schedule/day_planner.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 12, 9);
DateTime _at(int day, int h, [int m = 0]) => DateTime(2026, 12, 9 + day, h, m);

PlanCourse _course(int id, List<int> minutes) => PlanCourse(
      id: id,
      title: 'course $id',
      remaining: [for (var i = 0; i < minutes.length; i++) PlanLesson(id: id * 100 + i, title: 'c$id lesson $i', minutes: minutes[i])],
    );

PlanFixed _live(String id, int day, int h, int minutes) =>
    PlanFixed(id: id, kind: PlanKind.live, title: id, start: _at(day, h), end: _at(day, h).add(Duration(minutes: minutes)));

PlanFixed _meeting(String id, int day, int h, int minutes) =>
    PlanFixed(id: id, kind: PlanKind.meeting, title: id, start: _at(day, h), end: _at(day, h).add(Duration(minutes: minutes)));

void main() {
  group('budget', () {
    test('a day never holds more than the budget, on every day of two weeks', () {
      final input = ScheduleInput(
        today: _today,
        fixed: [_live('l1', 0, 17, 60), _meeting('m1', 2, 18, 45), _live('l2', 5, 17, 90)],
        courses: [_course(1, List.filled(30, 45)), _course(2, List.filled(20, 35))],
        continueCourseId: 2,
      );
      for (var d = 0; d < 14; d++) {
        final plan = generateSchedule(input, _at(d, 0));
        expect(plan.usedMinutes, lessThanOrEqualTo(plan.budgetMinutes), reason: 'day $d');
        expect(plan.items.fold<int>(0, (a, i) => a + i.minutes), lessThanOrEqualTo(plan.budgetMinutes), reason: 'day $d');
      }
    });

    test('the student\'s own number is the budget', () {
      final input = ScheduleInput(today: _today, budgetMinutes: 60, courses: [_course(1, List.filled(10, 25))]);
      final plan = generateSchedule(input, _today);
      expect(plan.budgetMinutes, 60);
      expect(plan.studyMinutes, 50);
      expect(plan.usedMinutes, lessThanOrEqualTo(60));
    });

    test('games take only what is left, up to the cap, and less after playing', () {
      final one = generateSchedule(ScheduleInput(today: _today, courses: [_course(1, [30])]), _today);
      expect(one.items.last.kind, PlanKind.game);
      expect(one.items.last.minutes, kPlanGamesCap);
      final played = generateSchedule(ScheduleInput(today: _today, courses: [_course(1, [30])], gamesDoneToday: 20), _today);
      expect(played.items.last.minutes, 10);
      final full = generateSchedule(ScheduleInput(today: _today, budgetMinutes: 60, courses: [_course(1, [30, 30, 30])]), _today);
      expect(full.items.any((i) => i.kind == PlanKind.game), isFalse);
    });

    test('"continue where you left off" opens the day\'s study', () {
      final input = ScheduleInput(today: _today, courses: [_course(1, [40, 40]), _course(2, [30, 30])], continueCourseId: 2);
      final study = generateSchedule(input, _today).items.where((i) => i.kind == PlanKind.lesson).toList();
      expect(study.first.isContinue, isTrue);
      expect(study.first.courseId, 2);
      expect(study.where((i) => i.isContinue), hasLength(1));
    });

    test('a missed day rolls over: tomorrow starts from what is still not done', () {
      final courses = [_course(1, [60, 60, 60, 60, 60, 60])];
      final todayPlan = generateSchedule(ScheduleInput(today: _today, courses: courses), _today);
      // nothing was done: the same list, one day later
      final next = generateSchedule(ScheduleInput(today: _at(1, 0), courses: courses), _at(1, 0));
      expect(next.items.where((i) => i.kind == PlanKind.lesson).map((i) => i.lessonId), todayPlan.items.where((i) => i.kind == PlanKind.lesson).map((i) => i.lessonId));
    });

    test('a lesson longer than a whole day is split, never dropped', () {
      final input = ScheduleInput(today: _today, budgetMinutes: 60, courses: [_course(1, [150])]);
      final a = generateSchedule(input, _today), b = generateSchedule(input, _at(1, 0)), c = generateSchedule(input, _at(2, 0));
      expect([a.studyMinutes, b.studyMinutes, c.studyMinutes], [60, 60, 30]);
      expect(a.items.first.part, isTrue);
    });
  });

  group('exam deadline', () {
    test('every lesson an exam needs is placed on a day before it', () {
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(3, 10), minutes: 60, courseId: 1);
      final input = ScheduleInput(today: _today, courses: [_course(2, List.filled(20, 60)), _course(1, List.filled(8, 60))], exams: [exam], continueCourseId: 2);
      final placed = <int>{};
      for (var d = 0; d < 3; d++) {
        final plan = generateSchedule(input, _at(d, 0));
        expect(plan.conflicts, isEmpty);
        placed.addAll(plan.items.where((i) => i.forExamId == 'e1').map((i) => i.lessonId!));
      }
      expect(placed, {for (var i = 0; i < 8; i++) 100 + i});
      final examDay = generateSchedule(input, _at(3, 0));
      expect(examDay.items.first.kind, PlanKind.exam);
      expect(examDay.items.where((i) => i.forExamId == 'e1'), isEmpty);
    });

    test('the earliest exam is served first', () {
      final input = ScheduleInput(
        today: _today,
        budgetMinutes: 120,
        courses: [_course(1, [60, 60]), _course(2, [60, 60])],
        exams: [
          PlanExam(id: 'late', title: 'late', start: _at(4, 10), minutes: 30, courseId: 1),
          PlanExam(id: 'soon', title: 'soon', start: _at(1, 10), minutes: 30, courseId: 2),
        ],
      );
      final plan = generateSchedule(input, _today);
      expect(plan.items.where((i) => i.kind == PlanKind.lesson).map((i) => i.forExamId), ['soon', 'soon']);
    });

    test('only the lessons up to the exam\'s gate lesson are needed', () {
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(1, 10), minutes: 30, courseId: 1, gateLessonId: 101);
      final input = ScheduleInput(today: _today, budgetMinutes: 120, courses: [_course(1, [60, 60, 60, 60])], exams: [exam]);
      final plan = generateSchedule(input, _today);
      expect(plan.conflicts, isEmpty);
      expect(plan.items.where((i) => i.forExamId == 'e1').map((i) => i.lessonId), [100, 101]);
    });

    test('not enough time: a conflict with a recommended raise and its reason; one tap fixes the plan', () {
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(2, 10), minutes: 60, courseId: 1);
      final input = ScheduleInput(today: _today, budgetMinutes: 60, courses: [_course(1, [60, 60, 60])], exams: [exam]);
      final plan = generateSchedule(input, _today);
      final c = plan.conflicts.single;
      expect(c.kind, PlanConflictKind.examTight);
      expect(c.missingUnits, 1);
      expect(c.days, 2);
      expect(c.recommended.kind, PlanOptionKind.raise);
      expect(c.recommended.reason!.code, PlanReasonCode.examSoon);
      expect(c.recommended.reason!.days, 2);
      expect(c.recommended.reason!.units, 1);
      expect(c.options.map((o) => o.kind), [PlanOptionKind.raise, PlanOptionKind.keep]);

      final fixedInput = ScheduleInput(today: _today, budgetMinutes: 60, courses: input.courses, exams: [exam], choices: {c.id: c.recommended.id});
      final placed = <int>{};
      for (var d = 0; d < 2; d++) {
        final p = generateSchedule(fixedInput, _at(d, 0));
        expect(p.conflicts, isEmpty);
        expect(p.budgetMinutes, 60 + c.recommended.minutes);
        expect(p.usedMinutes, lessThanOrEqualTo(p.budgetMinutes));
        placed.addAll(p.items.where((i) => i.kind == PlanKind.lesson).map((i) => i.lessonId!));
      }
      expect(placed, {100, 101, 102});
    });

    test('keeping the hours turns the conflict into a warning', () {
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(2, 10), minutes: 60, courseId: 1);
      final plan = generateSchedule(
        ScheduleInput(today: _today, budgetMinutes: 60, courses: [_course(1, [60, 60, 60])], exams: [exam], choices: {planExamId('e1'): 'keep'}),
        _today,
      );
      expect(plan.conflicts, isEmpty);
      expect(plan.warnings.single.code, PlanWarningCode.examShort);
      expect(plan.budgetMinutes, 60);
    });

    test('no number of hours fits: "keep" is the recommended option and says why', () {
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(1, 10), minutes: 60, courseId: 1);
      final plan = generateSchedule(ScheduleInput(today: _today, courses: [_course(1, List.filled(30, 60))], exams: [exam]), _today);
      final c = plan.conflicts.single;
      expect(c.options.map((o) => o.kind), [PlanOptionKind.keep]);
      expect(c.recommended.reason!.code, PlanReasonCode.noRoom);
    });

    test('an exam today with lessons not done is a warning, not a plan change', () {
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(0, 18), minutes: 60, courseId: 1);
      final plan = generateSchedule(ScheduleInput(today: _today, courses: [_course(1, [60])], exams: [exam]), _today);
      expect(plan.conflicts, isEmpty);
      expect(plan.warnings.single.code, PlanWarningCode.examToday);
    });
  });

  group('fixed events', () {
    test('a fixed event keeps its time and its place whatever else is in the day', () {
      final live = _live('l1', 0, 17, 60);
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(0, 10), minutes: 90, courseId: 9);
      final plan = generateSchedule(ScheduleInput(today: _today, fixed: [live], exams: [exam], courses: [_course(1, List.filled(20, 60))]), _today);
      final fixed = plan.items.where((i) => i.isFixed).toList();
      expect(fixed.map((i) => i.refId), ['e1', 'l1']);
      expect(fixed[0].start, exam.start);
      expect(fixed[0].end, exam.start.add(const Duration(minutes: 90)));
      expect(fixed[1].start, live.start);
      expect(fixed[1].end, live.end);
      expect(plan.usedMinutes, lessThanOrEqualTo(plan.budgetMinutes));
    });

    test('fixed events longer than the budget stay, with a warning and no study on top', () {
      final plan = generateSchedule(
        ScheduleInput(today: _today, budgetMinutes: 60, fixed: [_live('l1', 0, 10, 90)], courses: [_course(1, [30])]),
        _today,
      );
      expect(plan.items.map((i) => i.kind), [PlanKind.live]);
      expect(plan.warnings.single.code, PlanWarningCode.fixedOverBudget);
      expect(plan.warnings.single.minutes, 30);
    });

    test('two overlapping events: a conflict, the higher rank recommended with its reason, nothing moved', () {
      final live = _live('l1', 0, 17, 60), meeting = _meeting('m1', 0, 17, 30);
      final input = ScheduleInput(today: _today, fixed: [meeting, live]);
      final plan = generateSchedule(input, _today);
      final c = plan.conflicts.single;
      expect(c.kind, PlanConflictKind.overlap);
      expect(c.options, hasLength(2));
      expect(c.recommended.refId, 'l1');
      expect(c.recommended.reason!.code, PlanReasonCode.liveFirst);
      // both stay at their own time until the student chooses
      expect(plan.items.where((i) => i.isFixed).map((i) => (i.refId, i.start)).toSet(), {('l1', live.start), ('m1', meeting.start)});

      final chosen = generateSchedule(ScheduleInput(today: _today, fixed: [meeting, live], choices: {c.id: 'attend:m1'}), _today);
      expect(chosen.conflicts, isEmpty);
      expect(chosen.items.where((i) => i.isFixed).single.refId, 'm1');
      expect(chosen.items.where((i) => i.isFixed).single.start, meeting.start);
    });

    test('an exam outranks a lecture; the same kind goes to the one that starts first', () {
      final exam = PlanExam(id: 'e1', title: 'exam', start: _at(0, 17), minutes: 60);
      final a = generateSchedule(ScheduleInput(today: _today, fixed: [_live('l1', 0, 17, 60)], exams: [exam]), _today).conflicts.single;
      expect(a.recommended.refId, 'e1');
      expect(a.recommended.reason!.code, PlanReasonCode.examFirst);
      final b = generateSchedule(ScheduleInput(today: _today, fixed: [_live('l2', 0, 18, 60), _live('l1', 0, 17, 90)]), _today).conflicts.single;
      expect(b.recommended.refId, 'l1');
      expect(b.recommended.reason!.code, PlanReasonCode.startsFirst);
    });

    test('every conflict has exactly one recommended option, and it carries a reason', () {
      final input = ScheduleInput(
        today: _today,
        budgetMinutes: 60,
        fixed: [_live('l1', 0, 17, 60), _meeting('m1', 0, 17, 30)],
        courses: [_course(1, [60, 60, 60, 60])],
        exams: [PlanExam(id: 'e1', title: 'exam', start: _at(2, 10), minutes: 60, courseId: 1)],
      );
      final plan = generateSchedule(input, _today);
      expect(plan.conflicts, hasLength(2));
      for (final c in plan.conflicts) {
        expect(c.options.where((o) => o.recommended), hasLength(1), reason: c.id);
        expect(c.recommended.reason, isNotNull, reason: c.id);
      }
    });
  });

  test('overlapping minutes are counted once', () {
    expect(planUnionMinutes([_live('a', 0, 10, 60), _live('b', 0, 10, 30), _live('c', 0, 12, 30)]), 90);
  });
}
