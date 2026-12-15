// lib/features/live/companion/companion_screen.dart — the phone while it lends its camera / mic / speaker (D-520, v2).
//
// The phone is a participant of the same room, `companion:<person>`, publishing only what was granted, never subscribing
// to video and subscribing to the room's audio only when it is the speaker (and never to the person's own microphone).
// It obeys the person's device through the data topic `companion`.
//
// v2 (plan §4.4): the page NEVER closes on a network drop. A drop that is not a Leave, a removal or a room end resumes
// with backoff 1, 2, 4, 8, 15, 15 … s until the server answers 410 (then the page ends with the server's reason);
// pings both ways every 3 s, a `beat` every 15 s, a wake lock while connected or reconnecting, the dim screen after
// 20 s, and the always-visible capture chip (§3.6). The person's other device leaving is not an end either: the
// server waits its 60 s grace and says so through the beat.
//
//   CompanionPhoneBackend    the server side of one link: signed in (rejoin / end) or a guest (public resume / leave)
//   CompanionPhoneFlow       the pure state machine (no Room, no timers of its own): test/org/companion_phone_flow_test
//   CompanionPage            the page: the Room, the timers, the lifecycle
library;

import 'dart:async';
import 'dart:developer' show log;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:livekit_client/livekit_client.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/guest_link_visit.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';
import 'package:flutter_education_app/features/live/live_config.dart';
import 'package:flutter_education_app/features/live/live_media_plan.dart' show micCaptureFor;
import 'package:flutter_education_app/features/live/live_room.dart' show LiveRoomKind;
import 'package:flutter_education_app/features/live/room/widgets/live_call_service.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_video_view.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/companion/companion_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_phone_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';

// ── the server side of one link ───────────────────────────────────────────────────────────────────────────────

abstract class CompanionPhoneBackend {
  /// A fresh LiveKit token after a drop. Throws [ApiException]: 410 = the link ended (see [companionEndFromError]).
  Future<CompanionResume> resume();

  /// The 15 s heartbeat; null when this link has nothing to beat with (an older server gave no resume token).
  Future<CompanionBeat?> beat();

  /// The person stopped on purpose.
  Future<void> leave();

  /// The link is over (any reason): drop whatever was kept for a reload.
  void forget();
}

/// A phone signed in to the same account: `rejoin` after a drop, `end` on Leave; the beat uses the resume token.
class AccountPhoneBackend implements CompanionPhoneBackend {
  AccountPhoneBackend({required this.api, required this.id, String? resumeToken}) : _token = resumeToken;
  final CompanionApi api;
  final int id;
  String? _token;

  @override
  Future<CompanionResume> resume() async {
    final j = await api.rejoin(id);
    if (j.resumeToken != null) _token = j.resumeToken;
    return CompanionResume(token: j.token, url: j.url, identity: j.identity, resumeToken: _token ?? '', sources: j.request.sources);
  }

  @override
  Future<CompanionBeat?> beat() async {
    final tok = _token;
    return tok == null ? null : api.beat(id, tok);
  }

  @override
  Future<void> leave() => api.end(id, reason: 'phone');

  @override
  void forget() {}
}

/// A signed-out phone: only the public routes (`auth: false`). The resume token rotates on every resume; [onToken]
/// keeps the latest one for a tab reload, [onEnd] forgets it.
class GuestPhoneBackend implements CompanionPhoneBackend {
  GuestPhoneBackend({required this.api, required this.id, required String resumeToken, required this.deviceId, this.onToken, this.onEnd})
      : _token = resumeToken;
  final CompanionApi api;
  final int id;
  final String deviceId;
  final void Function(String token)? onToken;
  final VoidCallback? onEnd;
  String _token;

  String get token => _token;

  @override
  Future<CompanionResume> resume() async {
    final r = await api.resume(id, _token, deviceId);
    if (r.resumeToken.isNotEmpty) {
      _token = r.resumeToken;
      onToken?.call(_token);
    }
    return r;
  }

  @override
  Future<CompanionBeat?> beat() => api.beat(id, _token);

  @override
  Future<void> leave() async {
    onEnd?.call();
    await api.leave(id, _token);
  }

  @override
  void forget() => onEnd?.call();
}

