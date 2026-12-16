// lib/features/org/govorg/go_pg_api.dart — the gov-org Phase 10 API (B7), prefix /api/v1/org/orgs/{id}/govorg/pg.
// Back: features/org/govorg/api/govorg_postgrad_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_pg_models.dart';

class GoPgApi {
  GoPgApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/pg';

  Future<GoPgHome> home() async => GoPgHome.fromJson(asMap(await _api.get('$base/home')));
  Future<Map<String, dynamic>> me() async => asMap(await _api.get('$base/me'));

  // ── postgraduate files ────────────────────────────────────────────────
  Future<List<GoPgRow>> students({bool risk = false}) async =>
      [for (final r in asMapList(asMap(await _api.get('$base/enrollments${risk ? '?risk=true' : ''}'))['enrollments'])) GoPgRow.fromJson(r)];
  Future<GoPgFile> file(int id) async => GoPgFile.fromJson(asMap(await _api.get('$base/enrollments/$id')));
  Future<dynamic> act(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/enrollments/$id/$action', body: body);
  Future<dynamic> extensionMemos(List<int> ids) => _api.post('$base/radar/extension_memos', body: {'enrollment_ids': ids});
  Future<List<GoPgRadarItem>> radar() async => [for (final r in asMapList(asMap(await _api.get('$base/radar'))['items'])) GoPgRadarItem.fromJson(r)];
  Future<List<GoPgSeat>> seats() async => [for (final s in asMapList(asMap(await _api.get('$base/seats'))['seats'])) GoPgSeat.fromJson(s)];

  // ── research ──────────────────────────────────────────────────────────
  Future<List<GoPgPublication>> publications({bool mine = true}) async =>
      [for (final p in asMapList(asMap(await _api.get('$base/publications?mine=$mine'))['publications'])) GoPgPublication.fromJson(p)];
  Future<dynamic> verifyPublication(int id) => _api.post('$base/publications/$id/verify');
  Future<dynamic> addPublication(Map<String, dynamic> body) => _api.post('$base/publications', body: body);
  Future<GoPgCalc> calculate(int publicationId) async => GoPgCalc.fromJson(asMap(await _api.post('$base/calculate', body: {'publication_id': publicationId})));
  Future<List<GoPgClaim>> claims({bool mine = false}) async =>
      [for (final c in asMapList(asMap(await _api.get('$base/claims?mine=$mine'))['claims'])) GoPgClaim.fromJson(c)];
  Future<GoPgClaim> claim(int id) async => GoPgClaim.fromJson(asMap(await _api.get('$base/claims/$id')));
  Future<dynamic> submitClaim(int publicationId, List<String> proofs) =>
      _api.post('$base/claims', body: {'publication_id': publicationId, 'proofs': proofs, 'declaration': true});
  Future<dynamic> claimAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/claims/$id/$action', body: body);

  // ── cultural relations ────────────────────────────────────────────────
  Future<List<GoPgMobility>> mobility() async => [for (final m in asMapList(asMap(await _api.get('$base/mobility'))['cases'])) GoPgMobility.fromJson(m)];
  Future<dynamic> mobilityAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/mobility/$id/$action', body: body);

  // ── library ───────────────────────────────────────────────────────────
  Future<GoPgDesk> desk({int? userId}) async => GoPgDesk.fromJson(asMap(await _api.get('$base/lib/desk${userId == null ? '' : '?user_id=$userId'}')));
  Future<dynamic> lend(int userId, String title, String kind) => _api.post('$base/lib/loans', body: {'user_id': userId, 'title': title, 'kind': kind});
  Future<dynamic> loanAction(int id, String action) => _api.post('$base/lib/loans/$id/$action');
  Future<dynamic> deposit(int userId) => _api.post('$base/lib/deposits', body: {'user_id': userId});

  // ── editors ───────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> profiles() async => asMap(await _api.get('$base/profiles'));
  Future<dynamic> saveProfile(String degree, Map<String, int> numbers) => _api.put('$base/profiles/$degree', body: {'numbers': numbers});
  Future<Map<String, dynamic>> schemes() async => asMap(await _api.get('$base/schemes'));
  Future<dynamic> createScheme(Map<String, dynamic> body) => _api.post('$base/schemes', body: body);
  Future<dynamic> saveScheme(int id, Map<String, dynamic> body) => _api.put('$base/schemes/$id', body: body);
  Future<dynamic> schemeAction(int id, String action) => _api.post('$base/schemes/$id/$action');
  Future<dynamic> tryScheme(int id, Map<String, dynamic> publication) => _api.post('$base/schemes/$id/try', body: {'publication': publication});
  Future<dynamic> committeeAction(int id, String action, Map<String, dynamic> body) => _api.post('$base/committees/$id/$action', body: body);
}
