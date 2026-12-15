// entry_exam.dart: the pure side of a course's entry exam (A7, PROCTOR_PLAN §3.2). No widgets.
//
//   EntryExam        the `entry_exam` block of the course payload: {exam_id, title, passing_percent, max_attempts,
//                    state, attempts_used}, or null when the course has none
//   entryCta         the ONE action the course page offers for a state (take · wait · retry · blocked · enroll)
//   entryCtaLabel    its words; entryStateText the status line above it
//   EntryRequired    the 403 `entry_exam_required` body an enroll / purchase answers
//   ResultExtras     what a result page shows beside the mark: the certificate card and the "enroll now" button
//
// Words go through `translate(key)` (the keys are in docs/proctor/strings/A7.json until they are folded into
// assets/translation.json) and fall back to the pair written here, so a page never shows a raw key.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorDetail;
import 'package:flutter_education_app/features/exams/hub/create/exam_scope.dart' show kCourseEntryExamFeatureKey, kExamCertificateLinkFeatureKey;

/// Where the student stands on the entry exam (the server's `state`).
enum EntryState { notTaken, pending, passed, failed }

EntryState entryStateOf(Object? v) => switch ('$v') {
      'pending' => EntryState.pending,
      'passed' => EntryState.passed,
      'failed' => EntryState.failed,
      _ => EntryState.notTaken,
    };

/// What the course page offers for an entry exam.
enum EntryAction {
  /// Start the exam (never taken).
  take,

  /// Nothing to press: the result is being reviewed.
  wait,

  /// Start another attempt (failed, attempts left).
  retry,

  /// Failed with no attempt left: ask the teacher.
  blocked,

  /// Passed: the enroll / buy button comes back.
  enroll,
}

/// The decision, in one place. [canStart]: another attempt may be started (attempts left, the exam is open).
EntryAction entryCta(EntryState state, {bool canStart = true}) => switch (state) {
      EntryState.passed => EntryAction.enroll,
      EntryState.pending => EntryAction.wait,
      EntryState.failed => canStart ? EntryAction.retry : EntryAction.blocked,
      EntryState.notTaken => canStart ? EntryAction.take : EntryAction.blocked,
    };

class EntryExam {
  const EntryExam({
    required this.examId,
    required this.title,
    this.passingPercent,
    this.maxAttempts,
    this.state = EntryState.notTaken,
    this.attemptsUsed = 0,
  });

  final int examId;
  final String title;
  final double? passingPercent;

  /// Null or 0: unlimited.
  final int? maxAttempts;
  final EntryState state;
  final int attemptsUsed;

  bool get passed => state == EntryState.passed;

  /// Attempts left; null = unlimited.
  int? get attemptsLeft {
    final m = maxAttempts;
    if (m == null || m <= 0) return null;
    final left = m - attemptsUsed;
    return left < 0 ? 0 : left;
  }

  bool get canStart => attemptsLeft == null || attemptsLeft! > 0;

  EntryAction get action => entryCta(state, canStart: canStart);

  /// The enroll / buy button is replaced while this is true.
  bool get blocksEnroll => !passed;

  static EntryExam? tryParse(Object? v) {
    if (v is! Map) return null;
    final id = v['exam_id'];
    final examId = id is num ? id.toInt() : int.tryParse('$id');
    if (examId == null) return null;
    return EntryExam(
      examId: examId,
      title: '${v['title'] ?? ''}',
      passingPercent: (v['passing_percent'] as num?)?.toDouble(),
      maxAttempts: (v['max_attempts'] as num?)?.toInt(),
      state: entryStateOf(v['state']),
      attemptsUsed: (v['attempts_used'] as num?)?.toInt() ?? 0,
    );
  }
}

String _s(String key, String ar, String en) {
  final v = translate(key);
  if (v != key) return v;
  return AppConfig.lang == 'ar' ? ar : en;
}

/// The one button's words.
String entryCtaLabel(EntryAction a) => switch (a) {
      EntryAction.take => _s('entry_cta_take', 'ابدأ اختبار القبول', 'Take the entry exam'),
      EntryAction.retry => _s('entry_cta_retry', 'حاول مرة أخرى', 'Try again'),
      EntryAction.enroll => _s('entry_cta_enroll', 'أنت مؤهل — سجّل الآن', 'You are qualified — enroll now'),
      EntryAction.wait => _s('entry_wait', 'نتيجتك قيد المراجعة', 'Your result is being reviewed'),
      EntryAction.blocked => _s('entry_blocked', 'لم تُؤهَّل — اسأل المعلم', 'Not qualified — ask the teacher'),
    };

/// The status line of the card (what happened so far).
String entryStateText(EntryExam e) => switch (e.state) {
      EntryState.notTaken => _s('entry_state_not_taken', 'يتطلب التسجيل في هذه الدورة اجتياز اختبار قبول أولاً.',
          'Joining this course needs a passed entry exam first.'),
      EntryState.pending =>
        _s('entry_state_pending', 'استلمنا إجاباتك، وستظهر النتيجة بعد المراجعة.', 'We have your answers; the result shows after review.'),
      EntryState.passed => _s('entry_state_passed', 'اجتزت اختبار القبول.', 'You passed the entry exam.'),
      EntryState.failed => e.canStart
          ? _s('entry_state_failed', 'لم تجتز اختبار القبول هذه المرة.', 'You did not pass the entry exam this time.')
          : _s('entry_state_failed_none', 'استنفدت محاولاتك ولم تجتز اختبار القبول.', 'You used all your attempts without passing the entry exam.'),
    };

