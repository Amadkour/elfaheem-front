// lib/features/admin/governance/gov_api.dart
//
// The platform admins' governance (docs/redesign/api/governance.md): the course publish-review queue, the admin
// audit log and the admin roles editor. Plain models parsed from the server's JSON, and the calls.
//
//   GET  /api/v1/admin/publish-queue?status&page&size · POST /{course_id}/approve · /{course_id}/reject {reason}
//   GET|PUT /api/v1/admin/publish-queue/settings {require_review}
//   GET  /api/v1/admin/certificates/queue?status&page&size · POST /{request_id}/issue · /remind · /reject {reason}
//   GET  /api/v1/admin/certificates/queue/{request_id}/preview?lang&width   {png_b64} (v9)
//   GET  /api/v1/admin/audit-log?actor_id&action&q&date_from&date_to&ok&page&size · GET /audit-log/facets
//   GET  /api/v1/admin/roles · POST · PUT /{id} · DELETE /{id} · PUT /roles/assignments/{user_id} · GET /roles/me
//
// Kill switches: admin.publish_queue, admin.certificate_queue, admin.audit_log, admin.roles. Live events
// `course_review` {course_id, status} and `certificate_queue` {request_id, status} (D-2010).
library;

import 'dart:convert' show base64Decode;
import 'dart:typed_data';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';

const kPublishQueueKey = 'admin.publish_queue';
const kCertQueueKey = 'admin.certificate_queue';
const kAuditLogKey = 'admin.audit_log';
const kAdminRolesKey = 'admin.roles';

/// The live event a review decision (or a new submission) sends.
const kCourseReviewEvent = 'course_review';

/// The live event an admin's decision on a certificate request sends.
const kCertQueueEvent = 'certificate_queue';

