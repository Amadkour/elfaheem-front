// Teacher home v2: the `shelf` block parsed, the bookcase's spines (students / sales at the foot, the Draft ribbon),
// the hero's two glass panels and the library cabinet at 320×640 and 1400×900, Arabic + English, textScaler 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/home_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/component/teacher_stats.dart';
import 'package:flutter_education_app/features/home/student/home_hero_panels.dart' show StudentHeroPanels;
import 'package:flutter_education_app/features/home/student/home_sections.dart' show StudentShelfAction, StudentShelfBook, StudentShelfCard, StudentShelfWall;
import 'package:flutter_education_app/features/home/teacher/home_screen.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_shelf.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_library_page.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart' show teacherShelfJson;
import 'layout_harness.dart';

const longAr = 'إدارة شؤون الطلاب والدراسات العليا والبحث العلمي بكلية الهندسة والتكنولوجيا';
const longEn = 'Office of Student Affairs, Graduate Studies and Scientific Research, Faculty of Engineering';

ScheduleSession session(int id, String start, String end, {bool ongoing = false}) => ScheduleSession(
      scheduleId: id,
      courseId: id,
      courseName: '$longAr $longEn',
      day: 'monday',
      dayLabel: 'monday',
      startTime: start,
      endTime: end,
      durationMinutes: 90,
      isToday: true,
      isOngoing: ongoing,
      scheduledDate: DateTime.now(),
      minutesUntilStart: ongoing ? null : 75,
      minutesUntilEnd: ongoing ? 40 : null,
      maxStudents: 120,
      dayLabelStr: 'monday',
    );

TeacherCourse course(int id) => TeacherCourse(
      id: id,
      imageUrl: '',
      totalHours: 0,
      type: 'live',
      progress: 0,
      expectedHours: 0,
      isPublished: true,
      studentsCount: 40,
      sessionsCount: 12,
      titleAr: longAr,
      titleEn: longEn,
    );

TodoList todo(int n) => TodoList.fromJson({
      'items': [
        for (var i = 0; i < n; i++)
          {'key': 'k$i', 'kind': 'grading', 'priority': i == 0 ? 'high' : 'normal', 'score': 10 - i, 'title_ar': longAr, 'title_en': longEn, 'why_ar': longAr, 'why_en': longEn, 'course_name': longEn},
      ],
      'counts': {'total': n + 4, 'high': 1},
    });

