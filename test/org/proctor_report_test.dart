// The proctoring report's pure parts (B9): list parsing and sorting, filters, the timeline and the words.
import 'package:flutter/material.dart';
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

  test('an older engine without companion keys shows nothing new', () {
    final item = parseProctorAttempts({'items': [_item(1, 0)]}).single;
    expect(item.companion, isNull);
    final rep = ProctorReport.fromJson({'attempt_id': 1, 'timeline': [
      {'id': 1, 'kind': 'companion_lost', 'at': '2026-12-14T10:00:00'},
    ]});
    expect(rep.companion, isNull);
    expect(rep.companionLostSeconds, 0);
  });

  test('the phone as camera: the badge flag, drops, handoffs and the phone label', () {
    final items = parseProctorAttempts({'items': [
      {..._item(1, 0), 'companion': {'used': true, 'sources': ['camera'], 'drops': 2, 'phone_label': 'Safari · iPhone'}, 'handoffs': 0},
      {..._item(2, 0), 'companion': {'used': false, 'sources': [], 'drops': 0, 'phone_label': null}, 'handoffs': 0},
    ]});
    final byId = {for (final i in items) i.attemptId: i};
    expect(byId[1]!.companion!.used, isTrue);
    expect(byId[1]!.companion!.camera, isTrue);
    expect(byId[1]!.companion!.drops, 2);
    expect(byId[1]!.companion!.phoneLabel, 'Safari · iPhone');
    expect(byId[2]!.companion!.used, isFalse);
    expect(proctorCompanionBadgeText(byId[1]!.companion!), 'Camera from the phone');
    AppConfig.lang = 'ar';
    expect(proctorCompanionBadgeText(byId[1]!.companion!), 'الكاميرا من هاتف الطالب');
  });

  test('the lost time comes from the timeline: a back note carries its length, an open loss keeps its last seconds', () {
    final rep = ProctorReport.fromJson({
      'attempt_id': 5,
      'companion': {'used': true, 'sources': ['camera', 'mic'], 'drops': 2, 'phone_label': null},
      'handoffs': 1,
      'timeline': [
        {'id': 1, 'kind': 'companion_lost', 'at': '2026-12-14T10:00:00', 'meta': {'seconds': 25, 'grace_seconds': 20}},
        {'id': 2, 'kind': 'note', 'at': '2026-12-14T10:01:00', 'meta': {'companion_back': true, 'seconds': 40}},
        {'id': 3, 'kind': 'companion_lost', 'at': '2026-12-14T10:05:00', 'meta': {'seconds': 30}},
        {'id': 4, 'kind': 'companion_lost', 'at': '2026-12-14T10:06:00', 'meta': {'ended': true, 'reason': 'closed'}},
        {'id': 5, 'kind': 'note', 'at': '2026-12-14T10:07:00', 'meta': {'companion_unknown': true}},
      ],
    });
    expect(rep.companion!.handoffs, 1);
    expect(rep.companion!.sources, ['camera', 'mic']);
    expect(rep.companionLostSeconds, 70);
    expect(proctorCompanionLossText(2, 70, 1), '2 drops • Out of reach for 70 seconds • Moved to a phone once');
    expect(proctorCompanionLossText(0, 0, 0), '');
    expect(ProctorReport.fromJson({'attempt_id': 6, 'timeline': [
      {'id': 1, 'kind': 'companion_lost', 'meta': {'seconds': 25}},
    ]}).companionLostSeconds, 25);
  });

  test('the new event kinds in words and icons, both languages', () {
    ProctorTimelineRow row(Map<String, dynamic> j) => ProctorTimelineRow.fromJson({'id': 1, ...j});
    final lost = row({'kind': 'companion_lost', 'meta': {'seconds': 25}});
    final ended = row({'kind': 'companion_lost', 'meta': {'ended': true}});
    final back = row({'kind': 'note', 'meta': {'companion_back': true, 'seconds': 9}});
    final unknown = row({'kind': 'note', 'meta': {'companion_unknown': true}});
    expect(proctorTimelineLabel(lost), 'The phone dropped out of the exam');
    expect(proctorTimelineLabel(ended), 'The phone link to the exam ended');
    expect(proctorTimelineLabel(back), 'The phone came back to the exam');
    expect(proctorTimelineLabel(unknown), 'The phone could not be reached');
    expect(proctorTimelineIcon(back), Icons.phone_android_rounded);
    expect(proctorTimelineIcon(lost), proctorKindIcon('companion_lost'));
    AppConfig.lang = 'ar';
    expect(proctorTimelineLabel(lost), contains('الهاتف'));
    expect(proctorTimelineLabel(back), contains('عاد الهاتف'));
    expect(proctorTimelineLabel(unknown), contains('الهاتف'));
    expect(proctorCompanionLossText(1, 9, 0), allOf(contains('انقطاع واحد'), contains('خارج النطاق')));
  });
}
