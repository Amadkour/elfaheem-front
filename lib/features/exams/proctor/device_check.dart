// The device check before a hall exam (PROCTOR_PLAN B6): which steps the exam needs, how each one passes, what
// "start" waits for, the problems in plain words and the words themselves. Pure: no camera, no widgets.
//
// Steps: permissions -> camera -> microphone -> (web) full screen. An accommodation exemption from the server
// removes its step, so a student who may not use a camera is never asked for one. "Start" stays off until every
// required step is OK.
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';

enum DeviceStep { permissions, camera, mic, fullscreen }

enum StepStatus { waiting, working, ok, failed, skipped }

/// What the exam asks of this device (from `proctoring_brief`, minus what the server exempted).
class DeviceNeeds {
  const DeviceNeeds({this.camera = false, this.mic = false, this.fullscreen = false});

  final bool camera;
  final bool mic;
  final bool fullscreen;

  /// [exempt]: the sensors the server excuses this student from (`camera`, `mic`, `fullscreen`). Full screen is a
  /// browser step only: a phone never asks for it.
  factory DeviceNeeds.of(ProctorBrief brief, {Set<String> exempt = const {}, bool web = false}) => DeviceNeeds(
        camera: brief.camera && !exempt.contains('camera'),
        mic: brief.mic && !exempt.contains('mic'),
        fullscreen: web && brief.fullscreen && !exempt.contains('fullscreen'),
      );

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
    return true;
  }

  bool get canStart => allPassed && !sending;

  /// What is still missing, as the server names it (`camera`, `mic`): the steps not OK.
  List<String> get missing => [
        if (needs.camera && camera != StepStatus.ok) 'camera',
        if (needs.mic && mic != StepStatus.ok) 'mic',
      ];

  /// The first step not yet OK (the one to work on), or null when all passed.
  DeviceStep? get current {
    for (final s in needs.steps) {
      if (s == DeviceStep.permissions) continue;
      if (statusOf(s) != StepStatus.ok) return s;
    }
    return null;
  }
}

// ── the words ────────────────────────────────────────────────────────────────────────────────────────────────────

