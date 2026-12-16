// The device check before a hall exam (PROCTOR_PLAN B6): which steps the exam needs, how each one passes, what
// "start" waits for, the problems in plain words and the words themselves. Pure: no camera, no widgets.
//
// Steps: permissions -> camera -> microphone -> (web) full screen. An accommodation exemption from the server
// removes its step, so a student who may not use a camera is never asked for one. "Start" stays off until every
// required step is OK.
//
// The face (PROCTOR_PLAN C4) is part of the camera step, not a step of its own: once the picture runs, exactly one
// face, "look at the screen" -> the neutral pose (calibration) -> the start photo when the exam takes photos. A
// device whose face check cannot run (phones today, a model that did not load) is told so honestly and is NOT
// held back: the sitting sends `proctoring_unavailable` and the teacher sees it.
//
// The phone (COMPANION plan §3.1, §3.2): on a computer, a camera or microphone that cannot work here (none, an
// insecure page, or in use / blocked twice) offers the phone instead. Once the phone is the camera / microphone the
// step passes on the phone's picture / sound, and "start" also waits for a good link to it (round trip under 800 ms).
import 'dart:typed_data';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart' show CompanionFeed;
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion.dart' show engineHasCompanion;
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion_link.dart' show PhoneLinkHealth;
import 'package:flutter_education_app/features/exams/proctor/face/face_logic.dart' show FaceCalibration;
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart' show DeviceCheckToken;
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';

enum DeviceStep { permissions, camera, mic, fullscreen }

enum StepStatus { waiting, working, ok, failed, skipped }

/// What the exam asks of this device (from `proctoring_brief`, minus what the server exempted).
class DeviceNeeds {
  const DeviceNeeds({this.camera = false, this.mic = false, this.fullscreen = false, this.face = false});

  final bool camera;
  final bool mic;
  final bool fullscreen;

  /// The camera step also checks the face (one face, the neutral pose); only with [camera].
  final bool face;

  /// [exempt]: the sensors the server excuses this student from (`camera`, `mic`, `fullscreen`). Full screen is a
  /// browser step only: a phone never asks for it. [face]: run the face part of the camera step.
  factory DeviceNeeds.of(ProctorBrief brief, {Set<String> exempt = const {}, bool web = false, bool face = false}) {
    final camera = brief.camera && !exempt.contains('camera');
    return DeviceNeeds(
      camera: camera,
      mic: brief.mic && !exempt.contains('mic'),
      fullscreen: web && brief.fullscreen && !exempt.contains('fullscreen'),
      face: face && camera,
    );
  }

  bool get any => camera || mic || fullscreen;

  /// The sensors the server was exempted from, as steps (shown as "not needed for you").
  bool needs(DeviceStep s) => switch (s) {
        DeviceStep.permissions => camera || mic,
        DeviceStep.camera => camera,
        DeviceStep.mic => mic,
        DeviceStep.fullscreen => fullscreen,
      };

  /// The required steps in order.
  List<DeviceStep> get steps => [for (final s in DeviceStep.values) if (needs(s)) s];
}

/// A problem the student can act on.
enum DeviceProblem {
  cameraDenied,
  cameraBlocked,
  cameraNone,
  cameraInUse,
  cameraInsecure,
  cameraEnded,
  micDenied,
  micBlocked,
  micNone,
  micFailed,
  fullscreenRefused,
}

DeviceProblem cameraProblemOf(ProctorCameraIssue i) => switch (i) {
      ProctorCameraIssue.denied => DeviceProblem.cameraDenied,
      ProctorCameraIssue.blocked => DeviceProblem.cameraBlocked,
      ProctorCameraIssue.noCamera => DeviceProblem.cameraNone,
      ProctorCameraIssue.unsupported => DeviceProblem.cameraInsecure,
      ProctorCameraIssue.inUse => DeviceProblem.cameraInUse,
    };

DeviceProblem micProblemOf(ProctorMicIssue i) => switch (i) {
      ProctorMicIssue.denied => DeviceProblem.micDenied,
      ProctorMicIssue.blocked => DeviceProblem.micBlocked,
      ProctorMicIssue.noMic => DeviceProblem.micNone,
      ProctorMicIssue.failed => DeviceProblem.micFailed,
    };

/// A refusal "for good": only the phone's or the browser's settings can lift it, so the fix says where to go.
bool problemNeedsSettings(DeviceProblem p) => p == DeviceProblem.cameraBlocked || p == DeviceProblem.micBlocked;

