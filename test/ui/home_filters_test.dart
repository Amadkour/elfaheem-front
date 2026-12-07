// The student home's dashboard call (D-1326): it carries the remembered filters, so the catalogue's other courses (the
// search's suggestions) follow them. The home's filtered strip moved to the Explore page (v11 P5).
import 'dart:convert';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/category/model.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart' show kCourseFiltersKey;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

Map<String, dynamic> _course(int id) => {'id': id, 'name_ar': 'كورس $id', 'name_en': 'Course $id', 'fees': 100, 'type': 'live', 'is_enrolled': false, 'is_published': true};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeApi api;

  setUp(() {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({
      'course_filters_guest': jsonEncode({'country': 'EG', 'stage_id': 3}),
    });
    mockRequestPlugins();
    GuestState.instance.start();
    api = FakeApi({
      'GET /api/v1/teacher/student-dashboard': (_) => {
            'enrolled_courses': [
              [_course(1)],
              1
            ],
            'other_courses': [_course(2), _course(3)],
            'other_courses_total': 9,
            'categories': [],
            'best_teachers': {'items': []},
            'applied_filters': {'country': 'EG', 'stage_id': 3},
          },
    }, latency: const Duration(milliseconds: 1))
      ..install();
  });

  tearDown(() {
    api.uninstall();
    GuestState.instance.stop();
  });

  test('the dashboard call carries the remembered filters', () async {
    final p = HomeProvider(api: ApiClient());
    await p.fetchStudentDashboard();
    final call = api.calls.single;
    expect(call.path, '/api/v1/teacher/student-dashboard');
    expect(call.query['stage_id'], anyOf(3, '3'));
    expect(call.query.containsKey('level'), isFalse, reason: 'a guest never sends level=profile');
    expect(p.otherCourses, hasLength(2));
    p.dispose();
  });

  test('courses.filters off: nothing of the bar is sent', () async {
    final before = AppConfig.disableList;
    AppConfig.disableList = [kCourseFiltersKey];
    addTearDown(() => AppConfig.disableList = before);
    final p = HomeProvider(api: ApiClient());
    await p.fetchStudentDashboard();
    expect(api.calls.single.query.containsKey('stage_id'), isFalse);
    p.dispose();
  });

  test('the explorer card reads CourseResponse: title by language, the real type and teacher', () {
    // decoded as the network gives it (nested maps are Map<String, dynamic>)
    final j = jsonDecode(jsonEncode({
      ..._course(16),
      'name_ar': 'كيمياء',
      'name_en': '',
      'teacher': {'id': 3, 'name': 'Mona', 'created_at': '2026-11-01T10:00:00'},
    })) as Map<String, dynamic>;
    final m = CategoryCourseModel.fromJson(j);
    expect(m.title, 'كيمياء', reason: 'no English title: the Arabic one');
    AppConfig.lang = 'ar';
    expect(CategoryCourseModel.fromJson(j).title, 'كيمياء');
    final c = m.toCourseModel;
    expect(c.type, 'live');
    expect(c.titleAr, 'كيمياء');
    expect(m.instructorName, 'Mona');
  });
}
