// lib/features/courses/course_space/course_bookmark_api.dart
//
// The course book's bookmark page (V5 B2 over the server's B1): where the student stopped in ONE course and what
// comes next.
//
//   GET /api/v1/courses/{id}/bookmark → {course_id, state: start|continue|review, progress (0-100), done, total,
//     last {session_id, material_id, kind: material|session, title, at, material_type, position_seconds, locked}|null,
//     next {session_id, material_id|null, kind, title, material_type, position_seconds, locked}|null,
//     resume {…next's fields}|null (v6 I: `last` while it is unfinished), streak_days, last_activity_at, certificate_id}
//   403 feature_off (kill switch `course.book`) · 403 not_enrolled
//
// The book is decoration around the course page: any failure answers null and the book is drawn without its
// bookmark page. Loaded once when the course page opens and again when the page comes back on top (a lesson was
// closed); never on a timer.
//
// Continue (D-1938) opens [CourseBookmark.continueStep]: resume, else next — the exact material through
// openCourseMaterial (course_material_open.dart).
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';

/// The kill switch of the book's bookmark page (the server answers 403 `feature_off` with it off).
const String kCourseBookFeature = 'course.book';

bool courseBookOff() => AppConfig.disableList.contains(kCourseBookFeature);

enum CourseBookmarkState { start, resume, review }

/// The last thing done, or the next step: a material of a session, or a whole session.
class CourseBookmarkStep {
  const CourseBookmarkStep({
    required this.sessionId,
    this.materialId,
    this.kind = 'session',
    this.title = '',
    this.at,
    this.materialType,
    this.positionSeconds,
    this.locked = false,
  });

  final int sessionId;
  final int? materialId;

  /// `material` or `session`.
  final String kind;
  final String title;

  /// When it was done (UTC); null on a next step.
  final DateTime? at;

  /// The material's type as the server names it (`video`, `pdf`, `image` …); null for a whole session or an older
  /// server.
  final String? materialType;

  /// Where the session's video stopped (the server's view), null when unknown.
  final int? positionSeconds;

  /// An earlier exam still blocks the session (only the one-course route says it).
  final bool locked;

  static CourseBookmarkStep? fromJson(Object? j) {
    if (j is! Map) return null;
    final sid = j['session_id'];
    if (sid is! num) return null;
    final mid = j['material_id'];
    final pos = j['position_seconds'];
    final type = j['material_type'];
    return CourseBookmarkStep(
      sessionId: sid.toInt(),
      materialId: mid is num ? mid.toInt() : null,
      kind: j['kind']?.toString() ?? 'session',
      title: j['title']?.toString() ?? '',
      at: _utc(j['at']),
      materialType: type is String && type.isNotEmpty ? type : null,
      positionSeconds: pos is num && pos > 0 ? pos.toInt() : null,
      locked: j['locked'] == true,
    );
  }
}

class CourseBookmark {
  const CourseBookmark({
    required this.courseId,
    this.state = CourseBookmarkState.start,
    this.progress = 0,
    this.done = 0,
    this.total = 0,
    this.last,
    this.next,
    this.resume,
    this.streakDays = 0,
    this.lastActivityAt,
    this.certificateId,
  });

  final int courseId;
  final CourseBookmarkState state;

  /// 0..1 (the server sends 0-100).
  final double progress;
  final int done, total;
  final CourseBookmarkStep? last, next;

  /// [last] while it is unfinished (a video stopped half way); null once it is done.
  final CourseBookmarkStep? resume;

  /// What Continue opens: [resume], else [next].
  CourseBookmarkStep? get continueStep => resume ?? next;
  final int streakDays;
  final DateTime? lastActivityAt;

  /// The course's certificate once everything is done (state review), else null.
  final int? certificateId;

  factory CourseBookmark.fromJson(Map<String, dynamic> j, {int? courseId}) {
    final p = j['progress'];
    final cert = j['certificate_id'];
    return CourseBookmark(
      courseId: (j['course_id'] as num?)?.toInt() ?? courseId ?? 0,
      state: switch (j['state']?.toString()) {
        'continue' => CourseBookmarkState.resume,
        'review' => CourseBookmarkState.review,
        _ => CourseBookmarkState.start,
      },
      progress: p is num ? (p / 100).clamp(0, 1).toDouble() : 0,
      done: (j['done'] as num?)?.toInt() ?? 0,
      total: (j['total'] as num?)?.toInt() ?? 0,
      last: CourseBookmarkStep.fromJson(j['last']),
      next: CourseBookmarkStep.fromJson(j['next']),
      resume: CourseBookmarkStep.fromJson(j['resume']),
      streakDays: (j['streak_days'] as num?)?.toInt() ?? 0,
      lastActivityAt: _utc(j['last_activity_at']),
      certificateId: cert is num ? cert.toInt() : null,
    );
  }
}

/// The server stores naive UTC: a time without a zone is UTC.
DateTime? _utc(Object? v) {
  if (v is! String || v.isEmpty) return null;
  final d = DateTime.tryParse(v);
  if (d == null) return null;
  return d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond);
}

class CourseBookmarkApi {
  const CourseBookmarkApi();

  static const _timeout = Duration(seconds: 20);

  /// The bookmark of [courseId], or null when there is none to draw (switched off, not enrolled, offline, an older
  /// server). Never throws.
  Future<CourseBookmark?> fetch(int courseId) async {
    if (courseBookOff()) return null;
    try {
      final r = await ApiClient().get('/api/v1/courses/$courseId/bookmark').timeout(_timeout);
      if (r is! Map) return null;
      return CourseBookmark.fromJson(Map<String, dynamic>.from(r), courseId: courseId);
    } catch (_) {
      return null;
    }
  }
}
