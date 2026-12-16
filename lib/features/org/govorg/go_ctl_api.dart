// lib/features/org/govorg/go_ctl_api.dart — gov-org Phase 7 calls (B6: Controls and the Examinations Unit;
// D-2600 – D-2609). Routes: back `features/org/govorg/api/govorg_control_router.py`, prefixes `…/govorg/ctl` and
// `…/govorg/ex`. The server decides who may do what; this class only carries the calls.
library;

import 'package:flutter_education_app/core/api_client.dart';

import '../../admin/admin_common.dart' show asMap;
import '../org_providers.dart' show orgBase;
import 'go_ctl_models.dart';

class GoCtlApi {
  GoCtlApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/ctl';
  String get ex => '$orgBase/orgs/$orgId/govorg/ex';

  Future<Map<String, dynamic>> _get(String path) async => asMap(await _api.get(path));
  Future<Map<String, dynamic>> _post(String path, [Map<String, dynamic>? body]) async => asMap(await _api.post(path, body: body ?? const {}));
  Future<Map<String, dynamic>> _put(String path, Map<String, dynamic> body) async => asMap(await _api.put(path, body: body));

  // ═════ sessions and setup ═════

  Future<List<GoExamSession>> sessions() async => GoExamSession.list((await _get('$base/sessions'))['sessions']);

  Future<Map<String, dynamic>> createSession(String name, String kind) => _post('$base/sessions', {'name': name, 'kind': kind});

  Future<Map<String, dynamic>> sessionStatus(int sid, String to, {String? reason}) =>
      _post('$base/sessions/$sid/status', {'to': to, 'reason': ?reason});

  Future<GoCtlSetup> setup(int sid) async => GoCtlSetup.fromJson(await _get('$base/sessions/$sid/setup'));

  /// Every Control in one call (the server checks overlaps and gaps across the whole set).
  Future<Map<String, dynamic>> putSetup(int sid, List<Map<String, dynamic>> controls, {bool finish = false}) =>
      _put('$base/sessions/$sid/setup', {'controls': controls, 'finish': finish});

  Future<Map<String, dynamic>> declareNone(int sid) => _post('$base/sessions/$sid/declarations', {'none': true});

  Future<Map<String, dynamic>> mercyRules(int sid, String decisionRef, Map<String, dynamic> params) =>
      _post('$base/sessions/$sid/mercy_rules', {'decision_ref': decisionRef, 'params': params});

  // ═════ one Control's scope ═════

  Future<GoCtlBoard> board(int scid) async => GoCtlBoard.fromJson(await _get('$base/scopes/$scid/board'));

  Future<Map<String, dynamic>> grid(int scid) => _get('$base/scopes/$scid/grid');

  Future<Map<String, dynamic>> gridAction(int scid, String action) => _post('$base/scopes/$scid/grid/$action');

  Future<Map<String, dynamic>> presence(int scid) => _get('$base/scopes/$scid/presence');

  Future<Map<String, dynamic>> checkin(int scid) => _post('$base/scopes/$scid/checkin');

  Future<Map<String, dynamic>> mercy(int scid) => _get('$base/scopes/$scid/mercy');

  Future<Map<String, dynamic>> applyMercy(int scid) => _post('$base/scopes/$scid/mercy');

  Future<GoCtlBook?> book(int scid) async {
    final b = (await _get('$base/scopes/$scid/book'))['book'];
    return b == null ? null : GoCtlBook.fromJson(asMap(b));
  }

  Future<Map<String, dynamic>> buildBook(int scid) => _post('$base/scopes/$scid/book');

  Future<Map<String, dynamic>> bookAction(int bid, String action, {String? ref}) => _post('$base/books/$bid/$action', {
        if (action == 'examiners') 'minutes_ref': ?ref,
        if (action == 'council') 'decision_ref': ?ref,
      });

  Future<Map<String, dynamic>> handoff(int bid) => _post('$base/books/$bid/handoff');

  // ═════ sheets ═════

  Future<GoCtlSheet> sheet(int shid) async => GoCtlSheet.fromJson(await _get('$base/sheets/$shid'));

  Future<Map<String, dynamic>> window(int shid, {bool? entry, bool? review}) =>
      _post('$base/sheets/$shid/window', {'entry': ?entry, 'review': ?review});

  Future<Map<String, dynamic>> enter(int shid, int rowId, num value) => _post('$base/sheets/$shid/entries', {
        'rows': [
          {'row_id': rowId, 'value': value},
        ],
      });

  Future<Map<String, dynamic>> resolve(int shid, int did, num value) =>
      _post('$base/sheets/$shid/discrepancies/$did/resolve', {'value': value});

  Future<Map<String, dynamic>> lock(int shid) => _post('$base/sheets/$shid/lock');

  Future<Map<String, dynamic>> reopen(int shid, String reason) => _post('$base/sheets/$shid/reopen', {'reason': reason});

  Future<Map<String, dynamic>> secret(int shid, String action) => _post('$base/sheets/$shid/secret/$action');

  Future<Map<String, dynamic>> vault(int shid) => _post('$base/sheets/$shid/vault');

  // ═════ custody ═════

  Future<Map<String, dynamic>> envelope(String code) => _get('$base/envelopes/${Uri.encodeComponent(code)}');

  Future<Map<String, dynamic>> custody(String code, String action, Map<String, dynamic> body) =>
      _post('$base/envelopes/${Uri.encodeComponent(code)}/$action', body);

  // ═════ the Examinations Unit ═════

  Future<GoExTimetable?> timetable(int sid) async {
    final t = (await _get('$ex/sessions/$sid/timetable'))['timetable'];
    return t == null ? null : GoExTimetable.fromJson(asMap(t));
  }

  Future<Map<String, dynamic>> createTimetable(int sid, String start, String end) =>
      _post('$ex/sessions/$sid/timetable', {'start_date': start, 'end_date': end});

  Future<Map<String, dynamic>> moveSlot(int sid, int slotId, String date) => _post('$ex/sessions/$sid/timetable/slots/$slotId/move', {'date': date});

  Future<Map<String, dynamic>> publishTimetable(int sid, String stage, {String? councilRef}) =>
      _post('$ex/sessions/$sid/timetable/publish', {'stage': stage, 'council_ref': ?councilRef});

  Future<GoExRota> rota(int sid) async => GoExRota.fromJson(await _get('$ex/sessions/$sid/rota'));

  Future<Map<String, dynamic>> publishRota(int sid) => _post('$ex/sessions/$sid/rota/publish');

  Future<Map<String, dynamic>> duty(int did, String action) => _post('$ex/duties/$did/$action');

  Future<GoMyExams> me() async => GoMyExams.fromJson(await _get('$ex/me'));
}
