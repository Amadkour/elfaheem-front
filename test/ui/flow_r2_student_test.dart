// F1 round 2 (fx1226): the student's package card, booking sheet, status block and package page after the QA rounds
// (F02, F03, F07, F09, F10, F11, F12, F17, F18, F19). One test per issue of the brief, in its order; plain values,
// except the package page, which runs over a fake booking API.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppButton, AppButtonVariant;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/course_row.dart' show coursePackagesPriceLabel;
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart' show CourseBrief;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackagePage, PackageView;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packageSeatsShown, packageSeatsText;
import 'package:flutter_education_app/utils/live_events.dart' show LiveEvents;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart' show mockRequestPlugins;
import 'layout_harness.dart';
import 'package_booking_test.dart' show pkgJson;

class _NoApi implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation i) => Future<dynamic>.value(<String, dynamic>{});
}

/// The package page's booking calls over a view the test changes; every enroll is recorded with its intent.
class _FakeBk extends BkPackagesApi {
  _FakeBk(this.view) : super(api: _NoApi());

  Map<String, dynamic> view;
  final enrolls = <String?>[];
  int reads = 0;

  /// The answer of an enroll: a JSON result, or an exception to throw.
  Object answer = const {'status': 'active'};

  @override
  Future<BkPackage> package(int id) async {
    reads++;
    return BkPackage.fromJson(view);
  }

  @override
  Future<PackageEnrollResult> enroll(int id, {String? couponCode, SeatContact? contact, List<PackageTime>? times, String? intent}) async {
    enrolls.add(intent);
    final a = answer;
    if (a is ApiException) throw a;
    return PackageEnrollResult.fromJson(a);
  }
}

Future<void> _frames(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _card(WidgetTester t, BkPackage p) =>
    t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackageCard(package: p.package, booking: p, onBook: () {})), scale: 1));

BkPackage _bk(Map<String, dynamic> j) => BkPackage.fromJson(j);

/// A group at the centre (address hidden, area «حي النرجس»), auto accept, 450 SAR; [offer] / [mine] override.
Map<String, dynamic> _group({Map<String, dynamic> offer = const {}, Map<String, dynamic>? mine, Map<String, dynamic> over = const {}}) {
  final j = pkgJson(31, 'group_center', mine: mine);
  return {...j, ...over, 'offer': {...j['offer'] as Map<String, dynamic>, ...offer}};
}

