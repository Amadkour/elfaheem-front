import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/engine_exams_section.dart' show EngineExamCard;
import 'package:flutter_education_app/features/exams/exam_consent_screen.dart' show ConsentBody;
import 'package:flutter_education_app/features/exams/exam_integrity.dart' show IntegrityDedupe;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show ExamResultBody;
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart'
    show ExamNavBar, ExamProgressBar, ExamQuestionCard, ExamQuestionGrid, ExamTimerChip;
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

Map<String, dynamic> _paperJson() => {
      'sections': [
        {
          'section_id': 1, 'title': 'Objective', 'mode': 'online', 'navigation': 'free', 'time_box_minutes': null,
          'questions': [
            {'question_id': 1, 'type': 'mcq_single', 'points': 2, 'body': {'prompt': '2+2?', 'options': [{'id': 'a', 'text': '3'}, {'id': 'b', 'text': '4'}]}, 'answer': null, 'save_seq': 0},
            {'question_id': 2, 'type': 'mcq_multi', 'points': 2, 'body': {'prompt': 'primes', 'options': [{'id': 'a', 'text': '2'}, {'id': 'b', 'text': '3'}, {'id': 'c', 'text': '4'}]}, 'answer': {'options': ['a']}, 'save_seq': 3},
            {'question_id': 3, 'type': 'fill_blank', 'points': 1, 'body': {'prompt': 'capital ___ of ___', 'blanks_count': 2}, 'answer': null, 'save_seq': 0},
          ],
        },
        {
          'section_id': 2, 'title': 'Essay', 'mode': 'online', 'navigation': 'one_way', 'time_box_minutes': 10,
          'questions': [
            {'question_id': 4, 'type': 'essay', 'points': 5, 'body': {'prompt': 'explain gravity in a very long prompt ' * 6}, 'answer': null, 'save_seq': 0},
            {'question_id': 5, 'type': 'numeric', 'points': 1, 'body': {'prompt': 'g?', 'units': ['m/s^2', 'cm/s^2']}, 'answer': null, 'save_seq': 0},
            {'question_id': 6, 'type': 'ordering', 'points': 3, 'body': {'prompt': 'order', 'items': ['first', 'second', 'third']}, 'answer': null, 'save_seq': 0},
            {'question_id': 7, 'type': 'matching', 'points': 2, 'body': {'prompt': 'match', 'left': ['l1', 'l2'], 'right': ['r1', 'r2']}, 'answer': null, 'save_seq': 0},
          ],
        },
        {'section_id': 3, 'title': 'Paper', 'mode': 'paper', 'navigation': 'free', 'questions': []},
      ],
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');
  examPauseTests();

  test('server clock counts down from the server\'s remaining seconds, never from the device clock', () {
    final t0 = DateTime(2026, 1, 1, 12, 0, 0);
    final clock = ServerClock.fromAttempt({'remaining_seconds': 100, 'deadline_at': '2026-01-01T10:01:40'}, t0)!;
    expect(clock.remainingAt(t0.add(const Duration(seconds: 30))), 70);
    expect(clock.remainingAt(t0.add(const Duration(seconds: 500))), 0);
    expect(ServerClock.fromAttempt({'remaining_seconds': null}, t0)!.timed, isFalse);
    expect(clockText(59), '00:59');
    expect(clockText(3661), '1:01:01');
  });

  test('the screen counts on a monotonic clock: a device clock changed mid-exam neither ends nor stretches it (H6)', () {
    // the device clock is set BACK by a day mid-exam: the wall delta goes negative, the monotonic count stands
    final t0 = DateTime(2026, 1, 1, 12);
    var elapsed = Duration.zero;
    var now = t0;
    final clock = ServerClock.fromAttempt({'remaining_seconds': 600}, t0, elapsed: () => elapsed, now: () => now)!;
    expect(clock.remaining(), 600);
    elapsed = const Duration(seconds: 61);
    now = t0.add(const Duration(seconds: 61)).subtract(const Duration(days: 1));
    expect(clock.remaining(), 539);
    expect(clock.wallAhead(), isFalse);
    elapsed = const Duration(hours: 2);
    expect(clock.remaining(), 0);
    expect(ServerClock.fromAttempt({'remaining_seconds': null}, t0, elapsed: () => elapsed, now: () => now)!.remaining(), isNull);
    // a real monotonic source starts at zero
    expect(ServerClock(remainingSeconds: 90, receivedAt: DateTime.now(), elapsed: ServerClock.monotonic()).remaining(), 90);

    // the taking screen: the deadline comes from the server reply (start and every autosave), counted on the
    // monotonic source, never on the device's wall clock
    final src = File('lib/features/exams/exam_taking_screen.dart').readAsStringSync();
    expect(src, isNot(contains('remainingAt(DateTime.now())')));
    expect(RegExp(r'ServerClock\.fromAttempt\(attempt, DateTime\.now\(\), elapsed: ServerClock\.monotonic\(\)\)').hasMatch(src), isTrue);
    expect(RegExp(r"remainingSeconds: r\.map\['remaining_seconds'\]").hasMatch(src), isTrue);
    expect(RegExp(r'deadlineAt: _clock\.deadlineAt, elapsed: ServerClock\.monotonic\(\)').hasMatch(src), isTrue);
    expect(RegExp(r'_saver = Timer\.periodic\(const Duration\(seconds: 4\)').hasMatch(src), isTrue); // autosave
  });

  test('a phone that slept: the Stopwatch stood still, the wall clock ran; the timer shows the real time left', () {
    final t0 = DateTime(2026, 1, 1, 12);
    var elapsed = const Duration(seconds: 10);
    var now = t0.add(const Duration(seconds: 10));
    final clock = ServerClock.fromAttempt({'remaining_seconds': 600}, t0, elapsed: () => elapsed, now: () => now)!;
    expect(clock.remaining(), 590);
    now = now.add(const Duration(minutes: 5));            // asleep for 5 minutes: only the wall clock moves
    expect(clock.remaining(), 290);
    expect(clock.wallAhead(), isTrue, reason: 'the screen asks the server before ending on the wall count');
    now = now.add(const Duration(minutes: 10));
    expect(clock.remaining(), 0);
    elapsed = const Duration(seconds: 20);                // awake again, both clocks agree
    now = t0.add(const Duration(seconds: 20));
    expect(clock.remaining(), 580);
    expect(clock.wallAhead(), isFalse);
  });

  test('the taking screen re-reads the server clock on resume and asks the server before ending on a wall-only zero', () {
    final src = File('lib/features/exams/exam_taking_screen.dart').readAsStringSync();
    expect(src, contains('with WidgetsBindingObserver'));
    expect(src, contains('WidgetsBinding.instance.addObserver(this)'));
    expect(src, contains('WidgetsBinding.instance.removeObserver(this)'));
    expect(RegExp(r'state == AppLifecycleState\.resumed\)\s*_resyncClock\(\)').hasMatch(src), isTrue);
    expect(RegExp(r"_clock\.wallAhead\(\)").hasMatch(src), isTrue);
  });

  test('paper: sections, answered count, one-way navigation', () {
    final p = Paper.fromJson(_paperJson());
    expect(p.sections.length, 3);
    expect(p.all.length, 7);
    expect(p.onlineCount, 7);
    expect(p.answeredCount, 1);
    final q1 = p.all[0], q2 = p.all[1], e1 = p.all[3], e2 = p.all[4];
    expect(p.canNavigate(q2, q1), isTrue, reason: 'free section: back is allowed');
    expect(p.canNavigate(e2, e1), isFalse, reason: 'one-way section: no going back');
    expect(p.canNavigate(e1, e2), isTrue);
    expect(p.canNavigate(e1, q1), isFalse, reason: 'leaving a one-way section backwards is refused');
    expect(p.canNavigate(q2, e1), isTrue);
  });

  test('autosave queue survives a kill: stored saves restore only when newer than the server copy', () {
    final before = Paper.fromJson(_paperJson());
    final q = AutosaveQueue();
    q.put(before.all[0], encodeSingle('b'));            // seq 1 (server had 0)
    q.put(before.all[1], encodeMulti(['b']));           // seq 4 (server had 3)
    final stored = q.toJson();
    final after = Paper.fromJson(_paperJson());          // the app restarts: the server paper again
    final r = AutosaveQueue();
    expect(r.restore(stored, after), 2);
    expect(after.all[0].answer, encodeSingle('b'));
    expect(r.batch().map((e) => e['save_seq']).toList(), [1, 4]);
    final newer = Paper.fromJson({..._paperJson()}..['sections'] = [
      {..._paperJson()['sections'][0], 'questions': [
        {..._paperJson()['sections'][0]['questions'][1], 'save_seq': 9},   // the server already has a later save
      ]},
    ]);
    expect(AutosaveQueue().restore(stored, newer), 0, reason: 'an older local copy never overwrites the server');
    expect(AutosaveQueue().restore('not json', after), 0);
    expect(AutosaveQueue().restore(null, after), 0);
  });

  test('autosave queue: monotonic save_seq per question, ack removes only the acknowledged sequence', () {
    final p = Paper.fromJson(_paperJson());
    final q = AutosaveQueue();
    final a = p.all[0], b = p.all[1];
    q.put(a, encodeSingle('b'));
    q.put(b, encodeMulti(['c', 'a']));
    expect(a.saveSeq, 1);
    expect(b.saveSeq, 4, reason: 'continues after the server\'s last sequence');
    expect(b.answer, {'options': ['a', 'c']});
    final batch = q.batch();
    expect(batch.length, 2);
    q.put(a, encodeSingle('a'));                  // a newer answer while the batch is in flight
    q.ack(batch, [1, 2]);
    expect(q.length, 1, reason: 'the newer save for question 1 is still pending');
    expect(q.batch().single['save_seq'], 2);
    q.ack(q.batch(), [1]);
    expect(q.isEmpty, isTrue);
    q.put(a, encodeSingle('b'));
    q.put(b, encodeMulti(['a']));
    q.drop(a.questionId);
    expect(q.length, 1, reason: 'a permanently refused item is dropped, the other stays');
    expect(encodeNumeric('  ', unit: 'm/s^2'), isEmpty, reason: 'a blank value is no answer, whatever the unit');
    expect(encodeNumeric('9.8', unit: 'm/s^2'), {'value': '9.8', 'unit': 'm/s^2'});
  });

  test('integrity: one tab_switch per visibility + blur burst; events re-queued keep their order', () {
    final d = IntegrityDedupe();
    final t0 = DateTime(2026, 1, 1, 12);
    expect(d.accept('tab_switch', t0), isTrue);
    expect(d.accept('tab_switch', t0.add(const Duration(milliseconds: 40))), isFalse, reason: 'blur right after hidden is the same switch');
    expect(d.accept('tab_switch', t0.add(const Duration(seconds: 3))), isTrue);
    expect(d.accept('copy_paste', t0), isTrue);
    expect(d.accept('copy_paste', t0), isTrue, reason: 'only tab / full-screen bursts are de-duplicated');
    final buf = EventBuffer();
    buf.add('tab_switch');
    buf.add('other_app');
    final drained = buf.drain();
    buf.add('copy_paste');
    buf.requeue(drained);
    expect(buf.drain().map((e) => e['kind']).toList(), ['tab_switch', 'other_app', 'copy_paste']);
  });

  test('events carry their own time and an evidence photo (C4)', () {
    final buf = EventBuffer();
    final at = DateTime.utc(2026, 12, 15, 9, 30, 5);
    buf.add('looking_away', meta: {'yaw': 31.5}, at: at, evidenceKey: 'ev_1');
    buf.add('tab_switch');
    buf.add('note', evidenceKey: '');
    buf.addRaw({'kind': 'no_face', 'client_at': '2026-12-15T09:31:00.000Z', 'meta': {'seconds': 5.2}, 'evidence_key': 'ev_2'});
    buf.addRaw({'kind': 'camera_off', 'meta': <String, dynamic>{}});
    buf.addRaw({'meta': {'x': 1}}); // no kind: ignored
    final out = buf.drain();
    expect(out.map((e) => e['kind']).toList(), ['looking_away', 'tab_switch', 'note', 'no_face', 'camera_off']);
    expect(out[0], {'kind': 'looking_away', 'client_at': '2026-12-15T09:30:05.000Z', 'meta': {'yaw': 31.5}, 'evidence_key': 'ev_1'});
    expect(out[1].containsKey('evidence_key'), isFalse);
    expect(out[1].containsKey('meta'), isFalse);
    expect(out[2].containsKey('evidence_key'), isFalse, reason: 'an empty key is no photo');
    expect(out[3]['client_at'], '2026-12-15T09:31:00.000Z', reason: "the event's own time, not the buffer's");
    expect(out[3]['evidence_key'], 'ev_2');
    expect(DateTime.tryParse('${out[4]['client_at']}'), isNotNull, reason: 'stamped when it had none');
  });

  test('events and actions', () {
    final buf = EventBuffer();
    buf.add('tab_switch');
    expect(buf.hasUrgent, isFalse);
    buf.add('other_app', meta: {'x': 1});
    expect(buf.hasUrgent, isTrue);
    final drained = buf.drain();
    expect(drained.length, 2);
    expect(buf.isEmpty, isTrue);
    final actions = actionsOf({'actions': [{'consequence': 'lock', 'category': 'other_app'}, {'consequence': 'warn', 'category': 'no_face'}]});
    expect(actions.first.locks, isTrue);
    expect(actions.last.warns, isTrue);
    expect(monitoringText({'camera': false}), isNull);
    expect(monitoringText({'camera': true, 'mic': true}), contains('الكاميرا'));
    AppConfig.lang = 'en';
    expect(examCodeText('deadline_passed'), contains('Time is up'));
    expect(examCodeText('unknown_code'), 'unknown_code');
  });

  testWidgets('taking-flow widgets never overflow (every question type, timer, nav, grid, consent, result)', (tester) async {
    final p = Paper.fromJson(_paperJson());
    for (final q in p.all) {
      await expectNoLayoutErrors(tester, () => ExamQuestionCard(question: q, section: p.sections[q.sectionIndex], enabled: true, onAnswer: (_) {}));
    }
    await expectNoLayoutErrors(tester, () => AppBar(title: const Text('Midterm with a long long title'), actions: const [ExamTimerChip(remainingSeconds: 299, timed: true)]));
    await expectNoLayoutErrors(tester, () => const ExamProgressBar(index: 2, total: 7, answered: 1, locked: true, lockReason: 'other_app', pendingSaves: 2));
    await expectNoLayoutErrors(tester, () => ExamNavBar(index: 6, total: 7, canBack: true, submitting: false, onBack: () {}, onNext: () {}, onJump: (_) {},
        answered: const {1: true, 2: false}, questionIds: const [1, 2, 3, 4, 5, 6, 7], onSubmit: () {}));
    await expectNoLayoutErrors(tester, () => ExamQuestionGrid(answered: const {1: true}, questionIds: List.generate(40, (i) => i + 1), current: 3, onJump: (_) {}));
    await expectNoLayoutErrors(tester, () => ConsentBody(title: 'إقرار قبل الاختبار', body: 'نص الإقرار ' * 40, version: 2,
        requires: const {'camera': true, 'mic': false, 'screen': false}, capabilities: const ['a', 'b'], accepted: false, busy: false, onAccept: () {}));
    await expectNoLayoutErrors(tester, () => const ExamResultBody(examTitle: 'Midterm', result: {'visible': true, 'state': 'auto_submitted', 'score': 7.5, 'max_score': 10, 'percentage': 75.0, 'passed': true, 'needs_review': true, 'questions': [{'question_id': 1, 'score': 2}, {'question_id': 2, 'score': null}]}));
    await expectNoLayoutErrors(tester, () => const ExamResultBody(examTitle: 'Midterm', result: {'visible': false, 'state': 'submitted', 'needs_review': true}));
    await expectNoLayoutErrors(tester, () => EngineExamCard(onOpen: () {}, exam: const {
      'title': 'A very long midterm examination title that wraps on narrow phones for sure', 'duration_minutes': 90, 'attempts_used': 1, 'attempts_allowed': 2,
      'starts_at': '2026-03-01T09:00:00', 'can_start': true, 'open_attempt_id': null, 'status': 'published',
      'results': [{'visible': true, 'percentage': 72.5, 'passed': true}],
    }));
  });
  // R2 of the OMR e2e run: a paper-only exam offered "Start exam" and the start answered 428 consent_required. The
  // server now marks it `paper_only` (can_start false) and refuses the start with 409 `paper_exam`.
  testWidgets('a paper-only exam shows a calm paper line, never Start', (tester) async {
    AppConfig.lang = 'en';
    expect(examCodeText('paper_exam'), contains('paper exam'));
    AppConfig.lang = 'ar';
    expect(examCodeText('paper_exam'), contains('ورقي'));
    AppConfig.lang = 'en';
    Map<String, dynamic> paper({List<Map<String, dynamic>> results = const [], bool canStart = true}) => {
          'title': 'CS101 Handwritten paper-only (B4)', 'duration_minutes': 30, 'attempts_used': results.length, 'attempts_allowed': 1,
          'can_start': canStart, 'open_attempt_id': null, 'status': 'published', 'paper_only': true, 'results': results,
        };
    // even an older list that still says can_start: the paper flag wins
    await tester.pumpWidget(layoutHost(EngineExamCard(exam: paper(), onOpen: null)));
    expect(find.text('Paper exam — sat in class'), findsOneWidget);
    expect(find.text('Start exam'), findsNothing);
    expect(find.textContaining('Attempts'), findsNothing);
    await tester.pumpWidget(layoutHost(EngineExamCard(exam: paper(canStart: false, results: [{'visible': true, 'percentage': 100.0, 'passed': true}]), onOpen: () {})));
    expect(find.text('View result'), findsOneWidget);
    expect(find.text('Paper exam'), findsOneWidget);
    expect(find.text('Start exam'), findsNothing);
    // an online exam is unchanged
    await tester.pumpWidget(layoutHost(EngineExamCard(exam: {...paper(), 'paper_only': false}, onOpen: () {})));
    expect(find.text('Start exam'), findsOneWidget);
    AppConfig.lang = 'ar';
    await expectNoLayoutErrors(tester, () => EngineExamCard(exam: paper(), onOpen: null));
    await expectNoLayoutErrors(tester, () => EngineExamCard(exam: paper(results: [{'visible': false}]), onOpen: () {}));
    AppConfig.lang = 'en';
  });
}

