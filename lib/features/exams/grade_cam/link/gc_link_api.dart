// Grade Cam with the phone as the camera (D-2866; server D-2881, features/exams/api/grade_cam_router.py): the calls.
//
//   PUT    /grade-cam/sessions/{client_id}                 the web starts the session (setup.linked = true); a linked
//                                                          session refuses a whole-document PUT: 409 session_linked
//   GET    /grade-cam/sessions/{client_id}                 the whole session (covers with their `rev`, the version)
//   POST   /grade-cam/sessions/{client_id}/covers          {cover, audit[]} → {version, covers_count, cover_rev}
//   DELETE /grade-cam/sessions/{client_id}/covers/{id}?rev= a tombstone, so a late replay never brings it back
//   POST   /grade-cam/sessions/{client_id}/link            {device, state} → the devices' states (Redis, TTL 90 s)
//
// Every call answers a [GcLinkError] with a [GcLinkFailure] the screens can word; nothing here shows anything.
// A server without these routes (an older deploy) answers 404 / 405 without our code: [GcLinkFailure.routeMissing].
library;

import 'package:flutter_education_app/core/api_client.dart';

import '../grade_cam_api.dart' show gcSessionPayload;
import '../grade_cam_rules.dart';
import '../grade_cam_session.dart';

/// The kill switch of the phone link (catalog: exam.grade_cam.phone_link); `exam.grade_cam` still hides all of it.
const kGcPhoneLinkFeatureKey = 'exam.grade_cam.phone_link';

enum GcLinkDevice { web, phone }

/// One device's link. [unknown]: the server could not tell (its shared store is down) or never said.
enum GcLinkState { waiting, open, scanning, closed, unknown }

GcLinkState gcLinkStateOf(Object? v) {
  for (final s in GcLinkState.values) {
    if (s.name == '$v') return s;
  }
  return GcLinkState.unknown;
}

GcLinkDevice? gcLinkDeviceOf(Object? v) {
  for (final d in GcLinkDevice.values) {
    if (d.name == '$v') return d;
  }
  return null;
}

enum GcLinkFailure {
  /// No network, a timeout, a 5xx: tried again later.
  offline,

  /// The server has no such route yet.
  routeMissing,

  /// 403 feature_disabled (the switch, the country, the person's access).
  featureOff,

  /// 403 students_not_allowed or any other refusal.
  denied,

  /// 404 session_not_found: the session is gone (deleted, another account).
  notFound,

  /// 409 session_linked: the whole-document save is refused while linked.
  linked,

  /// A 4xx the same request will always get (a bad body): dropped, never retried.
  rejected,
}

class GcLinkError implements Exception {
  const GcLinkError(this.failure, [this.code]);
  final GcLinkFailure failure;
  final String? code;

  @override
  String toString() => 'GcLinkError(${failure.name}${code == null ? '' : ', $code'})';
}

/// The failure an error from [ApiClient] means.
GcLinkFailure gcLinkFailureOf(Object e) {
  if (e is GcLinkError) return e.failure;
  if (e is! ApiException) return GcLinkFailure.offline;
  final code = e.code ?? e.detail['code']?.toString();
  final st = e.statusCode;
  if (st == 0 || st >= 500 || st == 408 || st == 429) return GcLinkFailure.offline;
  if (st == 409) return code == 'session_linked' ? GcLinkFailure.linked : GcLinkFailure.rejected;
  if (st == 403) return code == 'feature_disabled' ? GcLinkFailure.featureOff : GcLinkFailure.denied;
  if (st == 404) return code == 'session_not_found' ? GcLinkFailure.notFound : GcLinkFailure.routeMissing;
  if (st == 405) return GcLinkFailure.routeMissing;
  return GcLinkFailure.rejected;
}

/// One device as the server last heard it.
class GcPeer {
  const GcPeer(this.state, {this.at, this.tab});
  final GcLinkState state;

