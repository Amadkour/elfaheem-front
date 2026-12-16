// lib/features/org/govorg/go_acad_api.dart — the gov-org Phase 5 API (B5), prefix /api/v1/org/orgs/{id}/govorg/acad.
// Back: features/org/govorg/api/govorg_academic_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_acad_models.dart';

class GoAcadApi {
  GoAcadApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/acad';

  static List<Map<String, dynamic>> lines(Iterable<int> ids) => [for (final c in ids) {'course_id': c}];

  // ── terms ─────────────────────────────────────────────────────────────
  Future<GoTerms> terms() async => GoTerms.fromJson(asMap(await _api.get('$base/terms')));
  Future<dynamic> setChannel(int termId, String channel) => _api.put('$base/terms/$termId/channel', body: {'channel': channel});

  // ── the student ───────────────────────────────────────────────────────
  Future<GoRegMe> me(int termId) async => GoRegMe.fromJson(asMap(await _api.get('$base/me/reg?term_id=$termId')));
  Future<GoValidation> validate(int termId, List<int> courses) async =>
      GoValidation.fromJson(asMap(await _api.post('$base/me/reg/validate', body: {'term_id': termId, 'lines': lines(courses)})));
  Future<dynamic> saveDraft(int termId, List<int> courses) => _api.put('$base/me/reg', body: {'term_id': termId, 'lines': lines(courses)});
  Future<dynamic> submit(int termId, List<int> courses) => _api.post('$base/me/reg/submit', body: {'term_id': termId, 'lines': lines(courses)});

  // ── the counter ───────────────────────────────────────────────────────
  Future<GoRegMe> counter(int userId, int termId) async => GoRegMe.fromJson(asMap(await _api.get('$base/counter/$userId?term_id=$termId')));
  Future<dynamic> counterSubmit(int userId, int termId, List<int> courses, {required String reason, required bool signedForm}) =>
      _api.post('$base/counter/$userId/submit', body: {'term_id': termId, 'lines': lines(courses), 'reason': reason, 'signed_form': signedForm});

  // ── the advisor ───────────────────────────────────────────────────────
  Future<GoAdvisorQueue> queue(int termId) async => GoAdvisorQueue.fromJson(asMap(await _api.get('$base/advisor/queue?term_id=$termId')));
  Future<GoRegistration> registration(int id) async => GoRegistration.fromJson(asMap(await _api.get('$base/regs/$id')));
  Future<dynamic> decide(int id, String verdict, {String? reason}) =>
      _api.post('$base/regs/$id/decide', body: {'verdict': verdict, 'reason': ?reason});
  Future<Map<String, dynamic>> approveClean(int termId) async => asMap(await _api.post('$base/advisor/approve-clean', body: {'term_id': termId}));

  // ── distribution ──────────────────────────────────────────────────────
  Future<GoPoolPreview> preview(String year) async => GoPoolPreview.fromJson(asMap(await _api.get('$base/pool/preview?year=${Uri.encodeQueryComponent(year)}')));
  Future<Map<String, dynamic>> pool(String year) async => asMap(await _api.get('$base/pool?year=${Uri.encodeQueryComponent(year)}'));
  Future<dynamic> savePool(String year, {List<Map<String, dynamic>>? people, Map<String, dynamic>? options}) =>
      _api.put('$base/pool', body: {'year': year, 'people': ?people, 'options': ?options});
  Future<GoPoolPreview> fix(String year, String key) async => GoPoolPreview.fromJson(asMap(await _api.post('$base/pool/fix', body: {'year': year, 'key': key})));
  Future<dynamic> confirmPool(String year) => _api.post('$base/pool/confirm', body: {'year': year});

  // ── departments ───────────────────────────────────────────────────────
  Future<GoDeptHome> dept(int id) async => GoDeptHome.fromJson(asMap(await _api.get('$base/depts/$id')));
  Future<List<GoOfferingRow>> offerings(int deptId, int termId) async =>
      [for (final r in asMapList(asMap(await _api.get('$base/depts/$deptId/offerings?term_id=$termId'))['rows'])) GoOfferingRow.fromJson(r)];
  Future<dynamic> offer(int deptId, int termId, int courseId, String action, {String? ref}) =>
      _api.post('$base/depts/$deptId/offerings', body: {'term_id': termId, 'course_id': courseId, 'action': action, 'ref': ?ref});
  Future<List<GoLoadPerson>> loads(int deptId, int termId) async =>
      [for (final p in asMapList(asMap(await _api.get('$base/depts/$deptId/assignments?term_id=$termId'))['people'])) GoLoadPerson.fromJson(p)];

  // ── specialization ────────────────────────────────────────────────────
  Future<List<GoRound>> rounds() async => [for (final r in asMapList(asMap(await _api.get('$base/rounds'))['rounds'])) GoRound.fromJson(r)];
  Future<List<GoMyRound>> myRounds() async =>
      [for (final r in asMapList(asMap(await _api.get('$base/me/spec'))['rounds'])) GoMyRound.fromJson(r)];
  Future<dynamic> putPrefs(int roundId, List<int> deptIds) => _api.put('$base/rounds/$roundId/prefs', body: {'prefs': deptIds});
  Future<dynamic> roundAction(int id, String action, {String? councilRef}) =>
      _api.post('$base/rounds/$id/$action', body: {'council_ref': ?councilRef});

  // ── IT custody ────────────────────────────────────────────────────────
  Future<List<GoResultSet>> vault() async => [for (final s in asMapList(asMap(await _api.get('$base/vault'))['sets'])) GoResultSet.fromJson(s)];
  Future<dynamic> custody(int id, String action, {String? reason}) => _api.post('$base/vault/$id/$action', body: {'reason': ?reason});
  Future<GoItStudent> itStudent(int userId) async => GoItStudent.fromJson(asMap(await _api.get('$base/it/students/$userId')));
}
