// lib/features/live/companion/companion_link.dart
//
// The person's side of a companion phone (D-520): asks for the phone, watches it arrive and leave in the LiveKit
// room, and hands this device's microphone, camera and sound over and back (`CompanionHandover`). RoomPage owns one and
// feeds it the room's events; the sheet (companion_sheet.dart) and the bar read it.
//
// v2 (plan §4.4, CONTRACT §1): a guest phone that scanned the code waits for this device to pick the matching number
// (`approve`); a phone that drops is `lost`, NOT ended: this device keeps the handover (its own mic and camera stay
// off) for 20 s while the phone reconnects, then takes them back (`CompanionDropKeeper`), and hands them over again
// when the phone returns. The two devices ping each other on the data topic (`CompanionHealth`): `linkLevel`.
library;

import 'dart:async';
import 'dart:developer' show log;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/live_room.dart' show LiveRoomRef;
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/companion/companion_platform.dart' as platform;
import 'package:flutter_education_app/features/live/companion/companion_words.dart';

// The one bilingual table of the server's codes lives in companion_words.dart; older imports of this file keep working.
export 'package:flutter_education_app/features/live/companion/companion_words.dart' show companionErrorText;

/// What RoomPage lends the link: this device's mic and camera, and the way to say something on screen.
abstract class CompanionHost {
  bool get webMicOn;
  bool get webCamOn;
  Future<void> setWebMic(bool on);
  Future<void> setWebCam(bool on);
  void companionNotice(String text, {bool error = false});
}

/// `ringing` covers pending and scanned (the request's status tells which); `connecting` is approved / accepted;
/// `lost` is a phone that dropped and may come back.
enum CompanionStage { idle, ringing, connecting, active, lost }

/// [r] with some fields changed (the server's event carries only a few).
CompanionRequest companionRequestWith(CompanionRequest r,
        {CompanionStatus? status, Set<CompanionSource>? sources, String? phoneLabel, List<String>? choices}) =>
    CompanionRequest(
      id: r.id,
      status: status ?? r.status,
      kind: r.kind,
      refId: r.refId,
      sources: sources ?? r.sources,
      title: r.title,
      originLabel: r.originLabel,
      expiresIn: r.expiresIn,
      reason: r.reason,
      primaryIdentity: r.primaryIdentity,
      secret: r.secret,
      pushed: r.pushed,
      context: r.context,
      mode: r.mode,
      phoneLabel: phoneLabel ?? r.phoneLabel,
      joinMethod: r.joinMethod,
      choices: choices ?? r.choices,
      drops: r.drops,
      code: r.code,
    );

/// The handover through a drop (plan §4.4), pure so the 20 s rule is testable: while the phone is present the handover
/// follows what it provides; a drop changes nothing on this device; past [CompanionTimings.meetingGiveBack] the devices
/// come back once; the phone's return hands them over again (the next [present]).
class CompanionDropKeeper {
  CompanionDropKeeper({CompanionHandover? handover}) : handover = handover ?? CompanionHandover();

  final CompanionHandover handover;
  DateTime? _lostAt;
  bool _gaveBack = false;

  bool get isLost => _lostAt != null;

  /// The devices already came back during this drop.
  bool get gaveBack => _gaveBack;

  Duration lostFor(DateTime now) => _lostAt == null ? Duration.zero : now.difference(_lostAt!);

  /// The phone is in the room (or nothing runs): the handover follows it.
  CompanionActions present({
    required bool phoneHasMic,
    required bool phoneHasCam,
    required bool phoneSpeaker,
    required bool webMicOn,
    required bool webCamOn,
  }) {
    _lostAt = null;
    _gaveBack = false;
    return handover.sync(
        phoneHasMic: phoneHasMic, phoneHasCam: phoneHasCam, phoneSpeaker: phoneSpeaker, webMicOn: webMicOn, webCamOn: webCamOn);
  }

  /// The phone dropped: nothing changes on this device yet.
  void lost(DateTime now) => _lostAt ??= now;

  /// While lost: the give-back, once, when it is due; null otherwise.
  CompanionActions? tick(DateTime now) {
    if (_lostAt == null || _gaveBack || !companionGiveBackDue(lostFor(now))) return null;
    _gaveBack = true;
    return handover.release();
  }

