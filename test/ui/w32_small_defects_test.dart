// D-3160: the small booking defects. Opening a package on taken times is a question that stays, with a way to the
// clashing days; the picked times survive turning the phone; the typed time picker fits 320 px; a one-to-one package
// filled by other packages is not «full»; leaving a changed form asks whatever the change came from; the bookings page
// has a URL.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/routing/app_routes.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart' show PkdPackageCard;
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/utils/web_entry_route.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'package_booking_test.dart' show pkgJson;

final _taken = ApiException(statusCode: 409, message: 'busy', code: 'time_taken', body: const {'detail': {
  'code': 'time_taken',
  'taken': [{'day': 6, 'start': '17:00'}],
  'clashes': [
    {'day': 6, 'start': '17:00', 'package_title': 'مجموعة أ', 'with': {'day': 6, 'start': '16:30'}},
  ],
}});

Map<String, dynamic> _groupJson() => pkgJson(9, 'group_center')
  ..['course_id'] = 5
  ..['schedule'] = {
    'freq': 'weekly', 'interval': 1, 'weekdays': [6], 'start_date': '2027-01-03', 'start_time': '17:00', 'end_time': '18:00', 'count': 8,
  };

class _Api extends TeachersApi {
  int opened = 0;

  @override
  Future<TeacherPackage> package(int id, {int? studentId}) async => TeacherPackage.fromJson(_groupJson());

  @override
  Future<TeacherPackage> quickPackage(int id, {double? price, int? maxStudents, bool? open}) async {
    opened++;
    return TeacherPackage.fromJson(_groupJson());
  }

