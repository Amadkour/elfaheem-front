// The course desk's Analytics tab (CourseAnalyticsPanel) and the hub's course-scope search: no overflow at 320 and
// 1400, ar / en, text x 1.3; the panel makes ONE overview call; the scope field narrows the hub.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/analytics/teacher/analytics_hub_screen.dart';
import 'package:flutter_education_app/features/analytics/teacher/course_analytics_panel.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/teacher_courses_provider.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/fake_api.dart';
import '../support/redesign/t2_fakes.dart';
import 'layout_harness.dart';

void main() {
  late MyAuthProvider auth;
  late FakeApi api;

  setUp(() async {
    AppConfig.lang = 'ar';
    api = t2Api();
    auth = await t2SetUp(api);
  });

  TeacherCourse course() => TeacherCourse.fromJson(t2CourseJson().first);

  Widget host(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider<MyAuthProvider>.value(value: auth),
          ChangeNotifierProvider<TeacherCoursesProvider>(create: (_) => T2CoursesProvider()),
        ],
        child: child,
      );

  testWidgets('panel: no layout errors', (t) async {
    await expectNoLayoutErrors(t, () => host(SingleChildScrollView(child: CourseAnalyticsPanel(course: course()))),
        scaffold: true, frames: 8);
  });

  testWidgets('panel: one overview request', (t) async {
    await t.pumpWidget(layoutHost(host(SingleChildScrollView(child: CourseAnalyticsPanel(course: course())))));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(api.calls.where((c) => c.path.endsWith('/data-lab/overview')).length, 1);
  });

  testWidgets('hub: the scope field exists and an unmatched query shows the empty state', (t) async {
    await t.pumpWidget(layoutHost(host(const TeacherAnalyticsHubScreen())));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.byKey(const ValueKey('analytics_hub.scope')), findsOneWidget);
    await t.enterText(find.descendant(of: find.byKey(const ValueKey('analytics_hub.scope')), matching: find.byType(TextField)), 'zzzzqq');
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);
  });
}
