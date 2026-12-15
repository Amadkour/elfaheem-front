// lib/features/exams/proctor/companion/exam_companion_link.dart
//
// The laptop's side of choice B (plan §3.2, §4.4, §4.5): asks the core for an exam link (C9), follows it to the end
// (C10 on every `live_companion_state` event, a slow poll as the fallback), approves the number a signed-out phone
// shows (C11), and watches the private two-person room with its own viewer pass (subscribe + data, never publish).
// It is the [CompanionFeed] the companion camera and microphone read, and the device check hands it on to the sitting
// in the pass, so the room stays up between the two screens.
//
// Health: a ping on the `companion` data topic every 3 s, answered by the phone with a pong (and the phone's own
// pings answered here, so its page does not count us as gone); the round trip and the missed count feed
// [CompanionHealth]. The "everything works" step needs a round trip under [kPhoneRttLimitMs].
//
// The room's audio is never played here: each audio track the room attaches is muted at once
// (`companionSetPlayback`), the microphone meter reads the track itself.
library;

import 'dart:async';
import 'dart:developer' show log;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/companion/companion_pair_parts.dart' show PairState;
import 'package:flutter_education_app/features/live/companion/companion_platform.dart' as platform;
import 'package:flutter_education_app/features/live/companion/companion_words.dart' show companionErrorText, companionEndReasonText;
import 'package:flutter_education_app/utils/live_events.dart';

/// The "everything works" step: the link's round trip must stay under this (plan §3.2 step 3).
const int kPhoneRttLimitMs = 800;

/// How the device check reads the link: [PairState] for the sheet plus whether the link is good enough to start.
enum PhoneLinkHealth { waiting, good, slow, lost, ended }

/// The health of a live link from plain values (pure, tested).
PhoneLinkHealth phoneLinkHealthOf({required CompanionFeedState state, int? rttMs, CompanionLinkLevel level = CompanionLinkLevel.good}) {
  switch (state) {
    case CompanionFeedState.ended:
      return PhoneLinkHealth.ended;
    case CompanionFeedState.lost:
      return PhoneLinkHealth.lost;
    case CompanionFeedState.waiting:
      return PhoneLinkHealth.waiting;
    case CompanionFeedState.live:
      if (level == CompanionLinkLevel.lost || level == CompanionLinkLevel.reconnecting) return PhoneLinkHealth.lost;
      if (rttMs == null) return PhoneLinkHealth.waiting;
      return rttMs < kPhoneRttLimitMs && level == CompanionLinkLevel.good ? PhoneLinkHealth.good : PhoneLinkHealth.slow;
  }
}

/// The feed state from the server's row and what the room shows (pure, tested). [wantCamera] / [wantMic]: the
/// tracks the link was asked for; live means every one of them arrived.
CompanionFeedState companionFeedStateOf({
  required CompanionStatus? status,
  required bool closed,
  required bool phoneInRoom,
  required bool hasVideo,
  required bool hasAudio,
  required bool wantCamera,
  required bool wantMic,
  required bool wasLive,
}) {
  if (closed || status == CompanionStatus.ended || status == CompanionStatus.expired || status == CompanionStatus.declined) {
    return CompanionFeedState.ended;
  }
  final tracks = phoneInRoom && (!wantCamera || hasVideo) && (!wantMic || hasAudio);
  if (tracks) return CompanionFeedState.live;
  if (status == CompanionStatus.lost || wasLive) return CompanionFeedState.lost;
  return CompanionFeedState.waiting;
}

class ExamCompanionSession extends ChangeNotifier implements CompanionFeed {
  ExamCompanionSession({required this.examId, required Set<CompanionSource> sources, this.attemptId, ExamCompanionApi? api, CompanionApi? core})
      : sources = {...sources.where((s) => s != CompanionSource.speaker)},
        _api = api ?? ExamCompanionApi(),
        _core = core ?? CompanionApi();