void main() {
  setUp(() {
    AppModeController.applyContext = (_) {};
    homeAttentionBadge = (_, child) => child;
    AppConfig.disableList = [];
  });

  test('shelf: parsed as §3; absent / not a map → null; totals default to the lists', () {
    final s = TeacherShelf.fromJson(teacherShelfJson())!;
    expect(s.courses.length, 6);
    expect(s.books.length, 4);
    expect(s.courses.where((x) => !x.published).length, 1);
    expect(s.courses.where((x) => x.isSubject).length, 1);
    expect(s.books[2].status, 'pending');
    expect(s.storeEnabled, isTrue);
    expect(TeacherShelf.fromJson(null), isNull);
    expect(TeacherShelf.fromJson(const {'courses': [{'id': 1, 'name_ar': 'أ'}]})!.coursesTotal, 1);
    final extra = TeacherHomeExtra.fromJson({'shelf': teacherShelfJson(books: 0)});
    expect(extra.shelf!.books, isEmpty);
    expect(extra.withLiveNow(const []).shelf, same(extra.shelf), reason: 'a live event keeps the shelf');
    expect(TeacherHomeExtra.fromJson(const {}).shelf, isNull);
  });

  test('spines: students / sales at the foot, Draft and In review ribbons', () {
    AppConfig.lang = 'en';
    final s = TeacherShelf.fromJson(teacherShelfJson())!;
    final courses = teacherShelfCourses(s, onOpen: (_) {});
    expect(courses.every((b) => b.course && b.foot != null), isTrue);
    expect(courses[0].footLabel, '420 students');
    expect(courses[5].ribbon, 'status_draft'.tr);
    expect(courses[3].subject, isTrue);
    expect(courses[0].ribbon, isNull);
    final books = teacherShelfBooks(s, onOpen: (_) {});
    expect(books.every((b) => !b.course), isTrue);
    expect(books[1].footLabel, '128 sales');
    expect(books[0].ribbon, isNull);
    expect(books[2].ribbon, isNotNull);
    // the tag rule: status at the head (ribbon), type at the foot
    expect(courses.every((b) => b.kindAtFoot && b.kindLabel != null), isTrue);
    expect(books.every((b) => b.kindAtFoot && b.kindLabel != null), isTrue);
    final typed = TeacherShelf.fromJson({
      ...teacherShelfJson(courses: 2, books: 0),
      'courses': [
        {'id': 1, 'name_ar': 'أ', 'name_en': 'A', 'type': 'live', 'image_url': 'https://x/y.png'},
        {'id': 2, 'name_ar': 'ب', 'name_en': 'B', 'type': 'recorded'},
      ],
    })!;
    final tc = teacherShelfCourses(typed, onOpen: (_) {});
    expect(tc[0].kindLabel, isNot(tc[1].kindLabel));
    expect(tc[0].imageUrl, 'https://x/y.png');
    expect(tc[1].imageUrl, isNull);
  });

  testWidgets('bookcase: layout; the knob opens the cabinet; no store link with the store off', (tester) async {
    final shelf = TeacherShelf.fromJson(teacherShelfJson(courses: 8, books: 5))!;
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: TeacherShelfSection(shelf: shelf, onOpenCourse: (_) {}, onNewCourse: () {}, onNewBook: () {})),
    );
    // long names everywhere
    final long = TeacherShelf.fromJson({
      ...teacherShelfJson(),
      'courses': [for (var i = 0; i < 12; i++) {'id': i, 'name_ar': longAr, 'name_en': longEn, 'is_published': i.isEven, 'students': 1234567}],
    })!;
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: TeacherShelfSection(shelf: long, onOpenCourse: (_) {}, onNewCourse: () {})));
    final off = TeacherShelf.fromJson(teacherShelfJson(storeEnabled: false))!;
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: TeacherShelfSection(shelf: off, onOpenCourse: (_) {}, onNewBook: () {}))));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('home.library.add_book')), findsNothing);
    expect(find.byKey(const ValueKey('home.library.game')), findsNothing, reason: 'the teacher shelf has no game');
    await tester.tap(find.byKey(const ValueKey('home.library.all')));
    await tester.pumpAndSettle();
    expect(find.byType(TeacherLibraryView), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final lying in [false, true]) {
    testWidgets('X12: both add places are labelled and a book\'s size (${lying ? 'lying' : 'upright'}), no store link', (tester) async {
      final shelf = TeacherShelf.fromJson(teacherShelfJson(courses: 3, books: 3))!;
      for (final w in [390.0, 1360.0]) {
        tester.view.physicalSize = Size(w, 900);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(layoutHost(SingleChildScrollView(
          child: StudentShelfCard(
            large: true,
            horizontal: lying,
            courses: teacherShelfCourses(shelf, onOpen: (_) {}),
            books: teacherShelfBooks(shelf, onOpen: (_) {}),
            onAdd: () {},
            onAddBook: () {},
          ),
        )));
        await tester.pump(const Duration(milliseconds: 300));
        final course = tester.getSize(find.byKey(const ValueKey('home.library.add')));
        final book = tester.getSize(find.byKey(const ValueKey('home.library.add_book')));
        expect(book, course, reason: 'the two add places match at $w');
        expect(find.text('th_c1_add_book'.tr), findsOneWidget);
        expect(find.byIcon(Icons.storefront_rounded), findsNothing);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('library page: layout, with the store link (no All my courses: My courses is the library)', (tester) async {
    final s = TeacherShelf.fromJson(teacherShelfJson(courses: 8, books: 5))!;
    await expectNoLayoutErrors(
      tester,
      () => TeacherLibraryView(
        courses: teacherShelfCourses(s, onOpen: (_) {}),
        books: teacherShelfBooks(s, onOpen: (_) {}),
        coursesTotal: 120,
        booksTotal: 45,
        onNewCourse: () {},
        onNewBook: () {},
      ),
    );
  });

  testWidgets('the knob opens My courses (the library) when the tab is on, never a second list', (tester) async {
    final s = TeacherShelf.fromJson(teacherShelfJson())!;
    var opened = 0;
    await tester.pumpWidget(layoutHost(SingleChildScrollView(
      child: TeacherShelfSection(shelf: s, onOpenCourse: (_) {}, onAllCourses: () => opened++),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('home.library.all')));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.byType(TeacherLibraryView), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('My courses library: covers with a menu, long names, every size', (tester) async {
    var picked = '';
    List<StudentShelfBook> books() => [
          for (var i = 0; i < 9; i++)
            StudentShelfBook(
              title: i.isEven ? longAr : longEn,
              course: true,
              foot: '1.2M',
              footIcon: Icons.people_alt_rounded,
              ribbon: i % 3 == 0 ? 'status_draft'.tr : null,
              kindAtFoot: true,
              kindLabel: 'cd_kind_live'.tr,
              onOpen: () {},
              actions: [
                StudentShelfAction(icon: Icons.edit_outlined, label: 'edit', onSelected: () => picked = 'edit'),
                StudentShelfAction(icon: Icons.delete_outline_rounded, label: longEn, danger: true, onSelected: () => picked = 'delete'),
              ],
            ),
        ];
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: StudentShelfWall(grand: true, books: books())));
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: StudentShelfWall(grand: true, books: books()))));
    await tester.pump();
    expect(find.byKey(const ValueKey('home.shelf.menu')), findsNWidgets(9));
    await tester.tap(find.byKey(const ValueKey('home.shelf.menu')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('edit').last);
    await tester.pumpAndSettle();
    expect(picked, 'edit');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('library page: 30 + 30 with long names and totals', (tester) async {
    final j = teacherShelfJson(courses: 30, books: 30);
    for (final m in j['courses'] as List) {
      (m as Map)['name_ar'] = longAr;
      m['name_en'] = longEn;
    }
    final s = TeacherShelf.fromJson(j)!;
    await expectNoLayoutErrors(
      tester,
      () => TeacherLibraryView(
        courses: teacherShelfCourses(s, onOpen: (_) {}),
        books: teacherShelfBooks(s, onOpen: (_) {}),
        coursesTotal: 120,
        booksTotal: 45,
        onNewCourse: () {},
        onNewBook: () {},
      ),
    );
  });

  testWidgets('hero panels: to-do rows, pending counts, caught up, today with Enter the room', (tester) async {
    Widget panels({TodoList? list, List<TeacherNeed> needs = const [], List<TeacherTodaySlot> slots = const []}) => SingleChildScrollView(
          child: StudentHeroPanels(
            needs: TeacherNeedsPanel(todo: list, needs: needs, onSeeAll: () {}, caughtUpLine: longEn),
            today: TeacherTodayPanel(slots: slots, freeLine: '$longAr $longEn', onSchedule: () {}),
          ),
        );
    final slots = [
      TeacherTodaySlot(time: '08:00', title: '$longAr $longEn', sub: longEn),
      TeacherTodaySlot(time: '10:00', title: longAr, live: true, onEnter: () {}, onGuestLink: () {}),
    ];
    await expectNoLayoutErrors(tester, () => panels(list: todo(5), slots: slots));
    await expectNoLayoutErrors(
      tester,
      () => panels(needs: [
        TeacherNeed(icon: Icons.grading_rounded, label: '$longAr $longEn', count: 1200),
        TeacherNeed(icon: Icons.how_to_reg_outlined, label: longEn, count: 3),
      ]),
    );
    await expectNoLayoutErrors(tester, () => panels());
    await tester.pumpWidget(layoutHost(panels(list: todo(5), slots: slots)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('teacher_home.enter_room')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home body: the bookcase replaces the course tiles; off → the tiles come back; a first visit keeps the steps',
      (tester) async {
    final extra = TeacherHomeExtra.fromJson({'shelf': teacherShelfJson(), 'todo': todo(3).toJsonForTest()});
    Widget body(TeacherHomeExtra? x, {List<TeacherCourse> courses = const [], Map<String, int> pending = const {'grading': 3}}) => SingleChildScrollView(
          child: TeacherHomeBody(
            loading: false,
            stats: const TeacherStats(totalStudents: 1840, totalCourses: 6, overallRating: 4.8),
            schedule: [session(1, '08:00', '09:30'), session(2, '10:00', '11:00', ongoing: true)],
            pending: pending,
            courses: courses,
            extra: x,
            onTab: (_) {},
            onOpenCourse: (_) {},
            onOpenCourseId: (_) {},
            onNewCourse: () {},
            onNewBook: () {},
            showFeeds: false,
          ),
        );
    await expectNoLayoutErrors(tester, () => body(extra, courses: [course(1), course(2)]));
    await tester.pumpWidget(layoutHost(body(extra, courses: [course(1)])));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(StudentShelfCard), findsOneWidget);
    expect(find.byKey(const ValueKey('teacher_home_courses_row')), findsNothing);
    // round 2 (D-2320): the hero's two chips stand in for the panels
    expect(find.byKey(const ValueKey('teacher_home.peek.needs')), findsOneWidget);
    // teacher UI round 2 (H1): the day's count is the hero's «مواعيد اليوم» figure, so the peek bar has no Today chip
    expect(find.byKey(const ValueKey('teacher_home.peek.today')), findsNothing);
    // switched off: the course tiles
    AppConfig.disableList = [kTeacherLibraryFeatureKey];
    await tester.pumpWidget(layoutHost(body(extra, courses: [course(1)])));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(StudentShelfCard), findsNothing);
    expect(find.byKey(const ValueKey('teacher_home_courses_row')), findsOneWidget);
    AppConfig.disableList = [];
    // an older server (no shelf) and a first visit: the steps, then the first-course card
    await tester.pumpWidget(layoutHost(body(TeacherHomeExtra.fromJson(const {}), pending: const {})));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('home.queue')), findsOneWidget);
    expect(find.byType(StudentShelfCard), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}

extension on TodoList {
  /// Back to the payload shape (the body parses `todo` from the /me/home block).
  Map<String, dynamic> toJsonForTest() => {
        'items': [
          for (final x in items)
            {'key': x.key, 'kind': x.kind, 'priority': x.priority, 'score': x.score, 'title_ar': x.titleAr, 'title_en': x.titleEn, 'why_ar': x.whyAr, 'why_en': x.whyEn},
        ],
        'counts': {'total': totalCount, 'high': highCount},
      };
}
