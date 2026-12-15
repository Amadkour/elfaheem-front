// D-290 phase 5: the admin courses list and the course detail over a FakeApi serving the real payloads.
//
//   layout     the list, a course's panel, a course drilled from a student and the Manage sheet at 320 x 640 and
//              1400 x 900, ar / en, text 1.3: no overflow, no exception
//   table      rows draw real content, a row opens the LOADED detail, sort both ways, numbered pages and page size, an
//              export reads every page, a panel leaves the wide columns out, phone cards
//   actions    publish / complete / edit / manage / trash reach the server and refresh the panel
//   links      the teacher cell opens its panel; deep link
//   detail     on wide screens the panel is the course's own detail (reference AdmCourses 022 – 024: the head with Edit
//              and Publish, then Overview · Students · Management): the insight, trend and reasons in Overview, the
//              state counts in Students; a course opened from a student shows that student's history; Back returns to
//              the students tab with its filter and scroll, without asking again
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/app_charts.dart';
import 'package:flutter_education_app/design/app_data_table.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart'
    show mdCourseInsight, mdReasonLabel, mdStateLabel, mdTrendChange;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' as specs show mdStudents;
import 'package:flutter_education_app/design/master_detail/entity_timeline.dart' show EntityTimelineTile;
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/features/admin/adm_table.dart' show AdmTable;
import 'package:flutter_education_app/features/admin/admin_models.dart' show AdminCourse;
import 'package:flutter_education_app/features/admin/admin_courses_page.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart';
import 'package:flutter_education_app/features/admin/admin_table_export.dart' show fetchAllRows;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';
import '../a11y_guidelines_test.dart' show expectA11y;
import '../admin_ds/people_support.dart';
import '../layout_harness.dart';
import 'courses_support.dart';
import 'master_detail_layout_test.dart' show frames;
import 'md_support.dart';

Widget _page() => const AdminCoursesPage(embedded: true);

Finder _inPanel(Finder f) => find.descendant(of: find.byType(EntityPanel), matching: f);

/// The detail's own vertical scroll (the breadcrumbs scroll sideways).
Finder _panelScroll() => _inPanel(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)).first;

/// Opens one of the panel's tabs (Overview · Students · Management) by its label.
Future<void> _tab(WidgetTester tester, String key) async {
  await tester.tap(_inPanel(find.text(key.tr)).first);
  await frames(tester, 6);
}

/// The Students tab's short list opens into the searchable one with the state chips.
Future<void> _fullStudents(WidgetTester tester) async {
  final full = _inPanel(find.byKey(const ValueKey('course_students_full')));
  await tester.ensureVisible(full);
  await frames(tester, 2);
  await tester.tap(full);
  await frames(tester, 6);
}

Future<void> _pump(WidgetTester tester, Widget app, {Size size = const Size(1700, 1000)}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(app);
  await frames(tester, 8);
}

