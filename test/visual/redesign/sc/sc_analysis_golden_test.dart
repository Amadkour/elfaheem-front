// VISUAL review renders of every Stu2Analysis state (S11): the overview, one course (overview, attendance, exams,
// marks) and the full profile, over a fake API with a full Data Lab profile, at 390x844 and 1360x900, Arabic (English
// for the overview), light, Reduce motion ON. Into test/visual/redesign/sc/goldens/; compared by eye with
// D:/platform/redesign-ref/ref/student/155_* .. 160_*.
//
//   flutter test test/visual/redesign/sc/sc_analysis_golden_test.dart --update-goldens [--plain-name course]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_api.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_profile_screen.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_provider.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_screen.dart';
import 'package:flutter_education_app/features/analytics/student/student_course_analytics_screen.dart';
import 'package:flutter_education_app/features/attendance/analysis/student/student_attendance_model.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/attendance_model.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

Map<String, dynamic> _block(int id, String ar, String en, double progress, double att, int a, int h, double exams, List<List<Object>> ex, {int review = 0}) => {
      'course': {'id': id, 'title': _t(ar, en)},
      'progress': progress,
      'attendance': {'rate': att, 'attended': a, 'held': h},
      'exams': {
        'avg': exams,
        'items': [
          for (final e in ex) {'name': _t(e[0] as String, e[1] as String), 'best_percentage': e[2], 'attempts': 1, 'passed': (e[2] as num) >= 50},
        ],
      },
      'flags': {'review': review, 'read': 0},
      'columns': [
        {'key': 'progress', 'label': 'progress', 'data_type': 'number', 'kind': 'auto', 'max_value': 100, 'value': progress, 'class_avg': progress - 4},
        {'key': 'attendance', 'label': 'attendance', 'data_type': 'number', 'kind': 'auto', 'max_value': 100, 'value': att, 'class_avg': att - 3},
        {'key': 'exam_avg', 'label': 'exam_avg', 'data_type': 'number', 'kind': 'auto', 'max_value': 100, 'value': exams, 'class_avg': exams - 5},
        {'key': 'homework', 'label': _t('الواجبات', 'Homework'), 'data_type': 'number', 'kind': 'manual', 'max_value': 10, 'value': 8, 'class_avg': 7, 'visible_to_students': true},
        {'key': 'participation', 'label': _t('المشاركة', 'Participation'), 'data_type': 'number', 'kind': 'manual', 'max_value': 10, 'value': 9, 'class_avg': 7.5, 'visible_to_students': true},
        {'key': 'project', 'label': _t('المشروع', 'Project'), 'data_type': 'number', 'kind': 'manual', 'max_value': 20, 'value': 15, 'class_avg': 14, 'visible_to_students': true},
      ],
    };

DlProfile _profile() => DlProfile.fromJson({
      'student': {'id': 5, 'name': _t('فيصل العنزي', 'Faisal Alanazi')},
      'overall': {'progress': 62, 'attendance': 92, 'exam_avg': 86, 'review_flags': 9, 'read_flags': 0},
      'courses': [
        _block(12, 'الرياضيات', 'Maths', 64, 92, 14, 16, 88, [
          ['الدوال الأسية', 'Exponential functions', 88],
          ['اختبار الوحدة الثالثة', 'Unit 3 quiz', 94],
          ['الحركة الدائرية', 'Circular motion', 48],
          ['المتتابعات', 'Sequences', 76],
          ['اللوغاريتمات', 'Logarithms', 82],
        ], review: 9),
        _block(11, 'الفيزياء', 'Physics', 71, 95, 19, 20, 90, [['الحركة الدائرية', 'Circular motion', 48]]),
        _block(13, 'الإنجليزي', 'English', 81, 100, 12, 12, 94, [['Unit 3 Quiz', 'Unit 3 Quiz', 94]]),
        _block(14, 'الكيمياء', 'Chemistry', 32, 70, 7, 10, 60, [['الأحماض', 'Acids', 60]]),
      ],
    });

