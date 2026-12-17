// Layout of the Projects Showcase's main page, browse page and project page (SHOWCASE_PLAN §8 F2) with worst-case data:
// a 200-character Arabic title, 8 hidden members, no cover, 0 and 99,999 likes, at 320x640 and 1400x900, ar / en,
// text x 1.3 (expectNoLayoutErrors). The pages run over FakeScApi.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/showcase/sc_api.dart';
import 'package:flutter_education_app/features/org/showcase/sc_browse_page.dart';
import 'package:flutter_education_app/features/org/showcase/sc_cards.dart';
import 'package:flutter_education_app/features/org/showcase/sc_media_view.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_education_app/features/org/showcase/sc_project_page.dart';
import 'package:flutter_education_app/features/org/showcase/sc_vitrine_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _longTitle = List.filled(30, 'نظام ذكي ').join().substring(0, 200);
final _longName = List.filled(6, 'عبدالرحمن').join(' ');

List<ScMember> _hidden(int n) => [for (var i = 0; i < n; i++) ScMember(userId: 50 + i, showName: false)];

ScCard scWorstCard(int id, {int likes = 0, bool award = true, String? cover, bool hidden = true, int program = 1}) => ScCard(
      id: id,
      title: id.isEven ? _longTitle : 'Smart irrigation',
      summary: List.filled(30, 'ملخص طويل جدًا').join(' '),
      coverUrl: cover,
      programId: program,
      programTitle: program == 1 ? 'قسم علوم الحاسب والمعلومات ونظم دعم القرار المتقدمة' : 'Mechatronics',
      levelKey: '4',
      levelLabel: 'الفرقة الرابعة (نظام الساعات المعتمدة)',
      year: 2026,
      tags: const ['الذكاء الاصطناعي التوليدي المتقدم', 'iot', 'زراعة'],
      likesCount: likes,
      viewsCount: 123456,
      savesCount: 99999,
      students: hidden ? _hidden(8) : [ScMember(userId: 2, name: _longName), ScMember(userId: 3, name: _longName), ..._hidden(6)],
      awards: award ? const [ScAward(key: 'best_of_year', labelAr: 'مشروع العام على مستوى الكلية والجامعة', scope: 'org', year: 2026)] : const [],
      featured: award,
      liked: likes > 0,
    );

ScProject scWorstProject(int id, {int likes = 99999}) => ScProject(
      card: scWorstCard(id, likes: likes),
      description: List.filled(80, 'وصف تفصيلي للمشروع ').join(),
      team: _hidden(8),
      supervisors: [ScMember(userId: 9, name: 'د. $_longName', kind: 'supervisor', roleLabel: 'المشرف الرئيس')],
      courseId: 7,
      courseTitle: 'مقرر مشروع التخرج في هندسة البرمجيات وتطبيقات الذكاء الاصطناعي',
      media: const [
        ScMedia(id: 1, kind: 'image', caption: 'لقطة شاشة طويلة الوصف من واجهة التطبيق'),
        ScMedia(id: 2, kind: 'image'),
        ScMedia(id: 3, kind: 'image'),
        ScMedia(id: 4, kind: 'pdf', name: 'التقرير النهائي للمشروع بعد مراجعة المشرف واللجنة.pdf', size: 24000000),
        ScMedia(id: 5, kind: 'video', name: 'demo.mp4'),
      ],
      links: const [
        ScLink(kind: 'repo', url: 'https://github.com/a-very-long-organization-name/a-very-long-repository-name', label: ''),
        ScLink(kind: 'demo', url: 'https://demo.example.org', label: 'عرض تجريبي مباشر للنسخة الأخيرة من التطبيق'),
      ],
      evaluation: const ScEvaluation(gradeLabel: 'امتياز مع مرتبة الشرف', score: 99.5, outOf: 100, public: true),
      related: [scWorstCard(id + 100, likes: 3), scWorstCard(id + 101, award: false)],
      timeline: [ScEvent(kind: 'approved', actorName: _longName, note: 'ملاحظة طويلة من القسم', at: DateTime.utc(2026, 12, 1))],
      me: const ScMe(liked: true, canEdit: true, myConsent: 'accepted'),
    );

Future<FakeScApi> _api({bool empty = false}) async {
  final api = FakeScApi(projects: empty ? const [] : [
    for (var i = 1; i <= 9; i++)
      ScProject(card: scWorstCard(i * 2 + (i.isOdd ? 1 : 0), likes: i.isOdd ? 0 : 99999, program: i % 3 == 0 ? 2 : 1, award: i < 5)),
    scWorstProject(40),
  ]);
  if (!empty) {
    for (final id in [40, 4, 3, 8]) {
      await api.addHighlight(id, const ScScope(year: 2026));
    }
  }
  return api;
}

