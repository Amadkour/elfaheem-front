// The «الدورات» step ticks several courses (D-2463): a second tap adds, never replaces, and each course shows ONE
// round tick.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart' show CreateStep;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart';
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

Future<(List<NewExamPlace>, Map<int, String>)> _places() async => (
      <NewExamPlace>[
        (courseId: 7, orgId: null, name: 'Math'),
        (courseId: 8, orgId: null, name: 'Physics'),
        (courseId: 9, orgId: null, name: 'Chemistry'),
        (courseId: 10, orgId: 2, name: 'Biology'),
        (courseId: null, orgId: null, name: 'No course'),
      ],
      <int, String>{2: 'Faculty'},
    );

Future<CreateTemplates> _templates() async => (items: const <OmrTemplateItem>[], error: null);

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
    FakeApi(const {}, latency: const Duration(milliseconds: 5)).install();
  });

  testWidgets('ticking a second and a third course keeps the first', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 1800));
    final theme = ThemeConfigProvider(api: ApiClient());
    await tester.pumpWidget(ThemeConfigScope(provider: theme, child: MaterialApp(theme: theme.materialTheme(dark: false), home: ExamCreateWizard(initialStep: CreateStep.where, placesLoader: _places, templatesLoader: _templates))));
    await tester.pumpAndSettle();
    for (final id in [7, 8, 9]) {
      await tester.tap(find.byKey(ValueKey('create.place.$id.null')));
      await tester.pumpAndSettle();
    }
    expect(find.byIcon(Icons.check_box_rounded), findsNothing);   // one indicator only: the round one
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));
    // a course of another space is refused in words: the three stay ticked
    await tester.tap(find.byKey(const ValueKey('create.place.10.2')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));
    expect(find.text('Your own courses'), findsOneWidget);
    expect(find.text('Faculty'), findsWidgets);
  });
}
