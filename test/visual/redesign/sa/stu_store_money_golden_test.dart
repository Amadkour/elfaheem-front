// VISUAL review renders of the student's Store and money pages (v7 fidelity pass, Stu2Store 093..104 and Stu2Money
// 168..190) with the CAST.md demo data, at 390x844 and 1360x900 (the 1360 renders keep a sidebar's width free, like
// the shell), Arabic (+ English for the main states), light, Reduce motion ON. Into
// test/visual/redesign/sa/goldens/; compared by eye with D:/platform/redesign-ref/ref/student/<NNN>_Stu2*.
//
//   flutter test test/visual/redesign/sa/stu_store_money_golden_test.dart --update-goldens [--plain-name store]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/store/store_tab.dart';
import 'package:flutter_education_app/features/store/store_checkout.dart';
import 'package:flutter_education_app/features/rewards/coupon_field.dart';
import 'package:flutter_education_app/features/rewards/rewards_api.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show CouponTarget, MyRewards;
import 'package:flutter_education_app/features/store/store_item_page.dart';
import 'package:flutter_education_app/features/store/store_library.dart';
import 'package:flutter_education_app/features/store/store_reader.dart' show StoreReaderBar;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart';
import 'package:flutter_education_app/features/payments/enrollment/roadmap_enrollment_screen.dart';
import 'package:flutter_education_app/features/payments/enrollment/transfer/transfer_payment_screen.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart';
import 'package:flutter_education_app/features/payments/points/points_wallet_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The window minus a sidebar on wide renders (the shell's room), so the body gets the real page width.
Widget stuFrame(Widget child) => Builder(builder: (context) {
      final w = MediaQuery.sizeOf(context).width;
      if (w < 1000) return child;
      return Row(children: [
        SizedBox(width: 260, child: ColoredBox(color: context.colors.kit.deep)),
        Expanded(child: child),
      ]);
    });

StoreItem stuStoreItem(int id, String kind, String ar, String en, num gross, int pages, {bool owned = false}) =>
    StoreItem.fromJson({
      'id': id,
      'kind': kind,
      'title_ar': ar,
      'title_en': en,
      'price': {'net': gross, 'vat': 0, 'gross': gross, 'currency': 'EGP'},
      'points_price': gross == 0 ? null : gross * 10,
      'pages': pages,
      'owned': owned,
      'owner_name': _owners[id % _owners.length],
    });

const _owners = ['أ. ماجد الشهري', 'أ. ماجد الشهري', 'أ. فهد المطيري', 'أ. سلطان المطيري', 'أ. خالد العتيبي', 'أ. عبدالله الغامدي'];

List<StoreItem> stuStoreItems() => [
      stuStoreItem(1, 'summary', 'ملخص الرياضيات ٢ ث، الفصل الأول', 'Maths 2 summary, first term', 45, 86),
      stuStoreItem(2, 'notes', 'مذكرة الفيزياء: الحركة والقوى', 'Physics notes: motion and forces', 60, 120),
      stuStoreItem(3, 'ebook', 'كتاب القدرات الكمي ١٤٤٨', 'Quantitative aptitude book', 89, 310, owned: true),
      stuStoreItem(4, 'ebook', 'English Grammar in 30 Days', 'English Grammar in 30 Days', 55, 180),
      stuStoreItem(5, 'summary', 'ملخص النحو: المرفوعات', 'Arabic grammar summary', 0, 40),
      stuStoreItem(6, 'other', 'أوراق عمل الكيمياء العضوية', 'Organic chemistry worksheets', 25, 24),
      stuStoreItem(7, 'notes', 'تجميعات التحصيلي: أحياء', 'Achievement test: biology', 49, 95, owned: true),
      stuStoreItem(8, 'other', 'خرائط ذهنية: الحديث والثقافة', 'Mind maps: hadith', 19, 30),
    ];


String _iso(DateTime d) => d.toUtc().toIso8601String().replaceAll('Z', '');

final stuNow = DateTime.utc(2026, 11, 25, 9);

