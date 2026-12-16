// lib/features/org/govorg/go_prw_offline.dart — stock counts typed while the phone is offline (PRW-AC18).
//
// A count is kept on the device (the same keystore / SharedPreferences backend as the advising drafts, no new
// package) with its own client id, and sent through the existing `POST /stocktakes/{id}/counts` when the phone is
// back online: `TopRouteObserver._switchToOnline` calls [PwCountStore.onReconnect], the same hook as the other
// offline stores. A resend after a lost answer is dropped by the server (same client id), so the flush is idempotent.
// A definite refusal (the count was closed meanwhile) drops the saved counts; a network problem keeps them.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/app_connectivity.dart';

import '../../admin/admin_common.dart' show asDouble, asInt, asMap, asMapList, asStr;
import '../advising/adv_draft_store.dart' show AdvDeviceDraftBackend, AdvDraftBackend;
import 'go_prw_api.dart';

class PwPendingCount {
  const PwPendingCount({required this.orgId, required this.stocktakeId, required this.key, required this.counted, required this.clientId});

  final int orgId;
  final int stocktakeId;
  final String key;
  final double counted;
  final String clientId;

  Map<String, dynamic> toJson() => {'org': orgId, 'sid': stocktakeId, 'key': key, 'counted': counted, 'cid': clientId};

  factory PwPendingCount.fromJson(Map<String, dynamic> j) =>
      PwPendingCount(orgId: asInt(j['org']), stocktakeId: asInt(j['sid']), key: asStr(j['key']), counted: asDouble(j['counted']), clientId: asStr(j['cid']));

  /// The entry the server's `counts` action reads.
  Map<String, dynamic> toBody() => {'key': key, 'counted': counted, 'client_id': clientId};
}

typedef PwCountPoster = Future<void> Function(int orgId, int stocktakeId, List<Map<String, dynamic>> counts);

class PwCountStore {
  PwCountStore({AdvDraftBackend? backend, PwCountPoster? poster, bool Function()? online})
      : _backend = backend ?? const AdvDeviceDraftBackend(),
        _poster = poster ?? ((org, sid, counts) async => GoPrwApi(org).counts(sid, counts)),
        _online = online ?? (() => AppConnectivity.instance.isOnline);

  static final PwCountStore instance = PwCountStore();
  static const kQueue = 'pw_count_queue_v1';

  final AdvDraftBackend _backend;
  final PwCountPoster _poster;
  final bool Function() _online;

  /// Bumped after every change of the queue (an open count page re-reads its pending number).
  final ValueNotifier<int> changes = ValueNotifier(0);

  Future<void> _tail = Future.value();
  bool _flushing = false;

  Future<T> _locked<T>(Future<T> Function() fn) {
    final done = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        done.complete(await fn());
      } catch (e, s) {
        done.completeError(e, s);
      }
    });
    return done.future;
  }

  /// A fresh id for one count (the server remembers it).
  static String newClientId() {
    final r = Random.secure();
    return 'c${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${List.generate(8, (_) => r.nextInt(36).toRadixString(36)).join()}';
  }

  Future<List<PwPendingCount>> _read() async {
    final raw = await _backend.read(kQueue);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [for (final m in asMapList(jsonDecode(raw))) PwPendingCount.fromJson(asMap(m))];
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<PwPendingCount> q) => _backend.write(kQueue, q.isEmpty ? null : jsonEncode([for (final x in q) x.toJson()]));

  Future<List<PwPendingCount>> pending(int orgId, int stocktakeId) async => [for (final p in await _read()) if (p.orgId == orgId && p.stocktakeId == stocktakeId) p];

  /// Saves one count on the device; typing the same line again replaces the earlier saved value.
  Future<void> add(PwPendingCount c) => _locked(() async {
        final q = [for (final p in await _read()) if (!(p.orgId == c.orgId && p.stocktakeId == c.stocktakeId && p.key == c.key)) p, c];
        await _write(q);
        changes.value++;
      });

  /// Sends what is saved (one request per count); returns how many the server settled.
  Future<int> flush() async {
    if (_flushing || !_online()) return 0;
    _flushing = true;
    var sent = 0;
    try {
      final all = await _locked(_read);
      final groups = <(int, int), List<PwPendingCount>>{};
      for (final p in all) {
        groups.putIfAbsent((p.orgId, p.stocktakeId), () => []).add(p);
      }
      for (final e in groups.entries) {
        try {
          await _poster(e.key.$1, e.key.$2, [for (final p in e.value) p.toBody()]);
          await _drop(e.value);
          sent += e.value.length;
        } on ApiException catch (x) {
          // a definite "no" ends the retries; a network problem or a server hiccup keeps the counts
          if (x.statusCode >= 400 && x.statusCode < 500 && x.statusCode != 408 && x.statusCode != 429 && x.statusCode != 401) await _drop(e.value);
        } catch (_) {}
      }
    } finally {
      _flushing = false;
    }
    return sent;
  }

  Future<void> _drop(List<PwPendingCount> gone) => _locked(() async {
        final ids = {for (final g in gone) g.clientId};
        await _write([for (final p in await _read()) if (!ids.contains(p.clientId)) p]);
        changes.value++;
      });

  /// The phone just got its connection back.
  Future<void> onReconnect() async {
    try {
      final n = await flush();
      if (n > 0) debugPrint('gov-org: settled $n saved stock count(s)');
    } catch (e) {
      debugPrint('gov-org: stock count sync failed: $e');
    }
  }
}
