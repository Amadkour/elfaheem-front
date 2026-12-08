// Redesign group P (parent): the CAST family (docs/redesign/CAST.md) on top of FakeApi, for the layout tests and the
// review renders — أحمد سعد العنزي and his children ريم (الثاني المتوسط, on track), فيصل (الثاني الثانوي, watch)
// and سارة (الرابع الابتدائي, waiting for the parent's consent). Times are relative to now, so "today" and "live"
// hold whenever the renders run.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_api.dart';

String _iso(DateTime d) => d.toUtc().toIso8601String();

DateTime get _now => DateTime.now().toUtc();

const paReem = 4, paFaisal = 5, paSara = 6;

Map<String, dynamic> paChildRow(int id) => switch (id) {
      paReem => {
          'id': paReem, 'name': 'ريم العنزي', 'image_url': null, 'is_active': true, 'linked_at': '2026-09-12T09:00:00Z',
          'grade_id': 21, 'grade_name': 'الصف الثاني المتوسط', 'created_by_me': false, 'claimed': true, 'needs_consent': false,
        },
      paFaisal => {
          'id': paFaisal, 'name': 'فيصل العنزي', 'image_url': null, 'is_active': true, 'linked_at': '2026-09-12T09:00:00Z',
          'grade_id': 31, 'grade_name': 'الصف الثاني الثانوي', 'created_by_me': true, 'claimed': true, 'needs_consent': false,
        },
      _ => {
          'id': paSara, 'name': 'سارة العنزي', 'image_url': null, 'is_active': true, 'linked_at': '2026-11-20T09:00:00Z',
          'grade_id': 13, 'grade_name': 'الصف الرابع الابتدائي', 'created_by_me': true, 'claimed': false, 'needs_consent': true,
        },
    };

Map<String, dynamic> _event(String id, String title, String sub, DateTime start, {String mode = 'online', String source = 'course_session'}) => {
      'id': id,
      'source': source,
      'title': title,
      'subtitle': sub,
      'starts_at': _iso(start),
      'ends_at': _iso(start.add(const Duration(minutes: 50))),
      'mode': mode,
      'course_id': 1,
    };

Map<String, dynamic> _pulse(String status, {required int rate, required double avg, int missingHw = 0, List<Map<String, dynamic>> insights = const []}) => {
      'status': status,
      'week': {
        'scheduled': 6, 'attended': (6 * rate / 100).round(), 'missed': rate >= 100 ? 0 : 1, 'rate': rate,
        'homework_due': 8, 'homework_missing': missingHw, 'homework_due_soon': 1, 'active_days': 5,
      },
      'attendance_trend': [for (final r in [88, 92, 100, 84, 96, rate]) {'rate': r}],
      'grades': {
        'avg': avg, 'prev_avg': avg - 4, 'class_avg': 74.0, 'mine_vs_class': avg, 'count': 6, 'failed': 0,
        'trend': [for (final r in [78, 82, 80, 84, 85, avg]) {'avg': r}],
      },
      'subjects': [
        {'course_id': 1, 'name_ar': 'الرياضيات، مجموعة أ', 'name_en': 'Maths, group A', 'progress': 84.0, 'avg': 92.0, 'class_avg': 78.0, 'missed': 0, 'tone': 'strength', 'teacher': {'id': 31, 'name': 'أ. ماجد الشهري'}},
        {'course_id': 2, 'name_ar': 'العلوم', 'name_en': 'Science', 'progress': 61.0, 'avg': 71.0, 'class_avg': 75.0, 'missed': 1, 'tone': 'focus', 'teacher': {'id': 32, 'name': 'أ. فهد المطيري'}},
        {'course_id': 3, 'name_ar': 'الإنجليزي', 'name_en': 'English', 'progress': 77.0, 'avg': 90.0, 'class_avg': 78.0, 'missed': 0, 'tone': 'strength', 'teacher': {'id': 33, 'name': 'أ. خالد العتيبي'}},
        {'course_id': 4, 'name_ar': 'لغتي', 'name_en': 'Arabic', 'progress': 50.0, 'avg': 82.0, 'class_avg': 80.0, 'missed': 0, 'tone': 'steady', 'teacher': {'id': 34, 'name': 'أ. لطيفة الزهراني'}},
      ],
      'upcoming': [
        _event('u1', 'الرياضيات، مجموعة أ', 'أ. ماجد الشهري', _now.add(const Duration(hours: 2))),
        _event('u2', 'الإنجليزي', 'أ. خالد العتيبي', _now.add(const Duration(days: 1))),
        _event('u3', 'اختبار الرياضيات «المعادلات»', '', _now.add(const Duration(days: 4)), source: 'exam'),
        _event('u4', 'العلوم', 'أ. فهد المطيري', _now.add(const Duration(days: 5))),
      ],
      'roadmap': {'field': {'name_ar': 'العلوم', 'name_en': 'Science'}, 'done': 2, 'total': 5, 'next': {'name_ar': 'العلوم المتقدمة', 'name_en': 'Advanced science', 'progress': 0}},
      'insights': insights,
      'teachers': [
        {'id': 31, 'name': 'أ. ماجد الشهري', 'course_id': 1, 'course_ar': 'الرياضيات، مجموعة أ', 'course_en': 'Maths, group A'},
        {'id': 32, 'name': 'أ. فهد المطيري', 'course_id': 2, 'course_ar': 'العلوم', 'course_en': 'Science'},
        {'id': 33, 'name': 'أ. خالد العتيبي', 'course_id': 3, 'course_ar': 'الإنجليزي', 'course_en': 'English'},
      ],
    };