class _AnApi extends StudentAnalyticsApi {
  @override
  Future<List<EnrolledCourse>> fetchMyEnrollments() async => [
        EnrolledCourse(id: 12, title: _t('الرياضيات', 'Maths'), teacherName: _t('أ. ماجد الشهري', 'Mr Majed Alshehri'), progress: 64, sessionsCount: 18),
        EnrolledCourse(id: 11, title: _t('الفيزياء', 'Physics'), teacherName: _t('أ. فهد المطيري', 'Mr Fahad Almutairi'), progress: 71, sessionsCount: 14),
        EnrolledCourse(id: 13, title: _t('الإنجليزي', 'English'), progress: 81, sessionsCount: 12),
        EnrolledCourse(id: 14, title: _t('الكيمياء', 'Chemistry'), progress: 32, sessionsCount: 10),
      ];

  @override
  Future<DlProfile?> fetchMyProfile({int? courseId}) async => _profile();

  @override
  Future<List<FullAttendance>> fetchMyCourseAttendance(int courseId) async => [
        for (var i = 0; i < 16; i++)
          FullAttendance.fromJson({
            'session': {'id': 100 + i, 'name': _t('الحصة ${i + 1}', 'Session ${i + 1}'), 'scheduled_at': DateTime.utc(2026, 9, 6 + i * 3).toIso8601String(), 'type': 'live'},
            'students': [
              {'student_id': 5, 'student_name': 'x', 'is_attended': i != 4 && i != 11, 'join_date': DateTime.utc(2026, 9, 6 + i * 3, 16).toIso8601String()},
            ],
          }),
      ];

  @override
  Future<List<StudentExamSummary>> fetchMyExams({int? courseId}) async => [
        for (final (i, e) in [('الدوال الأسية', 'Exponential functions', 88.0), ('اختبار الوحدة الثالثة', 'Unit 3 quiz', 94.0), ('الحركة الدائرية', 'Circular motion', 48.0), ('المتتابعات', 'Sequences', 76.0), ('اللوغاريتمات', 'Logarithms', 82.0)].indexed)
          StudentExamSummary.fromJson({
            'id': i + 1,
            'name': _t(e.$1, e.$2),
            'course_id': 12,
            'course_name': _t('الرياضيات', 'Maths'),
            'start_date': DateTime.utc(2026, 10, 1 + i * 7).toIso8601String(),
            'duration': 45,
            'total_marks': 50,
            'passing_score': 25,
            'marks_obtained': e.$3 / 2,
            'percentage': e.$3,
            'passed': e.$3 >= 50,
            'attempted': true,
          }),
      ];
}

class _LabApi extends DataLabApi {
  @override
  Future<DlProfile> myProfile({int? courseId, required String lang}) async => _profile();
}

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    final sp = File('docs/v11-home/strings/new_s11.json');
    if (sp.existsSync()) {
      final j = jsonDecode(sp.readAsStringSync()) as Map<String, dynamic>;
      translation.addAll(j..remove('__edits__'));
    }
  });

  testWidgets('overview', (tester) async {
    await kitRender(
      tester,
      'sc_analysis_overview_full',
      () => ChangeNotifierProvider(create: (_) => StudentAnalyticsProvider(api: _AnApi()), child: const StudentAnalyticsScreen()),
      storage: storage,
      modes: const [false],
    );
  });

  testWidgets('course tabs', (tester) async {
    for (final (name, tab) in [('sc_analysis_course', 0), ('sc_analysis_course_att', 1), ('sc_analysis_course_exams', 2), ('sc_analysis_course_marks', 3)]) {
      await kitRender(
        tester,
        name,
        () => StudentCourseAnalyticsScreen(courseId: 12, courseTitle: _t('الرياضيات', 'Maths'), initialTab: tab, progress: 64, api: _AnApi()),
        storage: storage,
        modes: const [false],
        langs: const ['ar'],
      );
    }
  });

  testWidgets('profile', (tester) async {
    await kitRender(
      tester,
      'sc_analysis_profile',
      () => StudentAnalyticsProfileScreen.forStudent(api: _LabApi(), studentApi: _AnApi()),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
    );
  });

  testWidgets('profile one course', (tester) async {
    await kitRender(
      tester,
      'sc_analysis_profile_course',
      () => StudentAnalyticsProfileScreen.forStudent(courseId: 12, api: _LabApi(), studentApi: _AnApi()),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
    );
  });
}
