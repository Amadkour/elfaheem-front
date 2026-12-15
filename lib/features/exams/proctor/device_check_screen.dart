// The device check screen (PROCTOR_PLAN B6): permissions -> camera -> microphone -> (web) full screen -> one
// `POST device-check`, then it pops with the short-lived [DeviceCheckToken]. "Start" stays off until every required
// step passes; an exemption from the server removes its step. All the words and rules are in device_check.dart, the
// drawing in device_check_parts.dart; this file only owns the camera, the microphone, the face probe and the call.
//
// The face part (C4): once the camera runs, the face probe reads it — exactly one face, then 4 one-face samples in a
// row give the neutral pose (calibration), then one start photo (kept in memory). The pop is a
// [DeviceCheckPass] (a [DeviceCheckToken], so the old callers keep working) carrying both to the sitting. A probe
// that cannot run here (phones today) or a model that does not load shows the honest line and never blocks start.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show engineFailText;
import 'package:flutter_education_app/features/exams/proctor/device_check.dart';
import 'package:flutter_education_app/features/exams/proctor/device_check_parts.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_evidence.dart' show EvidenceQueue;
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart' show proctorCodeText;
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// One-face samples in a row that make the neutral pose.
const int kCalibrationSamples = 4;

class DeviceCheckScreen extends StatefulWidget {
  const DeviceCheckScreen({
    super.key,
    required this.examId,
    required this.brief,
    this.exempt = const {},
    this.photos = false,
    this.faceCheck = true,
    this.api,
    this.cameraFactory,
    this.micFactory,
    this.probeFactory,
  });

  final int examId;
  final ProctorBrief brief;

  /// Sensors the server excuses this student from (`camera`, `mic`, `fullscreen`).
  final Set<String> exempt;

  /// The exam takes evidence photos (said in the rules list; the face part keeps one start photo).
  final bool photos;

  /// Run the face part of the camera step (only when the camera is needed).
  final bool faceCheck;

  /// Tests hand fakes; the app uses the real ones.
  final ProctorApi? api;
  final ProctorCamera Function()? cameraFactory;
  final ProctorMic Function()? micFactory;
  final FaceProbe Function()? probeFactory;

  /// Opens the check; resolves with the token (a [DeviceCheckPass] with the calibration and the start photo), or
  /// null when the student went back.
  static Future<DeviceCheckToken?> open(BuildContext context,
          {required int examId, required ProctorBrief brief, Set<String> exempt = const {}, bool photos = false, bool faceCheck = true}) =>
      Navigator.of(context).push<DeviceCheckToken>(MaterialPageRoute(
        settings: const RouteSettings(name: '/exam_device_check'),
        builder: (_) => DeviceCheckScreen(examId: examId, brief: brief, exempt: exempt, photos: photos, faceCheck: faceCheck),
      ));

  @override
  State<DeviceCheckScreen> createState() => _DeviceCheckScreenState();
}

class _DeviceCheckScreenState extends State<DeviceCheckScreen> {
  late final DeviceNeeds _needs = DeviceNeeds.of(widget.brief, exempt: widget.exempt, web: kIsWeb, face: widget.faceCheck);
  late DeviceCheckState _s = DeviceCheckState(needs: _needs);
  late final ProctorApi _api = widget.api ?? ProctorApi();
  ProctorCamera? _camera;
  ProctorMic? _mic;
  StreamSubscription<MicSample>? _micSub;
  MicHold _hold = MicHold();
  bool _disposed = false;

  // the face part
  FaceProbe? _probe;
  StreamSubscription<FaceSample>? _faceSub;
  int _faceRun = 0;
  final List<FaceSample> _pose = [];
  FaceCalibration? _calibration;
  Uint8List? _startPhoto;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  void _set(DeviceCheckState Function(DeviceCheckState s) f) {
    if (_disposed || !mounted) return;
    setState(() => _s = f(_s));
  }

  Future<void> _begin() async {
    if (_needs.camera) await _startCamera();
    if (_needs.mic) await _startMic();
  }

