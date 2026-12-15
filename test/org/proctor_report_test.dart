// The proctoring report's pure parts (B9): list parsing and sorting, filters, the timeline and the words.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _item(int id, int risk, {String state = 'in_progress', bool review = false, String? reason}) => {
      'attempt_id': id,
      'student_id': id + 100,
      'student': {'id': id + 100},
      'attempt_no': 1,
      'state': state,
      'risk_score': risk,
      'counts': {'leave': 2, 'no_face': 1},
      'lock_reason': reason,
      'needs_review': review,
      'photos': 1,
    };

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('the list is sorted by risk and filters work', () {
    final items = parseProctorAttempts({
      'items': [_item(1, 0), _item(2, 5, state: 'locked', reason: 'leave_timeout'), _item(3, 2, review: true)]
    });
    expect(items.map((i) => i.attemptId).toList(), [2, 3, 1]);
    expect(filterProctorAttempts(items, ProctorFilter.locked).map((i) => i.attemptId).toList(), [2]);
    expect(filterProctorAttempts(items, ProctorFilter.flagged).map((i) => i.attemptId).toList(), [2, 3]);
    expect(items.first.studentId, 102);
    expect(items.first.eventCount, 3);
  });

  test('the report parses rows in time order with evidence and the frozen settings', () {
    final rep = ProctorReport.fromJson({
      'attempt_id': 7,
      'state': 'locked',
      'risk_score': 4,
      'lock_reason': 'leave_timeout',
      'student': {'id': 9},
      'proctoring': {'leave': {'enabled': true, 'seconds': 10}},
      'timeline': [
        {'id': 2, 'kind': 'no_face', 'at': '2026-12-14T10:05:00', 'has_evidence': true, 'evidence_name': 'a.jpg', 'consequence': 'warn'},
        {'id': 1, 'kind': 'leave', 'at': '2026-12-14T10:00:00', 'has_evidence': false},
        {'id': 3, 'kind': 'note', 'at': '2026-12-14T10:09:00', 'meta': {'unlocked': true, 'reason': 'ok'}},
      ],
    });
    expect(rep.rows.map((r) => r.id).toList(), [1, 2, 3]);
    expect(rep.rows[1].photoReady, isTrue);
    expect(rep.rows[2].isUnlock, isTrue);
    expect(rep.photoCount, 1);
    expect(rep.studentId, 9);
    expect(rep.options.leave.enabled, isTrue);
    expect(rep.kindCounts, {'leave': 1, 'no_face': 1});
  });

  test('a purged photo and the kept-until day', () {
    final rep = ProctorReport.fromJson({
      'attempt_id': 7,
      'timeline': [
        {'id': 1, 'kind': 'no_face', 'at': '2026-12-14T10:05:00', 'has_evidence': false, 'meta': {'evidence_purged': true}},
        {'id': 2, 'kind': 'no_face', 'at': '2026-12-14T10:05:00', 'has_evidence': true, 'evidence_name': 'a.jpg'},
      ],
    });
    expect(rep.rows[0].photoReady, isFalse);
    expect(rep.rows[0].photoPurged, isTrue);
    expect(rep.rows[1].photoPurged, isFalse);
    expect(rep.rows[1].photoKeptUntil, DateTime.utc(2027, 2, 12, 10, 5));
  });

  test('words speak to the teacher, in both languages', () {
    expect(proctorTeacherLockReason('leave_timeout'), contains('student'));
    expect(proctorTeacherLockReason('policy:leave,no_face'), contains('Leaving the exam page'));
    expect(proctorTeacherLockReason(''), isNull);
    AppConfig.lang = 'ar';
    expect(proctorTeacherLockReason('leave_timeout'), contains('الطالب'));
    expect(proctorEventsText(2), 'حدثان');
  });
}
