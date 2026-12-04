// The student's account sub-pages and learning tools of the v7 pass (area F: Stu2Profile edit, security, downloads,
// Stu1Learn code ...) at 320x640 and 1400x900, Arabic and English, text x1.3 (layout_harness.dart), over a student
// with long values.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/offline_video_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/downloads/downloads_screen.dart';
import 'package:flutter_education_app/features/profile/change_password_widget.dart';
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/features/profile/update_account_widget.dart';
import 'package:flutter_education_app/features/profile/student_delete_sheet.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart';
import 'package:flutter_education_app/features/home/student/record/student_record_pages.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart' show QualityTier;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

const _long = 'مراجعة شاملة لمقرر هياكل البيانات والخوارزميات المتقدمة Full review of Advanced Data Structures';

void main() {
  late StorageService storage;
  late MyAuthProvider auth;

  setUp(() async {
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    storage = await StorageService.getInstance();
    await storage.saveUser({
      'id': 7,
      'name': _long,
      'gmail': 'a.very.long.address.for.layout@example-university.edu.sa',
      'role': 'student',
      'phone': '+966551231288',
      'dob': '2009-03-12',
      'bio': _long,
      'username': 'faisal_alanazi_the_long_one',
    });
    final api = FakeApi(const {}, fallback: (_) => const <String, dynamic>{});
    api.install();
    addTearDown(api.uninstall);
    auth = MyAuthProvider(storage: storage)..loadCachedUser();
  });

  Widget host(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => ProfileProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => ThemeConfigProvider(api: ApiClient())),
        ],
        child: child,
      );

  List<OfflineItem> items() {
    final now = DateTime.now();
    return [
      for (var i = 0; i < 4; i++)
        OfflineItem(
          id: '$i',
          sessionId: 1,
          materialId: i,
          courseId: i,
          title: _long,
          description: _long,
          tier: QualityTier.values.first,
          sizeBytes: (i + 1) * 700 * 1024 * 1024,
          createdAt: now,
          expiresAt: now.add(Duration(days: i * 9)),
        ),
    ];
  }

  testWidgets('edit account', (tester) async {
    await expectNoLayoutErrors(tester, () => host(const EditAccountScreen()), frames: 6, scaffold: false);
  });

  testWidgets('security', (tester) async {
    await expectNoLayoutErrors(tester, () => host(const ChangePasswordScreen()), frames: 6, scaffold: false);
  });

  testWidgets('downloads: list and empty', (tester) async {
    await expectNoLayoutErrors(tester, () => host(DownloadsScreen(debugItems: items())), frames: 6, scaffold: false);
    await expectNoLayoutErrors(tester, () => host(const DownloadsScreen(debugItems: [])), frames: 6, scaffold: false);
  });

  testWidgets('study details and grades', (tester) async {
    await expectNoLayoutErrors(tester, () => host(const StudyProfilePage()), frames: 6, scaffold: false);
    await expectNoLayoutErrors(tester, () => host(const StudentGradesPage()), frames: 6, scaffold: false);
  });

  testWidgets('delete sheet', (tester) async {
    await expectNoLayoutErrors(
        tester, () => SingleChildScrollView(child: StudentDeleteSheet(onConfirm: () {}, onCancel: () {}, onExport: () {})));
  });
}
