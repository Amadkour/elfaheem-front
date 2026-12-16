// Gov-org Phase 8 (B1 staff services, B2 financial affairs; D-2620 – D-2639): the payload readers, the string keys
// and every plain-value body on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/go_fin_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_fin_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_hr_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_hr_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _title = 'توريد مستلزمات معمل الحاسبات الرئيسي بالدور الثالث في مبنى الكليات الجديد';
const _note = 'للمتابعة فقط — المرجع الرسمي GFMIS';

Map<String, dynamic> _card({bool open = true}) => {
      'key': open ? 'leave_annual' : 'leave_maternity',
      'name_ar': open ? 'إجازة اعتيادية' : 'إجازة وضع',
      'unit': 'day',
      'rule': 'المادة 48 من قانون الخدمة المدنية',
      'available': open,
      'reason_ar': open ? null : 'استُنفدت مرات هذه الإجازة (3) خلال الخدمة (HR-R6)',
      'balance': open ? {'entitled': 21, 'carried': 5, 'used': 6, 'pending': 2, 'left': 18} : null,
      'line_ar': open ? 'متبقٍ 18 من 26 يوم' : null,
      'substitute_required': open,
      'offer': open ? null : 'leave_childcare',
    };

Map<String, dynamic> _leave(String status) => {
      'id': 4,
      'name': _long,
      'type_key': 'leave_annual',
      'type_ar': 'إجازة اعتيادية',
      'starts_on': '2026-12-20',
      'ends_on': '2027-01-10',
      'days': 15.0,
      'return_on': '2027-01-11',
      'status': status,
      'substitute': _long,
    };

Map<String, dynamic> _file({String status = 'committed', List<String> actions = const ['approve', 'cancel']}) => {
      'id': 9,
      'title': _title,
      'status': status,
      'status_ar': 'مرتبط',
      'estimate': 125000.5,
      'actual': 118400,
      'reserved': 0,
      'committed': 125000.5,
      'spent': 0,
      'days_waiting': 12,
      'holder_ar': _long,
      'route_to': 'university',
      'clock': {'days': 11, 'color': 'amber'},
      'refs': {'official': 'GFMIS-778100231'},
      'returns': [
        {'reason': 'نقص المستندات المؤيدة للصرف وعدم إرفاق محضر الفحص والاستلام'},
      ],
      'actions': actions,
      'preparer': _long,
    };

Map<String, dynamic> _line(String color) => {
      'id': 2,
      'chapter': 2,
      'code': '2-1-1-04',
      'name_ar': 'خامات ومستلزمات المعامل والورش التعليمية',
      'control': 'block',
      'allocated': 1500000,
      'reserved': 125000,
      'committed': 300000,
      'spent': 1100000,
      'available': color == 'red' ? -25000 : 75000,
      'color': color,
    };

