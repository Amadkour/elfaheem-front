// Exams redesign P4, the pure part and the flows: the board's filters add up (P1's recorded payload and the 62-student
// sample), the lock note's reason, the proctor report's groups, moments and export, and the calls each action sends.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/attempt_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_board.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_student_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_tab.dart' show wsCanRemind, wsRemindError;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show ExamStage;
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart' show wsSample;
import '../support/fake_api.dart';
import '../support/xw_live_sample.dart';
import '../support/xw_strings.dart';
import '../ui/layout_harness.dart' show layoutHost;

int _n(ExamBoard b, LiveFilter f) => liveRows(b, f).length;

void main() {
  setUpAll(loadXwSidecars);
  setUp(() => AppConfig.lang = 'ar');

  group('the board', () {
    test("P1's recorded payload: the chips add up and match the server", () {
      final j = jsonDecode(File('test/fixtures/payloads/exam_board.json').readAsStringSync()) as Map<String, dynamic>;
      final b = ExamBoard.fromJson(j['payload'] as Map<String, dynamic>);
      expect(_n(b, LiveFilter.locked) + _n(b, LiveFilter.sitting) + _n(b, LiveFilter.done) + _n(b, LiveFilter.notStarted), _n(b, LiveFilter.all));
      expect(_n(b, LiveFilter.all), b.serverCounts['total']);
      expect(_n(b, LiveFilter.locked), b.serverCounts['locked']);
      expect(liveRows(b, LiveFilter.all).first.state, BoardState.locked);
      expect(liveLockedByLeaving(b.rows), isTrue);
    });

    test('62 students: 24 + 28 + 8 + 2, paused ones count as answering', () {
      for (final paused in [false, true]) {
        final b = ExamBoard.fromJson(xwBoard(paused: paused));
        expect([for (final f in LiveFilter.values) _n(b, f)], [62, 2, 24, 28, 8]);
      }
    });

    test('another reason than leaving the page changes the note', () {
      final b = ExamBoard.fromJson(xwBoard(rows: [xwRow(1, 'أ', 'locked', lock: 'policy:leave,multiple_faces')]));
      expect(liveLockedByLeaving(b.rows), isFalse);
    });

    test('hidden names: rows are told apart by their key and called by their place', () {
      final b = ExamBoard.fromJson(xwBoard(rows: [
        for (final k in ['ka1f', 'kb2c', 'kc3d']) xwRow(1, '', 'sitting')..addAll({'student_id': null, 'name': null, 'key': k}),
      ])
        ..['anonymous'] = true);
      expect([for (final r in b.ordered) r.key], ['ka1f', 'kb2c', 'kc3d']);
      expect([for (final r in b.rows) liveName(r)], [contains('١'), contains('٢'), contains('٣')]);
    });

    test('sat_earlier is read, 0 on an older server', () {
      expect(ExamBoard.fromJson(xwBoard()).satEarlier, 0);
      expect(ExamBoard.fromJson(xwBoard()..['sat_earlier'] = 3).satEarlier, 3);
    });

    test('a refused reminder has words for every code, and is not offered when known', () {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        final said = {for (final c in ['paper_exam', 'exam_paused', 'no_device_check', 'exam_anonymous', 'exam_not_open']) wsRemindError(EngineResult.fail(409, c, 'raw'))};
        expect(said, hasLength(5));
        expect(said.any((x) => x == 'raw' || x.contains('_')), isFalse, reason: '$said');
      }
      ExamWsContext at(ExamStage s, {bool paper = false}) => wsSample(s, paper: paper);
      expect(wsCanRemind(at(ExamStage.live)), isTrue);
      expect(wsCanRemind(at(ExamStage.scheduled)), isTrue);
      expect(wsCanRemind(at(ExamStage.paused)), isFalse);
      expect(wsCanRemind(at(ExamStage.printing, paper: true)), isFalse);
    });
  });

  group('the proctor report', () {
    final items = parseProctorAttempts(xwProctorList());

    test('decide → alerts → all', () {
      expect([for (final g in ProctorGroup.values) proctorGroup(items, g).length], [2, 3, 62]);
      expect(proctorFirstGroup(items), ProctorGroup.decide);
      expect(proctorFirstGroup(proctorGroup(items, ProctorGroup.alerts)), ProctorGroup.alerts);
      expect(proctorFirstGroup(const []), ProctorGroup.all);
    });

    test('a cancelled attempt waits for nothing', () {
      final v = ProctorAttemptItem.fromJson(xwAttempt(1, 'void', risk: 9, lock: 'policy:leave'));
      expect(proctorNeedsDecision(v) || proctorHasAlerts(v), isFalse);
    });

    test('moments: short, the locking one hot, the start photo and the lock mark left out', () {
      final (m, more) = proctorMoments(ProctorReport.fromJson(xwProctorReport(1)));
      expect([for (final x in m) x.text], ['١٠:٠٤ خروج ٢٠ ث', '١٠:١٢ خروج ٤٥ ث', '١٠:٢١ خروج ٢ د']);
      expect([for (final x in m) x.hot], [false, false, true]);
      expect(more, 0);
      expect(proctorMoments(ProctorReport.fromJson(xwProctorReport(1)), max: 1).$2, 2);
    });

    test('what is recorded, and the export', () {
      final o = ProctorOptions.fromJson(((xwExam()['settings'] as Map)['proctoring']));
      expect(proctorWatched(o), 'مغادرة الصفحة، الكاميرا');
      final e = proctorExport(items, (id) => xwNames[id] ?? '$id', examTitle: 'x', rounds: false);
      expect(e.rows.length, 62);
      expect(e.rows.first['student'], 'سارة محمود');
      expect(e.columns.any((c) => c.id == 'round'), isFalse);
    });
  });

  group('the calls', () {
    late FakeApi api;
    final sent = <(String, Object?)>[];
    Object? Function(RequestOptions) rec(Object? out) => (o) {
          sent.add(('${o.method} ${o.path.split('/api/v1/exam').last}', o.data));
          return out;
        };
    setUp(() {
      sent.clear();
      api = FakeApi({
        'GET /api/v1/exam/exams/7/board': (_) => xwBoard(),
        'GET /api/v1/exam/exams/7/live-settings': (_) => {
              'exam_id': 7,
              'status': 'published',
              'version': 4,
              'duration_minutes': 45,
              'editable': ['extra_minutes', 'ends_at'],
            },
        'PUT /api/v1/exam/exams/7/live-settings': rec({'exam_id': 7, 'version': 5}),
        'POST /api/v1/exam/exams/7/pause': rec({'pause': {'paused': 24}}),
        'POST /api/v1/exam/exams/7/close': rec({'close': {'submitted': 0}}),
        'POST /api/v1/exam/attempts/1/unlock': rec({'id': 1}),
        'POST /api/v1/exam/attempts/1/extra-time': rec({'id': 1}),
        'POST /api/v1/exam/attempts/1/void': rec({'id': 1}),
      }, latency: Duration.zero)
        ..install();
    });
    tearDown(() => api.uninstall());

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    /// Real async (Dio) and frames, in turns: a call may follow an answer.
    Future<void> net(WidgetTester t) async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await settle(t);
      }
    }

    Future<BuildContext> host(WidgetTester t, {Widget child = const SizedBox()}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1360, 2400);
      addTearDown(t.view.reset);
      late BuildContext ctx;
      await t.pumpWidget(layoutHost(Builder(builder: (c) {
        ctx = c;
        return SingleChildScrollView(child: child);
      }), scale: 1));
      await settle(t);
      return ctx;
    }

    Future<void> finish(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    }

    testWidgets('adding time sends extra_minutes with the version', (t) async {
      final ctx = await host(t);
      expect(await t.runAsync(() => extendExam(ExamLiveSettingsApi(), 7, 15)), isNull);
      expect(sent.single.$1, 'PUT /exams/7/live-settings');
      expect(sent.single.$2, {'extra_minutes': 15, 'expected_version': 4});
      expect(ctx.mounted, isTrue);
      await finish(t);
    });

    testWidgets('pause and end ask first, then call; the pause moves the end', (t) async {
      final ws = ExamWsContext.fake(raw: xwExam(), now: xwNow);
      final ctx = await host(t);
      openLiveSheet(ctx, ws, WsSheet.pause);
      await settle(t);
      expect(sent, isEmpty);
      await t.tap(find.byKey(const ValueKey('xw.p4.pause.ok')));
      await net(t);
      expect(sent.single.$1, 'POST /exams/7/pause');
      expect(ws.log, ['refresh']);
      sent.clear();
      openLiveSheet(ctx, ws, WsSheet.end);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('xw.p4.end.submit')));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('xw.p4.end.ok')));
      await net(t);
      expect(sent.single.$1, 'POST /exams/7/close');
      expect(sent.single.$2, {'submit_open': true});
      await finish(t);
    });

    testWidgets('a paused exam refuses more time without a call', (t) async {
      final ws = ExamWsContext.fake(raw: xwExam(paused: true), now: xwNow);
      final ctx = await host(t);
      expect(await openLiveSheet(ctx, ws, WsSheet.extend), isTrue);
      await settle(t);
      expect(find.byType(LiveExtendSheet), findsNothing);
      expect(await openLiveSheet(ctx, ws, WsSheet.publish), isFalse);
      expect(sent, isEmpty);
      await finish(t);
    });

    testWidgets('extra time needs a reason, then sends both', (t) async {
      final ctx = await host(t);
      final done = runAttemptAction(ctx, AttemptAction.extra, attemptId: 1, name: 'سارة');
      await settle(t);
      await t.tap(find.byKey(const ValueKey('xw.p4.act.ok')), warnIfMissed: false);
      await settle(t);
      expect(sent, isEmpty);
      await t.tap(find.text('انقطع الاتصال'));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('xw.p4.act.ok')));
      await net(t);
      expect(await done, isTrue);
      expect(sent.single.$2, {'minutes': 10, 'reason': 'انقطع الاتصال'});
      await finish(t);
    });

    testWidgets('a change during a read is read again after it (an exam just ended must not stay live)', (t) async {
      var status = 'published';
      api.routes['GET /api/v1/exam/exams/7'] = (_) => {...xwExam(), 'status': status};
      api.routes['GET /api/v1/exam/exams/mine'] = (_) => {'items': const []};
      int reads() => api.calls.where((c) => c.path.endsWith('/exams/7')).length;
      await host(t, child: const SizedBox(height: 900, child: ExamWorkspacePage(examId: 7)));
      final page = openExamWorkspaces.single;
      page.show(null).ignore(); // the first read is on its way: it answers with the state before the change
      page.show(null).ignore();
      status = 'closed';
      await net(t);
      await net(t);
      expect(reads(), 2);
      await finish(t);
    });

    testWidgets('the bar and the tab share ONE board request', (t) async {
      final ws = ExamWsContext.fake(raw: xwExam(), now: xwNow);
      await host(t,
          child: Builder(builder: (c) => Column(children: [const LiveStudentsTab().nowCard(c, ws)!, const LiveStudentsTab().build(c, ws)])));
      await net(t);
      expect(api.calls.where((c) => c.path.endsWith('/board')).length, 1);
      expect(find.text('سارة محمود'), findsOneWidget);
      expect(find.text('٢٢:١٤'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('xw.p4.review')));
      await settle(t);
      expect(ws.log, ['sheet:proctorReport']);
      await finish(t);
    });
  });
}
