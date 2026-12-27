// VISUAL review renders of the package form after plan W32 (the course strip, the box that names the course, the centre),
// Arabic at 390 and 1366 px, into test/visual/goldens/w32_form_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/w32_package_form_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/package_center_pick.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll(String.fromCharCode(92), '/');
  final sdk = '${root != null && root.isNotEmpty ? root : exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

const _courses = [
  CourseBrief(id: 1, nameAr: 'رياضيات ثالث متوسط', subjectAr: 'رياضيات', gradeAr: 'ثالث متوسط', modes: ['live', 'in_person'], places: ['center', 'home']),
  CourseBrief(id: 2, nameAr: 'فيزياء ثاني ثانوي: الحركة والقوى', subjectAr: 'فيزياء', gradeAr: 'ثاني ثانوي', modes: ['live']),
  CourseBrief(id: 3, nameAr: 'كيمياء', subjectAr: 'كيمياء', gradeAr: 'ثالث ثانوي', modes: ['live']),
  CourseBrief(id: 4, nameAr: 'تأسيس اللغة الإنجليزية', subjectAr: 'إنجليزي', gradeAr: 'سادس ابتدائي', modes: ['live']),
  CourseBrief(id: 5, nameAr: 'قدرات كمي', subjectAr: 'قدرات', modes: ['live']),
];
final _hours = [
  for (final d in [5, 6, 0, 1, 2, 3]) CenterHours(day: d, open: '16:00', close: '22:00'),
  const CenterHours(day: 4, open: '14:00', close: '20:00'),
];
final _nour = TeachCenter(id: 1, name: 'مركز النور التعليمي', address: 'شارع أنس بن مالك، مبنى 12', area: 'حي الملقا، الرياض', hours: _hours, isDefault: true, canEdit: true);
const _waiting = TeachCenter(id: 2, name: 'مركز التميز', address: 'حي الياسمين', status: 'pending');

PackageDraft _draft(String type, {String mode = 'in_person'}) {
  final d = PackageDraft()
    ..courseId = 1
    ..groupType = type;
  applyPackageMode(d, _courses.first, mode);
  if (mode == 'in_person') d.place = 'center';
  if (type == 'group') {
    d.schedule = {'freq': 'weekly', 'weekdays': [6, 1, 4], 'start_date': '2031-03-02', 'start_time': '17:00', 'end_time': '18:00', 'count': 8};
  } else {
    d
      ..timeMode = 'fixed'
      ..timeSlots.addAll(const [PackageTime(day: 6, start: '17:00'), PackageTime(day: 1, start: '10:00')]);
  }
  return d;
}

final _centers = PackageCenters(
    items: [_nour, _waiting], availability: {1: CenterAvailability(hours: _hours, busy: const [CenterBusy(day: 6, start: '17:30', end: '18:30')])}, onCreate: _none, onEdit: _noEdit);
Future<TeachCenter?> _none() async => null;
Future<TeachCenter?> _noEdit(TeachCenter _) async => null;

final _shot = GlobalKey();

void main() {
  setUpAll(() async {
    await _loadFonts();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  tearDown(() => AppConfig.lang = 'en');

  final scenes = <String, (double, PackageWizardForm Function())>{
    'pick': (720, () => PackageWizardForm(draft: PackageDraft(), courses: _courses, packageCounts: const {1: (3, 2), 2: (1, 1), 3: (0, 0)}, onNewCourse: () {}, onSave: () {})),
    'loading': (620, () => PackageWizardForm(draft: PackageDraft(), coursesLoading: true, onSave: () {})),
    for (final type in ['group', 'individual'])
      type: (
        2600,
        () => PackageWizardForm(
            draft: _draft(type),
            course: _courses.first,
            courses: _courses,
            packageCounts: const {1: (3, 2), 2: (1, 1), 3: (0, 0)},
            onNewCourse: () {},
            centers: _centers,
            onSave: () {})
      ),
    'pending': (
      1500,
      () => PackageWizardForm(
          draft: _draft('group')
            ..centerId = 2
            ..center = _waiting,
          course: _courses.first,
          centers: _centers,
          onSave: () {})
    ),
  };
  for (final MapEntry(key: name, value: (h, build)) in scenes.entries) {
    for (final w in [390.0, 1366.0]) {
      testWidgets('$name ${w.toInt()}', (tester) async {
        AppConfig.lang = 'ar';
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(w, h);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(layoutHost(RepaintBoundary(key: _shot, child: T2Scope(child: BasePage(child: build()))), scale: 1, scaffold: false));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/w32_form_${name}_${w.toInt()}.png'));
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