void main() {
  late MyAuthProvider auth;
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() async {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final storage = await StorageService.getInstance();
    await storage.saveUser({'id': 5, 'name': 'Ali', 'gmail': 'u@example.com', 'role': 'student'});
    auth = MyAuthProvider(storage: storage);
  });

  Future<void> page(WidgetTester t, _FakeBk api, {bool autoJoin = false}) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 1600);
    addTearDown(t.view.reset);
    await t.pumpWidget(ChangeNotifierProvider<MyAuthProvider>.value(
        value: auth, child: layoutHost(PackagePage(packageId: 31, bkApi: api, autoJoin: autoJoin), scale: 1, scaffold: false)));
    await _frames(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('1 (F19): offer.bookable false and nothing held: the button is off and one line says why', (t) async {
    final off = _bk(_group(offer: {'bookable': false, 'bookable_reason': 'paused'}));
    await _card(t, off);
    expect(find.byKey(const ValueKey('course.package.not_open.31')), findsOneWidget);
    expect(find.text('pkb_card_not_open'.tr), findsOneWidget);
    expect(t.widget<AppButton>(find.byKey(const ValueKey('course.package.book.31'))).onPressed, isNull);
    // a seat I hold keeps its own button (finish paying), and no "not available" line
    final held = _bk(_group(offer: {'bookable': false}, mine: {'status': 'pending_payment', 'price_due': 450}));
    await _card(t, held);
    expect(find.byKey(const ValueKey('course.package.not_open.31')), findsNothing);
    expect(t.widget<AppButton>(find.byKey(const ValueKey('course.package.hold.31'))).onPressed, isNotNull);
    // bookable (or an older server that does not say): the button works
    await _card(t, _bk(_group(offer: {'bookable': true})));
    expect(t.widget<AppButton>(find.byKey(const ValueKey('course.package.book.31'))).onPressed, isNotNull);
    expect(find.byKey(const ValueKey('course.package.not_open.31')), findsNothing);
  });

  testWidgets('2 (F02): a hidden centre address: the area on the card, the sheet, the status block and the page', (t) async {
    final p = _bk(_group());
    expect(bkPlaceText(p), '${bkPlaceLabel(p)} · حي النرجس');
    await _card(t, p);
    expect(find.textContaining('حي النرجس'), findsOneWidget, reason: 'the card');
    final k = PackageBookingController(p);
    addTearDown(k.dispose);
    await t.pumpWidget(layoutHost(PackageBookingSheetView(controller: k, coupon: const SizedBox()), scale: 1));
    expect(find.textContaining('حي النرجس'), findsOneWidget, reason: 'the sheet');
    final asked = _bk(_group(mine: {'status': 'requested'}));
    await t.pumpWidget(layoutHost(PackageBookingStatus(package: asked), scale: 1));
    expect(find.textContaining('حي النرجس'), findsOneWidget, reason: 'the status block');
    await t.pumpWidget(layoutHost(PackageView(package: p.package, booking: p), scale: 1));
    expect(find.textContaining('حي النرجس'), findsOneWidget, reason: 'the package page');
    // the area is drawn in the language of the moment, not the one it was read in
    final both = _bk(_group(offer: {'area': {'id': 4, 'name_ar': 'جدة', 'name_en': 'Jeddah'}}));
    expect(both.area, 'Jeddah');
    AppConfig.lang = 'ar';
    expect(both.area, 'جدة');
    expect(bkPlaceText(both), endsWith('جدة'));
    // an address I may see stands in place of the area; a home has no area or address
    AppConfig.lang = 'en';
    final seen = _bk(_group(offer: {'place_address_hidden': false, 'place_address': 'شارع الأمير سلطان'}, mine: {'status': 'active'}));
    expect(bkPlaceText(seen), endsWith('شارع الأمير سلطان'));
    expect(bkPlaceText(_bk(pkgJson(32, 'ind_home_slots'))), bkPlaceLabel(_bk(pkgJson(32, 'ind_home_slots'))));
  });

  testWidgets('3 (F02): the card shows what I owe once accepted or holding, the package price otherwise', (t) async {
    final accepted = _bk(_group(mine: {'status': 'approved', 'price_due': 250}, over: {'needs_approval': true}));
    expect(accepted.shownPrice, 250);
    await _card(t, accepted);
    expect(find.text(packagePriceLabel(250, 'SAR')), findsOneWidget);
    expect(find.text(packagePriceLabel(450, 'SAR')), findsNothing);
    final fresh = _bk(_group());
    expect(fresh.shownPrice, 450);
    final active = _bk(_group(mine: {'status': 'active', 'price_due': 250}));
    expect(active.shownPrice, 450, reason: 'a paid seat shows the package, not a checkout');
  });

  testWidgets('4 (F03): accepted while another page is on top: the notice only; in front: the payment opens', (t) async {
    final api = _FakeBk(_group(mine: {'status': 'requested'}, over: {'needs_approval': true}));
    await page(t, api);
    final nav = Navigator.of(t.element(find.byType(PackageView)));
    final top = nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('on top'))));
    await _frames(t, 5);
    api.view = _group(mine: {'status': 'approved', 'price_due': 450}, over: {'needs_approval': true});
    LiveEvents.instance.emit(LiveEvents.packageRequestUpdated, {'package_id': 31, 'course_id': 4, 'status': 'approved'});
    await _frames(t);
    expect(find.text('on top'), findsOneWidget);
    expect(find.byKey(const ValueKey('pkb.sheet.confirm')), findsNothing, reason: 'no payment behind another page');
    expect(api.enrolls, isEmpty);
    nav.pop();
    await top;
    await _frames(t, 5);
    // the same acceptance with the page in front: the booking sheet opens on the payment
    api.view = _group(mine: {'status': 'requested'}, over: {'needs_approval': true});
    LiveEvents.instance.emit(LiveEvents.packageRequestUpdated, {'package_id': 31, 'course_id': 4, 'status': 'requested'});
    await _frames(t);
    api.view = _group(mine: {'status': 'approved', 'price_due': 450}, over: {'needs_approval': true});
    LiveEvents.instance.emit(LiveEvents.packageRequestUpdated, {'package_id': 31, 'course_id': 4, 'status': 'approved'});
    await _frames(t);
    expect(find.byKey(const ValueKey('pkb.sheet.confirm')), findsOneWidget);
    await close(t);
  });

  test('5 (F11): an ended booking says what ended it, by the server\'s cause, never «withdrawn» for these', () {
    String line(Map<String, dynamic> j) => BkEnded.fromJson(j)!.line;
    expect(line({'status': 'expired', 'cause': 'hold'}), 'pkb_ended_hold'.tr);
    expect(line({'status': 'expired', 'cause': 'acceptance'}), 'pkb_ended_expired'.tr);
    expect(line({'status': 'cancelled', 'cause': 'left'}), 'pkb_ended_cancelled'.tr);
    expect(line({'status': 'cancelled'}), 'pkb_ended_cancelled'.tr, reason: 'no cause: the status');
    expect(line({'status': 'declined-by-close'}), 'pkb_ended_closed'.tr);
    expect(line({'status': 'declined', 'cause': 'closed'}), 'pkb_ended_closed'.tr);
    expect(line({'status': 'expired'}), 'pkb_ended_expired'.tr);
    for (final j in [
      {'status': 'expired', 'cause': 'hold'},
      {'status': 'cancelled'},
      {'status': 'declined-by-close'},
    ]) {
      expect(line(j), isNot('pkb_ended_withdrawn'.tr), reason: '$j');
    }
    expect(BkEnded.fromJson({'status': 'expired', 'cause': 'hold'})!.againLine, isNull, reason: 'the line says it');
    expect(BkEnded.fromJson({'status': 'declined-by-close'})!.againLine, isNull, reason: 'a closed package takes none');
    expect(BkEnded.fromJson({'status': 'cancelled'})!.againLine, 'pkb_ended_book_again'.tr);
    expect('pkb_ended_hold'.tr, isNot('pkb_ended_hold'));
  });

  testWidgets('6 (B1 #4): Pay sends intent pay; 409 request_closed closes the sheet, reloads and says so', (t) async {
    final api = _FakeBk(_group(mine: {'status': 'approved', 'price_due': 450}, over: {'needs_approval': true}));
    await page(t, api);
    await t.tap(find.byKey(const ValueKey('package.join.pay')));
    await _frames(t);
    await t.tap(find.byKey(const ValueKey('pkb.next')));
    await _frames(t);
    expect(api.enrolls, ['pay']);
    // a held seat pays with the intent too; a new direct booking says none
    expect(_bk(_group(mine: {'status': 'pending_payment'})).paysNow, isTrue);
    expect(_bk(_group()).paysNow, isFalse);
    // the request changed meanwhile
    api
      ..view = _group(mine: {'status': 'approved', 'price_due': 450}, over: {'needs_approval': true})
      ..answer = ApiException(statusCode: 409, message: 'x', code: 'request_closed', body: {'detail': {'code': 'request_closed', 'status': 'declined'}});
    await t.pumpWidget(const SizedBox());
    await page(t, api);
    await t.tap(find.byKey(const ValueKey('package.join.pay')));
    await _frames(t);
    final before = api.reads;
    api.view = _group(mine: {'status': 'declined', 'decline_reason': 'المجموعة اكتملت'}, over: {'needs_approval': true});
    await t.tap(find.byKey(const ValueKey('pkb.next')));
    await _frames(t);
    expect(find.byKey(const ValueKey('pkb.sheet.confirm')), findsNothing, reason: 'the sheet closed');
    expect(api.reads, greaterThan(before), reason: 'read again');
    // (the notice «حجزك تغيّرت حالته» goes to the app's root overlay, which this host does not have)
    expect('pkb_err_state_changed'.tr, isNot('pkb_err_state_changed'));
    expect(find.byKey(const ValueKey('pkb.status.declined')), findsOneWidget, reason: 'the page shows where it stands now');
    await close(t);
  });

  testWidgets('7 (B1 #6): accepted but not payable: the line, and Pay is off on the card and the page', (t) async {
    final p = _bk(_group(mine: {'status': 'approved', 'price_due': 450, 'payable': false}, over: {'needs_approval': true}));
    expect(p.notPayable, isTrue);
    await _card(t, p);
    expect(find.text('pkb_not_payable'.tr), findsOneWidget);
    expect(t.widget<AppButton>(find.byKey(const ValueKey('course.package.pay.31'))).onPressed, isNull);
    await t.pumpWidget(layoutHost(PackageView(package: p.package, booking: p, onJoin: () {}), scale: 1));
    expect(find.text('pkb_not_payable'.tr), findsWidgets);
    expect(t.widget<AppButton>(find.byKey(const ValueKey('package.join.pay'))).onPressed, isNull);
    final ok = _bk(_group(mine: {'status': 'approved', 'price_due': 450, 'payable': true}, over: {'needs_approval': true}));
    await _card(t, ok);
    expect(t.widget<AppButton>(find.byKey(const ValueKey('course.package.pay.31'))).onPressed, isNotNull);
    expect(find.text('pkb_not_payable'.tr), findsNothing);
  });

  test('8 (F07): a place by agreement never shows an address', () {
    final j = pkgJson(33, 'group_agreed', mine: {'status': 'active'});
    final p = _bk({...j, 'offer': {...j['offer'] as Map<String, dynamic>, 'place_address': 'شارع قديم', 'place_address_hidden': false}});
    expect(p.placeAddress, isNull);
    expect(bkPlaceText(p), 'pkb_place_agreed'.tr);
  });

  test('9 (F07): offer.contact is the kind a booking asks (none | basic | home), a string', () {
    expect(PackageOffer.fromJson({'contact': 'basic'}).contact, 'basic');
    expect(PackageOffer.fromJson({'contact': 'home'}).contact, 'home');
    expect(PackageOffer.fromJson({'contact': 'none'}).contact, 'none');
    expect(PackageOffer.fromJson({'contact': {'name': 'x', 'phone': '1'}}).contact, isNull);
    final home = _bk(_group(offer: {'contact': 'home'}));
    expect((home.contactKind, home.asksDetails, home.asksAddress), ('home', true, true));
    final none = _bk(_group(offer: {'contact': 'none'}));
    expect((none.asksDetails, none.asksAddress), (false, false));
  });

  testWidgets('10 (F09): a recorded package is joined, not booked', (t) async {
    final j = pkgJson(34, 'online_one');
    final p = _bk({...j, 'mode': 'recorded', 'delivery': 'online', 'offer': {'group_type': null, 'time_mode': null, 'approval': 'auto'}, 'needs_approval': false});
    expect(p.package.isRecorded, isTrue);
    await _card(t, p);
    expect(t.widget<AppButton>(find.byKey(const ValueKey('course.package.book.34'))).label, 'pkb_card_join'.tr);
    AppConfig.lang = 'ar';
    await _card(t, p);
    expect(t.widget<AppButton>(find.byKey(const ValueKey('course.package.book.34'))).label, 'اشترك');
  });

  testWidgets('11 (F10): a full package is View, the quiet button keyed open', (t) async {
    final p = _bk({..._group(), 'state': 'full', 'full': true, 'overbook': 'none', 'seats_left': 0});
    await _card(t, p);
    final b = t.widget<AppButton>(find.byKey(const ValueKey('course.package.open.31')));
    expect((b.label, b.variant), ('pkb_card_view'.tr, AppButtonVariant.secondary));
    expect(find.byKey(const ValueKey('course.package.book.31')), findsNothing);
  });

  test('12 (F18): the seat squares come from the free seats only; individual slots draw none', () {
    TeacherPackage pk(Map<String, dynamic> over, [String shape = 'group_center']) => TeacherPackage.fromJson({...pkgJson(35, shape), ...over});
    expect(packageSeatsShown(pk({'max_students': 10, 'seats_left': 7, 'seats_taken': 1})), 3, reason: 'never seats_taken');
    expect(packageSeatsShown(pk({'max_students': 10, 'seats_left': 12})), 0, reason: 'more free than the size: none taken');
    expect(packageSeatsShown(pk({'max_students': 10, 'seats_left': 10})), 0);
    expect(packageSeatsShown(pk({'max_students': 10, 'seats_left': null, 'full': false})), isNull);
    final slots = pk({'max_students': 5, 'seats_left': 2, 'full': false}, 'ind_center_slots');
    expect(packageSeatsShown(slots), isNull, reason: 'individual slots: no squares');
    expect(packageSeatsText(slots), isNotEmpty, reason: 'the words only');
  });

  testWidgets('13 (F12): the leave sheet warns of a refund only for what I paid, and says the classes leave my schedule', (t) async {
    Future<void> open(BkPackage p) async {
      await t.pumpWidget(layoutHost(PackageView(package: p.package, booking: p, onLeave: () {}), scale: 1));
      await t.ensureVisible(find.byKey(const ValueKey('package.leave')));
      await t.tap(find.byKey(const ValueKey('package.leave')));
      await _frames(t, 5);
    }

    // paid 450: the refund warning
    await open(_bk(_group(mine: {'status': 'active', 'paid': true})));
    expect(find.byKey(const ValueKey('package.leave.body.paid')), findsOneWidget);
    expect(find.byKey(const ValueKey('package.leave.calendar')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('package.leave.stay')));
    await _frames(t, 5);
    // a free seat of a package that has a price now: no refund words
    await open(_bk(_group(mine: {'status': 'active', 'paid': false})));
    expect(find.byKey(const ValueKey('package.leave.body.free')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('package.leave.stay')));
    await _frames(t, 5);
    // a paid seat of a package that is free now: still the refund warning (paid_at)
    final nowFree = _group(mine: {'status': 'active', 'paid_at': '2026-12-20T10:00:00'}, over: {'final_price': 0, 'price': 0});
    expect(_bk(nowFree).paidSomething, isTrue);
    expect(_bk(_group(mine: {'status': 'active', 'price_due': 0})).paidSomething, isFalse);
  });

  test('14 (F10): the join words and the card counts are the product\'s pkb_ keys (Saudi in both files)', () {
    AppConfig.lang = 'ar';
    expect(packageJoinLabel(PackageJoinState.join), 'pkb_join_join'.tr);
    expect(packageJoinLabel(PackageJoinState.pendingPayment), 'ادفع الحين');
    expect(packageJoinLabel(PackageJoinState.waitlisted, position: 3), contains('٣'));
    expect(pkbSeatsLeftText(3), 'باقي ٣ مقاعد');
    expect(pkbSeatsLeftText(1), 'باقي مقعد واحد');
    expect(pkbCount(2, 'pkb_n_sessions'), 'حصتين');
    AppConfig.lang = 'en';
    expect(pkbSeatsLeftText(3), '3 seats left');
    expect(pkbSeatsLeftText(1), '1 seat left');
    final sync = jsonDecode(File('sync/translation_alfaheem.json').readAsStringSync()) as Map<String, dynamic>;
    for (final k in [for (final k in translation.keys) if (k.startsWith('pkb_join_') || k.startsWith('pkb_pv_') || k.startsWith('pkb_card_') || k.startsWith('pkb_seats_left_')) k]) {
      final s = sync[k] as Map<String, dynamic>?;
      expect(s, isNotNull, reason: '$k is in sync/translation_alfaheem.json');
      expect((s!['ar'] as String).isNotEmpty && (s['base_ar'] as String).isNotEmpty, isTrue, reason: k);
      expect(s['ar'], (translation[k] as Map)['ar'], reason: '$k: the app ships the Saudi text');
    }
  });

  test('15 (F09): a new package and a course that does not say its currency are in riyals', () {
    expect(PackageDraft().currency, 'SAR');
    expect(CourseBrief.fromJson({'id': 1}).currency, 'SAR');
    expect(CourseBrief.fromJson({'id': 1, 'currency': 'egp'}).currency, 'EGP');
    expect(const CourseBrief(id: 1).currency, 'SAR');
  });

  test('16 (F17): a course sold by package reads «من …», never a plain «مجاني»', () {
    CourseModel c(double fees, {String state = 'open', bool closed = false}) => CourseModel.fromJson({
          'id': 9,
          'title_ar': 'دورة',
          'fees': fees,
          'price': fees,
          'currency': 'SAR',
          'sells_by_package': true,
          'booking_state': state,
          'booking_closed': closed,
          'is_enrolled': false,
          'is_published': true,
        });
    expect(coursePackagesPriceLabel(c(300)), startsWith('pkb_from'.tr.replaceAll('{price}', '').trim()));
    expect(coursePackagesPriceLabel(c(300)), contains('300'));
    expect(coursePackagesPriceLabel(c(0)), 'pkb_row_free_pkg'.tr);
    expect(coursePackagesPriceLabel(c(300, state: 'unavailable')), 'pkb_row_not_open'.tr);
    expect(coursePackagesPriceLabel(c(300, closed: true)), 'pkb_row_closed'.tr);
    for (final x in [c(0), c(300), c(0, state: 'unavailable')]) {
      expect(coursePackagesPriceLabel(x), isNot(anyOf('Free', 'مجاني')));
    }
  });

  testWidgets('no overflow: the changed card states, the ended block and the not-payable page', (t) async {
    for (final p in [
      _bk(_group(offer: {'bookable': false})),
      _bk(_group(mine: {'status': 'approved', 'price_due': 250, 'payable': false}, over: {'needs_approval': true})),
      _bk({..._group(), 'state': 'full', 'full': true, 'overbook': 'none', 'seats_left': 0}),
      _bk({..._group(), 'ended_booking': {'status': 'expired', 'cause': 'hold'}}),
    ]) {
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: Column(children: [
                  CoursePackageCard(package: p.package, booking: p, onBook: () {}),
                  PackageBookingStatus(package: p),
                ]),
              ));
    }
    final np = _bk(_group(mine: {'status': 'approved', 'price_due': 250, 'payable': false}, over: {'needs_approval': true}));
    await expectNoLayoutErrors(t, () => PackageView(package: np.package, booking: np, onJoin: () {}));
  });
}
