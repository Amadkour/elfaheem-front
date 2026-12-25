// QA flow F10 round 2 (Alfaheem): the package page and the course card for a full package, a waiting list, an
// offered seat (24 h) and a full slots package, with plain values shaped like the server's package_view
// (back tests/alfaheem_flows/flow_F10.py). Arabic is checked too: «مكتملة» with «عرض» only.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackageView;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'flow_f10_cards_test.dart' show pkg, slotsOffer;

void main() {
  // the course cards read the product's pkb_ strings (F1 r2): the real translation file, as the app loads it
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  AppDigits.configure('latin');
  setUp(() => AppConfig.lang = 'en');

  Future<void> page(WidgetTester t, TeacherPackage p) async {
    await expectNoLayoutErrors(t, () => PackageView(package: p, onJoin: () {}, onLeave: () {}), scaffold: false);
    AppConfig.lang = 'en';
    await t.pumpWidget(layoutHost(PackageView(package: p, onJoin: () {}, onLeave: () {}), scale: 1, scaffold: false));
  }

  testWidgets('F10 r2: a full package without a waiting list has no button to press on its page', (t) async {
    await page(t, pkg(1));
    expect(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('package.join')), findsNothing);
    expect(find.text('u6_full'.tr), findsOneWidget, reason: 'the box says «مكتملة»');
  });

  testWidgets('F10 r2: full + waitlist offers «join the waiting list»', (t) async {
    await page(t, pkg(2, overbook: 'waitlist'));
    expect(find.byKey(const ValueKey('package.join.joinWaitlist')), findsOneWidget);
  });

  testWidgets('F10 r2: an offered seat asks for the payment with its 24 h countdown', (t) async {
    final until = DateTime.now().toUtc().add(const Duration(hours: 23)).toIso8601String();
    await page(t, pkg(4, overbook: 'waitlist', mine: {'status': 'offered', 'hold_until': until, 'expires_at': until}));
    expect(find.byKey(const ValueKey('package.join.offered')), findsOneWidget);
    expect(find.textContaining('before the time runs out'), findsOneWidget);
  });

  testWidgets('F10 r2: an individual slots package with no free time is View only (never a waiting list)', (t) async {
    await page(t, pkg(5, left: 4, offer: slotsOffer));                 // the server stores overbook none for slots (D-2974)
    expect(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('package.join')), findsNothing);
    expect(find.byKey(const ValueKey('package.join.joinWaitlist')), findsNothing);
  });

  testWidgets('F10 r2: Arabic course card of a full package reads «مكتملة» with «عرض»', (t) async {
    AppConfig.lang = 'ar';
    final list = CoursePackagesList(sellsByPackage: true, items: [pkg(1), pkg(5, left: 4, offer: slotsOffer)]);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackagesView(list: list, onBook: (_) {})), scale: 1));
    expect(find.text('مكتملة'), findsNWidgets(2));
    expect(find.text('عرض'), findsNWidgets(2));
    expect(find.text('قائمة الانتظار'), findsNothing, reason: 'a slots package never queues');
  });
}
