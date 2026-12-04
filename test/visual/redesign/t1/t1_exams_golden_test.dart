// VISUAL review renders of the teacher's exams (Tea2Exams): the hub at 390x844 and 1360x900, compared by eye with
// D:/platform/redesign-ref/ref/teacher/078..086_Tea2Exams_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_exams_golden_test.dart --update-goldens [--plain-name hub]
@Tags(['visual'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/exams/hub/exam_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../../exam_hub_simple_golden_test.dart' show hubSample;
import '../kit_golden_harness.dart';

final _now = DateTime.utc(2026, 11, 13, 8);

void main() {
  late StorageService storage;
  late FakeApi fake;
  setUp(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'أ. ماجد الشهري', 'gmail': 'teacher@example.test', 'role': 'teacher'});
    fake = FakeApi(const {}, latency: const Duration(milliseconds: 5))..install();
  });
  tearDown(() => fake.uninstall());

  Future<void> render(WidgetTester t, String name, Widget Function() build, {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act}) async {
    await kitRender(t, 't1/exams_$name', build, storage: storage, modes: const [false], langs: langs, scaffold: false, act: act);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  testWidgets('exams hub', (t) => render(t, 'hub', () => ExamHubScreen(now: _now, loader: () async => hubSample()), langs: const ['ar', 'en']));
}
