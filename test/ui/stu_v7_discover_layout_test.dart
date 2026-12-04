// The v7 student discovery pieces (Stu1Discover explore, Stu2Teachers list, Stu2Analysis overview): their
// plain-value widgets at 320x640 and 1400x900, Arabic and English, text x1.3 (layout_harness.dart).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_screen.dart' show ScCourseBar;
import 'package:flutter_education_app/features/courses/student/list/explore_parts.dart';
import 'package:flutter_education_app/features/courses/student/list/stu_hero_search.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'مراجعة شاملة لمقرر هياكل البيانات والخوارزميات المتقدمة Full review of Advanced Data Structures';

TeacherProfile _teacher(int id) => TeacherProfile.fromJson({
      'user_id': id,
      'name': _long,
      'gender': 'male',
      'subjects': ['quran', 'tajweed', 'fiqh', 'nahw'],
      'delivery': ['online', 'offline'],
      'session_types': ['group', 'individual'],
      'rating': 4.9,
      'reviews_count': 213,
    });

void main() {
  testWidgets('explore: the hero search pill (empty, typed, with a tag) and the journey call', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(padding: const EdgeInsets.all(16), children: [
        StuHeroSearch(hint: _long, onChanged: (_) {}, tag: 'ثاني ثانوي'),
        StuHeroSearch(controller: TextEditingController(text: _long), hint: _long, onChanged: (_) {}),
        ExploreJourneyCta(onTap: () {}),
      ]),
    );
  });

  testWidgets('teachers: the list with the count chip, the chips card and long cards; empty and failed', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => TeachersBrowseView(
        filters: TeacherFilters.none,
        onFilters: (_) {},
        total: 120,
        items: [for (var i = 1; i <= 4; i++) _teacher(i)],
      ),
    );
    await expectNoLayoutErrors(tester, () => TeachersBrowseView(filters: TeacherFilters.none, onFilters: (_) {}, items: const []));
    await expectNoLayoutErrors(
      tester,
      () => TeachersBrowseView(filters: TeacherFilters.none, onFilters: (_) {}, items: const [], error: _long, onRetry: () async {}),
    );
  });

  testWidgets('analysis: a course bar with the subject glyph, a push tag and a count', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(padding: const EdgeInsets.all(16), children: [
        ScCourseBar(title: 'الرياضيات $_long', value: 64, needsPush: true, detail: '11/12', onTap: () {}),
        const ScCourseBar(title: 'Physics', value: null),
      ]),
    );
  });
}
