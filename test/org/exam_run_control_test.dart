// The one stop / open control (D-2800 – D-2806, EXAMROUNDS_PLAN.md F2): the state → label mapping, the stop sheet's
// answers (pause / finish), the reopen sheet's question (none picked, the «مقترح» badge, the body sent, the 409s).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/exam_run_control.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

final _now = DateTime.utc(2026, 12, 18, 10);

ExamRunInfo _e(String status, {DateTime? end, bool paper = false, bool paused = false, bool manage = true}) =>
    ExamRunInfo(id: 7, status: status, endsAt: end, paperOnly: paper, paused: paused, canManage: manage);

/// Opens [sheet] through showAppSheet and keeps what it pops in [out].
Widget _opener<T>(Widget sheet, List<T?> out) => Builder(
    builder: (context) => Center(
        child: TextButton(key: const ValueKey('open'), onPressed: () async => out.add(await showAppSheet<T>(context, (_) => sheet)), child: const Text('open'))));

Future<void> _open(WidgetTester tester, Widget host) async {
  await tester.pumpWidget(layoutHost(host, scale: 1));
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester, String key) {
  final b = tester.widget<AppButton>(find.byKey(ValueKey(key)));
  return b.onPressed != null;
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });

  group('state → label', () {
    test('running, paused, stopped, hidden', () {
      expect(examRunState(_e('published'), now: _now), ExamRunState.running);
      expect(examRunState(_e('published', end: _now.add(const Duration(hours: 1))), now: _now), ExamRunState.running);
      expect(examRunState(_e('published', end: _now.subtract(const Duration(minutes: 1))), now: _now), ExamRunState.stopped);
      expect(examRunState(_e('closed'), now: _now), ExamRunState.stopped);
      expect(examRunState(_e('published', paused: true), now: _now), ExamRunState.paused);
      expect(examRunState(_e('closed', paused: true), now: _now), ExamRunState.stopped);
      expect(examRunState(_e('draft'), now: _now), ExamRunState.hidden);
      expect(examRunState(_e('archived'), now: _now), ExamRunState.hidden);
      expect(examRunState(_e('closed', manage: false), now: _now), ExamRunState.hidden);
      // a paper exam is closed by hand whatever its window says
      expect(examRunState(_e('published', paper: true, end: _now.subtract(const Duration(days: 1))), now: _now), ExamRunState.running);
    });

    test('labels', () {
      expect(examRunLabel(ExamRunState.running), 'Stop the exam');
      expect(examRunLabel(ExamRunState.paused), 'Resume the exam');
      expect(examRunLabel(ExamRunState.stopped), 'Open the exam');
      expect(examRunLabel(ExamRunState.running, paperOnly: true), 'Close the exam');
      expect(examRunLabel(ExamRunState.stopped, paperOnly: true), 'Reopen the exam');
      AppConfig.lang = 'ar';
      expect(examRunLabel(ExamRunState.running), 'إيقاف الاختبار');
      expect(examRunLabel(ExamRunState.stopped), 'فتح الاختبار');
      expect(examRunLabel(ExamRunState.paused), 'استئناف الاختبار');
    });

    test('the exam dict: paused, paper, sitting', () {
      final e = ExamRunInfo.fromJson({
        'id': 3,
        'status': 'published',
        'settings': {'mode': 'online'},
        'attempts': {'by_state': {'in_progress': 4}},
        'paused': {'at': '2026-12-18T09:48:00', 'note': 'Break', 'waiting': 5},
      });
      expect(e.paused, isTrue);
      expect(e.waiting, 5);
      expect(e.pauseNote, 'Break');
      expect(e.sitting, 4);
      expect(e.paperOnly, isFalse);
      expect(pausedSinceText(e.pausedAt, now: _now), '12 minutes ago');
      expect(ExamRunInfo.fromJson({'id': 3, 'status': 'published', 'settings': {'mode': 'offline'}}).paperOnly, isTrue);
      expect(ExamRunInfo.fromJson({'id': 3, 'status': 'published', 'has_online_sections': false}).paperOnly, isTrue);
    });

    testWidgets('the view draws the label of its state', (tester) async {
      await tester.pumpWidget(layoutHost(ExamRunControlView(state: ExamRunState.stopped, onPressed: () {}), scale: 1));
      expect(find.text('Open the exam'), findsOneWidget);
      await tester.pumpWidget(layoutHost(ExamRunControlView(state: ExamRunState.running, onPressed: () {}), scale: 1));
      expect(find.text('Stop the exam'), findsOneWidget);
      await tester.pumpWidget(layoutHost(ExamRunControlView(state: ExamRunState.hidden, onPressed: () {}), scale: 1));
      expect(find.byType(AppButton), findsNothing);
    });
  });

  group('stop sheet', () {
    testWidgets('pause and finish, none picked; the pause carries its note', (tester) async {
      final out = <ExamStopChoice?>[];
      await _open(tester, _opener(const ExamStopSheet(sitting: 3, canPause: true, canExtend: true), out));
      expect(_enabled(tester, 'stop.confirm'), isFalse);
      await _tap(tester, 'stop.pause');
      await _tap(tester, 'stop.note.break');
      await _tap(tester, 'stop.extend');
      await _tap(tester, 'stop.confirm');
      expect(out.single!.pause, isTrue);
      expect(out.single!.note, 'A short break');
      expect(out.single!.extendEnd, isFalse);
    });

    testWidgets('finish: they finish their time by default, or hand in now', (tester) async {
      final out = <ExamStopChoice?>[];
      await _open(tester, _opener(const ExamStopSheet(sitting: 3, canPause: true), out));
      expect(find.byKey(const ValueKey('stop.extend')), findsNothing);
      await _tap(tester, 'stop.finish');
      await _tap(tester, 'stop.submit');
      await _tap(tester, 'stop.confirm');
      expect(out.single!.pause, isFalse);
      expect(out.single!.submitOpen, isTrue);
    });

    testWidgets('without the pause the finish card is the answer', (tester) async {
      final out = <ExamStopChoice?>[];
      await _open(tester, _opener(const ExamStopSheet(sitting: 0), out));
      expect(find.byKey(const ValueKey('stop.pause')), findsNothing);
      expect(find.byKey(const ValueKey('stop.submit')), findsNothing, reason: 'nobody answering: no choice');
      await _tap(tester, 'stop.confirm');
      expect(out.single!.pause, isFalse);
      expect(out.single!.submitOpen, isFalse);
    });
  });

  group('reopen sheet', () {
    ReopenPreview pv({bool canContinue = true, String suggest = 'new_round', bool needsEnd = false, int inProgress = 2, bool key = true, bool roundsOn = true}) =>
        ReopenPreview.fromJson({
          'status': 'closed',
          'current_round': 1,
          'round': {
            'no': 1,
            'attempts': 32,
            'students': 32,
            'unfinished': {'in_progress': inProgress, 'locked': 0},
            'key_released': key,
            'published': false,
          },
          'can_continue': canContinue,
          'continue_block': canContinue ? null : 'key_released',
          'suggest': suggest,
          'suggest_reason': 'idle',
          'needs_end': needsEnd,
          'rounds_on': roundsOn,
        });

    testWidgets('no card is picked; «مقترح» only marks the suggestion; continue sends mode continue', (tester) async {
      final sent = <Map<String, dynamic>>[];
      final out = <ReopenOutcome?>[];
      await _open(
          tester,
          _opener(
              ExamReopenSheet(
                  preview: pv(suggest: 'new_round'),
                  onSubmit: (c) async {
                    sent.add(c.body);
                    return EngineResult.ok({'reopen': {'mode': 'continue'}});
                  }),
              out));
      expect(find.text('Set the earlier students apart?'), findsOneWidget);
      expect(_enabled(tester, 'reopen.submit'), isFalse, reason: 'nothing picked yet');
      expect(find.descendant(of: find.byKey(const ValueKey('reopen.new')), matching: find.byKey(const ValueKey('reopen.suggest'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('reopen.continue')), matching: find.byKey(const ValueKey('reopen.suggest'))), findsNothing);
      await _tap(tester, 'reopen.continue');
      await _tap(tester, 'reopen.submit');
      expect(sent.single, {'mode': 'continue'});
      expect(out.single!.result.ok, isTrue);
    });

    testWidgets('a new round sends its name and every option', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await _open(
          tester,
          _opener(
              ExamReopenSheet(
                  preview: pv(),
                  onSubmit: (c) async {
                    sent.add(c.body);
                    return EngineResult.ok({'reopen': {'mode': 'new_round', 'round': 2}});
                  }),
              <ReopenOutcome?>[]));
      await _tap(tester, 'reopen.new');
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('reopen.label')), matching: find.byType(EditableText)), 'Evening group');
      await _tap(tester, 'reopen.retake.yes');
      await _tap(tester, 'reopen.options');
      await _tap(tester, 'reopen.unfinished.submit');
      await _tap(tester, 'reopen.submit');
      expect(sent.single, {'mode': 'new_round', 'label': 'Evening group', 'retake': true, 'unfinished': 'submit', 'shuffle': true});
    });

    testWidgets('defaults: no retake, unfinished keep, no shuffle without a leak', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await _open(
          tester,
          _opener(
              ExamReopenSheet(
                  preview: pv(key: false, inProgress: 0),
                  onSubmit: (c) async {
                    sent.add(c.body);
                    return EngineResult.ok(const {});
                  }),
              <ReopenOutcome?>[]));
      await _tap(tester, 'reopen.new');
      await _tap(tester, 'reopen.submit');
      expect(sent.single, {'mode': 'new_round', 'retake': false, 'unfinished': 'keep', 'shuffle': false});
    });

    testWidgets('continue blocked by a sent key; the window over needs an end', (tester) async {
      final sent = <Map<String, dynamic>>[];
      final end = DateTime.now().toUtc().add(const Duration(days: 2));
      await _open(
          tester,
          _opener(
              ExamReopenSheet(
                  preview: pv(canContinue: false, needsEnd: true),
                  pickEnd: (_, _) async => end,
                  onSubmit: (c) async {
                    sent.add(c.body);
                    return EngineResult.ok(const {});
                  }),
              <ReopenOutcome?>[]));
      await _tap(tester, 'reopen.continue');
      expect(_enabled(tester, 'reopen.submit'), isFalse, reason: 'continue cannot be picked');
      await _tap(tester, 'reopen.new');
      expect(_enabled(tester, 'reopen.submit'), isFalse, reason: 'the end is required');
      await _tap(tester, 'reopen.end');
      await _tap(tester, 'reopen.submit');
      expect(sent.single['mode'], 'new_round');
      expect(sent.single['ends_at'], isNotNull);
    });

    testWidgets('a double tap (409 round_conflict) closes the sheet; a 422 stays with its text', (tester) async {
      final out = <ReopenOutcome?>[];
      var calls = 0;
      await _open(
          tester,
          _opener(
              ExamReopenSheet(
                  preview: pv(),
                  onSubmit: (c) async {
                    calls++;
                    return calls == 1
                        ? EngineResult.fail(422, 'bad_ends_at', 'x')
                        : EngineResult.fail(409, 'round_conflict', 'x');
                  }),
              out));
      await _tap(tester, 'reopen.new');
      await _tap(tester, 'reopen.submit');
      expect(find.byKey(const ValueKey('reopen.error')), findsOneWidget);
      expect(find.text('The end time must be in the future'), findsOneWidget);
      expect(out, isEmpty);
      await _tap(tester, 'reopen.submit');
      expect(out.single!.result.code, 'round_conflict');
      expect(find.byType(ExamReopenSheet), findsNothing);
    });

    testWidgets('rounds switched off: only today\'s reopen', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await _open(
          tester,
          _opener(
              ExamReopenSheet(
                  preview: pv(roundsOn: false),
                  onSubmit: (c) async {
                    sent.add(c.body);
                    return EngineResult.ok(const {});
                  }),
              <ReopenOutcome?>[]));
      expect(find.byKey(const ValueKey('reopen.new')), findsNothing);
      expect(_enabled(tester, 'reopen.submit'), isTrue);
      await _tap(tester, 'reopen.submit');
      expect(sent.single, {'mode': 'continue'});
    });
  });
}
