// Review renders of the student's account sub-pages and learning tools (v7 area F) over the REAL dashboard shell
// with FakeApi and the CAST demo data (Faisal العنزي), 390x844 and 1360x900, next to
// D:/platform/redesign-ref/ref/student/{191..211,045..055}_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_account_pages_golden_test.dart --update-goldens [--dart-define=PAGE=edit]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/offline/offline_video_service.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppArea, AppAreaScope, showAppSheet;
import 'package:flutter_education_app/features/courses/student/details/course_access_sheet.dart';
import 'package:flutter_education_app/features/downloads/downloads_screen.dart';
import 'package:flutter_education_app/features/home/student/record/student_record_pages.dart';
import 'package:flutter_education_app/features/profile/display/display_settings_page.dart';
import 'package:flutter_education_app/features/parent/student_link_code_screen.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart';
import 'package:flutter_education_app/features/profile/privacy_export.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_verify_page.dart';
import 'package:flutter_education_app/features/profile/about/about_and_terms_screen.dart';
import 'package:flutter_education_app/features/home/student/dashboard/dashboard_screen.dart';
import 'package:flutter_education_app/features/profile/change_password_widget.dart';
import 'package:flutter_education_app/features/profile/update_account_widget.dart';
import 'package:flutter_education_app/features/profile/student_delete_sheet.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart' show QualityTier;
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../perf/home_requests_harness.dart' show homeRoutes;
import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';
import 'stu_home_full_golden_test.dart' show stuHomePayload, stuMyCourses;

bool get _ar => AppConfig.lang == 'ar';
String _t(String ar, String en) => _ar ? ar : en;

late StorageService _storage;

String _pubCache() =>
    Platform.environment['PUB_CACHE'] ?? '${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache'.replaceAll(r'\\', '/');

/// The CAST downloads (Stu2Profile screen=downloads).
List<OfflineItem> stuDownloads({bool empty = false}) {
  if (empty) return const [];
  final now = DateTime.now();
  OfflineItem it(String id, int course, String title, String sub, int mb, int days) => OfflineItem(
        id: id,
        sessionId: course * 10,
        materialId: int.parse(id),
        courseId: course,
        title: title,
        description: sub,
        tier: QualityTier.values.first,
        sizeBytes: mb * 1024 * 1024,
        createdAt: now.subtract(const Duration(days: 2)),
        expiresAt: now.add(Duration(days: days, hours: 2)),
      );
  return [
    it('1', 1, _t('الدوال الأسية', 'Exponential functions'), _t('الرياضيات ٢ ث', 'Maths 2'), 620, 25),
    it('2', 2, _t('قوانين نيوتن: حل المسائل', "Newton's laws: problems"), _t('الفيزياء ٢ ث', 'Physics 2'), 440, 3),
    it('3', 3, 'Unit 4: Daily routines', _t('اللغة الإنجليزية', 'English'), 290, 12),
    it('4', 5, _t('الروابط الكيميائية', 'Chemical bonds'), _t('الكيمياء ٢ ث', 'Chemistry 2'), 520, 30),
  ];
}

/// The CAST grades (Stu2Profile screen=grades).
Map<String, dynamic> stuGrades() {
  Map<String, dynamic> g(int id, String title, int course, String ar, String en, num score, num max, int daysAgo) => {
        'id': id,
        'source': 'exam',
        'title': title,
        'course': {'id': course, 'name_ar': ar, 'name_en': en},
        'at': DateTime.now().toUtc().subtract(Duration(days: daysAgo)).toIso8601String(),
        'score': score,
        'max_score': max,
        'percentage': score * 100 / max,
        'passed': score * 2 >= max,
      };
  final items = [
    g(1, _t('اختبار الأعداد المركبة', 'Complex numbers quiz'), 1, 'الرياضيات ٢ ث', 'Maths 2', 44, 50, 2),
    g(2, _t('مشروع الطاقة', 'Energy project'), 2, 'الفيزياء ٢ ث', 'Physics 2', 8, 10, 5),
    g(3, _t('اختبار الحركة الدائرية', 'Circular motion quiz'), 2, 'الفيزياء ٢ ث', 'Physics 2', 24, 50, 9),
    g(4, 'Unit 3 Quiz', 3, 'اللغة الإنجليزية', 'English', 47, 50, 12),
    g(5, _t('المشاركة', 'Participation'), 1, 'الرياضيات ٢ ث', 'Maths 2', 18, 20, 14),
    g(6, _t('واجب الروابط', 'Bonds homework'), 5, 'الكيمياء ٢ ث', 'Chemistry 2', 6, 10, 20),
  ];
  return {'items': items, 'total': items.length, 'page': 1, 'size': 20, 'pages': 1};
}

Widget? _page(String id) => switch (id) {
      'edit' => const EditAccountScreen(),
      'security' => const ChangePasswordScreen(),
      'downloads' => DownloadsScreen(debugItems: stuDownloads()),
      'downloads_empty' => DownloadsScreen(debugItems: stuDownloads(empty: true)),
      'grades' => const StudentGradesPage(),
      'display' => const DisplaySettingsPage(),
      'parent' => const StudentLinkCodeScreen(),
      'study' => const StudyProfilePage(),
      'data' => const DataExportPage(),
      'verify' => const CertVerifyPage(),
      'about' => const AboutScreen(),
      'terms' => const TermsScreen(),
      _ => null,
    };

