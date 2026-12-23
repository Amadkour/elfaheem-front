// VISUAL review renders of the student's "My courses" as a library (my_courses_screen.dart, my_library_parts.dart):
// the page (the continue card, the row over the case, the bookcase), its list view, and the "Add to your library"
// sheet — the real screen over the real provider on a fake server, real fonts, 390x844 and 1440x900, ar / en,
// light / dark, into test/visual/goldens/stu_shelf_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/stu_shelf_golden_test.dart --update-goldens [--plain-name sheet]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppArea, AppAreaScope;
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/courses/course_scope.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_screen.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_library_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

String _sdkFonts() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) return '$root/bin/cache/artifacts/material_fonts';
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  return '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
}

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
  final sdk = _sdkFonts();
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

Widget _host(Widget child, {required bool dark}) {
  final theme = ThemeConfigProvider(api: ApiClient());
  final rtl = AppConfig.lang == 'ar';
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      darkTheme: theme.materialTheme(dark: true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
      home: RepaintBoundary(
        key: _shot,
        child: Builder(
          builder: (context) => Scaffold(backgroundColor: context.colors.background, body: SafeArea(child: child)),
        ),
      ),
    ),
  );
}

Future<void> _render(WidgetTester tester, String name, Widget Function() build, {Future<void> Function(WidgetTester t)? act}) async {
  final prevLang = AppConfig.lang;
  debugDisableShadows = false;
  try {
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      for (final lang in const ['ar', 'en']) {
        for (final dark in const [false, true]) {
          AppConfig.lang = lang;
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(_host(build(), dark: dark));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          if (act != null) {
            await act(tester);
            for (var i = 0; i < 6; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
          }
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byKey(_shot),
            matchesGoldenFile('goldens/${name}_${size.width.toInt()}_${lang}_${dark ? 'dark' : 'light'}.png'),
          );
        }
      }
    }
  } finally {
    AppConfig.lang = prevLang;
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

// ── Realistic data ──────────────────────────────────────────────────────────

final _eng = {
  'id': 4, 'name_ar': 'كلية الهندسة', 'name_en': 'Faculty of Engineering', 'logo_url': null, 'color': '#8B1E3F',
  'path': '/1/4/',
};
final _academy = {
  'id': 7, 'name_ar': 'أكاديمية النور', 'name_en': 'Al-Noor Academy', 'logo_url': null, 'color': '#0E7C66',
  'path': '/7/',
};

Map<String, dynamic> _teacher(String name) => {'id': 9, 'name': name, 'created_at': '2025-01-01T00:00:00Z'};

Map<String, dynamic> _course(
  int id,
  String ar,
  String en, {
  Map<String, dynamic>? org,
  String teacher = 'Dr. Mona Adel',
  int progress = 0,
  int sessions = 12,
  bool live = false,
  bool enrolled = true,
  double fees = 0,
  bool favorite = false,
  double? finalPrice,
  bool isPrivate = false,
}) =>
    {
      'id': id, 'name_ar': ar, 'name_en': en, 'image_url': '', 'type': live ? 'live' : 'recorded',
      'is_published': true, 'is_enrolled': enrolled, 'org': org, 'progress': progress, 'sessions_count': sessions,
      'teacher': _teacher(teacher), 'fees': fees, 'currency': 'EGP', 'is_favorite': favorite,
      'is_private': isPrivate,
      if (finalPrice != null) ...{'final_price': finalPrice, 'discount_active': true, 'discount_percentage': 25},
    };

final _studentCourses = [
  _course(1, 'أساسيات البرمجة بلغة بايثون من الصفر حتى الاحتراف', 'Python programming from zero to professional',
      progress: 20, favorite: true),
  _course(2, 'الرياضيات الهندسية ١', 'Engineering mathematics 1', org: _eng, progress: 64, live: true,
      teacher: 'Prof. Hany Saleh'),
  _course(3, 'حفظ القرآن الكريم وتجويده', 'Quran memorisation and tajweed', org: _academy, progress: 100,
      sessions: 30, teacher: 'Sheikh Omar Fathy'),
  _course(4, 'ميكانيكا الموائع', 'Fluid mechanics', org: _eng, progress: 8, sessions: 2, live: true,
      teacher: 'Prof. Hany Saleh'),
  _course(5, 'تصميم واجهات المستخدم', 'UI design fundamentals', progress: 42, sessions: 1, isPrivate: true),
  _course(6, 'الكيمياء العضوية', 'Organic chemistry', org: _eng, progress: 0, sessions: 18,
      teacher: 'Dr. Salma Nour'),
  _course(7, 'اللغة العربية: النحو والصرف', 'Arabic: grammar and morphology', progress: 75, sessions: 22),
  _course(8, 'الفيزياء ٣ ثانوي', 'Physics, 3rd secondary', progress: 33, sessions: 16),
];


final _overview = {
  'items': [
    {'organization': {..._eng, 'status': 'approved'}, 'role': 'member'},
    {'organization': {..._academy, 'status': 'approved'}, 'role': 'member'},
  ],
};

late StorageService _storage;

Widget _page() => MultiProvider(
      providers: [
        // not lazy: a first read inside a build would notify the app mode mid-build
        ChangeNotifierProvider(lazy: false, create: (_) => MyAuthProvider(storage: _storage)..loadCachedUser()),
        ChangeNotifierProvider(
          create: (_) => MyCoursesProvider(mode: AppModeController.instance)
            ..selectScope(CourseScope.all)
            ..init(const []),
        ),
      ],
      // the screen's own area (the hero keeps its figures off a phone under it)
      child: AppAreaScope(area: AppArea.learn, child: MyCoursesBody(controller: TextEditingController(), onContinue: (_) {})),
    );

RecItem _rec(int id, String ar, String en, String whyAr, String whyEn, {double price = 0, String teacher = 'د. منى عادل'}) => RecItem(
      course: RmCourse(id: id, nameAr: ar, nameEn: en, teacherName: teacher, finalPrice: price, isFree: price == 0),
      reason: 'matches_interest',
      reasonAr: whyAr,
      reasonEn: whyEn,
    );

final _recs = RecPage(total: 5, items: [
  _rec(31, 'تحليل البيانات بلغة بايثون', 'Data analysis with Python', 'لأنك تدرس أساسيات البرمجة', 'Because you study programming basics', price: 450),
  _rec(32, 'الفيزياء الحديثة', 'Modern physics', 'رائجة في مجال العلوم الذي تهتم به', 'Popular in science, a field you follow', teacher: 'أ. هاني صالح'),
  _rec(33, 'اللغة الإنجليزية للمحادثة', 'Conversational English', 'طلاب مثلك درسوها', 'Students like you took this', price: 250),
  _rec(34, 'الكيمياء العضوية ٢', 'Organic chemistry 2', 'تكملة لدورة تدرسها الآن', 'Follows a course you are taking', price: 300),
  _rec(35, 'مبادئ التصميم الجرافيكي', 'Graphic design principles', 'من المعلّم نفسه', 'From the same instructor'),
]);

Widget _sheet() => Builder(
      builder: (context) => ColoredBox(
        color: context.colors.cardBg,
        child: LibraryAddSheetView(
          page: _recs,
          isSaved: (id) => id == 32,
          onToggle: (_) {},
          onOpen: (_) {},
          onInterests: () {},
          onBrowse: () {},
        ),
      ),
    );

void main() {
  late FakeApi fake;

  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _storage = await StorageService.getInstance();
    await _storage.saveUser({'id': 5, 'name': 'Salma', 'gmail': 'salma@example.test', 'role': 'student'});
    mockRequestPlugins();
    AppConfig.setOrgsEnabled(true);
    AppModeController.applyContext = (_) {};
    AppModeController.instance.debugSet(_overview, mode: AppMode.individual);
    fake = FakeApi({
      'GET /api/v1/my-enrolled-courses': (o) => {
            'items': _studentCourses,
            'total': _studentCourses.length,
            'scope': o.queryParameters['scope'] ?? 'all',
            'scopes': [
              {'kind': 'personal', 'count': 4},
              {'kind': 'org', 'count': 3, 'org': _eng},
              {'kind': 'org', 'count': 1, 'org': _academy},
            ],
          },
    }, latency: Duration.zero);
    fake.install();
  });

  tearDown(() {
    fake.uninstall();
    AppModeController.instance.debugSet(const {}, mode: AppMode.individual);
  });

  testWidgets('stu shelf scrolled', (t) => _render(t, 'stu_shelf_scrolled', _page,
      act: (t) async => t.drag(find.byType(Scrollable).last, const Offset(0, -260))));
  testWidgets('stu shelf list', (t) => _render(t, 'stu_shelf_list', _page,
      act: (t) async => t.tap(find.byKey(const ValueKey('my_courses.view')))));
  testWidgets('stu shelf page', (t) => _render(t, 'stu_shelf_page', _page));
  testWidgets('stu shelf sheet', (t) => _render(t, 'stu_shelf_sheet', _sheet));
}
