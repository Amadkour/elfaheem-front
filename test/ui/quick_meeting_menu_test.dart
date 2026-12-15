// The teacher's meet icon (R2 A2): a two-entry menu for a teacher in Individual mode, one tap for anyone else.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/quick_meeting_entry.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';

class _Auth extends MyAuthProvider {
  _Auth(StorageService s, this.role) : super(storage: s);
  final String role;
  @override
  UserModel? get currentUser => UserModel.fromJson({'id': 1, 'name': 'A', 'gmail': 'a@b.io', 'role': role});
}

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    AppConfig.lang = 'en';
    AppConfig.disableList = const [];
  });

  Widget host(String role) => MultiProvider(
        providers: [
          ChangeNotifierProvider<MyAuthProvider>(create: (_) => _Auth(storage, role)),
          ChangeNotifierProvider(create: (_) => TeacherHomeProvider()),
        ],
        child: const Center(child: QuickMeetingIcon()),
      );

  testWidgets('a teacher gets a two-entry menu of 56 dp rows, no overflow', (tester) async {
    await expectNoLayoutErrors(tester, () => host('teacher'), act: (t) async {
      await t.tap(find.byType(QuickMeetingIcon));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(MenuItemButton), findsNWidgets(2));
      for (final e in t.widgetList<MenuItemButton>(find.byType(MenuItemButton))) {
        expect(t.getSize(find.byWidget(e)).height, greaterThanOrEqualTo(56));
      }
    });
  });

  testWidgets('a student has no menu', (tester) async {
    await tester.pumpWidget(layoutHost(host('student')));
    expect(find.byType(MenuAnchor), findsNothing);
  });

  testWidgets('the kill switch teacher.quick_live off: one tap again', (tester) async {
    AppConfig.disableList = const ['teacher.quick_live'];
    await tester.pumpWidget(layoutHost(host('teacher')));
    expect(find.byType(MenuAnchor), findsNothing);
  });

}
