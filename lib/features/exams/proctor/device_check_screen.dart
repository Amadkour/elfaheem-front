// The device check screen (PROCTOR_PLAN B6): permissions -> camera -> microphone -> (web) full screen -> one
// `POST device-check`, then it pops with the short-lived [DeviceCheckToken]. "Start" stays off until every required
// step passes; an exemption from the server removes its step. All the words and rules are in device_check.dart, the
// drawing in device_check_parts.dart; this file only owns the camera, the microphone and the server call.
import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show engineFailText;
import 'package:flutter_education_app/features/exams/proctor/device_check.dart';
import 'package:flutter_education_app/features/exams/proctor/device_check_parts.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart' show proctorCodeText;
import 'package:flutter_education_app/utils/widget/base_page.dart';

class DeviceCheckScreen extends StatefulWidget {
  const DeviceCheckScreen({
    super.key,
    required this.examId,
    required this.brief,
    this.exempt = const {},
    this.photos = false,
    this.api,
    this.cameraFactory,
    this.micFactory,
  });

  final int examId;
  final ProctorBrief brief;

  /// Sensors the server excuses this student from (`camera`, `mic`, `fullscreen`).
  final Set<String> exempt;

  /// The exam takes evidence photos (said in the rules list).
  final bool photos;

  /// Tests hand fakes; the app uses the real ones.
  final ProctorApi? api;
  final ProctorCamera Function()? cameraFactory;
  final ProctorMic Function()? micFactory;

  /// Opens the check; resolves with the token, or null when the student went back.
  static Future<DeviceCheckToken?> open(BuildContext context,
          {required int examId, required ProctorBrief brief, Set<String> exempt = const {}, bool photos = false}) =>
      Navigator.of(context).push<DeviceCheckToken>(MaterialPageRoute(
        settings: const RouteSettings(name: '/exam_device_check'),
        builder: (_) => DeviceCheckScreen(examId: examId, brief: brief, exempt: exempt, photos: photos),
      ));

  @override
  State<DeviceCheckScreen> createState() => _DeviceCheckScreenState();
}

class _DeviceCheckScreenState extends State<DeviceCheckScreen> {
  late final DeviceNeeds _needs = DeviceNeeds.of(widget.brief, exempt: widget.exempt, web: kIsWeb);
  late DeviceCheckState _s = DeviceCheckState(needs: _needs);
  late final ProctorApi _api = widget.api ?? ProctorApi();
  ProctorCamera? _camera;
  ProctorMic? _mic;
  StreamSubscription<MicSample>? _micSub;
  MicHold _hold = MicHold();
  bool _disposed = false;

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
    await _camera?.dispose();
    _camera = null;
    _set((s) => s.copyWith(camera: StepStatus.working, cameraProblem: null, serverMissing: const []));
    final cam = (widget.cameraFactory ?? createProctorCamera)();
    _camera = cam;
    try {
      await cam.open();
      if (_disposed) return;
      cam.onEnded = () => _set((s) => s.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraEnded));
      _set((s) => s.copyWith(camera: StepStatus.ok));
    } on ProctorCameraException catch (e) {
      _set((s) => s.copyWith(camera: StepStatus.failed, cameraProblem: cameraProblemOf(e.issue)));
    } catch (_) {
      _set((s) => s.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraInUse));
    }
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
    final r = await _api.deviceCheck(
      widget.examId,
      deviceCheckBody(
        platform: kIsWeb ? 'web' : 'mobile',
        deviceId: id,
        cameraOk: !_needs.camera || _s.camera == StepStatus.ok,
        micOk: !_needs.mic || _s.mic == StepStatus.ok,
        levelDb: _needs.mic ? _hold.peakDb : null,
        fullscreen: _needs.fullscreen ? _s.fullscreen == StepStatus.ok : null,
      ),
    );
    if (_disposed || !mounted) return;
    final reply = DeviceCheckReply.of(r);
    if (reply.ok) {
      final token = DeviceCheckToken(reply.token!, expiresIn: reply.expiresIn);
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
    await _micSub?.cancel();
    _micSub = null;
    await _mic?.stop();
    await _camera?.dispose();
  }

  @override
  void dispose() {
    _disposed = true;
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
