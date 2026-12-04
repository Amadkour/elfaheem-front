// VISUAL review renders (tag visual, not a CI suite) of the super admin's systems pages (group A2x-e): live
// performance, exam settings (four tabs) and AI models (tasks, models, the activate and add-by-name sheets, history),
// at 390x844 and 1100x900 (the page column beside the 260 px sidebar). Compare with
// D:/platform/redesign-ref/ref/super/06{5..9}_SupSystems_* and 07{0..4}_SupSystems_*.
//
//   flutter test test/visual/redesign/a2x/e/sys_golden_test.dart --update-goldens [--plain-name live]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_exam_policy_page.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show LiveStreamHandle;
import 'package:flutter_education_app/core/models_hub/model_downloads.dart';
import 'package:flutter_education_app/core/models_hub/models_hub_api.dart' show HubTest;
import 'package:flutter_education_app/features/admin/live_settings/live_settings_page.dart';
import 'package:flutter_education_app/features/admin/models/ai_models_page.dart';
import 'package:flutter_education_app/features/admin/models/ai_models_sheets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_e_sys_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];
final _dls = <ModelDownloads>[];

// the related pages the services hub hands the exam settings page (their titles in Arabic, as on the hub)
final _links = <(IconData, String, String, VoidCallback)>[
  (Icons.family_restroom_rounded, 'رؤية أولياء الأمور للدرجات', 'دائماً، عند النشر، أو أبداً', () {}),
  (Icons.grid_on_rounded, 'أنواع أوراق التظليل', 'مكتبة الأوراق واعتماد أوراق المعلمين', () {}),
  (Icons.rate_review_rounded, 'بيانات تصحيح الامتحانات', 'تصحيحات المعلمين لتحسين التصحيح الآلي', () {}),
];

void main() {
  Future<void> render(
    WidgetTester tester,
    String name,
    Widget Function() build, {
    bool en = false,
    Future<void> Function(WidgetTester)? act,
    bool grow = false,
  }) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(a2xSysRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await ApiClient().primeSession();
    await kitRender(tester, 'sys_$name', build,
        storage: storage,
        sizes: _sizes,
        modes: const [false],
        langs: en ? const ['ar', 'en'] : const ['ar'],
        grow: grow,
        scaffold: false,
        act: act);
    for (final d in _dls) {
      d.unwatch();
      d.dispose();
    }
    _dls.clear();
    await tester.pump(const Duration(seconds: 30)); // the notices' and pollers' timers
  }

  testWidgets('live', (t) => render(t, 'live', () => const LiveSettingsPage(api: A2xSysLiveApi()), en: true));

  for (final (i, tab) in const ['def', 'lim', 'meth', 'more'].indexed) {
    testWidgets('exams $tab', (t) => render(t, 'exams_$tab', () => AdminExamPolicyPage(initialTab: i, links: _links), en: i == 0));
  }

  LiveStreamHandle stream() => LiveStreamHandle(connected: ValueNotifier(false), bind: () {}, release: () {});
  Widget ai() {
    final dl = ModelDownloads(stream: stream);
    _dls.add(dl);
    return AiModelsPage(downloads: dl, stream: stream());
  }

  testWidgets('ai tasks', (t) => render(t, 'ai_tasks', ai, en: true));
  testWidgets('ai models', (t) => render(t, 'ai_models', ai, act: (t) => t.tap(find.text('النماذج'))));
  testWidgets('ai history', (t) => render(t, 'ai_history', ai, act: (t) => t.tap(find.text('السجل'))));

  // the sheets from plain values, as showAppSheet lays them out (a phone sheet, a centred dialog on the web)
  Widget sheet(Widget child) => Builder(
        builder: (context) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(color: Theme.of(context).colorScheme.surface, child: child),
          ),
        ),
      );
  testWidgets(
      'ai activate sheet',
      (t) => render(
          t,
          'ai_activate',
          () => sheet(ActivatePrompt(
                role: 'generation',
                model: 'qwen2-7b',
                current: 'qwen2.5-14b-instruct',
                test: HubTest.fromJson({
                  'ok': true,
                  'speed': 42.0,
                  'load_ms': 1800,
                  'checks': [
                    {'name': 'answer', 'ok': true},
                    {'name': 'arabic', 'ok': true},
                  ],
                }),
              ))));
  testWidgets('ai add sheet', (t) => render(t, 'ai_add', () => sheet(const AddModelSheet(role: 'generation.chat', initialSource: 'ollama'))));
}
