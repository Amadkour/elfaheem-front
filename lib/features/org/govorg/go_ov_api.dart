// lib/features/org/govorg/go_ov_api.dart — the gov-org Phase 12 API (quality, legal, data protection, leadership
// views), prefix /api/v1/org/orgs/{id}/govorg. Back: features/org/govorg/api/govorg_oversight_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_ov_models.dart';

class GoOvApi {
  GoOvApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg';

  // ── leadership ────────────────────────────────────────────────────────
  Future<GoLeadHome> home() async => GoLeadHome.fromJson(asMap(await _api.get('$base/lead/home')));
  Future<GoBottleneck> bottlenecks() async => GoBottleneck.fromJson(asMap(await _api.get('$base/lead/bottlenecks')));
  Future<List<GoStuckItem>> cell(int deptId, String bucket) async =>
      [for (final i in asMapList(asMap(await _api.get('$base/lead/bottlenecks/$deptId/${Uri.encodeComponent(bucket)}'))['items'])) GoStuckItem.fromJson(i)];
  Future<dynamic> nudge(int itemId, String note) => _api.post('$base/lead/nudge/$itemId', body: {'note': note});
  Future<List<GoKpiChapter>> kpis() async => [for (final c in asMapList(asMap(await _api.get('$base/lead/kpis'))['chapters'])) GoKpiChapter.fromJson(c)];

  // ── quality ───────────────────────────────────────────────────────────
  Future<GoShelf> shelf() async => GoShelf.fromJson(asMap(await _api.get('$base/qa/shelf')));
  Future<dynamic> importStarter() => _api.post('$base/qa/standards/import', body: {'seed': true});
  Future<dynamic> collect() => _api.post('$base/qa/collect', body: const {});
  Future<dynamic> addEvidence(int indicatorId, String title, String url) =>
      _api.post('$base/qa/evidence', body: {'indicator_id': indicatorId, 'title': title, 'url': url});
  Future<(List<GoCourseFile>, int, bool)> courseFiles({bool mine = false}) async {
    final j = asMap(await _api.get('$base/qa/course-files${mine ? '?mine=true' : ''}'));
    return ([for (final f in asMapList(j['files'])) GoCourseFile.fromJson(f)], (asMap(j['summary'])['pct'] as num?)?.toInt() ?? 0, j['can_create'] == true);
  }

  Future<List<(String, List<GoQaAction>)>> board() async => goQaBoard(asMap(await _api.get('$base/qa/board')));
  Future<List<GoAudit>> audits() async => goAudits(asMap(await _api.get('$base/qa/board')));
  Future<dynamic> saveAudit(Map<String, dynamic> body, {int? id}) =>
      id == null ? _api.post('$base/qa/audits', body: body) : _api.put('$base/qa/audits/$id', body: body);
  Future<List<GoSurvey>> surveys() async => [for (final x in asMapList(asMap(await _api.get('$base/qa/surveys'))['surveys'])) GoSurvey.fromJson(x)];
  Future<dynamic> courseFileAct(int id, String action, Map<String, dynamic> body) => _api.post('$base/qa/course-files/$id/$action', body: body);

  // ── legal ─────────────────────────────────────────────────────────────
  Future<(List<GoLegalCase>, bool)> cases() async {
    final j = asMap(await _api.get('$base/legal/cases'));
    return ([for (final c in asMapList(j['cases'])) GoLegalCase.fromJson(c)], j['can_break_glass'] == true);
  }

  Future<GoLegalCase> legalCase(int id) async => GoLegalCase.fromJson(asMap(await _api.get('$base/legal/cases/$id')));
  Future<dynamic> moveCase(int id, Map<String, dynamic> body) => _api.post('$base/legal/cases/$id/move', body: body);

  // ── data protection ───────────────────────────────────────────────────
  Future<GoDpoConsole> console() async => GoDpoConsole.fromJson(asMap(await _api.get('$base/dpo/console')));
  Future<dynamic> reportBreach(String title) => _api.post('$base/dpo/breaches', body: {'title': title});
  Future<dynamic> moveBreach(int id, Map<String, dynamic> body) => _api.post('$base/dpo/breaches/$id/move', body: body);
}
