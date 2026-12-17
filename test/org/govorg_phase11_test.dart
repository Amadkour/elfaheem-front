// Gov-org Phase 11 (B9 student life, clinic, alumni, training, green office, crisis, protected support; D-2680 –
// D-2688): the payload readers, the string keys and every plain-value body on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/org/org_v3.dart' show orgErrorText;
import 'package:flutter_education_app/features/org/govorg/go_slc_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_slc_admin_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_slc_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _place = 'مبنى المدرجات الجديد - الدور الثالث - أمام معمل الحاسبات الرئيسي';

GoSlcEvent _event({String status = 'open_for_signup', String? mine}) => GoSlcEvent.fromJson({
      'id': 4,
      'title': 'رحلة الأقصر وأسوان التثقيفية لطلاب الفرقتين الثالثة والرابعة',
      'kind': 'trip',
      'committee': 'social_trips',
      'status': status,
      'status_ar': status == 'open_for_signup' ? 'مفتوح للاشتراك' : 'معتمد',
      'venue': _place,
      'capacity': 120,
      'signed': 87,
      'blockers': status == 'open_for_signup' ? [] : ['موافقة العميد', 'كشف المشاركين'],
      'mine': mine,
    });

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('home, events, elections, solidarity', () {
      final h = GoSlcHome.fromJson({
        'units': {'medical_clinic': true, 'anti_violence': false},
        'staff': {'youth_welfare': true},
        'emergency_tile': true,
        'numbers': [
          {'name_ar': 'الإسعاف', 'number': '123'},
        ],
      });
      expect(h.on('medical_clinic'), isTrue);
      expect(h.on('anti_violence'), isFalse);
      expect(h.staffOf('youth_welfare'), isTrue);
      expect(h.numbers.single.$2, '123');
      expect(_event(status: 'approved').blockers, hasLength(2));
      expect(_event().open, isTrue);
      final el = GoElection.fromJson({
        'id': 1,
        'stage': 'voting',
        'stages': ['planned', 'candidacy', 'voting'],
        'turnout': {
          '2': {'eligible': 1000, 'voted': 400, 'outcome': 'rerun', 'rerun_on': '2026-12-17', 'rerun_threshold': 200},
        },
        'appointments': [
          {'study_year': '3'},
        ],
        'candidates': [
          {
            'name': _long,
            'committee': 'sports',
            'status': 'refused',
            'checks': [
              {'key': 'not_repeating', 'label_ar': 'ألا يكون باقياً للإعادة', 'state': 'failed'},
            ],
          },
        ],
      });
      expect(el.turnout.single.share, 0.4);
      expect(el.turnout.single.rerunThreshold, 200);
      expect(el.appointments, 1);
      expect(el.candidates.single.$4.single.state, 'failed');
      final s = GoSolidarity.fromJson({'id': 3, 'status': 'committee', 'no_change': true, 'diff': <String>[], 'applicant': null, 'code': 'ت-0003'});
      expect(s.applicant, isNull);
      expect(s.code, 'ت-0003');
    });

    test('health card, clinic, scoreboard, crisis, cases', () {
      final c = GoHealthCard.fromJson({'exam_status': 'not_booked', 'consent_active': false, 'needs_guardian': true});
      expect(c.canBook, isTrue);
      expect(c.needsGuardian, isTrue);
      final q = GoClinicQueue.fromJson({
        'protected': true,
        'counts': {'fit': 3},
        'can_break_glass': true,
      });
      expect(q.protected, isTrue);
      expect(q.queue, isEmpty);
      expect(q.counts['fit'], 3);
      final sb = GoScoreboard.fromJson({
        'year': 2026,
        'leaves': [
          {'month': '2026-03', 'state': 'grey', 'value': null},
          {'month': '2026-01', 'state': 'green', 'value': 90, 'last_year': 100},
        ],
        'compared_months': 1,
        'filled': 1,
        'change_pct': -10.0,
      });
      expect(sb.leaves.first.state, 'grey');
      expect(sb.leaves.first.value, isNull);
      final b = GoCrisisBoard.fromJson({
        'incidents': [
          {'id': 1, 'icon': 'fire', 'location': _place, 'status': 'reported'},
        ],
        'merge_offers': [
          {'keep': 1, 'merge': 2},
        ],
        'can_broadcast': true,
      });
      expect(b.mergeOffers.single, (1, 2));
      final k = GoCase.fromJson({
        'id': 9,
        'status': 'triage',
        'messages': [
          {'by': 'reporter', 'text': 'نص'},
        ],
        'access_list': [
          {'name': _long},
        ],
      });
      expect(k.messages.single.byReporter, isTrue);
      expect(k.access.single, _long);
      final a = GoAlumniView.fromJson({
        'stats': {'total': 7, 'employed': 2},
        'map': [
          {'city': 'أخرى', 'count': 2, 'aggregate': true},
        ],
      });
      expect(a.map.single.$3, isTrue);
    });

    test('every gov.slc_ key used by the pages has Arabic and English', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final src = File('lib/features/org/govorg/go_slc_pages.dart').readAsStringSync() + File('lib/features/org/govorg/go_slc_admin_pages.dart').readAsStringSync();
      final keys = {
        for (final m in RegExp(r"gs\('([a-z0-9_]+)'").allMatches(src)) m.group(1)!,
        for (final m in RegExp(r"'(slc_[a-z_]+_sub|slc_[a-z_]+)', '(slc_[a-z_]+)'").allMatches(src)) ...[m.group(1)!, m.group(2)!],
      };
      expect(keys.length, greaterThan(80));
      for (final k in keys) {
        final e = t['gov.$k'];
        expect(e, isA<Map>(), reason: 'gov.$k');
        expect('${e['ar']}'.trim(), isNotEmpty, reason: 'gov.$k ar');
        expect('${e['en']}'.trim(), isNotEmpty, reason: 'gov.$k en');
      }
      for (final k in slcIcons) {
        expect(t['gov.slc_icon_$k'], isA<Map>(), reason: k);
      }
      for (final k in slcArrangements) {
        expect(t['gov.slc_arr_$k'], isA<Map>(), reason: k);
      }
      expect(t['gov.slc_case_code']['ar'], contains('{code}'));
      final all = t.entries.where((e) => e.key.startsWith('gov.slc_')).map((e) => '${(e.value as Map)['ar']}').join(' ');
      expect(all, isNot(contains('كورس')));
    });
  });

  group('layout', () {
    testWidgets('emergency tile and page', (t) async {
      final loc = TextEditingController(text: _place);
      const nums = [('الشرطة', '122'), ('الإسعاف', '123'), ('المطافئ', '180')];
      await expectNoLayoutErrors(t, () => GoEmergencyTile(onTap: () {}));
      await expectNoLayoutErrors(t, () => GoEmergencyBody(location: loc, icon: 'fire', onIcon: (_) {}, onSend: () {}, numbers: nums));
      await expectNoLayoutErrors(t, () => GoEmergencyBody(location: loc, sent: true, mergeOffered: true, numbers: nums));
      await expectNoLayoutErrors(t, () => GoEmergencyBody(location: loc, offline: true, numbers: nums));
    });

    testWidgets('activities, passport and elections', (t) async {
      final pages = [
        GoPassportPage.fromJson({
          'committee': 'scientific_technology',
          'stamps': [
            for (var i = 0; i < 8; i++) {'title': 'ندوة الذكاء الاصطناعي وتطبيقاته رقم $i', 'at': '2026-11-0${i % 9 + 1}'},
          ],
        }),
      ];
      await expectNoLayoutErrors(t, () => GoActivitiesBody(events: [_event(), _event(status: 'approved'), _event(mine: 'signed')], passport: pages, onSignup: (_) {}, onCheckin: (_) {}));
      await expectNoLayoutErrors(t, () => const GoActivitiesBody(events: []));
      final el = GoElection.fromJson({
        'id': 1,
        'stage': 'voting',
        'stages': ['planned', 'candidacy', 'objections', 'final_list', 'campaign', 'voting', 'announced', 'archived'],
        'turnout': {
          '1': {'eligible': 1500, 'voted': 900, 'outcome': 'valid'},
          '2': {'eligible': 1000, 'voted': 400, 'outcome': 'rerun', 'rerun_on': '2026-12-17', 'rerun_threshold': 200},
        },
        'appointments': [{}],
        'candidates': [
          {
            'name': _long,
            'committee': 'scouts_rovers',
            'status': 'submitted',
            'checks': [
              for (final s in ['ok', 'failed', 'skipped', 'missing']) {'key': s, 'label_ar': 'لطلاب الساعات المعتمدة: ألا يكون راسباً في أكثر من مقررين في العام السابق', 'state': s},
            ],
          },
        ],
      });
      await expectNoLayoutErrors(t, () => GoElectionBody(election: el));
    });

    testWidgets('solidarity: student and staff board', (t) async {
      final s = GoSolidarity.fromJson({'id': 3, 'status': 'committee', 'status_ar': 'أمام اللجنة', 'aid_type': 'device', 'amount': 12500, 'no_change': true, 'diff': ['housing', 'monthly_income'], 'applicant': _long, 'code': 'ت-0003'});
      const pre = GoPrecheck(likely: false, reasons: ['الدخل أعلى من الحد', 'البقاء للإعادة'], documents: ['بحث اجتماعي', 'إثبات الدخل', 'صورة بطاقة الرقم القومي لولي الأمر']);
      await expectNoLayoutErrors(t, () => GoSolidarityBody(mine: [s], precheck: pre, onPrecheck: () {}, onApply: () {}, onRenew: () {}));
      await expectNoLayoutErrors(t, () => GoSolidarityBody(mine: const [], board: {'new': [s], 'committee': [s, s], 'decided': const []}));
    });

    testWidgets('health card and clinic', (t) async {
      const c1 = GoHealthCard(examStatus: 'not_booked', examStatusAr: 'لم يُحجز', needsGuardian: true);
      const c2 = GoHealthCard(examStatus: 'fit_with_note', examStatusAr: 'لائق بملاحظة', emergencyContact: '$_long 01001234567', allergies: 'حساسية من البنسلين ومشتقاته ومن بعض المسكنات', consentActive: true);
      await expectNoLayoutErrors(t, () => GoHealthCardBody(card: c1, onBook: () {}, onContact: () {}, onConsent: () {}));
      await expectNoLayoutErrors(t, () => GoHealthCardBody(card: c2, onContact: () {}, onWithdraw: () {}, onOptional: (_) {}));
      const counts = {'not_booked': 120, 'booked': 14, 'examined': 3, 'fit': 310, 'fit_with_note': 9, 'referred': 2, 'unfit': 0, 'visits': 45};
      await expectNoLayoutErrors(t, () => GoClinicBody(queue: const GoClinicQueue(protected: true, counts: counts, canBreakGlass: true), onBreakGlass: () {}));
      await expectNoLayoutErrors(t, () => GoClinicBody(queue: const GoClinicQueue(protected: false, counts: counts, queue: [(5, _long, '2026-12-16T09:30:00')]), onRecord: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoClinicBody(queue: GoClinicQueue(protected: false)));
    });

    testWidgets('alumni, placements, green tree', (t) async {
      const v = GoAlumniView(total: 1250, employed: 830, shelves: [(2022, 300), (2023, 310), (2024, 320), (2025, 320)], directory: [(_long, 'علوم الحاسب', 2024)], map: [('شبين الكوم', 140, false), ('أخرى', 4, true)]);
      await expectNoLayoutErrors(t, () => const GoAlumniBody(view: v));
      await expectNoLayoutErrors(t, () => const GoAlumniBody(view: GoAlumniView()));
      await expectNoLayoutErrors(t, () => const GoPlacementsBody(placements: [GoPlacement(id: 1, student: _long, host: 'الشركة المصرية للاتصالات - قطاع البنية التحتية', status: 'graded', statusAr: 'تم الرصد', hostEvalBy: 'paper', finalGrade: 77.5, locked: true)]));
      await expectNoLayoutErrors(t, () => const GoPlacementsBody(placements: []));
      final leaves = [for (var m = 1; m <= 12; m++) GoLeaf(month: '2026-${m.toString().padLeft(2, '0')}', state: m == 3 ? 'grey' : (m.isEven ? 'green' : 'amber'), value: m == 3 ? null : 100.0 * m)];
      await expectNoLayoutErrors(t, () => GoGreenBody(board: GoScoreboard(year: 2026, leaves: leaves, compared: 11, filled: 6, changePct: -6.7)));
    });

    testWidgets('crisis board', (t) async {
      final b = GoCrisisBoard(
        incidents: [
          for (final s in ['reported', 'acknowledged', 'responding', 'contained']) GoIncident(id: 1, icon: 'fire', location: _place, status: s, statusAr: s),
          const GoIncident(id: 9, icon: 'medical'),
        ],
        mergeOffers: const [(1, 2)],
        broadcasts: const [GoIncident(id: 5, kind: 'broadcast', text: 'إخلاء مبنى المدرجات فوراً والتوجه إلى نقطة التجمع أمام البوابة الرئيسية', acks: 340)],
        canBroadcast: true,
      );
      await expectNoLayoutErrors(t, () => GoCrisisBody(board: b, onAction: (_, _) {}, onMerge: (_, _) {}, onBroadcast: () {}, onAllClear: (_) {}));
      await expectNoLayoutErrors(t, () => const GoCrisisBody(board: GoCrisisBoard()));
    });

    testWidgets('protected support', (t) async {
      final text = TextEditingController();
      await expectNoLayoutErrors(t, () => GoCaseIntakeBody(text: text, category: 'harassment', onCategory: (_) {}, onAnonymous: (_) {}, onSend: () {}, onHide: () {}));
      await expectNoLayoutErrors(t, () => GoCaseIntakeBody(text: text, code: 'S-0A1B2C3D4E', onHide: () {}));
      final k = GoCase(id: 12, category: 'harassment', status: 'referred_to_university', risk: 'immediate', messages: [
        const GoCaseMessage(byReporter: true, text: 'حدث ذلك في الممر المؤدي إلى المدرج الكبير بعد المحاضرة الأخيرة يوم الأحد'),
        const GoCaseMessage(byReporter: false, text: 'نحن معك، هل يمكنك تحديد الوقت؟'),
      ], access: const [_long, _long]);
      await expectNoLayoutErrors(t, () => GoCaseBody(item: k, onReply: () {}));
      await expectNoLayoutErrors(t, () => GoCaseBody(item: k, staff: false, onReply: () {}));
      await expectNoLayoutErrors(t, () => GoCasesBody(cases: [k, k], onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoCasesBody(cases: []));
      await expectNoLayoutErrors(t, () => GoAccommodationsBody(profiles: const [
            GoAccommodation(id: 1, name: _long, status: 'active', statusAr: 'نشط', arrangements: slcArrangements),
            GoAccommodation(id: 2, mine: true, status: 'requested', statusAr: 'مقدَّم'),
          ], onDecide: (_) {}));
      await expectNoLayoutErrors(t, () => const SingleChildScrollView(child: GoSlcHomeBody(orgId: 1, home: GoSlcHome(units: {'medical_clinic': true, 'youth_welfare': true, 'anti_violence': true}, emergencyTile: true))));
    });

    testWidgets('admin screens: events, risks, drills', (t) async {
      await expectNoLayoutErrors(t, () => GoEventsAdminBody(events: [_event(), _event(status: 'draft'), _event(status: 'approved'), _event(status: 'held')], onCreate: () {}, onStep: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoEventsAdminBody(events: []));
      final risks = GoSlcRisks.fromJson({
        'risks': [
          {'id': 1, 'hazard': _place, 'location': _place, 'likelihood': 5, 'impact': 4, 'score': 20, 'review_on': '2027-06-01'},
          {'id': 2, 'hazard': 'تسرب مياه', 'likelihood': 2, 'impact': 2, 'score': 4},
        ],
        'matrix': List.generate(5, (i) => List.generate(5, (j) => i == 4 && j == 3 ? 1 : 0)),
      });
      expect(risks.risks.first.score, 20);
      await expectNoLayoutErrors(t, () => GoRisksBody(data: risks, onAdd: () {}));
      await expectNoLayoutErrors(t, () => const GoRisksBody(data: GoSlcRisks()));
      final drills = [GoSlcDrill.fromJson({'id': 1, 'on': '2026-12-01', 'details': _place * 3})];
      await expectNoLayoutErrors(t, () => GoDrillsBody(drills: drills, onAdd: () {}));
      await expectNoLayoutErrors(t, () => const GoDrillsBody(drills: []));
      expect(slcNextEventSteps(_event(status: 'closed')), isEmpty);
    });

    test('server refusals: 429 on public pages, number_invalid field text, break-glass hours', () {
      AppConfig.lang = 'ar';
      translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;   // the field labels
      const limited = ApiException(statusCode: 429, message: 'x', code: 'rate_limited');
      expect(orgErrorText(limited), contains('المحاولة مرة أخرى بعد قليل'));
      expect(orgErrorText(const ApiException(statusCode: 429, message: 'x')), contains('كثرت المحاولات'));
      final bad = ApiException(statusCode: 422, message: 'x', code: 'number_invalid', body: {'detail': {'code': 'number_invalid', 'field': 'capacity'}});
      expect(orgErrorText(bad), contains('«العدد الأقصى»'));
      expect(orgErrorText(const ApiException(statusCode: 422, message: 'x', code: 'number_invalid')), 'أدخل رقماً صحيحاً.');
      expect(slcParseHours('24'), 24);
      expect(slcParseHours('72'), 72);
      expect(slcParseHours('0'), isNull);
      expect(slcParseHours('73'), isNull);
      expect(slcParseHours('abc'), isNull);
      expect(GoClinicQueue.fromJson({'protected': true, 'can_break_glass': true}).canBreakGlass, isTrue);
    });
  });
}
