// Showcase F3 layout: the submit wizard (every step), the mine page body and the consent card with worst-case data
// at 320x640 and 1400x900, Arabic and English, text x1.3.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/org/showcase/sc_api.dart';
import 'package:flutter_education_app/features/org/showcase/sc_consent_card.dart';
import 'package:flutter_education_app/features/org/showcase/sc_media_upload.dart';
import 'package:flutter_education_app/features/org/showcase/sc_mine_page.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_education_app/features/org/showcase/sc_submit_wizard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _long = 'مشروع نظام الري الذكي المعتمد على إنترنت الأشياء والذكاء الاصطناعي لإدارة موارد المياه في المناطق الصحراوية ' * 2;

ScCard _card(int id, String status, {String stage = '', String note = ''}) => ScCard(
      id: id,
      title: _long,
      summary: _long,
      programTitle: 'قسم علوم الحاسب والذكاء الاصطناعي ونظم المعلومات',
      levelLabel: 'الفرقة الرابعة',
      year: 2026,
      status: status,
      stage: stage,
      hasSupervisor: true,
      decisionNote: note,
      students: [for (var i = 0; i < 8; i++) ScMember(userId: i, name: '', showName: false)],
    );

void main() {
  testWidgets('wizard: every step', (tester) async {
    final api = FakeScApi()
      ..directory.addAll([ScPerson(userId: 5, name: 'طالب باسم طويل جدا جدا ' * 3, levelLabel: 'الفرقة الثالثة')]);
    var p = await api.create(ScDraft(
      title: _long,
      summary: _long,
      team: [ScMember(userId: 5, name: 'طالب باسم طويل جدا جدا ' * 3, roleLabel: _long)],
      links: [const ScLink(kind: 'repo', url: 'https://example.com/a/very/long/path/to/the/repository/that/never/ends/here')],
    ));
    for (var i = 0; i < 14; i++) {
      await api.uploadMedia(p.id, name: 'صورة طويلة الاسم جدا جدا $i.png', bytes: Uint8List(3));
    }
    await api.uploadMedia(p.id, name: 'تقرير.pdf', bytes: Uint8List(3));
    p = await api.project(p.id);
    for (var step = 0; step < scWizardSteps; step++) {
      await expectNoLayoutErrors(
        tester,
        () => ScSubmitWizardPage(api: api, initial: p, initialStep: step, settings: const ScSettings(requireSupervisor: true)),
        scaffold: false,
      );
    }
  });

  testWidgets('wizard progress and preview with worst-case text', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        for (var s = 0; s < scWizardSteps; s++) ScWizardProgress(step: s),
        ScWizardPreview(title: _long, summary: _long, teamLine: _long, chips: [_long, 'الفرقة الرابعة'], tags: ['ذكاء', 'IoT', _long]),
        const ScWizardPreview(title: '', summary: ''),
      ]),
    );
  });

  testWidgets('media grid', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ScMediaGrid(media: [
        ScMedia(id: 1, name: _long, isCover: true),
        ScMedia(id: 2, name: _long, kind: 'pdf'),
        ScMedia(id: 3, name: _long, kind: 'video'),
        ScMedia(id: 4, name: 'a.png'),
      ], onRemove: (_) {}, onMakeCover: (_) {}, busyIds: const {2}),
    );
  });

  testWidgets('consent card and checklist', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        ScConsentCard(request: ScConsentRequest(card: _card(1, 'draft'), invitedBy: _long, nominated: true), onAnswer: (_, _) async {}),
        ScConsentChecklist(members: [
          ScMember(userId: 1, name: _long, consent: 'accepted'),
          ScMember(userId: 2, name: '', consent: 'pending'),
          ScMember(userId: 3, name: _long, consent: 'declined'),
        ]),
      ]),
    );
  });

  testWidgets('mine page body: full and empty', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ScMineBody(
        mine: ScMine(
          projects: [_card(1, 'draft'), _card(2, 'submitted', stage: 'supervisor'), _card(3, 'changes', note: _long), _card(4, 'rejected', note: _long), _card(5, 'approved')],
          consents: [ScConsentRequest(card: _card(6, 'draft'), invitedBy: _long)],
          toEndorse: [_card(7, 'submitted', stage: 'supervisor')],
          saved: [_card(8, 'approved')],
        ),
        onConsent: (_, _, _) async {},
        onOpen: (_) {},
        onEdit: (_) {},
        onReview: (_) {},
      ),
    );
    await expectNoLayoutErrors(tester, () => ScMineBody(mine: const ScMine(), onConsent: (_, _, _) async {}, onAdd: () {}));
  });
}
