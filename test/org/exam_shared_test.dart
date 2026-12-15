import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = const [];
  });

  test('parse: course_ids, shared and titles', () {
    final i = parseSharedInfo({
      'course_ids': [5, 7, 9],
      'shared': true,
      'courses': [
        {'id': 7, 'title': 'B'},
        {'id': 5, 'title': 'A'},
      ],
    });
    expect(i.shared, isTrue);
    expect(i.homeId, 5);
    expect(i.total, 3);
    expect(i.ordered.map((c) => c.id).toList(), [5, 7]);
    expect(i.hidden, 1);
  });

  test('parse: a plain exam and a student item', () {
    expect(parseSharedInfo({'course_id': 3}).shared, isFalse);
    expect(parseSharedInfo(null).total, 0);
    final s = parseSharedInfo({'shared': true, 'shared_count': 4});
    expect([s.shared, s.total, s.hidden], [true, 4, 4]);
  });

  test('body: home first, no duplicates, nulls left out, capped', () {
    final b = sharedCoursesBody(homeId: 1, extraIds: [2, 1, 3, 2], links: [{'course_id': 2, 'session_id': null, 'gates_next': true}], confirmUnlink: true, expectedVersion: 4);
    expect(b['course_ids'], [1, 2, 3]);
    expect(b['links'], [{'course_id': 2, 'gates_next': true}]);
    expect(b['confirm_unlink'], true);
    expect(b['expected_version'], 4);
    expect(sharedCoursesBody(homeId: 1, extraIds: const []).containsKey('links'), isFalse);
    expect((sharedCoursesBody(homeId: 0, extraIds: List.generate(40, (i) => i + 1))['course_ids'] as List).length, kExamSharedMaxCourses);
  });

  test('toggle: home is locked and the cap holds', () {
    expect(toggleSharedCourse({1}, 1, 1).ids, {1});
    expect(toggleSharedCourse({1}, 1, 2).ids, {1, 2});
    expect(toggleSharedCourse({1, 2}, 1, 2).ids, {1});
    final r = toggleSharedCourse({1, 2}, 1, 3, max: 2);
    expect(r.ids, {1, 2});
    expect(r.atCap, isTrue);
  });

  test('every section 3 code has a text in both languages', () {
    const codes = [
      'bad_course_ids', 'shared_needs_course', 'too_many_courses', 'shared_no_entry', 'shared_online_only', 'course_not_in_org',
      'shared_course_in_progress', 'shared_course_has_attempts', 'shared_course_rights', 'shared_home_locked', 'course_required', 'course_not_linked',
    ];
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      for (final c in codes) {
        expect(examSharedCodeText(c), isNotEmpty, reason: '$c $lang');
      }
    }
    expect(examSharedCodeText('nope'), isNull);
    AppConfig.lang = 'ar';
    expect(examSharedCodeText('shared_course_has_attempts'), isNot(contains('كورس')));
  });

  test('switch and counts', () {
    expect(examSharedCoursesOn(), isTrue);
    AppConfig.disableList = const [kExamSharedCoursesKey];
    expect(examSharedCoursesOn(), isFalse);
    AppConfig.lang = 'en';
    expect(sharedCoursesCount(3), '3 courses');
    expect(sharedSheetTitle(1), 'Shared across 1 course');
  });
}
