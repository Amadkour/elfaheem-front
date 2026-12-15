// The teacher's proctoring report, pure (PROCTOR_PLAN B9): the attempts list and one attempt's report parsed from the
// engine's JSON, the filters, the timeline's kind counts, and every kind in words and an icon. Nothing here draws.
// The engine knows no names: a student is `{id}` and the screen resolves it (`loadExamStudentNames`).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asBool, asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart' show proctorCounts;
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart' show proctorKindLabel;

DateTime? _utc(dynamic v) {
  final s = '${v ?? ''}'.trim();
  if (s.isEmpty) return null;
  final d = DateTime.tryParse(s);
  if (d == null) return null;
  return d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond);
}

/// One row of `GET /exams/{id}/proctoring/attempts`.
class ProctorAttemptItem {
  const ProctorAttemptItem({
    required this.attemptId,
    required this.studentId,
    this.attemptNo = 1,
    this.state = '',
    this.riskScore = 0,
    this.counts = const {},
    this.lockReason,
    this.lockedAt,
    this.needsReview = false,
    this.photos = 0,
    this.startedAt,
  });

  final int attemptId, studentId, attemptNo, riskScore, photos;
  final String state;
  final Map<String, int> counts;
  final String? lockReason;
  final DateTime? lockedAt, startedAt;
  final bool needsReview;

  bool get locked => state == 'locked';

  /// Worth a look: locked, marked by the engine, or carrying any risk.
  bool get flagged => locked || needsReview || riskScore > 0;

  int get eventCount => counts.values.fold(0, (a, b) => a + b);

  factory ProctorAttemptItem.fromJson(Map<String, dynamic> j) {
    final reason = '${j['lock_reason'] ?? ''}'.trim();
    return ProctorAttemptItem(
      attemptId: asInt(j['attempt_id']),
      studentId: asInt(j['student_id'] ?? asMap(j['student'])['id']),
      attemptNo: asInt(j['attempt_no']) == 0 ? 1 : asInt(j['attempt_no']),
      state: '${j['state'] ?? ''}',
      riskScore: asInt(j['risk_score']),
      counts: proctorCounts(j['counts']),
      lockReason: reason.isEmpty ? null : reason,
      lockedAt: _utc(j['locked_at']),
      needsReview: asBool(j['needs_review']),
      photos: asInt(j['photos']),
      startedAt: _utc(j['started_at']),
    );
  }
}

/// The list's items from the reply, riskiest first (the server sorts; this keeps it so for any order).
List<ProctorAttemptItem> parseProctorAttempts(Map<String, dynamic> map) {
  final items = [for (final m in asMapList(map['items'])) ProctorAttemptItem.fromJson(m)];
  items.sort((a, b) {
    final r = b.riskScore.compareTo(a.riskScore);
    return r != 0 ? r : a.attemptId.compareTo(b.attemptId);
  });
  return items;
}

enum ProctorFilter { all, locked, flagged }

List<ProctorAttemptItem> filterProctorAttempts(List<ProctorAttemptItem> items, ProctorFilter f) => switch (f) {
      ProctorFilter.all => items,
      ProctorFilter.locked => [for (final i in items) if (i.locked) i],
      ProctorFilter.flagged => [for (final i in items) if (i.flagged) i],
    };

/// Photos are kept 60 days after the event, and while the attempt's integrity review is open until it is decided (at most 180).
const int proctorEvidenceRetentionDays = 60;
const int proctorEvidenceReviewMaxDays = 180;

/// One timeline row of `GET /attempts/{aid}/report`.
class ProctorTimelineRow {
  const ProctorTimelineRow({
    required this.id,
    required this.kind,
    this.at,
    this.counted = false,
    this.consequence,
    this.meta = const {},
    this.hasEvidence = false,
    this.evidenceName,
  });

  final int id;
  final String kind;
  final DateTime? at;
  final bool counted, hasEvidence;
  final String? consequence, evidenceName;
  final Map<String, dynamic> meta;

  /// The teacher's own unlock note (an `unlocked` mark with its reason), not something the student did.
  bool get isUnlock => kind == 'note' && meta['unlocked'] == true;

  /// A photo that can still be asked for.
  bool get photoReady => hasEvidence && (evidenceName ?? '').isNotEmpty;

  /// The retention job deleted the photo (`meta.evidence_purged`, D-2413).
  bool get photoPurged => !photoReady && meta['evidence_purged'] == true;

  /// The day the photo is deleted: the event + 60 days (the platform's evidence limit); null when the time is unknown.
  DateTime? get photoKeptUntil => at?.add(const Duration(days: proctorEvidenceRetentionDays));

  factory ProctorTimelineRow.fromJson(Map<String, dynamic> j) {
    final cons = '${j['consequence'] ?? ''}'.trim();
    final name = '${j['evidence_name'] ?? ''}'.trim();
    return ProctorTimelineRow(
      id: asInt(j['id']),
      kind: '${j['kind'] ?? ''}',
      at: _utc(j['at']),
      counted: asBool(j['counted']),
      consequence: cons.isEmpty ? null : cons,
      meta: asMap(j['meta']),
      hasEvidence: asBool(j['has_evidence']),
      evidenceName: name.isEmpty ? null : name,
    );
  }
}