Map<String, dynamic> _advance(String status) => {
      'id': 3,
      'holder': _long,
      'amount': 15000,
      'purpose': 'رحلة علمية لطلاب الفرقة الرابعة إلى مركز البحوث بالقاهرة',
      'status': status,
      'status_ar': status == 'overdue' ? 'متأخرة' : 'مصروفة',
      'due_on': '2027-01-15',
      'days_left': status == 'overdue' ? -6 : 23,
      'remaining': 2500,
      'overdue_notice_ar': status == 'overdue' ? 'تأخير التسوية يحمّل صاحب السلفة عائدًا بسعر البنك المركزي (المادة 44)؛ لا يحسبه النظام.' : null,
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('staff home, leave cards, check and road', () {
      final h = GoHrHome.fromJson({
        'record': {'rank_ar': 'مدرس', 'status': 'active', 'status_ar': 'بالخدمة', 'category': 'faculty'},
        'tiles': [
          {'key': 'requests', 'label_ar': 'طلباتي', 'count': 2},
        ],
        'leaves': [_leave('started')],
        'is_hr': true,
      });
      expect(h.strip!.rankAr, 'مدرس');
      expect(h.tiles.single.count, 2);
      expect(h.leaves.single.days, 15);
      expect(GoHrHome.fromJson(const {'record': null, 'empty_ar': 'لا يوجد'}).strip, isNull);
      final c = GoLeaveCard.fromJson(_card());
      expect((c.left, c.total, c.substituteRequired), (18.0, 26.0, true));
      final closed = GoLeaveCard.fromJson(_card(open: false));
      expect((closed.available, closed.left, closed.offer), (false, null, 'leave_childcare'));
      final ck = GoLeaveCheck.fromJson({
        'days': 5,
        'return_on': '2027-01-04',
        'warnings': [
          {'text_ar': 'تجاوز حد العشر سنوات'},
        ],
      });
      expect(ck.warnings, ['تجاوز حد العشر سنوات']);
      final r = GoCareerRoad.fromJson({
        'record': {'name': _long, 'rank_ar': 'أستاذ مساعد'},
        'past': [
          {'kind': 'promotion', 'number': '12', 'issued_on': '2024-02-01'},
        ],
        'upcoming': [
          {'id': 1, 'kind': 'promotion', 'kind_ar': 'استحقاق الترقية', 'due_on': '2029-02-01'},
        ],
      });
      expect((r.past.single.number, r.upcoming.single.kindAr), ('12', 'استحقاق الترقية'));
      final f = GoExtFile.fromJson({'item_id': 5, 'number': 'HR-1', 'days': 40, 'followups': [{}, {}]});
      expect((f.followups, f.days), (2, 40));
    });

    test('finance: lines, jars, files, journey, dues, recon, dean page', () {
      final l = GoFinLine.fromJson(_line('red'));
      expect((l.available, l.color), (-25000.0, 'red'));
      final j = GoJars.fromJson({
        'fiscal_year': {'label': '2026/2027'},
        'jars': [
          {'chapter': 2, 'name_ar': 'شراء السلع والخدمات', 'allocated': 1500000, 'lines': [_line('amber')]},
        ],
        'year_end_days': 80,
      });
      expect((j.yearLabel, j.jars.single.lines.single.color, j.yearEndDays), ('2026/2027', 'amber', 80));
      final f = GoSpendFile.fromJson(_file());
      expect((f.atUniversity, f.clockDays, f.official, f.returns.length), (true, 11, 'GFMIS-778100231', 1));
      expect(f.actions, ['approve', 'cancel']);
      final jr = GoJourney.fromJson({
        'columns': [
          {'key': 'request', 'label_ar': 'الطلب', 'count': 1, 'oldest_days': 4, 'files': [_file()]},
        ],
        'checklist': [
          {'reason': 'نقص المستندات', 'count': 2},
        ],
      });
      expect((jr.columns.single.files.length, jr.checklist.single.count), (1, 2));
      final d = GoDues.fromJson({
        'charges': [
          {
            'id': 1,
            'name_ar': 'رسوم دراسية',
            'amount': 3000,
            'paid': 1500,
            'remaining': 1500,
            'status': 'partially_paid',
            'plan': {
              'instalments': [
                {'due_on': '2026-12-01', 'amount': 1500, 'paid': 1500},
                {'due_on': '2027-02-01', 'amount': 1500, 'paid': 0},
              ],
            },
          },
        ],
        'clearance': 'has_dues',
        'advances': [_advance('disbursed')],
        'entitlements': [
          {'card': 'مكافأة الإشراف', 'period': '2026/2027-s1', 'net': 200, 'status': 'approved'},
        ],
      });
      expect((d.cleared, d.charges.single.instalments.length, d.entitlements.single.net), (false, 2, 200.0));
      final rec = GoRecon.fromJson({
        'id': 1,
        'on': '2026-12-16',
        'status': 'open',
        'reason': 'official_balance:4',
        'rows': [
          {'chapter': 2, 'official': 15000, 'platform': 10000, 'drift': 5000},
        ],
      });
      expect((rec.officialBalance, rec.rows.single.drift), (true, 5000.0));
      final dp = GoDeanMoney.fromJson({
        'flow': {'income': 1000, 'allocated': 10000, 'committed': 500, 'spent': 4600},
        'sentences': ['صُرف 46% من الاعتمادات حتى الآن.'],
        'awaiting_me': [_file()],
        'overdue_advances': [_advance('overdue')],
        'near_empty': [_line('amber')],
      });
      expect((dp.spent, dp.awaitingMe.length, dp.overdue.single.overdueNotice != null), (4600.0, 1, true));
      expect(goMoney(1250000.5), '1,250,000.50');
      expect(goMoney(-300), '-300');
    });

    test('every gov.hr_ / fin_ key used by the pages has Arabic and English', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final src = File('lib/features/org/govorg/go_hr_pages.dart').readAsStringSync() + File('lib/features/org/govorg/go_fin_pages.dart').readAsStringSync();
      final keys = {
        for (final m in RegExp(r"gs\('([a-z0-9_]+)'").allMatches(src)) m.group(1)!,
        for (final m in RegExp(r"'((?:hr|fin)_[a-z0-9_]+[a-z0-9])'").allMatches(src)) m.group(1)!,
        for (final c in const ['green', 'amber', 'red']) 'fin_light_$c',
      };
      for (final k in keys) {
        final v = t['gov.$k'];
        expect(v, isA<Map<String, dynamic>>(), reason: 'gov.$k');
        expect('${v['ar']}'.isNotEmpty && '${v['en']}'.isNotEmpty, isTrue, reason: 'gov.$k');
        expect('${v['ar']}'.contains('كورس'), isFalse, reason: 'gov.$k');
      }
    });
  });

  group('layout', () {
    testWidgets('staff home, leave wizard, road, registry and desk', (t) async {
      final home = GoHrHome.fromJson({
        'record': {'rank_ar': 'أستاذ مساعد بقسم علوم الحاسب ونظم المعلومات', 'status': 'on_leave', 'status_ar': 'في إجازة'},
        'leaves': [_leave('approved'), _leave('overstayed')],
      });
      final cards = [GoLeaveCard.fromJson(_card()), GoLeaveCard.fromJson(_card(open: false))];
      await expectNoLayoutErrors(t, () => GoHrHomeBody(home: home, cards: cards, onCard: (_) {}, onDeclare: (_, _) {}, onRoad: () {}, onStatement: () {}));
      await expectNoLayoutErrors(t, () => const GoHrHomeBody(home: GoHrHome(empty: 'لا يوجد ملف خدمة لك بعد.')));
      await expectNoLayoutErrors(
        t,
        () => GoLeaveWizardBody(
          card: cards.first,
          starts: '2026-12-20',
          ends: '2027-01-10',
          substitute: _long,
          check: const GoLeaveCheck(days: 15, returnOn: '2027-01-11', warnings: ['مدة الإعارات والإجازات الخاصة تتجاوز عشر سنوات خلال الخدمة']),
          error: 'رصيدك 3 أيام والمطلوب 15',
          onDates: () {},
          onSubstitute: () {},
          onSend: () {},
        ),
      );
      await expectNoLayoutErrors(t, () => GoLeaveWizardBody(card: cards.first));
      await expectNoLayoutErrors(
        t,
        () => GoCareerRoadBody(
          road: GoCareerRoad.fromJson({
            'record': {'name': _long, 'rank_ar': 'أستاذ مساعد'},
            'past': [
              {'kind': 'promotion', 'number': '1234/2024', 'issued_on': '2024-02-01'},
            ],
            'upcoming': [
              {'id': 1, 'kind': 'retirement', 'kind_ar': 'بلوغ سن المعاش بنهاية العام الجامعي', 'due_on': '2031-07-31'},
            ],
          }),
        ),
      );
      await expectNoLayoutErrors(t, () => const GoCareerRoadBody(road: GoCareerRoad()));
      final rows = [GoStaffRow.fromJson(const {'id': 1, 'user_id': 2, 'name': _long, 'category': 'faculty', 'rank_ar': 'أستاذ مساعد', 'status': 'secondment', 'status_ar': 'معار'})];
      await expectNoLayoutErrors(t, () => GoStaffRegistryBody(rows: rows, onSearch: (_) {}, onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoStaffRegistryBody(rows: []));
      await expectNoLayoutErrors(
        t,
        () => GoHrDeskBody(
          files: [GoExtFile.fromJson(const {'item_id': 1, 'number': 'HR-2026-00042', 'title': 'طلب إعارة إلى جامعة الملك عبد العزيز بالمملكة العربية السعودية', 'person': _long, 'target': 'إدارة شؤون أعضاء هيئة التدريس بالجامعة', 'days': 47, 'followup_due': '2026-12-30'})],
          radar: [GoDeadline.fromJson(const {'id': 1, 'name': _long, 'kind_ar': 'انتهاء مهلة الحصول على الدكتوراه', 'due_on': '2027-02-01'})],
          onFollowup: (_) {},
          onResolve: (_) {},
        ),
      );
      await expectNoLayoutErrors(t, () => const GoHrDeskBody());
    });

    testWidgets('finance overview, jars, journey, file, advances, dues, recon, dean', (t) async {
      final ov = GoFinOverview.fromJson({
        'tiles': [
          for (final k in const ['budget', 'journey', 'advances', 'entitlements', 'fees', 'wallets', 'reconcile', 'reports']) {'key': k, 'label_ar': 'الاستحقاقات والمكافآت', 'count': 1234},
        ],
        'empty_ar': 'يبدأ العمل بإدخال حصة الكلية للسنة المالية',
        'fiscal_year': {'label': '2026/2027'},
        'note_ar': _note,
      });
      await expectNoLayoutErrors(t, () => GoFinOverviewBody(overview: ov, onTile: (_) {}));
      final jars = GoJars.fromJson({
        'fiscal_year': {'label': '2026/2027'},
        'jars': [
          {'chapter': 2, 'name_ar': 'شراء السلع والخدمات', 'allocated': 1500000, 'reserved': 125000, 'committed': 300000, 'spent': 1100000, 'available': -25000, 'lines': [_line('red'), _line('amber'), _line('green')]},
          {'chapter': 6, 'name_ar': 'شراء الأصول غير المالية (الاستثمارات)', 'lines': []},
        ],
        'reconcile_banner_ar': 'آخر مطابقة منذ 12 يومًا',
        'year_end_days': 80,
        'note_ar': _note,
      });
      await expectNoLayoutErrors(t, () => GoJarsBody(jars: jars));
      await expectNoLayoutErrors(t, () => const GoJarsBody(jars: GoJars()));
      final jr = GoJourney.fromJson({
        'columns': [
          {'key': 'request', 'label_ar': 'الطلب', 'count': 1, 'oldest_days': 44, 'files': [_file()]},
          {'key': 'done', 'label_ar': 'تم الصرف', 'count': 0, 'files': []},
        ],
        'checklist': [
          {'reason': 'نقص المستندات المؤيدة للصرف وعدم إرفاق محضر الفحص والاستلام', 'count': 12},
        ],
      });
      await expectNoLayoutErrors(t, () => GoJourneyBody(journey: jr, onOpen: (_) {}));
      await expectNoLayoutErrors(
        t,
        () => GoSpendFileBody(
          file: GoSpendFile.fromJson(_file(actions: const ['commit', 'approve', 'to_review', 'pass', 'return', 'order', 'pay', 'resubmit', 'cancel'])),
          onAction: (_) {},
        ),
      );
      await expectNoLayoutErrors(t, () => GoAdvancesBody(advances: [GoAdvance.fromJson(_advance('overdue')), GoAdvance.fromJson(_advance('disbursed'))]));
      await expectNoLayoutErrors(t, () => const GoAdvancesBody(advances: []));
      final dues = GoDues.fromJson({
        'charges': [
          {
            'id': 1,
            'name_ar': 'رسوم الخدمات التعليمية للبرامج الخاصة',
            'amount': 30000,
            'paid': 15000,
            'remaining': 15000,
            'status': 'partially_paid',
            'status_ar': 'مسددة جزئيًا',
            'plan': {
              'instalments': [
                {'due_on': '2026-12-01', 'amount': 15000, 'paid': 15000},
                {'due_on': '2027-02-01', 'amount': 15000, 'paid': 0},
              ],
            },
          },
        ],
        'clearance': 'has_dues',
        'advances': [_advance('disbursed')],
        'entitlements': [
          {'card': 'مكافأة الإشراف على الرسائل العلمية', 'period': '2026/2027-s1', 'net': 1250000, 'status': 'approved'},
        ],
        'note_ar': _note,
      });
      await expectNoLayoutErrors(t, () => GoDuesBody(dues: dues));
      await expectNoLayoutErrors(t, () => const GoDuesBody(dues: GoDues()));
      final rec = GoRecon.fromJson({
        'id': 1,
        'on': '2026-12-16',
        'status': 'explained',
        'reason': 'official_balance:4',
        'rows': [
          {'chapter': 2, 'official': 1515000, 'platform': 1500000, 'drift': 15000, 'note': 'قيد تسوية لم يُسجل بعد على المنصة لتأخر إخطار الحصة'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoReconBody(recs: [rec]));
      await expectNoLayoutErrors(t, () => const GoReconBody(recs: []));
      final dp = GoDeanMoney.fromJson({
        'flow': {'income': 1250000, 'allocated': 15000000, 'committed': 500000, 'spent': 4600000},
        'sentences': ['صُرف 46% من الاعتمادات حتى الآن.', 'يوجد 12 ملف صرف مفتوح، أقدمها ينتظر منذ 44 يومًا.'],
        'awaiting_me': [_file()],
        'stuck': [_file(status: 'at_accounting_unit')],
        'overdue_advances': [_advance('overdue')],
        'near_empty': [_line('amber')],
        'official_balance_actions': [
          {
            'id': 1,
            'on': '2026-12-16',
            'rows': [
              {'chapter': 2, 'official': 15000},
            ],
          },
        ],
        'note_ar': _note,
      });
      await expectNoLayoutErrors(t, () => GoDeanMoneyBody(page: dp, onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoDeanMoneyBody(page: GoDeanMoney()));
    });
  });
}
