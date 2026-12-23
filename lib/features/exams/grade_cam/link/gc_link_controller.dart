// Grade Cam phone link (D-2866): keeping one session the same on two devices of the same account.
//
//   GcLinkSync      watches the local session (the phone's own, or the web page's mirror): every cover that changed
//                   goes to the outbox with the next rev; what the server holds is laid over the local session
//                   (a cover whose rev is not lower than ours, removals included). Duplicate events are ignored by
//                   version, a version gap re-reads the session.
//   GcLinkPresence  this device's link state on the server (a beat every 30 s renews it), the other device as last
//                   heard, and what the web page shows: waiting / connected / scanning / lost; the QR becomes the main
//                   action when no phone answered 15 s after `waiting`; the web closes the link after 2 h idle.
//   GcLinkHub       wires both to the live events (EventOrPoll: the event first, a 5 s poll only while the stream is
//                   down) and to the network (offline → a banner; back → re-read the whole session, flush the outbox).
//
// Pure logic: the screens (gc_link_web_page.dart, gc_link_phone.dart) draw it, test/exams/gc_link_controller_test.dart
// runs it with fakes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/utils/live_events.dart';

import '../grade_cam_session.dart';
import 'gc_link_api.dart';
import 'gc_link_outbox.dart';

String _clientIdOf(LiveEvent e) => '${e.data['client_id'] ?? ''}';

// ================================================================================================ the covers

class GcLinkSync extends ChangeNotifier {
  GcLinkSync({required this.session, required this.api, required GcLinkKv kv, List<Duration>? backoff}) : _kv = kv {
    outbox = GcOutbox(
      key: 'gc.link.outbox.${session.id}',
      kv: kv,
      backoff: backoff,
      send: (op) => op.delete ? api.deleteCover(session.id, op.coverId, op.rev) : api.upsertCover(session.id, op.cover!, op.audit),
      onAck: _acked,
      onDrop: (_, _) => unawaited(refresh()),
      onStop: (f) {
        failure = f;
        notifyListeners();
      },
      onState: () {
        if (!_disposed) notifyListeners();
      },
    );
  }

  final GcSession session;
  final GcLinkApi api;
  final GcLinkKv _kv;
  late final GcOutbox outbox;

  /// The server's version of the session as this device last saw it.
  int serverVersion = 0;

  /// Set when the server refused (no route, switched off, the session is gone); null while all is well.
  GcLinkFailure? failure;

  /// True while the last read failed for want of a network.
  bool readFailed = false;

  /// The covers the other device changed, and when (the web page flashes their rows).
  final Map<String, DateTime> changedByOther = {};

  /// The last cover the other device saved (the web page's "last read cover").
  String? lastFromOther;

  final Map<String, int> _revs = {};
  final Map<String, String> _sent = {};
  final Set<String> _onServer = {};
  int _auditMark = 0;

  /// The highest version an ack named (a read that started before it may not hold that write yet).
  int _ackVersion = 0;
  bool _applying = false, _started = false, _disposed = false;
  bool _reading = false, _readAgain = false;

  String get _metaKey => 'gc.link.meta.${session.id}';

  int revOf(String coverId) => _revs[coverId] ?? 0;

