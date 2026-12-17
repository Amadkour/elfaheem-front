// The showcase curation board (SHOWCASE_PLAN F4): the card, the column tabs, the board over FakeScApi, the front tab,
// the note / meta / settings sheets with worst-case data at 320x640 and 1400x900, Arabic and English, text x1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/org/showcase/sc_api.dart';
import 'package:flutter_education_app/features/org/showcase/sc_curation_page.dart';
import 'package:flutter_education_app/features/org/showcase/sc_highlights_editor.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_education_app/features/org/showcase/sc_settings_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

final _long = 'نظام ذكي لإدارة الموارد المائية والري الدقيق في الأراضي الصحراوية باستخدام إنترنت الأشياء والتعلم الآلي ' * 2;

ScCard _card(int id, {String status = 'submitted', String stage = 'curator', bool rec = false}) => ScCard(
      id: id,
      title: _long,
      summary: _long,
      programId: 1,
      programTitle: 'قسم علوم الحاسب والذكاء الاصطناعي ونظم المعلومات',
      levelKey: '4',
      levelLabel: 'الفرقة الرابعة',
      year: 2026,
      tags: List.generate(8, (i) => 'وسم طويل جدًا رقم $i'),
      students: [for (var i = 0; i < 8; i++) ScMember(userId: i, name: '', showName: false)],
      awards: const [ScAward(key: 'best_of_year'), ScAward(key: 'impact')],
      status: status,
      stage: stage,
      hasSupervisor: true,
      supervisorName: 'د. أحمد محمد علي عبد الرحمن الشافعي',
      recommendedToOrg: rec,
      featured: true,
      decisionNote: _long,
      likesCount: 99999,
    );

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    mockRequestPlugins();
  });

  FakeScApi api() => FakeScApi(canCurate: true, projects: [
        for (var i = 1; i <= 4; i++) ScProject(card: _card(i)),
        ScProject(card: _card(9, status: 'approved', stage: '', rec: true)),
      ]);

  testWidgets('board card with every badge and action', (t) async {
    await expectNoLayoutErrors(t, () => ListView(children: [
          ScBoardCard(card: _card(1), column: 'review', actions: [for (final k in ['a', 'b', 'c']) ScCardAction(k, 'اطلب تعديلًا طويلًا', Icons.edit, () {})]),
        ]));
  });

  testWidgets('column tabs with huge counts', (t) async {
    await expectNoLayoutErrors(t, () => ScColumnTabs(counts: const {'review': 99999, 'changes': 1234}, selected: 'review', onChanged: (_) {}));
  });

  testWidgets('the board view', (t) async {
    await expectNoLayoutErrors(t, () => ScCurationView(api: api(), canSettings: true));
  });

  testWidgets('the front tab', (t) async {
    final a = api();
    await expectNoLayoutErrors(t, () => ScCurationView(api: a), act: (t) async {
      await t.tap(find.byKey(const ValueKey('org.segment.front')));
    });
  });

  testWidgets('sheets', (t) async {
    await expectNoLayoutErrors(t, () => ScNoteSheet(title: _long, confirmLabel: _long, required: true));
    await expectNoLayoutErrors(t, () => ScMetaSheet(card: _card(1), programs: [ScFacet(id: 1, title: _long)], levels: [const ScFacet(key: '4', title: 'الفرقة الرابعة')], years: const [2024, 2025, 2026]));
    await expectNoLayoutErrors(t, () => ScSettingsSheet(initial: const ScSettings(), onSave: (_) async => true));
  });

  testWidgets('highlights list', (t) async {
    final items = [for (var i = 1; i <= 3; i++) ScHighlight(id: i, card: _card(i), awardKey: 'best_of_year')];
    await expectNoLayoutErrors(t, () => ScHighlightsList(items: items, max: 3, onReorder: (_, _) {}, onRemove: (_) {}, onAdd: () {}));
    await expectNoLayoutErrors(t, () => ScHighlightsList(items: const [], onReorder: (_, _) {}, onRemove: (_) {}, onAdd: () {}));
  });
}
