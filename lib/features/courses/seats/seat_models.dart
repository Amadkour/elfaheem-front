// lib/features/courses/seats/seat_models.dart — remote / in-person seats of a course, taken by request
// (server migration 0227, features/courses/seat_requests.py). Plain values and the calls; no widget.
//
//   GET    /api/v1/courses/{id}/seat-plan            SeatPlan: the modes, which are full, my request
//   POST   /api/v1/courses/{id}/seat-requests        {mode, note?}
//   DELETE /api/v1/courses/{id}/seat-requests/mine   cancel my open request
//   GET    /api/v1/me/seat-requests?status&mode&course_id&page   the teacher's inbox + the seats of each course
//   POST   /api/v1/seat-requests/{id}/accept | /decline {reason?} | /release {reason?}
//
// A mode is `online` (shown as "Remote") or `in_person`, the same words as the course's `delivery_mode`.
// Kill switch `courses.seat_requests`: off = nothing of this is drawn and no call is made.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/display/display_sync.dart' show parseServerUtc;

const String kSeatRequestsFeature = 'courses.seat_requests';

bool seatRequestsOff() => AppConfig.disableList.contains(kSeatRequestsFeature);

const List<String> kSeatModes = ['online', 'in_person'];

/// The modes a course offers, from its `delivery_mode` (online | in_person | both).
List<String> seatModesOf(String deliveryMode) => switch (deliveryMode) {
      'both' => kSeatModes,
      'in_person' => const ['in_person'],
      _ => const ['online'],
    };

String seatModeLabel(String mode) => mode == 'in_person' ? 'sd_in_person'.tr : 'sd_remote'.tr;

IconData seatModeIcon(String mode) => mode == 'in_person' ? Icons.place_outlined : Icons.videocam_outlined;

