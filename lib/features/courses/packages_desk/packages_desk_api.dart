// lib/features/courses/packages_desk/packages_desk_api.dart — the calls of the teacher's packages desk (D-2960):
//   desk      GET  /api/v1/courses/{id}/packages/desk                 totals + one row per package (404: not mine)
//   bookings  GET  /api/v1/courses/{id}/packages/bookings             every booking, filtered and paged
//   decide    POST /api/v1/packages/{id}/enrollments/{eid}/decide     accept | decline (decline also withdraws an
//                                                                      unpaid acceptance); 409 request_closed /
//                                                                      time_taken; `times` = the teacher confirms other
//                                                                      weekly times (D-2936; 409 time_taken, 422 times_invalid)
//   package   GET  /api/v1/packages/{id}                              the package view: its `offer` (the free slots of a
//                                                                      slots package) and its course (a notification tap)
//   chat      POST /api/v1/packages/{id}/enrollments/{eid}/chat       opens (or finds) the teacher's chat with the booking's
//                                                                      student: {peer_id?, conversation_id?}; 404 = an
//                                                                      older server (the button hides)
// Through ApiClient, or a [PkdTransport] in tests (the calls and their paths are what the tests check).
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';

/// One HTTP call: GET when [body] is null and [post] is false.
typedef PkdTransport = Future<dynamic> Function(String path, {Map<String, dynamic>? query, Object? body, bool post});

class PackagesDeskApi {
  PackagesDeskApi({PkdTransport? transport}) : _send = transport ?? _client;

  final PkdTransport _send;

  static Future<dynamic> _client(String path, {Map<String, dynamic>? query, Object? body, bool post = false}) =>
      post ? ApiClient().post(path, body: body, queryParams: query) : ApiClient().get(path, queryParams: query);

  static const pageSize = 30;

  Future<PackagesDesk> desk(int courseId) async => PackagesDesk.fromJson(await _send('/api/v1/courses/$courseId/packages/desk', post: false));

  Future<PkdBookingsPage> bookings(int courseId, {String status = 'open', int? packageId, int skip = 0, int limit = pageSize}) async =>
      PkdBookingsPage.fromJson(await _send('/api/v1/courses/$courseId/packages/bookings', post: false, query: {
        'status': status,
        'package_id': ?packageId,
        'skip': skip,
        'limit': limit,
      }));

  /// The package view (owner): its offer and its course id.
  Future<({PackageOffer offer, int? courseId})> package(int packageId) async {
    final r = await _send('/api/v1/packages/$packageId', post: false);
    final m = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    return (offer: PackageOffer.fromJson(m), courseId: int.tryParse('${m['course_id'] ?? ''}'));
  }

  /// The chat with the booking's student (D-2940): the person to open it with (the server's `peer_id`, else null:
  /// the caller uses the student's id) and the conversation, when the server names one.
  Future<({int? peerId, int? conversationId})> chat(int packageId, int enrollmentId) async {
    final r = await _send('/api/v1/packages/$packageId/enrollments/$enrollmentId/chat', post: true, body: const <String, dynamic>{});
    final m = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    final peer = m['peer_id'] ?? m['peer'] ?? m['user_id'];
    final conv = m['conversation_id'] ?? m['id'];
    return (peerId: peer is num ? peer.toInt() : int.tryParse('${peer ?? ''}'), conversationId: conv is num ? conv.toInt() : int.tryParse('${conv ?? ''}'));
  }

  /// [accept] false = decline (from `requested`) or withdraw (from `approved`, unpaid); [reason] ≤ 300, optional.
  Future<void> decide(int packageId, int enrollmentId, {required bool accept, String? reason, List<PkdTime>? times}) async {
    final r = reason?.trim() ?? '';
    await _send('/api/v1/packages/$packageId/enrollments/$enrollmentId/decide', post: true, body: {
      'action': accept ? 'accept' : 'decline',
      if (r.isNotEmpty) 'reason': r.length > 300 ? r.substring(0, 300) : r,
      if (times != null && times.isNotEmpty) 'times': [for (final t in times) t.toJson()],
    });
  }
}