/// A problem trying again cannot fix on this device.
bool problemIsFinal(DeviceProblem p) => p == DeviceProblem.cameraNone || p == DeviceProblem.cameraInsecure || p == DeviceProblem.micNone;

// ── the phone instead (choice B) ──────────────────────────────────────────────────────────────────────────────────

/// The kill switch of the phone in the exam hall.
const String kExamCompanionFeatureKey = 'exam.proctor.companion';

/// Offer the phone at all: a computer (never a phone), an engine that knows the companion, an exam that allows it and
/// the switch on.
bool phoneOfferedFor(ProctorBrief brief, {required bool onPhone, List<String> disabled = const []}) =>
    !onPhone && engineHasCompanion(brief: brief) && brief.companion && !disabled.contains(kExamCompanionFeatureKey);

/// Tries of the same sensor that end in a problem the phone can stand in for after the second time.
const int kPhoneOfferAfterTries = 2;

bool _cameraWantsPhone(DeviceCheckState s) {
  if (!s.needs.camera || s.camera != StepStatus.failed) return false;
  final p = s.cameraProblem;
  if (s.cameraViaPhone) return p == DeviceProblem.cameraEnded;
  if (p == DeviceProblem.cameraNone || p == DeviceProblem.cameraInsecure) return true;
  return (p == DeviceProblem.cameraInUse || p == DeviceProblem.cameraBlocked) && s.cameraTries >= kPhoneOfferAfterTries;
}

bool _micWantsPhone(DeviceCheckState s) {
  if (!s.needs.mic || s.mic != StepStatus.failed) return false;
  final p = s.micProblem;
  if (s.micViaPhone) return p == DeviceProblem.micFailed;
  // Missing, refused ("not allowed") or blocked: this computer will not give a microphone without a trip to the
  // settings, so the phone is offered at once (plan §3.1).
  if (p == DeviceProblem.micNone || p == DeviceProblem.micDenied || p == DeviceProblem.micBlocked) return true;
  return p == DeviceProblem.micFailed && s.micTries >= kPhoneOfferAfterTries;
}

/// What one tap on the choice card asks the phone for: what [phoneChoiceFor] offers, plus the other sensor when it
/// failed here too (camera and microphone when both fail), never a sensor that works or is still being checked.
(bool, bool) phoneSourcesFor(DeviceCheckState s) {
  final (cam, mic) = phoneChoiceFor(s);
  if (!cam && !mic) return (false, false);
  final camFailed = s.needs.camera && s.camera == StepStatus.failed && !s.cameraViaPhone;
  final micFailed = s.needs.mic && s.mic == StepStatus.failed && !s.micViaPhone;
  return (cam || camFailed, mic || micFailed);
}

/// Which sensors the choice card offers the phone for; (false, false) hides it.
(bool, bool) phoneChoiceFor(DeviceCheckState s) => (_cameraWantsPhone(s), _micWantsPhone(s));

/// The microphone step: the level must stay above [floorDb] for [holdMs] in total while the student reads the
/// sentence. Latched: once passed it stays passed.
class MicHold {
  MicHold({this.floorDb = -45, this.holdMs = 1000});

  final double floorDb;
  final int holdMs;
  int _aboveMs = 0;
  DateTime? _last;
  double _peakDb = -90;
  bool _passed = false;

  bool get passed => _passed;
  double get peakDb => _peakDb;

  /// Fraction of the hold already heard (0...1), for a caption.
  double get progress => _passed ? 1 : (_aboveMs / holdMs).clamp(0.0, 1.0);

  /// Feeds one sample taken at [now]; true once the hold is reached.
  bool add(double db, DateTime now) {
    final last = _last;
    _last = now;
    if (db > _peakDb) _peakDb = db;
    if (db > floorDb && last != null) {
      final dt = now.difference(last).inMilliseconds;
      _aboveMs += dt.clamp(0, 250);
    }
    if (_aboveMs >= holdMs) _passed = true;
    return _passed;
  }
}

/// The face part of the camera step.
enum FaceCheck {
  /// The face model is loading (a ~6 MB download the first time on the web).
  loading,

  /// The picture shows no face.
  noFace,

  /// The picture shows two faces or more.
  manyFaces,

  /// Exactly one face: "look at the screen" while the neutral pose is measured.
  look,

