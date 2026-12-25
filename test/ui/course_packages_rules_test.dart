import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('seats: recorded has none, home visits start at one, minus stops at the booked number', () {
    expect(PackageSeatRule.usesSeats('recorded'), isFalse);
    expect(PackageSeatRule.defaultSeats('recorded', null), isNull);
    expect(PackageSeatRule.defaultSeats('in_person', 'home'), 1);
    expect(PackageSeatRule.defaultSeats('live', null), 10);
    expect(PackageSeatRule.step(6, -1, booked: 5), 5);
    expect(PackageSeatRule.step(5, -1, booked: 5), 5);
    expect(PackageSeatRule.step(1, -1), 1);
    expect(PackageSeatRule.error('live', 0), isNotNull);
    expect(PackageSeatRule.error('live', 3, booked: 5), isNotNull);
    expect(PackageSeatRule.error('recorded', null), isNull);
  });

  test('the modes a course offers and the form\'s problems', () {
    final c = CourseBrief.fromJson({'id': 3, 'modes': ['live', 'bogus', 'in_person'], 'places': ['home']});
    expect(allowedPackageModes(c), ['live', 'in_person']);
    expect(c.placesFor('in_person'), ['home']);
    expect(const CourseBrief(id: 1).placesFor('in_person'), ['center']);
    final d = PackageDraft()..courseId = 3..mode = 'recorded'..title = 'Tajweed in 8';
    expect(packageFormErrors(d), isEmpty);
    expect((d..mode = 'live').toLinkedJson()['max_students'], 10);
    // D-3102: an open group also needs its weekly schedule
    expect(packageFormErrors(d..mode = 'live'..seats = null).keys, ['schedule', 'max_students']);
    expect(packageFormErrors(d..open = false).keys, ['max_students']);
    d.open = true;
    expect((d..mode = 'recorded').toLinkedJson().containsKey('max_students'), isFalse);
    expect(d.toLinkedJson().containsKey('subject'), isFalse);
  });
}