  /// The link ended: everything comes back now.
  CompanionActions end() {
    _lostAt = null;
    _gaveBack = false;
    return handover.release();
  }
}

class CompanionLink extends ChangeNotifier {
  CompanionLink({required this.room, required this.ref, required this.host, CompanionApi? api})
      : _api = api ?? CompanionApi();

  final Room room;
  final LiveRoomRef ref;
  final CompanionHost host;
  final CompanionApi _api;

  CompanionStage stage = CompanionStage.idle;
  CompanionRequest? request;
  Set<CompanionSource> wanted = const {CompanionSource.camera};
  String? error;

  /// The QR link's secret and 6-digit code of the running request (only the ask's answer carries them).
  String? secret;
  String? code;

  /// When the running code dies (from `expires_in`); the sheet counts down to it and asks for a fresh one by itself.
  DateTime? codeExpiresAt;

  /// Why the last link ended (the server's reason), until the next ask; the sheet words it.
  String? endReason;

  /// The phone is lost and this device already took its mic and camera back.
  bool get gaveBack => _keeper.gaveBack;

  /// How well the two devices hear each other while the phone is in. A phone page that never answers a ping (an
  /// older one) reads as good: only a phone that answered once can go weak.
  CompanionLinkLevel get linkLevel {
    if (stage == CompanionStage.lost) return CompanionLinkLevel.lost;
    if (stage != CompanionStage.active || !_heardPong) return CompanionLinkLevel.good;
    return _health.level;
  }
  bool noPhoneToPush = false;
  bool busy = false;

  bool _disposed = false;
  bool _endedByPerson = false;
  EventsListener<RoomEvent>? _listener;
  StreamSubscription<LiveEvent>? _events;
  EventOrPoll? _wait;
  final CompanionDropKeeper _keeper = CompanionDropKeeper();
  final CompanionHealth _health = CompanionHealth();
  bool _heardPong = false;
  Timer? _pingTimer;
  Timer? _giveBackTimer;

  /// The rotating code (CONTRACT §2): when the person asked (the 15-minute clock), the timer at the code's end, and a
  /// renewal in flight.
  DateTime? _waitSince;
  Timer? _expiry;
  bool _renewing = false;

  /// The clock; tests may replace it.
  DateTime Function() now = DateTime.now;

  String? get _myIdentity => room.localParticipant?.identity;

  RemoteParticipant? get phone {
    final me = _myIdentity;
    if (me == null) return null;
    final id = companionIdentityFor(me);
    return room.remoteParticipants.values.firstWhereOrNull((p) => p.identity == id);
  }

  bool get phoneConnected => phone != null;

  TrackPublication? _pub(Participant? p, TrackSource source, {required bool audio}) {
    if (p == null) return null;
    final Iterable<TrackPublication> pubs = audio ? p.audioTrackPublications : p.videoTrackPublications;
    return pubs.firstWhereOrNull((t) => t.source == source);
  }

  bool get phoneIsMic => _pub(phone, TrackSource.microphone, audio: true) != null;
  bool get phoneIsCamera => _pub(phone, TrackSource.camera, audio: false) != null;
  bool get phoneIsSpeaker => phoneConnected && (request?.sources.contains(CompanionSource.speaker) ?? false);

  /// The phone's mic / camera are on (the person may have muted them on the phone).
  bool get phoneMicOn => _pub(phone, TrackSource.microphone, audio: true)?.muted == false;
  bool get phoneCamOn => _pub(phone, TrackSource.camera, audio: false)?.muted == false;

  /// The phone's camera as a track of this device (the self-view); null while it shows no picture.
  VideoTrack? get phoneVideo {
    final t = _pub(phone, TrackSource.camera, audio: false);
    final track = t?.track;
    return t != null && !t.muted && track is VideoTrack ? track : null;
  }