/// GET /api/v1/parent/overview: three children ([kids] = how many of them).
Map<String, dynamic> paOverview({int kids = 3, bool pulse = true}) {
  final today = _now;
  final reem = {
    'child': paChildRow(paReem),
    'today_sessions': [
      _event('s1', 'الرياضيات، مجموعة أ', 'أ. ماجد الشهري', today.subtract(const Duration(minutes: 10))),
      _event('s2', 'الإنجليزي', 'أ. خالد العتيبي', today.add(const Duration(hours: 3))),
    ],
    'attendance_pct_30d': 92,
    'latest_marks': [
      {'exam_id': 11, 'exam': 'اختبار الكسور', 'course_ar': 'الرياضيات', 'course_en': 'Maths', 'percentage': 92.0, 'passed': true, 'submitted_at': _iso(today.subtract(const Duration(days: 3)))},
      {'exam_id': 13, 'exam': 'اختبار قصير ٢', 'course_ar': 'العلوم', 'course_en': 'Science', 'percentage': 78.0, 'passed': true, 'submitted_at': _iso(today.subtract(const Duration(days: 7)))},
      {'exam_id': 12, 'exam': 'Unit 5 quiz', 'course_ar': 'الإنجليزي', 'course_en': 'English', 'percentage': 95.0, 'passed': true, 'submitted_at': _iso(today.subtract(const Duration(days: 8)))},
    ],
    'open_alerts': 2,
    'next_exam': {'id': 2, 'name': 'اختبار الرياضيات «المعادلات»', 'starts_at': _iso(today.add(const Duration(days: 4))), 'source': 'course'},
    'courses': 4,
    if (pulse)
      'pulse': _pulse('on_track', rate: 92, avg: 86, missingHw: 1, insights: [
        {'code': 'homework_missing', 'level': 'warn', 'params': {'count': 1}, 'action': {'kind': 'message_teacher', 'course_id': 2}},
        {'code': 'exam_soon', 'level': 'info', 'params': {'title': 'اختبار الرياضيات «المعادلات»', 'at': _iso(today.add(const Duration(days: 4)))}, 'action': {'kind': 'open_report'}},
        {'code': 'above_class', 'level': 'good', 'params': {'delta': 12}, 'action': null},
        {'code': 'open_alerts', 'level': 'info', 'params': {'count': 2}, 'action': {'kind': 'open_alerts'}},
      ]),
  };
  final faisal = {
    'child': paChildRow(paFaisal),
    'today_sessions': [
      _event('s3', 'الفيزياء ١، فردي', 'أ. فهد المطيري', today.add(const Duration(hours: 4))),
    ],
    'attendance_pct_30d': 81,
    'latest_marks': [
      {'exam_id': 21, 'exam': 'اختبار الوحدة ٢', 'course_ar': 'الفيزياء', 'course_en': 'Physics', 'percentage': 48.0, 'passed': false},
    ],
    'open_alerts': 3,
    'next_exam': null,
    'courses': 3,
    if (pulse)
      'pulse': _pulse('watch', rate: 81, avg: 61, missingHw: 2, insights: [
        {'code': 'failed_exams', 'level': 'warn', 'params': {'count': 1}, 'action': {'kind': 'message_teacher', 'course_id': 2}},
      ]),
  };
  final sara = {
    'child': paChildRow(paSara),
    'today_sessions': [],
    'attendance_pct_30d': null,
    'latest_marks': [],
    'open_alerts': 0,
    'next_exam': null,
    'courses': 2,
    if (pulse) 'pulse': {'status': 'quiet'},
  };
  return {
    'now': _iso(today),
    'timezone': 'Africa/Cairo',
    'children': [reem, faisal, sara].take(kids).toList(),
    'alerts_total': kids == 0 ? 0 : 4,
    'requests': [if (kids == 0) {'id': 1, 'status': 'pending'}],
    'link_config': {'mode': 'easy'},
  };
}

