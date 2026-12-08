// VISUAL review renders of the S13 money flow (Stu2Money 168..189): enrolment / checkout (over FakeApi), the payment
// results, transfer, path, the app subscription, the wallet with its plan and top-ups, and the rewards with the invite
// and locked cards. Demo data in EGP. 390x844 and 1360x900 (a sidebar's width kept free), Arabic, light, Reduce motion
// ON. Into test/visual/redesign/sd/goldens/; compared by eye with D:/platform/redesign-ref/ref/student/1xx_Stu2Money_*.
//
//   flutter test test/visual/redesign/sd/sd_money_flow_golden_test.dart --update-goldens [--plain-name enroll]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_screen.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart';
import 'package:flutter_education_app/features/payments/enrollment/roadmap_enrollment_screen.dart';
import 'package:flutter_education_app/features/payments/enrollment/transfer/transfer_payment_screen.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart';
import 'package:flutter_education_app/features/payments/points/points_wallet_page.dart';
import 'package:flutter_education_app/features/payments/points/live_plan_sheet.dart';
import 'package:flutter_education_app/features/payments/subscription/subscription_screen.dart';
import 'package:flutter_education_app/features/home/student/record/student_record_pages.dart' show StudentMoneyPage;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/rewards/my_rewards_page.dart' show MyRewardsView;
import 'package:flutter_education_app/features/rewards/rewards_models.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuRules;
import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';
import 'sd_demo.dart';

Widget frame(Widget child) => Builder(builder: (context) {
      final w = MediaQuery.sizeOf(context).width;
      final inner = SdArea(area: AppArea.money, child: child);
      if (w < 1000) return inner;
      return Row(children: [
        SizedBox(width: 260, child: ColoredBox(color: context.colors.kit.deep)),
        Expanded(child: inner),
      ]);
    });

