// lib/features/live/companion/companion_core.dart
//
// A phone as the camera, microphone or speaker of one person in a live room (D-520), the pure part: identities, the
// wire shapes, the API, how the phone is folded into the person and what a handover has to do.
//
// The phone joins the same LiveKit room as `companion:<person's identity>`. A participant with that identity is never a
// person of its own: its video and audio belong to the person's tile (the identity is signed by the server, so it is the
// only thing trusted). The server rules are in ../../../../../../back/services/live_companion.py.
library;

import 'dart:convert';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/live/live_room.dart' show LiveRoomKind, LiveRoomRef;

const String kCompanionFeatureKey = 'live.companion';

/// Data messages between the person's device and their phone, topic of the room's data channel (`{"t": …}`).
const String kCompanionTopic = 'companion';

const String kCompanionPrefix = 'companion:';

bool isCompanionIdentity(String identity) => identity.startsWith(kCompanionPrefix);

/// The person a companion belongs to; null for anyone else.
String? companionPrimaryOf(String identity) =>
    isCompanionIdentity(identity) ? identity.substring(kCompanionPrefix.length) : null;

String companionIdentityFor(String primary) => '$kCompanionPrefix$primary';

/// The people in a roster: everyone but the phones.
Iterable<T> withoutCompanions<T>(Iterable<T> all, String Function(T) identity) =>
    all.where((p) => !isCompanionIdentity(identity(p)));

/// Phone by the identity of the person it belongs to.
Map<String, T> companionsByPrimary<T>(Iterable<T> all, String Function(T) identity) {
  final out = <String, T>{};
  for (final p in all) {
    final primary = companionPrimaryOf(identity(p));
    if (primary != null) out[primary] = p;
  }
  return out;
}

enum CompanionSource {
  camera,
  microphone,
  speaker;

  String get wire => name;

  static CompanionSource? tryParse(Object? v) {
    for (final s in values) {
      if (s.name == v) return s;
    }
    return null;
  }

  static Set<CompanionSource> parseAll(Object? v) {
    final items = v is List ? v : (v is String ? v.split(',') : const []);
    return {for (final x in items) ?tryParse(x is String ? x.trim() : x)};
  }
}

/// `scanned`, `approved` and `lost` are v2 (a guest phone claimed the link, the asking device approved it, the phone
/// dropped and may come back). A shipped app reads them as [none].
enum CompanionStatus {
  pending,
  scanned,
  approved,
  active,
  lost,
  declined,
  expired,
  ended,
  none;

  static CompanionStatus parse(Object? v) {
    for (final s in values) {
      if (s.name == v) return s;
    }
    return none;
  }
}

class CompanionRequest {
  const CompanionRequest({
    required this.id,
    required this.status,
    required this.kind,
    required this.refId,
    required this.sources,
    this.title = '',
    this.originLabel,
    this.expiresIn = 0,
    this.reason,
    this.primaryIdentity,
    this.secret,
    this.pushed = true,
    this.context = 'live',
    this.mode = 'companion',
    this.phoneLabel,
    this.joinMethod,
    this.choices = const [],
    this.drops = 0,
    this.code,
  });

  final int id;
  final CompanionStatus status;
  final String kind;
  final int refId;
  final Set<CompanionSource> sources;
  final String title;
  final String? originLabel;
  final int expiresIn;
  final String? reason;
  final String? primaryIdentity;

  /// Only in the answer to the request itself: the QR link's secret.
  final String? secret;

  /// False: the server has no phone to push to (no app signed in on one): the QR is the way.
  final bool pushed;

  /// `live` | `exam`; `companion` | `handoff` (v2; an older server sends neither).
  final String context;
  final String mode;

  /// "Safari · iPhone", once a phone claimed the link.
  final String? phoneLabel;

  /// `push` | `account_qr` | `guest_qr` | `guest_code`.
  final String? joinMethod;

  /// The numbers to pick from while `scanned` (one is the phone's); only the owner gets them.
  final List<String> choices;
  final int drops;

