// lib/features/org/govorg/go_api.dart — the gov-org API (Phase 1 structure, Phase 2 requests, Phase 3 councils), prefix
// /api/v1/org/orgs/{id}/govorg.
// While an organization has not switched gov-org on, every call but [status] answers 403 `gov_org_off`.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_council_models.dart';
import 'go_models.dart';
import 'go_req_models.dart';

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
  Future<dynamic> activate(int id, bool on, {bool confirmWarning = false, int? successorId}) =>
      _api.post('$base/units/$id/activate', body: {'on': on, 'confirm_warning': confirmWarning, 'successor_id': ?successorId});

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

  // ── Phase 2: services and requests ──────────────────────────────────────
  Future<List<GoServiceGroup>> services({int? deptId}) async {
    final r = asMap(await _api.get('$base/services${deptId == null ? '' : '?dept_id=$deptId'}'));
    return [for (final g in asMapList(r['groups'])) GoServiceGroup.fromJson(g)];
  }

  Future<GoService> service(String key) async => GoService.fromJson(asMap(await _api.get('$base/services/$key')));

  Future<GoRequest> createRequest(Map<String, dynamic> body) async => GoRequest.fromJson(asMap(await _api.post('$base/requests', body: body)));

  String _code(String? code) => code == null ? '' : '?code=${Uri.encodeQueryComponent(code)}';

  Future<GoRequest> saveDraft(int id, {Map<String, dynamic>? answers, List<Map<String, dynamic>>? attachments, String? code}) async =>
      GoRequest.fromJson(asMap(await _api.put('$base/requests/$id${_code(code)}', body: {'answers': ?answers, 'attachments': ?attachments})));

  Future<dynamic> deleteDraft(int id, {String? code}) => _api.delete('$base/requests/$id${_code(code)}');

  Future<GoRequest> submit(int id, {String? code}) async => GoRequest.fromJson(asMap(await _api.post('$base/requests/$id/submit${_code(code)}')));

  Future<List<GoRequest>> mine() async {
    final r = asMap(await _api.get('$base/requests/mine'));
    return [for (final i in asMapList(r['items'])) GoRequest.fromJson(i)];
  }

  Future<GoRequest> request(int id) async => GoRequest.fromJson(asMap(await _api.get('$base/requests/$id')));

  /// receive · assign · return · resubmit · advance · approve · reject · complete · cancel · appeal · appeal_accept ·
  /// appeal_uphold · head_reopen · reactivate · reply · note · add_document · break_glass
  Future<GoRequest> act(int id, String action, [Map<String, dynamic> body = const {}]) async =>
      GoRequest.fromJson(asMap(await _api.post('$base/requests/$id/act/$action', body: body)));

  Future<GoRequest> refer(int id, Map<String, dynamic> body) async => GoRequest.fromJson(asMap(await _api.post('$base/requests/$id/refer', body: body)));

  Future<GoRequest> referralOp(int id, int referralId, String op, [Map<String, dynamic> body = const {}]) async =>
      GoRequest.fromJson(asMap(await _api.post('$base/requests/$id/referrals/$referralId/$op', body: body)));

  Future<GoRequest> setClearance(int id, int lineId, String status, {String? note}) async =>
      GoRequest.fromJson(asMap(await _api.post('$base/requests/$id/clearance/$lineId', body: {'status': status, 'note': ?note})));

  // ── Phase 2: unit pages ──────────────────────────────────────────────────
  Future<GoInbox> inbox(int deptId, {String view = 'new', bool overdue = false, String? q}) async {
    final qs = 'view=$view${overdue ? '&overdue=true' : ''}${q == null || q.isEmpty ? '' : '&q=${Uri.encodeQueryComponent(q)}'}';
    return GoInbox.fromJson(asMap(await _api.get('$base/units/$deptId/inbox?$qs')));
  }

  Future<List<GoService>> unitServices(int deptId) async {
    final r = asMap(await _api.get('$base/units/$deptId/services'));
    return [for (final s in asMapList(r['services'])) GoService.fromJson(s)];
  }

  Future<GoGuide> guide(int deptId) async => GoGuide.fromJson(asMap(await _api.get('$base/units/$deptId/guide')));

  Future<GoGuide> saveGuide(int deptId, Map<String, String> prose, {bool publish = false}) async =>
      GoGuide.fromJson(asMap(await _api.put('$base/units/$deptId/guide', body: {'prose': prose, 'publish': publish})));

  Future<List<GoServed>> people(int deptId, {String? q}) async {
    final r = asMap(await _api.get('$base/units/$deptId/people${q == null || q.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(q)}'}'));
    return [for (final p in asMapList(r['people'])) GoServed.fromJson(p)];
  }

  Future<GoPerson360> person(int userId) async => GoPerson360.fromJson(asMap(await _api.get('$base/people/$userId')));

  Future<dynamic> merge(int id, int intoId) => _api.post('$base/units/$id/merge', body: {'into_id': intoId});

  // ── Phase 2: the person's own ────────────────────────────────────────────
  Future<List<GoHold>> myHolds() async => [for (final h in asMapList(asMap(await _api.get('$base/me/holds'))['holds'])) GoHold.fromJson(h)];

  Future<List<GoWalletDoc>> wallet() async =>
      [for (final w in asMapList(asMap(await _api.get('$base/me/wallet'))['documents'])) GoWalletDoc.fromJson(w)];

  Future<dynamic> addWallet(Map<String, dynamic> body) => _api.post('$base/me/wallet', body: body);

  Future<List<Map<String, dynamic>>> accessLog() async => asMapList(asMap(await _api.get('$base/me/access-log'))['entries']);

  // ── Phase 3: delegations ────────────────────────────────────────────────
  Future<GoDelegations> delegations() async => GoDelegations.fromJson(asMap(await _api.get('$base/delegations')));

  Future<dynamic> delegate(Map<String, dynamic> body) => _api.post('$base/delegations', body: body);

  Future<dynamic> revokeDelegation(int id) => _api.post('$base/delegations/$id/revoke');

  // ── Phase 3: councils and sittings ──────────────────────────────────────
  Future<List<GoCouncilRef>> councils() async =>
      [for (final c in asMapList(asMap(await _api.get('$base/councils'))['councils'])) GoCouncilRef.fromJson(c)];

  Future<GoCouncil> council(int id) async => GoCouncil.fromJson(asMap(await _api.get('$base/councils/$id')));

  Future<GoSession> newSession(int councilId, {String? place}) async =>
      GoSession.fromJson(asMap(await _api.post('$base/councils/$councilId/sessions', body: {'place': ?place})));

  Future<GoSession> session(int id) async => GoSession.fromJson(asMap(await _api.get('$base/sessions/$id')));

  Future<GoSession> addAgenda(int sessionId, String summary, {List<String>? ranks}) async =>
      GoSession.fromJson(asMap(await _api.post('$base/sessions/$sessionId/agenda', body: {'summary': summary, 'restricted_ranks': ?ranks})));

  /// approve-agenda · open · close · sign-minutes · notify
  Future<GoSession> sessionOp(int sessionId, String op) async =>
      GoSession.fromJson(asMap(await _api.post('$base/sessions/$sessionId/$op', body: const {})));

  Future<GoSession> attendance(int sessionId, Map<int, String> rows) async => GoSession.fromJson(asMap(await _api.put(
      '$base/sessions/$sessionId/attendance',
      body: {'rows': [for (final e in rows.entries) {'user_id': e.key, 'status': e.value}]})));

  Future<GoSession> decideItem(int agendaId, Map<String, dynamic> body) async =>
      GoSession.fromJson(asMap(await _api.post('$base/agenda/$agendaId/decide', body: body)));

  Future<List<GoMemo>> memos(int requestId) async =>
      [for (final m in asMapList(asMap(await _api.get('$base/requests/$requestId/memos'))['memos'])) GoMemo.fromJson(m)];

  Future<dynamic> approveMemo(int memoId, {String? text}) => _api.post('$base/memos/$memoId/approve', body: {'text': ?text});

  Future<dynamic> setRank(int deptId, int userId, String? rank, {String? since}) =>
      _api.put('$base/units/$deptId/members/$userId/rank', body: {'rank': rank, 'since': ?since});

  // ── Phase 3: correspondence ─────────────────────────────────────────────
  Future<List<GoLetter>> letters({String? direction, String? q}) async {
    final qs = [if (direction != null) 'direction=$direction', if (q != null && q.isNotEmpty) 'q=${Uri.encodeQueryComponent(q)}'].join('&');
    return [for (final l in asMapList(asMap(await _api.get('$base/correspondence${qs.isEmpty ? '' : '?$qs'}'))['items'])) GoLetter.fromJson(l)];
  }

  Future<dynamic> registerLetter(Map<String, dynamic> body) => _api.post('$base/correspondence', body: body);

  /// circulate {user_ids} · read · archive {ref?}
  Future<dynamic> letterOp(int id, String op, [Map<String, dynamic> body = const {}]) => _api.post('$base/correspondence/$id/$op', body: body);
}
