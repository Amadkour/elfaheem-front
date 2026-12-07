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

void main() {
  Future<void> render(
    WidgetTester tester,
    String name,
    Widget Function() build, {
    bool en = false,
    Future<void> Function(WidgetTester)? act,
    bool grow = false,
    bool root = false,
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
        root: root,
        scaffold: false,
        act: act);
    for (final d in _dls) {
      d.unwatch();
      d.dispose();
    }
    _dls.clear();
    await tester.pump(const Duration(seconds: 30)); // the notices' and pollers' timers
  }

  testWidgets('live', (t) => render(t, 'live', () => const LiveSettingsPage(api: A2xSysLiveApi()), en: true, grow: true));
  testWidgets('live unsaved', (t) => render(t, 'live_dirty', () => const LiveSettingsPage(api: A2xSysLiveApi()), act: (t) async {
        final h264 = find.byKey(const ValueKey('live.codec.h264'), skipOffstage: false);
        await t.ensureVisible(h264);
        await t.pump();
        await t.tap(h264);
      }));

  for (final (i, tab) in const ['def', 'lim', 'meth', 'more'].indexed) {
    testWidgets('exams $tab', (t) => render(t, 'exams_$tab', () => AdminExamPolicyPage(initialTab: i), en: i == 0, grow: true));
  }
  testWidgets('exams unsaved', (t) => render(t, 'exams_dirty', () => const AdminExamPolicyPage(), act: (t) async {
        final now = find.text('فورًا', skipOffstage: false);
        await t.ensureVisible(now);
        await t.pump();
        await t.tap(now);
      }));

  LiveStreamHandle stream() => LiveStreamHandle(connected: ValueNotifier(false), bind: () {}, release: () {});
  Widget ai() {
    final dl = ModelDownloads(stream: stream);
    _dls.add(dl);
    return AiModelsPage(downloads: dl, stream: stream());
  }

  testWidgets('ai tasks', (t) => render(t, 'ai_tasks', ai, en: true, grow: true));
  testWidgets('ai models', (t) => render(t, 'ai_models', ai, grow: true, act: (t) => t.tap(find.text('النماذج'))));
  testWidgets('ai history', (t) => render(t, 'ai_history', ai, grow: true, act: (t) => t.tap(find.text('السجل'))));

  // the sheets open over the page
  testWidgets(
      'ai task sheet',
      (t) => render(t, 'ai_task_sheet', ai, root: true, act: (t) async {
            await t.tap(find.text('التصحيح').first);
          }));
  testWidgets(
      'ai add sheet',
      (t) => render(t, 'ai_add', ai, root: true, act: (t) async {
            await t.tap(find.byKey(const ValueKey('add_model')));
            await t.pump(const Duration(milliseconds: 600));
            await t.enterText(find.byType(TextField).first, 'qwen2-7b');
          }));

  // the confirm as its dialog lays it out
  testWidgets(
      'ai activate sheet',
      (t) => render(
          t,
          'ai_activate',
          () => Builder(
                builder: (context) => Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      child: ActivatePrompt(
                        role: 'generation.chat',
                        model: 'qwen2-7b',
                        current: 'qwen2.5-14b-instruct',
                        smaller: true,
                        test: HubTest.fromJson({'ok': true, 'speed': 42.0, 'load_ms': 1800, 'checks': <Object>[]}),
                      ),
                    ),
                  ),
                ),
              )));
}