  /// The 6 digits typed at `alfheemacademy.com/k`; only in the answer to the request itself.
  final String? code;

  bool get pending => status == CompanionStatus.pending;
  bool get active => status == CompanionStatus.active;
  bool get scanned => status == CompanionStatus.scanned;
  bool get lost => status == CompanionStatus.lost;
  bool get isExam => context == 'exam';
  bool get isHandoff => mode == 'handoff';

  /// The phone is (or may still come back as) part of the sitting.
  bool get live => status == CompanionStatus.active || status == CompanionStatus.lost;
  bool get isFinal =>
      status == CompanionStatus.declined || status == CompanionStatus.expired || status == CompanionStatus.ended;
  LiveRoomRef get ref => LiveRoomRef(kind == 'meeting' ? LiveRoomKind.meeting : LiveRoomKind.session, refId);

  static int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
  static String? _s(Object? v) {
    final s = '${v ?? ''}'.trim();
    return s.isEmpty || s == 'null' ? null : s;
  }

  factory CompanionRequest.fromJson(Map j) => CompanionRequest(
        id: _i(j['id']),
        status: CompanionStatus.parse(j['status']),
        kind: '${j['kind'] ?? 'session'}',
        refId: _i(j['ref_id']),
        sources: CompanionSource.parseAll(j['sources']),
        title: _s(j['title']) ?? '',
        originLabel: _s(j['origin_label']),
        expiresIn: _i(j['expires_in']),
        reason: _s(j['reason']),
        primaryIdentity: _s(j['primary_identity']),
        secret: _s(j['secret']),
        pushed: j['pushed'] != false,
        context: _s(j['context']) ?? 'live',
        mode: _s(j['mode']) ?? 'companion',
        phoneLabel: _s(j['phone_label']),
        joinMethod: _s(j['join_method']),
        choices: [if (j['choices'] is List) for (final c in j['choices'] as List) '$c'],
        drops: _i(j['drops']),
        code: _s(j['code']),
      );

  static CompanionRequest? maybeFrom(Object? j) => j is Map ? CompanionRequest.fromJson(j) : null;
}

/// What a phone gets on Accept: everything it needs to join.
class CompanionJoin {
  const CompanionJoin({
    required this.request,
    required this.token,
    required this.url,
    required this.identity,
    this.resumeToken,
    this.captureNote,
  });

  final CompanionRequest request;
  final String token;
  final String url;
  final String identity;

  /// v2: the opaque token the phone resumes with after a drop (it rotates on every use).
  final String? resumeToken;

  /// v2, exam only: what the sitting keeps, shown to the phone's owner.
  final CompanionCaptureNote? captureNote;

  factory CompanionJoin.fromJson(Map j) => CompanionJoin(
        request: CompanionRequest.fromJson(j),
        token: '${j['token'] ?? ''}',
        url: '${j['ws_url'] ?? ''}',
        identity: '${j['identity'] ?? ''}',
        resumeToken: CompanionRequest._s(j['resume_token']),
        captureNote: j['capture_note'] is Map ? CompanionCaptureNote.fromJson(j['capture_note'] as Map) : null,
      );
}

class CompanionCaptureNote {
  const CompanionCaptureNote({this.videoStored = false, this.audioStored = false, this.photos = false});
  final bool videoStored;
  final bool audioStored;
  final bool photos;

  factory CompanionCaptureNote.fromJson(Map j) =>
      CompanionCaptureNote(videoStored: j['video_stored'] == true, audioStored: j['audio_stored'] == true, photos: j['photos'] == true);
}

/// The answer of `POST /public/companion/claim`: no name, no exam or room title.
class CompanionClaim {
  const CompanionClaim({
    required this.id,
    required this.claimToken,
    required this.matchCode,
    this.mode = 'companion',
    this.context = 'live',
    this.sources = const {},
    this.originLabel,
    this.expiresIn = 0,
  });

  final int id;
  final String claimToken;

