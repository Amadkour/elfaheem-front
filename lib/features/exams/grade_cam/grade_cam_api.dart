// Grade Cam: the server side. Access (students and a switched-off feature are refused), and the background sync of a
// session (rows + audit, never the photos). Both are seams; the controller never touches ApiClient directly.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/app_connectivity.dart';

import 'grade_cam_session.dart';

class GcAccessResult {
  const GcAccessResult(this.allowed, [this.reason]);
  final bool allowed;

  /// `students_not_allowed` / `feature_disabled` when refused.
  final String? reason;

  static const GcAccessResult yes = GcAccessResult(true);
}

/// GET /api/v1/grade-cam/access. A phone that cannot reach the server is let in (the sync is what the server
/// enforces), so an offline control room still works.
Future<GcAccessResult> gcFetchAccess() async {
  try {
    final r = await ApiClient().get('/api/v1/grade-cam/access');
    if (r is Map) return GcAccessResult(r['allowed'] != false, r['reason'] as String?);
  } catch (_) {}
  return GcAccessResult.yes;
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
