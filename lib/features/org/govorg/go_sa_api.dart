// lib/features/org/govorg/go_sa_api.dart — the gov-org Phase 4 Student Affairs API (B4), prefix
// /api/v1/org/orgs/{id}/govorg/sa; the activation of a nominated applicant who is not a member yet is
// /api/v1/org/public/{id}/govorg/sa/activate (signed in). Back: features/org/govorg/api/govorg_students_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_sa_models.dart';

class GoSaApi {
  GoSaApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/sa';

  // ── home, board, cycles ───────────────────────────────────────────────
  Future<GoSaHome> home() async => GoSaHome.fromJson(asMap(await _api.get('$base/home')));
  Future<GoSaBoard> board() async => GoSaBoard.fromJson(asMap(await _api.get('$base/board')));
  Future<List<GoSaCycle>> cycles() async => [for (final c in asMapList(asMap(await _api.get('$base/cycles'))['cycles'])) GoSaCycle.fromJson(c)];
  Future<dynamic> createCycle(Map<String, dynamic> body) => _api.post('$base/cycles', body: body);
  Future<dynamic> openCycle(int id) => _api.post('$base/cycles/$id/open', body: const {});
  Future<dynamic> closeCycle(int id) => _api.post('$base/cycles/$id/close', body: const {});
  Future<dynamic> setSelfApply(int cycleId, bool on) => _api.put('$base/cycles/$cycleId/self-apply', body: {'on': on});
  /// The desk's answer to a public application (F1-00); a refusal carries its [reason].
  Future<dynamic> verifyApplication(int fileId, {required bool accept, String? reason}) =>
      _api.post('$base/files/$fileId/verify', body: {'accept': accept, 'reason': ?reason});
  Future<Map<String, dynamic>> confirmEnrollment(int cycleId, {List<int>? fileIds}) async =>
      asMap(await _api.post('$base/cycles/$cycleId/confirm-enrollment', body: {'file_ids': ?fileIds}));

  // ── import ────────────────────────────────────────────────────────────
  Future<GoSaBatch> preview({
    required int cycleId,
    required List<Map<String, String>> rows,
    required Map<String, String> mapping,
    String source = 'coordination_stage',
    String scope = 'additions',
    String? fileName,
  }) async =>
      GoSaBatch.fromJson(asMap(await _api.post('$base/imports', body: {
        'cycle_id': cycleId,
        'rows': rows,
        'mapping': mapping,
        'source': source,
        'scope': scope,
        'file_name': ?fileName,
      })));
  Future<Map<String, dynamic>> confirmBatch(int id) async => asMap(await _api.post('$base/imports/$id/confirm', body: const {}));
  Future<dynamic> discardBatch(int id) => _api.post('$base/imports/$id/discard', body: const {});

  // ── files, queue, desk ────────────────────────────────────────────────
  Future<List<GoSaFile>> files({String? status, String? q}) async {
    final qs = [if (status != null) 'status=${Uri.encodeQueryComponent(status)}', if (q != null && q.isNotEmpty) 'q=${Uri.encodeQueryComponent(q)}'];
    final r = asMap(await _api.get('$base/files${qs.isEmpty ? '' : '?${qs.join('&')}'}'));
    return [for (final f in asMapList(r['files'])) GoSaFile.fromJson(f)];
  }

  Future<GoSaFile> file(int id) async => GoSaFile.fromJson(asMap(await _api.get('$base/files/$id')));
  Future<GoSaQueueNext?> nextInQueue({List<int> skip = const []}) async {
    final r = asMap(await _api.get('$base/queue/next${skip.isEmpty ? '' : '?skip=${skip.join(',')}'}'));
    return r['next'] is Map ? GoSaQueueNext.fromJson(asMap(r['next'])) : null;
  }

  Future<dynamic> review(int itemId, {required bool accept, String? reasonCode, String? reason}) =>
      _api.post('$base/items/$itemId/review', body: {'accept': accept, 'reason_code': ?reasonCode, 'reason': ?reason});
  Future<dynamic> waive(int itemId, String reason) => _api.post('$base/items/$itemId/waive', body: {'reason': reason});
  Future<GoSaFile> deskLookup({String? ticket, String? nid}) async {
    final qs = [if (ticket != null && ticket.isNotEmpty) 'ticket=${Uri.encodeQueryComponent(ticket)}', if (nid != null && nid.isNotEmpty) 'nid=${Uri.encodeQueryComponent(nid)}'];
    return GoSaFile.fromJson(asMap(await _api.get('$base/desk/lookup?${qs.join('&')}')));
  }

