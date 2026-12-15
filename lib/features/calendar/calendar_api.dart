// lib/features/calendar/calendar_api.dart — calls of the smart calendar (../back/routers/calendar_router.py).
//
//   GET    /api/v1/me/calendar[?detail=true] · /depts/{id} · /people          POST /busy
//   POST   /meetings/quick ("Meet now": online, private, starts now — live-rooms-spec §7; with `course_id` the
//          course's meeting: its students are invited, D-1723)
//   POST   /meetings · GET|PATCH|DELETE /meetings/{id} · POST /meetings/{id}/respond|accept-proposal|join
//   POST   /api/v1/org/orgs/{o}/complaints/{c}/meeting          (a complaint / request → a meeting with its sender)
//   POST   /series · GET|PATCH|DELETE /series/{id} · PATCH|DELETE /series/{id}/occurrences/{date}
//   POST   /series/{id}/occurrences/{date}/open → {meeting_id}   (repeating meetings, Learning Hub v2 §4 + C5/C6)
//
// Every call has a timeout, so no calendar screen ever spins forever.
library;

import 'dart:async';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import 'package:flutter_education_app/features/payments/points/points_api.dart' show pointsCodeText, pointsErrorCode;
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;

const _base = '/api/v1/me/calendar';
const calTimeout = Duration(seconds: 25);

abstract class CalendarApi {
  /// [detail]: one-date changes with the answers, cancelled dates and exam-window pauses (the schedule page).
  Future<dynamic> feed(String start, String end, {int? orgId, int? deptId, bool detail = false});
  Future<dynamic> meeting(int id);
  Future<dynamic> create(Map<String, dynamic> body);

  /// "Meet now": no title (the server names it after its start), [minutes] 15..240 (server default 60).
  /// [courseId]: the course's meeting — its teacher only, its students invited, named after the course (D-1723).
  Future<dynamic> quick({int? orgId, int? minutes, int? courseId});
  Future<dynamic> update(int id, Map<String, dynamic> body);
  Future<dynamic> cancel(int id);
  Future<dynamic> respond(int id, Map<String, dynamic> body);
  Future<dynamic> acceptProposal(int id, int attendeeId);

  /// The time stays; the invitee who proposed another one is asked again.
  Future<dynamic> ignoreProposal(int id, int attendeeId);
  Future<dynamic> busy(Map<String, dynamic> body);
  Future<dynamic> people({int? orgId, String? q});
  Future<dynamic> join(int id);
  Future<dynamic> complaintMeeting(int orgId, int complaintId, Map<String, dynamic> body);

  /// A repeating meeting: the meeting fields + `rule` + `reminder_minutes` (+ `course_id`); 409 `attendees_busy`.
  Future<dynamic> createSeries(Map<String, dynamic> body);
  Future<dynamic> series(int id);

  /// The course's active series with their coming dates → `{items: [...]}` (the course page's Sessions tab, D-1660).
  Future<dynamic> courseSeries(int courseId);

  /// The series from [fromDate] ("YYYY-MM-DD", local; null = today) on: the server splits it, past dates keep the
  /// old one (contract C6).
  Future<dynamic> updateSeries(int id, Map<String, dynamic> body, {String? fromDate});

  /// Ends the series from [fromDate] (null = today).
  Future<dynamic> endSeries(int id, {String? fromDate});

  /// The meeting row of a date (idempotent, contract C5) → `{meeting_id}`; the join button calls it.
  Future<dynamic> openOccurrence(int seriesId, String date);

  /// [date] "YYYY-MM-DD": edit one occurrence (`starts_at`, `ends_at`, `title`, `notes`, `location`).
  Future<dynamic> updateOccurrence(int seriesId, String date, Map<String, dynamic> body);
  Future<dynamic> cancelOccurrence(int seriesId, String date);
}

class RemoteCalendarApi implements CalendarApi {
  const RemoteCalendarApi();

  ApiClient get _api => ApiClient();

  @override
  Future<dynamic> feed(String start, String end, {int? orgId, int? deptId, bool detail = false}) => (deptId != null
          ? _api.get('$_base/depts/$deptId', queryParams: {'start': start, 'end': end})
          : _api.get(_base, queryParams: {'start': start, 'end': end, 'org_id': ?orgId, if (detail) 'detail': 'true'}))
      .timeout(calTimeout);

  @override
  Future<dynamic> meeting(int id) => _api.get('$_base/meetings/$id').timeout(calTimeout);

  @override
  Future<dynamic> create(Map<String, dynamic> body) => _api.post('$_base/meetings', body: body).timeout(calTimeout);

  @override
  Future<dynamic> quick({int? orgId, int? minutes, int? courseId}) => _api
      .post('$_base/meetings/quick', body: {'org_id': ?orgId, 'minutes': ?minutes, 'course_id': ?courseId})
      .timeout(calTimeout);

  @override
  Future<dynamic> update(int id, Map<String, dynamic> body) =>
      _api.patch('$_base/meetings/$id', body: body).timeout(calTimeout);