  final int examId;
  /// The attempt the link belongs to; the sitting sets it, so "link another phone" asks for this attempt (E4).
  int? attemptId;

  /// What the phone was asked to be (camera and / or microphone).
  final Set<CompanionSource> sources;
  final ExamCompanionApi _api;
  final CompanionApi _core;

  CompanionRequest? request;
  ExamViewer? viewer;

  /// The QR's secret and the 6-digit code of the running link (only the answer to C9 carries them).
  String? secret;
  String? code;

  /// When the running code dies (from `expires_in`); the sheet counts down to it.
  DateTime? codeExpiresAt;
  bool noPhoneToPush = false;
  bool busy = false;
  String? error;

  Room? _room;
  EventsListener<RoomEvent>? _listener;
  EventOrPoll? _wait;
  Timer? _pinger;
  final CompanionHealth health = CompanionHealth();
  final Map<int, DateTime> _pingAt = {};
  int? rttMs;
  bool _closed = false;
  bool _disposed = false;
  bool _wasLive = false;
  bool _connecting = false;

  /// The rotating code (CONTRACT §2): when the person asked (the 15-minute clock), the timer at the code's end, and a
  /// renewal in flight.
  DateTime? _waitSince;
  Timer? _expiry;
  bool _renewing = false;

  /// The clock; tests may replace it.
  DateTime Function() now = DateTime.now;

  bool get wantCamera => sources.contains(CompanionSource.camera);
  bool get wantMic => sources.contains(CompanionSource.microphone);
  int? get linkId => request?.id;
  String? get phoneLabel => request?.phoneLabel;

  String? get _phoneIdentity {
    final me = viewer?.identity ?? request?.primaryIdentity;
    return me == null || me.isEmpty ? null : companionIdentityFor(me);
  }

  RemoteParticipant? get phone {
    final id = _phoneIdentity;
    final room = _room;
    if (id == null || room == null) return null;
    return room.remoteParticipants.values.firstWhereOrNull((p) => p.identity == id);
  }

  RemoteTrackPublication? _pub(bool audio) {
    final p = phone;
    if (p == null) return null;
    final Iterable<RemoteTrackPublication> pubs = audio ? p.audioTrackPublications : p.videoTrackPublications;
    return pubs.firstWhereOrNull((x) => x.source == (audio ? TrackSource.microphone : TrackSource.camera) && x.track != null);
  }

  @override
  CompanionMedia? get video {
    final tr = _pub(false)?.track;
    return tr == null ? null : CompanionMedia(track: tr.mediaStreamTrack, stream: tr.mediaStream, cid: tr.getCid());
  }

  @override
  CompanionMedia? get audio {
    final tr = _pub(true)?.track;
    return tr == null ? null : CompanionMedia(track: tr.mediaStreamTrack, stream: tr.mediaStream, cid: tr.getCid());
  }

  @override
  double get audioLevel => phone?.audioLevel ?? 0;

  @override
  CompanionFeedState get state => companionFeedStateOf(
        status: request?.status,
        closed: _closed,
        phoneInRoom: phone != null,
        hasVideo: video != null,
        hasAudio: audio != null,
        wantCamera: wantCamera,
        wantMic: wantMic,
        wasLive: _wasLive,
      );

  PhoneLinkHealth get linkHealth => phoneLinkHealthOf(state: state, rttMs: rttMs, level: health.level);

  /// What the pairing sheet shows.
  PairState get pairState {
    final r = request;
    final s = state;
    if (s == CompanionFeedState.ended) return PairState.ended;
    if (s == CompanionFeedState.live) return PairState.active;
    if (s == CompanionFeedState.lost) return PairState.lost;
    if (r == null) return PairState.waiting;
    return switch (r.status) {
      CompanionStatus.scanned => PairState.scanned,
      CompanionStatus.approved || CompanionStatus.active => PairState.approved,
      _ => PairState.waiting,
    };
  }