/// "Pass from 60 % · 2 attempts left" (empty when the server sent neither).
String entryFacts(EntryExam e) {
  final parts = <String>[];
  final p = e.passingPercent;
  if (p != null) {
    final n = p == p.roundToDouble() ? '${p.toInt()}' : p.toStringAsFixed(1);
    parts.add(_s('entry_pass_from', 'النجاح من $n٪', 'Pass from $n%'));
  }
  final left = e.attemptsLeft;
  if (left != null) parts.add(_s('entry_attempts_left', 'المحاولات المتبقية: $left', 'Attempts left: $left'));
  return parts.join(AppConfig.lang == 'ar' ? ' · ' : ' · ');
}

/// The 403 `entry_exam_required` an enroll or purchase answers (§3.2): which exam, and where the student stands.
class EntryRequired {
  const EntryRequired(this.examId, this.state);
  final int examId;
  final EntryState state;

  static EntryRequired? from(Object e) {
    if (e is! ApiException || e.code != 'entry_exam_required') return null;
    final d = apiErrorDetail(e);
    final id = d['exam_id'];
    final examId = id is num ? id.toInt() : int.tryParse('$id');
    return examId == null ? null : EntryRequired(examId, entryStateOf(d['state']));
  }
}

/// The sentence for `entry_exam_required` when nobody handles it.
String entryRequiredText() =>
    _s('entry_required', 'اجتز اختبار القبول أولاً، ثم سجّل في الدورة.', 'Pass the course entry exam first, then enroll.');

/// What a result page adds, read from the result payload: `certificate` {id, title} (or `certificate_id`), `role`
/// ("entry") and `course_id`. Every key is optional: an older server shows the page as before.
class ResultExtras {
  const ResultExtras({this.certificateTitle, this.hasCertificate = false, this.isEntry = false, this.courseId});

  final String? certificateTitle;
  final bool hasCertificate;
  final bool isEntry;
  final int? courseId;

  /// A visible pass the exam is linked to a certificate for.
  static bool _pass(Map<String, dynamic> r) => r['visible'] == true && r['passed'] == true && r['needs_review'] != true;

  static ResultExtras of(Map<String, dynamic> r) {
    final cert = r['certificate'];
    final title = cert is Map ? '${cert['title'] ?? ''}'.trim() : '';
    final linked = cert is Map || (r['certificate_id'] != null);
    final cid = r['course_id'];
    return ResultExtras(
      certificateTitle: title.isEmpty ? null : title,
      hasCertificate: linked,
      isEntry: r['role'] == 'entry',
      courseId: cid is num ? cid.toInt() : int.tryParse('$cid'),
    );
  }

  static bool showCertificate(Map<String, dynamic> r) =>
      _pass(r) && of(r).hasCertificate && !AppConfig.disableList.contains(kExamCertificateLinkFeatureKey);

  static bool showQualified(Map<String, dynamic> r) => _pass(r) && of(r).isEntry && !AppConfig.disableList.contains(kCourseEntryExamFeatureKey);
}

String certificateSentTitle() => _s('entry_cert_title', 'أُرسلت شهادتك', 'Your certificate has been sent');

String certificateSentBody(String? title) => title == null
    ? _s('entry_cert_body', 'ستجدها في صفحة شهاداتي. إن طُلبت صورتك الشخصية فأضفها لتصلك.',
        'You will find it under My certificates. If it asks for your photo, add it so it reaches you.')
    : _s('entry_cert_body_named', 'شهادة «$title» في صفحة شهاداتي. إن طُلبت صورتك الشخصية فأضفها لتصلك.',
        'The «$title» certificate is under My certificates. If it asks for your photo, add it so it reaches you.');

String qualifiedTitle() => _s('entry_qualified_title', 'أنت مؤهل للتسجيل', 'You are qualified to enroll');

String qualifiedBody() => _s('entry_qualified_body', 'اجتزت اختبار القبول. سجّل في الدورة الآن.', 'You passed the entry exam. Enroll in the course now.');

String qualifiedLabel() => _s('entry_qualified_btn', 'سجّل في الدورة', 'Enroll in the course');

String entryTitle() => _s('entry_title', 'اختبار القبول', 'Entry exam');

String entryBadgeRequired() => _s('entry_badge_required', 'مطلوب', 'Required');

String entryBadgePending() => _s('entry_badge_pending', 'قيد المراجعة', 'In review');

String entryBadgePassed() => _s('entry_badge_passed', 'مؤهل', 'Qualified');

String entryBadgeFailed() => _s('entry_badge_failed', 'لم يُجتَز', 'Not passed');

/// The entry exam that stands between this student and Enroll / Buy right now, or null (enrolled, passed, no exam, or
/// the `course.entry_exam` kill switch is off).
EntryExam? entryGate(EntryExam? exam, {required bool enrolled}) {
  if (exam == null || enrolled || exam.passed) return null;
  if (AppConfig.disableList.contains('course.entry_exam')) return null;
  return exam;
}