// ── the teacher's pause (E2 / F4): pure parts ──
void examPauseTests() {
  test('paused payload: parse, frozen time, a hidden paper, a running attempt', () {
    final a = {
      'remaining_seconds': null, 'deadline_at': null,
      'paused': {'at': '2026-12-18T10:00:00', 'note': ' Fire drill ', 'seconds_left': 1500},
      'paper': {'sections': [], 'hidden': true},
    };
    final p = attemptPaused(a)!;
    expect((p.note, p.secondsLeft), ('Fire drill', 1500));
    expect(examPaperVisible(a), isFalse);
    expect(examShownLeft(running: 900, paused: true, frozen: p.secondsLeft), 1500, reason: 'the timer shows the frozen time');
    expect(examShownLeft(running: 900, paused: false, frozen: 1500), 900);
    expect(examShownLeft(running: null, paused: true, frozen: null), isNull, reason: 'untimed stays untimed');
    expect(examHoldSaves(paused: true), isTrue);
    expect(attemptPaused({'paused': null}), isNull);
    expect(examPaperVisible({'paper': _paperJson()}), isTrue);
  });

  test('list: a paused exam blocks a new start with the paused text; an open attempt keeps its resume', () {
    AppConfig.lang = 'en';
    final blocked = {
      'id': 1, 'can_start': false, 'paused': {'at': '2026-12-18T10:00:00', 'note': 'Break'},
      'start_block': {'code': 'exam_paused', 'message': 'x', 'note': 'Break'},
    };
    expect(examListPause(blocked)!.note, 'Break');
    expect(examStartBlockText(blocked), examCodeText('exam_paused'));
    expect(examPausedLine(examListPause(blocked)), 'Paused by the teacher — Break');
    expect(examStartBlockText({'start_block': {'code': 'sat_before'}}), examCodeText('sat_before'));
    final resumable = {'id': 1, 'can_start': false, 'open_attempt_id': 5, 'paused': {'at': '2026-12-18T10:00:00', 'note': ''}, 'start_block': null};
    expect(examListPause(resumable), isNotNull);
    expect(examStartBlockText(resumable), isNull);
  });
}