Map<String, dynamic> paProfile(int id) => {
      'student': {'id': id, 'name': paChildRow(id)['name']},
      'overall': {
        paReem: {'progress': 72, 'attendance': 92, 'exam_avg': 86},
        paFaisal: {'progress': 54, 'attendance': 71, 'exam_avg': 64},
      }[id] ?? {'progress': 35, 'attendance': 100, 'exam_avg': 88},
      'courses': [
        {
          'course': {'id': 1, 'title': 'الرياضيات، مجموعة أ'},
          'progress': 84, 'attendance': {'rate': 88, 'attended': 22, 'held': 25},
          'exams': {'avg': 92, 'items': [{'name': 'اختبار الكسور', 'best_percentage': 92, 'attempts': 1, 'passed': true}]},
          'columns': [
            {'key': 'progress', 'label': 'التقدم', 'kind': 'builtin', 'value': 84, 'class_avg': 70},
            {'key': 'attendance', 'label': 'الحضور', 'kind': 'builtin', 'value': 88, 'class_avg': 81},
            {'key': 'exam_avg', 'label': 'الاختبارات', 'kind': 'builtin', 'value': 92, 'class_avg': 78},
            {'key': 'c1', 'label': 'اختبار الكسور', 'kind': 'manual', 'value': 23, 'max_value': 25},
            {'key': 'c2', 'label': 'مشاركة', 'kind': 'manual', 'value': 9, 'max_value': 10},
          ],
          'parent': {
            'homework': {'done': 7, 'total': 8},
            'enrolled_at': '2026-09-01T09:00:00Z', 'ends_at': '2026-12-31T09:00:00Z',
          },
        },
        {
          'course': {'id': 2, 'title': 'العلوم'},
          'progress': 61, 'attendance': {'rate': 90, 'attended': 18, 'held': 20},
          'exams': {'avg': 71, 'items': []},
          'columns': [
            {'key': 'progress', 'label': 'التقدم', 'kind': 'builtin', 'value': 61, 'class_avg': 66},
            {'key': 'attendance', 'label': 'الحضور', 'kind': 'builtin', 'value': 90, 'class_avg': 80},
            {'key': 'exam_avg', 'label': 'الاختبارات', 'kind': 'builtin', 'value': 71, 'class_avg': 74},
            {'key': 'c3', 'label': 'اختبار قصير ٣', 'kind': 'manual', 'value': 14, 'max_value': 20},
          ],
        },
        {
          'course': {'id': 3, 'title': 'الإنجليزي'},
          'progress': 77, 'attendance': {'rate': 100, 'attended': 12, 'held': 12},
          'exams': {'avg': 90, 'items': []},
          'columns': [],
        },
      ],
      'withdrawn': [{'name': 'الكيمياء التمهيدية', 'left_at': '2026-10-12T09:00:00Z', 'reason': 'تعارض مع موعد دورة ثانية'}],
    };

