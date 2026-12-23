// The library parts of the student's "My courses" (my_library_parts.dart) at 320×640 and 1400×900, ar / en,
// textScaler 1.3, with long names: the continue card, the row over the bookcase and the "Add to your library" sheet
// (loading · courses · empty · off · failed). Plus what the parts decide: the count in words, a course as a cover,
// and who gets the recommendations sheet.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_library_parts.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'مقدمة شاملة جداً في الذكاء الاصطناعي وتعلم الآلة للمبتدئين والمحترفين A complete introduction to AI';

CourseModel _course({String? ar, int progress = 42}) => CourseModel.fromJson({
      'id': 7, 'name_ar': ar ?? _long, 'name_en': ar ?? _long, 'image_url': '', 'type': 'recorded',
      'is_published': true, 'is_enrolled': true, 'progress': progress, 'sessions_count': 24,
      'teacher': {'id': 9, 'name': 'Dr. Mona Adel', 'created_at': '2025-01-01T00:00:00Z'}, 'fees': 0, 'currency': 'EGP',
    });

RecItem _rec(int id, {String? name}) => RecItem(
      course: RmCourse(id: id, nameAr: name ?? '$_long $id', nameEn: name ?? '$_long $id', teacherName: 'منى عبد الرحمن', finalPrice: 1499.5),
      reason: 'matches_interest',
      reasonAr: 'لأنك مهتم بمجال الذكاء الاصطناعي وتعلم الآلة وعلوم البيانات',
      reasonEn: 'Because you are interested in artificial intelligence, machine learning and data science',
    );

Widget _pad(Widget child) => SingleChildScrollView(padding: const EdgeInsets.all(16), child: child);

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  testWidgets('the continue card fits', (t) async {
    await expectNoLayoutErrors(t, () => _pad(MyCoursesContinueCard(course: _course(), onContinue: () {}, onTap: () {})));
    await expectNoLayoutErrors(t, () => _pad(MyCoursesContinueCard(course: _course(ar: 'الفيزياء', progress: 0))));
  });

  testWidgets('the row over the bookcase fits', (t) async {
    await expectNoLayoutErrors(
        t, () => _pad(MyLibraryHead(count: 128, saved: 12, onToggleView: () {}, onAdd: () {})));
    await expectNoLayoutErrors(
        t, () => _pad(MyLibraryHead(count: 1, shelves: false, onToggleView: () {}, onAdd: () {}, addLabel: _long)));
    await expectNoLayoutErrors(t, () => _pad(const MyLibraryHead(count: 0)));
  });

  testWidgets('the add sheet fits in every state', (t) async {
    Widget sheet(RecPage? page, {bool failed = false, bool saved = false}) => LibraryAddSheetView(
          page: page,
          failed: failed,
          isSaved: (id) => saved || id.isEven,
          onToggle: (_) {},
          onOpen: (_) {},
          onRetry: () {},
          onInterests: () {},
          onBrowse: () {},
        );
    await expectNoLayoutErrors(t, () => sheet(null));
    await expectNoLayoutErrors(t, () => sheet(RecPage(items: [for (var i = 1; i <= 6; i++) _rec(i)], total: 6)));
    await expectNoLayoutErrors(t, () => sheet(const RecPage()));
    await expectNoLayoutErrors(t, () => sheet(const RecPage(hidden: true)));
    await expectNoLayoutErrors(t, () => sheet(null, failed: true));
  });

  testWidgets('a row adds and opens', (t) async {
    AppConfig.lang = 'en';
    addTearDown(() => AppConfig.lang = 'ar');
    var toggled = 0, opened = 0;
    await t.pumpWidget(layoutHost(
        _pad(LibraryAddRow(item: _rec(3, name: 'Physics 1'), saved: false, onToggle: () => toggled++, onOpen: () => opened++)),
        scale: 1));
    await t.tap(find.byKey(const ValueKey('library.add.off')));
    await t.tap(find.text('Physics 1').last);
    expect((toggled, opened), (1, 1));
    await t.pumpWidget(layoutHost(
        _pad(LibraryAddRow(item: _rec(3, name: 'Physics 1'), saved: true, onToggle: () {}, onOpen: () {})),
        scale: 1));
    expect(find.byKey(const ValueKey('library.add.on')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  test('the count in words, the cover, and who gets the sheet', () {
    AppConfig.lang = 'en';
    addTearDown(() => AppConfig.lang = 'ar');
    expect(myLibraryCount(1), '1 course');
    expect(myLibraryCount(6), '6 courses');
    final book = myCourseBook(_course(ar: 'Physics', progress: 64), onOpen: () {}, orgName: 'Faculty of Engineering');
    expect((book.title, book.percent, book.course, book.kindLabel), ('Physics', 64, true, 'Faculty of Engineering'));
    expect(myCourseBook(_course(), onOpen: () {}).kindLabel, isNull);

    AppModeController.instance.debugSet(const {}, mode: AppMode.individual);
    expect(libraryAddAllowed('student'), isTrue);
    expect(libraryAddAllowed('teacher'), isFalse);
    expect(libraryAddAllowed('org-admin'), isFalse);
  });
}
