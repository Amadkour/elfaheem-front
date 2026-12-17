// lib/features/org/govorg/timetable/go_tt_api.dart — the timetable rebuild API (plan §2.2), prefix /api/v1/org/orgs/{id}/govorg/tt.
// Back: features/org/govorg/api/govorg_tt_router.py. Every WRITE sends `expected_revision` (the server answers 422 `revision_required` otherwise).
library;

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show asMap;
import '../../org_providers.dart' show orgBase;
import 'go_tt_models.dart';

class GoTtApi {
  GoTtApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/tt';

  Future<GoTtBoard> board(int vid) async => GoTtBoard.fromJson(asMap(await _api.get('$base/versions/$vid')));

  /// The legal map of one meeting: an existing [key] / [slotId] (a move) or the next free meeting of [activityId] (a place).
  Future<GoTtLegalMap> legal(int vid, {int? activityId, int? slotId, String? key}) async {
    final q = <String, String>{if (activityId != null) 'activity_id': '$activityId', if (slotId != null) 'slot_id': '$slotId', if (key != null) 'key': key};
    final qs = q.isEmpty ? '' : '?${q.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    return GoTtLegalMap.fromJson(asMap(await _api.get('$base/versions/$vid/legal$qs')));
  }

  Future<GoTtOpsResult> ops(int vid, List<Map<String, dynamic>> ops, int expectedRevision, {String? label}) async =>
      GoTtOpsResult.fromJson(asMap(await _api.post('$base/versions/$vid/ops', body: {'ops': ops, 'expected_revision': expectedRevision, 'label': ?label})));

  Future<GoTtOpsResult> undo(int vid, int expectedRevision) async =>
      GoTtOpsResult.fromJson(asMap(await _api.post('$base/versions/$vid/undo', body: {'expected_revision': expectedRevision})));

  Future<GoTtOpsResult> redo(int vid, int expectedRevision) async =>
      GoTtOpsResult.fromJson(asMap(await _api.post('$base/versions/$vid/redo', body: {'expected_revision': expectedRevision})));

  /// The wizard's odd / even switch: the org setting `tt.week_parity` (the planner may write it).
  Future<void> setWeekParity(bool on) async => _api.put('$base/week-parity', body: {'value': on});

  /// Up to 5 ready fixes for one finding.
  Future<List<GoTtFix>> fixes(int vid, GoTtFinding f) async {
    final r = asMap(await _api.post('$base/versions/$vid/fixes', body: {'finding': f.raw}));
    return [for (final x in (r['fixes'] is List ? r['fixes'] as List : const [])) GoTtFix.fromJson(asMap(x))];
  }
}
