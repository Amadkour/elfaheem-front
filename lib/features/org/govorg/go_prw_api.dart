// lib/features/org/govorg/go_prw_api.dart — the gov-org Phase 9 API (B3), prefix /api/v1/org/orgs/{id}/govorg/prw,
// and the public asset QR card /api/v1/public/govorg/assets/{org}/{token}.
// Back: features/org/govorg/api/govorg_prw_router.py, govorg_public_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_prw_models.dart';
import 'go_prw_more_models.dart';

class GoPrwApi {
  GoPrwApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/prw';

  // ── home, shelves ─────────────────────────────────────────────────────
  Future<PwHome> home() async => PwHome.fromJson(asMap(await _api.get('$base/home')));
  Future<PwShelves> shelves({int? warehouseId, String? q}) async {
    final p = [if (warehouseId != null) 'warehouse_id=$warehouseId', if (q != null && q.isNotEmpty) 'q=${Uri.encodeQueryComponent(q)}'].join('&');
    return PwShelves.fromJson(asMap(await _api.get('$base/shelves${p.isEmpty ? '' : '?$p'}')));
  }

  // ── receive ───────────────────────────────────────────────────────────
  Future<List<PwReceipt>> receipts() async => [for (final r in asMapList(asMap(await _api.get('$base/receipts'))['receipts'])) PwReceipt.fromJson(r)];
  Future<dynamic> postReceipt(int id) => _api.post('$base/receipts/$id/post');

  // ── issue ─────────────────────────────────────────────────────────────
  Future<List<PwIssue>> issueQueue() async => [for (final x in asMapList(asMap(await _api.get('$base/issues/queue'))['issues'])) PwIssue.fromJson(x)];
  Future<dynamic> fulfil(int id, Map<int, double> qty) => _api.post('$base/issues/$id/fulfil', body: {
        if (qty.isNotEmpty) 'qty': {for (final e in qty.entries) '${e.key}': e.value},
      });

  // ── custody ───────────────────────────────────────────────────────────
  Future<PwMyCustody> myCustody() async => PwMyCustody.fromJson(asMap(await _api.get('$base/custody/mine')));
  Future<PwCustodyList> custody(String tab) async => PwCustodyList.fromJson(asMap(await _api.get('$base/custody?tab=$tab')));
  Future<dynamic> ack(int id, {bool accept = true}) => _api.post('$base/custody/$id/ack', body: {'accept': accept});
  Future<dynamic> editAsset(int id, Map<String, dynamic> body) => _api.put('$base/assets/$id', body: body);
  Future<PwAsset> asset(int id) async => PwAsset.fromJson(asMap(await _api.get('$base/assets/$id')));

  // ── counts, disposals ─────────────────────────────────────────────────
  Future<List<PwStocktake>> stocktakes() async => [for (final s in asMapList(asMap(await _api.get('$base/stocktakes'))['stocktakes'])) PwStocktake.fromJson(s)];
  Future<PwStocktake> stocktake(int id) async => PwStocktake.fromJson(asMap(await _api.get('$base/stocktakes/$id')));
  Future<Map<String, dynamic>> counts(int id, List<Map<String, dynamic>> counts) async =>
      asMap(await _api.post('$base/stocktakes/$id/counts', body: {'counts': counts}));
  Future<dynamic> stocktakeAction(int id, String action) => _api.post('$base/stocktakes/$id/$action');
  Future<List<PwDisposal>> disposals() async => [for (final d in asMapList(asMap(await _api.get('$base/disposals'))['disposals'])) PwDisposal.fromJson(d)];
  Future<List<PwStagnant>> stagnant() async => [for (final s in asMapList(asMap(await _api.get('$base/stagnant'))['rows'])) PwStagnant.fromJson(s)];

  // ── procurement ───────────────────────────────────────────────────────
  Future<List<PwBasketLine>> basket() async => [for (final l in asMapList(asMap(await _api.get('$base/basket'))['lines'])) PwBasketLine.fromJson(l)];
  Future<dynamic> createPlan(List<String> keys) => _api.post('$base/plans', body: {'keys': keys});
  Future<dynamic> createCase(List<int> lineIds, String subject, double estimate) =>
      _api.post('$base/cases', body: {'line_ids': lineIds, 'subject': subject, 'estimate': estimate});
  Future<List<PwCaseRow>> cases() async => [for (final c in asMapList(asMap(await _api.get('$base/cases'))['cases'])) PwCaseRow.fromJson(c)];
  Future<PwCase> procCase(int id) async => PwCase.fromJson(asMap(await _api.get('$base/cases/$id')));
  Future<dynamic> caseAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/cases/$id/$action', body: body);

  // ── receive wizard, settings, KPIs, suppliers, case detail (the second pass) ──
  Future<PwReceiptsData> receiptsData() async => PwReceiptsData.fromJson(asMap(await _api.get('$base/receipts')));
  Future<List<PwItem>> items() async => [for (final i in asMapList(asMap(await _api.get('$base/items'))['items'])) PwItem.fromJson(i)];
  Future<dynamic> createReceipt(Map<String, dynamic> body) => _api.post('$base/receipts', body: body);
  Future<dynamic> setCommittee(int id, int? chair, List<int> members) => _api.put('$base/receipts/$id/committee', body: {'chair': chair, 'members': members});
  Future<dynamic> inspect(int id, Map<String, dynamic> body) => _api.post('$base/receipts/$id/inspect', body: body);
  Future<PwKpis> kpis() async => PwKpis.fromJson(asMap(await _api.get('$base/kpis')));
  Future<PwRoles> roles() async => PwRoles.fromJson(asMap(await _api.get('$base/roles')));
  Future<PwRoles> rolesOrEmpty() async {
    try {
      return await roles();
    } catch (_) {
      return const PwRoles();
    }
  }

  Future<dynamic> putControllers(List<int> ids) => _api.put('$base/roles', body: {'controllers': ids});
  Future<PwSettings> settings() async {
    final th = asMap(await _api.get('$base/thresholds'));
    final mx = asMap(await _api.get('$base/matrix'));
    return PwSettings(
      versions: [for (final v in asMapList(th['versions'])) PwThresholdVersion.fromJson(v)],
      inForce: th['in_force'] == null ? null : PwThresholdVersion.fromJson(asMap(th['in_force'])),
      matrix: [for (final r in asMapList(mx['rows'])) PwMatrixRow.fromJson(r)],
      roles: await rolesOrEmpty(),
    );
  }

  Future<dynamic> addThresholds(Map<String, dynamic> body) => _api.post('$base/thresholds', body: body);
  Future<dynamic> saveMatrix(int id, Map<String, dynamic> body) => _api.put('$base/matrix/$id', body: body);
  Future<List<PwSupplier>> suppliers() async => [for (final s in asMapList(asMap(await _api.get('$base/suppliers'))['suppliers'])) PwSupplier.fromJson(s)];
  Future<dynamic> addSupplier(Map<String, dynamic> body) => _api.post('$base/suppliers', body: body);
  Future<(PwCase, PwCaseMore, PwRoles)> caseFull(int id) async {
    final j = asMap(await _api.get('$base/cases/$id'));
    return (PwCase.fromJson(j), PwCaseMore.fromJson(j), await rolesOrEmpty());
  }

  // ── the asset QR (public, no sign-in) ─────────────────────────────────
  static String publicBase(int orgId, String token) => '/api/v1/public/govorg/assets/$orgId/$token';
  Future<PwPublicAsset> publicAsset(String token) async => PwPublicAsset.fromJson(asMap(await _api.get(publicBase(orgId, token), auth: false)));
}
