// QA29, the chrome of the app: the floating assistant never rests on a control (D8), a page's floating button stands
// above the phone's bar (D9), the teacher's headline and the "Today's appointments" figure read one day (D17), one label
// rule for a course (D30), the wizard's bar on its hero and the kept draft said in words (D33).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/design/assistant_quiet.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/courses/course_setup.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzBand;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart' show CourseWizardStep;
import 'package:flutter_education_app/features/home/teacher/home_screen.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_shelf.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/rag/app_assistant.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart' show CourseBrief;
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/utils/top_route_observer.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

Future<void> _settle(WidgetTester t, [int n = 14]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

TeacherCourse _course({String type = 'recorded', bool byPackage = true}) => TeacherCourse(
      id: 1, imageUrl: '', totalHours: 0, type: type, progress: 0, expectedHours: 0, isPublished: true, studentsCount: 2, sessionsCount: 0,
      titleAr: 'الفيزياء', titleEn: 'Physics', sellsByPackage: byPackage);

void main() {
  late StorageService storage;
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    storage = await StorageService.getInstance();
    await storage.saveUser({'id': 7, 'name': 'Test User', 'gmail': 'user@example.com', 'role': 'teacher'});
  });
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
    AppAssistant.open.value = false;
    AppAssistantPrefs.instance.debugReset();
  });

  group('D8 the assistant', () {
    Future<void> show(WidgetTester t, Size size, Widget page) async {
      final api = FakeApi(const {}, fallback: (_) => const <String, dynamic>{})..install();
      addTearDown(api.uninstall);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final nav = GlobalKey<NavigatorState>();
      final theme = ThemeConfigProvider(api: ApiClient());
      await ApiClient().primeSession();
      await t.pumpWidget(MultiProvider(
        providers: appProviders(storage: storage, api: ApiClient()),
        child: ThemeConfigScope(
          provider: theme,
          child: MaterialApp(
            navigatorKey: nav,
            navigatorObservers: [topRouteObserver],
            home: Scaffold(body: page),
            builder: (context, child) =>
                Directionality(textDirection: TextDirection.rtl, child: AppAssistantHost(navigatorKey: nav, child: child!)),
          ),
        ),
      ));
      await _settle(t);
      expect(t.takeException(), isNull);
    }

    Rect face(WidgetTester t) => t.getRect(find.byKey(const ValueKey('app_assistant.tab_face')));

    Future<void> done(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await _settle(t, 70);
    }

    for (final size in const [Size(320, 640), Size(390, 844)]) {
      final screen = Offset.zero & size;
      final w = size.width.toInt();

      testWidgets('$w: a free page shows it at its place', (t) async {
        await show(t, size, const Center(child: Text('hello')));
        expect(screen.contains(face(t).topLeft) && screen.contains(face(t).bottomRight - const Offset(1, 1)), isTrue);
        await done(t);
      });

      testWidgets('$w: a button or a switch at its place moves it to a free height', (t) async {
        // where it rests on a free page, a full-width button / a switch at the end side stands there
        final (_, maxY) = appAssistantBand(size, EdgeInsets.zero, topClear: kToolbarHeight, bottomClear: appAssistantBottomClear);
        for (final control in [
          AppButton.primary(label: 'اقبل', expand: true, onPressed: () {}),
          Align(alignment: AlignmentDirectional.centerEnd, child: AppSwitch(value: true, onChanged: (_) {})),
          // a plain GestureDetector round a small icon (a stepper's +): most of it is empty padding
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: const SizedBox(height: 48, child: Align(alignment: AlignmentDirectional.centerStart, child: Icon(Icons.add, size: 16))),
          ),
        ]) {
          await show(t, size, Stack(children: [Positioned(left: 24, right: 24, top: maxY - 40, child: control)]));
          final c = t.getRect(find.byWidget(control));
          final box = control is Align ? t.getRect(find.byType(AppSwitch)) : c;
          expect(face(t).overlaps(box), isFalse, reason: '${face(t)} over $box');
          expect(screen.contains(face(t).topLeft), isTrue, reason: 'there is room elsewhere');
          await done(t);
        }
      });

      testWidgets('$w: controls at every height send it off the screen', (t) async {
        await show(t, size, Column(children: [
          for (var i = 0; i < 24; i++)
            Expanded(child: SizedBox(width: double.infinity, child: TextButton(onPressed: () {}, child: Text('$i')))),
        ]));
        expect(face(t).overlaps(screen), isFalse);
        await done(t);
      });

      testWidgets('$w: a form, and a page with a pinned action bar, have none', (t) async {
        for (final page in [
          const Form(child: SizedBox.expand()),
          const Column(children: [TextField(), TextField()]),
          Column(children: [
            const Spacer(),
            AssistantQuiet(child: AppButton.primary(label: 'التالي', expand: true, onPressed: () {})),
          ]),
        ]) {
          await show(t, size, page);
          expect(face(t).overlaps(screen), isFalse);
          await done(t);
        }
      });

      testWidgets('$w: scrolling a button under it: once still, it moves off it', (t) async {
        await show(
            t,
            size,
            ListView(children: [
              const SizedBox(height: 900),
              for (var i = 0; i < 3; i++) ...[
                AppButton.primary(label: 'ادفع الحين', expand: true, onPressed: () {}),
                const SizedBox(height: 260),
              ],
              const SizedBox(height: 600),
            ]));
        for (var i = 0; i < 5; i++) {
          await t.drag(find.byType(ListView), const Offset(0, -170));
          await _settle(t, 30);
          for (final b in find.byType(AppButton).evaluate()) {
            expect(face(t).overlaps(t.getRect(find.byElementPredicate((e) => identical(e, b)))), isFalse);
          }
        }
        await done(t);
      });
    }

    for (final size in const [Size(320, 640), Size(390, 844)]) {
      final w = size.width.toInt();
      testWidgets('$w: the teacher\'s real packages page, at every scroll place: over no button and no switch', (t) async {
        final desk = PackagesDesk.fromJson({
          'course': {'id': 4, 'name_ar': 'الرياضيات', 'name_en': 'Math', 'state': 'open', 'sells_by_package': true},
          'currency': 'SAR',
          'totals': {'packages': 4, 'open': 4},
          'packages': [
            for (var i = 1; i <= 4; i++)
              {
                'id': i, 'title': 'مجموعة الرياضيات $i', 'state': 'open', 'is_open': true, 'status': 'published', 'mode': 'live', 'group_type': 'group',
                'time_mode': 'fixed', 'weekly_sessions': 2, 'has_schedule': true, 'price': 450.0, 'final_price': 400.0, 'currency': 'SAR',
                'seats_total': 12, 'seats_taken': 4, 'seats_left': 8, 'counts': {'requested': 1, 'active': 2},
              },
          ],
        });
        await show(t, size,
            SingleChildScrollView(child: Padding(padding: const EdgeInsets.only(bottom: 90), child: PackagesDeskView(desk: desk, onNew: () {}, onTile: (_) {}, onEdit: (_) {}, onOpen: (_, _) {}, onPackage: (_) {}))));
        var looked = 0;
        for (var i = 0; i < 9; i++) {
          final f = face(t);
          for (final kind in [AppButton, AppSwitch, IconButton]) {
            for (final e in find.byType(kind).hitTestable().evaluate()) {
              looked++;
              expect(f.overlaps(t.getRect(find.byElementPredicate((x) => identical(x, e)))), isFalse, reason: 'place $i: $f over ${e.widget}');
            }
          }
          await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -140), warnIfMissed: false);
          await _settle(t, 25);
        }
        expect(looked, greaterThan(5));
        await done(t);
      });

      testWidgets('$w: the real package form has no assistant', (t) async {
        const course = CourseBrief(id: 5, nameAr: 'الكيمياء', nameEn: 'Chemistry', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home']);
        await show(t, size, PackageWizardForm(draft: PackageDraft()..courseId = 5, course: course, onSave: () {}));
        expect(face(t).overlaps(Offset.zero & size), isFalse);
        await done(t);
      });
    }

    test('the nearest free height, and none', () {
      const band = (100.0, 600.0);
      expect(appAssistantFreeY(500, band, (_) => true), 500);
      expect(appAssistantFreeY(500, band, (y) => y < 480 || y > 540), 548, reason: 'just under the control');
      expect(appAssistantFreeY(500, band, (y) => y < 480), 404, reason: 'over it when there is no room below');
      expect(appAssistantFreeY(500, band, (_) => false), isNull);
    });
  });

  testWidgets('D9: a page\'s floating button stands above the phone bar', (t) async {
    ShellBadge.source = () => ValueNotifier<int>(0);
    ShellBadge.countOf = (_, _) => 0;
    DashboardItem tab(String label, Widget w) => DashboardItem(Icons.home_outlined, Icons.home_rounded, label, null, w);
    for (final size in const [Size(320, 640), Size(390, 844)]) {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(layoutHost(
          MultiProvider(
            providers: appProviders(storage: storage, api: ApiClient()),
            child: MobileShell(currentIndex: 0, onTap: (_) {}, dashboardItems: [
              tab('home', BasePage(
                floatingActionButton: AppButton.primary(key: const ValueKey('add'), label: 'إضافة دورة جديدة', icon: Icons.add_rounded, onPressed: () {}),
                child: const SizedBox.expand(),
              )),
              tab('my_courses', const SizedBox()),
            ]),
          ),
          scaffold: false));
      await _settle(t, 6);
      final bar = BottomNavMetrics.heightFor(t.element(find.byType(MobileShell)));
      final add = t.getRect(find.byKey(const ValueKey('add')));
      expect(add.bottom, lessThanOrEqualTo(size.height - bar));
      expect(find.byKey(const ValueKey('add')).hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
    await _settle(t, 60);
  });

  group('D17 one day', () {
    final now = DateTime.now().toUtc();
    CalEvent ev(int h) => CalEvent.fromJson({
          'id': 'pkg:$h', 'source': 'package_lesson', 'title': 'x',
          'starts_at': now.add(Duration(hours: h)).toIso8601String(), 'ends_at': now.add(Duration(hours: h + 1)).toIso8601String(),
        })!;
    TeacherHeroLine line(List<CalEvent>? today) =>
        teacherHeroLine(name: 'فهد', schedule: const [], today: today, courses: [_course()], pending: const {}, todoCount: 0);

    test('two package lessons and an empty weekly schedule: not a quiet day', () {
      final l = line([ev(-3), ev(-2)]);
      expect(l.calm, isFalse);
      expect(l.title, isNot('t1_hm_h_calm'.tr));
      expect(l.subtitle, contains('عندك موعدين اليوم'));
    });
    test('no appointments: the quiet day', () {
      expect(line(const []).calm, isTrue);
      expect(line(null).calm, isTrue);
    });
  });

  group('D30 one label', () {
    test('subject first, then a course sold by package or in person is a plain course', () {
      expect(courseKindLabel(programKind: 'subject', type: 'recorded', byPackage: true), 'مادة');
      expect(courseKindLabel(programKind: 'course', type: 'recorded', byPackage: true), 'دورة');
      expect(courseKindLabel(programKind: 'course', type: 'live', deliveryMode: 'both'), 'دورة');
      expect(courseKindLabel(programKind: 'course', type: 'recorded'), 'دورة مسجّلة');
      expect(courseKindLabel(programKind: 'course', type: 'live'), 'دورة مباشرة');
      expect(courseKindLabel(programKind: 'course'), 'دورة');
    });
    test('the home shelf takes the way of teaching from the home\'s own list', () {
      const x = TeacherShelfCourse(id: 1, nameAr: 'أ', nameEn: 'A');
      expect(teacherCourseKind(x), 'دورة');
      expect(teacherCourseKind(x, _course(byPackage: false)), 'دورة مسجّلة');
      expect(teacherCourseKind(x, _course()), 'دورة');
    });
  });

  testWidgets('D33: the wizard bar\'s track is a veil on the hero, not a light grey beside a white fill', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(layoutHost(const WzBand(step: CourseWizardStep.pricing)));
    await _settle(t, 8);
    final bar = t.widget<AppProgressBar>(find.byType(AppProgressBar));
    expect(bar.track!.a, lessThan(.35));
    expect(bar.color!.a, 1);
  });
}