void main() {
  late FakeApi api;
  late List<Object?> writes;

  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });

  setUp(() {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    debugClearAppTableLayouts();
    EntitiesApi.instance.invalidate();
    writes = [];
    api = FakeApi({
      ...entityRoutes(),
      ...courseRoutes(),
      'PUT /api/v1/admin/courses/*': (o) {
        writes.add(o.data);
        return {'ok': true};
      },
      'DELETE /api/v1/admin/courses/*': (o) {
        writes.add('delete ${o.uri.path} ${o.uri.queryParameters['force']}');
        return {'ok': true};
      },
    }, latency: const Duration(milliseconds: 10));
  });

  tearDown(() => api.uninstall());

  Future<Widget Function(Widget)> signIn() async {
    final auth = await peopleSetUp(api);
    loadP5Keys();
    return (w) => peopleProviders(auth, w);
  }

  group('layout (320 x 640 · 1400 x 900 · ar / en · text 1.3)', () {
    testWidgets('the list, its empty and error states', (tester) async {
      final wrap = await signIn();
      await expectNoLayoutErrors(tester, () => wrap(_page()), frames: 8);
      api.uninstall();
      api = FakeApi(courseRoutes(total: 0), latency: const Duration(milliseconds: 10))..install();
      await expectNoLayoutErrors(tester, () => wrap(_page()), frames: 6);
      api.uninstall();
      api = FakeApi({'GET /api/v1/admin/courses': (_) => const FakeResponse(500, {'detail': 'boom'})},
          latency: const Duration(milliseconds: 10))
        ..install();
      await expectNoLayoutErrors(tester, () => wrap(_page()), frames: 6);
    });

    testWidgets('a course panel, opened on arrival', (tester) async {
      final wrap = await signIn();
      await expectNoLayoutErrors(tester, () {
        EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:40');
        return wrap(_page());
      }, frames: 10);
    });

    testWidgets('a course drilled from a student: the student history block', (tester) async {
      await signIn();
      await expectNoLayoutErrors(tester, () {
        final c = EntityPanelController(rowKind: EntityKind.student)
          ..open(const EntityRef(EntityKind.student, 100, label: 'سارة أحمد'))
          ..push(const EntityRef(EntityKind.course, 40));
        return MasterDetailScaffold(controller: c, list: const SizedBox.expand());
      }, frames: 8);
    });

    testWidgets('the Manage sheet (a phone) and the panel\'s Management tab (wide)', (tester) async {
      final wrap = await signIn();
      await expectNoLayoutErrors(tester, () {
        EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:41');
        return wrap(_page());
      }, frames: 10, act: (tester) async {
        final manage = find.byKey(const ValueKey('md.course.manage'));
        // the phone's sheet keeps the standard detail and its Manage action; a wide panel is the course's own detail
        final target = manage.evaluate().isNotEmpty ? manage : _inPanel(find.text('a2j_cd_manage'.tr)).first;
        await tester.ensureVisible(target);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(target, warnIfMissed: false);
      });
    });
  });

  group('the table', () {
    testWidgets('rows hold real content; a row opens the panel with its LOADED detail', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      expect(find.text('Python Programming Basics'), findsWidgets);
      expect(find.text(mdTeachers[1]), findsWidgets, reason: 'the teacher column');
      expect(find.text(specs.mdStudents(148)), findsWidgets, reason: 'the students column (A2x-h: the count with its noun)');
      expect(find.text('EGP 900'), findsWidgets);
      expect(find.textContaining('3 pending payments'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is Tooltip && (w.message ?? '').contains('120,000.50')), findsOneWidget, reason: 'the income of every course');

      await tester.tap(find.text('Python Programming Basics').first);
      await frames(tester, 10);
      expect(find.byKey(const ValueKey('md.inline')), findsOneWidget);
      // the course's own detail: its head with Edit and Publish
      expect(_inPanel(find.byKey(const ValueKey('course_manage_edit'))), findsOneWidget);
      expect(_inPanel(find.byKey(const ValueKey('course_manage_publish'))), findsOneWidget);
      // not a skeleton: the server's figures, the insight, the trend bars (Overview) and the students themselves
      expect(_inPanel(find.byKey(const ValueKey('md.course.insight'))), findsOneWidget);
      expect(_inPanel(find.textContaining('31 of 148')), findsOneWidget);
      expect(_inPanel(find.byType(AppBarChart)), findsOneWidget);
      expect(_inPanel(find.text(mdReasonLabel('time'))), findsOneWidget);
      await _tab(tester, 'a2j_cd_students');
      expect(_inPanel(find.text('Omar Khaled')), findsWidgets);
      expect(api.calls.map((c) => c.path), contains('/api/v1/entities/courses/40/students'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a column sorts both ways on the server, largest first', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      await tester.tap(find.text('md_stat_students'.tr).first);
      await frames(tester, 3);
      expect(api.calls.last.query['sort'], 'students_desc');
      await tester.tap(find.text('md_stat_students'.tr).first);
      await frames(tester, 3);
      expect(api.calls.last.query['sort'], 'students_asc');
      await tester.tap(find.text('admin_price'.tr).first);
      await frames(tester, 3);
      expect(api.calls.last.query['sort'], 'price_asc');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('numbered pages replace the rows; a page size starts over; the total shows', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      expect(find.textContaining('of 45'), findsOneWidget);
      await tester.ensureVisible(find.bySemanticsLabel('ad6_next'.tr));
      await frames(tester, 2);
      await tester.tap(find.bySemanticsLabel('ad6_next'.tr));
      await frames(tester, 4);
      expect(api.calls.last.query['page'], '2');
      expect(find.textContaining('21–40'), findsOneWidget);
      final p = _provider(tester);
      expect(p.rows.length, 20, reason: 'replaced, not appended');
      p.setPageSize(50);
      await frames(tester, 4);
      expect(api.calls.last.query['size'], '50');
      expect(api.calls.last.query['page'], '1');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an action on page 2 stays on page 2; a page emptied by a delete falls back', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      final p = _provider(tester);
      p.goToPage(2);
      await frames(tester, 3);
      p.update(60, {'is_published': false});
      await frames(tester, 3);
      expect(p.page, 2);
      expect(writes, [
        {'is_published': false}
      ]);

      api.routes['GET /api/v1/admin/courses'] = (o) => coursesList(o, total: 20); // the 21st row is gone
      p.reloadPage();
      await frames(tester, 3);
      expect(p.page, 1);
      expect(p.rows.length, 20);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an export of a numbered table fetches every page, even from the last one', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      final p = _provider(tester);
      p.goToPage(3);
      await frames(tester, 3);
      expect(p.hasMore, isFalse);
      expect(p.allLoaded, isFalse, reason: 'page 3 of 3 is not every row');
      final rows = await tester.runAsync(() => fetchAllRows(p));
      expect(rows!.length, 45);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a side panel leaves the wide columns out, closing it brings them back', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)), size: const Size(1500, 900));
      expect(find.text('admin_teacher'.tr), findsOneWidget);
      await tester.tap(find.text('Python Programming Basics').first);
      await frames(tester, 8);
      expect(find.text('admin_teacher'.tr), findsNothing);
      await tester.tap(find.byKey(const ValueKey('md.close')));
      await frames(tester, 8);
      expect(find.text('admin_teacher'.tr), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a phone card shows the same facts; a tap opens the sheet', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)), size: const Size(390, 844));
      expect(find.text('Python Programming Basics'), findsWidgets);
      expect(find.text('148 students'), findsWidgets);
      await tester.tap(find.text('Python Programming Basics').first);
      await frames(tester, 10);
      expect(find.byKey(const ValueKey('md.phone_page')), findsOneWidget);
      expect(_inPanel(find.byKey(const ValueKey('md.course.insight'))), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a trashed course reads as archived and offers no publish', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)), size: const Size(1700, 1300));
      expect(find.text('md_status_archived'.tr), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('actions', () {
    testWidgets('publish and complete go to the server, and the panel reads the course again', (tester) async {
      final wrap = await signIn();
      EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:40');
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      final before = api.calls.where((c) => c.path == '/api/v1/entities/courses/40').length;
      final beforeAdmin = api.calls.where((c) => c.path == '/api/v1/admin/courses/40').length;
      await tester.tap(_inPanel(find.byKey(const ValueKey('course_manage_publish'))));
      await frames(tester, 6);
      expect(writes.single, {'is_published': false});
      expect(api.calls.where((c) => c.path == '/api/v1/entities/courses/40').length, greaterThan(before));
      expect(api.calls.where((c) => c.path == '/api/v1/admin/courses/40').length, greaterThan(beforeAdmin),
          reason: 'the panel\'s own detail reads the course again');
      // the course's state lives in the Management tab
      await _tab(tester, 'a2j_cd_manage');
      final complete = _inPanel(find.byKey(const ValueKey('course_manage_state')));
      await tester.scrollUntilVisible(complete, 200, scrollable: _panelScroll());
      await frames(tester, 2);
      await tester.tap(complete);
      await frames(tester, 6);
      expect(writes.last, {'status': 'completed'});
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Manage holds the forms and every old control; Edit opens the course form', (tester) async {
      final wrap = await signIn();
      EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:40');
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      // the panel IS the Manage content now (reference AdmCourses 022 – 024): Overview, then Management
      for (final key in ['a2j_cd_perf', 'a2j_cd_plans', 'admin_recent_payments']) {
        await tester.scrollUntilVisible(_inPanel(find.text(key.tr)), 200, scrollable: _panelScroll());
        expect(_inPanel(find.text(key.tr)), findsOneWidget, reason: key);
      }
      await _tab(tester, 'a2j_cd_manage');
      for (final key in ['a2j_cd_code', 'a2j_cd_methods', 'ad6_course_done']) {
        // the Management tab holds horizontal rows (code digits, method chips): the last Scrollable is not the sheet's
        await tester.scrollUntilVisible(_inPanel(find.text(key.tr)), 200, scrollable: _panelScroll());
        await frames(tester, 2);
        expect(find.text(key.tr), findsOneWidget, reason: key);
      }
      // the sheet's head holds Edit (A2x/j); it may sit above the scrolled Management tab
      await tester.ensureVisible(find.byKey(const ValueKey('course_manage_edit')));
      await frames(tester, 2);
      await tester.tap(find.byKey(const ValueKey('course_manage_edit')));
      await frames(tester, 12);
      expect(find.text('a2h2_edit_course'.tr), findsOneWidget); // A2x-h: the course drawer's title
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Move to trash asks first, then closes the panel of that course', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      await tester.tap(find.text('Python Programming Basics').first);
      await frames(tester, 8);
      await _tab(tester, 'a2j_cd_manage');
      final trash = _inPanel(find.byIcon(Icons.delete_outline_rounded));
      await tester.scrollUntilVisible(trash, 200, scrollable: _panelScroll());
      await frames(tester, 2);
      await tester.tap(trash);
      await frames(tester, 4);
      await tester.tap(find.text('course_move_to_trash'.tr).last); // the confirmation
      await frames(tester, 8);
      expect('${writes.single}', endsWith('/admin/courses/40 true'), reason: 'to the trash, with force');
      expect(find.byType(EntityPanel), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('links', () {
    testWidgets('a teacher cell opens its own panel; the row stays unselected', (tester) async {
      final wrap = await signIn();
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      await tester.tap(find.text(mdTeachers[1]).first);
      await frames(tester, 8);
      expect(api.calls.map((c) => c.path), contains('/api/v1/entities/teachers/21'));
      expect(find.byKey(const ValueKey('md.course.manage')), findsNothing, reason: 'course actions on courses only');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('`?open=course:42` opens that panel and selects its row', (tester) async {
      final wrap = await signIn();
      EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:42');
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)));
      expect(find.byKey(const ValueKey('md.inline')), findsOneWidget);
      expect(tester.widget<AdmTable<AdminCourse>>(find.byType(AdmTable<AdminCourse>)).selected?.call(_provider(tester).courses.firstWhere((c) => c.id == 42)), isTrue);
      expect(_inPanel(find.byKey(const ValueKey('md.course.insight'))), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('course detail', () {
    testWidgets('the state chips count the students; an empty state has no chip', (tester) async {
      final wrap = await signIn();
      EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:40');
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)), size: const Size(1700, 2400));
      await _tab(tester, 'a2j_cd_students');
      await _fullStudents(tester);
      expect(_inPanel(find.text('${mdStateLabel('completed')} · 31')), findsOneWidget);
      expect(_inPanel(find.text('${mdStateLabel('withdrawn')} · 14')), findsOneWidget);
      expect(_inPanel(find.textContaining('${mdStateLabel('pending')} ·')), findsNothing, reason: '0 pending');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('opened from a student: that student\'s history, one tap from folding, and the row marked', (tester) async {
      await signIn();
      final c = EntityPanelController(rowKind: EntityKind.student)
        ..open(const EntityRef(EntityKind.student, 100, label: 'سارة أحمد'))
        ..push(const EntityRef(EntityKind.course, 40));
      await _pump(tester, layoutHost(MasterDetailScaffold(controller: c, list: const SizedBox.expand()), scale: 1),
          size: const Size(1300, 1800));
      // the student-in-course block (phase 4's StudentInCourseBlock) with the history open
      expect(_inPanel(find.byKey(const ValueKey('md.context.100'))), findsOneWidget);
      expect(_inPanel(find.byType(EntityTimelineTile)), findsWidgets, reason: 'the events themselves, not a skeleton');
      expect(api.calls.map((x) => x.path), contains('/api/v1/entities/students/100/courses/40/timeline'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a student opened from the course, then Back: the filter, the rows and the scroll are as they were',
        (tester) async {
      final wrap = await signIn();
      EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:40');
      await _pump(tester, wrap(layoutHost(_page(), scale: 1)), size: const Size(1700, 700));
      await _tab(tester, 'a2j_cd_students');
      await _fullStudents(tester);
      final chip = _inPanel(find.text('${mdStateLabel('withdrawn')} · 14'));
      await tester.scrollUntilVisible(chip, 120, scrollable: _panelScroll());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(chip);
      await frames(tester, 4);
      expect(api.calls.last.query['state'], 'withdrawn');
      final student = _inPanel(find.textContaining(mdStudentsNames[2]));
      await tester.ensureVisible(student.first);
      await frames(tester, 2);
      final scroll = tester.state<ScrollableState>(_panelScroll()).position.pixels;
      expect(scroll, greaterThan(0));
      await tester.tap(student.first);
      await frames(tester, 8);
      expect(api.calls.map((x) => x.path), contains('/api/v1/entities/students/102'));
      api.reset();
      await tester.tap(find.byKey(const ValueKey('md.back')));
      await frames(tester, 4);
      expect(api.calls.where((x) => x.path.contains('/courses/40/students')), isEmpty, reason: 'drawn from memory');
      expect(_inPanel(find.byKey(const ValueKey('md.course.students.40'))), findsOneWidget, reason: 'the tab is kept');
      expect(_inPanel(find.text('${mdStateLabel('withdrawn')} · 14')), findsOneWidget);
      expect(_inPanel(find.textContaining(mdStudentsNames[2])), findsWidgets);
      expect(tester.state<ScrollableState>(_panelScroll()).position.pixels, closeTo(scroll, 1));
      await tester.pumpWidget(const SizedBox());
    });

    test('the insight line and the trend change read the figures', () {
      AppConfig.lang = 'en';
      loadP5Keys();
      final s = EntitySummary.fromJson(courseSummary(40), kind: EntityKind.course, id: 40);
      expect(mdCourseInsight(s), startsWith('31 of 148 students finished'));
      expect(mdCourseInsight(s), contains(mdReasonLabel('time')));
      expect(mdTrendChange(s.trend), 46, reason: 'the last 4 weeks (54) against the 4 before (37)');
      final learner = EntitySummary.fromJson(courseSummary(40, learner: true), kind: EntityKind.course, id: 40);
      expect(mdCourseInsight(learner), isNull);
      expect(mdTrendChange(const [EntityTrendPoint(null, 3)]), isNull);
    });
  });

  group('accessibility', () {
    testWidgets('the courses list with a course panel open', (tester) async {
      final wrap = await signIn();
      await expectA11y(tester, 'md admin courses', () {
        EntityLinkRequest.offer('/admin_dashboard/admin-courses?open=course:40');
        return _page();
      }, wrap: wrap);
    });
  });
}

/// The names of md_support's students.
const mdStudentsNames = mdStudents;

AdminCoursesProvider _provider(WidgetTester tester) {
  final ctx = tester.element(find.byType(MasterDetailScaffold));
  return Provider.of<AdminCoursesProvider>(ctx, listen: false);
}
