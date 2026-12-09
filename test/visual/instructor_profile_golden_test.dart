// Visual review of the instructor's page (Stu2Teachers profile look): flutter test test/visual/instructor_profile_golden_test.dart --update-goldens
// → test/visual/goldens/instructor_<390|1360>.png
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/auth/teacher_document_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/profile/course_instractor_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_screens_golden_test.dart' show pubspecFonts;

String _sdkFonts() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) return '$root/bin/cache/artifacts/material_fonts';
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll(String.fromCharCode(92), '/');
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

void main() {
  late StorageService storage;
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    AppConfig.disableList = [];
  });

  final teacher = TeacherProfileData.fromJson({
    'id': 7,
    'name': 'أ. ماجد الشهري',
    'is_verified': true,
    'created_at': '2026-11-01T10:00:00',
    'teacher_profile': {
      'id': 1,
      'user_id': 7,
      'created_at': '2026-11-01T10:00:00',
      'experience_years': 9,
      'payment_type': 'paid',
      'teaching_type': 'both',
      'about': 'معلم رياضيات يشرح المنهج خطوة خطوة، ويحب أن يرى طلابه يفهمون قبل أن يحفظوا. ' * 3,
      'specialization': {'id': 1, 'name_ar': 'الرياضيات', 'name_en': 'Maths'},
    },
  });

  for (final w in [390.0, 1360.0]) {
    testWidgets('instructor $w', (tester) async {
      final theme = ThemeConfigProvider(api: ApiClient())
        ..debugUseColors(jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>);
      AppConfig.lang = 'ar';
      debugDisableShadows = false;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(w, w < 800 ? 1400 : 1000);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => TeacherDocumentProvider()),
        ],
        child: ThemeConfigScope(
          provider: theme,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme.materialTheme(dark: false),
            home: RepaintBoundary(key: _shot, child: InstructorProfileScreen(teacher: teacher)),
          ),
        ),
      ));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/instructor_${w.toInt()}.png'));
      debugDisableShadows = true;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }
}