/// GET /parent/children/{id}/games (with the optional day by day figures, need_conf2.md).
Map<String, dynamic> paGames() => {
      'student': {'id': paReem, 'name': 'ريم العنزي'},
      'summary': {
        'minutes_7d': 200, 'finished_7d': 14, 'minutes_30d': 730, 'finished_30d': 49, 'prev_minutes_7d': 240, 'prev_minutes_30d': 700,
        'days': [
          for (var i = 29; i >= 0; i--)
            {'date': _iso(_now.subtract(Duration(days: i))).substring(0, 10), 'minutes': const [20, 35, 15, 45, 25, 40, 20][(29 - i) % 7]},
        ],
        'by_subject': [
          {'name_ar': 'الرياضيات', 'name_en': 'Maths', 'finished': 6},
          {'name_ar': 'العلوم', 'name_en': 'Science', 'finished': 5},
          {'name_ar': 'الإنجليزي', 'name_en': 'English', 'finished': 3},
        ],
      },
      'totals': {'rounds': 92, 'wins': 60, 'stars': 180},
    };

/// GET /parent/children/{id}/quran/progress: juz 28 to 30 known, half of 27.
Map<String, dynamic> paQuran() {
  final meta = jsonDecode(File('test/fixtures/quran_meta.json').readAsStringSync()) as Map<String, dynamic>;
  return {
    'surahs': [
      for (final m in (meta['surahs'] as List).cast<Map<String, dynamic>>())
        if ((m['number'] as int) >= 55)
          {'surah': m['number'], 'memorized_ayahs': (m['number'] as int) >= 58 ? m['ayahs'] : (m['ayahs'] as int) ~/ 2, 'total_ayahs': m['ayahs']},
    ],
    'juz': [{'juz': 30, 'percent': 100}, {'juz': 29, 'percent': 100}, {'juz': 28, 'percent': 100}, {'juz': 27, 'percent': 50}],
    'recent': [
      {'id': 1, 'surah': 55, 'from_ayah': 1, 'to_ayah': 25, 'kind': 'memorization', 'grade': 5, 'recorded_at': _iso(_now.subtract(const Duration(days: 1)))},
      {'id': 2, 'surah': 67, 'from_ayah': 1, 'to_ayah': 30, 'kind': 'revision', 'grade': 4, 'recorded_at': _iso(_now.subtract(const Duration(days: 3)))},
      {'id': 3, 'surah': 56, 'from_ayah': 1, 'to_ayah': 40, 'kind': 'memorization', 'grade': 4, 'recorded_at': _iso(_now.subtract(const Duration(days: 5)))},
      {'id': 4, 'surah': 78, 'from_ayah': 1, 'to_ayah': 40, 'kind': 'revision', 'grade': 5, 'recorded_at': _iso(_now.subtract(const Duration(days: 8)))},
    ],
    'memorized_total': 520,
    'recitation_days': 24,
    'recitation_days_30d': 9,
    'total_ayahs': 6236,
  };
}

/// GET /parent/children/{id}/nahw.
Map<String, dynamic> paNahw() {
  Map<String, dynamic> level(int id, String ar, String en, List<(String, int)> lessons) => {
        'id': id, 'key': 'l$id', 'title_ar': ar, 'title_en': en,
        'lessons': [
          for (final (i, l) in lessons.indexed)
            {
              'id': id * 10 + i, 'level_id': id, 'title_ar': l.$1, 'title_en': l.$1, 'exercise_count': 10,
              'progress': l.$2 == 0 ? null : {'lesson_id': id * 10 + i, 'best_score': l.$2, 'max_score': 10, 'attempts': 2, 'completed': l.$2 >= 8},
            },
        ],
      };
  return {
    'levels': [
      level(1, 'المستوى الأول', 'Level one', const [('أقسام الكلمة', 10), ('الفعل وأنواعه', 9), ('المبتدأ والخبر', 8), ('الفاعل', 9)]),
      level(2, 'المستوى الثاني', 'Level two', const [('المفعول به', 9), ('كان وأخواتها', 6), ('إن وأخواتها', 0), ('حروف الجر', 0)]),
      level(3, 'المستوى الثالث', 'Level three', const [('الحال', 0), ('التمييز', 0), ('البدل', 0)]),
    ],
  };
}

Map<String, dynamic> _alert(String key, String prio, int child, String type, Duration ago, {bool unread = true}) => {
      'key': key,
      'type': type,
      'priority': prio,
      'unread': unread,
      'status': unread ? 'unread' : 'read',
      'at': _iso(_now.subtract(ago)),
      'child': {'id': child, 'name': paChildRow(child)['name']},
      'params': {'pct': 48, 'exam': 'اختبار الوحدة ٢', 'course_ar': 'الفيزياء', 'course_en': 'Physics', 'title': 'الروابط', 'session': 'الروابط', 'avg': 70, 'days': 3, 'pass': 50},
    };

