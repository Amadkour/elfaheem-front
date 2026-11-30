// Review renders of D-1900 v8: on the wide shell a card page's green head runs edge to edge (it meets the sidebar
// and the window's edge, no canvas gutters beside it) while the body keeps its width role. Real pages inside the
// real shell: the teacher's courses, the teacher's exam hub, the student's courses (its body in the screen's own
// card). 1700x1000 and 1100x900, Arabic, light. Not a CI suite.
//
//   flutter test test/visual/redesign/edge/edge_card_pages_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/design/app_area.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_screen.dart';
import 'package:flutter_education_app/features/courses/teacher/courses_screen.dart';
import 'package:flutter_education_app/features/courses/teacher/teacher_courses_provider.dart';
import 'package:flutter_education_app/features/exams/legacy/teacher/teacher_exam_hub_screen.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_provider.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_tab.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/redesign/t1_courses_fakes.dart';
import '../../../support/redesign/t2_fakes.dart' show t2SetUp;
import '../kit_golden_harness.dart';

Map<String, dynamic> _exam(int id, String title, int questions) => {
      'id': id, 'title': title, 'status': 'published', 'duration_minutes': 30, 'attempts': const {'total': 2},
      'question_count': questions,
    };

Map<String, dynamic> _course(int id, String ar, String en, int progress) => {
      'id': id, 'name_ar': ar, 'name_en': en, 'image_url': '', 'type': 'recorded', 'is_published': true,
      'is_enrolled': true, 'org': null, 'progress': progress, 'sessions_count': 12,
      'teacher': {'id': 9, 'name': 'Dr. Mona Adel', 'created_at': '2025-01-01T00:00:00Z'}, 'fees': 0, 'currency': 'EGP',
    };

final _enrolled = [
  _course(1, 'أساسيات البرمجة بلغة بايثون', 'Python basics', 20),
  _course(2, 'الرياضيات الهندسية ١', 'Engineering mathematics 1', 64),
  _course(3, 'حفظ القرآن الكريم وتجويده', 'Quran and tajweed', 100),
  _course(4, 'ميكانيكا الموائع', 'Fluid mechanics', 8),
];

final _pages = <String, Widget Function()>{
  'quran': () => AppAreaScope(
        area: AppArea.quran,
        child: BasePage(
          width: AppWidth.wide,
          appBar: ScreenAppBar(title: 'sd_quran_title'.tr, showBack: false, actions: [
            AppIconButton(tooltip: 'x', icon: Icons.auto_graph_rounded, onPressed: () {}),
          ]),
          child: QuranBrowseView(filters: QuranFilters.empty, onFilters: (_) {}, items: const [], onRefresh: () async {}),
        ),
      ),
  'teacher_courses': () => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => TeacherCoursesProvider(followMode: false)..refresh()),
          ChangeNotifierProvider(create: (_) => TeacherHomeProvider()),
        ],
        child: const TeacherCoursesScreen(),
      ),
  'exam_hub': () => const TeacherExamHubScreen(courseId: 1, courseTitle: 'CS101'),
  // the screen's own card (BasePage wide) around its body; the screen itself also needs the home's provider
  'my_courses': () => ChangeNotifierProvider(
        create: (_) => MyCoursesProvider(followMode: false)..init(const []),
        child: BasePage(
          useWebCard: true,
          width: AppWidth.wide,
          appBar: ScreenAppBar(title: 'sv_courses'.tr, showBack: false),
          child: AppAreaScope(area: AppArea.learn, child: MyCoursesBody(controller: TextEditingController())),
        ),
      ),
};

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  for (final entry in _pages.entries) {
    testWidgets('edge card ${entry.key}', (tester) async {
      final auth = await t2SetUp(t1CoursesApi(extra: {
        'GET /api/v1/exam/exams': (_) => {
              'items': [_exam(1, 'اختبار الوحدة الأولى', 12), _exam(2, 'اختبار منتصف الفصل', 30)],
            },
        'GET /api/v1/courses/1/exams/all': (_) => const <Object>[],
        'GET /api/v1/courses/1/sessions': (_) => const {'items': <Object>[]},
        'GET /api/v1/my-enrolled-courses': (_) => {'items': _enrolled, 'total': _enrolled.length, 'scope': 'all'},
      }));
      EntitiesApi.instance.invalidate();
      AppModeController.applyContext = (_) {};
      AppModeController.instance.debugSet(const {}, mode: AppMode.individual);
      ShellBadge.source = () => ValueNotifier(0);
      ShellBadge.countOf = (_, _) => 0;
      AppConfig.lang = 'ar';
      debugDisableShadows = false;
      for (final size in const [Size(1700, 1000), Size(1100, 900), Size(930, 700)]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        final items = [
          DashboardItem(Icons.menu_book_outlined, Icons.menu_book_rounded, 'دوراتي', () async {}, entry.value(),
              area: AppArea.learn),
          DashboardItem(Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'جدولي', () async {},
              const SizedBox(), area: AppArea.sched),
          DashboardItem(Icons.person_outline_rounded, Icons.person_rounded, 'حسابي', () async {}, const SizedBox(),
              area: AppArea.me),
        ];
        final theme = ThemeConfigProvider(api: ApiClient());
        final shot = GlobalKey();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(ThemeConfigScope(
          provider: theme,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.materialTheme(dark: false),
              builder: (context, w) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                child: Directionality(textDirection: TextDirection.rtl, child: w!),
              ),
              home: RepaintBoundary(
                key: shot,
                child: AppShell(width: size.width, currentIndex: 0, onTap: (_) {}, items: items),
              ),
            ),
          ),
        ));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await expectLater(find.byKey(shot), matchesGoldenFile('goldens/card_${entry.key}_${size.width.toInt()}.png'));
        // scrolled: the gutters stop where the page's scroll view does, under the top bar
        if (entry.key == 'teacher_courses') {
          final s = tester.state<ScrollableState>(find.descendant(of: find.byType(TeacherCoursesScreen), matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down)).first);
          s.position.jumpTo(300);
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          await expectLater(
              find.byKey(shot), matchesGoldenFile('goldens/card_${entry.key}_${size.width.toInt()}_scrolled.png'));
        }
      }
      await tester.pumpWidget(const SizedBox());
      debugDisableShadows = true;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }
}
