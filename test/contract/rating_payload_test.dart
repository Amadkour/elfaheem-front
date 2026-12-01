// A public course page hides who rated (student_id null): the course must still parse (D-1929).
import 'package:flutter_education_app/utils/widget/rating_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a rating without student_id parses; a broken one is skipped', () {
    final s = RatingSummary.fromJson({
      'ratings': [
        {'id': 72, 'student_id': null, 'source_id': 8, 'type': 'COURSE', 'value': 5, 'review': null,
         'created_at': '2026-10-23T21:05:09.128254', 'reviewer_first_name': 'M'},
        'not a map',
      ],
      'total': 1,
      'average': 5.0,
    });
    expect(s.ratings.length, 1);
    expect(s.ratings.single.studentId, isNull);
    expect(s.ratings.single.value, 5);
  });
}