PointsWallet stuWallet({int balance = 1240}) => PointsWallet.fromJson({
      'balance': balance,
      'price_per_point': 0.1,
      'currency': 'SAR',
      'topup_min': 500,
      'methods': ['card', 'bank_transfer'],
      'history': [
        {'id': 6, 'delta': 200, 'balance_after': 1240, 'kind': 'grant', 'note': _t('اختبار الفصل', 'Term exam'), 'created_at': _iso(DateTime.utc(2026, 11, 20))},
        {'id': 5, 'delta': -890, 'balance_after': 1040, 'kind': 'spend', 'ref_type': 'store_order', 'note': _t('كتاب القدرات الكمي', 'Quantitative aptitude book'), 'created_at': _iso(DateTime.utc(2026, 11, 10))},
        {'id': 4, 'delta': 1000, 'balance_after': 1930, 'kind': 'topup', 'ref_type': 'topup', 'note': _t('بطاقة', 'Card'), 'created_at': _iso(DateTime.utc(2026, 11, 8))},
        {'id': 3, 'delta': -300, 'balance_after': 930, 'kind': 'spend', 'ref_type': 'live_meeting', 'note': _t('باقة أكتوبر', 'October plan'), 'created_at': _iso(DateTime.utc(2026, 10, 30))},
        {'id': 2, 'delta': 130, 'balance_after': 1230, 'kind': 'reward', 'ref_type': 'game_play', 'note': _t('٢٤ لعبة ودرسين', '24 games and 2 lessons'), 'created_at': _iso(DateTime.utc(2026, 10, 20))},
        {'id': 1, 'delta': 490, 'balance_after': 1100, 'kind': 'refund', 'note': _t('طلب ألغيته', 'An order you cancelled'), 'created_at': _iso(DateTime.utc(2026, 10, 15))},
      ],
      'topups': [
        {'id': 3, 'points': 1000, 'amount': 100, 'currency': 'SAR', 'method': 'card', 'status': 'approved', 'created_at': _iso(DateTime.utc(2026, 11, 8))},
        {'id': 2, 'points': 500, 'amount': 50, 'currency': 'SAR', 'method': 'bank_transfer', 'status': 'pending', 'created_at': _iso(DateTime.utc(2026, 11, 25))},
        {'id': 1, 'points': 200, 'amount': 20, 'currency': 'SAR', 'method': 'bank_transfer', 'status': 'rejected', 'note': _t('الإيصال مو واضح', 'The receipt is not clear'), 'created_at': _iso(DateTime.utc(2026, 11, 2))},
      ],
    });

LivePlan stuPlan() => LivePlan.fromJson({'active': false, 'needed': true, 'price_points': 300, 'days': 30, 'free_minutes': 15, 'balance': 1240});

void _noop() {}