  /// One face and the neutral pose: passed.
  ready,

  /// No face check on this device (phones today) or the model did not load: told honestly, never blocking.
  unavailable,
}

/// The face part of the camera step from one detection's face count (before the pose is taken).
FaceCheck faceCheckOf(int faces) => faces <= 0 ? FaceCheck.noFace : (faces == 1 ? FaceCheck.look : FaceCheck.manyFaces);

/// The face part lets "start" on: passed, or honestly not available here.
bool facePasses(FaceCheck f) => f == FaceCheck.ready || f == FaceCheck.unavailable;

/// What the device check hands back: the server's token (the old return shape, so every caller keeps working) plus
/// the neutral pose for the sitting's looking-away rule and the start photo (JPEG) to upload once the attempt exists.
class DeviceCheckPass extends DeviceCheckToken {
  DeviceCheckPass(super.token,
      {required super.expiresIn,
      super.receivedAt,
      this.calibration,
      this.startPhoto,
      this.faceUnavailable = false,
      this.companion,
      this.companionLinkId,
      this.cameraViaCompanion = false,
      this.micViaCompanion = false});

  /// Null: no face check ran (or it was not available).
  final FaceCalibration? calibration;

  /// The start photo; null when the exam takes no photos or no frame came.
  final Uint8List? startPhoto;

  /// The device cannot check faces (the sitting will say `proctoring_unavailable` itself).
  final bool faceUnavailable;

  /// The phone's link, still open (an `ExamCompanionSession`): the sitting builds its camera / microphone on it,
  /// sends [companionLinkId] at the start and ends it when the sitting ends. Null: this device's own sensors.
  final CompanionFeed? companion;
  final int? companionLinkId;
  final bool cameraViaCompanion;
  final bool micViaCompanion;

  bool get viaCompanion => companion != null && companionLinkId != null && (cameraViaCompanion || micViaCompanion);
}

/// The whole check as plain values (what the body draws and what "start" reads).
class DeviceCheckState {
  const DeviceCheckState({
    this.needs = const DeviceNeeds(),
    this.camera = StepStatus.waiting,
    this.mic = StepStatus.waiting,
    this.fullscreen = StepStatus.waiting,
    this.cameraProblem,
    this.micProblem,
    this.fullscreenProblem,
    this.level = 0,
    this.heardProgress = 0,
    this.sending = false,
    this.serverMissing = const [],
    this.face = FaceCheck.loading,
    this.faces,
    this.cameraTries = 0,
    this.micTries = 0,
    this.cameraViaPhone = false,
    this.micViaPhone = false,
    this.phoneLink = PhoneLinkHealth.waiting,
    this.phoneRttMs,
  });

  final DeviceNeeds needs;
  final StepStatus camera, mic, fullscreen;
  final DeviceProblem? cameraProblem, micProblem, fullscreenProblem;

  /// The live microphone level 0...1 and how much of the 1 s the student has been heard.
  final double level;
  final double heardProgress;

  /// `POST device-check` is in flight.
  final bool sending;

  /// `device_check_failed.missing` from the server (`camera`, `mic`, `face`).
  final List<String> serverMissing;

  /// The face part of the camera step (only read when [DeviceNeeds.face]) and the last face count seen.
  final FaceCheck face;
  final int? faces;

  /// How many times this device's camera / microphone failed (the choice card waits for the second in-use / blocked).
  final int cameraTries, micTries;

  /// The phone is the camera / microphone, and how its link stands.
  final bool cameraViaPhone, micViaPhone;
  final PhoneLinkHealth phoneLink;
  final int? phoneRttMs;

  bool get usesPhone => cameraViaPhone || micViaPhone;

  /// The phone's link lets "start" on (nothing to wait for when the phone is not used).
  bool get phoneReady => !usesPhone || phoneLink == PhoneLinkHealth.good;