Map<String, dynamic> _map(Object? v) => v is Map ? v.map((k, x) => MapEntry('$k', x)) : <String, dynamic>{};
int? _intOrNull(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
String? _strOrNull(Object? v) {
  final s = v is String ? v.trim() : '';
  return s.isEmpty ? null : s;
}

/// One mode of a course. A student gets [full] only; the teacher also the counts ([accepted], [left], [pending]).
class SeatMode {
  const SeatMode({required this.mode, this.capacity, this.full = false, this.accepted, this.left, this.pending = 0});

  factory SeatMode.fromJson(Object? raw) {
    final j = _map(raw);
    return SeatMode(
      mode: '${j['mode'] ?? 'online'}',
      capacity: _intOrNull(j['capacity']),
      full: j['full'] == true,
      accepted: _intOrNull(j['accepted']),
      left: _intOrNull(j['left']),
      pending: _intOrNull(j['pending']) ?? 0,
    );
  }

  final String mode;

  /// Null = no limit.
  final int? capacity;
  final bool full;
  final int? accepted, left;
  final int pending;
}

/// pending | accepted | declined | cancelled | released.
class SeatRequest {
  const SeatRequest({
    required this.id,
    required this.courseId,
    required this.mode,
    this.status = 'pending',
    this.note,
    this.reason,
    this.createdAt,
    this.decidedAt,
    this.address,
    this.studentId,
    this.studentName = '',
    this.studentAvatar,
    this.courseNameAr,
    this.courseNameEn,
  });

  factory SeatRequest.fromJson(Object? raw) {
    final j = _map(raw);
    final st = _map(j['student']);
    return SeatRequest(
      id: _intOrNull(j['id']) ?? 0,
      courseId: _intOrNull(j['course_id']) ?? 0,
      mode: '${j['mode'] ?? 'online'}',
      status: '${j['status'] ?? 'pending'}',
      note: _strOrNull(j['note']),
      reason: _strOrNull(j['reason']),
      createdAt: parseServerUtc(j['created_at']),
      decidedAt: parseServerUtc(j['decided_at']),
      address: _strOrNull(j['address']),
      studentId: _intOrNull(st['id'] ?? j['student_id']),
      studentName: _strOrNull(st['name']) ?? '',
      studentAvatar: _strOrNull(st['avatar_url']),
      courseNameAr: _strOrNull(j['course_name_ar']),
      courseNameEn: _strOrNull(j['course_name_en']),
    );
  }

  final int id, courseId;
  final String mode, status;

  /// The student's words.
  final String? note;

  /// The teacher's words on a decline or a release.
  final String? reason;
  final DateTime? createdAt, decidedAt;

  /// The private in-person address: only on my own accepted in-person request.
  final String? address;
  final int? studentId;
  final String studentName;
  final String? studentAvatar;
  final String? courseNameAr, courseNameEn;

  bool get pending => status == 'pending';
  bool get accepted => status == 'accepted';

  /// Still holds a place in the queue or a seat.
  bool get open => pending || accepted;

  String get courseName => _pick(courseNameAr, courseNameEn);
}

String _pick(String? ar, String? en) {
  final a = ar ?? '', e = en ?? '';
  return AppConfig.lang == 'ar' ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
}

/// What the course page needs. [enabled] false = the course is joined as before.
class SeatPlan {
  const SeatPlan({this.enabled = false, this.modes = const [], this.place, this.myRequest, this.enrolled = false});

  factory SeatPlan.fromJson(Object? raw) {
    final j = _map(raw);
    return SeatPlan(
      enabled: j['enabled'] == true,
      modes: [for (final m in (j['modes'] as List? ?? const [])) SeatMode.fromJson(m)],
      place: _strOrNull(j['place']),
      myRequest: j['my_request'] is Map ? SeatRequest.fromJson(j['my_request']) : null,
      enrolled: j['enrolled'] == true,
    );
  }

  final bool enabled, enrolled;
  final List<SeatMode> modes;

  /// Where the teacher teaches in person (city / area).
  final String? place;
  final SeatRequest? myRequest;
}

/// A course of mine that is joined by request, with its seats.
class SeatCourse {
  const SeatCourse({required this.id, this.nameAr, this.nameEn, this.programKind = 'course', this.modes = const []});

  factory SeatCourse.fromJson(Object? raw) {
    final j = _map(raw);
    return SeatCourse(
      id: _intOrNull(j['id']) ?? 0,
      nameAr: _strOrNull(j['name_ar']),
      nameEn: _strOrNull(j['name_en']),
      programKind: '${j['program_kind'] ?? 'course'}',
      modes: [for (final m in (j['modes'] as List? ?? const [])) SeatMode.fromJson(m)],
    );
  }

  final int id;
  final String? nameAr, nameEn;
  final String programKind;
  final List<SeatMode> modes;

  String get name => _pick(nameAr, nameEn);
}

class SeatInbox {
  const SeatInbox({this.courses = const [], this.items = const [], this.pending = 0, this.total = 0});

  factory SeatInbox.fromJson(Object? raw) {
    final j = _map(raw);
    return SeatInbox(
      courses: [for (final c in (j['courses'] as List? ?? const [])) SeatCourse.fromJson(c)],
      items: [for (final r in (j['items'] as List? ?? const [])) SeatRequest.fromJson(r)],
      pending: _intOrNull(j['pending']) ?? 0,
      total: _intOrNull(j['total']) ?? 0,
    );
  }

  final List<SeatCourse> courses;
  final List<SeatRequest> items;
  final int pending, total;
}

class SeatsApi {
  SeatsApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<SeatPlan> plan(Object courseId) async => SeatPlan.fromJson(await _api.get('/api/v1/courses/$courseId/seat-plan'));

  Future<SeatRequest> send(Object courseId, {required String mode, String? note}) async {
    final n = note?.trim() ?? '';
    return SeatRequest.fromJson(
        await _api.post('/api/v1/courses/$courseId/seat-requests', body: {'mode': mode, if (n.isNotEmpty) 'note': n}));
  }

  Future<SeatRequest> cancel(Object courseId) async =>
      SeatRequest.fromJson(await _api.delete('/api/v1/courses/$courseId/seat-requests/mine'));

  /// [status] null = every state; [mode] null = both.
  Future<SeatInbox> inbox({String? status = 'pending', String? mode, int? courseId, int page = 1}) async =>
      SeatInbox.fromJson(await _api.get('/api/v1/me/seat-requests', queryParams: {
        'status': ?status,
        'mode': ?mode,
        'course_id': ?courseId,
        'page': page,
      }));

  Future<SeatRequest> accept(int id) async => SeatRequest.fromJson(await _api.post('/api/v1/seat-requests/$id/accept'));

  Future<SeatRequest> decline(int id, {String? reason}) async =>
      SeatRequest.fromJson(await _api.post('/api/v1/seat-requests/$id/decline', body: {'reason': ?_strOrNull(reason)}));

  Future<SeatRequest> release(int id, {String? reason}) async =>
      SeatRequest.fromJson(await _api.post('/api/v1/seat-requests/$id/release', body: {'reason': ?_strOrNull(reason)}));
}