/// The reason a companion route's error ENDS the link (410 `companion_ended`, a refused token, a switched-off
/// feature); null for an error worth retrying (no network, 5xx, 429).
String? companionEndFromError(ApiException e) {
  final s = e.statusCode;
  if (s == 0 || s == 408 || s == 429 || s >= 500) return null;
  final body = e.body;
  final detail = body is Map ? (body['detail'] is Map ? body['detail'] as Map : body) : const {};
  if (s == 410 || e.code == 'companion_ended') {
    final reason = '${detail['reason'] ?? ''}';
    if (reason.isNotEmpty && reason != 'null') return reason;
    final status = '${detail['status'] ?? ''}';
    return const {'expired', 'declined'}.contains(status) ? status : 'ended';
  }
  return e.code ?? 'ended';
}

/// How a room connection stopped, as far as the phone can tell.
enum CompanionDrop { network, removed, roomEnded, replaced }

CompanionDrop companionDropFor(DisconnectReason? r) => switch (r) {
      DisconnectReason.participantRemoved => CompanionDrop.removed,
      DisconnectReason.roomDeleted => CompanionDrop.roomEnded,
      DisconnectReason.duplicateIdentity => CompanionDrop.replaced,
      _ => CompanionDrop.network,
    };

// ── the state machine ─────────────────────────────────────────────────────────────────────────────────────────

/// The phone's link, without a Room or a timer: the page feeds it the room's events, its ticks and the packets, and
/// it decides when to resume, what the person sees and when (only) the link is over.
class CompanionPhoneFlow extends ChangeNotifier {
  CompanionPhoneFlow({
    required this.backend,
    required this.reconnect,
    this.isExam = false,
    this.sources = const {},
    Future<void> Function(Duration)? wait,
  }) : _wait = wait ?? Future<void>.delayed;

  final CompanionPhoneBackend backend;

  /// Opens the room again with the resume answer (the page builds a fresh Room).
  final Future<void> Function(CompanionResume r) reconnect;
  final bool isExam;
  final Future<void> Function(Duration) _wait;

  final CompanionHealth health = CompanionHealth();
  final CompanionBackoff backoff = CompanionBackoff();

  CompanionPhoneState state = CompanionPhoneState.connecting;
  Set<CompanionSource> sources;

  /// The person's other device has left the room (it may be reloading).
  bool primaryAway = false;

  bool _ended = false;
  String? _endReason;
  bool _peerSpeaks = false;
  bool _resuming = false;
  bool _disposed = false;
  Completer<void>? _kick;

  bool get ended => _ended;
  String? get endReason => _endReason;
  bool get resuming => _resuming;

  /// The other device answers pings (a v2 page): only then do missed pings mean anything.
  bool get peerSpeaks => _peerSpeaks;

