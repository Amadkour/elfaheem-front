// lib/features/org/govorg/go_space_api.dart — the gov-org Phase 6 API (B8), prefix /api/v1/org/orgs/{id}/govorg/sp,
// and the public door QR /api/v1/public/govorg/spaces/{org}/{token}.
// Back: features/org/govorg/api/govorg_spaces_router.py, govorg_public_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_space_models.dart';

class GoSpaceApi {
  GoSpaceApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/sp';

  // ── spaces ────────────────────────────────────────────────────────────
  Future<(List<GoSpace>, bool)> spaces({String? type, bool freeNow = false}) async {
    final q = [if (type != null) 'type=$type', if (freeNow) 'free_now=true'].join('&');
    final j = asMap(await _api.get('$base/spaces${q.isEmpty ? '' : '?$q'}'));
    return ([for (final s in asMapList(j['spaces'])) GoSpace.fromJson(s)], j['can_create'] == true);
  }

  Future<List<GoSpace>> mine() async => [for (final s in asMapList(asMap(await _api.get('$base/spaces/mine'))['spaces'])) GoSpace.fromJson(s)];
  Future<GoSpace> space(int id) async => GoSpace.fromJson(asMap(await _api.get('$base/spaces/$id')));
  Future<dynamic> createSpace(Map<String, dynamic> body) => _api.post('$base/spaces', body: body);
  Future<dynamic> updateSpace(int id, Map<String, dynamic> body) => _api.put('$base/spaces/$id', body: body);
  Future<dynamic> setStatus(int id, String status) => _api.post('$base/spaces/$id/status', body: {'status': status});
  Future<dynamic> saveReadiness(int id, List<Map<String, dynamic>> lines, {bool sign = false}) =>
      _api.put('$base/readiness/$id', body: {'lines': lines, 'sign': sign});
  Future<dynamic> updateItem(int id, Map<String, dynamic> body) => _api.put('$base/items/$id', body: body);

  // ── bookings ──────────────────────────────────────────────────────────
  Future<List<GoRoomOption>> findRooms(String on, String start, String end, int count) async =>
      [for (final r in asMapList(asMap(await _api.get('$base/rooms/find?on=$on&start=$start&end=$end&count=$count'))['rooms'])) GoRoomOption.fromJson(r)];
  Future<dynamic> book(int spaceId, String purpose, int attendees, String on, String start, String end) => _api.post('$base/bookings', body: {
        'space_id': spaceId,
        'purpose': purpose,
        'attendees': attendees,
        'slots': [
          {'date': on, 'from': start, 'to': end},
        ],
      });
  Future<List<GoBooking>> inbox() async => [for (final b in asMapList(asMap(await _api.get('$base/bookings/inbox'))['bookings'])) GoBooking.fromJson(b)];
  Future<List<GoBooking>> myBookings() async => [for (final b in asMapList(asMap(await _api.get('$base/bookings/mine'))['bookings'])) GoBooking.fromJson(b)];
  Future<dynamic> bookingAction(int id, String action, {String? reason}) => _api.post('$base/bookings/$id/$action', body: {'reason': ?reason});

  // ── tickets ───────────────────────────────────────────────────────────
  Future<dynamic> report(int spaceId, String sector, {String? description, bool blocks = false}) =>
      _api.post('$base/tickets', body: {'space_id': spaceId, 'sector': sector, 'description': ?description, 'blocks_use': blocks});
  Future<GoBoard> board() async => GoBoard.fromJson(asMap(await _api.get('$base/tickets/board')));
  Future<GoTicket> ticket(int id) async => GoTicket.fromJson(asMap(await _api.get('$base/tickets/$id')));
  Future<dynamic> ticketAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/tickets/$id/$action', body: body);

  // ── timetable ─────────────────────────────────────────────────────────
  Future<List<GoTtVersion>> versions() async => [for (final v in asMapList(asMap(await _api.get('$base/tt/versions'))['versions'])) GoTtVersion.fromJson(v)];
  Future<dynamic> createVersion(int termId) => _api.post('$base/tt/versions', body: {'term_id': termId});
  Future<GoTtGrid> grid(int vid) async => GoTtGrid.fromJson(asMap(await _api.get('$base/tt/versions/$vid')));
  Future<dynamic> place(int vid, {int? activityId, int? slotId, required String day, required int periodId, int? roomId}) =>
      _api.post('$base/tt/versions/$vid/place', body: {'activity_id': ?activityId, 'slot_id': ?slotId, 'day': day, 'period_id': periodId, 'room_id': ?roomId});
  Future<dynamic> unplace(int vid, int slotId) => _api.delete('$base/tt/versions/$vid/placements/$slotId');
  Future<dynamic> lock(int vid, int slotId, bool locked) => _api.post('$base/tt/versions/$vid/placements/$slotId/lock', body: {'locked': locked});
  Future<List<Map<String, dynamic>>> suggest(int vid, int activityId) async =>
      asMapList(asMap(await _api.post('$base/tt/versions/$vid/suggest', body: {'activity_id': activityId}))['suggestions']);
  Future<Map<String, dynamic>> autoplace(int vid) async => asMap(await _api.post('$base/tt/versions/$vid/autoplace'));
  Future<dynamic> undo(int vid) => _api.post('$base/tt/versions/$vid/undo');
  Future<dynamic> versionAction(int vid, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/tt/versions/$vid/$action', body: body);
  Future<List<GoLoadRow>> loads(int vid) async => [for (final r in asMapList(asMap(await _api.get('$base/tt/versions/$vid/loads'))['rows'])) GoLoadRow.fromJson(r)];

  // ── plans ─────────────────────────────────────────────────────────────
  Future<List<GoPlan>> plans() async => [for (final p in asMapList(asMap(await _api.get('$base/plans'))['plans'])) GoPlan.fromJson(p)];
  Future<GoPlan> plan(int id) async => GoPlan.fromJson(asMap(await _api.get('$base/plans/$id')));

  // ── the door QR (public, no sign-in) ──────────────────────────────────
  static String publicBase(int orgId, String token) => '/api/v1/public/govorg/spaces/$orgId/$token';
  Future<GoQrCard> qrCard(String token) async => GoQrCard.fromJson(asMap(await _api.get(publicBase(orgId, token), auth: false)));
  Future<Map<String, dynamic>> qrReport(String token, {required String sector, int? itemId, bool blocks = false, required String name, required String phone, String? description}) async =>
      asMap(await _api.post('${publicBase(orgId, token)}/fault', auth: false, body: {
        'sector': sector,
        'space_item_id': ?itemId,
        'blocks_use': blocks,
        'name': name,
        'phone': phone,
        'description': ?description,
      }));
}
