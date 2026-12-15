// The exams of a course and where each one belongs (PROCTOR_PLAN §3.2): ONE call per course page,
// `GET /api/v1/courses/{cid}/exam-links`, then the lesson, the live session, the video and the course page read the
// answer from [ExamLinksStore] (no call per lesson). Pure: models, parsing, grouping and texts; the widgets are in
// `exam_link_parts.dart`. The entry exam is not drawn here (it belongs to the course profile).
import 'package:flutter/foundation.dart';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedInfo, examSharedCoursesOn, parseSharedInfo;

/// Where the student stands on one exam (`my.state`).
enum ExamLinkState { notTaken, pending, passed, failed }

ExamLinkState examLinkStateOf(Object? raw) => switch ('$raw') {
  'pending' => ExamLinkState.pending,
  'passed' => ExamLinkState.passed,
  'failed' => ExamLinkState.failed,
  _ => ExamLinkState.notTaken,
};

class ExamLink {
  const ExamLink({
    required this.examId,
    required this.title,
    this.scopeKind = 'course',
    this.sessionId,
    this.materialId,
    this.role = 'regular',
    this.passingPercent,
    this.maxAttempts,
    this.certificateTitle,
    this.hasMy = false,
    this.attempts = 0,
    this.bestPercentage,
    this.state = ExamLinkState.notTaken,
    this.sharing = const SharedInfo(),
  });

  final int examId;
  final String title;

  /// `course` · `session` · `live` · `material`.
  final String scopeKind;
  final int? sessionId, materialId;

  /// `regular` · `entry`.
  final String role;
  final num? passingPercent;
  final int? maxAttempts;

  /// The certificate a pass sends (null = none).
  final String? certificateTitle;

  /// False for course staff (the server leaves `my` out): they get no chips.
  final bool hasMy;
  final int attempts;
  final num? bestPercentage;
  final ExamLinkState state;

  /// One exam on several courses (`shared`, `shared_count`, `courses` of the item): staff get every linked course, a
  /// student only their own plus the count.
  final SharedInfo sharing;

  /// The «اختبار مشترك» chip shows (the switch is on).
  bool get showShared => sharing.shared && examSharedCoursesOn();

  bool get isEntry => role == 'entry';

  /// Attempts left, or null when the exam has no limit.
  int? get attemptsLeft => maxAttempts == null || maxAttempts! <= 0 ? null : (maxAttempts! - attempts).clamp(0, maxAttempts!);

  /// A finished-and-failed exam with no attempt left: nothing to open any more.
  bool get exhausted => state == ExamLinkState.failed && attemptsLeft == 0;

  /// Can the student open it now (not passed, not waiting for review, not out of attempts).
  bool get canOpen => hasMy && state != ExamLinkState.passed && state != ExamLinkState.pending && !exhausted;

  static ExamLink? parse(Map<String, dynamic> j) {
    final id = asInt(j['exam_id']);
    if (id == 0) return null;
    final my = j['my'] is Map ? asMap(j['my']) : null;
    final cert = j['certificate'] is Map ? asMap(j['certificate']) : null;
    final maxAttempts = j['max_attempts'] == null ? null : asInt(j['max_attempts']);
    final session = j['session_id'] == null ? null : asInt(j['session_id']);
    final material = j['material_id'] == null ? null : asInt(j['material_id']);
    return ExamLink(
      examId: id,
      title: '${j['title'] ?? ''}'.trim(),
      scopeKind: '${j['scope_kind'] ?? 'course'}',
      sessionId: session == 0 ? null : session,
      materialId: material == 0 ? null : material,
      role: '${j['role'] ?? 'regular'}',
      passingPercent: j['passing_percent'] is num ? j['passing_percent'] as num : num.tryParse('${j['passing_percent'] ?? ''}'),
      maxAttempts: maxAttempts == 0 ? null : maxAttempts,
      certificateTitle: cert == null ? null : '${cert['title'] ?? ''}'.trim(),
      hasMy: my != null,
      attempts: my == null ? 0 : asInt(my['attempts']),
      bestPercentage: my == null ? null : (my['best_percentage'] is num ? my['best_percentage'] as num : num.tryParse('${my['best_percentage'] ?? ''}')),
      state: my == null ? ExamLinkState.notTaken : examLinkStateOf(my['state']),
      sharing: parseSharedInfo(j),
    );
  }
}

/// The parsed answer of one course.
class ExamLinks {
  const ExamLinks(this.items);
  static const empty = ExamLinks([]);

  final List<ExamLink> items;

  static ExamLinks parse(Object? body) {
    final list = body is Map ? asMapList(body['items']) : const <Map<String, dynamic>>[];
    return ExamLinks([
      for (final j in list)
        if (ExamLink.parse(j) case final l?) l,
    ]);
  }