  void start() {
    _listener = room.createListener()
      ..on<ParticipantConnectedEvent>((e) => _onParticipant(e.participant))
      ..on<ParticipantDisconnectedEvent>((e) => _onParticipantGone(e.participant))
      ..on<TrackPublishedEvent>((e) => _changed(e.participant))
      ..on<TrackUnpublishedEvent>((e) => _changed(e.participant))
      ..on<TrackSubscribedEvent>((e) {
        _changed(e.participant);
        _applyPlayback();
      })
      ..on<TrackMutedEvent>((e) => _changed(e.participant))
      ..on<TrackUnmutedEvent>((e) => _changed(e.participant))
      ..on<DataReceivedEvent>(_onData)
      ..on<RoomReconnectingEvent>((_) => _mediaReconnecting(true))
      ..on<RoomReconnectedEvent>((_) => _mediaReconnecting(false));
    _events = LiveEvents.instance.listen({LiveEvents.liveCompanionState}, _onServerEvent);
    unawaited(_restore());
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_listener?.dispose());
    _events?.cancel();
    _wait?.stop();
    _pingTimer?.cancel();
    _giveBackTimer?.cancel();
    _expiry?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The page came back (a reload of the room, the sheet reopened): pick up what the server still holds.
  Future<void> _restore() async {
    try {
      final r = await _api.current(ref);
      if (r == null || _disposed) return;
      request = r;
      wanted = r.sources.isEmpty ? wanted : r.sources;
      final waiting = r.pending || r.scanned;
      stage = waiting
          ? CompanionStage.ringing
          : (phoneConnected ? CompanionStage.active : CompanionStage.connecting);
      if (waiting) _waitSince ??= now(); // a reload: the 15 minutes count from here
      if (waiting || r.status == CompanionStatus.approved) _startWait();
      if (stage == CompanionStage.active) _startPings();
      _sync();
    } catch (e) {
      log('[LIVE] companion restore: $e');
    }
  }

  void _changed(Participant p) {
    if (p.identity != phone?.identity) return;
    _sync();
  }

  void _onParticipant(RemoteParticipant p) {
    if (p.identity != companionIdentityFor(_myIdentity ?? '')) return;
    _stopWait();
    final wasLost = stage == CompanionStage.lost;
    stage = CompanionStage.active;
    error = null;
    endReason = null;
    _giveBackTimer?.cancel();
    _startPings();
    _sync();
    _applyPlayback();
    _notify();
    host.companionNotice(wasLost ? t('عاد هاتفك', 'Your phone is back') : t('هاتفك متصل', 'Your phone is connected'));
  }

  /// The phone left the room. Ended by the person: everything comes back. On its own (battery, network, killed): a
  /// drop, `lost` — the handover stays for 20 s while the phone reconnects (the server keeps the row `lost`).
  void _onParticipantGone(RemoteParticipant p) {
    if (p.identity != companionIdentityFor(_myIdentity ?? '')) return;
    _stopPings();
    final wasActive = stage == CompanionStage.active;
    final endedOnPurpose = _endedByPerson;
    _endedByPerson = false;
    if (wasActive && !endedOnPurpose && request != null) {
      _enterLost();
      return;
    }
    _finishRun();
  }

  /// The phone dropped: say so, keep the handover, start the give-back clock.
  void _enterLost() {
    stage = CompanionStage.lost;
    _keeper.lost(now());
    _giveBackTimer?.cancel();
    final left = CompanionTimings.meetingGiveBack - _keeper.lostFor(now());
    _giveBackTimer = Timer((left.isNegative ? Duration.zero : left) + const Duration(milliseconds: 500), _giveBackDue);
    _notify();
    host.companionNotice(
        t('انقطع اتصال هاتفك. نحاول إعادته، ويبقى الميكروفون والكاميرا عليه ٢٠ ثانية.',
            'Your phone lost its connection. We are bringing it back; it keeps the microphone and camera for 20 s.'),
        error: true);
  }

  void _giveBackDue() {
    if (_disposed) return;
    final a = _keeper.tick(now());
    if (a == null) return;
    _apply(a);
    host.companionNotice(t('عاد الميكروفون والكاميرا إلى هذا الجهاز حتى يعود هاتفك.',
        'This device is back on its own microphone and camera until your phone returns.'));
    _notify();
  }

  /// The run is over: everything comes back, the view goes idle.
  void _finishRun({String? reason}) {
    _giveBackTimer?.cancel();
    _stopPings();
    _apply(_keeper.end());
    _clearRun();
    if (reason != null) endReason = reason;
    _notify();
  }

  void _clearRun() {
    _stopWait();
    _expiry?.cancel();
    request = null;
    secret = null;
    code = null;
    codeExpiresAt = null;
    noPhoneToPush = false;
    stage = CompanionStage.idle;
    _notify();
  }