  /// When the server heard it (UTC), when it says.
  final DateTime? at;

  /// The browser tab that holds the web side (only the web sends one).
  final String? tab;

  static GcPeer? parse(Object? v) {
    if (v == null) return null;
    if (v is Map) return GcPeer(gcLinkStateOf(v['state']), at: DateTime.tryParse('${v['at'] ?? ''}')?.toUtc(), tab: v['tab']?.toString());
    return GcPeer(gcLinkStateOf(v));
  }
}

/// What the server says about the two devices. [unknown]: it could not tell (never an error to the person).
class GcLinkStates {
  const GcLinkStates({this.web, this.phone, this.unknown = false, this.pushed});
  final GcPeer? web, phone;
  final bool unknown;

  /// The answer to the web's `waiting`: false = the account has no phone to push to (the QR becomes the main action).
  final bool? pushed;

  static const none = GcLinkStates();

  /// Reads the link reply `{device, state, peer: {device, state: …|null|unknown}, linked, pushed}` (D-2881: a null
  /// peer state = the other device is not there, read as `waiting`), and also `{web, phone}` (GET …/link, optionally
  /// under `link` / `states`); each device a state name or `{state, at, tab}`.
  static GcLinkStates parse(Object? body) {
    if (body is! Map) return const GcLinkStates(unknown: true);
    final peer = body['peer'];
    final self = gcLinkDeviceOf(body['device']);
    if (peer is Map && self != null) {
      final other = gcLinkDeviceOf(peer['device']) ?? (self == GcLinkDevice.web ? GcLinkDevice.phone : GcLinkDevice.web);
      final st = peer['state'];
      final p = st == null ? const GcPeer(GcLinkState.waiting) : GcPeer(gcLinkStateOf(st), tab: peer['tab']?.toString());
      final me = GcPeer(gcLinkStateOf(body['state']), tab: body['tab']?.toString());
      return GcLinkStates(
        web: other == GcLinkDevice.web ? p : me,
        phone: other == GcLinkDevice.phone ? p : me,
        unknown: '$st' == 'unknown',
        pushed: body['pushed'] is bool ? body['pushed'] as bool : null,
      );
    }
    Map m = body;
    for (final k in const ['link', 'states', 'devices']) {
      if (m[k] is Map) m = m[k] as Map;
    }
    final unknown = body['unknown'] == true || '${body['state']}' == 'unknown' || m['unknown'] == true;
    // GET …/link: `{web, phone, web_tab, phone_tab}`
    GcPeer? withTab(GcPeer? p, Object? t) => p == null || p.tab != null || t == null ? p : GcPeer(p.state, at: p.at, tab: '$t');
    return GcLinkStates(
      web: withTab(GcPeer.parse(m['web']), m['web_tab']),
      phone: withTab(GcPeer.parse(m['phone']), m['phone_tab']),
      unknown: unknown,
    );
  }
}

/// A cover on the wire. [rev] orders the changes of one cover across both devices.
Map<String, dynamic> gcCoverWire(GcCover c, int rev) => {
      'id': c.id,
      'seq': c.seq,
      'seat': c.seat,
      'values': c.values?.toJson() ?? <String, dynamic>{},
      'status': c.status.name,
      'notes': c.reason,
      'scanned_at': c.scannedAt.toUtc().toIso8601String(),
      if (c.sheetRow != null) 'sheet_row': c.sheetRow,
      'rev': rev,
    };

/// The fields of [gcCoverWire] that are the cover itself (no rev): two covers with the same signature are the same.
String gcCoverSignature(GcCover c) {
  final w = gcCoverWire(c, 0)..remove('rev');
  return w.toString();
}