  CompanionLinkLevel get link {
    if (state != CompanionPhoneState.connected) return CompanionLinkLevel.reconnecting;
    if (!_peerSpeaks) return CompanionLinkLevel.good;
    return health.level;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void connected() {
    if (_ended) return;
    health.reset();
    backoff.reset();
    state = CompanionPhoneState.connected;
    _changed();
  }

  void mediaReconnecting() {
    if (_ended) return;
    health.mediaReconnecting(true);
    state = CompanionPhoneState.reconnecting;
    _changed();
  }

  void mediaReconnected() {
    if (_ended) return;
    health.mediaReconnecting(false);
    state = CompanionPhoneState.connected;
    _changed();
  }

  /// The room connection is gone. Only a removal, a room end (meetings; an exam room's end is the server's word) or
  /// another phone taking the identity ends the link; everything else resumes.
  void disconnected(CompanionDrop drop) {
    if (_ended) return;
    switch (drop) {
      case CompanionDrop.removed:
        end('removed');
      case CompanionDrop.replaced:
        end('replaced');
      case CompanionDrop.roomEnded when !isExam:
        end('room_ended');
      default:
        unawaited(resumeLoop());
    }
  }

  /// The phone is back in front (or the network came back): a resume that waits skips its wait.
  void wake() {
    final k = _kick;
    if (k != null && !k.isCompleted) k.complete();
  }

  Future<void> _sleep(Duration d) {
    final k = _kick = Completer<void>();
    return Future.any([_wait(d), k.future]);
  }

  Future<void> resumeLoop() async {
    if (_resuming || _ended || _disposed) return;
    _resuming = true;
    state = CompanionPhoneState.reconnecting;
    _changed();
    try {
      while (!_ended && !_disposed) {
        await _sleep(backoff.next());
        if (_ended || _disposed) return;
        try {
          final r = await backend.resume();
          if (_ended || _disposed) return;
          if (r.sources.isNotEmpty) sources = r.sources;
          await reconnect(r);
          if (_ended || _disposed) return;
          _resuming = false;
          connected();
          return;
        } on ApiException catch (e) {
          final reason = companionEndFromError(e);
          if (reason != null) {
            end(reason);
            return;
          }
        } catch (e) {
          log('[LIVE] companion resume: $e'); // the room did not open: try again
        }
      }
    } finally {
      _resuming = false;
    }
  }

  /// One heartbeat. The answer may change the rights (the person changed them) or end the link.
  Future<void> beat() async {
    if (_ended) return;
    try {
      final b = await backend.beat();
      if (b == null || _ended) return;
      if (b.status == CompanionStatus.ended || b.status == CompanionStatus.expired || b.status == CompanionStatus.declined) {
        end(b.status.name == 'ended' ? null : b.status.name);
        return;
      }
      if (b.sources.isNotEmpty && !const SetEquality<CompanionSource>().equals(b.sources, sources)) {
        sources = b.sources;
        _changed();
      }
    } on ApiException catch (e) {
      final reason = companionEndFromError(e);
      if (reason != null) end(reason);
    } catch (e) {
      log('[LIVE] companion beat: $e');
    }
  }

  /// The next ping's number while connected; null when there is no room to send it on.
  int? nextPing() {
    if (_ended || state != CompanionPhoneState.connected) return null;
    final n = health.nextPing();
    _changed();
    return n;
  }

  /// A packet of the topic from the person's device. Returns the counter to answer with a pong, else null.
  int? packet(Map<String, dynamic>? m) {
    if (_ended || m == null) return null;
    final ping = companionBeatNumber(m, 'ping');
    if (ping != null) {
      _peerSpeaks = true;
      return ping;
    }
    final pong = companionBeatNumber(m, 'pong');
    if (pong != null) {
      _peerSpeaks = true;
      health.pong(pong);
      _changed();
      return null;
    }
    if (m['t'] == 'bye') end('web');
    return null;
  }

  void setPrimaryAway(bool away) {
    if (primaryAway == away) return;
    primaryAway = away;
    _changed();
  }

  /// Leave on purpose: the end comes first, so nothing resumes while the server call runs.
  Future<void> leave() async {
    if (_ended) return;
    end('phone');
    try {
      await backend.leave().timeout(const Duration(seconds: 4));
    } catch (e) {
      log('[LIVE] companion leave: $e');
    }
  }

  void end(String? reason) {
    if (_ended) return;
    _ended = true;
    _endReason = reason;
    wake();
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    wake();
    super.dispose();
  }
}

// ── the page ──────────────────────────────────────────────────────────────────────────────────────────────────

class CompanionPage extends StatefulWidget {
  const CompanionPage({
    super.key,
    required this.join,
    this.backend,
    this.context,
    this.guest = false,
    this.closeOnEnd = true,
    this.captureFacts,
  });

  final CompanionJoin join;

  /// Null: the signed-in phone ([AccountPhoneBackend]).
  final CompanionPhoneBackend? backend;

  /// `live` | `exam`; null reads the request's.
  final String? context;

  /// A signed-out phone: holds [GuestLinkVisit] so no stray 401 sends it to the login page.
  final bool guest;

  /// True (the app): the end shows a notice and closes the page (D-810). False (a browser tab opened from a QR): the
  /// end stays on screen with its reason.
  final bool closeOnEnd;

  /// Exam only: what the sitting keeps (from the join's `capture_note`, else unknown).
  final CaptureFacts? captureFacts;

