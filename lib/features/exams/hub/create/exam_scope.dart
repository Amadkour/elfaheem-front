// Where an exam belongs (PROCTOR_PLAN §3.1): the whole course, one lesson, one live session or one video; its role
// (a regular exam or the course's entry exam); the certificate it hands out on passing. Pure: the model, the
// `settings` round trip, the loaders for the pickers and the engine's error codes as text. The widgets are in
// exam_scope_step.dart.
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList, t;

/// Kill switches (the super admin can hide each picker).
const kExamScopeFeatureKey = 'exam.scope';
const kExamCertificateLinkFeatureKey = 'exam.certificate_link';
const kCourseEntryExamFeatureKey = 'course.entry_exam';

enum ExamScopeKind {
  course,
  session,
  live,
  material;

  String get wire => name;

  static ExamScopeKind? parse(Object? v) {
    for (final k in values) {
      if (k.name == v) return k;
    }
    return null;
  }
}

enum ExamRole {
  regular,
  entry;

  String get wire => name;

  static ExamRole parse(Object? v) => v == 'entry' ? ExamRole.entry : ExamRole.regular;
}

/// `settings.scope` of an exam: `{kind, session_id?, material_id?, gates_next}`.
class ExamScopeRef {
  const ExamScopeRef(this.kind, {this.sessionId, this.materialId, bool? gatesNext}) : _gatesNext = gatesNext;
  const ExamScopeRef.course() : this(ExamScopeKind.course);
  const ExamScopeRef.session(int id, {bool gatesNext = true}) : this(ExamScopeKind.session, sessionId: id, gatesNext: gatesNext);

  final ExamScopeKind kind;
  final int? sessionId;
  final int? materialId;
  final bool? _gatesNext;

  /// Only a lesson may lock what follows it (v1); it does by default.
  bool get gatesNext => kind == ExamScopeKind.session && (_gatesNext ?? true);

  /// A scope the server accepts: the ids its kind needs are there.
  bool get isValid => switch (kind) {
        ExamScopeKind.course => true,
        ExamScopeKind.session || ExamScopeKind.live => sessionId != null,
        ExamScopeKind.material => materialId != null,
      };

  ExamScopeRef withGatesNext(bool v) => ExamScopeRef(kind, sessionId: sessionId, materialId: materialId, gatesNext: v);

  Map<String, dynamic> toJson() => {
        'kind': kind.wire,
        if (sessionId != null && kind != ExamScopeKind.course) 'session_id': sessionId,
        if (materialId != null && kind == ExamScopeKind.material) 'material_id': materialId,
        'gates_next': gatesNext,
      };

  /// Reads an exam's `settings`: the new `scope`, else the legacy `session_id` (= a lesson that locks what follows).
  static ExamScopeRef fromSettings(Map<String, dynamic> settings) {
    final raw = settings['scope'];
    if (raw is Map) {
      final s = asMap(raw);
      final kind = ExamScopeKind.parse(s['kind']);
      if (kind != null) {
        return ExamScopeRef(kind,
            sessionId: s['session_id'] == null ? null : asInt(s['session_id']),
            materialId: s['material_id'] == null ? null : asInt(s['material_id']),
            gatesNext: s['gates_next'] is bool ? s['gates_next'] as bool : null);
      }
    }
    final legacy = settings['session_id'];
    if (legacy != null) return ExamScopeRef.session(asInt(legacy));
    return const ExamScopeRef.course();
  }

  @override
  bool operator ==(Object other) =>
      other is ExamScopeRef && other.kind == kind && other.sessionId == sessionId && other.materialId == materialId && other.gatesNext == gatesNext;

  @override
  int get hashCode => Object.hash(kind, sessionId, materialId, gatesNext);
}

/// What the picker writes into an exam's `settings` (merged by the caller). Always said in full (an edit merges into
/// what the server holds, so a scope moved back to the whole course must say so). An entry exam is the whole course.
Map<String, dynamic> examScopeSettings({required ExamScopeRef scope, required ExamRole role, int? certificateId}) => {
      'scope': scopeForRole(scope, role).toJson(),
      'role': role.wire,
      'certificate_id': certificateId,
    };

/// The scope that goes with [role]: an entry exam is the whole course.
ExamScopeRef scopeForRole(ExamScopeRef scope, ExamRole role) => role == ExamRole.entry ? const ExamScopeRef.course() : scope;