  // ── health: the device-to-device pings (plan §4.4) ──────────────────────────────────────────────────────

  void _startPings() {
    _pingTimer?.cancel();
    _health.reset();
    _heardPong = false;
    _pingTimer = Timer.periodic(CompanionTimings.pingEvery, (_) => _ping());
  }

  void _stopPings() {
    _pingTimer?.cancel();
    _pingTimer = null;
  }

  void _ping() {
    if (_disposed || stage != CompanionStage.active) return;
    final before = linkLevel;
    _sendBytes(companionPingPacket(_health.nextPing()), reliable: false);
    if (linkLevel != before) _notify();
  }

  void _mediaReconnecting(bool v) {
    _health.mediaReconnecting(v);
    _notify();
  }

  void _onData(DataReceivedEvent e) {
    final from = e.participant;
    if (e.topic != kCompanionTopic || from == null || from.identity != phone?.identity) return;
    final m = companionFromPacket(e.data);
    final ping = companionBeatNumber(m, 'ping');
    if (ping != null) {
      _sendBytes(companionPongPacket(ping), reliable: false);
      return;
    }
    final pong = companionBeatNumber(m, 'pong');
    if (pong != null) {
      final before = linkLevel;
      _heardPong = true;
      _health.pong(pong);
      if (linkLevel != before) _notify();
    }
  }

  void _onServerEvent(LiveEvent e) {
    final r = request;
    if (r == null || '${e.data['id']}' != '${r.id}') return;
    final status = CompanionStatus.parse(e.data['status']);
    final sources = CompanionSource.parseAll(e.data['sources']);
    final label = '${e.data['phone_label'] ?? ''}'.trim();
    final choices = e.data['choices'];
    switch (status) {
      case CompanionStatus.scanned:
        request = companionRequestWith(r,
            status: status,
            phoneLabel: label.isEmpty ? null : label,
            choices: choices is List ? [for (final c in choices) '$c'] : null);
        _notify();
      case CompanionStatus.approved || CompanionStatus.active:
        request = companionRequestWith(r, status: status, sources: sources.isEmpty ? null : sources);
        if (stage == CompanionStage.ringing) stage = CompanionStage.connecting;
        _sync();
        _notify();
      case CompanionStatus.lost:
        request = companionRequestWith(r, status: status);
        if (stage == CompanionStage.active && !phoneConnected) {
          _stopPings();
          _enterLost();
        } else {
          _health.serverSaysLost(true);
          _notify();
        }
      case CompanionStatus.declined || CompanionStatus.expired || CompanionStatus.ended:
        _serverEnded(status, '${e.data['reason'] ?? ''}');
      case CompanionStatus.pending || CompanionStatus.none:
        break;
    }
  }

  void _serverEnded(CompanionStatus status, String reason) {
    final wasRinging = stage == CompanionStage.ringing || stage == CompanionStage.connecting;
    final running = stage == CompanionStage.active || stage == CompanionStage.lost;
    final onPurpose = _endedByPerson;
    if (running) {
      // The row ended while the phone was in (or lost): everything comes back now.
      _endedByPerson = false;
      _finishRun(reason: reason.isEmpty ? 'ended' : reason);
      if (!onPurpose && reason != 'web' && reason != 'user') {
        host.companionNotice(
            '${companionEndReasonText(reason)}. ${t('عاد الميكروفون والكاميرا إلى هذا الجهاز.', 'This device is back on its own microphone and camera.')}',
            error: true);
      }
      return;
    }
    if (!wasRinging) return;
    if (companionShouldRenew(before: request?.status, now: status, waited: _waited, closed: onPurpose)) {
      unawaited(_renew());
      return;
    }
    _clearRun();
    if (status == CompanionStatus.declined) {
      host.companionNotice(t('رفضت الطلب من هاتفك.', 'You declined on your phone.'));
    } else if (status == CompanionStatus.expired) {
      endReason = 'expired'; // past the 15 minutes: the ended view with its "New code" button
      _notify();
    } else if (reason.isNotEmpty && reason != 'cancelled') {
      endReason = reason; // a wrong number, a newer request: the sheet says why
      _notify();
    }
  }

