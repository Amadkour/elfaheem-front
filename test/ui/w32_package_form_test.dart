// The package form after plan W32: the courses in one strip, the box that names the course, «جماعي» and the name chosen by
// themselves, one student for one-to-one, and the centre with its hours and busy times said on the times.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatsApi;
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/package_center_pick.dart';
import 'package:flutter_education_app/features/teachers/offer/package_course_strip.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _maths = CourseBrief(id: 5, nameAr: 'رياضيات ثالث متوسط', subjectAr: 'رياضيات', gradeAr: 'ثالث متوسط', modes: ['recorded', 'in_person', 'live'], places: ['center', 'home']);
const _physics = CourseBrief(id: 6, nameAr: 'فيزياء ثاني ثانوي', subjectAr: 'فيزياء', modes: ['in_person'], places: ['center']);
const _homeOnly = CourseBrief(id: 7, nameAr: 'تأسيس', modes: ['in_person'], places: ['home']);

final _hours = [for (final d in [5, 6, 0, 1, 2, 3]) CenterHours(day: d, open: '16:00', close: '22:00')];
final _nour = TeachCenter(id: 1, name: 'مركز النور', address: 'حي الملقا، شارع أنس', hours: _hours, isDefault: true, canEdit: true, areaId: 3);
const _waiting = TeachCenter(id: 2, name: 'مركز التميز', address: 'حي الياسمين', status: 'pending');

class _Api extends TeachersApi {
  _Api({this.courses = const [_maths, _physics]});
  final List<CourseBrief> courses;
  Object? refuse;
  Map<String, dynamic>? sent;

  @override
  Future<List<CourseWithPackages>> coursesPackages() async => [for (final c in courses) CourseWithPackages(course: c)];
  @override
  Future<TeacherCenterAddress> centerAddress() async => const TeacherCenterAddress(address: 'حي الملقا، شارع أنس', source: 'card');
  @override
  Future<TeacherPackage> createPackage(PackageDraft d, {bool serverApproval = false}) async {
    sent = d.toLinkedJson();
    throw refuse!;
  }
}

class _Seats extends SeatsApi {
  @override
  Future<Map<String, String>> explicitPolicy() async => const {};
}

class _Centers extends CentersApi {
  _Centers({this.fail});
  final Object? fail;

  @override
  Future<List<TeachCenter>> mine() async => fail == null ? [_waiting, _nour] : throw fail!;
  @override
  Future<CenterAvailability> availability(int id, {int? packageId}) async =>
      CenterAvailability(hours: _hours, busy: const [CenterBusy(day: 0, start: '17:00', end: '18:00')]);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(WidgetTester t, Widget child, {Size size = const Size(390, 5000)}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(layoutHost(child, scale: 1));
  await _settle(t);
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _tap(WidgetTester t, String k) async {
  await t.ensureVisible(_key(k));
  await t.pump();
  await t.tap(_key(k));
  await _settle(t);
}

PackageDraft _draftOf(WidgetTester t) => t.widget<PackageWizardForm>(find.byType(PackageWizardForm)).draft;

Widget _page({_Api? api, _Centers? centers, CourseBrief? course}) => PackageWizardPage(
    api: api ?? _Api(), seatsApi: _Seats(), centersApi: centers ?? _Centers(), course: course == null ? null : CourseWithPackages(course: course));

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() {
    AppDigits.configure('latin');
    AppConfig.lang = 'ar';
    AppConfig.setDisableList(const []);
  });
  tearDown(() {
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
  });

