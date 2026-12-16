// lib/features/org/govorg/go_api.dart — the gov-org structure API (Phase 1), prefix /api/v1/org/orgs/{id}/govorg.
// While an organization has not switched gov-org on, every call but [status] answers 403 `gov_org_off`.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_models.dart';

class GoApi {
  GoApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg';

  Future<GoStatus> status() async => GoStatus.fromJson(asMap(await _api.get('$base/status')));
  Future<GoMe> me() async => GoMe.fromJson(asMap(await _api.get('$base/me')));
  Future<GoStructure> structure() async => GoStructure.fromJson(asMap(await _api.get('$base/structure')));

  // ── wizard ────────────────────────────────────────────────────────────
  Future<GoWizard> wizard() async => GoWizard.fromJson(asMap(await _api.get('$base/wizard')));
  Future<dynamic> saveStep(int n, Map<String, dynamic> data) => _api.put('$base/wizard/steps/$n', body: {'data': data});
  Future<dynamic> resume(int step) => _api.put('$base/wizard/resume', body: {'step': step});
  Future<dynamic> finish() => _api.post('$base/wizard/finish');

  // ── units ─────────────────────────────────────────────────────────────
  Future<GoUnit> unit(int id) async => GoUnit.fromJson(asMap(await _api.get('$base/units/$id')));
  Future<dynamic> patchUnit(int id, Map<String, dynamic> body) => _api.patch('$base/units/$id', body: body);
  Future<dynamic> activate(int id, bool on, {bool confirmWarning = false}) =>
      _api.post('$base/units/$id/activate', body: {'on': on, 'confirm_warning': confirmWarning});

  Future<(List<GoMember>, bool)> members(int id) async {
    final r = asMap(await _api.get('$base/units/$id/members'));
    return ([for (final m in asMapList(r['members'])) GoMember.fromJson(m)], r['can_manage'] == true);
  }

  Future<dynamic> addMember(int id, int userId) => _api.post('$base/units/$id/members', body: {'user_id': userId});
  Future<dynamic> endMember(int id, int userId) => _api.delete('$base/units/$id/members/$userId');
  Future<dynamic> setDeputy(int id, int? userId) => _api.put('$base/units/$id/deputy', body: {'user_id': userId});

  Future<GoMatrix> matrix(int id) async => GoMatrix.fromJson(asMap(await _api.get('$base/units/$id/matrix')));
  Future<dynamic> putMatrix(int id, List<Map<String, dynamic>> cells) => _api.put('$base/units/$id/matrix', body: {'cells': cells});
  Future<dynamic> preset(int id, int userId, String preset) =>
      _api.post('$base/units/$id/matrix/preset', body: {'user_id': userId, 'preset': preset});

  // ── positions ─────────────────────────────────────────────────────────
  Future<(List<GoPosition>, bool)> positions() async {
    final r = asMap(await _api.get('$base/positions'));
    return ([for (final p in asMapList(r['positions'])) GoPosition.fromJson(p)], r['can_assign'] == true);
  }

  Future<dynamic> assign(int positionId, Map<String, dynamic> body) => _api.post('$base/positions/$positionId/assign', body: body);
  Future<dynamic> endPosition(int positionId) => _api.post('$base/positions/$positionId/end', body: const {});

  // ── settings · the register «ما يحتاج تأكيد الكلية» ─────────────────────
  Future<(List<GoConfirmItem>, int)> register() async {
    final r = asMap(await _api.get('$base/register'));
    return ([for (final i in asMapList(r['items'])) GoConfirmItem.fromJson(i)], (r['open'] as num?)?.toInt() ?? 0);
  }

  Future<dynamic> decide(String key, String action) => _api.post('$base/register/$key', body: {'action': action});
}