/// Every sentence of the device check: key -> (Arabic, English). The sidecar `_proctor_strings/B6.json` is generated
/// from this map, so the screen and the strings file cannot drift.
const Map<String, (String, String)> kDeviceCheckWords = {
  'dc_title': ('فحص الجهاز قبل الاختبار', 'Device check before the exam'),
  'dc_sub': ('نتأكد أن الكاميرا والميكروفون يعملان قبل أن تبدأ.', 'We make sure your camera and microphone work before you start.'),
  'dc_step_permissions': ('السماح بالأذونات', 'Allow permissions'),
  'dc_step_camera': ('الكاميرا', 'Camera'),
  'dc_step_mic': ('الميكروفون', 'Microphone'),
  'dc_step_fullscreen': ('ملء الشاشة', 'Full screen'),
  'dc_st_waiting': ('بانتظار دوره', 'Waiting'),
  'dc_st_working': ('جارٍ الفحص…', 'Checking…'),
  'dc_st_ok': ('جاهز', 'Ready'),
  'dc_st_failed': ('لم ينجح', 'Did not pass'),
  'dc_st_skipped': ('غير مطلوب لك', 'Not needed for you'),
  'dc_cam_hint': ('يجب أن يظهر وجهك في الصورة وأن تكون الإضاءة كافية.', 'Your face should be in view with enough light.'),
  'dc_cam_live': ('الكاميرا تعمل', 'The camera is working'),
  'dc_cam_wait': ('جارٍ تشغيل الكاميرا…', 'Starting the camera…'),
  'dc_mic_hint': ('اقرأ الجملة التالية بصوت عادي حتى يتحرك المؤشر.', 'Read the sentence below in your normal voice until the bar moves.'),
  'dc_mic_sentence': ('أؤدي هذا الاختبار بنفسي وبأمانة.', 'I am taking this exam myself and honestly.'),
  'dc_mic_level': ('مستوى الصوت', 'Sound level'),
  'dc_mic_heard': ('سمعناك جيدًا', 'We hear you well'),
  'dc_mic_silent': ('لم نسمع صوتًا بعد', 'We have not heard you yet'),
  'dc_mic_wait': ('جارٍ تشغيل الميكروفون…', 'Starting the microphone…'),
  'dc_fs_hint': ('سيُجرى الاختبار في وضع ملء الشاشة. اضغط الزر ثم اسمح للمتصفح.', 'The exam runs in full screen. Press the button, then allow the browser.'),
  'dc_fs_button': ('الدخول في ملء الشاشة', 'Enter full screen'),
  'dc_fs_on': ('أنت في وضع ملء الشاشة', 'You are in full screen'),
  'dc_retry': ('إعادة المحاولة', 'Try again'),
  'dc_settings': ('فتح الإعدادات', 'Open settings'),
  'dc_start': ('ابدأ الاختبار', 'Start the exam'),
  'dc_start_locked': ('يُفعَّل الزر بعد نجاح كل الخطوات المطلوبة.', 'The button turns on when every required step passes.'),
  'dc_sending': ('جارٍ التحقق من الجهاز…', 'Verifying your device…'),
  'dc_back': ('رجوع', 'Back'),
  'dc_p_cam_denied': ('لم يُسمح بالكاميرا', 'Camera access is off'),
  'dc_f_cam_denied': ('اسمح باستخدام الكاميرا عند السؤال، ثم أعد المحاولة.', 'Allow the camera when you are asked, then try again.'),
  'dc_p_cam_blocked': ('الكاميرا محظورة', 'The camera is blocked'),
  'dc_f_cam_blocked_web': ('اضغط رمز القفل بجوار عنوان الصفحة واسمح بالكاميرا لهذا الموقع، ثم أعد المحاولة.', 'Tap the lock next to the page address, allow the camera for this site, then try again.'),
  'dc_f_cam_blocked_app': ('افتح الإعدادات ثم أذونات التطبيق وفعّل الكاميرا، ثم عد وأعد المحاولة.', 'Open Settings, then the app permissions, turn the camera on, then come back and try again.'),
  'dc_p_cam_none': ('لا توجد كاميرا', 'No camera found'),
  'dc_f_cam_none': ('لم نجد كاميرا في هذا الجهاز. وصّل كاميرا أو استخدم جهازًا آخر.', 'We found no camera on this device. Plug one in or use another device.'),
  'dc_p_cam_inuse': ('الكاميرا مستخدمة', 'The camera is in use'),
  'dc_f_cam_inuse': ('يستخدمها تطبيق آخر أو نافذة أخرى. أغلقه ثم أعد المحاولة.', 'Another app or tab is using it. Close it, then try again.'),
  'dc_p_insecure': ('المتصفح لا يتيح الكاميرا هنا', 'The browser does not offer the camera here'),
  'dc_f_insecure': ('افتح الصفحة عبر https في متصفح حديث مثل Chrome أو Safari أو Edge.', 'Open the page over https in a current browser such as Chrome, Safari or Edge.'),
  'dc_p_cam_ended': ('توقفت الكاميرا', 'The camera stopped'),
  'dc_f_cam_ended': ('انفصلت الكاميرا أو أخذها تطبيق آخر. أعد تشغيلها.', 'The camera was unplugged or taken by another app. Start it again.'),
  'dc_p_mic_denied': ('لم يُسمح بالميكروفون', 'Microphone access is off'),
  'dc_f_mic_denied': ('اسمح باستخدام الميكروفون عند السؤال، ثم أعد المحاولة.', 'Allow the microphone when you are asked, then try again.'),
  'dc_p_mic_blocked': ('الميكروفون محظور', 'The microphone is blocked'),
  'dc_f_mic_blocked_web': ('اضغط رمز القفل بجوار عنوان الصفحة واسمح بالميكروفون لهذا الموقع، ثم أعد المحاولة.', 'Tap the lock next to the page address, allow the microphone for this site, then try again.'),
  'dc_f_mic_blocked_app': ('افتح الإعدادات ثم أذونات التطبيق وفعّل الميكروفون، ثم عد وأعد المحاولة.', 'Open Settings, then the app permissions, turn the microphone on, then come back and try again.'),
  'dc_p_mic_none': ('لا يوجد ميكروفون', 'No microphone found'),
  'dc_f_mic_none': ('لم نجد ميكروفونًا في هذا الجهاز. وصّل واحدًا أو استخدم جهازًا آخر.', 'We found no microphone on this device. Plug one in or use another device.'),
  'dc_p_mic_failed': ('تعذّر تشغيل الميكروفون', 'The microphone could not start'),
  'dc_f_mic_failed': ('قد يستخدمه تطبيق آخر، كمكالمة مثلًا. أغلقه ثم أعد المحاولة.', 'Another app may be using it, a call for example. Close it, then try again.'),
  'dc_p_fs_refused': ('تعذّر ملء الشاشة', 'Full screen did not start'),
  'dc_f_fs_refused': ('اسمح للمتصفح بملء الشاشة، ثم اضغط الزر مرة أخرى.', 'Let the browser use full screen, then press the button again.'),
  'dc_rules_title': ('ما الذي يُسجَّل وما الذي لا يُسجَّل', 'What is recorded and what is not'),
  'dc_rec_title': ('يُسجَّل', 'Recorded'),
  'dc_rec_leave': ('خروجك من صفحة الاختبار ومدة غيابك.', 'When you leave the exam page, and for how long.'),
  'dc_rec_sensor': ('توقف الكاميرا أو الميكروفون أثناء الاختبار.', 'A camera or microphone that stops during the exam.'),
  'dc_rec_photos': ('صور مصغّرة عند وقوع مخالفة، يراها معلّم الاختبار فقط.', 'Small photos when a rule is broken, seen only by the exam teacher.'),
  'dc_not_title': ('لا يُسجَّل', 'Not recorded'),
  'dc_not_audio': ('لا يُحفظ أي صوت: يُقاس مستواه فقط على جهازك.', 'No audio is saved: only its level is measured on your device.'),
  'dc_not_video': ('لا يُسجَّل فيديو لك.', 'No video of you is recorded.'),
  'dc_not_screen': ('لا يُحفظ محتوى شاشتك ولا ما تفتحه خارج الاختبار.', 'Your screen and what you open outside the exam are not saved.'),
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