  /// Why the link ended, worded (an unpaired code that ran out after the 15 minutes says so).
  String? get endText => state == CompanionFeedState.ended
      ? companionEndReasonText(request?.status == CompanionStatus.expired ? 'expired' : request?.reason)
      : null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ── the link ───────────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _guard(Future<void> Function() fn) async {
    busy = true;
    error = null;
    _notify();
    try {
      await fn();
    } on ApiException catch (e) {
      error = companionErrorText(e.code) ?? e.message;
    } catch (e) {
      error = t('تعذّر ذلك. حاول مرة أخرى.', 'That did not work. Try again.');
      log('[EXAM] companion: $e');
    } finally {
      busy = false;
      _notify();
    }
  }

  /// C9: a fresh link (a new QR and code), then the viewer room. The person asked: the 15 minutes of quiet renewal
  /// start again.
  Future<void> start() {
    _waitSince = now();
    return _guard(_ask);
  }

  Future<void> _ask() async {
    final l = await _api.ask(examId, sources, originLabel: platform.companionOriginLabel(), attemptId: attemptId);
    if (_disposed) return;
    _closed = false;
    _wasLive = false;
    request = l.request;
    secret = l.request?.secret;
    code = l.request?.code;
    final r = l.request;
    codeExpiresAt = r == null ? null : companionCodeExpiresAt(r, now());
    _armExpiry();
    noPhoneToPush = !(l.request?.pushed ?? false);
    if (l.viewer != null) viewer = l.viewer;
    _startWait();
    await _connect();
  }

  /// The code ran out while nobody had paired: a new QR and code, no tap, the sheet keeps waiting. A failure shows
  /// the ended state with its "New code" button.
  Future<void> _renew() async {
    if (_renewing || _disposed || _closed) return;
    _renewing = true;
    try {
      _stopWait();
      await _disconnect();
      await _ask();
      error = null;
    } on ApiException catch (e) {
      _expired();
      error = companionErrorText(e.code) ?? e.message;
    } catch (e) {
      log('[EXAM] companion renew: $e');
      _expired();
    } finally {
      _renewing = false;
      _onChange();
    }
  }

  void _expired() {
    final r = request;
    if (r != null) request = _withStatus(r, CompanionStatus.expired);
    _expiry?.cancel();
    _stopWait();
  }

  /// A check right after the code's end: the server's answer decides; a code that still reads `pending` past its end
  /// is dead by the contract (120 s) and is replaced anyway.
  void _armExpiry() {
    _expiry?.cancel();
    final at = codeExpiresAt;
    if (at == null) return;
    var wait = at.difference(now()) + kCompanionExpiryGrace;
    if (wait.isNegative) wait = Duration.zero;
    _expiry = Timer(wait, () async {
      if (_disposed || _closed) return;
      final id = linkId;
      try {
        await _poll();
      } catch (e) {
        log('[EXAM] companion expiry poll: $e');
      }
      final r = request;
      if (r != null && r.id == id && r.pending && !_renewing && companionShouldRenew(before: r.status, now: null, waited: _waited)) {
        await _renew();
      }
    });
  }

  Duration get _waited => _waitSince == null ? Duration.zero : now().difference(_waitSince!);

  /// Tests: one C10 round, as the event or the slow poll would run it.
  @visibleForTesting
  Future<void> refresh() => _poll();

  /// "Link another phone": end this link and start a new one.
  Future<void> rePair() async {
    final id = linkId;
    await _disconnect();
    if (id != null) {
      try {
        await _core.end(id, reason: 'web');
      } catch (_) {}
    }
    request = null;
    secret = null;
    code = null;
    rttMs = null;
    health.reset();
    await start();
  }

  /// C11: the person tapped the number their phone shows.
  /// A wrong number ends the link (409 `match_wrong`, `ended(mismatch)`): the sheet says so and offers a new code, it
  /// never renews by itself.
  Future<void> approve(String match) => _guard(() async {
        final id = linkId;
        if (id == null) return;
        try {
          request = await _core.approve(id, match);
        } on ApiException catch (e) {
          final r = request;
          if (e.code != 'match_wrong' || r == null) rethrow;
          request = _withStatus(r, CompanionStatus.ended, reason: 'mismatch');
          _expiry?.cancel();
          _stopWait();
          _onChange();
        }
      });