  Future<Map<String, dynamic>> desk(int fileId, {bool identitySighted = false, bool declarationSigned = false, List<int> originals = const []}) async =>
      asMap(await _api.post('$base/files/$fileId/desk', body: {'identity_sighted': identitySighted, 'declaration_signed': declarationSigned, 'originals': originals}));
  Future<dynamic> counterUpload(int fileId, String key, String fileUrl) => _api.post('$base/files/$fileId/items/$key', body: {'file_url': fileUrl});
  Future<dynamic> setFlags(int fileId, Map<String, dynamic> body) => _api.put('$base/files/$fileId/flags', body: body);
  Future<Map<String, dynamic>> releaseOriginals(int fileId, {required String signature, List<int> items = const []}) async =>
      asMap(await _api.post('$base/files/$fileId/release-originals', body: {'signature': signature, 'items': items}));

  // ── enrollment, decisions, rollover ───────────────────────────────────
  Future<List<GoSaRecord>> records({String? year}) async {
    final r = asMap(await _api.get('$base/enrollment${year == null ? '' : '?year=${Uri.encodeQueryComponent(year)}'}'));
    return [for (final x in asMapList(r['records'])) GoSaRecord.fromJson(x)];
  }

  Future<List<GoSaDecision>> decisions() async => [for (final d in asMapList(asMap(await _api.get('$base/decisions'))['decisions'])) GoSaDecision.fromJson(d)];
  Future<dynamic> proposeDecision(Map<String, dynamic> body) => _api.post('$base/decisions', body: body);
  Future<dynamic> recordDecision(int id, Map<String, dynamic> body) => _api.post('$base/decisions/$id/record', body: body);
  Future<GoSaRollover> proposeRollover(String fromYear) async => GoSaRollover.fromJson(asMap(await _api.post('$base/rollover/propose', body: {'from_year': fromYear})));
  Future<Map<String, dynamic>> confirmRollover(int id) async => asMap(await _api.post('$base/rollover/$id/confirm', body: const {}));

  // ── military, transfers, tasks ────────────────────────────────────────
  Future<List<GoSaRadarRow>> radar() async => [for (final r in asMapList(asMap(await _api.get('$base/military/radar'))['rows'])) GoSaRadarRow.fromJson(r)];
  Future<List<GoSaTransfer>> transfers() async => [for (final t in asMapList(asMap(await _api.get('$base/transfers'))['transfers'])) GoSaTransfer.fromJson(t)];
  Future<dynamic> createTransfer(Map<String, dynamic> body) => _api.post('$base/transfers', body: body);
  Future<dynamic> decideTransfer(int id, {required bool approve, required String decisionNo, required String decisionDate}) =>
      _api.post('$base/transfers/$id/decide', body: {'approve': approve, 'decision_no': decisionNo, 'decision_date': decisionDate});
  Future<List<GoSaTask>> tasks() async => [for (final t in asMapList(asMap(await _api.get('$base/tasks'))['tasks'])) GoSaTask.fromJson(t)];
  Future<dynamic> doneTask(int id) => _api.post('$base/tasks/$id/done', body: const {});

  // ── discipline (vault) ────────────────────────────────────────────────
  Future<GoSaDiscipline> discipline() async => GoSaDiscipline.fromJson(asMap(await _api.get('$base/discipline')));
  Future<dynamic> reportCase(Map<String, dynamic> body) => _api.post('$base/discipline', body: body);
  Future<dynamic> caseAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/discipline/$id/$action', body: body);

  // ── the student ───────────────────────────────────────────────────────
  Future<GoSaMe> me() async => GoSaMe.fromJson(asMap(await _api.get('$base/me')));
  Future<dynamic> saveMyData(Map<String, dynamic> data) => _api.put('$base/me/data', body: {'data': data});
  Future<dynamic> uploadMine(String key, String fileUrl) => _api.post('$base/me/items/$key', body: {'file_url': fileUrl});
  Future<Map<String, dynamic>> book(String onIso) async => asMap(await _api.post('$base/me/appointment', body: {'on': onIso}));
  /// [code] = the activation code of the nomination letter (Q-27), when the person came through it.
  Future<dynamic> activate({required String nationalId, required String seatNo, required String total, required String mobile, required String otp, String? code}) =>
      _api.post('$orgBase/public/$orgId/govorg/sa/activate',
          body: {..._actBody(nationalId, seatNo, total, mobile, code), 'otp': otp});

  /// Sends the one-time code (Q-28): `{channel: sms | whatsapp | email, target, expires_in, resend_in}`.
  Future<Map<String, dynamic>> activationCode({required String nationalId, required String seatNo, required String total, required String mobile, String? code}) async =>
      asMap(await _api.post('$orgBase/public/$orgId/govorg/sa/activate/otp', body: _actBody(nationalId, seatNo, total, mobile, code)));

  static Map<String, dynamic> _actBody(String nid, String seat, String total, String mobile, String? code) =>
      {'national_id': nid, 'seat_no': seat, 'total': total, 'mobile': mobile, if (code != null && code.isNotEmpty) 'code': code};
}