Map<String, dynamic> paAlerts() => {
      'items': [
        _alert('a1', 'high', paFaisal, 'failed_exam', const Duration(hours: 2)),
        _alert('a2', 'high', paFaisal, 'missed_session', const Duration(hours: 3)),
        _alert('a3', 'medium', paReem, 'missing_homework', const Duration(days: 1)),
        _alert('a4', 'medium', paReem, 'score_drop', const Duration(days: 2), unread: false),
        _alert('a5', 'medium', paFaisal, 'missing_homework', const Duration(days: 3), unread: false),
        _alert('a6', 'low', paReem, 'inactive', const Duration(days: 4), unread: false),
        _alert('a7', 'low', paFaisal, 'inactive', const Duration(days: 6)),
      ],
    };

/// One period of GET /api/v1/parent/reports for a child.
Map<String, dynamic> paReport({int score = 86, String tier = 'excellent'}) => {
      'start': '2026-11-22',
      'end': '2026-11-28',
      'days': List.generate(7, (i) => '2026-11-${22 + i}'),
      'summary': {
        'study_minutes': 400, 'active_days': 5, 'exams_avg_percentage': 86, 'exams_taken': 3, 'exams_passed': 3,
        'assignments_submitted': 7, 'materials_completed': 6, 'videos_completed': 4, 'weak_questions_open': 2,
        'certificates_earned': 1, 'sessions_attended': 6,
      },
      'previous_summary': {
        'study_minutes': 360, 'active_days': 4, 'exams_avg_percentage': 82, 'materials_completed': 4, 'videos_completed': 3, 'score': score - 3, 'attendance_rate': 87,
      },
      'score': {
        'value': score,
        'tier': tier,
        'components': [
          {'key': 'attendance', 'value': 92, 'weight': 35},
          {'key': 'consistency', 'value': 88, 'weight': 20},
          {'key': 'performance', 'value': 86, 'weight': 30},
          {'key': 'homework', 'value': 75, 'weight': 15},
        ],
      },
      'attendance': {
        'rate': 92, 'scheduled': 6, 'attended': 6, 'late_count': 0, 'avg_late_minutes': 0, 'short_stays': 0,
        'avg_presence_percentage': 96,
        'missed': [{'session': 'النسبة والتناسب', 'course_ar': 'الرياضيات', 'course_en': 'Maths', 'course_id': 1, 'at': _iso(_now.subtract(const Duration(days: 6)))}],
      },
      'homework': {'due': 8, 'on_time': 7, 'late': 0, 'missing': 1},
      'behavior': {
        'time_of_day': {'morning': 1, 'afternoon': 4, 'evening': 6, 'night': 1},
        'peak_slot': 'evening', 'days_since_last_activity': 0, 'weekday': [2, 3, 1, 2, 0, 1, 3], 'week_start': 6,
        'streak': 5, 'longest_streak': 9,
      },
      'trend': {
        'unit': 'day',
        'points': [for (var i = 0; i < 7; i++) {'label': '2026-11-${22 + i}', 'minutes': 40 + i * 8, 'activities': 2 + i % 3}],
      },
      'insights': [
        {'code': 'streak', 'level': 'good', 'params': {'days': 5}},
        {'code': 'stays_full', 'level': 'good', 'params': {'pct': 96}},
        {'code': 'exam_up', 'level': 'good', 'params': {'delta': 4, 'avg': 86}},
      ],
      'courses': [
        {'course_id': 1, 'name_ar': 'الرياضيات، مجموعة أ', 'name_en': 'Maths, group A', 'progress': 84, 'sessions': 2, 'minutes': 100, 'exam_avg': 92, 'missed': 0},
        {'course_id': 2, 'name_ar': 'العلوم', 'name_en': 'Science', 'progress': 61, 'sessions': 2, 'minutes': 100, 'exam_avg': 71, 'missed': 0},
      ],
      'exams': [
        {'exam': 'اختبار الكسور', 'course_ar': 'الرياضيات', 'course_en': 'Maths', 'course_id': 1, 'percentage': 92, 'passed': true, 'at': _iso(_now.subtract(const Duration(days: 2)))},
      ],
      'attendance_log': [
        {'session': 'المعادلات الخطية', 'course_ar': 'الرياضيات', 'course_en': 'Maths', 'course_id': 1, 'minutes': 45, 'at': _iso(_now.subtract(const Duration(days: 1)))},
        {'session': 'الأعداد النسبية', 'course_ar': 'الرياضيات', 'course_en': 'Maths', 'course_id': 1, 'minutes': 42, 'at': _iso(_now.subtract(const Duration(days: 8)))},
      ],
      'assignments': [
        {'title': 'واجب الخلية ووظائفها', 'at': _iso(_now.subtract(const Duration(days: 2))), 'marks': null, 'total': 10},
      ],
    };