  DeviceCheckState copyWith({
    StepStatus? camera,
    StepStatus? mic,
    StepStatus? fullscreen,
    Object? cameraProblem = _keep,
    Object? micProblem = _keep,
    Object? fullscreenProblem = _keep,
    double? level,
    double? heardProgress,
    bool? sending,
    List<String>? serverMissing,
    FaceCheck? face,
    Object? faces = _keep,
    int? cameraTries,
    int? micTries,
    bool? cameraViaPhone,
    bool? micViaPhone,
    PhoneLinkHealth? phoneLink,
    Object? phoneRttMs = _keep,
  }) =>
      DeviceCheckState(
        needs: needs,
        camera: camera ?? this.camera,
        mic: mic ?? this.mic,
        fullscreen: fullscreen ?? this.fullscreen,
        cameraProblem: identical(cameraProblem, _keep) ? this.cameraProblem : cameraProblem as DeviceProblem?,
        micProblem: identical(micProblem, _keep) ? this.micProblem : micProblem as DeviceProblem?,
        fullscreenProblem: identical(fullscreenProblem, _keep) ? this.fullscreenProblem : fullscreenProblem as DeviceProblem?,
        level: level ?? this.level,
        heardProgress: heardProgress ?? this.heardProgress,
        sending: sending ?? this.sending,
        serverMissing: serverMissing ?? this.serverMissing,
        face: face ?? this.face,
        faces: identical(faces, _keep) ? this.faces : faces as int?,
        cameraTries: cameraTries ?? this.cameraTries,
        micTries: micTries ?? this.micTries,
        cameraViaPhone: cameraViaPhone ?? this.cameraViaPhone,
        micViaPhone: micViaPhone ?? this.micViaPhone,
        phoneLink: phoneLink ?? this.phoneLink,
        phoneRttMs: identical(phoneRttMs, _keep) ? this.phoneRttMs : phoneRttMs as int?,
      );

  static const Object _keep = Object();

  /// The status of one step: a step the exam does not need is `skipped`.
  StepStatus statusOf(DeviceStep s) {
    if (!needs.needs(s)) return StepStatus.skipped;
    return switch (s) {
      DeviceStep.camera => camera,
      DeviceStep.mic => mic,
      DeviceStep.fullscreen => fullscreen,
      DeviceStep.permissions => permissions,
    };
  }

  /// The permissions step is the camera's and the microphone's "may I" together: OK once every needed sensor got
  /// past it, failed when one was refused, working while either is being asked.
  StepStatus get permissions {
    if (!needs.needs(DeviceStep.permissions)) return StepStatus.skipped;
    final refused = (needs.camera && _refused(cameraProblem)) || (needs.mic && _refused(micProblem));
    if (refused) return StepStatus.failed;
    final cam = !needs.camera || camera == StepStatus.ok || camera == StepStatus.failed;
    final mi = !needs.mic || mic == StepStatus.ok || mic == StepStatus.failed;
    if (cam && mi) return StepStatus.ok;
    if (camera == StepStatus.waiting && mic == StepStatus.waiting) return StepStatus.waiting;
    return StepStatus.working;
  }

  static bool _refused(DeviceProblem? p) =>
      p == DeviceProblem.cameraDenied || p == DeviceProblem.cameraBlocked || p == DeviceProblem.micDenied || p == DeviceProblem.micBlocked;

  /// Every required step passed: "start" may turn on.
  bool get allPassed {
    for (final s in needs.steps) {
      if (s == DeviceStep.permissions) continue; // decided by the sensors themselves
      if (statusOf(s) != StepStatus.ok) return false;
    }
    return faceDone && phoneReady;
  }

  /// The face part passed, is not available here (never blocking), or is not asked.
  bool get faceDone => !needs.face || facePasses(face);

  bool get canStart => allPassed && !sending;

  /// What is still missing, as the server names it (`camera`, `mic`, `face`): the steps not OK.
  List<String> get missing => [
        if (needs.camera && camera != StepStatus.ok) 'camera',
        if (needs.camera && camera == StepStatus.ok && !faceDone) 'face',
        if (needs.mic && mic != StepStatus.ok) 'mic',
      ];

  /// The first step not yet OK (the one to work on), or null when all passed; the camera while its face part waits.
  DeviceStep? get current {
    for (final s in needs.steps) {
      if (s == DeviceStep.permissions) continue;
      if (statusOf(s) != StepStatus.ok) return s;
      if (s == DeviceStep.camera && !faceDone) return s;
    }
    return null;
  }
}

// ── the words ────────────────────────────────────────────────────────────────────────────────────────────────────

