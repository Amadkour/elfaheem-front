// lib/features/org/govorg/go_fin_api.dart — the gov-org Phase 8 B2 API, prefix /api/v1/org/orgs/{id}/govorg/fin.
// Back: features/org/govorg/api/govorg_finance_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_fin_models.dart';

class GoFinApi {
  GoFinApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/fin';

  Future<GoFinOverview> overview() async => GoFinOverview.fromJson(asMap(await _api.get('$base/overview')));
  Future<GoDeanMoney> dean() async => GoDeanMoney.fromJson(asMap(await _api.get('$base/dean')));
  Future<GoDues> myDues() async => GoDues.fromJson(asMap(await _api.get('$base/me')));

  Future<GoJars> jars() async => GoJars.fromJson(asMap(await _api.get('$base/jars')));
  Future<Map<String, dynamic>> light(int lineId, double amount) async => asMap(await _api.get('$base/light?line_id=$lineId&amount=$amount'));

  Future<GoJourney> journey() async => GoJourney.fromJson(asMap(await _api.get('$base/journey')));
  Future<GoSpendFile> file(int id) async => GoSpendFile.fromJson(asMap(await _api.get('$base/files/$id')));
  Future<dynamic> createFile(Map<String, dynamic> body) => _api.post('$base/files', body: body);
  Future<dynamic> fileAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/files/$id/$action', body: body);

  Future<List<GoAdvance>> advances() async => [for (final a in asMapList(asMap(await _api.get('$base/advances'))['advances'])) GoAdvance.fromJson(a)];
  Future<dynamic> advanceAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/advances/$id/$action', body: body);

  Future<List<GoRecon>> reconciliations() async =>
      [for (final r in asMapList(asMap(await _api.get('$base/reconciliations'))['reconciliations'])) GoRecon.fromJson(r)];
}