Future<void> settle(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

FakeApi enrollApi({bool free = false, bool full = false}) => FakeApi({
      'GET /api/v1/me/notify-me': (_) => {'items': <Object>[]},
      'GET /api/v1/payments/transfer-status': (_) => <String, dynamic>{},
      'GET /api/v1/payment-methods': (_) => <Object>[],
      'GET /api/v1/config': (_) => {
            'provider': 'paymob',
            'currency': 'EGP',
            'payment_methods': [
              {'type': 'card', 'label': 'Card', 'enabled': true},
              {'type': 'bank_transfer', 'label': 'Bank transfer', 'enabled': true},
              {'type': 'instapay', 'label': 'InstaPay', 'enabled': true},
            ],
          },
      'GET /api/v1/payments/price-options': (_) => {
            'currency': 'EGP',
            'default_plan': 'monthly',
            'delivery_mode': 'online',
            'class_type': 'group',
            'schedule': [
              {'day': 'sunday', 'start_time': '17:00', 'end_time': '18:00', 'track': 'lecture', 'group_no': null},
              {'day': 'tuesday', 'start_time': '17:00', 'end_time': '18:00', 'track': 'lecture', 'group_no': null},
            ],
            'class_minutes': 60,
            'recorded_lessons': 48,
            'is_full': full,
            'options': free
                ? <Object>[]
                : [
                    {'plan': 'monthly', 'duration_days': 30, 'price': 199, 'final_price': 199},
                    {'plan': 'yearly', 'duration_days': 365, 'price': 1990, 'final_price': 1790},
                  ],
          },
      'GET /api/v1/payments/fees/preview': (_) => {
            'course_price': 199,
            'platform_fee': 0,
            'gateway_fee': 5,
            'total': 204,
            'gateway_label': 'Card',
          },
    }, latency: Duration.zero);

CourseModel course({bool free = false}) => CourseModel.fromJson({
      'id': 41,
      'name_ar': 'الرياضيات ٢ ث',
      'name_en': 'Maths 2 secondary',
      'fees': free ? 0 : 199,
      'type': 'live',
      'is_enrolled': false,
      'is_published': true,
      'teacher': {'id': 7, 'name': sdT('أ. ماجد الشهري', 'Mr Majed Alshehri'), 'created_at': '2026-01-01T00:00:00'},
    });

PointsWallet moneyWallet() => PointsWallet.fromJson({
      'balance': 1240,
      'price_per_point': 0.1,
      'currency': 'EGP',
      'topup_min': 500,
      'methods': ['card', 'bank_transfer'],
      'history': [
        {'id': 4, 'delta': 200, 'balance_after': 1240, 'kind': 'grant', 'note': sdT('منحة تفوّق: اختبار الفصل', 'Excellence grant: term exam'), 'created_at': sdIso(DateTime.utc(2026, 11, 20))},
        {'id': 3, 'delta': -890, 'balance_after': 1040, 'kind': 'spend', 'ref_type': 'store_order', 'note': sdT('كتاب القدرات الكمي', 'Quantitative aptitude book'), 'created_at': sdIso(DateTime.utc(2026, 11, 10))},
        {'id': 2, 'delta': 1000, 'balance_after': 1930, 'kind': 'topup', 'note': sdT('بطاقة', 'Card'), 'created_at': sdIso(DateTime.utc(2026, 11, 8))},
        {'id': 1, 'delta': -300, 'balance_after': 930, 'kind': 'spend', 'ref_type': 'live_meeting', 'note': sdT('باقة أكتوبر', 'October plan'), 'created_at': sdIso(DateTime.utc(2026, 10, 30))},
      ],
      'topups': [
        {'id': 3, 'points': 1000, 'amount': 100, 'currency': 'EGP', 'method': 'card', 'status': 'approved', 'created_at': sdIso(DateTime.utc(2026, 11, 8))},
        {'id': 2, 'points': 500, 'amount': 50, 'currency': 'EGP', 'method': 'bank_transfer', 'status': 'pending', 'created_at': sdIso(DateTime.utc(2026, 11, 25))},
      ],
    });

LivePlan livePlan({int balance = 1240}) =>
    LivePlan.fromJson({'active': false, 'needed': true, 'price_points': 300, 'days': 30, 'free_minutes': 15, 'balance': balance});

Map<String, dynamic> subStatus(String state) => {
      'required': true,
      'has_access': state == 'active',
      'platform_required': true,
      'reason': 'platform',
      if (state == 'active') 'active': {'ends_at': '2027-02-25T00:00:00'},
      if (state == 'review') 'pending': {'id': 4, 'plan_code': 'q1'},
      if (state == 'rejected') 'last': {'status': 'rejected', 'rejection_reason': 'صورة الإيصال لم تكن واضحة.'},
      'plans': state == 'notopen' ? <Object>[] : [
        {'code': 'm1', 'name_ar': 'شهر', 'name_en': 'One month', 'price': 49, 'currency': 'EGP', 'duration_days': 30},
        {'code': 'q1', 'name_ar': '٣ شهور', 'name_en': '3 months', 'price': 129, 'currency': 'EGP', 'duration_days': 90, 'saving_percent': 12, 'most_chosen': true},
        {'code': 'y1', 'name_ar': 'سنة', 'name_en': 'One year', 'price': 449, 'currency': 'EGP', 'duration_days': 365, 'saving_percent': 24, 'most_chosen': false},
      ],
    };

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  for (final free in [false, true]) {
    testWidgets('enroll ${free ? 'free' : 'paid'}', (tester) async {
      final api = enrollApi(free: free);
      mockRequestPlugins();
      api.install();
      addTearDown(api.uninstall);
      await kitRender(tester, 'sdf_enroll_${free ? 'free' : 'paid'}', () => frame(EnrollmentScreen(course: course(free: free))),
          storage: storage, modes: const [false], langs: free ? const ['ar'] : const ['ar', 'en'], scaffold: false, act: settle);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  }

  testWidgets('enroll full', (tester) async {
    final api = enrollApi(full: true);
    mockRequestPlugins();
    api.install();
    addTearDown(api.uninstall);
    await kitRender(tester, 'sdf_enroll_full', () => frame(EnrollmentScreen(course: course())),
        storage: storage, modes: const [false], langs: const ['ar'], scaffold: false, act: settle);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('enroll processing', (tester) async {
    await kitRender(tester, 'sdf_enroll_processing', () => frame(EnrollScaffold(
                child: PaymentVerifyingView(
                    hero: enrollResultHero(kicker: 'sd_enroll_kicker'.tr, course: sdT('الرياضيات ٢ ث', 'Maths 2'), teacher: sdT('أ. ماجد الشهري', 'Mr Majed'))))),
        storage: storage, modes: const [false], langs: const ['ar'], scaffold: false);
  });

  String tr(String ar, String en) => sdT(ar, en);
  final results = <String, (ResultKind, String, String, String, String?, bool)>{
    'ok': (ResultKind.success, 'تمّ، الدورة صارت لك', 'The course is yours', 'ابدأ التعلّم', null, false),
    'review': (ResultKind.pending, 'نراجع التحويل', 'We are checking the transfer', 'تمام', null, true),
    'fail': (ResultKind.failed, 'لم يكتمل الدفع', 'The payment did not go through', 'حاول مرة أخرى', 'الرئيسية', false),
    'rejected': (ResultKind.failed, 'رُفض التحويل', 'The transfer was rejected', 'أعد إرسال التحويل', 'الرئيسية', false),
    'refused': (ResultKind.failed, 'لا يمكن الاشتراك في هذه الدورة', 'You cannot join this course', 'العودة إلى الدورة', null, false),
  };
  for (final e in results.entries) {
    testWidgets('result ${e.key}', (tester) async {
      final r = e.value;
      await kitRender(
        tester,
        'sdf_result_${e.key}',
        () => frame(PaymentResultView(
          kind: r.$1,
          hero: enrollResultHero(
              kicker: r.$1 == ResultKind.success ? 'sc_enroll_k_ok'.tr : 'sc_enroll_k_pending'.tr,
              course: tr('الرياضيات ٢ ث', 'Maths 2 secondary'),
              teacher: tr('أ. ماجد الشهري', 'Mr Majed Alshehri')),
          title: tr(r.$2, r.$3),
          message: r.$1 == ResultKind.success
              ? tr('مكانك في المجموعة أ محجوز.', 'Your seat in group A is held.')
              : r.$1 == ResultKind.pending
                  ? tr('سنخبرك فور التأكد.', 'We will tell you as soon as it is confirmed.')
                  : tr('لم يُسحب منك أي مبلغ.', 'Nothing was charged.'),
          primaryLabel: tr(r.$4, r.$4),
          onPrimary: () {},
          steps: r.$6 ? const ReceiptReviewSteps(bare: true) : null,
          secondaryLabel: r.$5 == null ? null : tr(r.$5!, 'Home'),
          onSecondary: () {},
          icon: e.key == 'refused' ? Icons.group_outlined : null,
          heading: e.key == 'review' ? 'c1_en_got_receipt'.tr : null,
          amount: enrollMoney(199, 'ج.م'),
          next: e.key != 'ok'
              ? null
              : EnrollNext(
                  first: FirstClass.maybe({'start': '2026-11-29T15:00:00', 'end': '2026-11-29T16:00:00', 'group': 1, 'minutes': 60}),
                  teacher: tr('أ. ماجد الشهري', 'Mr Majed Alshehri'),
                  course: tr('الرياضيات ٢ ث', 'Maths 2 secondary'),
                  live: true,
                ),
          facts: e.key != 'review' && e.key != 'rejected'
              ? null
              : EnrollFacts(children: [
                  EnrollFactRow(first: true, label: 'sd13_kv_type'.tr, value: 'sd13_type_live'.tr),
                  EnrollFactRow(label: 'teacher'.tr, value: tr('أ. ماجد الشهري', 'Mr Majed')),
                  EnrollTotalRow(label: 'sd13_kv_amount'.tr, note: 'sd13_vat_included'.tr, value: enrollMoney(199, 'ج.م')),
                ]),
        )),
        storage: storage,
        modes: const [false],
        langs: const ['ar'],
      );
    });
  }

  testWidgets('transfer', (tester) async {
    final form = GlobalKey<FormState>();
    final ctl = [TextEditingController(), TextEditingController(), TextEditingController()];
    addTearDown(() {
      for (final x in ctl) {
        x.dispose();
      }
    });
    await kitRender(
      tester,
      'sdf_transfer',
      () => frame(TransferPaymentBody(
        details: TransferMethodDetails(
          bankTransferEnabled: true,
          accountName: tr('شركة نكست برين للتعليم', 'NextBrain Education'),
          bankName: tr('البنك الأهلي', 'National Bank'),
          iban: 'EG380019000500000000263180002',
          instapayEnabled: false,
          currency: 'EGP',
        ),
        isBankTransfer: true,
        amount: 199,
        currencySymbol: tr('ج.م', 'EGP'),
        formKey: form,
        senderName: ctl[0],
        senderPhone: ctl[1],
        reference: ctl[2],
        remainingSeconds: 47 * 60 + 12,
        totalSeconds: 60 * 60,
        onPickImage: () {},
      )),
      storage: storage,
      modes: const [false],
    );
  });

  testWidgets('path', (tester) async {
    await kitRender(
      tester,
      'sdf_path',
      () => frame(RoadmapQuoteView(
        courseName: tr('مسار الثانوية العامة العلمي', 'The science path'),
        currencySymbol: tr('ج.م', 'EGP'),
        quote: RoadmapQuote.fromJson({
          'items': [
            {'course_id': 1, 'name': tr('الكيمياء ٢ ث', 'Chemistry 2'), 'state': 'owned'},
            {'course_id': 2, 'name': tr('الأحياء ٣ ث', 'Biology 3'), 'state': 'payable', 'price': 179, 'list_price': 199, 'teacher_name': tr('أ. نورة سالم', 'Ms Noura Salem'), 'is_current': true},
            {'course_id': 3, 'name': tr('الفيزياء ٣ ث', 'Physics 3'), 'state': 'payable', 'price': 179, 'list_price': 199, 'teacher_name': tr('أ. سامي علي', 'Mr Sami Ali')},
            {'course_id': 4, 'name': tr('اختبارات محاكية', 'Mock tests'), 'state': 'free'},
          ],
          'owned_count': 1,
          'free_count': 1,
          'payable_count': 2,
          'discount_amount': 40,
          'discount_percent': 10,
          'fees': {'course_price': 358, 'platform_fee': 0, 'total': 358, 'gateway_label': 'Card'},
        }),
      )),
      storage: storage,
      modes: const [false],
    );
  });

  testWidgets('path ok', (tester) async {
    await kitRender(
      tester,
      'sdf_path_ok',
      () => frame(PaymentResultView(
        kind: ResultKind.success,
        hero: enrollResultHero(kicker: 'sc_enroll_k_ok'.tr, course: tr('مسار الثانوية العامة العلمي', 'The science path')),
        title: tr('تم، المسار أصبح لك', 'Done, the path is yours'),
        message: tr('فتحنا لك الدورات الثلاث.', 'We opened the three courses for you.'),
        next: RoadmapOpened(items: RoadmapQuote.fromJson({
          'items': [
            {'course_id': 2, 'name': tr('الأحياء ٣ ث', 'Biology 3'), 'state': 'payable', 'price': 199},
            {'course_id': 3, 'name': tr('الفيزياء ٣ ث', 'Physics 3'), 'state': 'payable', 'price': 199},
            {'course_id': 4, 'name': tr('اختبارات محاكية', 'Mock tests'), 'state': 'free'},
          ],
        }).items),
        primaryLabel: tr('افتح المسار', 'Open the path'),
        onPrimary: () {},
      )),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
    );
  });

  for (final state in ['choose', 'review', 'rejected', 'active', 'notopen']) {
    testWidgets('subscribe $state', (tester) async {
      final fake = FakeApi({
        'GET /api/v1/subscriptions/status': (_) => subStatus(state),
        'GET /api/v1/subscriptions/transfer-details': (_) => {
              'bank_transfer_enabled': true,
              'instapay_enabled': true,
              'bank_name': 'Banque Misr',
              'account_name': 'NextBrain Education',
              'iban': 'EG380019000500000000263180002',
            },
      }, latency: Duration.zero);
      mockRequestPlugins();
      fake.install();
      addTearDown(fake.uninstall);
      await kitRender(tester, 'sdf_subscribe_$state', () => frame(const SubscriptionScreen()),
          storage: storage, modes: const [false], langs: const ['ar'], scaffold: false, act: (t) async {
        await settle(t);
        if (state == 'choose' || state == 'rejected') {
          await t.tap(find.text('٣ شهور').first);
          await settle(t);
        }
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  }

  testWidgets('wallet plan and top-ups', (tester) async {
    await kitRender(
      tester,
      'sdf_wallet',
      () => frame(PointsWalletView(
        wallet: moneyWallet(),
        plan: livePlan(),
        coins: 320,
        nowUtc: sdNow,
        onBuy: () {},
        onWardrobe: () {},
        onCoupons: () {},
        onRanking: () {},
        onHelp: () {},
        onOpenPlan: () {},
      )),
      storage: storage,
      modes: const [false],
    );
  });

  for (final short in [false, true]) {
    testWidgets('plan sheet ${short ? 'short' : 'ok'}', (tester) async {
      await kitRender(
        tester,
        'sdf_plan_${short ? 'short' : 'ok'}',
        () => frame(Builder(
          builder: (context) => Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: context.colors.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
              child: Padding(padding: AppSpace.card, child: LivePlanView(
                plan: livePlan(balance: short ? 120 : 1240),
                nowUtc: sdNow,
                insufficient: short,
                onSubscribe: () {},
                onWallet: () {},
              )),
            ),
          ),
        )),
        storage: storage,
        modes: const [false],
        grow: false,
        langs: const ['ar'],
      );
    });
  }

  testWidgets('rewards invite and locked', (tester) async {
    final data = MyRewards.fromJson({
      'saved': [{'currency': 'EGP', 'amount': 120.0}],
      'saved_amount': 120.0,
      'saved_currency': 'EGP',
      'coupons': [
        {'id': 1, 'code': 'CHAMP15', 'kind': 'percent', 'value': 15, 'applies_to': 'any', 'source': 'champion', 'expires_at': sdIso(DateTime.utc(2026, 11, 30))},
        {'id': 2, 'code': 'FRIEND50', 'kind': 'fixed', 'value': 50, 'currency': 'EGP', 'applies_to': 'store', 'source': 'referral', 'expires_at': sdIso(DateTime.utc(2026, 12, 15))},
        {
          'id': 3,
          'code': 'WEEKLY15',
          'kind': 'percent',
          'value': 15,
          'applies_to': 'any',
          'source': 'champion',
          'status': 'locked',
          'unlock': {'need': 2, 'have': 1, 'deadline': sdIso(DateTime.utc(2026, 12, 1, 9))},
        },
      ],
      'referral': {
        'link': 'https://nextbrain.site/i/faisal77',
        'username': 'faisal77',
        'pending': 1,
        'qualified': 2,
        'qualified_this_month': 2,
        'tiers': [
          {'rule_id': 1, 'threshold': 3, 'window': 'month', 'reward_kind': 'coupon_percent', 'value': 10, 'count': 2, 'issued': false},
          {'rule_id': 2, 'threshold': 5, 'window': 'month', 'reward_kind': 'points', 'value': 200, 'count': 2, 'issued': false},
        ],
      },
    });
    await kitRender(
      tester,
      'sdf_rewards',
      () => frame(MyRewardsView(data: data, tab: 0, now: sdNow, fixedClock: true, onUse: (_) {}, onShare: (_) {})),
      storage: storage,
      modes: const [false],
    );
  });
  testWidgets('history', (tester) async {
    await storage.saveUser({'id': 7, 'name': 'Faisal', 'gmail': 'f@example.com', 'role': 'student'});
    Map<String, dynamic> pay(int id, int course, String ar, String en, String status, String method, DateTime at, {num amount = 199}) => {
          'id': id,
          'student_id': 7,
          'course_id': course,
          'course_name': ar,
          'course_name_en': en,
          if (status == 'completed') ...{'plan': 'monthly', 'covers_from': sdIso(at), 'covers_to': sdIso(at.add(const Duration(days: 30)))},
          'amount': amount,
          'currency': 'EGP',
          'status': status,
          'payment_method': method,
          'created_at': sdIso(at),
          if (status == 'completed') 'paid_at': sdIso(at),
        };
    final items = [
      pay(5, 1, 'الرياضيات ٢ ث', 'Maths 2', 'completed', 'card', DateTime.utc(2026, 11, 25)),
      pay(4, 2, 'الفيزياء ٢ ث', 'Physics 2', 'pending', 'bank_transfer', DateTime.utc(2026, 11, 20)),
      pay(3, 1, 'الرياضيات ٢ ث', 'Maths 2', 'completed', 'card', DateTime.utc(2026, 10, 25)),
      pay(2, 3, 'القدرات الكمي', 'Quantitative aptitude', 'refunded', 'card', DateTime.utc(2026, 10, 2)),
    ];
    final api = FakeApi({
      'GET /api/v1/my-payments': (_) => {
            'items': items,
            'total': items.length,
            'summary': {
              'paid': [{'currency': 'EGP', 'amount': 398.0}], 'paid_total': 398.0, 'currency': 'EGP',
              'active_subscriptions': 2, 'pending_count': 1, 'left_count': 1,
            },
          },
      'GET /api/v1/entities/students/7/subscriptions': (_) => {'items': <Object>[], 'total': 0, 'page': 1, 'size': 20, 'pages': 1},
    }, fallback: (_) => const <String, dynamic>{}, latency: Duration.zero);
    mockRequestPlugins();
    api.install();
    addTearDown(api.uninstall);
    await kitRender(tester, 'sdf_history', () => frame(const StudentMoneyPage()),
        storage: storage, modes: const [false], langs: const ['ar'], scaffold: false, act: settle);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
