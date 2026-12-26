// The student's course cards after the s-home round (fx1228): a course sold by package reads «من ٣٠٠ ر.س» on every
// card (list card, guest row, home seal), never a plain price or a «مجاني» it does not mean; its cover chip says how it
// is taught (حضوري / عن بُعد), never "Recorded lessons"; a closed booking is a quiet state; a missing currency is the
// Saudi riyal.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart';
import 'package:flutter_education_app/features/courses/course_price_seal.dart';
import 'package:flutter_education_app/features/courses/course_row.dart';
import 'package:flutter_education_app/features/guest/guest_home_parts.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

CourseModel course(
  int id,
  double fees, {
  bool byPackage = true,
  String state = 'open',
  bool closed = false,
  String delivery = 'in_person',
  String? currency = 'SAR',
  String title = 'تأسيس الرياضيات للصف الثالث المتوسط',
}) =>
    CourseModel.fromJson({
      'id': id,
      'name_ar': title,
      'name_en': 'Maths foundation',
      'fees': fees,
      'final_price': fees,
      'currency': currency,
      'type': 'recorded',
      'delivery_mode': delivery,
      'sells_by_package': byPackage,
      'booking_state': state,
      'booking_closed': closed,
      'show_price_home': true,
      'is_enrolled': false,
      'is_published': true,
      'teacher': {'id': 3, 'name': 'فهد بن عبدالله القحطاني', 'role': 'teacher', 'gmail': '', 'created_at': '2026-11-28T04:10:49'},
    });

Widget card(CourseModel c, {CourseCardShape shape = CourseCardShape.tile}) =>
    CourseCard(course: c, isTeacher: false, onTap: (_) {}, pageName: 't', shape: shape, fixedWidth: shape == CourseCardShape.tile ? 188 : null);

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('a missing or unknown currency is the Saudi riyal', () {
    expect(AppCurrencyX.fromCode(null), AppCurrency.sar);
    expect(AppCurrencyX.fromCode(''), AppCurrency.sar);
    expect(AppCurrencyX.fromCode('xyz'), AppCurrency.sar);
    expect(AppCurrencyX.fromCode('usd'), AppCurrency.usd);
    expect(course(1, 300, currency: null).currency, AppCurrency.sar);
    expect(HomeCardPrice.fromJson({'amount': 300})!.currency, AppCurrency.sar);
    expect(HomeCardPrice.fromJson({'amount': 300, 'currency': 'SAR'})!.currency, AppCurrency.sar);
  });

  test('the home seal of a course sold by package: «من», never free by mistake', () {
    final open = HomeCardPrice.ofCourse(course(1, 300))!;
    expect((open.amount, open.from, open.original), (300.0, true, null));
    expect(HomeCardPrice.ofCourse(course(2, 0)), isNull);
    expect(HomeCardPrice.ofCourse(course(3, 300, state: 'unavailable')), isNull);
    expect(HomeCardPrice.ofCourse(course(4, 300, closed: true)), isNull);
    final plain = HomeCardPrice.ofCourse(course(5, 0, byPackage: false))!;
    expect((plain.amount, plain.from), (0.0, false));
    // the server's block (/me/home grade subjects)
    expect(HomeCardPrice.fromJson({'amount': 300, 'currency': 'SAR', 'from': true})!.from, isTrue);
    expect(HomeCardPrice.fromJson({'amount': 0, 'currency': 'SAR', 'free': true, 'from': true}), isNull);
    expect(HomeCardPrice.fromJson({'amount': 0, 'currency': 'SAR', 'free': true})!.amount, 0);
    const seal = CoursePriceSeal(amount: 300, currency: AppCurrency.sar, from: true);
    expect(seal.semanticLabel(), coursePackagesPriceLabel(course(1, 300)));
    expect(seal.semanticLabel(), startsWith('من'));
  });

  testWidgets('a package course card: «من ٣٠٠ ر.س», the delivery chip, no "Recorded lessons"', (t) async {
    await t.pumpWidget(layoutHost(Center(child: card(course(1, 300))), scale: 1));
    await t.pump();
    expect(find.text('sa_guest_chip_person'.tr), findsOneWidget);
    expect(find.text('course_list_recorded'.tr), findsNothing);
    expect(find.textContaining(coursePackagesPriceLabel(course(1, 300)), findRichText: true), findsOneWidget);
    expect(coursePackagesPriceLabel(course(1, 300)), contains('ر.س'));

    await t.pumpWidget(layoutHost(Center(child: card(course(2, 300, delivery: 'online', closed: true))), scale: 1));
    await t.pump();
    expect(find.text('sa_guest_chip_online'.tr), findsOneWidget);
    final footer = t.widget<CoursePriceFooter>(find.byType(CoursePriceFooter));
    expect((footer.price, footer.muted, footer.free), ('pkb_row_closed'.tr, true, false));

    // an ordinary recorded course keeps its chip and its price
    await t.pumpWidget(layoutHost(Center(child: card(course(3, 0, byPackage: false))), scale: 1));
    await t.pump();
    expect(find.text('course_list_recorded'.tr), findsOneWidget);
    expect(find.textContaining('free'.tr, findRichText: true), findsOneWidget);
  });

  testWidgets('the guest home row of a package course never reads a plain price or «مجاني»', (t) async {
    final list = [course(1, 300), course(2, 0, state: 'unavailable', delivery: 'online'), course(3, 0, byPackage: false, delivery: 'both')];
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: GuestCoursesCard(courses: list, onOpen: (_) {})), scale: 1));
    await t.pump();
    expect(find.textContaining(coursePackagesPriceLabel(list[0]), findRichText: true), findsOneWidget);
    expect(find.textContaining('pkb_row_not_open'.tr, findRichText: true), findsOneWidget);
    expect(find.textContaining('free'.tr, findRichText: true), findsOneWidget); // only the really free one
  });

  testWidgets('no overflow: the cards and the seals', (t) async {
    final list = [
      course(1, 300),
      course(2, 12450, delivery: 'both'),
      course(3, 0, delivery: 'online'),
      course(4, 300, state: 'unavailable'),
      course(5, 300, closed: true, delivery: 'both'),
    ];
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [for (final c in list) card(c)]),
          for (final c in list) card(c, shape: CourseCardShape.row),
          GuestCoursesCard(courses: list, onOpen: (_) {}, max: 5),
          const Wrap(spacing: 8, children: [
            CoursePriceSeal(amount: 300, currency: AppCurrency.sar, from: true, compact: true),
            CoursePriceSeal(amount: 12450.5, currency: AppCurrency.sar, from: true),
          ]),
          HomeExploreGrid(
            courses: [for (final c in list) HomeExploreItem(name: c.titleAr ?? '', teacher: c.teacher?.name ?? '', price: HomeCardPrice.ofCourse(c))],
            onOpen: (_) {},
            onAll: () {},
          ),
        ]),
      ),
    );
  });
}
