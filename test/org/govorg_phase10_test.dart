// Gov-org Phase 10 (B7 postgraduate, research, cultural relations, library; D-2660 – D-2679): the payload readers,
// the string keys and every plain-value body on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/go_models.dart' show gs;
import 'package:flutter_education_app/features/org/org_v3.dart' show orgErrorText;
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/org/govorg/go_pg_forms.dart';
import 'package:flutter_education_app/features/org/govorg/go_pg_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_pg_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _title = 'تحسين خوارزميات الجدولة الزمنية للجامعات باستخدام التعلم المعزز متعدد الوكلاء في البيئات الموزعة';

Map<String, dynamic> _file({String state = 'thesis_registered'}) => {
      'id': 4,
      'user_id': 9,
      'name': _long,
      'degree': 'phd',
      'state': state,
      'at_risk': true,
      'extended': true,
      'semester': 9,
      'max_semesters': 10,
      'max_date': '2027-10-16',
      'supervisors': [
        {'id': 1, 'user_id': 2, 'name': _long, 'role': 'main'},
        {'id': 2, 'user_id': 3, 'name': _long, 'role': 'co'},
      ],
      'title_ar': _title,
      'profile_version': 1,
      'latest_profile_version': 2,
      'can_manage': true,
      'road': [
        for (final k in ['admission', 'courses', 'seminar', 'registration', 'reports', 'publication', 'similarity', 'committee', 'defense', 'award'])
          {
            'key': k,
            'status': k == 'similarity' ? 'blocked' : (k == 'admission' ? 'done' : 'due'),
            'missing': k == 'similarity'
                ? [
                    {'rule': 'PGR-R19', 'text': 'نسبة الاقتباس 31% أعلى من الحد المسموح به في لائحة الكلية'},
                  ]
                : null,
          },
      ],
      'checklist': [
        {'key': 'thesis_registered', 'ok': true, 'rule': 'PGR-R2'},
        {'key': 'publications', 'ok': false, 'rule': 'PGR-R18', 'missing': 'المطلوب 2 بحث منشور في Scopus أو Web of Science، والمسجل 1.'},
      ],
      'milestones': [
        {'key': 'max_duration', 'due': '2027-10-16', 'rule': 'PGR-R15', 'status': 'upcoming'},
        {'key': 'report_3', 'due': '2026-11-01', 'rule': 'PGR-R16', 'status': 'overdue', 'override_reason': 'تأجيل بقرار مجلس القسم لظروف السفر'},
      ],
      'clock': [
        {'kind': 'suspension', 'from': '2026-01-01', 'decision_ref': 'ك/44'},
      ],
      'committees': [
        {
          'id': 1,
          'status': 'expired',
          'members': [
            {'name': _long},
            {'name': _long},
            {'name': _long},
          ],
          'chair': _long,
          'expires_on': '2026-06-01',
        },
      ],
    };

