// Group A2x-e, systems (super admin): the restyled pieces of live performance, exam settings and AI models with no
// overflow at 320 and 1400 wide, Arabic and English, text at 130 %.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/models_hub/models_hub_api.dart';
import 'package:flutter_education_app/features/admin/admin_exam_policy_page.dart';
import 'package:flutter_education_app/features/admin/live_settings/live_settings_draft.dart';
import 'package:flutter_education_app/features/admin/live_settings/live_settings_page.dart';
import 'package:flutter_education_app/features/admin/models/ai_models_sheets.dart';
import 'package:flutter_education_app/features/admin/models/ai_models_view.dart';
import 'package:flutter_education_app/features/exams/exam_policy.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/redesign/a2x_e_sys_fakes.dart';
import '../layout_harness.dart';

Widget _scroll(Widget child) => SingleChildScrollView(child: child);

void main() {
  testWidgets('live settings view', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => LiveSettingsView(
        draft: A2xSysLiveApi.tuned,
        saved: LiveSettingsDraft.recommended,
        stored: const {'video_codec'},
        onChanged: (_) {},
        onSave: () {},
        onReset: () {},
      ),
    );
  });

  for (var tab = 0; tab < 4; tab++) {
    testWidgets('exam settings tab $tab', (tester) async {
      final p = a2xExamPolicy();
      await expectNoLayoutErrors(
        tester,
        () => _scroll(ExamPolicyBody(
          tab: tab,
          policy: ExamPolicy.fromJson(p),
          methods: [for (final m in p['methods'] as List) ExamMethod.from(m as Map<String, dynamic>)],
          links: [(Icons.grid_on_rounded, 'Bubble sheet types', 'The sheet library and approving the sheets teachers send', () {})],
          onChanged: (_) {},
          onToggle: (_, _) {},
        )),
      );
    });
  }

  testWidgets('ai models: flat list, server card, history', (tester) async {
    final overview = HubOverview.fromJson(a2xHub('overview'));
    final audit = [for (final a in (a2xHub('audit') as Map)['audit'] as List) HubAudit.fromJson(a as Map<String, dynamic>)];
    await expectNoLayoutErrors(
      tester,
      () => _scroll(Column(children: [
        AiModelsFlatList(overview: overview),
        HubServerCard(system: HubSystem.fromJson(a2xHub('system')), onApplyDefaults: () {}),
        AiModelsHistory(audit: audit, overview: overview, me: 1),
      ])),
    );
  });

  testWidgets('ai models: activate and add sheets', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => _scroll(Column(children: [
        ActivatePrompt(
          role: 'generation',
          model: 'qwen2-7b',
          current: 'qwen2.5-14b-instruct',
          test: HubTest.fromJson({'ok': true, 'speed': 42.0, 'load_ms': 1800, 'checks': []}),
        ),
        const AddModelSheet(role: 'generation.chat', initialSource: 'ollama'),
      ])),
    );
  });
}