  /// The number the phone shows; the asking device has it among three.
  final String matchCode;
  final String mode;
  final String context;
  final Set<CompanionSource> sources;
  final String? originLabel;
  final int expiresIn;

  factory CompanionClaim.fromJson(Map j) => CompanionClaim(
        id: CompanionRequest._i(j['id']),
        claimToken: '${j['claim_token'] ?? ''}',
        matchCode: '${j['match_code'] ?? ''}',
        mode: CompanionRequest._s(j['mode']) ?? 'companion',
        context: CompanionRequest._s(j['context']) ?? 'live',
        sources: CompanionSource.parseAll(j['sources']),
        originLabel: CompanionRequest._s(j['origin_label']),
        expiresIn: CompanionRequest._i(j['expires_in']),
      );
}

/// A guest phone's resume answer: a fresh LiveKit token and the NEXT resume token.
class CompanionResume {
  const CompanionResume({required this.token, required this.url, required this.identity, required this.resumeToken, this.sources = const {}});
  final String token;
  final String url;
  final String identity;
  final String resumeToken;
  final Set<CompanionSource> sources;

  factory CompanionResume.fromJson(Map j) => CompanionResume(
        token: '${j['token'] ?? ''}',
        url: '${j['ws_url'] ?? ''}',
        identity: '${j['identity'] ?? ''}',
        resumeToken: '${j['resume_token'] ?? ''}',
        sources: CompanionSource.parseAll(j['sources']),
      );
}

/// The answer of `POST /public/companion/beat`.
class CompanionBeat {
  const CompanionBeat({required this.status, this.sources = const {}});
  final CompanionStatus status;
  final Set<CompanionSource> sources;

  factory CompanionBeat.fromJson(Map j) => CompanionBeat(status: CompanionStatus.parse(j['status']), sources: CompanionSource.parseAll(j['sources']));
}

/// What `POST /public/companion/join` answered: still waiting for the approval (202 `scanned`) or the join.
class CompanionPhoneJoin {
  const CompanionPhoneJoin.waiting() : join = null;
  const CompanionPhoneJoin.ready(CompanionJoin this.join);
  final CompanionJoin? join;
  bool get waiting => join == null;
}

class CompanionApi {
  CompanionApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  static String _room(LiveRoomRef ref) => '/api/v1/live/${ref.kindName}/${ref.id}/companion';

  Future<CompanionRequest> ask(LiveRoomRef ref, Set<CompanionSource> sources, {String? originLabel, String? mode}) async =>
      CompanionRequest.fromJson(await _api.post(_room(ref), body: {
        'sources': [for (final s in sources) s.wire],
        'origin_label': ?originLabel,
        'mode': ?mode,
      }) as Map);

  Future<CompanionRequest?> current(LiveRoomRef ref) async =>
      CompanionRequest.maybeFrom((await _api.get(_room(ref)) as Map)['request']);

  Future<CompanionRequest?> pending() async =>
      CompanionRequest.maybeFrom((await _api.get('/api/v1/me/live-companion/pending') as Map)['request']);

  Future<CompanionRequest> bySecret(String secret) async =>
      CompanionRequest.fromJson(await _api.get('/api/v1/me/live-companion/link/$secret') as Map);

  Future<CompanionJoin> accept(int id) async =>
      CompanionJoin.fromJson(await _api.post('/api/v1/me/live-companion/$id/accept') as Map);

  Future<CompanionRequest> decline(int id) async =>
      CompanionRequest.fromJson(await _api.post('/api/v1/me/live-companion/$id/decline') as Map);

  Future<CompanionRequest> setSources(int id, Set<CompanionSource> sources) async =>
      CompanionRequest.fromJson(await _api.put('/api/v1/me/live-companion/$id/sources', body: {
        'sources': [for (final s in sources) s.wire],
      }) as Map);

  Future<void> end(int id, {String reason = 'user'}) async {
    await _api.post('/api/v1/me/live-companion/$id/end', body: {'reason': reason});
  }