  void _apply(CompanionActions actions) {
    if (actions.webMic != null) {
      unawaited(host.setWebMic(actions.webMic!).catchError((Object e) => log('[LIVE] companion mic: $e')));
    }
    if (actions.webCam != null) {
      unawaited(host.setWebCam(actions.webCam!).catchError((Object e) => log('[LIVE] companion cam: $e')));
    }
    if (actions.roomAudioMuted != null) _applyPlayback();
  }

  void _sync() {
    final me = room.localParticipant;
    if (me == null || _disposed) return;
    // A lost phone keeps the handover (its tracks are gone, the person's choice is not): the keeper's clock decides.
    if (stage == CompanionStage.lost) return _notify();
    _apply(_keeper.present(
      phoneHasMic: phoneIsMic,
      phoneHasCam: phoneIsCamera,
      phoneSpeaker: phoneIsSpeaker,
      webMicOn: host.webMicOn,
      webCamOn: host.webCamOn,
    ));
    _notify();
  }

  /// This device plays the room unless the phone is the speaker; it never plays its own phone's mic.
  void _applyPlayback() {
    if (_disposed) return;
    final speakerOnPhone = phoneIsSpeaker;
    final myPhone = phone?.identity;
    for (final p in room.remoteParticipants.values) {
      for (final pub in p.audioTrackPublications) {
        final track = pub.track;
        if (track is! RemoteAudioTrack) continue;
        platform.companionSetPlayback(track.getCid(), track.mediaStreamTrack,
            muted: speakerOnPhone || p.identity == myPhone);
      }
    }
  }