  // ── the camera ──────────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _startCamera() async {
    await _stopFace();
    await _camera?.dispose();
    _camera = null;
    _set((s) => s.copyWith(camera: StepStatus.working, cameraProblem: null, serverMissing: const [], face: FaceCheck.loading, faces: null));
    final cam = (widget.cameraFactory ?? createProctorCamera)();
    _camera = cam;
    try {
      await cam.open();
      if (_disposed) return;
      cam.onEnded = () {
        unawaited(_stopFace());
        _set((s) => s.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraEnded, face: FaceCheck.loading, faces: null));
      };
      _set((s) => s.copyWith(camera: StepStatus.ok));
      if (_needs.face) unawaited(_startFace(cam));
    } on ProctorCameraException catch (e) {
      _set((s) => s.copyWith(camera: StepStatus.failed, cameraProblem: cameraProblemOf(e.issue)));
    } catch (_) {
      _set((s) => s.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraInUse));
    }
  }

  // ── the face ────────────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _startFace(ProctorCamera cam) async {
    await _stopFace();
    final run = ++_faceRun;
    _pose.clear();
    _calibration = null;
    _startPhoto = null;
    _set((s) => s.copyWith(face: FaceCheck.loading, faces: null));
    final probe = (widget.probeFactory ?? createFaceProbe)();
    _probe = probe;
    FaceProbeIssue? issue;
    try {
      issue = await probe.start(cam, perSecond: ProctorRates.faceDetectsPerSecond.toDouble());
    } catch (_) {
      issue = FaceProbeIssue.modelLoadFailed;
    }
    if (_disposed || run != _faceRun) return;
    if (issue != null) {
      // phones today, or the model did not load: told honestly, never blocking (the sitting reports it)
      _set((s) => s.copyWith(face: FaceCheck.unavailable));
      return;
    }
    _faceSub = probe.samples.listen((x) => _onFaceSample(x, run, cam), onError: (Object _) {});
  }

  void _onFaceSample(FaceSample x, int run, ProctorCamera cam) {
    if (_disposed || run != _faceRun) return;
    if (_s.face == FaceCheck.ready) {
      if (x.faces != _s.faces) _set((s) => s.copyWith(faces: x.faces));
      return; // passed: latched, like the microphone
    }
    final f = faceCheckOf(x.faces);
    if (f != FaceCheck.look) _pose.clear();
    if (f == FaceCheck.look) _pose.add(x);
    _set((s) => s.copyWith(face: f, faces: x.faces));
    if (_pose.length < kCalibrationSamples) return;
    // a detector without angles (no pose to take) still passes with exactly one face
    _calibration = FaceCalibration.fromSamples(_pose, minSamples: kCalibrationSamples) ?? FaceCalibration.none;
    _pose.clear();
    unawaited(_faceReady(run, cam));
  }

  Future<void> _faceReady(int run, ProctorCamera cam) async {
    _set((s) => s.copyWith(face: FaceCheck.ready));
    // the start photo stays in memory; the sitting uploads it only when its frozen options take photos (the brief
    // does not say whether they do)
    try {
      final jpeg = await cam.grabJpeg(maxSide: EvidenceQueue.maxSide);
      if (run == _faceRun && jpeg != null && jpeg.isNotEmpty && jpeg.length <= EvidenceQueue.maxJpegBytes) _startPhoto = jpeg;
    } catch (_) {
      // no frame: the sitting goes without a start photo
    }
  }

  Future<void> _stopFace() async {
    _faceRun++;
    final sub = _faceSub, probe = _probe;
    _faceSub = null;
    _probe = null;
    await sub?.cancel();
    try {
      await probe?.stop();
    } catch (_) {}
  }

  // ── the microphone ──────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _startMic() async {
    await _micSub?.cancel();
    await _mic?.stop();
    _hold = MicHold();
    _set((s) => s.copyWith(mic: StepStatus.working, micProblem: null, level: 0, heardProgress: 0, serverMissing: const []));
    final mic = (widget.micFactory ?? ProctorMic.new)();
    _mic = mic;
    try {
      final stream = await mic.start();
      if (_disposed) return;
      _micSub = stream.listen((m) {
        final passed = _hold.add(m.db, DateTime.now());
        _set((s) => s.copyWith(level: m.level, heardProgress: _hold.progress, mic: passed ? StepStatus.ok : s.mic));
      }, onError: (Object _) => _set((s) => s.copyWith(mic: StepStatus.failed, micProblem: DeviceProblem.micFailed)));
    } on ProctorMicException catch (e) {
      _set((s) => s.copyWith(mic: StepStatus.failed, micProblem: micProblemOf(e.issue)));
    } catch (_) {
      _set((s) => s.copyWith(mic: StepStatus.failed, micProblem: DeviceProblem.micFailed));
    }
  }

  // ── full screen (a click is required: the browser refuses it otherwise) ─────────────────────────────────────────

  Future<void> _enterFullscreen() async {
    _set((s) => s.copyWith(fullscreen: StepStatus.working, fullscreenProblem: null));
    final ok = await proctorEnterFullscreen();
    _set((s) => ok
        ? s.copyWith(fullscreen: StepStatus.ok)
        : s.copyWith(fullscreen: StepStatus.failed, fullscreenProblem: DeviceProblem.fullscreenRefused));
  }

  // ── the server ──────────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _start() async {
    if (!_s.canStart) return;
    _set((s) => s.copyWith(sending: true, serverMissing: const []));
    final id = await DeviceIdService.instance.id();
    final faceRan = _needs.face && _s.face == FaceCheck.ready;
    final r = await _api.deviceCheck(
      widget.examId,
      deviceCheckBody(
        platform: kIsWeb ? 'web' : 'mobile',
        deviceId: id,
        cameraOk: !_needs.camera || _s.camera == StepStatus.ok,
        micOk: !_needs.mic || _s.mic == StepStatus.ok,
        levelDb: _needs.mic ? _hold.peakDb : null,
        faceOk: faceRan ? true : null,
        faceCount: faceRan ? _s.faces : null,
        fullscreen: _needs.fullscreen ? _s.fullscreen == StepStatus.ok : null,
      ),
    );
    if (_disposed || !mounted) return;
    final reply = DeviceCheckReply.of(r);
    if (reply.ok) {
      final token = DeviceCheckPass(
        reply.token!,
        expiresIn: reply.expiresIn,
        calibration: _calibration,
        startPhoto: _startPhoto,
        faceUnavailable: _needs.face && _s.face == FaceCheck.unavailable,
      );
      await _release();
      if (mounted) Navigator.of(context).pop(token);
      return;
    }
    _set((s) => s.copyWith(
          sending: false,
          serverMissing: reply.missing,
          camera: reply.missing.contains('camera') ? StepStatus.failed : s.camera,
          cameraProblem: reply.missing.contains('camera') ? (s.cameraProblem ?? DeviceProblem.cameraInUse) : s.cameraProblem,
          mic: reply.missing.contains('mic') ? StepStatus.failed : s.mic,
          micProblem: reply.missing.contains('mic') ? (s.micProblem ?? DeviceProblem.micFailed) : s.micProblem,
        ));
    showAppNotice(proctorCodeText(r.code, r.detail) ?? engineFailText(r), error: true);
  }

  Future<void> _release() async {
    await _stopFace();
    await _micSub?.cancel();
    _micSub = null;
    await _mic?.stop();
    await _camera?.dispose();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_stopFace());
    _micSub?.cancel();
    _mic?.stop();
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BasePage(
        key: const ValueKey('exam.device_check'),
        appBar: AppHeader(title: dcw('dc_title')),
        child: DeviceCheckBody(
          state: _s,
          cameraPreview: _s.camera == StepStatus.ok || _s.camera == StepStatus.working ? _camera?.preview() : null,
          web: kIsWeb,
          photos: widget.photos,
          onRetryCamera: _startCamera,
          onRetryMic: _startMic,
          onSettings: kIsWeb ? null : () => proctorOpenSettings(),
          onEnterFullscreen: _enterFullscreen,
          onStart: _start,
          onBack: () => Navigator.of(context).maybePop(),
        ),
      );
}