Map<String, dynamic> _reportChild(int id, int score, String tier) => {
      'student': {'id': id, 'name': paChildRow(id)['name']},
      'daily': paReport(score: score, tier: tier),
      'weekly': paReport(score: score, tier: tier),
      'monthly': paReport(score: score, tier: tier),
    };

Map<String, dynamic> paReports() => {
      'children': [_reportChild(paReem, 86, 'excellent'), _reportChild(paFaisal, 61, 'fair'), _reportChild(paSara, 40, 'attention')],
    };

/// GET /api/v1/edu/catalog?country=SA: two stages of the Saudi curriculum, enough for the child form.
Map<String, dynamic> paCatalog() => {
      'country': 'SA',
      'stages': [
        {'id': 1, 'key': 'primary', 'name_ar': 'ابتدائي', 'name_en': 'Primary', 'grades': [
          for (final (i, n) in ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس'].indexed)
            {'id': 10 + i, 'name_ar': 'الصف $n الابتدائي', 'name_en': 'Grade ${i + 1}', 'order': i, 'subject_ids': [100, 101, 102, 103, 104, 105]},
        ]},
        {'id': 2, 'key': 'intermediate', 'name_ar': 'متوسط', 'name_en': 'Intermediate', 'grades': [
          for (final (i, n) in ['الأول', 'الثاني', 'الثالث'].indexed)
            {'id': 20 + i, 'name_ar': 'الصف $n المتوسط', 'name_en': 'Grade ${i + 7}', 'order': i, 'subject_ids': [100, 101, 102, 103, 104, 105]},
        ]},
        {'id': 3, 'key': 'secondary', 'name_ar': 'ثانوي', 'name_en': 'Secondary', 'grades': [
          for (final (i, n) in ['الأول', 'الثاني', 'الثالث'].indexed)
            {'id': 30 + i, 'name_ar': 'الصف $n الثانوي', 'name_en': 'Grade ${i + 10}', 'order': i, 'subject_ids': [100, 101, 102, 103, 104, 105]},
        ]},
      ],
      'subjects': [
        for (final (i, s) in [('math', 'الرياضيات', 'Maths'), ('science', 'العلوم', 'Science'), ('english', 'الإنجليزي', 'English'), ('arabic', 'لغتي', 'Arabic'), ('social', 'الدراسات الاجتماعية', 'Social studies'), ('digital', 'المهارات الرقمية', 'Digital skills')].indexed)
          {'id': 100 + i, 'key': s.$1, 'name_ar': s.$2, 'name_en': s.$3, 'grade_ids': [10, 11, 12, 13, 14, 15, 20, 21, 22, 30, 31, 32]},
      ],
    };

/// The parent's routes.
Map<String, FakeHandler> paRoutes({int kids = 3, bool pulse = true}) => {
      'GET /api/v1/parent/overview': (_) => paOverview(kids: kids, pulse: pulse),
      'GET /api/v1/parent/children': (_) => [for (final id in [paReem, paFaisal, paSara].take(kids)) paChildRow(id)],
      for (final id in [paReem, paFaisal, paSara]) 'GET /api/v1/parent/children/$id/profile': (_) => paProfile(id),
      for (final id in [paReem, paFaisal, paSara]) 'GET /api/v1/parent/children/$id/report': (_) => _reportChild(id, 86, 'excellent'),
      for (final id in [paReem, paFaisal, paSara])
        'GET /api/v1/parent/children/$id/login-code': (_) => id == paSara ? {'active': true, 'expires_at': _iso(_now.add(const Duration(hours: 40))), 'seconds_left': 144000} : {'active': false},
      for (final id in [paReem, paFaisal]) ...{
        'GET /api/v1/parent/children/$id/games': (_) => paGames(),
        'GET /api/v1/parent/children/$id/quran/progress': (_) => paQuran(),
        'GET /api/v1/parent/children/$id/nahw': (_) => paNahw(),
      },
      'GET /api/v1/parent/children/$paSara/games': (_) => const FakeResponse(403, {'detail': {'code': 'consent_required', 'message': 'Consent required'}}),
      'GET /api/v1/quran/meta': (_) => jsonDecode(File('test/fixtures/quran_meta.json').readAsStringSync()),
      'POST /api/v1/parent/children': (_) => {
            'child': {'id': 9, 'name': 'فيصل العنزي', 'first_name': 'فيصل', 'last_name': 'العنزي', 'username': 'faisal.alanazi', 'grade_name_ar': 'الصف الثاني الثانوي', 'grade_name_en': 'Grade 11', 'created_by_me': true, 'claimed': false},
            'login_code': {'code': '482917', 'code_display': '482 917', 'expires_at': _iso(_now.add(const Duration(hours: 48))), 'ttl_seconds': 172800, 'share_text_ar': 'كود دخول فيصل: 482 917', 'share_text_en': "Faisal's sign-in code: 482 917"},
          },
      'GET /api/v1/parent/link/config': (_) => {'mode': 'easy', 'fields': [], 'documents': []},
      'GET /api/v1/parent/link/requests': (_) => [if (kids == 0) {'id': 1, 'status': 'pending', 'student_name': 'نوف العنزي', 'created_at': _iso(_now.subtract(const Duration(days: 1)))}],
      'GET /api/v1/parent/alerts': (_) => paAlerts(),
      'GET /api/v1/parent/reports': (_) => paReports(),
      'GET /api/v1/org/parent/children': (_) => {'children': []},
      'GET /api/v1/my-payments': (_) => {
            'items': [
              {'id': 1191, 'student_id': 3, 'course_id': 1, 'amount': 449, 'status': 'completed', 'payment_method': 'mada', 'transaction_id': 'TX-88213', 'meta_data': {'currency': 'EGP'}, 'paid_at': _iso(_now.subtract(const Duration(days: 6))), 'created_at': _iso(_now.subtract(const Duration(days: 6)))},
              {'id': 1184, 'student_id': 3, 'course_id': 3, 'amount': 199, 'status': 'completed', 'payment_method': 'card', 'meta_data': {'currency': 'EGP'}, 'paid_at': _iso(_now.subtract(const Duration(days: 11))), 'created_at': _iso(_now.subtract(const Duration(days: 11)))},
              {'id': 1172, 'student_id': 3, 'course_id': 2, 'amount': 199, 'status': 'pending', 'payment_method': 'bank_transfer', 'meta_data': {'currency': 'EGP'}, 'created_at': _iso(_now.subtract(const Duration(days: 2)))},
            ],
            'total': 3,
          },
      'GET /api/v1/edu/countries': (_) => [
            {'code': 'SA', 'name_ar': 'السعودية', 'name_en': 'Saudi Arabia', 'default': true},
            {'code': 'KW', 'name_ar': 'الكويت', 'name_en': 'Kuwait'},
            {'code': 'AE', 'name_ar': 'الإمارات', 'name_en': 'UAE'},
          ],
      'GET /api/v1/booking/options': (_) => {
            'subject': {'id': 104, 'name_ar': 'الدراسات الاجتماعية', 'name_en': 'Social studies'},
            'class_minutes': 50, 'group_size': {'min': 5, 'max': 10}, 'currency': 'EGP', 'price_period': 'month',
            'modes': [{'key': 'remote', 'available': true}, {'key': 'in_person', 'available': false, 'reason': 'no_centre_here'}],
            'kinds': [{'key': 'group', 'available': true, 'prices': {'remote': 199}}, {'key': 'individual', 'available': true, 'prices': {'remote': 449}}],
          },
      'GET /api/v1/edu/catalog': (_) => paCatalog(),
      'GET /api/v1/notifications': (_) => {'items': [], 'unread': 5},
    };

Future<MyAuthProvider> paSetUp(FakeApi api) async {
  SharedPreferences.setMockInitialValues({});
  mockRequestPlugins();
  final storage = await StorageService.getInstance();
  await storage.saveUser({'id': 3, 'name': 'أحمد سعد العنزي', 'gmail': 'ahmed.alenezi@example.test', 'phone': '+966554127781', 'role': 'parent'});
  api.install();
  addTearDown(api.uninstall);
  return MyAuthProvider(storage: storage)..loadCachedUser();
}

FakeApi paApi({int kids = 3, bool pulse = true, Map<String, FakeHandler>? extra}) => FakeApi(
      {...paRoutes(kids: kids, pulse: pulse), ...?extra},
      latency: kDebugMode ? const Duration(milliseconds: 10) : Duration.zero,
      fallback: (_) => const <String, dynamic>{},
    );

/// The parent's chats (Pa2Shared `screen=chats`): the teachers of each child, then support.
Map<String, dynamic> paChats() {
  Map<String, dynamic> c(int id, String name, String role, String body, String at, {int? kid, String? kidName, int unread = 0}) => {
        'id': id,
        'kind': 'direct',
        'peer': {'id': 60 + id, 'name': name, 'role': role},
        'child': kid == null ? null : {'id': kid, 'name': kidName, 'role': 'student'},
        'online': false,
        'unread': unread,
        'pinned': false,
        'last_message': {'id': id * 10, 'kind': 'text', 'body': body, 'sender_id': 60 + id, 'sender_name': name, 'created_at': at},
        'last_message_at': at,
      };
  return {
    'items': [
      c(1, 'أ. نورة القحطاني', 'teacher', 'حسنًا، سأرسل لك ملخص الدرس غدًا.', '2026-11-24T13:12:00', kid: paReem, kidName: 'ريم العنزي'),
      c(2, 'أ. ماجد الشهري', 'teacher', 'يحتاج فيصل إلى مراجعة الوحدة الثانية قبل الاختبار.', '2026-11-24T10:05:00', kid: paFaisal, kidName: 'فيصل العنزي', unread: 2),
      c(3, 'د. سلمى الغامدي', 'teacher', 'وصلني الواجب، شكرًا لك.', '2026-11-23T16:00:00', kid: paReem, kidName: 'ريم العنزي'),
      c(4, 'أ. منيرة السبيعي', 'teacher', 'تسميع سارة اليوم ممتاز.', '2026-11-22T15:30:00', kid: paSara, kidName: 'سارة العنزي'),
      c(5, 'الدعم', 'admin', 'حُلّت شكواك عن حصة سارة.', '2026-11-21T11:00:00'),
    ],
    'has_more': false,
    'total': 5,
    'filters': {'roles': ['teacher'], 'courses': const []},
    'requests': {'count': 0},
  };
}

/// The parent's notifications: three about a child, one about a payment.
Map<String, dynamic> paNotifications() {
  final now = DateTime.now().toUtc();
  Map<String, dynamic> n(int id, String title, String body, String type, String related, int relatedId, {bool read = false, int hours = 1}) => {
        'id': id,
        'title': title,
        'message': body,
        'body': body,
        'type': type,
        'related_type': related,
        'related_id': relatedId,
        'is_read': read,
        'created_at': now.subtract(Duration(hours: hours)).toIso8601String().replaceAll('Z', ''),
      };
  return {
    'items': [
      n(1, 'يحتاج فيصل إلى متابعة في الفيزياء', 'درجته ٤٨٪ في «اختبار الوحدة ٢».', 'course_nudge_parent', 'parent_child', paFaisal, hours: 0),
      n(2, 'ريم بين المتصدرين', 'المركز الثاني في ألعاب الرياضيات.', 'games_champion', 'parent_child', paReem, hours: 0),
      n(3, 'ردّ الدعم على شكواك', 'حُلّت شكواك رقم ٢١٨.', 'complaint_reply', 'complaint', 218, read: true, hours: 26),
      n(4, 'وصلتنا دفعتك', 'الفيزياء ١ لفيصل.', 'payment_success', 'payment', 9, read: true, hours: 27),
    ],
    'total': 4,
    'unread': 2,
  };
}
