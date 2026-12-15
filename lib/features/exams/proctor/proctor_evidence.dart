// The exam hall's evidence photos (PROCTOR_PLAN C3, §2.5, §3.3): at a counted face event, one frame from the
// camera (long side 480 px), uploaded through `POST /attempts/{aid}/evidence`, its `evidence_key` attached to the
// event. A photo is a bonus, never a condition: no frame, a failed upload, the cap or the spacing all mean the
// event goes without a photo — it is never dropped or held back.
//
// Photos only when the frozen options have `evidence.photos` on and the camera runs ([ProctorConfig.takesPhotos]);
// at most `max_photos` per sitting, at least 2 s apart (the engine's own rule, so no upload is wasted on a 429).
library;

import 'dart:typed_data';

import 'package:flutter_education_app/features/exams/proctor/face/face_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';

/// Uploads one JPEG for an event [kind]; the `evidence_key`, or null when the upload failed.
typedef EvidenceUploader = Future<String?> Function(String kind, Uint8List jpeg);

/// The real uploader of one sitting over [ProctorApi.uploadEvidence].
EvidenceUploader proctorEvidenceUploader(ProctorApi api, int attemptId, {required String session, String? deviceId}) =>
    (kind, jpeg) async {
      final r = await api.uploadEvidence(attemptId, kind: kind, jpeg: jpeg, session: session, deviceId: deviceId);
      if (!r.ok) return null;
      final key = '${r.map['evidence_key'] ?? ''}';
      return key.isEmpty ? null : key;
    };

class EvidenceQueue {
  EvidenceQueue({
    required this.enabled,
    required this.maxPhotos,
    required EvidenceUploader upload,
    this.spacing = minSpacing,
    this.maxBytes = maxJpegBytes,
    DateTime Function()? now,
  })  : _upload = upload,
        _now = now ?? DateTime.now;

  factory EvidenceQueue.of(ProctorConfig config, EvidenceUploader upload, {DateTime Function()? now}) =>
      EvidenceQueue(enabled: config.takesPhotos, maxPhotos: config.evidence.maxPhotos, upload: upload, now: now);

  /// The engine's spacing between two photos of one attempt.
  static const Duration minSpacing = Duration(seconds: 2);

  /// The engine's size limit (413 `evidence_too_large` above it).
  static const int maxJpegBytes = 300 * 1024;

  /// The long side of a photo.
  static const int maxSide = 480;

  final bool enabled;
  final int maxPhotos;
  final Duration spacing;
  final int maxBytes;
  final EvidenceUploader _upload;
  final DateTime Function() _now;

  int _taken = 0;
  int _pending = 0;
  DateTime? _lastAt;

  /// Photos uploaded so far.
  int get taken => _taken;

  bool _mayTake(String kind) {
    if (!enabled || !FaceEvent.photoKinds.contains(kind)) return false;
    if (_taken + _pending >= maxPhotos) return false;
    final last = _lastAt;
    return last == null || _now().difference(last) >= spacing;
  }

  /// One photo for an event [kind]: its `evidence_key`, or null (no photo for this event). Never throws.
  Future<String?> capture(String kind, ProctorCamera camera) async {
    if (!_mayTake(kind)) return null;
    // the slot is taken before the await, so two events at once never both upload
    final before = _lastAt;
    _lastAt = _now();
    _pending++;
    try {
      final jpeg = await camera.grabJpeg(maxSide: maxSide);
      if (jpeg == null || jpeg.isEmpty || jpeg.length > maxBytes) {
        _lastAt = before;
        return null;
      }
      final key = await _upload(kind, jpeg);
      if (key == null) return null;
      _taken++;
      return key;
    } catch (_) {
      _lastAt = before;
      return null;
    } finally {
      _pending--;
    }
  }
}