class ProctorReport {
  const ProctorReport({
    required this.attemptId,
    this.studentId = 0,
    this.state = '',
    this.riskScore = 0,
    this.needsReview = false,
    this.lockReason,
    this.rows = const [],
    this.options = ProctorOptions.off,
  });

  final int attemptId, studentId, riskScore;
  final String state;
  final bool needsReview;
  final String? lockReason;
  final List<ProctorTimelineRow> rows;

  /// The settings frozen when the attempt started.
  final ProctorOptions options;

  bool get locked => state == 'locked';
  int get photoCount => rows.where((r) => r.hasEvidence).length;

  /// kind → how many rows, in the order each kind first appears (notes left out).
  Map<String, int> get kindCounts {
    final out = <String, int>{};
    for (final r in rows) {
      if (r.kind == 'note') continue;
      out[r.kind] = (out[r.kind] ?? 0) + 1;
    }
    return out;
  }

  factory ProctorReport.fromJson(Map<String, dynamic> j) {
    final reason = '${j['lock_reason'] ?? ''}'.trim();
    final rows = [for (final m in asMapList(j['timeline'])) ProctorTimelineRow.fromJson(m)];
    rows.sort((a, b) {
      final x = a.at, y = b.at;
      if (x == null || y == null) return a.id.compareTo(b.id);
      final c = x.compareTo(y);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return ProctorReport(
      attemptId: asInt(j['attempt_id']),
      studentId: asInt(asMap(j['student'])['id']),
      state: '${j['state'] ?? ''}',
      riskScore: asInt(j['risk_score']),
      needsReview: asBool(j['needs_review']),
      lockReason: reason.isEmpty ? null : reason,
      rows: rows,
      options: ProctorOptions.fromJson(j['proctoring']),
    );
  }
}

/// The icon of an event kind.
IconData proctorKindIcon(String kind) => switch (kind) {
      'leave' || 'tab_hidden' || 'blur' || 'window_blur' => DirIcons.logout,
      'camera_off' => Icons.videocam_off_outlined,
      'mic_off' => Icons.mic_off_outlined,
      'other_voice' => Icons.record_voice_over_outlined,
      'heartbeat_gap' => Icons.wifi_off_rounded,
      'second_screen' => Icons.desktop_windows_outlined,
      'looking_away' => Icons.visibility_off_outlined,
      'no_face' => Icons.face_retouching_off_rounded,
      'multiple_faces' => Icons.groups_outlined,
      'start' => Icons.photo_camera_outlined,
      'note' => Icons.edit_note_rounded,
      _ => Icons.flag_outlined,
    };

/// An event kind in words for the teacher (the hall's kinds first; the older kinds through the shared labels).
String proctorEventLabel(String kind) => switch (kind) {
      'looking_away' => t('النظر بعيدًا عن الشاشة', 'Looking away from the screen'),
      'no_face' => t('وجه الطالب مو ظاهر في الكاميرا', 'No face in the camera'),
      'multiple_faces' => t('أكثر من وجه في الكاميرا', 'More than one face in the camera'),
      'start' => t('صورة البداية', 'Start photo'),
      'note' => t('ملاحظة', 'Note'),
      _ => proctorKindLabel(kind),
    };

/// Why the attempt is locked, said to the teacher (the student's wording speaks to "you").
String? proctorTeacherLockReason(String? reason) {
  final r = (reason ?? '').trim();
  if (r.isEmpty) return null;
  if (r == 'leave_timeout') return t('الطالب غاب عن صفحة الاختبار أكثر من المسموح', 'The student stayed away from the exam page too long');
  if (r.startsWith('policy:')) {
    final cats = r.substring('policy:'.length).split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).map(proctorEventLabel);
    if (cats.isEmpty) return t('الطالب تجاوز حدود قواعد الاختبار', 'The student went over the exam rules');
    return t('تجاوز الطالب الحد المسموح: ${cats.join('، ')}', 'Over the limit: ${cats.join(', ')}');
  }
  return proctorEventLabel(r);
}

/// What the engine did with a row, in a few words; null for nothing to say.
String? proctorConsequenceLabel(String? c) => switch (c) {
      'lock' => t('انقفل الاختبار', 'Locked the exam'),
      'warn' => t('تحذير للطالب', 'Warned the student'),
      'flag' => t('عُلِّم للمراجعة', 'Flagged for review'),
      _ => null,
    };

/// The state of an attempt in one word.
String proctorStateLabel(String state) => switch (state) {
      'locked' => t('مقفل', 'Locked'),
      'in_progress' => t('جارٍ', 'In progress'),
      'submitted' => t('سلَّم', 'Submitted'),
      'graded' || 'finalised' => t('مُصحَّح', 'Graded'),
      _ => state,
    };

/// "3 events" with the Arabic forms.
String proctorEventsText(int n) => countText(n,
    ar0: 'ما فيه أحداث', ar1: 'حدث واحد', ar2: 'حدثان', arFew: '$n أحداث', arMany: '$n حدثًا', en0: 'No events', en1: '1 event', en: '$n events');

String proctorPhotosText(int n) => countText(n,
    ar0: 'ما فيه صور', ar1: 'صورة واحدة', ar2: 'صورتان', arFew: '$n صور', arMany: '$n صورة', en0: 'No photos', en1: '1 photo', en: '$n photos');