String _s(dynamic v) => v == null ? '' : '$v';
int? _i(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse(_s(v)));
DateTime? _d(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toUtc();
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
double? _f(dynamic v) => v is num ? v.toDouble() : double.tryParse(_s(v));
List<Map<String, dynamic>> _l(dynamic v) => [if (v is List) for (final e in v) if (e is Map) Map<String, dynamic>.from(e)];

/// The name in the app's language, falling back to the other one.
String govName(String? ar, String? en) {
  final a = (ar ?? '').trim(), e = (en ?? '').trim();
  return AppConfig.lang == 'ar' ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
}

// ── publish review ────────────────────────────────────────────────────────────

class PublishItem {
  const PublishItem({
    required this.courseId,
    required this.name,
    this.teacherName = '',
    this.imageUrl,
    this.status = 'pending_review',
    this.reason,
    this.submittedAt,
    this.decidedAt,
    this.description = '',
    this.level,
    this.type,
    this.lessonsTotal = 0,
    this.lessonsLive = 0,
    this.lessons = const [],
    this.prices = const [],
    this.currency,
    this.hasIntroVideo = false,
  });

  factory PublishItem.fromJson(Map<String, dynamic> j) {
    final lessons = _m(j['lessons']);
    final prices = _m(j['prices']);
    return PublishItem(
        courseId: _i(j['course_id']) ?? 0,
        name: govName(j['name_ar'] as String?, j['name_en'] as String?),
        teacherName: _s(_m(j['teacher'])['name']),
        imageUrl: (j['image_url'] as String?)?.trim().isEmpty ?? true ? null : j['image_url'] as String,
        status: _s(j['review_status']),
        reason: j['review_reason'] as String?,
        submittedAt: _d(j['submitted_at']),
        decidedAt: _d(j['decided_at']),
        description: govName(j['description_ar'] as String?, j['description_en'] as String?),
        level: (j['level'] as String?)?.trim().isEmpty ?? true ? null : j['level'] as String,
        type: j['type'] as String?,
        lessonsTotal: _i(lessons['total']) ?? 0,
        lessonsLive: _i(lessons['live']) ?? 0,
        lessons: [for (final l in _l(lessons['items'])) PublishLesson.fromJson(l)],
        prices: [
          for (final k in const ['monthly', 'six_months', 'yearly'])
            if ((_f(prices[k]) ?? 0) > 0) (plan: k, price: _f(prices[k])!),
        ],
        currency: j['currency'] as String?,
        hasIntroVideo: j['has_intro_video'] == true,
      );
  }

  final int courseId;
  final String name, teacherName, status;
  final String? imageUrl, reason;
  final DateTime? submittedAt, decidedAt;

  /// The details the reviewer reads (the queue sends them; a decision's answer may not).
  final String description;
  final String? level, type, currency;
  final int lessonsTotal, lessonsLive;
  final List<PublishLesson> lessons;

  /// The plans on sale, in the order monthly, six months, yearly (zero / missing plans left out).
  final List<({String plan, double price})> prices;
  final bool hasIntroVideo;

  int get lessonsRecorded => lessonsTotal - lessonsLive;
}

/// One lesson of a waiting course (the first few, in order).
class PublishLesson {
  const PublishLesson({required this.name, this.live = false, this.minutes, this.at});

  factory PublishLesson.fromJson(Map<String, dynamic> j) => PublishLesson(
        name: _s(j['name']),
        live: j['type'] == 'live',
        minutes: _i(j['duration_minutes']),
        at: _d(j['scheduled_at']),
      );

  final String name;
  final bool live;
  final int? minutes;
  final DateTime? at;
}

/// The publish queue's figures: waiting, published this month, sent back for changes, average review time.
class PublishStats {
  const PublishStats({this.pending = 0, this.approvedMonth = 0, this.rejected = 0, this.avgReviewHours});

  factory PublishStats.fromJson(Map<String, dynamic> j) => PublishStats(
        pending: _i(j['pending']) ?? 0,
        approvedMonth: _i(j['approved_month']) ?? 0,
        rejected: _i(j['rejected']) ?? 0,
        avgReviewHours: _f(j['avg_review_hours']),
      );

  final int pending, approvedMonth, rejected;
  final double? avgReviewHours;
}

class PublishPage {
  const PublishPage(this.items, this.total, this.hasMore, this.requireReview, {this.stats = const PublishStats()});

  final List<PublishItem> items;
  final int total;
  final bool hasMore, requireReview;
  final PublishStats stats;
}

// ── certificate queue (D-2010) ────────────────────────────────────────────────

/// A certificate request still waiting on the course teacher, as the admins see it.
class CertQueueItem {
  const CertQueueItem({
    required this.requestId,
    required this.studentName,
    this.studentId = 0,
    this.studentImageUrl,
    this.courseId = 0,
    this.courseName = '',
    this.teacherName = '',
    this.certificateTitle = '',
    this.progress = 0,
    this.note,
    this.status = 'pending',
    this.rejectionReason,
    this.requestedAt,
    this.reviewedAt,
    this.remindedAt,
    this.canRemind = true,
    this.waitingDays = 0,
    this.late = false,
    this.finalGrade,
  });

  factory CertQueueItem.fromJson(Map<String, dynamic> j) {
    final s = _m(j['student']), c = _m(j['course']);
    return CertQueueItem(
      requestId: _i(j['request_id']) ?? 0,
      studentId: _i(s['id']) ?? 0,
      studentName: _s(s['name']),
      studentImageUrl: (s['image_url'] as String?)?.trim().isEmpty ?? true ? null : s['image_url'] as String,
      courseId: _i(c['id']) ?? 0,
      courseName: govName(c['name_ar'] as String?, c['name_en'] as String?),
      teacherName: _s(_m(j['teacher'])['name']),
      certificateTitle: _s(j['certificate_title']),
      progress: _f(j['progress']) ?? 0,
      note: j['note'] as String?,
      status: _s(j['status']),
      rejectionReason: j['rejection_reason'] as String?,
      requestedAt: _d(j['requested_at']),
      reviewedAt: _d(j['reviewed_at']),
      remindedAt: _d(j['teacher_reminded_at']),
      canRemind: j['can_remind'] == true,
      waitingDays: _i(j['waiting_days']) ?? 0,
      late: j['late'] == true,
      finalGrade: _f(j['final_grade']),
    );
  }

  final int requestId, studentId, courseId, waitingDays;
  final String studentName, courseName, teacherName, certificateTitle, status;
  final String? studentImageUrl, note, rejectionReason;
  final double progress;
  final DateTime? requestedAt, reviewedAt, remindedAt;
  final bool canRemind, late;

  /// The student's average over the course's exams (the best try of each), 0–100; null = no graded exam (v9).
  final double? finalGrade;
}

/// The certificate queue's figures: late on the teacher, waiting on the teacher, issued this month, average days.
class CertQueueStats {
  const CertQueueStats({this.pending = 0, this.late = 0, this.waitingTeacher = 0, this.issuedMonth = 0, this.avgIssueDays, this.lateDays = 3});

  factory CertQueueStats.fromJson(Map<String, dynamic> j) => CertQueueStats(
        pending: _i(j['pending']) ?? 0,
        late: _i(j['late']) ?? 0,
        waitingTeacher: _i(j['waiting_teacher']) ?? 0,
        issuedMonth: _i(j['issued_month']) ?? 0,
        avgIssueDays: _f(j['avg_issue_days']),
        lateDays: _i(j['late_days']) ?? 3,
      );

  final int pending, late, waitingTeacher, issuedMonth, lateDays;
  final double? avgIssueDays;
}

class CertQueuePage {
  const CertQueuePage(this.items, this.total, this.hasMore, {this.stats = const CertQueueStats()});

  final List<CertQueueItem> items;
  final int total;
  final bool hasMore;
  final CertQueueStats stats;
}

class GovApi {
  GovApi([ApiClient? api]) : _api = api ?? ApiClient.instance;

  final ApiClient _api;

  Future<PublishPage> queue({String status = 'pending_review', int page = 1, int size = 20}) async {
    final j = _m(await _api.get('/api/v1/admin/publish-queue', queryParams: {'status': status, 'page': page, 'size': size}));
    return PublishPage([for (final e in _l(j['items'])) PublishItem.fromJson(e)], _i(j['total']) ?? 0,
        j['has_more'] == true, j['require_review'] == true,
        stats: PublishStats.fromJson(_m(j['stats'])));
  }

  Future<bool> requireReview() async =>
      _m(await _api.get('/api/v1/admin/publish-queue/settings'))['require_review'] == true;

  Future<bool> setRequireReview(bool on) async =>
      _m(await _api.put('/api/v1/admin/publish-queue/settings', body: {'require_review': on}))['require_review'] == true;

  Future<void> approve(int courseId) => _api.post('/api/v1/admin/publish-queue/$courseId/approve');

  Future<void> reject(int courseId, String reason) =>
      _api.post('/api/v1/admin/publish-queue/$courseId/reject', body: {'reason': reason});

  // ── certificate queue ──

  Future<CertQueuePage> certQueue({String status = 'pending', int page = 1, int size = 20}) async {
    final j = _m(await _api.get('/api/v1/admin/certificates/queue', queryParams: {'status': status, 'page': page, 'size': size}));
    return CertQueuePage([for (final e in _l(j['items'])) CertQueueItem.fromJson(e)], _i(j['total']) ?? 0, j['has_more'] == true,
        stats: CertQueueStats.fromJson(_m(j['stats'])));
  }

  /// The certificate drawn as it would be issued (the course's design, template or the automatic layout), as PNG
  /// bytes: `GET /admin/certificates/queue/{id}/preview` (v9).
  Future<Uint8List> certPreview(int requestId, {String lang = 'ar', int width = 480}) async {
    final j = _m(await _api.get('/api/v1/admin/certificates/queue/$requestId/preview', queryParams: {'lang': lang, 'width': width}));
    return base64Decode(_s(j['png_b64']));
  }

  Future<void> certIssue(int requestId) => _api.post('/api/v1/admin/certificates/queue/$requestId/issue');

  Future<void> certRemind(int requestId) => _api.post('/api/v1/admin/certificates/queue/$requestId/remind');

  Future<void> certReject(int requestId, String reason) =>
      _api.post('/api/v1/admin/certificates/queue/$requestId/reject', body: {'reason': reason});

  // ── audit log ──

  Future<AuditPage> audit(AuditFilter f, {int page = 1, int size = 50}) async {
    final j = _m(await _api.get('/api/v1/admin/audit-log', queryParams: {...f.query(), 'page': page, 'size': size}));
    return AuditPage([for (final e in _l(j['items'])) AuditRow.fromJson(e)], _i(j['total']) ?? 0, j['has_more'] == true);
  }

  Future<AuditFacets> facets() async {
    final j = _m(await _api.get('/api/v1/admin/audit-log/facets'));
    return AuditFacets(
      actors: [for (final a in _l(j['actors'])) (id: _i(a['id']) ?? 0, name: _s(a['name']))],
      actions: [for (final a in _l(j['actions'])) _s(a['action'])],
    );
  }

  // ── roles ──

  Future<RolesOverview> roles() async => RolesOverview.fromJson(_m(await _api.get('/api/v1/admin/roles')));

  Future<void> createRole(String nameAr, String nameEn, List<String> perms, {String? description}) =>
      _api.post('/api/v1/admin/roles', body: {'name_ar': nameAr, 'name_en': nameEn, 'permissions': perms, 'description': ?description});

  Future<void> updateRole(int id, String nameAr, String nameEn, List<String> perms, {String? description}) =>
      _api.put('/api/v1/admin/roles/$id', body: {'name_ar': nameAr, 'name_en': nameEn, 'permissions': perms, 'description': ?description});

  Future<void> deleteRole(int id) => _api.delete('/api/v1/admin/roles/$id');

  Future<void> assign(int userId, int? roleId) =>
      _api.put('/api/v1/admin/roles/assignments/$userId', body: {'role_id': roleId});
}

// ── audit log ─────────────────────────────────────────────────────────────────

class AuditFilter {
  const AuditFilter({this.actorId, this.action, this.from, this.to, this.q, this.ok});

  final int? actorId;
  final String? action;

  /// Part of the text (the server matches the person, the action and the target); [ok] false = refused only.
  final String? q;
  final bool? ok;

  /// Local calendar days (sent as yyyy-mm-dd; the server takes a bare `date_to` as that whole day).
  final DateTime? from, to;

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> query() => {
        if (actorId != null) 'actor_id': actorId,
        if (action != null && action!.isNotEmpty) 'action': action,
        if (from != null) 'date_from': _day(from!),
        if (to != null) 'date_to': _day(to!),
        if (q != null && q!.trim().isNotEmpty) 'q': q!.trim(),
        if (ok != null) 'ok': ok,
      };

  /// The same filter with some fields changed ([clearDays] drops both days).
  AuditFilter copy({int? actorId, String? action, DateTime? from, DateTime? to, String? q, bool? ok, bool clearActor = false,
          bool clearAction = false, bool clearDays = false, bool clearOk = false}) =>
      AuditFilter(
        actorId: clearActor ? null : actorId ?? this.actorId,
        action: clearAction ? null : action ?? this.action,
        from: clearDays ? null : from ?? this.from,
        to: clearDays ? null : to ?? this.to,
        q: q ?? this.q,
        ok: clearOk ? null : ok ?? this.ok,
      );

  bool get isEmpty => actorId == null && (action ?? '').isEmpty && from == null && to == null;
}

class AuditRow {
  const AuditRow({
    required this.id,
    required this.action,
    required this.actorName,
    this.actorRole = '',
    this.at,
    this.method = '',
    this.path = '',
    this.targetType,
    this.targetId,
    this.statusCode = 0,
    this.ip,
    this.userAgent,
    this.summary,
    this.changes = const {},
    this.before,
    this.title,
    this.targetName,
    this.minutes,
  });

  factory AuditRow.fromJson(Map<String, dynamic> j) {
    final actor = _m(j['actor']), target = _m(j['target']);
    return AuditRow(
      id: _i(j['id']) ?? 0,
      action: _s(j['action']),
      actorName: _s(actor['name']).isEmpty ? '#${_s(actor['id'])}' : _s(actor['name']),
      actorRole: _s(actor['role']),
      at: _d(j['at']),
      method: _s(j['method']),
      path: _s(j['path']),
      targetType: target['type'] as String?,
      targetId: target['id'] == null ? null : '${target['id']}',
      statusCode: _i(j['status_code']) ?? 0,
      ip: j['ip'] as String?,
      userAgent: j['user_agent'] as String?,
      summary: j['summary'] as String?,
      changes: _m(j['changes']),
      before: j['before'] is Map ? _m(j['before']) : null,
      title: j['title'] as String?,
      targetName: target['name'] as String?,
      minutes: _i(j['minutes']),
    );
  }

  final int id, statusCode;
  final String action, actorName, actorRole, method, path;
  final DateTime? at;
  final String? targetType, targetId, ip, userAgent, summary;

  /// How long it lasted (a view-as session); null while the server does not send it.
  final int? minutes;
  final Map<String, dynamic> changes;

  /// The same fields before the change (a server that keeps them).
  final Map<String, dynamic>? before;

  /// The sentence and the target's name in the caller's language (a server that writes them).
  final String? title, targetName;

  bool get ok => statusCode >= 200 && statusCode < 400;
  String get target => [?targetType, if (targetId != null) '#$targetId'].join(' ');
}

class AuditPage {
  const AuditPage(this.items, this.total, this.hasMore);

  final List<AuditRow> items;
  final int total;
  final bool hasMore;
}

class AuditFacets {
  const AuditFacets({this.actors = const [], this.actions = const []});

  final List<({int id, String name})> actors;
  final List<String> actions;
}

// ── roles ─────────────────────────────────────────────────────────────────────

class AdminRoleModel {
  const AdminRoleModel({
    required this.id,
    required this.key,
    required this.nameAr,
    required this.nameEn,
    this.builtin = false,
    this.permissions = const [],
    this.adminsCount = 0,
    this.description,
  });

  factory AdminRoleModel.fromJson(Map<String, dynamic> j) => AdminRoleModel(
        id: _i(j['id']) ?? 0,
        key: _s(j['key']),
        nameAr: _s(j['name_ar']),
        nameEn: _s(j['name_en']),
        builtin: j['builtin'] == true,
        permissions: [for (final p in (j['permissions'] as List? ?? const [])) '$p'],
        adminsCount: _i(j['admins_count']) ?? 0,
        description: j['description'] as String?,
      );

  final int id, adminsCount;

  /// What the role is for (null = this server keeps no description).
  final String? description;
  final String key, nameAr, nameEn;
  final bool builtin;
  final List<String> permissions;

  String get name => govName(nameAr, nameEn);
}

class PermGroup {
  const PermGroup({required this.id, required this.title, required this.items});

  factory PermGroup.fromJson(Map<String, dynamic> j) => PermGroup(
        id: _s(j['id']),
        title: govName(j['title_ar'] as String?, j['title_en'] as String?),
        items: [
          for (final i in _l(j['items'])) (key: _s(i['key']), title: govName(i['title_ar'] as String?, i['title_en'] as String?)),
        ],
      );

  final String id, title;
  final List<({String key, String title})> items;
}

class AdminPerson {
  const AdminPerson({required this.id, required this.name, required this.role, this.roleId});

  final int id;
  final String name, role;
  final int? roleId;

  bool get isSuper => role == 'super-admin';
}

class RolesOverview {
  const RolesOverview({this.roles = const [], this.catalog = const [], this.admins = const [], this.grantable = const ['admin'], this.invites = false, this.descriptions = false});

  factory RolesOverview.fromJson(Map<String, dynamic> j) => RolesOverview(
        roles: [for (final r in _l(j['roles'])) AdminRoleModel.fromJson(r)],
        catalog: [for (final g in _l(j['catalog'])) PermGroup.fromJson(g)],
        grantable: j['grantable'] is List ? [for (final k in j['grantable'] as List) '$k'] : const ['admin'],
        invites: j['invites'] == true,
        descriptions: _l(j['roles']).any((r) => r.containsKey('description')),
        admins: [
          for (final a in _l(j['admins']))
            AdminPerson(id: _i(a['id']) ?? 0, name: _s(a['name']), role: _s(a['role']), roleId: _i(a['role_id'])),
        ],
      );

  final List<AdminRoleModel> roles;
  final List<PermGroup> catalog;
  final List<AdminPerson> admins;

  /// The built-in roles a new account may start with (`super_admin`, `admin`, `developer`; only `admin` on a server that
  /// does not say).
  final List<String> grantable;

  /// The server sends an invitation by email instead of taking a password; it keeps a description per role.
  final bool invites, descriptions;
}
