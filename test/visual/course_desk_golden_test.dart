// VISUAL review renders of the teacher's course desk (C7, COURSE_PROFILE_PLAN §1): the whole TeacherSessionsScreen
// over the T1 demo data at 390x844 and 1360x900, Arabic, light: the Home tab, Students (attendance) and About, into
// test/visual/goldens/course_desk_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/course_desk_golden_test.dart --update-goldens [--plain-name about]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/redesign/t1_course_fakes.dart';
import '../support/redesign/t2_fakes.dart';
import 'redesign/kit_golden_harness.dart';

void main() {
  late StorageService storage;
  setUp(() async {
    storage = await kitGoldenSetUp();
    // the course desk's new strings while they still sit in the sidecars
    final dir = Directory('D:/platform/_cd_strings');
    if (dir.existsSync()) {
      for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
        translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
      }
    }
  });

  Future<void> render(WidgetTester tester, String name, {String? tab}) async {
    await t2SetUp(t1Api());
    await kitRender(
      tester,
      'course_desk_$name',
      () => ChangeNotifierProvider(
        create: (_) => TeacherCourseScreenProvider(initialCourse: t1Course()),
        child: TeacherSessionsScreen(initialTab: tab),
      ),
      storage: storage,
      langs: const ['ar'],
      modes: const [false],
      scaffold: false,
    );
  }

  testWidgets('course desk home', (t) => render(t, 'home'));
  testWidgets('course desk attendance', (t) => render(t, 'attendance', tab: 'class'));
  testWidgets('course desk about', (t) => render(t, 'about', tab: 'about'));
}
