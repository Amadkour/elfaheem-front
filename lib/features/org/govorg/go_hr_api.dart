// lib/features/org/govorg/go_hr_api.dart — the gov-org Phase 8 B1 API, prefix /api/v1/org/orgs/{id}/govorg/hr.
// Back: features/org/govorg/api/govorg_staff_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_hr_models.dart';

class GoHrApi {
  GoHrApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/hr';

  Future<GoHrHome> home() async => GoHrHome.fromJson(asMap(await _api.get('$base/me')));
  Future<GoLeaveCards> cards() async => GoLeaveCards.fromJson(asMap(await _api.get('$base/me/cards')));
  Future<List<GoLeave>> myLeaves() async => [for (final l in asMapList(asMap(await _api.get('$base/me/leaves'))['leaves'])) GoLeave.fromJson(l)];
  Future<GoCareerRoad> road({int? userId}) async =>
      GoCareerRoad.fromJson(asMap(await _api.get('$base/me/road${userId == null ? '' : '?user_id=$userId'}')));

  Future<GoLeaveCheck> check(Map<String, dynamic> body) async => GoLeaveCheck.fromJson(asMap(await _api.post('$base/leaves/check', body: body)));
  Future<dynamic> apply(Map<String, dynamic> body) => _api.post('$base/leaves', body: body);
  Future<dynamic> declare(int leaveId, String action) => _api.post('$base/leaves/$leaveId/$action');

  Future<List<GoStaffRow>> records({String? category, String? q}) async {
    final qs = [if (category != null) 'category=$category', if (q != null && q.isNotEmpty) 'q=${Uri.encodeQueryComponent(q)}'].join('&');
    return [for (final r in asMapList(asMap(await _api.get('$base/records${qs.isEmpty ? '' : '?$qs'}'))['records'])) GoStaffRow.fromJson(r)];
  }

  Future<List<GoExtFile>> board() async => [for (final f in asMapList(asMap(await _api.get('$base/board'))['files'])) GoExtFile.fromJson(f)];
  Future<dynamic> followup(int itemId, String note) => _api.post('$base/board/$itemId/followup', body: {'note': note});
  Future<List<GoDeadline>> radar() async => [for (final x in asMapList(asMap(await _api.get('$base/radar'))['items'])) GoDeadline.fromJson(x)];
  Future<dynamic> resolve(int id, {bool dismiss = false, String? reason}) => _api.post('$base/radar/$id', body: {'dismiss': dismiss, 'reason': ?reason});
  Future<dynamic> statement() => _api.post('$base/statement', body: const {});
}
