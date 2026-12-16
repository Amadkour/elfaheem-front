// Gov-org Phase 12 (quality, legal, data protection, leadership views; D-2700 – D-2719): the payload readers, the
// string keys and every plain-value body on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/go_ov_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_ov_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

Widget _s(Widget w) => SingleChildScrollView(child: w);

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _unit = 'وحدة شؤون الطلاب ومكتب الخدمات الطلابية بمبنى الكليات الجديد';

final _home = GoLeadHome.fromJson({
  'needs_me': [
    {'kind': 'minutes', 'title': 'إرسال محضر الجلسة الثانية لمجلس الكلية للجهة الأعلى', 'days': 12, 'overdue': true, 'link': {'kind': 'council_session', 'id': 4, 'council_id': 1}},
    {'kind': 'decision', 'title': 'قرار في القضية ق-26-0001', 'link': {'kind': 'legal_case', 'id': 2}},
    {'kind': 'request', 'title': 'طلب عام — SEC-26-0007', 'days': 3, 'link': {'kind': 'request', 'id': 9}},
  ],
  'is_leader': true,
  'is_head': false,
  'units': [
    {'dept_id': 1, 'name_ar': _unit, 'pending': 14, 'stuck': 3},
  ],
  'vacant_heads': [
    {'position_id': 3, 'title': 'رئيس قسم الرياضيات'},
  ],
  'expiring_delegations': [
    {'to': _long, 'from': _long, 'ends_on': '2026-12-20'},
  ],
  'cards': [
    {'key': 'money', 'title_ar': 'صفحة الأموال وجرار الموازنة', 'pending': true, 'phase': 8},
    {'key': 'war_room', 'title_ar': 'لوحة غرفة العمليات بالكنترول', 'value': 3},
  ],
});