  /// The asking device picks the number the phone shows (C11); a wrong one ends the row (409 `match_wrong`).
  Future<CompanionRequest> approve(int id, String match) async =>
      CompanionRequest.fromJson(await _api.post('/api/v1/me/live-companion/$id/approve', body: {'match': match}) as Map);

  /// A signed-in phone after a drop (C12).
  Future<CompanionJoin> rejoin(int id) async => CompanionJoin.fromJson(await _api.post('/api/v1/me/live-companion/$id/rejoin') as Map);

  // ── the guest phone: no sign-in, so `auth: false` (C13–C17) ──

  static const _pub = '/api/v1/public/companion';

  /// Exactly one of [secret] / [code].
  Future<CompanionClaim> claim({String? secret, String? code, required String deviceId, required String deviceLabel}) async =>
      CompanionClaim.fromJson(await _api.post('$_pub/claim',
          body: {'secret': ?secret, 'code': ?code, 'device_id': deviceId, 'device_label': deviceLabel}, auth: false) as Map);

  /// Polled until the asking device approves. A 410 (`companion_ended`) and a 401 (`claim_invalid`) throw.
  Future<CompanionPhoneJoin> join(int id, String claimToken) async {
    final r = await _api.post('$_pub/join', body: {'id': id, 'claim_token': claimToken}, auth: false);
    if (r is! Map || (r['status'] == 'scanned' && r['token'] == null)) return const CompanionPhoneJoin.waiting();
    return CompanionPhoneJoin.ready(CompanionJoin.fromJson(r));
  }

  Future<CompanionResume> resume(int id, String resumeToken, String deviceId) async => CompanionResume.fromJson(
      await _api.post('$_pub/resume', body: {'id': id, 'resume_token': resumeToken, 'device_id': deviceId}, auth: false) as Map);

  Future<CompanionBeat> beat(int id, String resumeToken, {int? battery, bool? charging}) async => CompanionBeat.fromJson(await _api.post(
      '$_pub/beat',
      body: {'id': id, 'resume_token': resumeToken, 'battery': ?battery, 'charging': ?charging},
      auth: false) as Map);

  Future<void> leave(int id, String token) async {
    await _api.post('$_pub/leave', body: {'id': id, 'token': token}, auth: false);
  }
}

// ── the data messages between the two devices ─────────────────────────────────────────────────────────────────

/// `{"t":"set","mic":bool,"cam":bool,"spk":bool,"flip":true}` web → phone · `{"t":"state", …, "front":bool}` phone → web ·
/// `{"t":"sources","sources":[…]}` web → phone after the server changed the rights · `{"t":"bye"}` either way.
List<int> companionPacket(Map<String, Object?> m) => utf8.encode(jsonEncode(m));

Map<String, dynamic>? companionFromPacket(List<int> data) {
  try {
    final m = jsonDecode(utf8.decode(data));
    return m is Map<String, dynamic> ? m : null;
  } catch (_) {
    return null;
  }
}

/// The device-to-device heartbeat (plan §4.4): `{"t":"ping","n":k}` answered by `{"t":"pong","n":k}`.
List<int> companionPingPacket(int n) => companionPacket({'t': 'ping', 'n': n});
List<int> companionPongPacket(int n) => companionPacket({'t': 'pong', 'n': n});

/// The counter of a message of [type] (`ping` or `pong`); null for anything else.
int? companionBeatNumber(Map<String, dynamic>? m, String type) {
  if (m == null || m['t'] != type) return null;
  final n = m['n'];
  return n is num ? n.toInt() : null;
}

// ── the handover ──────────────────────────────────────────────────────────────────────────────────────────────

class CompanionActions {
  const CompanionActions({this.webMic, this.webCam, this.roomAudioMuted});

  /// Turn this device's mic / camera on or off; null = leave it.
  final bool? webMic;
  final bool? webCam;

  /// Mute (true) or unmute (false) the room's audio on this device; null = leave it.
  final bool? roomAudioMuted;