/// Every sentence of the device check: key -> (Arabic, English). The sidecar `_proctor_strings/B6.json` is generated
/// from this map, so the screen and the strings file cannot drift.
const Map<String, (String, String)> kDeviceCheckWords = {
  'dc_title': ('فحص الجهاز قبل الاختبار', 'Device check before the exam'),
  'dc_sub': ('نتأكد إن الكاميرا والميكروفون شغّالين قبل ما تبدأ.', 'We make sure your camera and microphone work before you start.'),
  'dc_step_permissions': ('اسمح بالأذونات', 'Allow permissions'),
  'dc_step_camera': ('الكاميرا', 'Camera'),
  'dc_step_mic': ('الميكروفون', 'Microphone'),
  'dc_step_fullscreen': ('ملء الشاشة', 'Full screen'),
  'dc_st_waiting': ('ينتظر دوره', 'Waiting'),
  'dc_st_working': ('نفحص الحين…', 'Checking…'),
  'dc_st_ok': ('جاهز', 'Ready'),
  'dc_st_failed': ('ما نجح', 'Did not pass'),
  'dc_st_skipped': ('مو مطلوب منك', 'Not needed for you'),
  'dc_cam_hint': ('لازم يبان وجهك في الصورة وتكون الإضاءة كافية.', 'Your face should be in view with enough light.'),
  'dc_cam_live': ('الكاميرا شغّالة', 'The camera is working'),
  'dc_cam_wait': ('نشغّل الكاميرا…', 'Starting the camera…'),
  'dc_mic_hint': ('اقرأ الجملة اللي تحت بصوتك العادي لين يتحرك المؤشر.', 'Read the sentence below in your normal voice until the bar moves.'),
  'dc_mic_sentence': ('أؤدي هذا الاختبار بنفسي وبأمانة.', 'I am taking this exam myself and honestly.'),
  'dc_mic_level': ('مستوى الصوت', 'Sound level'),
  'dc_mic_heard': ('سمعناك زين', 'We hear you well'),
  'dc_mic_silent': ('ما سمعنا صوت للحين', 'We have not heard you yet'),
  'dc_mic_wait': ('نشغّل الميكروفون…', 'Starting the microphone…'),
  'dc_fs_hint': ('الاختبار بيكون في وضع ملء الشاشة. اضغط الزر وبعدين اسمح للمتصفح.', 'The exam runs in full screen. Press the button, then allow the browser.'),
  'dc_fs_button': ('ادخل ملء الشاشة', 'Enter full screen'),
  'dc_fs_on': ('أنت في وضع ملء الشاشة', 'You are in full screen'),
  'dc_retry': ('جرّب مرة ثانية', 'Try again'),
  'dc_settings': ('افتح الإعدادات', 'Open settings'),
  'dc_start': ('ابدأ الاختبار', 'Start the exam'),
  'dc_start_locked': ('الزر يشتغل بعد ما تنجح كل الخطوات المطلوبة.', 'The button turns on when every required step passes.'),
  'dc_sending': ('نتحقق من الجهاز…', 'Verifying your device…'),
  'dc_back': ('ارجع', 'Back'),
  'dc_p_cam_denied': ('ما سمحت بالكاميرا', 'Camera access is off'),
  'dc_f_cam_denied': ('اسمح باستخدام الكاميرا لما ينسألك، وبعدين جرّب مرة ثانية.', 'Allow the camera when you are asked, then try again.'),
  'dc_p_cam_blocked': ('الكاميرا محظورة', 'The camera is blocked'),
  'dc_f_cam_blocked_web': ('اضغط رمز القفل جنب عنوان الصفحة واسمح بالكاميرا لهالموقع، وبعدين جرّب مرة ثانية.', 'Tap the lock next to the page address, allow the camera for this site, then try again.'),
  'dc_f_cam_blocked_app': ('افتح الإعدادات وبعدها أذونات التطبيق وفعّل الكاميرا، وارجع جرّب مرة ثانية.', 'Open Settings, then the app permissions, turn the camera on, then come back and try again.'),
  'dc_p_cam_none': ('ما فيه كاميرا', 'No camera found'),
  'dc_f_cam_none': ('ما لقينا كاميرا في هالجهاز. وصّل كاميرا أو استخدم جهاز ثاني.', 'We found no camera on this device. Plug one in or use another device.'),
  'dc_p_cam_inuse': ('الكاميرا مستخدمة', 'The camera is in use'),
  'dc_f_cam_inuse': ('فيه تطبيق ثاني أو نافذة ثانية تستخدمها. سكّره وجرّب مرة ثانية.', 'Another app or tab is using it. Close it, then try again.'),
  'dc_p_insecure': ('المتصفح ما يسمح بالكاميرا هنا', 'The browser does not offer the camera here'),
  'dc_f_insecure': ('افتح الصفحة عن طريق https في متصفح حديث مثل Chrome أو Safari أو Edge.', 'Open the page over https in a current browser such as Chrome, Safari or Edge.'),
  'dc_p_cam_ended': ('وقفت الكاميرا', 'The camera stopped'),
  'dc_f_cam_ended': ('الكاميرا انفصلت أو أخذها تطبيق ثاني. شغّلها من جديد.', 'The camera was unplugged or taken by another app. Start it again.'),
  'dc_p_mic_denied': ('ما سمحت بالميكروفون', 'Microphone access is off'),
  'dc_f_mic_denied': ('اسمح باستخدام الميكروفون لما ينسألك، وبعدين جرّب مرة ثانية.', 'Allow the microphone when you are asked, then try again.'),
  'dc_p_mic_blocked': ('الميكروفون محظور', 'The microphone is blocked'),
  'dc_f_mic_blocked_web': ('اضغط رمز القفل جنب عنوان الصفحة واسمح بالميكروفون لهالموقع، وبعدين جرّب مرة ثانية.', 'Tap the lock next to the page address, allow the microphone for this site, then try again.'),
  'dc_f_mic_blocked_app': ('افتح الإعدادات وبعدها أذونات التطبيق وفعّل الميكروفون، وارجع جرّب مرة ثانية.', 'Open Settings, then the app permissions, turn the microphone on, then come back and try again.'),
  'dc_p_mic_none': ('ما فيه ميكروفون', 'No microphone found'),
  'dc_f_mic_none': ('ما لقينا ميكروفون في هالجهاز. وصّل واحد أو استخدم جهاز ثاني.', 'We found no microphone on this device. Plug one in or use another device.'),
  'dc_p_mic_failed': ('ما قدرنا نشغّل الميكروفون', 'The microphone could not start'),
  'dc_f_mic_failed': ('يمكن فيه تطبيق ثاني يستخدمه، مثل مكالمة. سكّره وجرّب مرة ثانية.', 'Another app may be using it, a call for example. Close it, then try again.'),
  'dc_p_fs_refused': ('ما قدرنا نفتح ملء الشاشة', 'Full screen did not start'),
  'dc_f_fs_refused': ('اسمح للمتصفح بملء الشاشة، وبعدين اضغط الزر مرة ثانية.', 'Let the browser use full screen, then press the button again.'),
  'dc_rules_title': ('وش اللي ينسجّل ووش اللي ما ينسجّل', 'What is recorded and what is not'),
  'dc_rec_title': ('ينسجّل', 'Recorded'),
  'dc_rec_leave': ('طلعتك من صفحة الاختبار وكم غبت.', 'When you leave the exam page, and for how long.'),
  'dc_rec_sensor': ('إذا وقفت الكاميرا أو الميكروفون وقت الاختبار.', 'A camera or microphone that stops during the exam.'),
  'dc_rec_photos': ('صور صغيرة إذا صارت مخالفة، ما يشوفها إلا معلّم الاختبار.', 'Small photos when a rule is broken, seen only by the exam teacher.'),
  'dc_not_title': ('ما ينسجّل', 'Not recorded'),
  'dc_not_audio': ('ما ينحفظ أي صوت: نقيس مستواه بس على جهازك.', 'No audio is saved: only its level is measured on your device.'),
  'dc_not_video': ('ما ينسجّل لك فيديو.', 'No video of you is recorded.'),
  'dc_not_screen': ('ما ينحفظ محتوى شاشتك ولا اللي تفتحه برّا الاختبار.', 'Your screen and what you open outside the exam are not saved.'),
  // the face part of the camera step (C4)
  'dc_face_title': ('فحص الوجه', 'Face check'),
  'dc_face_loading': ('نجهّز فحص الوجه…', 'Preparing the face check…'),
  'dc_face_loading_sub': ('ينزل مرة وحدة وممكن ياخذ لحظات.', 'It downloads once and may take a moment.'),
  'dc_face_none': ('ما نشوف وجهك. اجلس قدام الكاميرا في مكان فيه إضاءة.', 'We cannot see your face. Sit in front of the camera in good light.'),
  'dc_face_many': ('نشوف أكثر من وجه. لازم تكون لحالك قدام الكاميرا.', 'We see more than one face. Only you may be in view.'),
  'dc_face_look': ('طالع الشاشة لحظة…', 'Look at the screen for a moment…'),
  'dc_face_ready': ('وجهك باين وجاهز', 'Your face is in view and ready'),
  'dc_face_unavailable': ('فحص الوجه مو متاح على هذا الجهاز؛ الاختبار يكمل ومعلمك بيوصله خبر.',
      'Face checking is not available on this device; the exam continues and your teacher is told.'),
  'dc_face_photo': ('بنحفظ صورة وحدة في البداية، ما يشوفها إلا معلم الاختبار.', 'One start photo is kept, seen only by the exam teacher.'),
  // the phone instead (COMPANION K10)
  'dc_use_phone_instead': ('استخدم هاتفك بدلًا من ذلك', 'Use your phone instead'),
  'dc_phone_title': ('هاتفك', 'Your phone'),
  'dc_phone_cam': ('الكاميرا: هاتفك', 'Camera: your phone'),
  'dc_phone_mic': ('الميكروفون: هاتفك', 'Microphone: your phone'),
  'dc_phone_place': ('ضع الهاتف بجوار الشاشة بحيث يظهر وجهك.', 'Stand the phone next to the screen so your face is in view.'),
  'dc_phone_waiting': ('جارٍ التحقق من الاتصال بهاتفك…', 'Checking the connection to your phone…'),
  'dc_phone_good': ('الاتصال بهاتفك جيد', 'The connection to your phone is good'),
  'dc_phone_slow': ('الاتصال بهاتفك بطيء. قرّب الهاتف والجهاز من الراوتر أو استخدم شبكة أفضل.',
      'The connection to your phone is slow. Move both closer to the router or use a better network.'),
  'dc_phone_lost': ('جارٍ إعادة الاتصال بهاتفك… أبقِ صفحة الهاتف مفتوحة.', 'Reconnecting to your phone… Keep the page open on the phone.'),
  'dc_phone_ended': ('انتهى ربط هاتفك. اربطه من جديد للمتابعة.', 'The link to your phone ended. Link it again to carry on.'),
  'dc_phone_rtt': ('زمن الاستجابة', 'Round trip'),
  'dc_phone_stop': ('إيقاف استخدام الهاتف', 'Stop using my phone'),
  'dc_phone_another': ('اربط هاتفًا آخر', 'Link another phone'),
  'dc_phone_not_connected': ('لم يعد هاتفك متصلًا بالاختبار. تأكد أن صفحة الهاتف مفتوحة ثم أعد المحاولة.',
      'Your phone is no longer connected to the exam. Make sure the page is open on the phone, then try again.'),
};