/// Sheets over the dashboard (Stu1Learn screen=code, pin=wrong).
Widget? _sheet(String id) {
  Widget code({String typed = '', CourseCodeError? error, String? message}) => AppAreaScope(
        area: AppArea.learn,
        child: CourseAccessSheet(
          courseId: 4,
          courseName: _t('القدرات: مجموعة أ. خالد المطيري', 'Qudurat: Mr. Khalid Al-Mutairi group'),
          onContact: () {},
          initialCode: typed,
          initialError: error,
          initialMessage: message,
        ),
      );
  return switch (id) {
    'code' => code(typed: '3714'),
    'delete' => StudentDeleteSheet(onConfirm: () {}, onCancel: () {}, onExport: () {}),
    'code_wrong' => code(typed: '371402', error: CourseCodeError.wrong, message: courseCodeWrongText(2)),
    _ => null,
  };
}

Future<void> _shoot(WidgetTester tester, String page, Size size, String lang) async {
  AppConfig.lang = lang;
  await _storage.saveUser({
    'id': 7,
    'name': _t('فيصل سعد العنزي', 'Faisal Saad Al-Anazi'),
    'gmail': 'faisal.a@gmail.com',
    'role': 'student',
    'phone': '+966551231288',
    'dob': '2009-03-12',
    'bio': _t('طالب ثاني ثانوي، أحب الرياضيات والبرمجة.', 'Year 11 student, I love maths and coding.'),
    'username': 'faisal.alanazi',
  });
  final now = DateTime.now().toUtc();
  final api = FakeApi({
    ...homeRoutes(),
    'GET /api/v1/me/home': (_) => stuHomePayload(now),
    'GET /api/v1/my-enrolled-courses': (_) => stuMyCourses(),
    'POST /api/v1/course-access/many': (_) => {'items': const []},
    'GET /api/v1/entities/students/7/grades': (_) => stuGrades(),
  }, fallback: (_) => const <String, dynamic>{}, latency: const Duration(milliseconds: 5));
  api.install();
  AppModeController.applyContext = (_) {};
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final theme = ThemeConfigProvider(api: ApiClient());
  final key = GlobalKey();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(MultiProvider(
    providers: appProviders(storage: _storage, api: ApiClient()),
    child: ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, disableAnimations: true),
          child: Directionality(
            textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
            child: RepaintBoundary(key: key, child: w!),
          ),
        ),
        home: const DashboardScreen(),
      ),
    ),
  ));
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  final sheet = _sheet(page);
  if (sheet != null) {
    showAppSheet<void>(navigatorKey.currentContext!, (_) => sheet);
  } else {
    navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => _page(page)!));
  }
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (const bool.fromEnvironment('FULL')) {
    for (var i = 0; i < 4; i++) {
      var extra = 0.0;
      for (final e in find.byType(Scrollable).evaluate()) {
        final s = (e as StatefulElement).state as ScrollableState;
        if (s.position.axis == Axis.vertical && s.position.hasContentDimensions) extra = math.max(extra, s.position.maxScrollExtent);
      }
      if (extra < 1) break;
      tester.view.physicalSize = Size(size.width, math.min(5000, tester.view.physicalSize.height + extra));
      for (var j = 0; j < 4; j++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
  }
  await expectLater(find.byKey(key), matchesGoldenFile('goldens/stu_acc_${page}_${size.width.toInt()}_$lang.png'));
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 70; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  api.uninstall();
}

void main() {
  const only = String.fromEnvironment('PAGE');
  const langs = String.fromEnvironment('LANGS', defaultValue: 'ar');
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    final sp = File('docs/v11-home/strings/new_sp.json');
    if (sp.existsSync()) translation.addAll(jsonDecode(sp.readAsStringSync()) as Map<String, dynamic>);
    final cupertino = File('${_pubCache()}/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    if (cupertino.existsSync()) {
      await (FontLoader('packages/cupertino_icons/CupertinoIcons')
            ..addFont(Future.value(ByteData.sublistView(cupertino.readAsBytesSync()))))
          .load();
    }
    mockRequestPlugins();
  });

  const pages = ['delete', 'edit', 'security', 'downloads', 'downloads_empty', 'code', 'code_wrong', 'grades', 'display', 'parent',
    'study', 'data', 'verify', 'about', 'terms'];
  for (final page in pages) {
    if (only.isNotEmpty && !only.split(',').contains(page)) continue;
    for (final (w, h) in [(390.0, 844.0), (1360.0, 900.0)]) {
      for (final lang in langs.split(',')) {
        testWidgets('student account $page ${w.toInt()} $lang', (tester) async {
          debugDisableShadows = false;
          try {
            await _shoot(tester, page, Size(w, h), lang);
          } finally {
            debugDisableShadows = true;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          }
        });
      }
    }
  }
}
