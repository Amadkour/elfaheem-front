// fx1228 s-pay: what a PAID seat shows the student. The receipt line of my booking («المبلغ المدفوع»: the payment's
// own amount and date, `my_enrollment.paid_amount` / `paid_at`, never the package's price now) and «افتح الدورة»
// (the big button of a seat with no classes of its own in the schedule, the small one next to «افتح جدولي»).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackageView;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packagePriceLabel;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'package_booking_test.dart' show pkgJson;

BkPackage _paid({Map<String, dynamic> more = const {}, double price = 450}) => BkPackage.fromJson(pkgJson(
      1,
      'group_center',
      price: price,
      mine: {'status': 'active', 'price_due': price, 'paid': true, 'paid_amount': 450.0, 'paid_at': '2026-12-26T09:30:00', ...more},
    ));

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('paid_amount is the payment\'s own amount; nothing paid reads null', () {
    expect(_paid().mine!.paidAmount, 450);
    expect(_paid().mine!.paidAt, isNotNull);
    expect(_paid().paidSomething, isTrue);
    final free = BkPackage.fromJson(pkgJson(2, 'group_center', mine: {'status': 'active', 'paid': false, 'paid_amount': null, 'paid_at': null}));
    expect(free.mine!.paidAmount, isNull);
    expect(free.paidSomething, isFalse, reason: 'a free seat of a package that has a price today was never paid');
    // an older server: no paid fields at all
    final old = BkPackage.fromJson(pkgJson(3, 'group_center', mine: {'status': 'active'}));
    expect(old.mine!.paidAmount, isNull);
  });

  testWidgets('the paid seat shows «المبلغ المدفوع» with what was paid, not the price now', (t) async {
    // the package costs 600 today; I paid 450
    final b = _paid(price: 600);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: b)), scale: 1));
    final line = t.widget<Text>(find.byKey(const ValueKey('pkb.status.paid'))).data!;
    expect(line, contains(packagePriceLabel(450, 'SAR')));
    expect(line, isNot(contains(packagePriceLabel(600, 'SAR'))));
    expect(find.text('pkb_paid_amount'.tr), findsOneWidget);
    // a seat that is not paid (held, accepted) has no receipt line
    for (final s in const ['approved', 'pending_payment']) {
      final open = BkPackage.fromJson(pkgJson(4, 'group_center', mine: {'status': s, 'price_due': 450}));
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: open)), scale: 1));
      expect(find.byKey(const ValueKey('pkb.status.paid')), findsNothing, reason: s);
    }
    for (final lang in const ['ar', 'en']) {
      AppConfig.lang = lang;
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PackageBookingStatus(package: b)));
    }
  });

  testWidgets('«افتح الدورة»: the big button of a paid seat without its own classes, the small one beside my schedule', (t) async {
    var opened = 0;
    final b = _paid();
    await t.pumpWidget(layoutHost(PackageView(package: b.package, booking: b, onJoin: () {}, onLeave: () {}, onOpenCourse: () => opened++), scale: 1, scaffold: false));
    expect(find.byKey(const ValueKey('package.schedule')), findsNothing);
    await t.tap(find.byKey(const ValueKey('package.course')).first);
    expect(opened, 1);
    // with my own series: the schedule is the big button, the course a small one
    final s = _paid(more: {'series_id': 77});
    await t.pumpWidget(layoutHost(PackageView(package: s.package, booking: s, onJoin: () {}, onLeave: () {}, onOpenCourse: () => opened++), scale: 1, scaffold: false));
    expect(find.byKey(const ValueKey('package.schedule')), findsWidgets);
    expect(find.byKey(const ValueKey('package.course')), findsOneWidget);
    expect(find.byKey(const ValueKey('package.leave')), findsOneWidget);
    // not offered (a package with no course): no dead button
    await t.pumpWidget(layoutHost(PackageView(package: b.package, booking: b, onJoin: () {}, onLeave: () {}), scale: 1, scaffold: false));
    expect(find.byKey(const ValueKey('package.course')), findsNothing);
    // not mine yet: never offered
    final open = BkPackage.fromJson(pkgJson(5, 'group_center', mine: {'status': 'approved', 'price_due': 450}));
    await t.pumpWidget(layoutHost(PackageView(package: open.package, booking: open, onJoin: () {}, onOpenCourse: () {}), scale: 1, scaffold: false));
    expect(find.byKey(const ValueKey('package.course')), findsNothing);
    for (final lang in const ['ar', 'en']) {
      AppConfig.lang = lang;
      await expectNoLayoutErrors(t, () => PackageView(package: s.package, booking: s, onJoin: () {}, onLeave: () {}, onOpenCourse: () {}), scaffold: false);
      await expectNoLayoutErrors(t, () => PackageView(package: b.package, booking: b, onJoin: () {}, onLeave: () {}, onOpenCourse: () {}), scaffold: false);
    }
  });
}