void main() {
  testWidgets('cards: worst case', (tester) async {
    await expectNoLayoutErrors(tester, () => ListView(padding: EdgeInsets.zero, children: [
          SizedBox(width: 240, child: ScProjectCard(card: scWorstCard(2, likes: 99999), onTap: () {})),
          ScProjectCard(card: scWorstCard(3), onTap: () {}),
          ScFeaturedCard(card: scWorstCard(4), large: true, onTap: () {}),
          ScFeaturedCard(card: scWorstCard(5, award: false), onTap: () {}),
          ScShelfView(title: _longTitle, total: 99999, items: [for (var i = 0; i < 6; i++) scWorstCard(i)], onSeeAll: () {}, onOpen: (_) {}),
          const ScAwardRibbon(label: 'مشروع العام على مستوى الكلية والجامعة والإقليم'),
          ScTeamLine(line: scTeamLine(_hidden(8))),
          const ScLikeCount(count: 99999, liked: true),
          const ScLikeCount(count: 0),
          const ScShelfSkeleton(),
          ScReportCard(media: scWorstProject(1).pdf!),
          ScVideoTile(media: scWorstProject(1).video!),
          ScGallery(images: scWorstProject(1).images),
        ]));
  });

  testWidgets('hidden names never show', (tester) async {
    AppConfig.lang = 'en';
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: ScProjectCard(card: scWorstCard(3)))));
    expect(find.textContaining('Team member'), findsNothing);
    expect(find.textContaining('A team of 8 students'), findsOneWidget);
  });

  testWidgets('vitrine', (tester) async {
    final api = await _api();
    await expectNoLayoutErrors(tester, () => ScVitrinePage(api: api, orgName: 'كلية الحاسبات والمعلومات بجامعة المنوفية', onAdd: () async {}),
        scaffold: false);
  });

  testWidgets('vitrine, year-group tab', (tester) async {
    final api = await _api();
    await expectNoLayoutErrors(tester, () => ScVitrinePage(api: api, orgName: 'FCI'), scaffold: false,
        act: (t) async {
      final tab = find.text('الفرق').evaluate().isNotEmpty ? find.text('الفرق') : find.text('Year groups');
      if (tab.evaluate().isNotEmpty) await t.tap(tab.first, warnIfMissed: false);
    });
  });

  testWidgets('vitrine, empty', (tester) async {
    final api = await _api(empty: true);
    await expectNoLayoutErrors(tester, () => ScVitrinePage(api: api, orgName: 'FCI', onAdd: () async {}), scaffold: false);
  });

  testWidgets('vitrine, loading', (tester) async {
    await expectNoLayoutErrors(tester, () => const Scaffold(body: ScVitrineSkeleton()), scaffold: false);
  });

  testWidgets('browse', (tester) async {
    final api = await _api();
    await expectNoLayoutErrors(tester, () => ScBrowsePage(api: api, title: _longTitle, orgId: 1), scaffold: false);
  });

  testWidgets('browse, split view opens a project', (tester) async {
    final api = await _api();
    await expectNoLayoutErrors(tester, () => ScBrowsePage(api: api, orgId: 1), scaffold: false, act: (t) async {
      final card = find.byKey(const ValueKey('sc.grid.40'));
      if (card.evaluate().isNotEmpty) await t.tap(card.first, warnIfMissed: false);
    });
  });

  testWidgets('browse, nothing found', (tester) async {
    final api = await _api();
    await expectNoLayoutErrors(tester, () => ScBrowsePage(api: api, filter: const ScFilter(q: 'zzz')), scaffold: false);
  });

  testWidgets('project page', (tester) async {
    final api = await _api();
    await expectNoLayoutErrors(tester, () => ScProjectPage(api: api, projectId: 40, orgId: 1, onEdit: (_) {}), scaffold: false);
    expect(api.log, contains('view:40'));
  });

  testWidgets('project page, like toggles', (tester) async {
    final api = await _api();
    await tester.pumpWidget(layoutHost(ScProjectPage(api: api, projectId: 4), scaffold: false));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.byKey(const ValueKey('sc.project.like')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('sc.project.like')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.log, contains('like:4:false'));
  });

  testWidgets('project page, loading', (tester) async {
    await expectNoLayoutErrors(tester, () => Scaffold(body: ScProjectSkeleton(card: scWorstCard(2))), scaffold: false);
  });
}