  @override
  Future<dynamic> cancel(int id) => _api.delete('$_base/meetings/$id').timeout(calTimeout);

  @override
  Future<dynamic> respond(int id, Map<String, dynamic> body) =>
      _api.post('$_base/meetings/$id/respond', body: body).timeout(calTimeout);

  @override
  Future<dynamic> acceptProposal(int id, int attendeeId) =>
      _api.post('$_base/meetings/$id/accept-proposal', body: {'attendee_id': attendeeId}).timeout(calTimeout);

  @override
  Future<dynamic> ignoreProposal(int id, int attendeeId) =>
      _api.post('$_base/meetings/$id/ignore-proposal', body: {'attendee_id': attendeeId}).timeout(calTimeout);

  @override
  Future<dynamic> busy(Map<String, dynamic> body) => _api.post('$_base/busy', body: body).timeout(calTimeout);

  @override
  Future<dynamic> people({int? orgId, String? q}) => _api.get('$_base/people', queryParams: {
        'org_id': ?orgId,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      }).timeout(calTimeout);

  @override
  Future<dynamic> join(int id) => _api.post('$_base/meetings/$id/join').timeout(calTimeout);

  @override
  Future<dynamic> complaintMeeting(int orgId, int complaintId, Map<String, dynamic> body) =>
      _api.post('/api/v1/org/orgs/$orgId/complaints/$complaintId/meeting', body: body).timeout(calTimeout);

  @override
  Future<dynamic> createSeries(Map<String, dynamic> body) => _api.post('$_base/series', body: body).timeout(calTimeout);

  @override
  Future<dynamic> series(int id) => _api.get('$_base/series/$id').timeout(calTimeout);

  @override
  Future<dynamic> courseSeries(int courseId) =>
      _api.get('$_base/series', queryParams: {'course_id': courseId}).timeout(calTimeout);

  @override
  Future<dynamic> updateSeries(int id, Map<String, dynamic> body, {String? fromDate}) =>
      _api.patch('$_base/series/$id', body: {...body, 'from_date': ?fromDate}).timeout(calTimeout);

  @override
  Future<dynamic> endSeries(int id, {String? fromDate}) =>
      _api.delete('$_base/series/$id', queryParams: {'from_date': ?fromDate}).timeout(calTimeout);

  @override
  Future<dynamic> openOccurrence(int seriesId, String date) =>
      _api.post('$_base/series/$seriesId/occurrences/$date/open').timeout(calTimeout);

  @override
  Future<dynamic> updateOccurrence(int seriesId, String date, Map<String, dynamic> body) =>
      _api.patch('$_base/series/$seriesId/occurrences/$date', body: body).timeout(calTimeout);

  @override
  Future<dynamic> cancelOccurrence(int seriesId, String date) =>
      _api.delete('$_base/series/$seriesId/occurrences/$date').timeout(calTimeout);
}

/// The 409 `attendees_busy` list of an error (empty for any other error).
List<Map<String, dynamic>> calBusyOf(Object e) {
  final x = ApiException.from(e);
  if (x.statusCode != 409) return const [];
  final d = ApiException.asMap(x.body)?['detail'];
  if (d is! Map || d['code'] != 'attendees_busy' || d['busy'] is! List) return const [];
  return [for (final b in d['busy'] as List) if (b is Map) Map<String, dynamic>.from(b)];
}

/// The times everyone is free of a 409 `attendees_busy` (`free_slots`, UTC; none on a repeating meeting).
List<(DateTime, DateTime)> calFreeSlotsOf(Object e) {
  final d = ApiException.asMap(ApiException.from(e).body)?['detail'];
  if (d is! Map || d['free_slots'] is! List) return const [];
  DateTime? at(Object? v) => parseUtc(v?.toString());
  return [
    for (final s in d['free_slots'] as List)
      if (s is Map)
        if ((at(s['starts_at']), at(s['ends_at'])) case (final DateTime a, final DateTime b)) (a, b),
  ];
}

/// User-facing text of any calendar error (timeouts included).
String calErrorText(Object e) {
  if (e is TimeoutException) return ApiMessages.timeout;
  final code = pointsErrorCode(e);
  if (_meetingCodes.contains(code)) return pointsCodeText(code) ?? ApiException.from(e).message;
  // the calendar's own wording for two shared codes; every other code (the series ones too) in apiErrorText (D-1646)
  switch (code) {
    case 'too_long':
      return t('الاجتماع أطول من المسموح', 'The meeting is longer than allowed');
    case 'course_forbidden':
      return t('يستطيع مدرّس المقرر فقط فعل ذلك', 'Only the course teacher can do this');
  }
  return apiErrorText(ApiException.from(e));
}

/// Meeting codes of live-rooms-spec §7 – §8 with app texts (points_api.dart).
const _meetingCodes = {'student_meeting_online_private', 'live_plan_required', 'meeting_time_limit', 'plan_not_needed'};