final _shelf = GoShelf.fromJson({
  'year': '2026/2027',
  'can_edit': true,
  'summary': {'indicators': 4, 'missing': 2, 'collected': 1, 'approved': 1, 'completeness': 50},
  'standards': [
    {
      'code': '1',
      'title_ar': 'التخطيط الاستراتيجي والقيادة والحوكمة ومتابعة تنفيذ الخطة',
      'indicators': [
        {'id': 1, 'code': '1.1', 'title_ar': 'خطة استراتيجية معتمدة ومعلنة لجميع الأطراف المعنية', 'hint_ar': 'الخطة المعتمدة وقرار مجلس الكلية', 'state': 'missing', 'evidence': []},
        {'id': 2, 'code': '1.2', 'title_ar': 'متابعة', 'state': 'approved', 'evidence': [{'status': 'approved'}, {'status': 'outdated'}]},
      ],
    },
  ],
});

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  tearDownAll(() => translation = {});
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('role home, bottleneck map, KPIs', () {
      expect(_home.needsMe.first.linkKind, 'council_session');
      expect(_home.needsMe.first.councilId, 1);
      expect(_home.seesReports, isTrue);
      expect(_home.vacantHeads.single.$2, 'رئيس قسم الرياضيات');
      expect(_home.cards.first.pending, isTrue);
      expect(_home.cards.last.value, '3');
      final b = GoBottleneck.fromJson({
        'buckets': ['0-3', '4-7', '8-15', '>15'],
        'units': [
          {'dept_id': 1, 'name_ar': _unit, 'cells': {'0-3': 1, '>15': 2}, 'total': 3, 'stuck': 2},
        ],
      });
      expect(b.rows.single.cells['>15'], 2);
      expect(GoBottleneck.fromJson(const {}).buckets.length, 4);
      final k = GoKpiChapter.fromJson({
        'chapter': 'A2',
        'kpis': [
          {'key': 'median_days', 'label_ar': 'وسيط مدة الإنجاز', 'value': 4.0, 'unit': 'يوم', 'link': {'kind': 'bottleneck'}},
          {'key': 'sla_pct', 'label_ar': 'الالتزام', 'value': null},
        ],
      });
      expect(k.kpis.first.linkKind, 'bottleneck');
      expect(k.kpis.last.value, isNull);
      expect(GoKpiChapter.fromJson(const {'chapter': 'B2', 'pending': true, 'phase': 8}).phase, 8);
    });

    test('shelf, course files, legal case, DPO console', () {
      expect(_shelf.standards.single.indicators.last.evidence, 1, reason: 'outdated snapshots are not counted');
      expect(_shelf.completeness, 50);
      final f = GoCourseFile.fromJson(const {'id': 1, 'status': 'spec_submitted'});
      expect(f.approveAction, 'approve_spec');
      expect(f.submitAction, isNull);
      expect(GoCourseFile.fromJson(const {'id': 1, 'status': 'spec_approved'}).submitAction, 'submit_report');
      final c = GoLegalCase.fromJson({
        'id': 2,
        'number': 'ق-26-0001',
        'persons': [
          {'name': _long},
        ],
        'sessions': [
          {'on': '2026-12-10', 'text': 'سماع أقوال'},
        ],
      });
      expect(c.persons.single, _long);
      expect(c.sessions.single, contains('سماع أقوال'));
      final d = GoDpoConsole.fromJson({
        'breaches': [
          {'id': 1, 'title': 'تسريب', 'status': 'detected', 'countdown': {'hours_left': 9.5, 'overdue': false}},
        ],
        'consents': {'given': 4, 'withdrawn': 1},
        'dsr': {
          'summary': {'total': 3, 'on_time_pct': 67},
          'requests': [
            {'late': true},
            {'late': false},
          ],
        },
        'retention': {
          'due_for_review': [
            {'id': 1, 'number': 'و-26-0001', 'subject': null},
          ],
        },
      });
      expect(d.dueLetters.single, ('و-26-0001', null));
      expect(goDueLetter('و-26-0001', null), 'و-26-0001 — سري');
      expect(goDueLetter('و-26-0002', 'موضوع'), 'و-26-0002 — موضوع');
      expect(d.breaches.single.hoursLeft, 9.5);
      expect(d.breaches.single.next, 'assessed');
      expect((d.dsrLate, d.dsrOnTimePct, d.dueForReview), (1, 67, 1));
      expect(GoBreach.fromJson(const {'id': 1, 'status': 'closed'}).next, isNull);
    });

    test('every gov.ov_ key used by the pages has Arabic and English; no «كورس»', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final src = File('lib/features/org/govorg/go_ov_pages.dart').readAsStringSync();
      final keys = {for (final m in RegExp(r"gs\('([a-z0-9_]+)'\)").allMatches(src)) m.group(1)!};
      final dynamicKeys = [
        for (final s in ['not_started', 'spec_submitted', 'spec_approved', 'report_submitted', 'report_approved', 'missing', 'collected', 'approved', 'registered', 'in_progress', 'memo_submitted', 'decided', 'closed', 'detected', 'assessed', 'authority_notified', 'subjects_notified', 'open', 'done', 'verified', 'planned']) 'ov_st_$s',
        for (final i in [0, 1, 2, 3]) 'ov_bucket_$i',
        for (final c in ['a2', 'b1', 'b2', 'b3', 'b6', 'b7', 'b9']) 'ov_ch_$c',
        for (final k in ['investigation', 'legal_opinion', 'lawsuit_followup', 'grievance_review']) 'ov_lk_$k',
        for (final d in ['archive', 'penalty', 'to_university', 'to_prosecution']) 'ov_ld_$d',
        'ov_cf_submit_spec', 'ov_cf_submit_report', 'ov_cf_ask_url', 'ov_cf_ask_reason', 'ov_cf_ask_council_ref',
        'ov_breach_ask_assessment', 'ov_breach_ask_authority_ref',
      ];
      expect(keys, isNotEmpty);
      for (final k in {...keys, ...dynamicKeys}) {
        final e = t['gov.$k'];
        expect(e, isA<Map>(), reason: 'gov.$k');
        expect('${e['ar']}'.trim(), isNotEmpty, reason: 'gov.$k ar');
        expect('${e['en']}'.trim(), isNotEmpty, reason: 'gov.$k en');
        expect('${e['ar']}', isNot(contains('كورس')), reason: 'gov.$k');
      }
    });
  });

  group('layout', () {
    testWidgets('role home zone and leadership cards', (t) async {
      await expectNoLayoutErrors(t, () => _s(GoNeedsMeBody(rows: _home.needsMe, onOpen: (_) {})));
      await expectNoLayoutErrors(t, () => _s(const GoNeedsMeBody(rows: [])));
      await expectNoLayoutErrors(t, () => _s(GoLeadCardsBody(home: _home, onOpen: (_) {})));
      await expectNoLayoutErrors(t, () => _s(const GoLeadCardsBody(home: GoLeadHome())));
    });

    testWidgets('bottleneck map, stuck list, KPIs', (t) async {
      final b = GoBottleneck.fromJson({
        'units': [
          for (var i = 0; i < 3; i++) {'dept_id': i, 'name_ar': _unit, 'cells': {'0-3': 120, '4-7': 4, '8-15': 0, '>15': 1000}, 'total': 1124, 'stuck': 1000},
        ],
      });
      await expectNoLayoutErrors(t, () => _s(GoBottleneckBody(map: b, onCell: (_, _) {})));
      await expectNoLayoutErrors(t, () => _s(const GoBottleneckBody(map: GoBottleneck())));
      final items = [
        for (var i = 0; i < 3; i++) GoStuckItem(id: i, number: 'SEC-26-00$i', title: 'طلب إفادة بالقيد للتقديم إلى جهة العمل والتأمينات', holder: _long, days: 41, overdue: i.isEven),
      ];
      await expectNoLayoutErrors(t, () => _s(GoStuckBody(items: items, onOpen: (_) {}, onNudge: (_) {})));
      await expectNoLayoutErrors(t, () => _s(const GoStuckBody(items: [])));
      final ch = [
        GoKpiChapter.fromJson({
          'chapter': 'A2',
          'kpis': [
            for (var i = 0; i < 8; i++) {'key': 'k$i', 'label_ar': 'الالتزام بالمدة المحددة لإنجاز الطلبات', 'value': 1234567, 'unit': 'يوم'},
          ],
        }),
        const GoKpiChapter(chapter: 'B2', pending: true, phase: 8),
      ];
      await expectNoLayoutErrors(t, () => _s(GoKpisBody(chapters: ch)));
    });

    testWidgets('quality shelf and course files', (t) async {
      await expectNoLayoutErrors(t, () => _s(GoShelfBody(shelf: _shelf, onAdd: (_) {}, onCollect: () {})));
      await expectNoLayoutErrors(t, () => _s(GoShelfBody(shelf: const GoShelf(), onImport: () {})));
      final files = [
        GoCourseFile(id: 1, course: 'هياكل البيانات والخوارزميات المتقدمة', dept: _unit, coordinator: _long, mine: true),
        const GoCourseFile(id: 2, course: 'قواعد البيانات', status: 'report_submitted', qualityChecked: true),
        const GoCourseFile(id: 3, course: 'الشبكات', status: 'report_approved', complete: true),
      ];
      await expectNoLayoutErrors(t, () => _s(GoCourseFilesBody(files: files, pct: 33, onAct: (_, _) {})));
      await expectNoLayoutErrors(t, () => _s(const GoCourseFilesBody(files: [])));
    });

    testWidgets('improvement board', (t) async {
      final cols = goQaBoard({
        'columns': {
          'open': [
            {'id': 1, 'title': 'تحديث توصيفات مقررات الفرقة الرابعة وفق المعايير الأكاديمية المرجعية', 'dept': _unit, 'owner': _long, 'due_on': '2026-01-01', 'late': true},
          ],
          'verified': [
            {'id': 2, 'title': 'دليل الطالب', 'due_on': '2026-03-01'},
          ],
        },
      });
      expect(cols.map((c) => c.$1), ['open', 'in_progress', 'done', 'verified']);
      expect(cols.first.$2.single.late, isTrue);
      await expectNoLayoutErrors(t, () => _s(GoQaBoardBody(columns: cols)));
      await expectNoLayoutErrors(t, () => _s(GoQaBoardBody(columns: goQaBoard(const {}))));
    });

    testWidgets('a withheld stuck title shows the number with «سري»; the shelf tile is staff only', (t) async {
      final i = GoStuckItem.fromJson({'id': 1, 'number': 'SEC-26-0007', 'title': null, 'days': 4});
      expect(goStuckTitle(i), 'SEC-26-0007 — سري');
      expect(goStuckTitle(GoStuckItem.fromJson({'id': 2, 'number': 'A-1', 'title': 'طلب'})), 'A-1 طلب');
      late int staffTiles, otherTiles;
      await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
        staffTiles = goOvAdminTiles(c, 1).length;
        otherTiles = goOvAdminTiles(c, 1, staff: false).length;
        return const SizedBox();
      })));
      expect(otherTiles, staffTiles - 1);
    });

    testWidgets('audits and surveys', (t) async {
      final a = GoAudit.fromJson({'id': 1, 'title': _unit, 'kind': 'external', 'dept': _unit, 'visit_on': '2026-12-20', 'findings': [1, 2], 'status': 'planned'});
      await expectNoLayoutErrors(t, () => _s(GoAuditsBody(audits: [a, a], onFinish: (_) {})));
      await expectNoLayoutErrors(t, () => _s(const GoAuditsBody(audits: [])));
      final x = GoSurvey.fromJson({'id': 1, 'title': _unit, 'status': 'published', 'responses': 3, 'visible': false});
      expect(goAudits({'audits': [{'id': 2}]}).single.status, 'planned');
      await expectNoLayoutErrors(t, () => _s(GoSurveysBody(surveys: [x, x])));
      await expectNoLayoutErrors(t, () => _s(const GoSurveysBody(surveys: [])));
    });

    testWidgets('legal register, a case, the DPO console', (t) async {
      final c = GoLegalCase(id: 1, number: 'ق-26-0001', kind: 'investigation', status: 'memo_submitted', subject: 'واقعة إدارية بشأن فقد مستندات من أرشيف شؤون الطلاب', persons: [_long, _long], sessions: ['2026-12-10 — سماع أقوال الشهود ومواجهة المحال للتحقيق'], memo: 'مذكرة بنتيجة التحقيق', decision: 'to_university');
      await expectNoLayoutErrors(t, () => _s(GoLegalBody(cases: [c, c], onOpen: (_) {})));
      await expectNoLayoutErrors(t, () => _s(const GoLegalBody(cases: [])));
      await expectNoLayoutErrors(t, () => _s(GoCaseBody(legalCase: c)));
      final d = GoDpoConsole(
        breaches: [
          const GoBreach(id: 1, title: 'تسريب كشف درجات الفرقة الثالثة عبر مجموعة مراسلة عامة', hoursLeft: 9.4),
          const GoBreach(id: 2, title: 'خرق', status: 'authority_notified', subjectsDue: '2026-12-20'),
          const GoBreach(id: 3, title: 'خرق', overdue: true, hoursLeft: -3),
        ],
        breakGlass: const [(_long, 'متابعة عاجلة من الجامعة', '2026-12-16T10:00:00')],
        consentsGiven: 1200,
        consentsWithdrawn: 13,
        dsrTotal: 25,
        dsrLate: 2,
        dsrOnTimePct: 92,
        dueForReview: 140,
        dueLetters: [('و-26-0001', null), ('و-26-0002', _unit)],
      );
      await expectNoLayoutErrors(t, () => _s(GoDpoBody(console: d, onAdvance: (_) {})));
      await expectNoLayoutErrors(t, () => _s(const GoDpoBody(console: GoDpoConsole())));
    });
  });
}
