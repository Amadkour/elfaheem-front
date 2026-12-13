// Grade Cam: the server side. Access (students and a switched-off feature are refused), and the background sync of a
// session (rows + audit, never the photos). Both are seams; the controller never touches ApiClient directly.
library;

import 'dart:convert';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/app_connectivity.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'grade_cam_session.dart';

class GcAccessResult {
  const GcAccessResult(this.allowed, [this.reason, this.offline = false, this.offlineNote = false]);
  final bool allowed;

  /// The server could not be asked (no network / an error): [allowed] then comes from [gcAccessWhenOffline].
  final bool offline;

  /// Allowed offline with no earlier server answer to lean on: the screen shows a small "offline" note.
  final bool offlineNote;

  /// `students_not_allowed` / `feature_disabled` when refused.
  final String? reason;

  static const GcAccessResult yes = GcAccessResult(true);
}

/// GET /api/v1/grade-cam/access. When the server cannot be reached the result is [GcAccessResult.offline] (allowed
/// is a placeholder): the caller applies [gcAccessWhenOffline], which knows the role and the last answer.
Future<GcAccessResult> gcFetchAccess() async {
  try {
    final r = await ApiClient().get('/api/v1/grade-cam/access');
    if (r is Map) return GcAccessResult(r['allowed'] != false, r['reason'] as String?);
  } catch (_) {}
  return const GcAccessResult(true, null, true);
}

String _accessKey(String userId) => 'gc.access.$userId';

/// Remembers the server's answer for this user (with the time).
Future<void> gcCacheAccess(String userId, GcAccessResult r, {SharedPreferences? prefs, DateTime? now}) async {
  if (userId.isEmpty || r.offline) return;
  try {
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(_accessKey(userId), jsonEncode({'allowed': r.allowed, 'reason': r.reason, 'at': (now ?? DateTime.now()).toUtc().toIso8601String()}));
  } catch (_) {}
}

/// The last server answer for [userId]; null when there is none.
Future<({bool allowed, String? reason, DateTime? at})?> gcCachedAccess(String userId, {SharedPreferences? prefs}) async {
  if (userId.isEmpty) return null;
  try {
    final p = prefs ?? await SharedPreferences.getInstance();
    final raw = p.getString(_accessKey(userId));
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map;
    return (allowed: j['allowed'] == true, reason: j['reason'] as String?, at: DateTime.tryParse('${j['at']}'));
  } catch (_) {
    return null;
  }
}

/// Access when the server could not be asked. A student is always refused here. Anyone else is let in only if the last
/// answer the server gave this user was "allowed"; with no earlier answer they are let in too, with a small offline note.
Future<GcAccessResult> gcAccessWhenOffline({required String? role, required String userId, SharedPreferences? prefs}) async {
  if (role == null || role.isEmpty || role == 'student') return const GcAccessResult(false, 'students_not_allowed', true);
  final cached = await gcCachedAccess(userId, prefs: prefs);
  if (cached == null) return const GcAccessResult(true, null, true, true);
  if (!cached.allowed) return GcAccessResult(false, cached.reason ?? 'feature_disabled', true);
  return const GcAccessResult(true, null, true);
}

abstract class GcSync {
  /// Sends the session; true when the server has it. Never throws.
  Future<bool> push(GcSession s);
}

/// The body of PUT /grade-cam/sessions/{client_id}.
Map<String, dynamic> gcSessionPayload(GcSession s) => {
      'mode': s.mode.name,
      'title': s.title,
      'setup': s.setup.toJson(),
      'covers': [
        for (final c in s.covers)
          {
            'id': c.id,
            'seq': c.seq,
            'seat': c.seat,
            'values': c.values?.toJson() ?? <String, dynamic>{},
            'status': c.status.name,
            'notes': c.reason,
            'scanned_at': c.scannedAt.toUtc().toIso8601String(),
          },
      ],
      'audit': [
        for (final a in s.audit)
          {'at': a.at.toUtc().toIso8601String(), 'by': a.by.id, 'action': a.action, 'cover_id': a.coverId, 'field': a.field, 'old': a.oldValue, 'new': a.newValue},
      ],
      'version': s.version,
    };

class GcApiSync implements GcSync {
  @override
  Future<bool> push(GcSession s) async {
    try {
      if (!AppConnectivity.instance.isOnline) return false;
      await ApiClient().put('/api/v1/grade-cam/sessions/${s.id}', body: gcSessionPayload(s));
      return true;
    } catch (_) {
      // 409 stale_version, no network, a 5xx: all the same to the person; the next change tries again
      return false;
    }
  }
}
