// Opening a course from its id (home "pick up" rows, links, notifications): the access check and the course are
// asked in ONE round trip, and the page gets the course it was opened with instead of asking for it again.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/courses/student/details/course_link_loader.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

void main() {
  testWidgets('a course id opens with the access check and the course in one round trip', (tester) async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final storage = await StorageService.getInstance();
    await storage.saveUser({'id': 7, 'name': 'Teacher', 'gmail': 't@example.com', 'role': 'teacher'});

    final api = FakeApi({
      'GET /api/v1/courses/5/access': (_) => {'is_private': false, 'has_access': true, 'name': 'Math'},
      'GET /api/v1/courses/5': (_) =>
          {'id': 5, 'name_en': 'Math', 'name_ar': 'Math', 'status': 'published', 'is_enrolled': true, 'is_published': true},
    });
    api.install();
    addTearDown(api.uninstall);

    Map<String, dynamic>? opened;
    AppNavigator.teacherCourseBuilder = (json) {
      opened = json;
      return const Scaffold(body: Text('COURSE PAGE'));
    };
    addTearDown(() => AppNavigator.teacherCourseBuilder = null);

    final theme = ThemeConfigProvider(api: ApiClient());
    await tester.pumpWidget(MultiProvider(
      providers: appProviders(storage: storage, api: ApiClient()),
      child: ThemeConfigScope(
        provider: theme,
        child: MaterialApp(home: Builder(builder: (context) {
          return TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CourseLinkLoader(courseId: 5))),
            child: const Text('open'),
          );
        })),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('COURSE PAGE'), findsOneWidget);
    expect(opened?['id'], 5);
    final paths = [for (final c in api.calls) '${c.method} ${c.path}'];
    expect(paths, unorderedEquals(['GET /api/v1/courses/5/access', 'GET /api/v1/courses/5']));
    expect(api.waterfallDepth, 1, reason: 'the course must not wait for the access answer: ${api.calls}');
  });
}