  @override
  State<CompanionPage> createState() => _CompanionPageState();
}

class _CompanionPageState extends State<CompanionPage> {
  final CompanionApi _api = CompanionApi();
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  late final CompanionPhoneFlow _flow;
  bool _speakerOn = true;
  bool _frontCamera = true;
  bool _closed = false;
  bool _endShown = false;
  Timer? _ticker;
  int _ticks = 0;
  late final CompanionDim _dim = CompanionDim(DateTime.now());
  bool _dimmed = false;
  AppLifecycleListener? _lifecycle;
  bool _pausedForBackground = false;
  bool _recording = false;

  bool get _isExam => (widget.context ?? widget.join.request.context) == 'exam';
  String get _primary => companionPrimaryOf(widget.join.identity) ?? '';
  Set<CompanionSource> get _sources => _flow.sources;
  bool get _hasCam => _sources.contains(CompanionSource.camera);
  bool get _hasMic => _sources.contains(CompanionSource.microphone);
  bool get _hasSpeaker => _sources.contains(CompanionSource.speaker);
  LocalParticipant? get _me => _room?.localParticipant;

  CaptureFacts get _facts {
    final f = widget.captureFacts;
    if (f != null) return f;
    final n = widget.join.captureNote;
    if (n == null) return CaptureFacts.unknown;
    return CaptureFacts.fromJson({'video_stored': n.videoStored, 'audio_stored': n.audioStored, 'photos': n.photos, 'camera_source': 'companion'});
  }

  @override
  void initState() {
    super.initState();
    if (widget.guest) GuestLinkVisit.enter(this);
    _flow = CompanionPhoneFlow(
      backend: widget.backend ?? AccountPhoneBackend(api: _api, id: widget.join.request.id, resumeToken: widget.join.resumeToken),
      reconnect: (r) => _open(r.url, r.token),
      isExam: _isExam,
      sources: widget.join.request.sources,
    )..addListener(_onFlow);
    _applied = {...widget.join.request.sources};
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    unawaited(_wakeLock(true));
    unawaited(_first());
  }

  @override
  void dispose() {
    _closed = true;
    _ticker?.cancel();
    _lifecycle?.dispose();
    _flow
      ..removeListener(_onFlow)
      ..dispose();
    unawaited(_wakeLock(false));
    unawaited(_listener?.dispose());
    unawaited(LiveCallService.stop());
    unawaited(_room?.disconnect());
    if (widget.guest) GuestLinkVisit.leave(this);
    super.dispose();
  }

  Future<void> _wakeLock(bool on) async {
    try {
      await (on ? WakelockPlus.enable() : WakelockPlus.disable());
    } catch (e) {
      log('[LIVE] companion wake lock: $e');
    }
  }

  Future<void> _first() async {
    try {
      await _open(widget.join.url, widget.join.token);
      if (_closed) return;
      _flow.connected();
    } catch (e) {
      log('[LIVE] companion connect: $e');
      if (_closed) return;
      // the first connection failed: a network blip is resumed like any drop; a link with no way back ends here
      if (widget.join.resumeToken == null && widget.backend == null) {
        _flow.end('join_failed');
      } else {
        unawaited(_flow.resumeLoop());
      }
    }
  }

  RoomOptions get _options => RoomOptions(
        adaptiveStream: false,
        dynacast: !_isExam,
        defaultCameraCaptureOptions: CameraCaptureOptions(
          params: _isExam
              ? const VideoParameters(dimensions: VideoDimensions(640, 480), encoding: VideoEncoding(maxFramerate: 15, maxBitrate: 350000))
              : VideoParametersPresets.h720_169,
        ),
        defaultVideoPublishOptions: _isExam
            ? const VideoPublishOptions(simulcast: false, videoEncoding: VideoEncoding(maxFramerate: 15, maxBitrate: 350000))
            : const VideoPublishOptions(),
        defaultAudioCaptureOptions: micCaptureFor(LiveConfig.lastKnown),
      );

