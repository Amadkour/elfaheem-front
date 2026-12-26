// lib/features/courses/seats/seat_models.dart — remote / in-person seats of a course, taken by request
// (server migration 0227, features/courses/seat_requests.py). Plain values and the calls; no widget.
//
//   GET    /api/v1/courses/{id}/seat-plan            SeatPlan: the modes, which are full, my request
//   POST   /api/v1/courses/{id}/seat-requests        {mode, note?, contact?}   mode online | in_person | home
//   PUT    /api/v1/courses/{id}/seat-requests/mine/contact   {contact}   a home visit's details, while the request is open
//   DELETE /api/v1/courses/{id}/seat-requests/mine   cancel my open request
//   GET    /api/v1/me/seat-requests?status&mode&course_id&page   the teacher's inbox + the seats of each course
//   POST   /api/v1/seat-requests/{id}/accept | /decline {reason?} | /release {reason?}
//
// A mode is `online` (shown as "Remote") or `in_person`, the same words as the course's `delivery_mode`.
// Kill switch `courses.seat_requests`: off = nothing of this is drawn and no call is made.
library;

import 'package:flutter_education_app/core/app_market.dart';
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

/// The modes the teacher's inbox can filter by: the two above and the home visit (server 0235, `courses.home_visits`).
const List<String> kSeatInboxModes = ['online', 'in_person', 'home'];

String seatModeLabel(String mode) => switch (mode) {
      'in_person' => 'sd_in_person'.tr,
      'home' => 'r2_seat_mode_home'.tr,
      _ => 'sd_remote'.tr,
    };

/// The student-facing name: «في المركز» for the centre, where the teacher's inbox says plain «حضوري».
String seatModeCardLabel(String mode) => mode == 'in_person' ? 'r2_seat_mode_center'.tr : seatModeLabel(mode);

IconData seatModeIcon(String mode) => switch (mode) {
      'in_person' => Icons.place_outlined,
      'home' => Icons.home_outlined,
      _ => Icons.videocam_outlined,
    };