String dcw(String key) {
  final w = kDeviceCheckWords[key];
  return w == null ? key : t(w.$1, w.$2);
}

/// One problem as (title, fix) in the student's language; [web] picks the browser or phone fix for a blocked sensor.
(String, String) deviceProblemText(DeviceProblem p, {required bool web}) => switch (p) {
      DeviceProblem.cameraDenied => (dcw('dc_p_cam_denied'), dcw('dc_f_cam_denied')),
      DeviceProblem.cameraBlocked => (dcw('dc_p_cam_blocked'), dcw(web ? 'dc_f_cam_blocked_web' : 'dc_f_cam_blocked_app')),
      DeviceProblem.cameraNone => (dcw('dc_p_cam_none'), dcw('dc_f_cam_none')),
      DeviceProblem.cameraInUse => (dcw('dc_p_cam_inuse'), dcw('dc_f_cam_inuse')),
      DeviceProblem.cameraInsecure => (dcw('dc_p_insecure'), dcw('dc_f_insecure')),
      DeviceProblem.cameraEnded => (dcw('dc_p_cam_ended'), dcw('dc_f_cam_ended')),
      DeviceProblem.micDenied => (dcw('dc_p_mic_denied'), dcw('dc_f_mic_denied')),
      DeviceProblem.micBlocked => (dcw('dc_p_mic_blocked'), dcw(web ? 'dc_f_mic_blocked_web' : 'dc_f_mic_blocked_app')),
      DeviceProblem.micNone => (dcw('dc_p_mic_none'), dcw('dc_f_mic_none')),
      DeviceProblem.micFailed => (dcw('dc_p_mic_failed'), dcw('dc_f_mic_failed')),
      DeviceProblem.fullscreenRefused => (dcw('dc_p_fs_refused'), dcw('dc_f_fs_refused')),
    };