  /// Restores what this device knew (a killed app), lays [remote] over the session when given, then follows it.
  Future<void> start({GcRemoteSession? remote}) async {
    if (_started) return;
    _started = true;
    await outbox.restore();
    try {
      final raw = await _kv.read(_metaKey);
      if (raw != null) {
        final j = jsonDecode(raw) as Map;
        (j['revs'] as Map? ?? const {}).forEach((k, v) => _revs['$k'] = (v as num).toInt());
        (j['sent'] as Map? ?? const {}).forEach((k, v) => _sent['$k'] = '$v');
        _onServer.addAll([for (final x in (j['on_server'] as List? ?? const [])) '$x']);
        serverVersion = (j['version'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}
    _auditMark = session.audit.length;
    if (remote != null) apply(remote);
    // a change made while nobody watched (none today, but cheap): queued like any other
    _diff();
    session.addListener(_diff);
    unawaited(outbox.flush());
  }

  void _diff() {
    if (_applying || _disposed) return;
    final newAudit = session.audit.length > _auditMark ? session.audit.sublist(_auditMark) : const <GcAuditEntry>[];
    _auditMark = session.audit.length;
    final seen = <String>{};
    var changed = false;
    for (final c in session.covers) {
      seen.add(c.id);
      final sig = gcCoverSignature(c);
      if (_sent[c.id] == sig) continue;
      final rev = revOf(c.id) + 1;
      _revs[c.id] = rev;
      _sent[c.id] = sig;
      changed = true;
      outbox.enqueue(GcOutboxOp(
        coverId: c.id,
        rev: rev,
        cover: gcCoverWire(c, rev),
        audit: gcAuditWire(newAudit.where((a) => a.coverId == c.id)),
      ));
    }
    for (final id in [..._sent.keys]) {
      if (seen.contains(id)) continue;
      final rev = revOf(id) + 1;
      _revs[id] = rev;
      _sent.remove(id);
      changed = true;
      outbox.enqueue(GcOutboxOp(coverId: id, rev: rev, delete: true, audit: gcAuditWire(newAudit.where((a) => a.coverId == id))));
    }
    if (changed) _saveMeta();
  }

  void _acked(GcOutboxOp op, GcCoverAck ack) {
    if (op.delete) {
      _onServer.remove(op.coverId);
    } else {
      _onServer.add(op.coverId);
    }
    _ackVersion = math.max(_ackVersion, ack.version);
    final gap = ack.version > serverVersion + 1;
    final lost = ack.rev != null && ack.rev! > op.rev; // the server kept a newer fix from the other device
    // not applied: the server keeps another device's edit or a tombstone, and the next read brings it here
    final refused = ack.applied == false;
    if (ack.version > serverVersion && !gap) serverVersion = ack.version;
    _saveMeta();
    if (gap || lost || refused) unawaited(refresh());
    if (!_disposed) notifyListeners();
  }

  /// Whether a cover event is news: its version is above what this device has seen (a duplicate or an echo of
  /// this device's own write is not).
  bool isNews(LiveEvent e) {
    if (_clientIdOf(e) != session.id) return false;
    final v = int.tryParse('${e.data['version'] ?? ''}');
    return v == null || v > serverVersion;
  }

  /// Re-reads the whole session and lays it over the local one. One read at a time; a call during a read reads
  /// once more after it.
  Future<void> refresh() async {
    if (_disposed || failure != null) return;
    if (_reading) {
      _readAgain = true;
      return;
    }
    _reading = true;
    try {
      final ackBefore = _ackVersion;
      final r = await api.fetch(session.id);
      readFailed = false;
      // an ack landed while this read was on its way and the reply is older than it: the reply may lack that cover,
      // so it removes nothing, and one more read follows
      final stale = _ackVersion > ackBefore && r.version < _ackVersion;
      if (stale) _readAgain = true;
      apply(r, removals: !stale);
    } catch (e) {
      final f = gcLinkFailureOf(e);
      if (f == GcLinkFailure.offline) {
        readFailed = true;
      } else if (f != GcLinkFailure.rejected) {
        failure = f;
      }
      if (!_disposed) notifyListeners();
    } finally {
      _reading = false;
      if (_readAgain && !_disposed) {
        _readAgain = false;
        unawaited(refresh());
      }
    }
  }

  /// Lays [r] over the session: a cover with a change still queued here keeps ours (the server decides by rev when
  /// it arrives); any other cover takes the server's when its rev is not lower than ours; a cover the server dropped
  /// (known there before, gone now) is removed, unless [removals] is false (a reply older than this device's last
  /// ack).
  void apply(GcRemoteSession r, {bool removals = true}) {
    if (_disposed) return;
    _applying = true;
    final now = DateTime.now().toUtc();
    try {
      final remoteIds = <String>{};
      for (final w in r.covers) {
        final id = w.cover.id;
        if (outbox.has(id)) {
          if (!w.deleted) remoteIds.add(id);
          continue;
        }
        final known = _revs[id];
        if (known != null && w.rev < known) {
          if (!w.deleted) remoteIds.add(id);
          continue;
        }
        if (w.deleted) {
          if (session.coverById(id) != null) session.removeRemoteCover(id);
          _sent.remove(id);
          _onServer.remove(id);
          _revs[id] = w.rev;
          continue;
        }
        remoteIds.add(id);
        _onServer.add(id);
        _revs[id] = w.rev;
        final local = session.coverById(id);
        if (local == null || gcCoverSignature(local) != gcCoverSignature(w.cover)) {
          session.applyRemoteCover(w.cover);
          changedByOther[id] = now;
          lastFromOther = id;
        }
        _sent[id] = gcCoverSignature(session.coverById(id)!);
      }
      for (final c in [if (removals) ...session.covers]) {
        if (remoteIds.contains(c.id) || outbox.has(c.id) || !_onServer.contains(c.id)) continue;
        session.removeRemoteCover(c.id);
        _sent.remove(c.id);
        _onServer.remove(c.id);
      }
      serverVersion = math.max(serverVersion, r.version);
      _auditMark = session.audit.length;
    } finally {
      _applying = false;
    }
    _saveMeta();
    notifyListeners();
  }

  void _saveMeta() {
    unawaited(_kv.write(_metaKey, jsonEncode({'revs': _revs, 'sent': _sent, 'on_server': [..._onServer], 'version': serverVersion})));
  }

  /// Forgets this session's outbox and memory (the session ended and everything is on the server).
  Future<void> forget() async {
    if (outbox.pending > 0) return;
    await _kv.write(_metaKey, null);
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_diff);
    outbox.dispose();
    super.dispose();
  }
}

/// Syncs whose page closed with changes still unsent: they keep trying (again on each return of the network) until the
/// server has everything. Reopening that session takes its sync back ([take]) rather than building a second one on
/// the same outbox and memory, which would overwrite each other.
class GcLinkDrains {
  GcLinkDrains._();

  static final Map<String, VoidCallback> _stops = {};
  static final Map<String, GcLinkSync> _syncs = {};

  /// Whether a sync for [clientId] is still draining.
  static bool has(String clientId) => _syncs.containsKey(clientId);

  /// Keeps [s] sending; it is disposed once its outbox is empty or the server refused.
  static void add(GcLinkSync s, ValueListenable<bool> online) {
    final id = s.session.id;
    _stops[id]?.call();
    late final VoidCallback done;
    void back() {
      if (online.value) s.outbox.retryNow();
    }

    void stop() {
      online.removeListener(back);
      s.removeListener(done);
      _stops.remove(id);
      _syncs.remove(id);
    }

    done = () {
      if (s.outbox.pending > 0 && s.failure == null) return;
      stop();
      s.dispose();
    };
    _stops[id] = stop;
    _syncs[id] = s;
    online.addListener(back);
    s.addListener(done);
  }

  /// The draining sync of [clientId], no longer draining (the caller owns it again); null when there is none.
  static GcLinkSync? take(String clientId) {
    final s = _syncs[clientId];
    _stops[clientId]?.call();
    return s;
  }
}

// ================================================================================================ the devices

/// What the web page says about the phone.
enum GcLinkPhase {
  /// The link is being set up.
  starting,

  /// Asked the phone; nothing heard yet.
  waiting,

  /// The phone opened the session.
  connected,

  /// The phone's camera is running.
  scanning,

  /// The phone was there and went silent (no network, the app was killed): its grades arrive when it is back.
  lost,

  /// The phone closed the camera.
  closed,

  /// The server could not tell («تعذّر معرفة حالة الهاتف»).
  unknown,
}

class GcLinkPresence extends ChangeNotifier {
  GcLinkPresence({
    required this.api,
    required this.clientId,
    required this.device,
    String? tab,
    DateTime Function()? clock,
    this.beatEvery = const Duration(seconds: 30),
    this.answerWait = const Duration(seconds: 15),
    this.idleClose = const Duration(hours: 2),
  })  : tab = tab ?? (device == GcLinkDevice.web ? _newTab() : null),
        _clock = clock ?? DateTime.now;

  final GcLinkApi api;
  final String clientId;
  final GcLinkDevice device;

  /// This browser tab (web only): another tab that takes the session over is told apart by it.
  final String? tab;
  final Duration beatEvery, answerWait, idleClose;
  final DateTime Function() _clock;

  static String _newTab() {
    final r = math.Random();
    return List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
  }

  GcLinkDevice get other => device == GcLinkDevice.web ? GcLinkDevice.phone : GcLinkDevice.web;

  GcLinkState mine = GcLinkState.closed;

  /// The other device as last heard (null: never).
  GcLinkState? peer;
  bool _peerWasThere = false;

  /// The server could not tell the other device's state.
  bool unknown = false;

  /// Web: another tab started this session; this one stops.
  bool takenOver = false;

  /// Web: no phone answered [answerWait] after `waiting`: the QR is the main action.
  bool qrPrimary = false;

  /// Web: closed after [idleClose] without a change.
  bool idleEnded = false;

  /// The last call to the server failed for want of a network (the next beat tries again).
  bool sendFailed = false;

  /// The server refused the link (no route, switched off, the session is gone).
  GcLinkFailure? failure;

  Timer? _beat, _answer;

  /// The last send was the web asking the phone: its reply says whether a push went out.
  bool _askedPush = false;

  /// The last send asks the phone once more (`ask_again`): the state stays `waiting`, so the phone never reads the
  /// web as gone.
  bool _askAgain = false;
  DateTime _lastActivity = DateTime.now();
  bool _disposed = false;

  GcLinkPhase get phase {
    if (mine == GcLinkState.closed && peer == null) return GcLinkPhase.starting;
    return switch (peer) {
      GcLinkState.scanning => GcLinkPhase.scanning,
      GcLinkState.open => GcLinkPhase.connected,
      GcLinkState.closed => _peerWasThere ? GcLinkPhase.closed : GcLinkPhase.waiting,
      GcLinkState.unknown => GcLinkPhase.unknown,
      GcLinkState.waiting || null => _peerWasThere ? GcLinkPhase.lost : (unknown ? GcLinkPhase.unknown : GcLinkPhase.waiting),
    };
  }

  /// Phone: the web page ended the session (finished, idle, another tab is not an end).
  bool get otherEnded => device == GcLinkDevice.phone && peer == GcLinkState.closed && _peerWasThere;

  /// Sets this device's state on the server and keeps renewing it. [again]: ask the phone once more (the web sends
  /// `waiting` again, the server sends the push again, the 15 s wait for an answer starts over).
  Future<void> set(GcLinkState s, {bool again = false}) async {
    if (_disposed) return;
    final was = mine;
    mine = s;
    if (s == GcLinkState.closed) {
      _beat?.cancel();
      _answer?.cancel();
    } else {
      _beat ??= Timer.periodic(beatEvery, (_) => _onBeat());
    }
    final asking = device == GcLinkDevice.web && s == GcLinkState.waiting && (again || was != GcLinkState.waiting);
    _askAgain = asking && was == GcLinkState.waiting;
    _askedPush = asking;
    if (asking) {
      qrPrimary = false;
      _answer?.cancel();
      _answer = Timer(answerWait, () {
        if (_disposed) return;
        if (peer != GcLinkState.open && peer != GcLinkState.scanning) {
          qrPrimary = true;
          notifyListeners();
        }
      });
    }
    notifyListeners();
    await _send();
  }

  /// A change was made (a cover saved, an edit): the idle clock starts again.
  void touch() => _lastActivity = _clock();

  Future<void> _send() async {
    try {
      final asked = _askedPush, again = _askAgain;
      _askedPush = false;
      _askAgain = false;
      var st = await api.setLink(clientId, device, mine, tab: tab, askAgain: again);
      if (again && st.pushed != true && !_disposed && mine == GcLinkState.waiting && !_peerThere(st)) {
        // a server that ignores `ask_again` pushes only on the change to `waiting`: step through `closed` once
        try {
          await api.setLink(clientId, device, GcLinkState.closed, tab: tab);
          st = await api.setLink(clientId, device, mine, tab: tab);
        } catch (_) {}
      }
      sendFailed = false;
      _absorb(st);
      if (asked && st.pushed == false && peer != GcLinkState.open && peer != GcLinkState.scanning) {
        qrPrimary = true; // no phone to push to: the QR at once, not after the wait
        _answer?.cancel();
      }
    } catch (e) {
      final f = gcLinkFailureOf(e);
      if (f == GcLinkFailure.offline) {
        sendFailed = true;
      } else {
        failure = f;
        _beat?.cancel();
        _answer?.cancel();
      }
    }
    if (!_disposed) notifyListeners();
  }

  bool _peerThere(GcLinkStates st) {
    final s = (device == GcLinkDevice.web ? st.phone : st.web)?.state;
    return s == GcLinkState.open || s == GcLinkState.scanning;
  }

  void _onBeat() {
    if (_disposed || mine == GcLinkState.closed) return;
    if (device == GcLinkDevice.web && _clock().difference(_lastActivity) > idleClose) {
      idleEnded = true;
      unawaited(set(GcLinkState.closed));
      return;
    }
    unawaited(_send());
  }

  void _absorb(GcLinkStates st) {
    if (st.unknown && st.web == null && st.phone == null) {
      unknown = true;
      return;
    }
    unknown = st.unknown;
    final p = device == GcLinkDevice.web ? st.phone : st.web;
    // a reply that names neither device says nothing (an older server): keep what the events said
    if (st.web == null && st.phone == null) return;
    _seePeer(p?.state ?? GcLinkState.waiting);
    final me = device == GcLinkDevice.web ? st.web : st.phone;
    if (device == GcLinkDevice.web && me?.tab != null && tab != null && me!.tab != tab && me.state != GcLinkState.closed) {
      _takeOver();
    }
  }

  void _seePeer(GcLinkState s) {
    if (s == GcLinkState.unknown) {
      unknown = true;
      return;
    }
    unknown = false;
    // the web never says `open`: on the phone its `waiting` (the page is up, asking) is the web being there, so a
    // later `closed` is the web ending the session
    if (s == GcLinkState.open || s == GcLinkState.scanning || (device == GcLinkDevice.phone && s == GcLinkState.waiting)) {
      _peerWasThere = true;
      qrPrimary = false;
      _answer?.cancel();
      touch();
    }
    peer = s;
  }

  void _takeOver() {
    if (takenOver) return;
    takenOver = true;
    mine = GcLinkState.closed;
    _beat?.cancel();
    _answer?.cancel();
  }

  /// A `grade_cam_link` event.
  void onEvent(LiveEvent e) {
    if (_disposed || _clientIdOf(e) != clientId) return;
    final d = gcLinkDeviceOf(e.data['device']);
    final s = gcLinkStateOf(e.data['state']);
    if (d == other) {
      _seePeer(s);
    } else if (d == device && device == GcLinkDevice.web) {
      final t = e.data['tab']?.toString();
      if (t != null && tab != null && t != tab && (s == GcLinkState.waiting || s == GcLinkState.open)) _takeOver();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _beat?.cancel();
    _answer?.cancel();
    super.dispose();
  }
}

// ================================================================================================ the wiring

class GcLinkHub {
  GcLinkHub({
    required this.sync,
    required this.presence,
    ValueListenable<bool>? online,
    LiveEvents? bus,
    LiveStreamHandle? stream,
    this.every = const Duration(seconds: 5),
    this.fallbackEvery = const Duration(seconds: 20),
  })  : _online = online,
        _bus = bus ?? LiveEvents.instance,
        _stream = stream;

  final GcLinkSync sync;
  final GcLinkPresence presence;
  final ValueListenable<bool>? _online;
  final LiveEvents _bus;
  final LiveStreamHandle? _stream;
  final Duration every, fallbackEvery;

  EventOrPoll? _watch;
  StreamSubscription<LiveEvent>? _links;
  bool _wasOnline = true;

  /// False while this device has no network (the web page shows a banner).
  bool get online => _online?.value ?? true;

  void start() {
    _watch = EventOrPoll(
      poll: sync.refresh,
      every: every,
      fallbackEvery: fallbackEvery,
      names: const {LiveEvents.gradeCamCover},
      match: sync.isNews,
      onEvent: (_) => presence.touch(),
      pollOnReconnect: true,
      bus: _bus,
      stream: _stream,
    )..start();
    _links = _bus.listen({LiveEvents.gradeCamLink}, presence.onEvent);
    _wasOnline = online;
    _online?.addListener(_onOnline);
  }

  void _onOnline() {
    final now = online;
    if (now && !_wasOnline) {
      unawaited(sync.refresh());
      sync.outbox.retryNow();
      if (presence.mine != GcLinkState.closed) unawaited(presence.set(presence.mine));
    }
    _wasOnline = now;
  }

  void dispose() {
    _watch?.dispose();
    _links?.cancel();
    _online?.removeListener(_onOnline);
  }
}