  @override
  Future<List<CourseWithPackages>> coursesPackages() async =>
      const [CourseWithPackages(course: CourseBrief(id: 5, nameAr: 'رياضيات', nameEn: 'Maths', modes: ['in_person'], currency: 'SAR'))];
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<BuildContext> _host(WidgetTester t, Size size) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  late BuildContext ctx;
  await t.pumpWidget(layoutHost(Builder(builder: (c) {
    ctx = c;
    return const SizedBox.expand();
  }), scale: 1));
  await _settle(t);
  return ctx;
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() {
    AppDigits.configure('latin');
    AppConfig.lang = 'ar';
    AppConfig.setDisableList(const []);
  });
  tearDown(() => AppConfig.lang = 'en');

  testWidgets('a refused opening stays on screen; back changes nothing', (t) async {
    final ctx = await _host(t, const Size(390, 800));
    final api = _Api();
    var done = false;
    TeacherPackage? out;
    resolvePackageClash(ctx, api: api, packageId: 9, error: _taken).then((v) {
      out = v;
      done = true;
    });
    await _settle(t);
    await t.pump(const Duration(seconds: 20)); // a toast would be long gone
    expect(find.textContaining('مجموعة أ'), findsOneWidget);
    expect(find.text('ds_back'.tr), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('app.confirm.cancel')));
    await _settle(t);
    expect(done, isTrue);
    expect(out, isNull);
    expect(api.opened, 0);
  });

  testWidgets('«change the times» opens the form on the clash', (t) async {
    final ctx = await _host(t, const Size(390, 800));
    resolvePackageClash(ctx, api: _Api(), packageId: 9, error: _taken).ignore();
    await _settle(t);
    await t.tap(find.byKey(const ValueKey('app.confirm.ok')));
    await _settle(t);
    expect(find.byType(PackageWizardForm), findsOneWidget);
    final form = t.widget<PackageWizardForm>(find.byType(PackageWizardForm));
    expect(form.clashes.single.packageTitle, 'مجموعة أ');
    expect(find.textContaining('مجموعة أ', skipOffstage: false), findsWidgets);
  });

  testWidgets('the picked time stays when the phone turns', (t) async {
    final ctx = await _host(t, const Size(390, 800));
    final j = pkgJson(4, 'group_center')
      ..['schedule'] = null
      ..['offer'] = {
        'group_type': 'individual', 'place': 'center', 'time_mode': 'agreed', 'weekly_sessions': 1, 'approval': 'approve',
      };
    showPackageBookingSheet(ctx, BkPackage.fromJson(j), enroll: (_) async => throw UnimplementedError()).ignore();
    await _settle(t);
    PackageBookingController k() => t.widget<PackageBookingSheetView>(find.byType(PackageBookingSheetView)).controller;
    k().setTimes([bkTime(6, '18:00')]);
    await t.pump();
    for (final s in const [Size(800, 390), Size(390, 800)]) {
      t.view.physicalSize = s;
      await _settle(t);
      expect(k().picked.single.start, '18:00', reason: '$s');
    }
  });

  testWidgets('the typed time picker shows AM / PM whole at 320, and keeps its mode when the phone turns', (t) async {
    final ctx = await _host(t, const Size(320, 640));
    showAppTimePicker(context: ctx, initialTime: const TimeOfDay(hour: 17, minute: 0)).ignore();
    await _settle(t);
    await t.tap(find.byIcon(Icons.keyboard_outlined));
    await _settle(t);
    expect(find.byType(TextField), findsNWidgets(2));
    final view = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(SingleChildScrollView)).first;
    final box = t.getRect(view);
    final column = t.getRect(find.descendant(of: view, matching: find.byType(AnimatedContainer)).first);
    expect(column.left, greaterThanOrEqualTo(box.left - .5));
    expect(column.right, lessThanOrEqualTo(box.right + .5));
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(320));
    t.view.physicalSize = const Size(640, 320);
    await _settle(t);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(t.takeException(), isNull);
  });

  PkdPackage pkg(Map<String, dynamic> extra) => PkdPackage.fromJson({
        'id': 7, 'title': 'باقة', 'state': 'full', 'is_open': true, 'mode': 'live', 'group_type': 'individual', 'time_mode': 'fixed',
        'weekly_sessions': 1, 'price': 100, 'currency': 'SAR', 'seats_total': 1, 'seats_taken': 0, 'seats_left': 0,
        'counts': {'requested': 0, 'approved': 0, 'pending_payment': 0, 'offered': 0, 'active': 0, 'waitlisted': 0},
        ...extra,
      });

  testWidgets('a package my other packages filled is «times taken», one with a student is «full»', (t) async {
    expect(pkg({}).busyElsewhere, isTrue);
    expect(pkg({'seats_taken': 1, 'counts': {'active': 1}}).busyElsewhere, isFalse);
    expect(pkg({'counts': {'approved': 1}}).busyElsewhere, isFalse);
    expect(pkg({'group_type': 'group'}).busyElsewhere, isFalse);
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PkdPackageCard(package: pkg({}), onOpen: (_) {})));
    AppConfig.lang = 'ar';
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PkdPackageCard(package: pkg({}), onOpen: (_) {})), scale: 1));
    await _settle(t);
    expect(find.text('w32_state_busy'.tr), findsOneWidget);
    expect(find.text('w32_busy_note'.tr), findsOneWidget);
    expect(find.text('pkd_state_full'.tr), findsNothing);
  });

  testWidgets('leaving asks after a change with no touch, and not without a change', (t) async {
    for (final change in [false, true]) {
      final ctx = await _host(t, const Size(390, 800));
      openPackageForm(ctx, api: _Api(), package: TeacherPackage.fromJson(_groupJson())).ignore();
      await _settle(t);
      if (change) t.widget<PackageWizardForm>(find.byType(PackageWizardForm)).draft.title = 'اسم جديد';
      Navigator.of(t.element(find.byType(PackageWizardForm))).maybePop();
      await _settle(t);
      expect(find.text('ds_unsaved_title'.tr), change ? findsOneWidget : findsNothing);
      expect(find.byType(PackageWizardForm), change ? findsOneWidget : findsNothing);
    }
  });

  test('the bookings page has a URL', () {
    final m = AppRoutes.match('/teacher/courses/19/bookings');
    expect(m?.id, 'teacher.course_bookings');
    expect(m!.intParam('courseId'), 19);
    expect(resolveWebEntry('/teacher/courses/19/bookings', signedIn: true, home: '/teacher_dashboard', isLink: (_) => false),
        (route: '/teacher/courses/19/bookings', overHome: true));
  });
}
