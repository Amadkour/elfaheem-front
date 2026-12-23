// v11 P5 (the owner): "the top bar takes the top component's colour when the page has one". A full-bleed AppHero
// claims its route; the bar above it (a pushed page's AppKitPageBar, the shell's top bar over a tab's first page)
// then wears the hero's colour (AppHeroBarFill) with the on-hero inks. A page without a hero keeps the light bar,
// and the bar lets go when the hero leaves.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_header.dart' show AppKitPageBar;
import 'package:flutter_education_app/design/app_hero.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_screen.dart' show MyCoursesHead;
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  testWidgets('a page with a hero: the bar wears its colour; without one, the light bar', (tester) async {
    final hero = ValueNotifier(true);
    addTearDown(hero.dispose);
    await tester.pumpWidget(layoutHost(
      ValueListenableBuilder<bool>(
        valueListenable: hero,
        builder: (context, on, _) => Column(children: [
          const AppKitPageBar(title: 'Library'),
          if (on) const AppHero(title: 'My library', wipe: false),
        ]),
      ),
      scale: 1,
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byType(AppHeroBarFill), findsOneWidget);

    hero.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.byType(AppHeroBarFill), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  // D-2860: My courses' head is a hero while loading, with no course and once the list scrolled (it shrinks to the
  // title row instead of leaving), so the bar above never flips back to the light one.
  testWidgets('My courses keeps its hero: loading, no course, scrolled', (tester) async {
    final api = FakeApi({})..install();
    addTearDown(api.uninstall);
    final p = MyCoursesProvider();
    addTearDown(p.dispose);
    Future<void> pump({required bool compact}) async {
      await tester.pumpWidget(layoutHost(
        ChangeNotifierProvider.value(
          value: p,
          child: Column(children: [const AppKitPageBar(title: 'My courses'), MyCoursesHead(compact: compact)]),
        ),
        scale: 1,
      ));
      await tester.pump();
      await tester.pump();
      expect(find.byType(AppHeroBarFill), findsOneWidget, reason: 'compact: $compact, ${p.allCourses.length} courses');
    }

    await pump(compact: false); // nothing loaded yet
    await pump(compact: true);
    await p.init([
      CourseModel.fromJson({'id': 1, 'name_ar': 'الرياضيات', 'name_en': 'Mathematics', 'progress': 20, 'is_enrolled': true, 'is_published': true}),
    ]);
    await pump(compact: false);
    await pump(compact: true);
    expect(find.byKey(const ValueKey('my_courses.head.compact')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