/// A cover the server sent. Null when it cannot be read (it is skipped, never a crash).
({GcCover cover, int rev, bool deleted})? gcCoverFromWire(Object? raw) {
  if (raw is! Map) return null;
  try {
    final id = '${raw['id'] ?? ''}';
    if (id.isEmpty) return null;
    final v = raw['values'];
    GcValues? values;
    if (v is Map && v['questions'] is List) values = GcValues.fromJson(v.cast<String, dynamic>());
    GcCoverStatus status = GcCoverStatus.pending;
    for (final s in GcCoverStatus.values) {
      if (s.name == raw['status']) status = s;
    }
    final cover = GcCover(
      id: id,
      seq: (raw['seq'] as num?)?.toInt() ?? 0,
      seat: raw['seat']?.toString(),
      values: values,
      status: status,
      reason: raw['notes']?.toString(),
      scannedAt: DateTime.tryParse('${raw['scanned_at'] ?? ''}')?.toUtc() ?? DateTime.now().toUtc(),
      sheetRow: (raw['sheet_row'] as num?)?.toInt(),
    );
    return (cover: cover, rev: (raw['rev'] as num?)?.toInt() ?? 0, deleted: raw['deleted'] == true);
  } catch (_) {
    return null;
  }
}

/// The audit lines of one change, as the whole-document save sends them.
List<Map<String, dynamic>> gcAuditWire(Iterable<GcAuditEntry> entries) => [
      for (final a in entries)
        {'at': a.at.toUtc().toIso8601String(), 'by': a.by.id, 'action': a.action, 'cover_id': a.coverId, 'field': a.field, 'old': a.oldValue, 'new': a.newValue},
    ];

/// The session as the server holds it.
class GcRemoteSession {
  const GcRemoteSession({
    required this.clientId,
    required this.mode,
    required this.title,
    required this.setup,
    required this.covers,
    required this.version,
    this.linked = false,
    this.link = GcLinkStates.none,
    this.updatedAt,
    this.coversCount,
  });

  final String clientId;
  final GcMode mode;
  final String title;

  /// Null when it cannot be read (the session cannot be scanned then).
  final GcSetup? setup;
  final List<({GcCover cover, int rev, bool deleted})> covers;
  final int version;
  final bool linked;
  final GcLinkStates link;
  final DateTime? updatedAt;

  /// The list's count (the list carries no covers).
  final int? coversCount;

  static GcRemoteSession parse(Map j) {
    final setupRaw = j['setup'];
    GcSetup? setup;
    try {
      if (setupRaw is Map && setupRaw['questions'] != null) setup = GcSetup.fromJson(setupRaw.cast<String, dynamic>());
    } catch (_) {}
    return GcRemoteSession(
      clientId: '${j['client_id'] ?? j['id'] ?? ''}',
      mode: '${j['mode']}' == 'review' ? GcMode.review : GcMode.entry,
      title: '${j['title'] ?? ''}',
      setup: setup,
      covers: [
        for (final c in (j['covers'] is List ? j['covers'] as List : const []))
          ?gcCoverFromWire(c),
      ],
      version: (j['version'] as num?)?.toInt() ?? 0,
      linked: j['linked'] == true || (setupRaw is Map && setupRaw['linked'] == true),
      link: j.containsKey('link') ? GcLinkStates.parse(j) : GcLinkStates.none,
      updatedAt: DateTime.tryParse('${j['updated_at'] ?? ''}')?.toUtc(),
      coversCount: (j['covers_count'] as num?)?.toInt(),
    );
  }
}

/// Whether a linked session in the list is still worth offering: the computer still holds it (`waiting` / `open`),
/// or the list does not say and it changed within the link's two idle hours.
bool gcLinkStillOpen(GcRemoteSession s, DateTime nowUtc) {
  final web = s.link.web?.state;
  if (web == GcLinkState.closed) return false;
  if (web == GcLinkState.waiting || web == GcLinkState.open || web == GcLinkState.scanning) return true;
  final at = s.updatedAt;
  return at != null && nowUtc.difference(at) < const Duration(hours: 2);
}

