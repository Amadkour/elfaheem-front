// D-2920: a package booking the teacher approves first — the request states on the model, the course page's package
// cards (only the available ones, «قيد الانتظار», «ادفع الآن»), the package page's state box and the roster's
// Accept / Decline. Plain values only; every screen size, ar / en, text scale 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show PackageRosterList;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackageView;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson;

TeacherPackage pkg(int id, {Map<String, dynamic>? mine, bool approval = true, String state = 'open', String place = 'center'}) =>
    TeacherPackage.fromJson({
      ...packageJson(),
      'id': id,
      'title': 'باقة المراجعة النهائية لاختبارات منتصف الفصل الدراسي الثاني $id',
      'course_id': 4,
      'mode': 'in_person',
      'place': place,
      'needs_approval': approval,
      'state': state,
      'schedule': null,
      'review_status': 'approved',
      'status': 'published',
      'final_price': 450,
      'currency': 'SAR',
      'my_enrollment': ?mine,
    });

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('the request state of a package', () {
    expect(packageRequestState(pkg(1)), PackageRequestState.ask);
    expect(packageRequestState(pkg(1, approval: false)), isNull);
    expect(packageRequestState(pkg(1, mine: {'status': 'requested'})), PackageRequestState.waiting);
    expect(packageRequestState(pkg(1, approval: false, mine: {'status': 'approved'})), PackageRequestState.approved);
    expect(packageRequestState(pkg(1, mine: {'status': 'declined'})), PackageRequestState.declined);
    expect(packageRequestState(pkg(1, mine: {'status': 'pending_payment'})), isNull, reason: 'a held seat is paid as before');
    expect(packageRequestState(pkg(1, mine: {'status': 'expired'})), PackageRequestState.ask);
    expect(PackageEnrollResult.fromJson({'status': 'requested', 'checkout': null}).requested, isTrue);
    expect(PackageRosterRow.fromJson({'id': 9, 'student': {'user_id': 3, 'name': 'A'}, 'status': 'requested'}).enrollmentId, 9);
  });

  test('the course page lists the available packages only', () {
    expect(CoursePackagesView.shown(pkg(1)), isTrue);
    expect(CoursePackagesView.shown(pkg(1, state: 'closed')), isFalse);
    expect(CoursePackagesView.shown(pkg(1, state: 'in_review')), isFalse);
    expect(CoursePackagesView.shown(pkg(1, state: 'closed', mine: {'status': 'requested'})), isTrue, reason: 'mine stays');
    expect(CoursePackagesView.shown(pkg(1, state: 'full')), isTrue, reason: 'the fixture waits on a full package');
  });

  final list = CoursePackagesList(sellsByPackage: true, items: [
    pkg(1),
    pkg(2, mine: {'status': 'requested'}),
    pkg(3, approval: false, mine: {'status': 'approved'}),
    pkg(4, mine: {'status': 'declined'}, place: 'home'),
    pkg(5, state: 'closed'),
  ]);

  testWidgets('the package cards: ask, pending, pay now, ask again; no overflow', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: CoursePackagesView(list: list, onBook: (_) {})));
    AppConfig.lang = 'en';
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackagesView(list: list, onBook: (_) {})), scale: 1));
    expect(find.byKey(const ValueKey('course.package.ask.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('course.package.pending.2')), findsOneWidget);
    expect(find.byKey(const ValueKey('course.package.pay.3')), findsOneWidget);
    expect(find.text('pkr_ask_again'.tr), findsOneWidget);
    expect(find.byKey(const ValueKey('course.package.5')), findsNothing, reason: 'a closed package is not shown');
    expect(find.textContaining('450'), findsWidgets, reason: 'the real price');
  });

  testWidgets('the package page: the request states have one clear action; no overflow', (t) async {
    for (final p in [pkg(1), pkg(2, mine: {'status': 'requested'}), pkg(3, approval: false, mine: {'status': 'approved'}), pkg(4, mine: {'status': 'declined'})]) {
      await expectNoLayoutErrors(t, () => PackageView(package: p, onJoin: () {}, onCancelRequest: () {}), scaffold: false);
    }
    AppConfig.lang = 'en';
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1400, 1200);
    addTearDown(t.view.reset);
    await t.pumpWidget(layoutHost(PackageView(package: pkg(2, mine: {'status': 'requested'}), onJoin: () {}, onCancelRequest: () {}), scale: 1, scaffold: false));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('pkr_waiting_title'.tr), findsOneWidget);
    expect(find.byKey(const ValueKey('package.request.cancel')), findsOneWidget);
    expect(find.text('pkr_ask'.tr), findsNothing, reason: 'nothing to press while waiting');
    await t.pumpWidget(layoutHost(PackageView(package: pkg(1), onJoin: () {}), scale: 1, scaffold: false));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('pkr_ask'.tr), findsOneWidget);
    expect(find.text('pkr_ask_note'.tr), findsOneWidget);
  });

  testWidgets('the roster: a request shows the details and Accept / Decline', (t) async {
    final rows = [
      PackageRosterRow.fromJson({
        'id': 9,
        'student': {'user_id': 3, 'name': 'سارة محمد عبدالله'},
        'status': 'requested',
        'contact': {'name': 'ولي الأمر', 'phone': '+966 50 111 2222', 'address': 'حي النرجس، الرياض'},
      }),
      PackageRosterRow.fromJson({'id': 10, 'student': {'user_id': 4, 'name': 'B'}, 'status': 'approved'}),
    ];
    final decided = <(int, bool)>[];
    await expectNoLayoutErrors(
        t, () => SingleChildScrollView(child: PackageRosterList(load: () async => rows, onDecide: (r, a, _) async => decided.add((r.enrollmentId, a)))));
    AppConfig.lang = 'en';
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageRosterList(load: () async => rows, onDecide: (r, a, _) async => decided.add((r.enrollmentId, a)))), scale: 1));
    await t.pumpAndSettle();
    expect(find.text('+966 50 111 2222'), findsOneWidget);
    expect(find.byKey(const ValueKey('roster.4.accept')), findsNothing);
    await t.tap(find.byKey(const ValueKey('roster.3.accept')));
    await t.pumpAndSettle();
    expect(decided.single, (9, true));
  });
}