  /// What a student sees: published exams of the course that are not the entry exam, and only when `my` is there.
  List<ExamLink> get _shown => [
    for (final l in items)
      if (l.hasMy && !l.isEntry) l,
  ];

  /// The exams of a lesson or a live session (`session` / `live` scopes).
  List<ExamLink> forSession(int sessionId) => [
    for (final l in _shown)
      if ((l.scopeKind == 'session' || l.scopeKind == 'live') && l.sessionId == sessionId) l,
  ];

  /// The exams of a video (`material` scope).
  List<ExamLink> forMaterial(int materialId) => [
    for (final l in _shown)
      if (l.scopeKind == 'material' && l.materialId == materialId) l,
  ];

  /// The whole-course exams (the course page's "Course exam" card).
  List<ExamLink> get course => [
    for (final l in _shown)
      if (l.scopeKind == 'course') l,
  ];

  /// Lesson / live / video / course in one lookup, as the plan names it.
  List<ExamLink> linksFor({int? sessionId, int? materialId}) {
    if (materialId != null) return forMaterial(materialId);
    if (sessionId != null) return forSession(sessionId);
    return course;
  }
}

/// ONE load per course: the course page asks, every card under it reads. A failed load (route not there, offline)
/// reads as "no exams" and is retried by the next [load] with `force`.
class ExamLinksStore extends ChangeNotifier {
  ExamLinksStore._();
  static final ExamLinksStore instance = ExamLinksStore._();

  final Map<int, ExamLinks> _byCourse = {};
  final Map<int, Future<ExamLinks>> _inFlight = {};

  ExamLinks peek(int courseId) => _byCourse[courseId] ?? ExamLinks.empty;
  bool loaded(int courseId) => _byCourse.containsKey(courseId);

  Future<ExamLinks> load(int courseId, {bool force = false}) {
    if (courseId <= 0) return Future.value(ExamLinks.empty);
    if (!force && _byCourse.containsKey(courseId)) return Future.value(_byCourse[courseId]);
    // the callback must not return the removed future: whenComplete would then wait on itself
    return _inFlight[courseId] ??= _fetch(courseId).whenComplete(() {
      _inFlight.remove(courseId);
    });
  }

  Future<ExamLinks> _fetch(int courseId) async {
    ExamLinks links;
    try {
      links = await loadExamLinks(courseId);
      _byCourse[courseId] = links;
    } catch (_) {
      links = _byCourse[courseId] ?? ExamLinks.empty;
    }
    notifyListeners();
    return links;
  }

  @visibleForTesting
  void reset() {
    _byCourse.clear();
    _inFlight.clear();
  }
}

/// `GET /api/v1/courses/{cid}/exam-links`; throws [ApiException] on failure.
Future<ExamLinks> loadExamLinks(int courseId, {ApiClient? api}) async {
  final r = await (api ?? ApiClient()).get('/api/v1/courses/$courseId/exam-links');
  return ExamLinks.parse(r);
}

// ── Texts ───────────────────────────────────────────────────────────────────

/// The short status on a chip or card.
String examLinkStateText(ExamLink l) => switch (l.state) {
  ExamLinkState.passed => t('نجحت', 'Passed'),
  ExamLinkState.pending => t('قيد المراجعة', 'Under review'),
  ExamLinkState.failed => l.exhausted ? t('لم تنجح', 'Not passed') : t('لم تنجح بعد', 'Not passed yet'),
  ExamLinkState.notTaken => t('لم تبدأ', 'Not taken'),
};

/// The button word.
String examLinkActionText(ExamLink l) => switch (l.state) {
  ExamLinkState.notTaken => t('ابدأ الاختبار', 'Take the exam'),
  ExamLinkState.failed => l.exhausted ? t('انتهت المحاولات', 'No attempts left') : t('حاول مرة أخرى', 'Try again'),
  ExamLinkState.pending => t('قيد المراجعة', 'Under review'),
  ExamLinkState.passed => t('نجحت', 'Passed'),
};

/// "Pass at 60 % · 2 attempts left · Certificate: …" — the small facts line (empty when nothing is known).
String examLinkFacts(ExamLink l) {
  final parts = <String>[
    if (l.passingPercent != null) t('النجاح من ${_pct(l.passingPercent!)}٪', 'Pass at ${_pct(l.passingPercent!)}%'),
    if (l.attemptsLeft != null) t('متبقٍ ${l.attemptsLeft} من ${l.maxAttempts} محاولات', '${l.attemptsLeft} of ${l.maxAttempts} attempts left'),
    if (l.bestPercentage != null) t('أفضل نتيجة ${_pct(l.bestPercentage!)}٪', 'Best ${_pct(l.bestPercentage!)}%'),
    if (l.certificateTitle != null) t('شهادة عند النجاح', 'Certificate on passing'),
  ];
  return parts.join(' · ');
}

String _pct(num n) => n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(1);