/// No request in a render: the coupon box opens with an empty "my coupons" list.
class _NoCoupons extends RewardsApi {
  @override
  Future<MyRewards> mine() async => MyRewards.fromJson(const {});
}

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  Widget store({bool empty = false}) => stuFrame(SdArea(
        area: AppArea.store,
        child: StoreBrowseView(
          filters: empty ? const CourseFilters(stageId: 3, gradeId: 11) : CourseFilters.empty,
          onFilters: (_) {},
          items: empty ? const [] : stuStoreItems(),
          total: empty ? 0 : 8,
          cartIds: const {1, 4},
          cartCount: 2,
          hasMore: !empty,
          onAdd: (_) {},
          onOpen: (_) {},
          onLibrary: () {},
          onCart: () {},
          onLoadMore: () {},
          learnTabs: const ['games', 'quran', 'nahw', 'store'],
        ),
      ));

  testWidgets('store', (tester) async {
    await kitRender(tester, 'stu_store', store, storage: storage, modes: const [false]);
  });

  testWidgets('store empty', (tester) async {
    await kitRender(tester, 'stu_store_empty', () => store(empty: true),
        storage: storage, modes: const [false], langs: const ['ar']);
  });


  List<StoreLibraryItem> libItems() {
    final now = DateTime.now().toUtc();
    StoreLibraryItem it(int id, String ar, String en, int pages, {DateTime? read, DateTime? got}) => StoreLibraryItem(
        itemId: id, kind: 'summary', titleAr: ar, titleEn: en, pages: pages, fileName: 'f.pdf', fileSize: 2400000, ownerName: _owners[id],
        grantedAt: got ?? now.subtract(const Duration(days: 20)), lastDownloadAt: read);
    return [
      it(1, 'كتاب القدرات الكمي ١٤٤٨', 'Quantitative aptitude book 1448', 180, read: now.subtract(const Duration(days: 1))),
      it(2, 'تجميعات التحصيلي: أحياء', 'Achievement test sets: biology', 96, read: now.subtract(const Duration(days: 24))),
      it(3, 'ملخص الرياضيات ٢ ث، الفصل الأول', 'Maths 2 secondary summary, term 1', 64, got: now),
      it(4, 'ملخص النحو: المرفوعات', 'Grammar summary: the nominatives', 40, read: now.subtract(const Duration(days: 32))),
    ];
  }

  List<StoreOrder> libOrders() => [
        StoreOrder.fromJson({'id': 21, 'status': 'paid', 'method': 'card', 'currency': 'EGP', 'total': 90, 'created_at': '2026-11-24T10:00:00',
          'items': [{'item_id': 3, 'title': 'ملخص الرياضيات', 'unit_gross': 60}, {'item_id': 9, 'title': 'Grammar 30', 'unit_gross': 30}]}),
        StoreOrder.fromJson({'id': 20, 'status': 'paid', 'method': 'points', 'points_spent': 890, 'created_at': '2026-11-10T10:00:00',
          'items': [{'item_id': 1, 'title': 'القدرات الكمي', 'unit_gross': 0}]}),
        StoreOrder.fromJson({'id': 19, 'status': 'failed', 'method': 'card', 'currency': 'EGP', 'total': 25, 'created_at': '2026-11-09T10:00:00',
          'items': [{'item_id': 7, 'title': 'أوراق الكيمياء', 'unit_gross': 25}]}),
        StoreOrder.fromJson({'id': 18, 'status': 'pending', 'method': 'card', 'currency': 'EGP', 'total': 60, 'created_at': '2026-10-20T10:00:00',
          'items': [{'item_id': 8, 'title': 'مذكرة الفيزياء', 'unit_gross': 60}]}),
        StoreOrder.fromJson({'id': 17, 'status': 'refunded', 'method': 'card', 'currency': 'EGP', 'total': 49, 'created_at': '2026-10-03T10:00:00',
          'items': [{'item_id': 2, 'title': 'تحصيلي أحياء', 'unit_gross': 49}]}),
      ];

  for (final tab in [0, 1]) {
    testWidgets('library $tab', (tester) async {
      await kitRender(
          tester,
          tab == 0 ? 'stu_library' : 'stu_library_orders',
          () => stuFrame(SdArea(
                area: AppArea.store,
                child: StoreLibraryView(
                  hero: Builder(
                    builder: (context) => AppHero(
                        title: AppConfig.lang == 'ar' ? 'مكتبتي' : 'My Library',
                        subtitle: 'sc_lib_sub'.tr,
                        wipe: false,
                        stats: MediaQuery.sizeOf(context).width >= 760 ? storeLibraryStats(libItems(), const {1, 2, 4}, libOrders().length, courses: 2) : const [])),
                  tab: tab,
                  items: libItems(),
                  courses: [
                    StoreLibraryCourse(id: '1', title: _t('الرياضيات ٢ ث', 'Maths 2 secondary'), teacher: _t('أ. ماجد الشهري', 'Mr Majed Alshehri'), toneKey: 'math', progress: 62),
                    StoreLibraryCourse(id: '2', title: _t('الفيزياء: الحركة والقوى', 'Physics: motion and forces'), teacher: _t('أ. فهد المطيري', 'Mr Fahad Almutairi'), toneKey: 'physics', progress: 18),
                  ],
                  orders: libOrders(),
                  kept: const {1, 2, 4},
                  onOpen: (_) {},
                ),
              )),
          storage: storage,
          modes: const [false],
          langs: tab == 0 ? const ['ar', 'en'] : const ['ar']);
    });
  }

  for (final kind in ResultKind.values) {
    testWidgets('enroll ${kind.name}', (tester) async {
      String tr(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;
      await kitRender(
          tester,
          'stu_enroll_${kind.name}',
          () => stuFrame(SdArea(
                area: AppArea.money,
                child: PaymentResultView(
                  kind: kind,
                  hero: enrollResultHero(
                      kicker: kind == ResultKind.success ? 'sc_enroll_k_ok'.tr : 'sc_enroll_k_pending'.tr,
                      course: tr('الرياضيات ٢ ث', 'Maths 2 secondary'),
                      teacher: tr('أ. ماجد الشهري', 'Mr Majed Alshehri')),
                  title: [tr('تمّ، الدورة صارت لك', 'Done, the course is yours'), tr('نراجع التحويل', 'We are checking the transfer'),
                    tr('ما اكتمل الدفع', 'The payment did not go through')][kind.index],
                  message: [tr('مكانك في المجموعة أ محجوز.', 'Your seat in group A is held.'), tr('نعلمك أول ما نتأكد', "We'll tell you once it's confirmed"),
                    tr('ما انسحب منك شي. جرّب مرة ثانية أو اختر طريقة ثانية.', 'Nothing was charged. Try again or pick another way.')][kind.index],
                  primaryLabel: [tr('افتح المادة', 'Open the subject'), tr('تمام', 'OK'), tr('جرّب مرة ثانية', 'Try again')][kind.index],
                  onPrimary: () {},
                  steps: kind == ResultKind.pending ? const ReceiptReviewSteps() : null,
                  secondaryLabel: kind == ResultKind.failed ? tr('الرئيسية', 'Home') : null,
                  onSecondary: () {},
                ),
              )),
          storage: storage,
          modes: const [false],
          langs: kind == ResultKind.success ? const ['ar', 'en'] : const ['ar']);
    });
  }

  Widget wallet() => stuFrame(SdArea(
        area: AppArea.money,
        child: PointsWalletView(
          wallet: stuWallet(),
          plan: stuPlan(),
          coins: 320,
          nowUtc: stuNow,
          onBuy: () {},
          onWardrobe: () {},
          onCoupons: () {},
          onRanking: () {},
          onHelp: () {},
          onOpenPlan: () {},
        ),
      ));

  testWidgets('wallet', (tester) async {
    await kitRender(tester, 'stu_wallet', wallet, storage: storage, modes: const [false]);
  });


  StoreItem detail() => StoreItem.fromJson({
        'id': 1,
        'kind': 'summary',
        'title_ar': 'ملخص الرياضيات ٢ ث، الفصل الأول',
        'title_en': 'Maths 2 summary, first term',
        'price': {'net': 39.13, 'vat': 5.87, 'gross': 45, 'currency': 'EGP', 'vat_percent': 15, 'includes_vat': true},
        'points_price': 450,
        'pages': 86,
        'file_size': 4404019,
        'description_ar': 'ملخص مركّز للفصل الأول: الدوال الأسية واللوغاريتمية والمتتابعات. كل درس في صفحتين: القاعدة، ومثال محلول، وتمارين بحلولها.',
        'description_en': 'A focused summary of the first term: exponential and logarithmic functions and sequences. Every lesson in two pages: the rule, a worked example and exercises with their answers.',
        'preview_url': 'https://example.com/p.pdf',
        'preview_pages': 12,
        'owner_name': 'أ. ماجد الشهري',
        'subject_name': 'الرياضيات',
        'grade_name': 'ثاني ثانوي',
        'updated_at': '2026-10-02T10:00:00',
        'contents': [
          for (final (i, x) in const [('الدالة الأسية وتمثيلها', 3), ('خصائص الدالة الأسية', 11), ('المعادلات الأسية', 22), ('اللوغاريتمات', 34), ('المتتابعات', 53), ('تمارين شاملة بحلولها', 70)].indexed)
            {'title': x.$1, 'page': x.$2, 'in_preview': i < 2},
        ],
      });

  testWidgets('store item', (tester) async {
    await kitRender(
      tester,
      'stu_store_item',
      () => stuFrame(SdArea(
            area: AppArea.store,
            child: StoreItemView(item: detail(), more: stuStoreItems().skip(4).take(4).toList(), inCart: true, onBuy: () {}, onToggleCart: () {}, onPreview: () {}),
          )),
      storage: storage,
      modes: const [false],
    );
  });

  testWidgets('store item off', (tester) async {
    await kitRender(
      tester,
      'stu_store_item_off',
      () => stuFrame(SdArea(area: AppArea.store, child: StoreItemView(item: detail(), buyOff: true, onPreview: () {}))),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
    );
  });


  // the sheets are drawn in place (the harness captures the page, not the overlay above it)
  Widget sheet(AppArea area, String title, Widget child) => SdArea(
        area: area,
        child: Builder(
          builder: (context) => Align(
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              child: Material(
                color: context.colors.cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
                child: AppSheetContent(title: title, children: [child]),
              ),
            ),
          ),
        ),
      );

  StoreQuote quote() => StoreQuote.fromJson({
        'lines': [
          {'item_id': 1, 'title': _t('ملخص الرياضيات ٢ ث، الفصل الأول', 'Maths 2 summary, first term'), 'net': 39.13, 'vat': 5.87, 'gross': 45},
          {'item_id': 4, 'title': 'English Grammar in 30 Days', 'net': 47.83, 'vat': 7.17, 'gross': 55},
        ],
        'subtotal': 77.39,
        'coupon_discount': 7.74,
        'coupon_code': 'NEXT10',
        'vat_amount': 10.45,
        'vat_percent': 15,
        'total': 90,
        'currency': 'EGP',
        'points_total': 900,
      });

  for (final phase in [StoreCheckoutPhase.ready, StoreCheckoutPhase.confirming, StoreCheckoutPhase.paid, StoreCheckoutPhase.failed, StoreCheckoutPhase.waiting]) {
    testWidgets('checkout ${phase.name}', (tester) async {
      await kitRender(
        tester,
        'stu_checkout_${phase.name}',
        () => sheet(
              AppArea.store,
              phase == StoreCheckoutPhase.paid ? _t('تم الشراء', 'Purchase complete') : _t('إتمام الشراء', 'Checkout'),
              StoreCheckoutView(
                phase: phase,
                quote: quote(),
                items: [stuStoreItems()[0], stuStoreItems()[3]],
                pointsAllowed: true,
                coupon: CouponField(target: CouponTarget.store, itemIds: [1, 4], startOpen: true, api: _NoCoupons()),
                onMethod: (_) {},
                onPay: () {},
                onRetry: () {},
                onDone: () {},
              ),
            ),
        storage: storage,
        modes: const [false],
        grow: false,
        langs: phase == StoreCheckoutPhase.ready ? const ['ar', 'en'] : const ['ar'],
      );
    });
  }

  // the reader: the book page on the slate surface and the foot bar (the PDF itself needs the platform)
  testWidgets('reader', (tester) async {
    await kitRender(
      tester,
      'stu_reader',
      () => SdArea(
        area: AppArea.store,
        child: Builder(
          builder: (context) => Column(children: [
            Expanded(
              child: ColoredBox(
                color: Color.alphaBlend(context.colors.onHero.withValues(alpha: .07), context.colors.kit.deep),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Container(
                      margin: const EdgeInsets.all(AppSpace.md),
                      padding: const EdgeInsets.all(AppSpace.lg),
                      decoration: BoxDecoration(color: context.colors.cardBg, borderRadius: BorderRadius.circular(AppRadius.chip)),
                      child: Text(_t('خصائص الدالة الأسية', 'Properties of the exponential function'), style: AppType.section(context)),
                    ),
                  ),
                ),
              ),
            ),
            const StoreReaderBar(page: 12, pages: 86, onPrevious: _noop, onNext: _noop),
          ]),
        ),
      ),
      storage: storage,
      modes: const [false],
      grow: false,
      langs: const ['ar'],
    );
  });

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
      'stu_transfer',
      () => stuFrame(SdArea(
            area: AppArea.money,
            child: TransferPaymentBody(
              details: TransferMethodDetails(
                bankTransferEnabled: true,
                accountName: _t('شركة نكست برين للتعليم', 'NextBrain Education'),
                bankName: _t('البنك الأهلي', 'National Bank'),
                iban: 'EG380019000500000000263180002',
                instapayEnabled: false,
                currency: 'EGP',
              ),
              isBankTransfer: true,
              amount: 199,
              currencySymbol: _t('ج.م', 'EGP'),
              formKey: form,
              senderName: ctl[0],
              senderPhone: ctl[1],
              reference: ctl[2],
              remainingSeconds: 47 * 60 + 12,
              totalSeconds: 60 * 60,
              onPickImage: () {},
            ),
          )),
      storage: storage,
      modes: const [false],
    );
  });

  testWidgets('path', (tester) async {
    await kitRender(
      tester,
      'stu_path',
      () => stuFrame(SdArea(
            area: AppArea.money,
            child: RoadmapQuoteView(
              courseName: _t('مسار الثانوية العامة العلمي', 'The science path'),
              currencySymbol: _t('ج.م', 'EGP'),
              quote: RoadmapQuote.fromJson({
                'items': [
                  {'course_id': 1, 'name': _t('الكيمياء ٢ ث', 'Chemistry 2'), 'state': 'owned'},
                  {'course_id': 2, 'name': _t('الأحياء ٣ ث', 'Biology 3'), 'state': 'payable', 'price': 199, 'is_current': true},
                  {'course_id': 3, 'name': _t('الفيزياء ٣ ث', 'Physics 3'), 'state': 'payable', 'price': 199},
                  {'course_id': 4, 'name': _t('اختبارات محاكية', 'Mock tests'), 'state': 'free'},
                ],
                'owned_count': 1,
                'free_count': 1,
                'payable_count': 2,
                'fees': {'course_price': 398, 'platform_fee': 0, 'total': 398, 'gateway_label': 'Card'},
              }),
            ),
          )),
      storage: storage,
      modes: const [false],
    );
  });

  // keeps _t referenced for the money renders added below
  test('cast strings', () => expect(_t('a', 'b'), isNotEmpty));
}
