// S3: the student home's road is never empty and never made up (homeRoadFor), and the road with a next lesson and a
// suggested course fits every harness size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/features/home/student/home_roadmap.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Map<String, dynamic> _course(int id, {bool lesson = false}) => {
      'course_id': id,
      'name_ar': 'دورة $id',
      'name_en': 'Course $id',
      'progress': 20,
      if (lesson) 'next_lecture': {'id': 90 + id, 'name': 'درس الجبر', 'scheduled_at': '2026-12-25T10:00:00Z', 'duration_minutes': 45},
    };

MeHome _home(List<Map<String, dynamic>> courses, {Map<String, dynamic>? suggest}) => MeHome.fromJson({
      'courses_progress': courses,
      if (suggest != null) 'road_suggest': suggest,
    });

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('no course, or one course without a next lesson: no road', () {
    expect(homeRoadFor(_home(const []), null), isNull);
    expect(homeRoadFor(_home([_course(1)]), null), isNull);
    // a suggestion alone does not make a road
    expect(homeRoadFor(_home([_course(1)], suggest: {'id': 5, 'name_ar': 'ج', 'name_en': 'C'}), null), isNull);
  });

  test('one course with a next lesson: course, lesson, suggested course (when sent)', () {
    final a = homeRoadFor(_home([_course(1, lesson: true)]), null)!;
    expect([for (final s in a.journey.steps) s.kind], ['continue', 'lesson']);
    expect(a.lesson?.name, 'درس الجبر');
    final b = homeRoadFor(_home([_course(1, lesson: true)], suggest: {'id': 5, 'name_ar': 'ج', 'name_en': 'C'}), null)!;
    expect([for (final s in b.journey.steps) s.kind], ['continue', 'lesson', 'suggest']);
    expect(b.journey.steps.last.id, 5);
    expect(b.journey.next.id, 1);
  });

  test('two courses: today\'s road, no made-up station, the lesson tag on the current course', () {
    final r = homeRoadFor(_home([_course(1, lesson: true), _course(2)]), null)!;
    expect([for (final s in r.journey.steps) s.id], [1, 2]);
    expect(r.badgeIds, {1});
    expect(homeRoadFor(_home([_course(1), _course(2)]), null)!.badgeIds, isEmpty);
  });

  testWidgets('the road with a lesson and a suggestion fits every harness size', (tester) async {
    final r = homeRoadFor(_home([_course(1, lesson: true)], suggest: {'id': 5, 'name_ar': 'دورة الهندسة', 'name_en': 'Geometry'}), null)!;
    await expectNoLayoutErrors(
      tester,
      () => HomeRoadmapCard(journey: r.journey, badgeIds: r.badgeIds, lesson: r.lesson, onContinue: () {}),
    );
  });
}