  /// The person stops using the phone (or the check is left): ends the link on the server.
  Future<void> end() async {
    final id = linkId;
    _closed = true;
    _expiry?.cancel();
    _stopWait();
    await _disconnect();
    _notify();
    if (id != null) {
      try {
        await _core.end(id, reason: 'web');
      } catch (_) {}
    }
  }

  void _startWait() {
    _stopWait();
    final w = EventOrPoll(poll: _poll, every: const Duration(seconds: 3), fallbackEvery: const Duration(seconds: 12), names: const {LiveEvents.liveCompanionState});
    _wait = w;
    w.start();
  }

  void _stopWait() {
    _wait?.stop();
    _wait = null;
  }

  /// C10: the server's truth (the event only says that something changed).
  Future<void> _poll() async {
    if (_disposed || _closed) return;
    final l = await _api.current(examId);
    if (_disposed || _closed) return;
    final r = l.request;
    // The code ran out while nobody had paired: a fresh one, quietly (the sheet never shows "ended" for a timeout).
    if (!_renewing && (r == null || r.id == request?.id) &&
        companionShouldRenew(before: request?.status, now: r?.status, waited: _waited, closed: _closed, wasLive: _wasLive)) {
      await _renew();
      return;
    }
    if (r == null) {
      // no open row: it ended (expired, replaced, the attempt ended) and the event was lost
      if (request != null) request = _withStatus(request!, CompanionStatus.ended);
      _stopWait();
    } else {
      request = _keepSecrets(r);
      if (r.isFinal) _stopWait();
    }
    if (l.viewer != null) viewer = l.viewer;
    if (state != CompanionFeedState.ended && (r?.live ?? false) && _room == null) await _connect();
    _onChange();
  }

  CompanionRequest _keepSecrets(CompanionRequest r) => CompanionRequest(
        id: r.id,
        status: r.status,
        kind: r.kind,
        refId: r.refId,
        sources: r.sources.isEmpty ? sources : r.sources,
        title: r.title,
        originLabel: r.originLabel,
        expiresIn: r.expiresIn,
        reason: r.reason,
        primaryIdentity: r.primaryIdentity ?? request?.primaryIdentity,
        secret: secret,
        pushed: r.pushed,
        context: r.context,
        mode: r.mode,
        phoneLabel: r.phoneLabel ?? request?.phoneLabel,
        joinMethod: r.joinMethod,
        choices: r.choices.isEmpty ? (request?.choices ?? const []) : r.choices,
        drops: r.drops,
        code: code,
      );

  static CompanionRequest _withStatus(CompanionRequest r, CompanionStatus s, {String? reason}) => CompanionRequest(
        id: r.id,
        status: s,
        kind: r.kind,
        refId: r.refId,
        sources: r.sources,
        reason: reason ?? r.reason,
        primaryIdentity: r.primaryIdentity,
        context: r.context,
        mode: r.mode,
        phoneLabel: r.phoneLabel,
      );

