// Group A2x-e, systems (super admin): the restyled pieces of live performance, exam settings and AI models with no
// overflow at 320 and 1400 wide, Arabic and English, text at 130 %.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/models_hub/models_hub_api.dart';
import 'package:flutter_education_app/features/admin/admin_exam_more.dart';
import 'package:flutter_education_app/features/admin/admin_exam_policy_page.dart';
import 'package:flutter_education_app/features/admin/admin_feedback_settings.dart' show FeedbackSettings;
import 'package:flutter_education_app/features/admin/sup/sup_parts_d.dart' show SupGrid;
import 'package:flutter_education_app/features/exams/paper/templates/omr_templates.dart' show OmrTemplateRow, groupFamilies;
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
      ),
    );
  });

  for (var tab = 0; tab < 3; tab++) {
    testWidgets('exam settings tab $tab', (tester) async {
      final p = a2xExamPolicy();
      await expectNoLayoutErrors(
        tester,
        () => _scroll(ExamPolicyBody(
          tab: tab,
          policy: ExamPolicy.fromJson(p),
          methods: [for (final m in p['methods'] as List) ExamMethod.from(m as Map<String, dynamic>)],
          onChanged: (_) {},
          onToggle: (_, _) {},
        )),
      );
    });
  }

  testWidgets('exam settings: parents, sheets, data and marks', (tester) async {
    final sheets = groupFamilies([for (final m in a2xSheets()) OmrTemplateRow.fromJson(m)]);
    await expectNoLayoutErrors(
      tester,
      () => _scroll(SupGrid(children: [
        ExamParentsCard(value: 'when_published', onChanged: (_) {}),
        ExamSheetsCard(families: sheets, onLibrary: () {}),
        ExamDataCard(
            settings: const FeedbackSettings(enabled: true, records: 84210), onSave: (_) {}, onExport: () {}, onMore: () {}),
        ExamFlagsCard(flags: const ExamFlags(perExam: 20, perCourse: 200), onSave: (_) {}, onMore: () {}),
      ])),
    );
  });

  testWidgets('ai models: flat list, server card, history', (tester) async {
    final overview = HubOverview.fromJson(a2xHub('overview'));
    final audit = [for (final a in (a2xHub('audit') as Map)['audit'] as List) HubAudit.fromJson(a as Map<String, dynamic>)];
    await expectNoLayoutErrors(
      tester,
      () => _scroll(Column(children: [
        HubTasksBoard(overview: overview, actions: AiModelsActions(onRollback: (_) {}), onOpen: (_) {}),
        HubTasksBoard(overview: HubOverview.fromJson(a2xAiOverview()), onOpen: (_) {}),
        AiModelsFlatList(
            overview: HubOverview.fromJson(a2xAiOverview()),
            actions: AiModelsActions(onActivate: (_) {}, onTest: (_) {}, onDelete: (_) {}, onFallback: (_, _) {})),
        AiModelsFlatList(overview: overview, actions: AiModelsActions(onActivate: (_) {}, onDownload: (_) {}, onTest: (_) {}, onDelete: (_) {})),
        HubServerCard(system: HubSystem.fromJson(a2xAiSystem())),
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
        AddModelSheet(role: 'generation.chat', initialSource: 'ollama', name: 'qwen2-7b', system: HubSystem.fromJson(a2xAiSystem()), library: HubOverview.fromJson(a2xAiOverview()).roles.first.models),
        const AddModelSheet(role: 'embedding', initialSource: 'hf'),
      ])),
    );
  });
}