  // ── actions ─────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _call(Future<void> Function() fn) async {
    if (busy) return;
    busy = true;
    error = null;
    _notify();
    try {
      await fn();
    } on ApiException catch (e) {
      error = companionErrorText(e.code) ?? e.message;
      if (e.code == 'match_wrong') {
        _clearRun();
        endReason = 'mismatch';
      }
    } catch (e) {
      error = t('تعذّر ذلك. حاول مرة أخرى.', 'That did not work. Try again.');
      log('[LIVE] companion: $e');
    } finally {
      busy = false;
      _notify();
    }
  }

  void setWanted(Set<CompanionSource> s) {
    wanted = s;
    _notify();
  }

  /// Ring the phone with [wanted]. The person asked: the 15 minutes of quiet renewal start again.
  Future<void> ask() {
    _waitSince = now();
    return _call(_askNow);
  }

  Future<void> _askNow() async {
    final r = await _api.ask(ref, wanted, originLabel: platform.companionOriginLabel());
    if (_disposed) return;
    request = r;
    secret = r.secret;
    code = r.code;
    codeExpiresAt = companionCodeExpiresAt(r, now());
    endReason = null;
    noPhoneToPush = !r.pushed;
    stage = CompanionStage.ringing;
    _startWait();
    _armExpiry();
  }

  Duration get _waited => _waitSince == null ? Duration.zero : now().difference(_waitSince!);

  /// The code ran out while nobody had paired: a new QR and code with no tap, the sheet keeps waiting. A failure
  /// shows the ended view with its "New code" button.
  Future<void> _renew() async {
    if (_renewing || _disposed) return;
    _renewing = true;
    try {
      await _askNow();
      error = null;
    } on ApiException catch (e) {
      _clearRun();
      endReason = 'expired';
      error = companionErrorText(e.code) ?? e.message;
    } catch (e) {
      log('[LIVE] companion renew: $e');
      _clearRun();
      endReason = 'expired';
    } finally {
      _renewing = false;
      _notify();
    }
  }

  /// A check right after the code's end: the server's answer decides; a code still `pending` past its end is dead by
  /// the contract (120 s) and is replaced anyway.
  void _armExpiry() {
    _expiry?.cancel();
    final at = codeExpiresAt;
    if (at == null) return;
    var wait = at.difference(now()) + kCompanionExpiryGrace;
    if (wait.isNegative) wait = Duration.zero;
    _expiry = Timer(wait, () async {
      if (_disposed || stage != CompanionStage.ringing) return;
      final id = request?.id;
      try {
        await _poll();
      } catch (e) {
        log('[LIVE] companion expiry poll: $e');
      }
      final r = request;
      if (r != null && r.id == id && r.pending && stage == CompanionStage.ringing && !_renewing &&
          companionShouldRenew(before: r.status, now: null, waited: _waited)) {
        await _renew();
      }
    });
  }

  /// Tests: one poll round, as the slow poll would run it.
  @visibleForTesting
  Future<void> refresh() => _poll();

  /// The person tapped the number their (guest) phone shows; a wrong one ends the link (409 `match_wrong`).
  Future<void> approve(String match) => _call(() async {
        final r = request;
        if (r == null) return;
        final updated = await _api.approve(r.id, match);
        if (request?.id != r.id) return;
        request = companionRequestWith(r, status: updated.status == CompanionStatus.none ? CompanionStatus.approved : updated.status);
        if (stage == CompanionStage.ringing) stage = CompanionStage.connecting;
      });

  /// The sheet closed on an ended link: the next open starts from the chooser.
  void clearEnded() {
    if (endReason == null) return;
    endReason = null;
    _notify();
  }

  void _startWait() {
    _stopWait();
    final w = EventOrPoll(
      poll: _poll,
      every: const Duration(seconds: 5),
      names: const {LiveEvents.liveCompanionState},
    );
    _wait = w;
    w.start();
  }

  void _stopWait() {
    _wait?.stop();
    _wait = null;
  }

  Future<void> _poll() async {
    final r = await _api.current(ref);
    if (_disposed) return;
    final waiting = stage == CompanionStage.ringing || stage == CompanionStage.connecting;
    if (r == null) {
      // No pending or active row: the server ended it (expired, declined, cancelled) and the event was lost. A code
      // nobody used is replaced quietly.
      if (waiting) {
        if (!_renewing && companionShouldRenew(before: request?.status, now: null, waited: _waited)) {
          await _renew();
          return;
        }
        _clearRun();
        endReason = 'expired';
        _notify();
      }
      return;
    }
    if (waiting && r.isFinal && r.id == request?.id) {
      _serverEnded(r.status, r.reason ?? '');
      return;
    }
    request = r;
    if ((r.active || r.status == CompanionStatus.approved) && stage == CompanionStage.ringing) stage = CompanionStage.connecting;
    _notify();
  }

  /// Cancel while it rings.
  Future<void> cancel() => _call(() async {
        final id = request?.id;
        _clearRun();
        if (id != null) await _api.end(id, reason: 'cancelled');
      });

  /// Stop using the phone; it leaves the room, this device takes everything back.
  Future<void> stop() => _call(() async {
        final id = request?.id;
        if (id == null) return;
        _endedByPerson = true;
        _send({'t': 'bye'});
        await _api.end(id, reason: 'web');
        if (stage != CompanionStage.idle && !phoneConnected) {
          _endedByPerson = false;
          _finishRun(); // a lost phone sends no leave of its own
        }
      });

  /// Change what the running phone provides. The server's rights change first, then the phone is told.
  Future<void> setSources(Set<CompanionSource> s) => _call(() async {
        final r = request;
        wanted = s;
        if (r == null) return;
        final updated = await _api.setSources(r.id, s);
        request = updated;
        _send({
          't': 'sources',
          'sources': [for (final x in updated.sources) x.wire]
        });
        _sync();
      });

  void _send(Map<String, Object?> m) => _sendBytes(companionPacket(m));

  void _sendBytes(List<int> bytes, {bool reliable = true}) {
    final me = room.localParticipant;
    final to = phone?.identity;
    if (me == null || to == null) return;
    unawaited(me
        .publishData(bytes, reliable: reliable, destinationIdentities: [to], topic: kCompanionTopic)
        .catchError((Object e) => log('[LIVE] companion send: $e')));
  }

  /// The bar's mic / camera while the phone provides it: the same taps reach the phone.
  void setPhoneMic(bool on) => _send({'t': 'set', 'mic': on});
  void setPhoneCam(bool on) => _send({'t': 'set', 'cam': on});
  void flipPhoneCamera() => _send({'t': 'set', 'flip': true});

  /// The room is closing on this side: end the phone first.
  Future<void> shutdown() async {
    final id = request?.id;
    _send({'t': 'bye'});
    if (id != null && stage != CompanionStage.idle) {
      await _api.end(id, reason: 'web').timeout(const Duration(seconds: 4), onTimeout: () {});
    }
  }
}
