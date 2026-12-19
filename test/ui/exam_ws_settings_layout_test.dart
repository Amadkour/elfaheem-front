// Exams redesign P3: T14, the settings page over a fake backend: a live exam (its start locked), a draft, a closed one;
// 320 × 640 and 1400 × 900, Arabic and English, text × 1.3 — and what «احفظ التغييرات» sends.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_page.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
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
}
