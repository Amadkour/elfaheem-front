// lib/features/teachers/centers/centers_api.dart — every call of the teachers' centres (plan W32).
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';

bool teachCentersOff() => AppConfig.disableList.contains(kTeachCentersFeature);

class CentersApi {
  CentersApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;
  static const _mine = '/api/v1/me/teacher/centers';

  Future<List<TeachCenter>> mine() async {
    final r = await _api.get(_mine);
    final l = r is Map ? r['items'] : null;
    return [if (l is List) for (final e in l) TeachCenter.fromJson(e)];
  }

  /// 409 `center_similar {matches}` unless [force].
  Future<TeachCenter> create(CenterDraft d, {bool force = false}) async =>
      TeachCenter.fromJson(await _api.post(_mine, body: {...d.toJson(), if (force) 'force': true}));

  /// The centre, and my packages the new hours leave outside.
  Future<({TeachCenter center, List<String> affected})> update(int id, CenterDraft d) async {
    final r = await _api.put('$_mine/$id', body: d.toJson());
    final a = r is Map ? r['affected'] : null;
    return (center: TeachCenter.fromJson(r), affected: [if (a is List) for (final e in a) if (e is Map) '${e['title'] ?? ''}']);
  }

  Future<List<CenterMatch>> search(String q, {int? areaId}) async {
    final r = await _api.get('/api/v1/teach-centers/search', queryParams: {'q': q, 'area_id': ?areaId});
    return CenterMatch.listFrom(r is Map ? r['items'] : null);
  }

  Future<void> join(int id) => _api.post('$_mine/$id/join');
  Future<void> makeDefault(int id) => _api.post('$_mine/$id/default');
  Future<void> leave(int id) => _api.delete('$_mine/$id');

  /// [packageId]'s own classes never count as busy.
  Future<CenterAvailability> availability(int id, {int? packageId}) async =>
      CenterAvailability.fromJson(await _api.get('$_mine/$id/availability', queryParams: {'package_id': ?packageId}));

  // ── the admins ─────────────────────────────────────────────────────────────

  Future<List<CenterLinkRequest>> linkRequests({String status = 'pending', int page = 1}) async {
    final r = await _api.get('/api/v1/admin/teachers/center-links', queryParams: {'status': status, 'page': page});
    final l = r is Map ? r['items'] : null;
    return [if (l is List) for (final e in l) CenterLinkRequest.fromJson(e)];
  }

  Future<void> approve(int linkId) => _api.post('/api/v1/admin/teachers/center-links/$linkId/approve');
  Future<void> reject(int linkId, {String? reason}) =>
      _api.post('/api/v1/admin/teachers/center-links/$linkId/reject', body: {if ((reason ?? '').trim().isNotEmpty) 'reason': reason!.trim()});
}