Map<String, dynamic> _claim() => {
      'id': 3,
      'status': 'on_hold_no_funds',
      'publication': {'title': _title},
      'band': 'Q1',
      'amount': 7500,
      'shares': [
        {'name': _long, 'amount': 3750, 'pct': 50},
        {'name': _long, 'amount': 3750, 'pct': 50},
      ],
      'funds': {'answer': 'unavailable', 'reason': 'البند مستنفد حتى بداية السنة المالية الجديدة'},
      'trail': [
        for (final s in ['submitted', 'verified', 'approved', 'payment_requested', 'on_hold_no_funds']) {'status': s, 'at': '2026-12-16T10:00:00', 'by': _long, 'note': s == 'on_hold_no_funds' ? 'البند مستنفد' : null},
      ],
      'actions': ['recheck', 'forfeit'],
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');
  _extraTests();

  group('readers', () {
    test('file, road, checklist, clock and committees', () {
      final f = GoPgFile.fromJson(_file());
      expect(f.row.atRisk, isTrue);
      expect(f.road, hasLength(10));
      expect(f.road.firstWhere((s) => s.key == 'similarity').missing.single, contains('PGR-R19'));
      expect(f.checklist.where((c) => !c.ok), hasLength(1));
      expect(f.milestones.last.overrideReason, isNotNull);
      expect(f.onOldProfile, isTrue);
      expect(f.committees.single.members, hasLength(3));
      expect(GoPgFile.fromJson(const {}).road, isEmpty);
    });

    test('claim, calculator, mobility, desk and the chips', () {
      final c = GoPgClaim.fromJson(_claim());
      expect(c.amount, 7500);
      expect(c.trail.map((t) => t.status).last, 'on_hold_no_funds');
      expect(c.fundsReason, contains('مستنفد'));
      expect(GoPgClaim.fromJson(const {'id': 1, 'amount': null}).amount, isNull);
      final k = GoPgCalc.fromJson({
        'band': 'Q1',
        'amount': 7500,
        'shares': [
          {'name': 'أ', 'amount': 3750},
        ],
        'proofs': ['copy'],
      });
      expect(k.shares.single.amount, 3750);
      final m = GoPgMobility.fromJson({'id': 1, 'status': 'travelling', 'next_report': {'due': '2026-10-01', 'status': 'overdue'}, 'held': true});
      expect(m.nextReportStatus, 'overdue');
      final d = GoPgDesk.fromJson({
        'borrower': {
          'user_id': 3,
          'name': _long,
          'loans': [
            {'id': 1, 'title': 'كتاب', 'status': 'on_loan'},
          ],
          'clearance': {
            'status': 'has_dues',
            'items': [
              {'title': 'كتاب'},
            ],
          },
        },
      });
      expect(d.clearance, 'has_dues');
      expect(d.dues.single, 'كتاب');
      expect(goPgChip('paid'), GovChipCategory.positive);
      expect(goPgChip('on_hold_no_funds'), GovChipCategory.withOther);
      expect(goPgChip('has_dues'), GovChipCategory.negative);
    });

    test('every gov.pg_ key used by the pages has Arabic and English', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final src = File('lib/features/org/govorg/go_pg_pages.dart').readAsStringSync() + File('lib/features/org/govorg/go_pg_forms.dart').readAsStringSync();
      final keys = {for (final m in RegExp(r"gs\('([a-z0-9_]+)'").allMatches(src)) m.group(1)!};
      expect(keys, isNotEmpty);
      for (final k in keys) {
        final e = t['gov.$k'];
        expect(e, isA<Map>(), reason: 'gov.$k');
        expect('${e['ar']}'.trim(), isNotEmpty, reason: 'gov.$k ar');
        expect('${e['en']}'.trim(), isNotEmpty, reason: 'gov.$k en');
      }
      for (final p in ['pg_st_', 'pg_station_', 'pg_claim_do_', 'pg_do_', 'pg_area_']) {
        expect(t.keys.where((k) => k.startsWith('gov.$p')), isNotEmpty, reason: p);
      }
      expect(t.keys.where((k) => k.startsWith('gov.pg_st_')).length, 15);
      expect(t.keys.where((k) => k.startsWith('gov.pg_station_')).length, 10);
      expect(t['gov.pg_radar_none']['ar'], 'لا توجد مواعيد خلال 90 يومًا');
      final all = t.entries.where((e) => e.key.startsWith('gov.pg_')).map((e) => '${(e.value as Map)['ar']}').join(' ');
      expect(all, isNot(contains('كورس')));
    });
  });

  group('layout', () {
    testWidgets('sector home, students, file and seats', (t) async {
      final home = GoPgHome.fromJson({
        'can': {'postgraduate': true, 'research': true, 'cultural': true, 'library': true},
        'counts': {'postgraduate': 120, 'research': 4, 'cultural': 3, 'library': 57},
        'memos_waiting': 2,
        'radar': [
          {'enrollment_id': 4, 'name': _long, 'key': 'max_duration', 'due': '2027-01-01', 'days_left': 16, 'at_risk': true},
          {'enrollment_id': 5, 'name': _long, 'key': 'report_2', 'due': '2026-12-01', 'days_left': -15},
        ],
      });
      await expectNoLayoutErrors(t, () => GoPgHomeBody(home: home, onArea: (_) {}, onRadar: (_) {}));
      await expectNoLayoutErrors(t, () => const GoPgHomeBody(home: GoPgHome(can: {'postgraduate': true})));
      final rows = [GoPgRow.fromJson(_file()), GoPgRow.fromJson(_file(state: 'award_in_councils'))];
      await expectNoLayoutErrors(t, () => GoPgStudentsBody(rows: rows, selected: const {4}, onToggle: (_) {}, onOpen: (_) {}, onMemos: () {}, onRisk: (_) {}, onSeats: () {}));
      await expectNoLayoutErrors(t, () => const GoPgStudentsBody(rows: []));
      await expectNoLayoutErrors(t, () => GoPgPubsBody(pubs: [GoPgPublication.fromJson({'id': 1, 'title': _title, 'venue': _long, 'quartile': 'Q1', 'verified': false})], onVerify: (_) {}));
      await expectNoLayoutErrors(t, () => const GoPgPubsBody(pubs: []));
      const ms = [
        GoPgDraftMember(userId: 1, name: _long, rank: 'professor', supervisor: true),
        GoPgDraftMember(name: _long, rank: 'associate_professor', external: 'university'),
        GoPgDraftMember(userId: 3, name: _long, rank: 'lecturer'),
      ];
      await expectNoLayoutErrors(t, () => GoPgCommitteeBody(degree: 'phd', members: ms, kinship: true, onAddPerson: () {}, onAddOutsider: () {}, onRemove: (_) {}, onSupervisor: (_) {}, onKinship: (_) {}, onSubmit: () {}));
      await expectNoLayoutErrors(t, () => const GoPgCommitteeBody(degree: 'master', members: [], kinship: false));
      final profile = GoPgProfile.fromJson({
        'degree': 'phd',
        'version': 3,
        'numbers': {'min_months': 24, 'max_semesters': 10, 'extension_semesters': 4, 'suspension_max_months': 12, 'report_months': 6, 'negative_reports': 2, 'registration_months': 12, 'publications': 2, 'committee_months': 6, 'defense_wait_days': 15, 'supervisor_change_months': 6},
      });
      await expectNoLayoutErrors(t, () => GoPgProfilesBody(profiles: [profile], canEdit: true, onEdit: (_) {}));
      await expectNoLayoutErrors(t, () => const GoPgProfilesBody(profiles: []));
      await expectNoLayoutErrors(t, () => GoPgProfileForm(profile: profile));
      final scheme = GoPgScheme.fromJson({
        'id': 2,
        'name': _title,
        'version': 2,
        'status': 'active',
        'decision_ref': 'ق/2026/118',
        'rules': {'tier_basis': 'quartile', 'bands': {'Q1': 5000, 'Q2': 3000}, 'share_rule': 'equal_internal', 'payer': 'faculty', 'budget_line': '2-1'},
      });
      await expectNoLayoutErrors(t, () => GoPgSchemesBody(schemes: [scheme], canEdit: true, onNew: () {}, onEdit: (_) {}, onTry: (_) {}, onStatus: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoPgSchemesBody(schemes: []));
      await expectNoLayoutErrors(t, () => GoPgSchemeForm(scheme: scheme));
      await expectNoLayoutErrors(t, () => const GoPgSchemeForm());
      for (final s in ['enrolled', 'thesis_registered', 'suspended', 'defended']) {
        await expectNoLayoutErrors(t, () => GoPgFileBody(file: GoPgFile.fromJson(_file(state: s)), onAction: (_) {}));
      }
      await expectNoLayoutErrors(t, () => GoPgFileBody(file: GoPgFile.fromJson(const {'id': 1})));
      final seats = [
        GoPgSeat.fromJson({'user_id': 1, 'name': _long, 'rank': 'professor', 'used': 20, 'cap': 20, 'students': [{'name': _long}, {'name': _long}]}),
        GoPgSeat.fromJson({'user_id': 2, 'name': _long, 'rank': 'lecturer', 'used': 3, 'cap': 10}),
      ];
      await expectNoLayoutErrors(t, () => GoPgSeatsBody(seats: seats));
      await expectNoLayoutErrors(t, () => const GoPgSeatsBody(seats: []));
    });

    testWidgets('rewards, calculator, mobility and the library desk', (t) async {
      final c = GoPgClaim.fromJson(_claim());
      await expectNoLayoutErrors(t, () => GoPgClaimsBody(claims: [c, c], onOpen: (_) {}, onNew: () {}));
      await expectNoLayoutErrors(t, () => const GoPgClaimsBody(claims: []));
      await expectNoLayoutErrors(t, () => GoPgClaimBody(claim: c, onAction: (_) {}));
      await expectNoLayoutErrors(t, () => GoPgClaimBody(claim: GoPgClaim.fromJson(const {'id': 1})));
      final k = GoPgCalc.fromJson({
        'band': 'Q1',
        'amount': 7500,
        'shares': [
          {'name': _long, 'amount': 3750},
          {'name': _long, 'amount': 3750},
        ],
        'proofs': ['نسخة البحث', 'إثبات الفهرسة'],
        'errors': ['لا يظهر انتماء الجامعة على البحث.'],
      });
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: GoPgCalcBody(calc: k, onSubmit: () {})));
      final ms = [
        for (final s in ['proposed', 'travelling', 'returned'])
          GoPgMobility.fromJson({
            'id': 1,
            'name': _long,
            'type': 'scientific_mission',
            'host': 'جامعة لودفيغ ماكسيميليان في ميونخ - كلية الرياضيات والمعلوماتية',
            'from': '2026-01-01',
            'to': '2026-12-31',
            'status': s,
            'next_report': {'due': '2026-07-01', 'status': 'overdue'},
            'held': true,
            'service_until': '2027-12-31',
          }),
      ];
      await expectNoLayoutErrors(t, () => GoPgMobilityBody(cases: ms, onAction: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoPgMobilityBody(cases: []));
      final d = GoPgDesk.fromJson({
        'borrower': {
          'user_id': 3,
          'name': _long,
          'loans': [
            {'id': 1, 'title': _title, 'status': 'overdue', 'due_on': '2026-12-01'},
          ],
          'clearance': {
            'status': 'has_dues',
            'items': [
              {'title': _title},
            ],
          },
        },
        'overdue': [
          {'id': 1, 'title': _title, 'name': _long, 'due_on': '2026-12-01'},
        ],
        'theses': [
          {'title': _title, 'user': _long, 'receipt_no': 'LIB-26-0001'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoPgDeskBody(desk: d, onFind: () {}, onLend: () {}, onLoan: (_, _) {}, onDeposit: () {}));
      await expectNoLayoutErrors(t, () => const GoPgDeskBody(desk: GoPgDesk(mode: 'external_catalogue')));
    });
  });
}

// (3) verified flag and (1) hidden pay are read tolerantly
void _extraTests() {
  group('Phase 10 review additions', () {
    test('the new back codes have their own texts', () {
      for (final c in ['defense_not_held', 'pg_state', 'person_not_member', 'dept_not_found', 'number_invalid', 'date_invalid', 'list_invalid']) {
        final txt = orgErrorText(ApiException(statusCode: 409, message: 'raw', code: c));
        expect(txt, isNot('raw'), reason: c);
        expect(txt, isNot(contains('كورس')), reason: c);
      }
    });
    test('a paper without the flag counts as verified; verified false waits', () {
      expect(GoPgPublication.fromJson({'id': 1}).verified, true);
      expect(GoPgPublication.fromJson({'id': 1, 'verified': false}).verified, false);
    });
    test('committee entitlements are null when the server hides them', () {
      expect(GoPgCommittee.fromJson({'id': 1, 'entitlements': null}).entitlements, isNull);
      final c = GoPgCommittee.fromJson({'id': 1, 'entitlements': {'lines': [{'kind': 'supervision', 'name': 'a'}], 'sent_to': 'manual'}});
      expect(c.entitlements!.lines.single.kind, 'supervision');
    });
    testWidgets('the file body draws the pay section only when entitlements exist', (t) async {
      AppConfig.lang = 'ar';
      t.view.physicalSize = const Size(1400, 6000);   // the committees sit at the end of a lazy list
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final shown in [true, false]) {
        final f = _file(state: 'defended');
        final cm = (f['committees'] as List).first as Map;
        if (shown) {
          cm['entitlements'] = {'lines': [{'kind': 'examination', 'name': 'x'}], 'sent_to': 'manual'};
        } else {
          cm.remove('entitlements');   // the server hides it: no key (a typed map takes no null)
        }
        await t.pumpWidget(layoutHost(GoPgFileBody(file: GoPgFile.fromJson(f)), scale: 1));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text(gs('pg_pay_title')), shown ? findsOneWidget : findsNothing);
      }
    });
  });
}