Map<String, dynamic> _map(Object? v) => v is Map ? v.map((k, x) => MapEntry('$k', x)) : <String, dynamic>{};
int? _intOrNull(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
String? _strOrNull(Object? v) {
  final s = v is String ? v.trim() : '';
  return s.isEmpty ? null : s;
}

/// One mode of a course. A student gets [full] only; the teacher also the counts ([accepted], [left], [pending]).
class SeatMode {
  const SeatMode({
    required this.mode,
    this.capacity,
    this.full = false,
    this.accepted,
    this.left,
    this.pending = 0,
    this.availability,
    this.price,
    this.isFree = false,
    this.needsContact = false,
    this.autoAccept = false,
    this.paid,
  });

  factory SeatMode.fromJson(Object? raw) {
    final j = _map(raw);
    return SeatMode(
      mode: '${j['mode'] ?? 'online'}',
      capacity: _intOrNull(j['capacity']),
      full: j['full'] == true,
      accepted: _intOrNull(j['accepted']),
      left: _intOrNull(j['left']),
      pending: _intOrNull(j['pending']) ?? 0,
      availability: _strOrNull(j['availability']),
      price: j['price'] is num ? (j['price'] as num).toDouble() : double.tryParse('${j['price'] ?? ''}'),
      isFree: j['is_free'] == true,
      needsContact: j['needs_contact'] == true || '${j['mode']}' == 'home',
      autoAccept: j['auto_accept'] == true,
      paid: _intOrNull(j['paid']),
    );
  }

  final String mode;

  /// open | few | full (what a learner sees); null from an older server.
  final String? availability;

  /// The default plan's price in this place; null = not sent.
  final double? price;
  final bool isFree;

  /// A home visit asks for the student's contact details first.
  final bool needsContact, autoAccept;

  /// The learner's chip: open | few | full. `left` is only sent for few.
  String get chip => full || availability == 'full' ? 'full' : (availability == 'few' ? 'few' : 'open');
  bool get soldOut => chip == 'full';

  /// Null = no limit.
  final int? capacity;
  final bool full;
  final int? accepted, left;
  final int pending;

  /// Staff only (D-2910): the seats that count, accepted students who paid (or are paying). Null from an older server.
  final int? paid;
}

/// The details a student gives for a home visit (server `course_seat_contacts`, encrypted at rest).
class SeatContact {
  const SeatContact({this.name = '', this.phone = '', this.address = '', this.landmark, this.notes, this.areaId, this.areaName});

  factory SeatContact.fromJson(Object? raw) {
    final j = _map(raw);
    final area = _map(j['area']);
    final areaName = _pick(_strOrNull(area['name_ar']), _strOrNull(area['name_en']));
    return SeatContact(
      name: _strOrNull(j['name']) ?? '',
      phone: _strOrNull(j['phone']) ?? '',
      address: _strOrNull(j['address']) ?? '',
      landmark: _strOrNull(j['landmark']),
      notes: _strOrNull(j['notes']),
      areaId: _intOrNull(j['area_id'] ?? area['id']),
      areaName: areaName.isEmpty ? null : areaName,
    );
  }

  final String name, phone, address;
  final String? landmark, notes;
  final int? areaId;
  final String? areaName;

  /// The request body.
  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
        'area_id': ?areaId,
        'landmark': ?_strOrNull(landmark),
        'notes': ?_strOrNull(notes),
      };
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
    this.contact,
    this.studentId,
    this.studentName = '',
    this.studentAvatar,
    this.studentPhone,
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
      contact: j['contact'] is Map ? SeatContact.fromJson(j['contact']) : null,
      studentId: _intOrNull(st['id'] ?? j['student_id']),
      studentName: _strOrNull(st['name']) ?? '',
      studentAvatar: _strOrNull(st['avatar_url']),
      studentPhone: _strOrNull(st['phone']),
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

  /// A home visit's details: the student's own, or the teacher's view of them. Private: never logged.
  final SeatContact? contact;
  final int? studentId;
  final String studentName;
  final String? studentAvatar;

  /// The account's phone (the teacher's inbox, D-2910). Private: never logged.
  final String? studentPhone;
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
  const SeatPlan(
      {this.enabled = false, this.modes = const [], this.place, this.myRequest, this.enrolled = false, this.currency = AppMarket.fallbackCurrency});

  factory SeatPlan.fromJson(Object? raw) {
    final j = _map(raw);
    return SeatPlan(
      enabled: j['enabled'] == true,
      modes: [for (final m in (j['modes'] as List? ?? const [])) SeatMode.fromJson(m)],
      place: _strOrNull(j['place']),
      myRequest: j['my_request'] is Map ? SeatRequest.fromJson(j['my_request']) : null,
      enrolled: j['enrolled'] == true,
      currency: _strOrNull(j['currency']) ?? AppMarket.currencyCode,
    );
  }

  final bool enabled, enrolled;

  /// The code the mode prices are in.
  final String currency;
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

  /// A `home` request carries [contact] (the server answers 422 `contact_required` without it).
  Future<SeatRequest> send(Object courseId, {required String mode, String? note, SeatContact? contact}) async {
    final n = note?.trim() ?? '';
    return SeatRequest.fromJson(await _api.post('/api/v1/courses/$courseId/seat-requests',
        body: {'mode': mode, if (n.isNotEmpty) 'note': n, if (contact != null) 'contact': contact.toJson()}));
  }

  /// The student edits their details while the request is open.
  Future<SeatRequest> updateContact(Object courseId, SeatContact contact) async => SeatRequest.fromJson(
      await _api.put('/api/v1/courses/$courseId/seat-requests/mine/contact', body: {'contact': contact.toJson()}));

  Future<SeatRequest> cancel(Object courseId) async =>
      SeatRequest.fromJson(await _api.delete('/api/v1/courses/$courseId/seat-requests/mine'));

  /// [status] null = every state; [mode] null = both.
  Future<SeatInbox> inbox({String? status = 'pending', String? mode, int? courseId, int? studentId, int page = 1}) async =>
      SeatInbox.fromJson(await _api.get('/api/v1/me/seat-requests', queryParams: {
        'status': ?status,
        'mode': ?mode,
        'course_id': ?courseId,
        'student_id': ?studentId,
        'page': page,
      }));

  /// The teacher's acceptance per mode (D-2910): {online, in_person, home: auto | approve}, an unset mode shown as
  /// the server's default for it. The answer's `explicit` list is kept in [lastExplicit].
  Future<Map<String, String>> policy() async {
    final raw = await _api.get('/api/v1/me/teacher/seat-policy');
    lastExplicit = explicitModesOf(raw);
    return _policyOf(raw);
  }

  Future<Map<String, String>> setPolicy(String mode, String value) async {
    final raw = await _api.put('/api/v1/me/teacher/seat-policy', body: {'policy': {mode: value}});
    final ex = explicitModesOf(raw);
    lastExplicit = ex ?? {...?lastExplicit, mode};
    return _policyOf(raw);
  }

  /// The modes the teacher set himself, from the last [policy] / [setPolicy] answer; null = not told (an older
  /// server, or nothing read yet): the policy page then treats no mode as set.
  Set<String>? lastExplicit;

  /// The server's `explicit` list as a set; null when the answer has none.
  static Set<String>? explicitModesOf(Object? raw) {
    final ex = _map(raw)['explicit'];
    return ex is List ? {for (final m in ex) '$m'} : null;
  }

  /// The modes the teacher SET himself (the default of a new package's approval, D-2938): the server's `explicit`
  /// list names them; a mode not in it has no policy (the package form's own default applies). An older server sends
  /// no list and answers "approve" for an unset mode, so only its "auto" values are sure to be his.
  Future<Map<String, String>> explicitPolicy() async => explicitPolicyOf(await _api.get('/api/v1/me/teacher/seat-policy'));

  static Map<String, String> explicitPolicyOf(Object? raw) {
    final j = _map(raw);
    final all = _policyOf(j);
    final ex = j['explicit'];
    if (ex is List) {
      final set = {for (final m in ex) '$m'};
      return {for (final e in all.entries) if (set.contains(e.key)) e.key: e.value};
    }
    return {for (final e in all.entries) if (e.value == 'auto') e.key: e.value};
  }

  static Map<String, String> _policyOf(Object? raw) {
    final p = _map(_map(raw)['policy']);
    return {for (final m in const ['in_person', 'home', 'online']) m: p[m] == 'auto' ? 'auto' : 'approve'};
  }

  Future<SeatRequest> accept(int id) async => SeatRequest.fromJson(await _api.post('/api/v1/seat-requests/$id/accept'));

  Future<SeatRequest> decline(int id, {String? reason}) async =>
      SeatRequest.fromJson(await _api.post('/api/v1/seat-requests/$id/decline', body: {'reason': ?_strOrNull(reason)}));

  Future<SeatRequest> release(int id, {String? reason}) async =>
      SeatRequest.fromJson(await _api.post('/api/v1/seat-requests/$id/release', body: {'reason': ?_strOrNull(reason)}));
}