  test('the name: the course, then how it is taught', () {
    String name(String? mode, String? type, [String? place]) => packageAutoTitle(courseName: 'رياضيات', mode: mode, groupType: type, place: place);
    expect(name('live', 'group'), 'رياضيات - جماعي');
    expect(name('live', 'individual'), 'رياضيات - انفرادي');
    expect(name('recorded', null), 'رياضيات - مسجّلة');
    expect(name('in_person', 'group', 'center'), 'رياضيات - جماعي في المركز');
    expect(name('in_person', 'individual', 'home'), 'رياضيات - انفرادي ${'pkn_at_home'.tr}');
    expect(name('in_person', 'individual', 'agreed'), 'رياضيات - انفرادي بالاتفاق');
    expect(name('in_person', 'group'), 'رياضيات - جماعي');
    expect(name(null, null), '');
    expect(packageAutoTitle(courseName: ' ', subject: 'فيزياء', mode: 'live', groupType: 'group'), 'فيزياء - جماعي');
    expect(packageAutoTitle(courseName: 'س' * 300, mode: 'live', groupType: 'group').length, kPackageTitleMax);
  });

  test('the centre\'s hours in words', () {
    final l = centerHoursLines([..._hours, const CenterHours(day: 4, open: '14:00', close: '20:00')]);
    expect(l, hasLength(2));
    expect(l.first, startsWith('السبت – الخميس: '));
    expect(l.last, startsWith('الجمعة: '));
    expect(centerHoursLines(const []), isEmpty);
  });

  testWidgets('a picked course: group, its first way of teaching, the name; another course gives its own', (t) async {
    await _pump(t, _page());
    expect(_key('package.save'), findsNothing);
    await _tap(t, 'package.course.5');
    final d = _draftOf(t);
    expect((d.mode, d.kind, d.seats, d.title), ('live', 'group', 10, 'رياضيات ثالث متوسط - جماعي'));
    expect(find.text('باقة في: رياضيات ثالث متوسط'), findsOneWidget);
    expect(find.text('pkn_title_auto'.tr), findsOneWidget);
    await _tap(t, 'package.course.6');
    expect((d.courseId, d.mode, d.place, d.title), (6, 'in_person', 'center', 'فيزياء ثاني ثانوي - جماعي في المركز'));
  });

  testWidgets('a course taught at home only is one-to-one; the next one is a group again', (t) async {
    await _pump(t, _page(api: _Api(courses: const [_homeOnly, _maths])));
    await _tap(t, 'package.course.5');
    await _tap(t, 'package.course.7');
    final d = _draftOf(t);
    expect((d.place, d.kind, d.seats, d.schedule), ('home', 'individual', 1, null));
    await _tap(t, 'package.course.5');
    expect((d.mode, d.kind, d.seats), ('live', 'group', 10));
    expect(d.schedule, isNotNull);
  });

  testWidgets('the name follows until the teacher types his own; cleared, it follows again', (t) async {
    await _pump(t, _page(course: _maths));
    final d = _draftOf(t);
    await _tap(t, 'package.type.individual');
    expect(d.title, endsWith('- انفرادي'));
    final field = find.descendant(of: _key('package.title'), matching: find.byType(EditableText));
    await t.enterText(field, 'باقتي');
    await _tap(t, 'package.type.group');
    expect(d.title, 'باقتي');
    await t.enterText(field, '');
    await t.pump();
    expect(d.title, '', reason: 'not filled again under the finger');
    await _tap(t, 'package.type.individual');
    expect(d.title, endsWith('- انفرادي'));
    expect(t.widget<EditableText>(field).controller.text, d.title);
  });

  testWidgets('one-to-one = 1 student, the group its own number', (t) async {
    await _pump(t, _page(course: _maths));
    final d = _draftOf(t);
    await _tap(t, 'package.type.individual');
    expect(d.seats, 1);
    await _tap(t, 'package.type.group');
    expect(d.seats, 10);
    await t.enterText(find.descendant(of: _key('package.seats.live.null.group'), matching: find.byType(EditableText)), '12');
    await _settle(t);
    await _tap(t, 'package.type.individual');
    expect(d.seats, 1);
    await _tap(t, 'package.type.group');
    expect(d.seats, 12);
  });

  testWidgets('a saved package keeps its name', (t) async {
    final p = TeacherPackage.fromJson({'id': 3, 'course_id': 5, 'mode': 'live', 'title': 'اسم قديم', 'status': 'draft', 'offer': {'group_type': 'group', 'time_mode': 'fixed'}});
    await _pump(t, PackageWizardForm(draft: PackageDraft.of(p), package: p, course: _maths, onSave: () {}));
    await _tap(t, 'package.type.individual');
    expect(_draftOf(t).title, 'اسم قديم');
    expect(find.byType(PackageCourseStrip), findsNothing);
    expect(_key('package.course.band'), findsOneWidget);
  });