  // ── the viewer room ────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _connect() async {
    final v = viewer;
    if (v == null || v.token.isEmpty || _room != null || _connecting || _disposed) return;
    _connecting = true;
    final room = Room(roomOptions: const RoomOptions(adaptiveStream: false, dynacast: false));
    _listener = room.createListener()
      ..on<ParticipantConnectedEvent>((e) {
        // the phone came in: measure the round trip now, not 3 s later (the start waits on it)
        if (e.participant.identity == _phoneIdentity && _pinger != null) _ping();
        _onChange();
      })
      ..on<ParticipantDisconnectedEvent>((_) => _onChange())
      ..on<TrackSubscribedEvent>((e) {
        final tr = e.track;
        if (tr is RemoteAudioTrack) platform.companionSetPlayback(tr.getCid(), tr.mediaStreamTrack, muted: true);
        _onChange();
      })
      ..on<TrackUnsubscribedEvent>((_) => _onChange())
      ..on<TrackMutedEvent>((_) => _onChange())
      ..on<TrackUnmutedEvent>((_) => _onChange())
      ..on<RoomReconnectingEvent>((_) {
        health.mediaReconnecting(true);
        _onChange();
      })
      ..on<RoomReconnectedEvent>((_) {
        health.mediaReconnecting(false);
        _onChange();
      })
      ..on<RoomDisconnectedEvent>((_) {
        if (_room == room) {
          _room = null;
          unawaited(_listener?.dispose());
          _listener = null;
          _stopPings();
        }
        _onChange();
      })
      ..on<DataReceivedEvent>(_onData);
    _room = room;
    try {
      await room.connect(v.url, v.token, connectOptions: const ConnectOptions(autoSubscribe: true));
      if (_disposed || _closed) {
        await room.disconnect();
        return;
      }
      _startPings();
    } catch (e) {
      log('[EXAM] companion viewer connect: $e');
      if (_room == room) _room = null;
      error = t('تعذّر فتح الاتصال بهاتفك. حاول مرة أخرى.', 'Could not open the connection to your phone. Try again.');
    } finally {
      _connecting = false;
      _onChange();
    }
  }

  Future<void> _disconnect() async {
    _stopPings();
    final room = _room;
    _room = null;
    final l = _listener;
    _listener = null;
    await l?.dispose();
    if (room != null) {
      try {
        await room.disconnect();
      } catch (_) {}
    }
  }

  void _onChange() {
    final s = state;
    if (s == CompanionFeedState.live) _wasLive = true;
    if (s == CompanionFeedState.ended) {
      _stopWait();
      _stopPings();
    }
    _notify();
  }

  // ── health ─────────────────────────────────────────────────────────────────────────────────────────────────────

  void _startPings() {
    _stopPings();
    health.reset();
    _pinger = Timer.periodic(CompanionTimings.pingEvery, (_) => _ping());
    _ping(); // a phone already in the room gets its first ping at once
  }

  void _stopPings() {
    _pinger?.cancel();
    _pinger = null;
    _pingAt.clear();
  }

  void _ping() {
    final room = _room;
    final me = room?.localParticipant;
    final to = phone?.identity;
    if (me == null || to == null) return;
    final n = health.nextPing();
    _pingAt[n] = DateTime.now();
    _pingAt.removeWhere((k, _) => k < n - 10);
    unawaited(me
        .publishData(companionPingPacket(n), reliable: true, destinationIdentities: [to], topic: kCompanionTopic)
        .catchError((Object e) => log('[EXAM] companion ping: $e')));
    _notify();
  }

  void _onData(DataReceivedEvent e) {
    if (e.topic != kCompanionTopic || e.participant?.identity != _phoneIdentity) return;
    final m = companionFromPacket(e.data);
    // The phone pings too (both ways, plan §4.4): answer it, or the phone counts us as gone after 4 pings.
    final ping = companionBeatNumber(m, 'ping');
    if (ping != null) {
      final me = _room?.localParticipant;
      final to = e.participant?.identity;
      if (me != null && to != null) {
        unawaited(me
            .publishData(companionPongPacket(ping), reliable: true, destinationIdentities: [to], topic: kCompanionTopic)
            .catchError((Object err) => log('[EXAM] companion pong: $err')));
      }
      return;
    }
    if (m?['t'] == 'bye') {
      unawaited(_poll()); // the phone left: the server's row says how
      return;
    }
    final n = companionBeatNumber(m, 'pong');
    if (n == null) return;
    final at = _pingAt.remove(n);
    if (at != null) rttMs = DateTime.now().difference(at).inMilliseconds;
    health.pong(n);
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _expiry?.cancel();
    _stopWait();
    unawaited(_disconnect());
    super.dispose();
  }
}
