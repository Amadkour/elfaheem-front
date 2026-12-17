// lib/features/org/govorg/go_slc_api.dart — the gov-org Phase 11 API (B9), prefix /api/v1/org/orgs/{id}/govorg/slc,
// and the signed-out /api/v1/public/govorg/slc/{org}/… (the anonymous report and its follow-up code).
// Back: features/org/govorg/api/govorg_slc_router.py, govorg_slc_public_router.py.
library;

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'go_slc_models.dart';

class GoSlcApi {
  GoSlcApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/slc';
  String get publicBase => '/api/v1/public/govorg/slc/$orgId';

  Future<GoSlcHome> home() async => GoSlcHome.fromJson(asMap(await _api.get('$base/home')));

  // ── youth welfare ─────────────────────────────────────────────────────
  Future<(List<GoSlcEvent>, bool)> events() async {
    final j = asMap(await _api.get('$base/events'));
    return ([for (final e in asMapList(j['events'])) GoSlcEvent.fromJson(e)], j['can_manage'] == true);
  }

  Future<GoSlcEvent> createEvent(Map<String, dynamic> body) async => GoSlcEvent.fromJson(asMap(await _api.post('$base/events', body: body)));
  Future<dynamic> eventAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/events/$id/$action', body: body);
  Future<dynamic> signup(int id) => _api.post('$base/events/$id/signup');
  Future<Map<String, dynamic>> checkin(int id) async => asMap(await _api.post('$base/events/$id/checkin', body: const {}));
  Future<List<GoPassportPage>> passport() async => [for (final p in asMapList(asMap(await _api.get('$base/passport'))['pages'])) GoPassportPage.fromJson(p)];
  Future<List<GoElection>> elections() async => [for (final e in asMapList(asMap(await _api.get('$base/elections'))['elections'])) GoElection.fromJson(e)];

  // ── solidarity ────────────────────────────────────────────────────────
  Future<GoPrecheck> precheck(Map<String, dynamic> answers) async => GoPrecheck.fromJson(asMap(await _api.post('$base/solidarity/precheck', body: {'answers': answers})));
  Future<dynamic> solidarityConsent() => _api.post('$base/solidarity/consent', body: const {'give': true});
  Future<dynamic> applySolidarity(Map<String, dynamic> body) => _api.post('$base/solidarity', body: body);
  Future<(List<GoSolidarity>, Map<String, List<GoSolidarity>>?)> solidarity() async {
    final j = asMap(await _api.get('$base/solidarity'));
    final b = j['board'];
    return (
      [for (final s in asMapList(j['mine'])) GoSolidarity.fromJson(s)],
      b == null ? null : {for (final e in asMap(b).entries) e.key: [for (final s in asMapList(e.value)) GoSolidarity.fromJson(s)]},
    );
  }

  // ── clinic ────────────────────────────────────────────────────────────
  Future<GoHealthCard> myCard() async => GoHealthCard.fromJson(asMap(await _api.get('$base/clinic/me')));
  Future<dynamic> saveCard(Map<String, dynamic> body) => _api.put('$base/clinic/me', body: body);
  Future<dynamic> healthConsent(bool give, {bool guardian = false}) => _api.post('$base/clinic/me/consent', body: {'give': give, 'guardian': guardian});
  Future<dynamic> bookExam() => _api.post('$base/clinic/me/book', body: const {});
  Future<GoClinicQueue> clinicQueue() async => GoClinicQueue.fromJson(asMap(await _api.get('$base/clinic/queue')));
  Future<dynamic> recordExam(int uid, String status) => _api.post('$base/clinic/cards/$uid/exam', body: {'status': status});
  Future<dynamic> breakGlass(int uid, String reason, [int? hours]) => _api.post('$base/clinic/cards/$uid/break_glass', body: {'reason': reason, 'hours': ?hours});

  // ── alumni, training, green ───────────────────────────────────────────
  Future<GoAlumniView> alumni() async => GoAlumniView.fromJson(asMap(await _api.get('$base/alumni')));
  Future<(List<GoPlacement>, bool)> placements() async {
    final j = asMap(await _api.get('$base/training/placements'));
    return ([for (final p in asMapList(j['placements'])) GoPlacement.fromJson(p)], j['can_manage'] == true);
  }

  Future<GoScoreboard> scoreboard(int year, {String meter = 'electricity'}) async => GoScoreboard.fromJson(asMap(await _api.get('$base/green/scoreboard?year=$year&meter=$meter')));

  // ── crisis ────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> report(String icon, String? location) async =>
      asMap(await _api.post('$base/crisis/report', body: {'icon': icon, 'location': ?location}));
  Future<GoCrisisBoard> board() async => GoCrisisBoard.fromJson(asMap(await _api.get('$base/crisis/board')));
  Future<dynamic> incidentAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/crisis/incidents/$id/$action', body: body);
  Future<GoSlcRisks> risks() async => GoSlcRisks.fromJson(asMap(await _api.get('$base/crisis/risks')));
  Future<dynamic> saveRisk(Map<String, dynamic> body) => _api.post('$base/crisis/risks', body: body);
  Future<List<GoSlcDrill>> drills() async => [for (final d in asMapList(asMap(await _api.get('$base/crisis/plans'))['drills'])) GoSlcDrill.fromJson(d)];
  Future<dynamic> saveDrill(Map<String, dynamic> body) => _api.post('$base/crisis/plans', body: {'kind': 'drill', ...body});
  Future<dynamic> broadcast(String text) => _api.post('$base/crisis/broadcast', body: {'text': text});
  Future<dynamic> allClear(int id) => _api.post('$base/crisis/broadcast/$id/all_clear');
  Future<List<(String, String)>> numbers() async => goNumbers(asMap(await _api.get('$publicBase/numbers', auth: false))['numbers']);

  // ── protected support ─────────────────────────────────────────────────
  Future<List<GoAccommodation>> accommodations() async =>
      [for (final a in asMapList(asMap(await _api.get('$base/support/accommodations'))['profiles'])) GoAccommodation.fromJson(a)];
  Future<dynamic> decideAccommodation(int id, List<String> arrangements) =>
      _api.post('$base/support/accommodations/$id/decide', body: {'arrangements': arrangements});
  Future<Map<String, dynamic>> fileCase(String category, String text, {bool anonymous = true, String risk = 'normal'}) async =>
      asMap(await _api.post('$base/support/cases', body: {'category': category, 'text': text, 'anonymous': anonymous, 'risk': risk}));
  Future<List<GoCase>> cases() async => [for (final c in asMapList(asMap(await _api.get('$base/support/cases'))['cases'])) GoCase.fromJson(c)];
  Future<GoCase> caseView(int id) async => GoCase.fromJson(asMap(await _api.get('$base/support/cases/$id')));
  Future<dynamic> caseAction(int id, String action, [Map<String, dynamic> body = const {}]) => _api.post('$base/support/cases/$id/$action', body: body);
  Future<GoCase> followCase(String code) async => GoCase.fromJson({...asMap(await _api.get('$publicBase/cases/$code', auth: false)), 'id': 0});
  Future<dynamic> followReply(String code, String text) => _api.post('$publicBase/cases/$code/reply', auth: false, body: {'text': text});
}
