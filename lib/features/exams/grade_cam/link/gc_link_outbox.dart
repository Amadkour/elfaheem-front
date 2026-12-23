// Grade Cam phone link (D-2866): the outbox. Every cover change a device makes is queued here, kept on disk (shared
// preferences: a file on the phone, local storage on the web) and sent one by one, in order, with backoff while the
// network is down. One cover has at most one queued change: a newer one replaces it (it carries a higher rev), so a
// dropped network never loses a grade and a replay never doubles one (the server upserts by the cover's id).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'gc_link_api.dart';

/// One queued change: the cover as it is now (or its removal) with its rev and the audit lines that made it.
class GcOutboxOp {
  const GcOutboxOp({required this.coverId, required this.rev, this.cover, this.delete = false, this.audit = const []});
  final String coverId;
  final int rev;
  final Map<String, dynamic>? cover;
  final bool delete;
  final List<Map<String, dynamic>> audit;

  Map<String, dynamic> toJson() => {'id': coverId, 'rev': rev, 'cover': cover, 'delete': delete, 'audit': audit};

  static GcOutboxOp? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = '${j['id'] ?? ''}';
    if (id.isEmpty) return null;
    return GcOutboxOp(
      coverId: id,
      rev: (j['rev'] as num?)?.toInt() ?? 0,
      cover: (j['cover'] as Map?)?.cast<String, dynamic>(),
      delete: j['delete'] == true,
      audit: [
        for (final a in (j['audit'] is List ? j['audit'] as List : const []))
          if (a is Map) a.cast<String, dynamic>(),
      ],
    );
  }
}

/// A small key-value store (the outbox and the sync's memory of what the server has).
abstract class GcLinkKv {
  Future<String?> read(String key);

  /// null removes the key.
  Future<void> write(String key, String? value);
}

class PrefsGcLinkKv implements GcLinkKv {
  @override
  Future<String?> read(String key) async {
    try {
      return (await SharedPreferences.getInstance()).getString(key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String? value) async {
    try {
      final p = await SharedPreferences.getInstance();
      value == null ? await p.remove(key) : await p.setString(key, value);
    } catch (_) {}
  }
}

class MemoryGcLinkKv implements GcLinkKv {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String? value) async => value == null ? data.remove(key) : data[key] = value;
}

/// What happened to an op: sent ([ack]), or the failure that stopped it.
typedef GcOutboxSend = Future<GcCoverAck> Function(GcOutboxOp op);

class GcOutbox {
  GcOutbox({
    required this.key,
    required this.kv,
    required this.send,
    this.onAck,
    this.onDrop,
    this.onStop,
    this.onState,
    List<Duration>? backoff,
  }) : backoff = backoff ?? const [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 4), Duration(seconds: 8), Duration(seconds: 15), Duration(seconds: 30)];

  final String key;
  final GcLinkKv kv;
  final GcOutboxSend send;

  /// After the server took [op].
  final void Function(GcOutboxOp op, GcCoverAck ack)? onAck;

  /// [op] was refused for good (a bad body, a 409): dropped, the caller re-reads the session.
  final void Function(GcOutboxOp op, GcLinkFailure f)? onDrop;

  /// The server cannot take anything now (no route, switched off, the session is gone): the ops stay on disk.
  final void Function(GcLinkFailure f)? onStop;

  /// After every change of [pending] / [waitingForNetwork].
  final VoidCallback? onState;

  /// The waits between the retries of one op (the last one repeats).
  final List<Duration> backoff;

  final List<GcOutboxOp> _ops = [];
  Timer? _retry;
  int _attempt = 0;
  bool _flushing = false, _again = false, _disposed = false;
  Future<void> _writes = Future.value();

  /// Changes not on the server yet.
  int get pending => _ops.length;
  List<GcOutboxOp> get ops => List.unmodifiable(_ops);

  /// True while the last send failed for want of a network (a retry is booked).
  bool get waitingForNetwork => _waiting;
  bool _waiting = false;

  /// Set when the server cannot take anything ([onStop]); [resume] clears it.
  GcLinkFailure? get stopped => _stopped;
  GcLinkFailure? _stopped;

  /// Whether [coverId] has a change queued.
  bool has(String coverId) => _ops.any((o) => o.coverId == coverId);

  /// Reads the ops kept on disk (a restart, a killed app). Call once before [enqueue].
  Future<void> restore() async {
    final raw = await kv.read(key);
    if (raw == null) return;
    try {
      for (final j in (jsonDecode(raw) as List)) {
        final op = GcOutboxOp.fromJson(j);
        if (op != null && !has(op.coverId)) _ops.add(op);
      }
    } catch (_) {}
    onState?.call();
  }

  void enqueue(GcOutboxOp op) {
    if (_disposed) return;
    _ops.removeWhere((o) => o.coverId == op.coverId);
    _ops.add(op);
    _persist();
    onState?.call();
    unawaited(flush());
  }

  /// Sends now (the network is back): the backoff starts again.
  void retryNow() {
    _retry?.cancel();
    _retry = null;
    _attempt = 0;
    unawaited(flush());
  }

  /// After [onStop]: try again (the feature was switched back on, the person pressed Retry).
  void resume() {
    _stopped = null;
    retryNow();
  }

  Future<void> flush() async {
    if (_disposed || _stopped != null) return;
    if (_flushing) {
      _again = true;
      return;
    }
    _flushing = true;
    try {
      while (_ops.isNotEmpty && !_disposed && _stopped == null) {
        final op = _ops.first;
        try {
          final ack = await send(op);
          _ops.remove(op); // by identity: a newer change of the same cover queued meanwhile stays
          _attempt = 0;
          _waiting = false;
          _persist();
          onState?.call();
          onAck?.call(op, ack);
        } catch (e) {
          final f = gcLinkFailureOf(e);
          if (f == GcLinkFailure.offline) {
            _waiting = true;
            onState?.call();
            _book();
            return;
          }
          if (f == GcLinkFailure.rejected || f == GcLinkFailure.linked) {
            _ops.remove(op);
            _persist();
            onState?.call();
            onDrop?.call(op, f);
            continue;
          }
          _stopped = f;
          onState?.call();
          onStop?.call(f);
          return;
        }
      }
    } finally {
      _flushing = false;
      if (_again && !_disposed) {
        _again = false;
        unawaited(flush());
      }
    }
  }

  void _book() {
    _retry?.cancel();
    final wait = backoff[_attempt < backoff.length ? _attempt : backoff.length - 1];
    _attempt++;
    _retry = Timer(wait, () {
      _retry = null;
      unawaited(flush());
    });
  }

  void _persist() {
    final snapshot = _ops.isEmpty ? null : jsonEncode([for (final o in _ops) o.toJson()]);
    _writes = _writes.catchError((_) {}).then((_) => kv.write(key, snapshot));
  }

  /// Completes when every write to disk started so far is done (tests).
  Future<void> get written => _writes;

  void dispose() {
    _disposed = true;
    _retry?.cancel();
  }
}
