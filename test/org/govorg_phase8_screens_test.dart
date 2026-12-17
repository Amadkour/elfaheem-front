// Gov-org Phase 8 screens added after the hubs (wallets, entitlement cards and sheets, fee schedules, limits,
// career decisions, promotion, performance reports, attendance): readers, string keys, error codes and layout.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/go_p8_codes.dart';
import 'package:flutter_education_app/features/org/govorg/go_p8_fin_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_p8_hr_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_p8_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _title = 'مكافأة الإشراف على الرسائل العلمية لبرامج الدراسات العليا بالكلية';

Map<String, dynamic> _wallet(String status) => {
      'id': 1,
      'kind': 'special_fund',
      'name': 'صندوق تطوير التعليم والخدمات بكلية الحاسبات والمعلومات',
      'status': status,
      'legal_ref': 'قرار رئيس الجامعة رقم 1234 لسنة 2023',
      'income': 1250000.5,
      'spending': 400000,
      'spendable': 300000,
      'shares': [
        {'party': 'faculty', 'pct': 60},
        {'party': 'university', 'pct': 40},
      ],
    };

Map<String, dynamic> _card(String status) => {
      'id': 2,
      'key': 'supervision',
      'name_ar': _title,
      'sentence_ar': 'تُصرف بعد المناقشة وتُقسم بالتساوي بين المشرفين، بحد أقصى سنوي.',
      'formula': 'units_rate',
      'rates': {'master': 4000, 'phd': 6000},
      'cap': 20000,
      'legal_basis': 'اللائحة التنفيذية لقانون تنظيم الجامعات، المواد 293–295',
      'approval_ref': 'قرار مجلس الجامعة 55',
      'status': status,
    };

Map<String, dynamic> _sheet(String status) => {
      'id': 3,
      'period': '2026/2027-s1',
      'status': status,
      'total': 12500000.75,
      'spend_file_id': 9,
      'rows': [
        {'name': _long, 'basis': ['رسالة ماجستير في نظم المعلومات الإدارية', '2'], 'net': 4000, 'exception': true},
      ],
      'note_ar': 'للمتابعة فقط — المرجع الرسمي GFMIS',
    };