  /// A fresh Room for every connection (the first one and each resume): an old Room's state never leaks in.
  Future<void> _open(String url, String token) async {
    final old = _room;
    final oldListener = _listener;
    _room = null;
    _listener = null;
    if (oldListener != null) await oldListener.dispose();
    if (old != null) {
      try {
        await old.disconnect();
      } catch (_) {}
    }
    final room = Room(roomOptions: _options);
    _room = room;
    _listener = room.createListener()
      ..on<RoomDisconnectedEvent>((e) {
        if (identical(_room, room) && !_closed) _flow.disconnected(companionDropFor(e.reason));
      })
      ..on<ParticipantDisconnectedEvent>((e) {
        if (e.participant.identity == _primary) _flow.setPrimaryAway(true);
      })
      ..on<ParticipantConnectedEvent>((e) {
        if (e.participant.identity == _primary) _flow.setPrimaryAway(false);
      })
      ..on<RoomReconnectingEvent>((_) => _flow.mediaReconnecting())
      ..on<RoomReconnectedEvent>((_) {
        _flow.mediaReconnected();
        _syncAudioSubscriptions();
      })
      ..on<RoomRecordingStatusChanged>((e) => _set(() => _recording = e.activeRecording))
      ..on<TrackPublishedEvent>((_) => _syncAudioSubscriptions())
      ..on<LocalTrackPublishedEvent>((_) => _maybeSetState())
      ..on<LocalTrackUnpublishedEvent>((_) => _maybeSetState())
      ..on<DataReceivedEvent>(_onData)
      ..on<ParticipantPermissionsUpdatedEvent>((e) {
        if (e.participant is LocalParticipant) _maybeSetState();
      });
    await room.connect(url, token, connectOptions: const ConnectOptions(autoSubscribe: false));
    if (_closed || !identical(_room, room)) return;
    _recording = room.isRecording;
    _flow.setPrimaryAway(room.remoteParticipants.values.none((p) => p.identity == _primary));
    // The grants are decided on the server: each source starts only if it was granted.
    await _publishMissing();
    _syncAudioSubscriptions();
    if (_hasMic) unawaited(LiveCallService.start());
    unawaited(_wakeLock(true));
  }

  Future<void> _publishMissing() async {
    final me = _me;
    if (me == null) return;
    if (_hasCam && !me.isCameraEnabled() && !_pausedForBackground) {
      await _guarded(() => me.setCameraEnabled(true));
    }
    if (_hasMic && !me.isMicrophoneEnabled()) {
      await _guarded(() => me.setMicrophoneEnabled(true));
    }
  }

  Future<void> _guarded(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      log('[LIVE] companion: $e');
    }
  }

  // ── the flow's word ─────────────────────────────────────────────────────────────────────────────────────

  /// The sources the Room was last brought in line with (the flow's may change on a resume or a beat).
  Set<CompanionSource> _applied = const {};

  void _onFlow() {
    if (_closed) return;
    if (_flow.ended) return _onEnded();
    if (!const SetEquality<CompanionSource>().equals(_applied, _flow.sources)) {
      final before = _applied;
      _applied = {..._flow.sources};
      if (before.isNotEmpty) unawaited(_applySources(before));
    }
    if (_flow.state == CompanionPhoneState.reconnecting) unawaited(_wakeLock(true));
    _maybeSetState();
  }

  void _onEnded() {
    if (_endShown) return;
    _endShown = true;
    _ticker?.cancel();
    unawaited(_wakeLock(false));
    unawaited(LiveCallService.stop());
    final room = _room;
    _room = null;
    unawaited(_listener?.dispose());
    _listener = null;
    unawaited(room?.disconnect());
    _flow.backend.forget();
    final reason = _flow.endReason;
    if (widget.closeOnEnd) {
      if (reason != 'phone') showAppNotice(companionPhoneEndText(reason), error: _isError(reason));
      _closed = true;
      if (mounted) closeCompanionRoute(context);
    } else {
      _maybeSetState();
    }
  }

  static bool _isError(String? reason) => !const {'phone', 'web', 'user', 'cancelled', 'attempt_ended', 'room_ended'}.contains(reason);

  // ── the ticks: pings every 3 s, the beat every 15 s, the dim screen ─────────────────────────────────────

  void _tick() {
    if (_closed || _flow.ended) return;
    _ticks++;
    if (_ticks % CompanionTimings.pingEvery.inSeconds == 0) {
      final n = _flow.nextPing();
      if (n != null) _sendRaw(companionPingPacket(n));
    }
    if (_ticks % CompanionTimings.beatEvery.inSeconds == 0) unawaited(_flow.beat());
    final dim = _flow.state == CompanionPhoneState.connected && _dim.dimmed(DateTime.now());
    if (dim != _dimmed) _set(() => _dimmed = dim);
  }