  bool get isEmpty => webMic == null && webCam == null && roomAudioMuted == null;
}

/// Decides what this device must do when the phone starts or stops providing something. It remembers how the mic and
/// camera were when the phone took them, so a dropped phone leaves things as they were. Muting the phone while it
/// is the mic does not bring this device's mic back: the person muted, not the phone left.
class CompanionHandover {
  bool? _savedMic;
  bool? _savedCam;
  bool _speaker = false;

  bool get micHeld => _savedMic != null;
  bool get camHeld => _savedCam != null;

  CompanionActions sync({
    required bool phoneHasMic,
    required bool phoneHasCam,
    required bool phoneSpeaker,
    required bool webMicOn,
    required bool webCamOn,
  }) {
    bool? mic;
    bool? cam;
    bool? audio;
    if (phoneHasMic && _savedMic == null) {
      _savedMic = webMicOn;
      if (webMicOn) mic = false;
    } else if (!phoneHasMic && _savedMic != null) {
      if (_savedMic!) mic = true;
      _savedMic = null;
    }
    if (phoneHasCam && _savedCam == null) {
      _savedCam = webCamOn;
      if (webCamOn) cam = false;
    } else if (!phoneHasCam && _savedCam != null) {
      if (_savedCam!) cam = true;
      _savedCam = null;
    }
    if (phoneSpeaker != _speaker) {
      _speaker = phoneSpeaker;
      audio = phoneSpeaker;
    }
    return CompanionActions(webMic: mic, webCam: cam, roomAudioMuted: audio);
  }

  /// The phone is gone (the room's clean-up): what must come back on this device, once.
  CompanionActions release() => sync(phoneHasMic: false, phoneHasCam: false, phoneSpeaker: false, webMicOn: false, webCamOn: false);
}

/// Sources that leave the sound path split between the two devices: the phone's mic hears this device's speaker (or
/// the other way round) and no echo canceller can help, because neither sees the other's signal.
bool companionSplitsAudio(Set<CompanionSource> sources) =>
    sources.contains(CompanionSource.microphone) != sources.contains(CompanionSource.speaker);

// ── the rotating code (CONTRACT §2: "the sheet asks for a fresh request when it expires, so the QR rotates") ──────

/// How long a sheet keeps asking for a fresh code by itself while nobody has paired yet (a new QR and code every
/// 2 minutes); after that the sheet shows the ended state with a "New code" button.
const Duration kCompanionRenewFor = Duration(minutes: 15);

/// How long after its end time a code that still reads `pending` is replaced anyway (the server's sweep may lag).
const Duration kCompanionExpiryGrace = Duration(seconds: 2);

/// When the running code dies, from the request's `expires_in`; null when the server gave none.
DateTime? companionCodeExpiresAt(CompanionRequest r, DateTime now) =>
    r.expiresIn > 0 ? now.add(Duration(seconds: r.expiresIn)) : null;

/// A link that nobody paired yet stopped: true when the sheet should quietly ask for a fresh one (new QR, new code)
/// instead of showing "ended". [before] is the last status this device knew, [now] the new one (null: the server has
/// no open row any more, which is how an expired one reads after the sweep). Only a timeout renews: a decline, a
/// wrong number (`ended(mismatch)`) or any other end is the person's or the server's answer and is shown. Never once
/// the phone was in ([wasLive]), after the person stopped ([closed]), or past [kCompanionRenewFor] of waiting.
bool companionShouldRenew({
  required CompanionStatus? before,
  required CompanionStatus? now,
  required Duration waited,
  bool closed = false,
  bool wasLive = false,
}) {
  if (closed || wasLive) return false;
  const unpaired = {CompanionStatus.pending, CompanionStatus.scanned, CompanionStatus.approved};
  if (before == null || !unpaired.contains(before)) return false;
  if (now != null && now != CompanionStatus.expired) return false;
  return waited < kCompanionRenewFor;
}
