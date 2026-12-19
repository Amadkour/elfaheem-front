// Exams redesign P3: T14, the settings page over a fake backend: a live exam (its start locked), a draft, a closed one;
// 320 × 640 and 1400 × 900, Arabic and English, text × 1.3 — and what «احفظ التغييرات» sends.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope_step.dart' show EntryExamSwitch;
import 'package:flutter_education_app/features/exams/proctor/proctor_settings_form.dart' show ProctorSettingsForm;
import 'package:flutter_education_app/features/exams/workspace/frame/settings_logic.dart' show WsSettingsSection;
import 'package:flutter_education_app/features/exams/workspace/frame/settings_page.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart' show ExamWsContext;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show xw;
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart';
import '../support/fake_api.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _base = '/api/v1/exam/exams/7';

FakeApi _fake(Map<String, dynamic> settings, {List<Object?>? puts}) => FakeApi({
      'GET $_base/live-settings': (_) => settings,
      'PUT $_base/live-settings': (o) {
        puts?.add(o.data);
        return {...settings, 'version': 4, 'shuffle_questions': false};
      },
      'GET $_base/proctoring': (_) => {
            'exam_id': 7,
            'monitoring': {'camera': true, 'mic': true, 'screen': false},
            'rules': const [],
            'options': {'preset': 'standard'},
            'effective': {'limits': const <String, dynamic>{}},
          },
    }, latency: Duration.zero);

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    mockRequestPlugins();
    AppConfig.disableList = [];
  });
  tearDown(() => AppConfig.lang = 'ar');

  for (final (name, stage, settings) in [
    ('live', ExamStage.live, wsLiveSettings()),
    ('draft', ExamStage.draft, wsLiveSettings(status: 'draft', started: false)),
    ('closed', ExamStage.results, wsLiveSettings(status: 'closed')),
  ]) {
    testWidgets(name, (tester) async {
      final fake = _fake(settings)..install();
      addTearDown(fake.uninstall);
      await expectNoLayoutErrors(tester, () => WsSettingsPage(ws: wsSample(stage)), scaffold: false, frames: 12);
    });
  }

  testWidgets('one switch changed: the bar appears and only that field is sent', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 1600);
    addTearDown(tester.view.reset);
    final puts = <Object?>[];
    final fake = _fake(wsLiveSettings(), puts: puts)..install();
    addTearDown(fake.uninstall);
    await tester.pumpWidget(layoutHost(WsSettingsPage(ws: wsSample(ExamStage.live)), scaffold: false));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('xw.set.save')), findsNothing);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('xw.set.shuffle')), matching: find.byType(AppSwitch)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('xw.set.save')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('xw.set.save')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(puts, hasLength(1));
    expect('${puts.single}', allOf(contains('shuffle_questions'), contains('expected_version'), isNot(contains('starts_at'))));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, ExamWsContext ws, {WsSettingsSection? at}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 2600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(layoutHost(WsSettingsPage(ws: ws, initial: at), scaffold: false));
    await settle(tester);
  }

  testWidgets('the entry switch and a live field: the scope goes over fresh settings; a refused step is retried with the new version', (tester) async {
    // a server that keeps its state; someone withdrew the explanations since the page's exam was read
    var version = 3, refuse = true;
    Map<String, dynamic> settings = {'results_view': 'answers', 'passing_percent': 60};
    final puts = <String>[];
    final exam = wsExam(ExamStage.draft);
    final fake = FakeApi({
      'GET $_base/live-settings': (_) => wsLiveSettings(status: 'draft', started: false, over: {'version': version}),
      'GET $_base': (_) => {...exam, 'version': version, 'settings': settings},
      'PUT $_base': (o) {
        final b = o.data as Map;
        puts.add('exam:${b['expected_version']}');
        if (b['expected_version'] != version) return const FakeResponse(409, {'detail': {'code': 'stale_version', 'message': 'x'}});
        settings = Map<String, dynamic>.from(b['settings'] as Map);
        return {...exam, 'version': ++version, 'settings': settings};
      },
      'PUT $_base/live-settings': (o) {
        final b = o.data as Map;
        puts.add('live:${b['expected_version']}');
        if (b['expected_version'] != version) return const FakeResponse(409, {'detail': {'code': 'stale_version', 'message': 'x'}});
        if (refuse) return const FakeResponse(422, {'detail': {'code': 'bad_minutes', 'message': 'x'}});
        return wsLiveSettings(status: 'draft', started: false, over: {'version': ++version, 'shuffle_questions': false});
      },
      'GET $_base/proctoring': (_) => const FakeResponse(404, {'detail': 'Not Found'}),
    }, latency: Duration.zero)
      ..install();
    addTearDown(fake.uninstall);
    await open(tester, wsSample(ExamStage.draft));
    await tester.tap(find.descendant(of: find.byType(EntryExamSwitch), matching: find.byType(AppSwitch)));
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('xw.set.shuffle')), matching: find.byType(AppSwitch)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('xw.set.save')));
    await settle(tester);
    expect(puts, ['exam:3', 'live:4']);
    expect(settings['role'], 'entry');
    expect([settings['results_view'], settings['passing_percent']], ['answers', 60], reason: 'what was saved meanwhile stays');
    refuse = false;
    await tester.tap(find.byKey(const ValueKey('xw.set.save')));
    await settle(tester);
    expect(puts, ['exam:3', 'live:4', 'live:4'], reason: 'the scope is not sent again, the version is the new one');
    expect(find.byKey(const ValueKey('xw.set.error')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the proctoring could not be read: a row with a retry, not a missing section', (tester) async {
    var down = true;
    final ok = _fake(wsLiveSettings());
    final fake = FakeApi({
      ...ok.routes,
      'GET $_base/proctoring': (o) =>
          down ? const FakeResponse(500, {'detail': 'x'}) : ok.routes['GET $_base/proctoring']!(o),
    }, latency: Duration.zero)
      ..install();
    addTearDown(fake.uninstall);
    await open(tester, wsSample(ExamStage.live));
    for (var i = 0; i < 80 && find.byKey(const ValueKey('xw.set.proctor.error')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const ValueKey('xw.set.proctor.error')), findsOneWidget);
    down = false;
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('xw.set.proctor.error')), matching: find.text(xw('xw_p2_retry'))));
    await settle(tester);
    expect(find.byKey(const ValueKey('xw.set.proctor.error')), findsNothing);
    expect(find.byType(ProctorSettingsForm), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