  void _wakeScreen() {
    _dim.touch(DateTime.now());
    if (_dimmed) _set(() => _dimmed = false);
  }

  // ── what the person's other device says ─────────────────────────────────────────────────────────────────

  void _onData(DataReceivedEvent e) {
    if (e.topic != kCompanionTopic || e.participant?.identity != _primary) return;
    final m = companionFromPacket(e.data);
    if (m == null) return;
    final pong = _flow.packet(m);
    if (pong != null) {
      _sendRaw(companionPongPacket(pong));
      return;
    }
    switch (m['t']) {
      case 'set':
        if (m['mic'] is bool && _hasMic) unawaited(_setMic(m['mic'] as bool));
        if (m['cam'] is bool && _hasCam) unawaited(_setCam(m['cam'] as bool));
        if (m['flip'] == true && _hasCam) unawaited(_flip());
      case 'sources':
        final next = CompanionSource.parseAll(m['sources']);
        if (next.isNotEmpty) {
          final before = {..._flow.sources};
          _flow.sources = next;
          _applied = {...next};
          unawaited(_applySources(before));
        }
    }
  }

  Future<void> _applySources(Set<CompanionSource> before) async {
    final me = _me;
    if (me == null) return;
    for (final s in before.difference(_sources)) {
      if (s == CompanionSource.speaker) continue;
      final source = s == CompanionSource.camera ? TrackSource.camera : TrackSource.microphone;
      final pubs = [...me.trackPublications.values.where((p) => p.source == source)];
      for (final p in pubs) {
        await _guarded(() => me.removePublishedTrack(p.sid));
      }
    }
    await _publishMissing();
    _syncAudioSubscriptions();
    if (_hasMic) unawaited(LiveCallService.start());
    _maybeSetState();
  }

  /// Speaker on: hear the room's audio (only audio, and never the person's own voice). Speaker off: nothing.
  void _syncAudioSubscriptions() {
    final room = _room;
    if (_closed || room == null) return;
    for (final p in room.remoteParticipants.values) {
      if (p.identity == _primary || isCompanionIdentity(p.identity)) {
        for (final pub in p.audioTrackPublications) {
          if (pub.subscribed) unawaited(_guarded(() => pub.unsubscribe()));
        }
        continue;
      }
      for (final pub in p.audioTrackPublications) {
        if (_hasSpeaker && !pub.subscribed) {
          unawaited(_guarded(() => pub.subscribe()));
        } else if (!_hasSpeaker && pub.subscribed) {
          unawaited(_guarded(() => pub.unsubscribe()));
        }
      }
    }
  }

  // ── the phone's own buttons ─────────────────────────────────────────────────────────────────────────────

  bool get _micOn => _me?.isMicrophoneEnabled() ?? false;
  bool get _camOn => _me?.isCameraEnabled() ?? false;

  Future<void> _setMic(bool on) async {
    final me = _me;
    if (me == null) return;
    await _guarded(() => me.setMicrophoneEnabled(on));
    _maybeSetState();
  }

  Future<void> _setCam(bool on) async {
    final me = _me;
    if (me == null) return;
    await _guarded(() => me.setCameraEnabled(on));
    _maybeSetState();
  }

  Future<void> _flip() async {
    final track = _me?.videoTrackPublications.firstWhereOrNull((p) => p.source == TrackSource.camera)?.track;
    if (track is! LocalVideoTrack) return;
    _frontCamera = !_frontCamera;
    await _guarded(() => track.setCameraPosition(_frontCamera ? CameraPosition.front : CameraPosition.back));
    _maybeSetState();
  }

  void _toggleSpeaker() {
    if (!_hasSpeaker) return;
    setState(() => _speakerOn = !_speakerOn);
    unawaited(_guarded(() => AudioManager.instance.setSpeakerOutputPreferred(_speakerOn)));
  }