Map<String, dynamic> _promo(String status) => {
      'id': 4,
      'name': _long,
      'target_ar': 'أستاذ مساعد',
      'status': status,
      'status_ar': 'لدى اللجنة العلمية الدائمة لترقيات الأساتذة والأساتذة المساعدين',
      'eligible_on': '2027-02-01',
      'ring': {'state': 'waiting', 'label_ar': 'يُستحق التقدم بعد 46 يومًا من تاريخ الاستحقاق'},
      'research': [
        {'title': 'تحليل أداء خوارزميات التعلم العميق في معالجة اللغة العربية الطبيعية'},
      ],
      'missing': ['يلزم 5 أبحاث على الأقل'],
      'completeness': 20,
      'can_submit': false,
      'submit_blocked_ar': 'يلزم 5 أبحاث على الأقل؛ والمقدم بحث واحد',
      'history': [
        {'status': 'preparing', 'on': '2026-12-01'},
      ],
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('wallets, cards, sheets, schedules, limits', () {
      final w = GoWallet.fromJson(_wallet('draft'));
      expect(w.moves, ['active']);   // a record holding a list never equals another
      expect(w.shares, ['faculty 60%', 'university 40%']);
      expect(w.spendable, 300000.0);
      expect(GoWallet.fromJson(_wallet('closed')).moves, isEmpty);
      final c = GoCard.fromJson(_card('draft'));
      expect((c.rates['phd'], c.cap), (6000.0, 20000.0));
      expect(GoSheet.fromJson(_sheet('in_review')).actions, ['pass', 'return']);
      expect(GoSheet.fromJson(_sheet('sent_to_accounts')).actions, isEmpty);
      final s = GoFeeSchedule.fromJson({
        'id': 1,
        'year_label': '2026/2027',
        'items': [
          {'key': 'tuition', 'name_ar': 'مصروفات دراسية', 'amount': 3000},
        ],
        'block_registration': true,
      });
      expect((s.items.single.amount, s.blockRegistration), (3000.0, true));
      final l = GoLimit.fromJson({'id': 1, 'name': _long, 'ceiling': 50000, 'chapters': [2, 6], 'decision_ref': '77'});
      expect(l.ceiling, 50000.0);
      expect(l.chapters, ['2', '6']);
    });

    test('decisions, promotion, perf, attendance', () {
      final d = GoDecision.fromJson({
        'id': 1,
        'kind': 'promotion',
        'number': '12',
        'issued_on': '2026-01-01',
        'status': 'superseded',
        'persons': [
          {'user_id': 1, 'name': _long},
        ],
      });
      expect(d.superseded, isTrue);
      expect(d.persons, [_long]);
      final p = GoPromotion.fromJson(_promo('submitted'));
      expect(p.moves, ['department_council', 'returned', 'withdrawn']);
      expect((p.completeness, p.canSubmit), (20, false));
      expect(GoPromotion.fromJson(_promo('granted')).moves, isEmpty);
      final r = GoPerfReport.fromJson({'id': 1, 'year': 2026, 'status': 'interim_2', 'grievance_days_left': 4});
      expect(r.actions(own: false), ['final']);
      expect(r.actions(own: true), isEmpty);
      expect(r.daysLeft, 4);
      expect(GoPerfReport.fromJson({'id': 1, 'status': 'notified'}).actions(own: true), ['grievance']);
      final a = GoAttendanceSheet.fromJson({
        'month': '2026-12',
        'status': 'open',
        'members': [
          {'user_id': 5, 'name': _long},
        ],
        'exceptions': [
          {'user_id': 5, 'day': '2026-12-03', 'note': 'غياب'},
        ],
      });
      expect((a.nameOf(5), a.nameOf(9), a.exceptions.single.day), (_long, '9', '2026-12-03'));
    });

    test('error codes have a text in both languages', () {
      final ar = govorgP8CodeTexts();
      AppConfig.lang = 'en';
      final en = govorgP8CodeTexts();
      expect(ar.keys, en.keys);
      for (final k in ar.keys) {
        expect(ar[k], isNot(en[k]), reason: k);
        expect(ar[k]!.contains('كورس'), isFalse, reason: k);
      }
    });

    test('every p8_ key used by the screens has Arabic and English', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final files = ['go_p8_fin_pages', 'go_p8_hr_pages', 'go_p8_form', 'go_hr_pages', 'go_fin_pages'];
      final src = files.map((f) => File('lib/features/org/govorg/$f.dart').readAsStringSync()).join('\n');
      final keys = {
        for (final m in RegExp(r"gs\('(p8_[a-z0-9_]+)'").allMatches(src)) m.group(1)!,
      };
      const dynamicKeys = {
        'wk': ['state_budget', 'special_fund', 'special_unit', 'paid_program', 'grant'],
        'ws': ['draft', 'active', 'suspended', 'closed'],
        'wm': ['active', 'suspended', 'closed'],
        'cs': ['draft', 'active', 'retired'],
        'rate': ['unit', 'master', 'phd'],
        'ss': ['draft', 'in_review', 'returned', 'approved', 'sent_to_accounts'],
        'sa': ['submit', 'pass', 'return', 'redraft', 'send'],
        'dk': decisionKinds,
        'pm': ['preparing', 'submitted', 'department_council', 'at_scientific_committee', 'report_received', 'department_council_2', 'faculty_council', 'university_council', 'granted', 'not_qualified', 'returned', 'withdrawn'],
        'pst': ['draft', 'interim_1', 'interim_2', 'final_approved', 'notified', 'grievance_open', 'grievance_decided', 'closed'],
        'pa': ['interim', 'final', 'notify', 'grievance', 'grievance_decide', 'close'],
        'grade': perfGrades,
        'as': ['open', 'head_signed', 'unit_closed'],
        'aa': ['sign', 'close', 'reopen'],
      };
      for (final e in dynamicKeys.entries) {
        for (final v in e.value) {
          keys.add('p8_${e.key}_$v');
        }
      }
      expect(keys.length, greaterThan(100));
      for (final k in keys) {
        final v = t['gov.$k'];
        expect(v, isA<Map<String, dynamic>>(), reason: 'gov.$k');
        expect('${v['ar']}'.isNotEmpty && '${v['en']}'.isNotEmpty, isTrue, reason: 'gov.$k');
        expect('${v['ar']}'.contains('كورس'), isFalse, reason: 'gov.$k');
      }
    });
  });

  group('layout', () {
    testWidgets('finance screens', (t) async {
      final wallets = [GoWallet.fromJson(_wallet('active')), GoWallet.fromJson(_wallet('draft'))];
      await expectNoLayoutErrors(t, () => GoWalletsBody(wallets: wallets, onAdd: () {}, onMove: (_, _) {}, onReceipt: (_) {}));
      await expectNoLayoutErrors(t, () => const GoWalletsBody(wallets: []));
      final cards = [GoCard.fromJson(_card('active')), GoCard.fromJson({..._card('draft'), 'rates': {}, 'empty_rate_ar': 'برجاء إدخال الفئة المعتمدة أولًا'})];
      await expectNoLayoutErrors(t, () => GoCardsBody(cards: cards, onEdit: (_) {}, onSheet: (_) {}));
      await expectNoLayoutErrors(t, () => const GoCardsBody(cards: []));
      for (final st in const ['draft', 'in_review', 'returned', 'approved', 'sent_to_accounts']) {
        await expectNoLayoutErrors(t, () => GoSheetBody(sheet: GoSheet.fromJson(_sheet(st)), onAction: (_) {}, onFile: () {}));
      }
      await expectNoLayoutErrors(t, () => const GoSheetBody(sheet: GoSheet(id: 1)));
      final sched = GoFeeSchedule.fromJson({
        'id': 1,
        'programme': 'برنامج هندسة البرمجيات بنظام الساعات المعتمدة',
        'level': 'الفرقة الرابعة',
        'year_label': '2026/2027',
        'items': [
          {'key': 'tuition', 'name_ar': 'مصروفات الخدمات التعليمية للبرامج الخاصة', 'amount': 1250000.5},
        ],
        'block_registration': true,
      });
      await expectNoLayoutErrors(t, () => GoSchedulesBody(schedules: [sched], onAdd: () {}));
      await expectNoLayoutErrors(t, () => const GoSchedulesBody(schedules: []));
      final limit = GoLimit.fromJson({'id': 1, 'name': _long, 'ceiling': 150000, 'chapters': [1, 2, 3, 4, 5, 6], 'decision_ref': 'قرار رئيس الجامعة رقم 1234 لسنة 2023 بالتفويض في الاعتماد'});
      await expectNoLayoutErrors(t, () => GoLimitsBody(limits: [limit], onAdd: () {}));
      await expectNoLayoutErrors(t, () => const GoLimitsBody(limits: []));
    });

    testWidgets('staff screens', (t) async {
      final dec = GoDecision.fromJson({
        'id': 1,
        'kind': 'secondment',
        'number': '1234/2026',
        'issued_on': '2026-12-01',
        'authority': 'رئيس الجامعة بعد موافقة مجلس شؤون أعضاء هيئة التدريس',
        'persons': [
          {'user_id': 1, 'name': _long},
        ],
        'supersedes_id': 3,
      });
      await expectNoLayoutErrors(t, () => GoDecisionsBody(decisions: [dec, GoDecision.fromJson({'id': 2, 'kind': 'promotion', 'number': '1', 'status': 'superseded'})], onAdd: () {}, onCorrect: (_) {}));
      await expectNoLayoutErrors(t, () => const GoDecisionsBody(decisions: []));
      for (final st in const ['preparing', 'submitted', 'university_council', 'granted']) {
        await expectNoLayoutErrors(t, () => GoPromotionBody(promotion: GoPromotion.fromJson(_promo(st)), onResearch: () {}, onMove: (_) {}));
      }
      final reps = [
        for (final st in const ['draft', 'interim_2', 'final_approved', 'notified', 'grievance_open'])
          GoPerfReport.fromJson({'id': 1, 'name': _long, 'year': 2026, 'status': st, 'interim_1': 'أداء متميز وانضباط في المواعيد طوال الفصل الدراسي الأول', 'grade_ar': 'فوق المتوسط', 'grievance_days_left': 12}),
      ];
      await expectNoLayoutErrors(t, () => GoPerfBody(reports: reps, own: false, onAction: (_, _) {}, onNew: () {}));
      await expectNoLayoutErrors(t, () => GoPerfBody(reports: reps, onAction: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoPerfBody(reports: []));
      for (final st in const ['open', 'head_signed', 'unit_closed']) {
        final sheet = GoAttendanceSheet.fromJson({
          'month': '2026-12',
          'status': st,
          'reopen_reason': 'تصحيح غياب مسجل بالخطأ لأحد أعضاء الوحدة',
          'members': [
            {'user_id': 5, 'name': _long},
          ],
          'exceptions': [
            {'user_id': 5, 'day': '2026-12-03', 'note': 'غياب بدون إذن مسبق لمدة يوم واحد'},
          ],
          'leaves': [
            {'name': _long, 'type_ar': 'إجازة اعتيادية', 'starts_on': '2026-12-20', 'ends_on': '2027-01-10'},
          ],
        });
        await expectNoLayoutErrors(t, () => GoAttendanceBody(sheet: sheet, onPrev: () {}, onNext: () {}, onException: () {}, onAction: (_) {}));
      }
    });
  });
}