  testWidgets('what fills itself is not an unsaved change', (t) async {
    late BuildContext ctx;
    await _pump(t, Builder(builder: (c) {
      ctx = c;
      return const SizedBox.expand();
    }), size: const Size(390, 900));
    Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => _page(course: _physics))).ignore();
    await _settle(t);
    expect(_draftOf(t).centerId, 1);
    Navigator.of(t.element(find.byType(PackageWizardForm))).maybePop();
    await _settle(t);
    expect(find.byType(PackageWizardForm), findsNothing);
  });

  testWidgets('the strip: the wheel and the arrows move it, the mouse drags it', (t) async {
    final many = [for (var i = 1; i <= 12; i++) CourseBrief(id: i, nameAr: 'دورة طويلة الاسم رقم $i في الرياضيات', subjectAr: 'رياضيات')];
    await _pump(t, Center(child: SizedBox(width: 560, child: PackageCourseStrip(courses: many, selectedId: 1, onPick: (_) {}))), size: const Size(1366, 768));
    final p = t.state<ScrollableState>(find.descendant(of: _key('package.course.strip'), matching: find.byType(Scrollable))).position;
    final at = t.getCenter(_key('package.course.strip'));
    final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(at);
    await t.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
    await t.pump();
    expect(p.pixels, 120);
    await t.tap(_key('package.course.next'));
    await _settle(t);
    final after = p.pixels;
    expect(after, greaterThan(300));
    await t.dragFrom(at, const Offset(200, 0), kind: PointerDeviceKind.mouse);
    await _settle(t);
    expect(p.pixels, greaterThan(after), reason: 'RTL: dragging right shows what is on the left');
  });

  group('the centre', () {
    testWidgets('the main one is chosen by itself; its closed and busy hours are said on the days', (t) async {
      await _pump(t, _page(course: _physics));
      final d = _draftOf(t);
      expect(d.centerId, 1);
      expect(_key('package.center.card.1'), findsOneWidget);
      expect(_key('package.location'), findsNothing);
      final body = d.toLinkedJson();
      expect((body['center_id'], body['location'], body['area_id'], body['save_center_address']), (1, 'حي الملقا، شارع أنس', 3, false));
      await _tap(t, 'package.type.individual');
      d.timeSlots.addAll(const [PackageTime(day: 0, start: '17:30'), PackageTime(day: 1, start: '10:00'), PackageTime(day: 2, start: '17:00')]);
      await _tap(t, 'package.time_mode.fixed');
      expect(t.widget<Text>(_key('package.slots.clash.0')).data, contains('ctr_time_busy'.tr));
      expect(t.widget<Text>(_key('package.slots.clash.1')).data, contains('ctr_time_closed'.tr));
      expect(_key('package.slots.clash.2'), findsNothing);
    });

    testWidgets('a group\'s day outside the hours is said on its row', (t) async {
      final d = PackageDraft()
        ..courseId = 6
        ..groupType = 'group'
        ..schedule = {'freq': 'weekly', 'weekdays': [0, 4], 'start_date': '2027-03-01', 'start_time': '19:00', 'end_time': '20:00'};
      applyPackageMode(d, _physics, 'in_person');
      await _pump(t, PackageWizardForm(draft: d, course: _physics, today: DateTime(2027, 2, 20), centers: PackageCenters(items: [_nour]), onSave: () {}));
      expect(t.widget<Text>(_key('recurrence.day_error.4')).data, 'ctr_time_closed'.tr);
      expect(_key('recurrence.day_error.0'), findsNothing);
    });

    testWidgets('«another address» is typed, never the centre\'s; a pending centre saves closed', (t) async {
      await _pump(t, _page(course: _physics));
      final d = _draftOf(t);
      await _tap(t, 'package.center.other');
      expect((d.centerId, d.location), (null, ''));
      expect(_key('package.location'), findsOneWidget);
      expect(d.toLinkedJson().containsKey('center_id'), isTrue);
      await _tap(t, 'package.center.2');
      expect((d.centerId, d.open), (2, false));
      expect(find.text('ctr_pending_note'.tr), findsOneWidget);
      await _tap(t, 'package.center.1');
      expect((d.centerId, d.open), (1, true));
    });

    testWidgets('switched off, or an older server: the typed address as before', (t) async {
      AppConfig.setDisableList(const [kTeachCentersFeature]);
      await _pump(t, _page(course: _physics));
      expect(find.byType(PackageCenterPick), findsNothing);
      expect(_draftOf(t).location, 'حي الملقا، شارع أنس');
      expect(_draftOf(t).toLinkedJson().containsKey('center_id'), isFalse);
      AppConfig.setDisableList(const []);
      await t.pumpWidget(const SizedBox());
      await _pump(t, _page(course: _physics, centers: _Centers(fail: const ApiException(statusCode: 404, message: 'x'))));
      expect(find.byType(PackageCenterPick), findsNothing);
      expect(_key('package.location'), findsOneWidget);
    });

    testWidgets('a refusal of the centre lands on its day, and leaves with the centre', (t) async {
      const refusal = ApiException(statusCode: 409, message: 'المركز مشغول', code: 'center_busy', body: {
        'detail': {'code': 'center_busy', 'message': 'المركز مشغول', 'taken': [{'day': 2, 'start': '18:00'}]},
      });
      expect(isPackageClash(refusal), isTrue);
      expect(packageClashText(packageClashesOf(refusal).single), contains('المركز مشغول'));
      final api = _Api()..refuse = refusal;
      await _pump(t, _page(api: api, course: _physics));
      final d = _draftOf(t)..schedule = {'freq': 'weekly', 'weekdays': [2], 'start_date': '2031-03-05', 'start_time': '18:00', 'end_time': '19:00'};
      d.startDate = DateTime(2031, 3, 5);
      await _tap(t, 'package.save');
      expect(api.sent!['center_id'], 1);
      expect(t.widget<Text>(_key('recurrence.day_error.2')).data, contains('المركز مشغول'));
      await _tap(t, 'package.center.other');
      expect(_key('recurrence.day_error.2'), findsNothing);
    });

    testWidgets('a centre not approved yet is refused on the centre', (t) async {
      final api = _Api()..refuse = const ApiException(statusCode: 409, message: 'بانتظار', code: 'center_pending', body: {'detail': {'code': 'center_pending', 'message': 'بانتظار'}});
      await _pump(t, _page(api: api, course: _physics));
      await _tap(t, 'package.save');
      expect(_key('package.error.center'), findsOneWidget);
    });
  });

  testWidgets('no overflow: the strip and the centre block', (t) async {
    const long = 'دورة اسمها طويل جداً في الرياضيات المتقدمة للمرحلة الثانوية';
    for (final n in [1, 12]) {
      await expectNoLayoutErrors(
          t,
          () => PackageCourseStrip(
                courses: [for (var i = 1; i <= n; i++) CourseBrief(id: i, nameAr: long, nameEn: 'An advanced mathematics course with a long name', subjectAr: long, gradeAr: long)],
                selectedId: 1,
                packageCounts: const {1: (3, 2)},
                onPick: (_) {},
                onNewCourse: () {},
              ));
    }
    await expectNoLayoutErrors(t, () => PackageCourseStrip(courses: const [], loading: true, onPick: (_) {}));
    final big = TeachCenter(id: 9, name: long, address: long, hours: _hours, status: 'pending', canEdit: true);
    for (final v in [null, big]) {
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: PackageCenterPick(
                    centers: PackageCenters(items: [big, _nour], error: 'x'), value: v, onPick: (_) {}, onCreate: () {}, onEdit: (_) {}, other: const Text('other'), error: long),
              ));
    }
  });
}