  /// Back in front: the wake lock again, and a resume that waits goes at once. In the background a native phone may
  /// keep its microphone (Android's foreground service, iOS audio) but not its camera: the camera pauses and comes back.
  void _onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _wakeScreen();
      unawaited(_wakeLock(true));
      _flow.wake();
    }
    if (kIsWeb || !_hasCam) return;
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
      if (_camOn) {
        _pausedForBackground = true;
        unawaited(_setCam(false));
      }
    } else if (state == AppLifecycleState.resumed && _pausedForBackground) {
      _pausedForBackground = false;
      unawaited(_setCam(true));
    }
  }

  void _sendRaw(List<int> data) {
    final me = _me;
    if (me == null || _primary.isEmpty) return;
    unawaited(me
        .publishData(data, reliable: true, destinationIdentities: [_primary], topic: kCompanionTopic)
        .catchError((Object e) => log('[LIVE] companion send: $e')));
  }

  /// Leave (the button or the back gesture): tells the other device, then the server, then the end.
  Future<void> _confirmLeave() async {
    if (_flow.ended) {
      if (mounted) closeCompanionRoute(context); // already over: back just closes the page
      return;
    }
    _sendRaw(companionPacket({'t': 'bye'}));
    await _flow.leave();
  }

  void _set(VoidCallback fn) {
    if (mounted && !_closed) setState(fn);
  }

  void _maybeSetState() {
    if (mounted && !_closed) setState(() {});
  }

  String? get _notice {
    if (_pausedForBackground) return t('الكاميرا متوقفة لأن التطبيق في الخلفية.', 'Camera paused: the app is in the background.');
    if (_flow.state == CompanionPhoneState.reconnecting) return CompanionPhoneWords.keepOpen;
    if (_flow.primaryAway) return CompanionPhoneWords.otherAway;
    if (_flow.peerSpeaks && _flow.link == CompanionLinkLevel.lost) return CompanionPhoneWords.otherQuiet;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_flow.ended) {
      final reason = _flow.endReason;
      return Scaffold(body: CompanionPhoneEndedView(text: companionPhoneEndText(reason), error: _isError(reason)));
    }
    final me = _me;
    VideoTrack? cam;
    if (me != null && _camOn) {
      final pub = me.videoTrackPublications.firstWhereOrNull((p) => p.source == TrackSource.camera);
      if (pub?.track case final VideoTrack v) cam = v;
    }
    final meeting = widget.join.request.ref.kind == LiveRoomKind.meeting;
    final line = companionCaptureLine(isExam: _isExam, facts: _facts, recording: _recording, meeting: meeting);
    final connected = _flow.state == CompanionPhoneState.connected;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave());
      },
      child: Scaffold(
        body: CompanionPhoneFrame(
          dimmed: _dimmed,
          healthy: connected && _flow.link == CompanionLinkLevel.good,
          onWake: _wakeScreen,
          hint: _isExam && connected ? CompanionPhoneWords.placement : null,
          chip: CompanionCaptureChip(
            state: companionCaptureState(hasCam: _hasCam, camOn: _camOn, hasMic: _hasMic, micOn: _micOn),
            line: line,
            live: _camOn || _micOn,
            onTap: () => unawaited(showCompanionCapturePanel(context, isExam: _isExam, facts: _facts, recording: _recording, meeting: meeting)),
          ),
          ticks: CompanionPhoneTicks(
            camera: _hasCam ? _camOn && connected : null,
            mic: _hasMic ? _micOn && connected : null,
            link: _flow.link,
          ),
          body: CompanionPhoneLayout(
            state: _flow.state,
            originLabel: widget.join.request.originLabel ?? t('جهازك', 'your device'),
            sources: _sources,
            micOn: _micOn,
            camOn: _camOn,
            speakerOn: _speakerOn,
            preview: cam == null ? null : LiveVideoView(cam, fit: VideoViewFit.cover),
            notice: _notice,
            onToggleMic: _hasMic && connected ? () => unawaited(_setMic(!_micOn)) : null,
            onToggleCam: _hasCam && connected ? () => unawaited(_setCam(!_camOn)) : null,
            onFlip: _hasCam && connected ? () => unawaited(_flip()) : null,
            onToggleSpeaker: _hasSpeaker ? _toggleSpeaker : null,
            onLeave: _confirmLeave,
          ),
        ),
      ),
    );
  }
}