/// A session of the course as the scope picker offers it (a lesson, or a live session).
class ScopeSession {
  const ScopeSession({required this.id, required this.name, required this.order, this.live = false});
  final int id;
  final String name;
  final int order;
  final bool live;

  static List<ScopeSession> list(dynamic body) {
    final items = body is Map ? body['items'] : body;
    if (items is! List) return const [];
    final out = [
      for (final s in asMapList(items))
        ScopeSession(id: asInt(s['id']), name: '${s['name'] ?? ''}', order: asInt(s['order']), live: s['type'] == 'live'),
    ];
    out.sort((a, b) => a.order.compareTo(b.order));
    return out;
  }
}

/// A video of a session.
class ScopeVideo {
  const ScopeVideo({required this.id, required this.name});
  final int id;
  final String name;

  /// Only videos (and finished recordings) can carry an exam.
  static List<ScopeVideo> list(dynamic body) {
    final items = body is Map ? body['items'] : body;
    if (items is! List) return const [];
    return [
      for (final m in asMapList(items))
        if (m['type'] == 'video' || m['type'] == 'recorded') ScopeVideo(id: asInt(m['id']), name: '${m['name'] ?? ''}'),
    ];
  }
}

/// A certificate of the course that an exam can hand out.
class ScopeCertificate {
  const ScopeCertificate({required this.id, required this.title});
  final int id;
  final String title;

  static List<ScopeCertificate> list(dynamic body) {
    final items = body is Map ? body['items'] : body;
    if (items is! List) return const [];
    return [
      for (final c in asMapList(items))
        ScopeCertificate(id: asInt(c['id']), title: '${c['title'] ?? c['name'] ?? ''}'),
    ];
  }
}

/// The three lists the pickers need. Each answers an empty list when the call fails: not fatal, the picker just
/// offers nothing.
class ExamScopeApi {
  ExamScopeApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  Future<List<ScopeSession>> sessions(int courseId) async {
    const page = 100;
    final all = <ScopeSession>[];
    try {
      for (var skip = 0;; skip += page) {
        final got = ScopeSession.list(await _api.get('/api/v1/courses/$courseId/sessions', queryParams: {'skip': skip, 'limit': page}));
        all.addAll(got);
        if (got.length < page) break;
      }
    } catch (_) {}
    all.sort((a, b) => a.order.compareTo(b.order));
    return all;
  }

  Future<List<ScopeVideo>> videos(int sessionId) async {
    try {
      return ScopeVideo.list(await _api.get('/api/v1/sessions/$sessionId/materials'));
    } catch (_) {
      return const [];
    }
  }

  Future<List<ScopeCertificate>> certificates(int courseId) async {
    try {
      return ScopeCertificate.list(await _api.get('/api/v1/courses/$courseId/certificates'));
    } catch (_) {
      return const [];
    }
  }
}

/// The engine's scope / entry / certificate codes (PROCTOR_PLAN §3.1) as text; null for a code that is not one of them.
String? examScopeCodeText(String code) => switch (code) {
      'bad_scope' => t('اختر الدرس أو الجلسة أو الفيديو الذي يخصه الاختبار', 'Choose the lesson, session or video this exam belongs to'),
      'scope_needs_course' => t('ربط الاختبار بدرس أو جلسة أو فيديو يحتاج مقررًا', 'Tying an exam to a lesson, session or video needs a course'),
      'entry_needs_course' => t('اختبار القبول يحتاج مقررًا', 'An entry exam needs a course'),
      'entry_online_only' => t('اختبار القبول يُؤدّى إلكترونيًا فقط', 'An entry exam can only be taken online'),
      'entry_exam_exists' => t('لهذا المقرر اختبار قبول منشور بالفعل', 'This course already has a published entry exam'),
      'certificate_needs_course' => t('شهادة النجاح تحتاج مقررًا', 'A certificate on passing needs a course'),
      _ => null,
    };

String examScopeKindLabel(ExamScopeKind k) => switch (k) {
      ExamScopeKind.course => t('المقرر كله', 'The whole course'),
      ExamScopeKind.session => t('درس', 'A lesson'),
      ExamScopeKind.live => t('جلسة مباشرة', 'A live session'),
      ExamScopeKind.material => t('فيديو', 'A video'),
    };