/// The server's answer to one cover.
class GcCoverAck {
  const GcCoverAck({required this.version, this.coversCount, this.rev, this.applied});
  final int version;
  final int? coversCount;

  /// False: the server did not take this write (it keeps another device's edit, or a tombstone refused it); null from
  /// a server that does not say.
  final bool? applied;

  /// The rev the server keeps (higher than ours: a newer fix from the other device won).
  final int? rev;

  static GcCoverAck parse(Object? j) {
    final m = j is Map ? j : const {};
    return GcCoverAck(
      version: (m['version'] as num?)?.toInt() ?? 0,
      coversCount: (m['covers_count'] as num?)?.toInt(),
      rev: (m['cover_rev'] as num?)?.toInt(),
      applied: m['applied'] is bool ? m['applied'] as bool : null,
    );
  }
}

abstract class GcLinkApi {
  /// Saves the new session with `setup.linked = true`. A 409 session_linked means the server already has it linked:
  /// that is success here.
  Future<void> start(GcSession s);
  Future<GcRemoteSession> fetch(String clientId);
  Future<GcCoverAck> upsertCover(String clientId, Map<String, dynamic> cover, List<Map<String, dynamic>> audit);
  Future<GcCoverAck> deleteCover(String clientId, String coverId, int rev);
  /// [askAgain]: the web asks the phone once more although its state stays `waiting` (the server pushes again).
  Future<GcLinkStates> setLink(String clientId, GcLinkDevice device, GcLinkState state, {String? tab, bool askAgain = false});

  /// The person's sessions that are linked (newest first); empty when the server does not say.
  Future<List<GcRemoteSession>> linkedSessions();
}

class GcHttpLinkApi implements GcLinkApi {
  GcHttpLinkApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  static String _path(String id) => '/api/v1/grade-cam/sessions/${Uri.encodeComponent(id)}';

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw GcLinkError(gcLinkFailureOf(e), e is ApiException ? (e.code ?? e.detail['code']?.toString()) : null);
    }
  }

  @override
  Future<void> start(GcSession s) async {
    final body = gcSessionPayload(s);
    body['setup'] = {...(body['setup'] as Map), 'linked': true};
    try {
      await _call(() => _api.put(_path(s.id), body: body));
    } on GcLinkError catch (e) {
      if (e.failure != GcLinkFailure.linked) rethrow;
    }
  }

  @override
  Future<GcRemoteSession> fetch(String clientId) => _call(() async {
        final r = await _api.get(_path(clientId));
        if (r is! Map) throw const GcLinkError(GcLinkFailure.offline);
        return GcRemoteSession.parse({'client_id': clientId, ...r});
      });

  @override
  Future<GcCoverAck> upsertCover(String clientId, Map<String, dynamic> cover, List<Map<String, dynamic>> audit) =>
      _call(() async => GcCoverAck.parse(await _api.post('${_path(clientId)}/covers', body: {'cover': cover, 'audit': audit})));

  @override
  Future<GcCoverAck> deleteCover(String clientId, String coverId, int rev) => _call(
      () async => GcCoverAck.parse(await _api.delete('${_path(clientId)}/covers/${Uri.encodeComponent(coverId)}', queryParams: {'rev': rev})));

  @override
  Future<GcLinkStates> setLink(String clientId, GcLinkDevice device, GcLinkState state, {String? tab, bool askAgain = false}) =>
      _call(() async => GcLinkStates.parse(await _api.post('${_path(clientId)}/link',
          body: {'device': device.name, 'state': state.name, 'tab': ?tab, if (askAgain) 'ask_again': true})));

  @override
  Future<List<GcRemoteSession>> linkedSessions() => _call(() async {
        final r = await _api.get('/api/v1/grade-cam/sessions');
        final list = r is Map && r['sessions'] is List ? r['sessions'] as List : const [];
        return [
          for (final x in list)
            if (x is Map) GcRemoteSession.parse(x),
        ].where((s) => s.linked).toList();
      });
}
