// Taking an Exam Engine exam (Phase 5, D-018): server timer, autosave with resume, one-way sections, integrity events.
//
// Flow: `openEngineExam(context, exam)` → consent (if not accepted) → start / resume → this screen → result screen.
// The screen talks to the engine through [ExamEngineApi]; the pure pieces live in exam_taking.dart.
import 'dart:async';

import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase, AppFill;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly, AppPop;
import 'package:flutter_education_app/core/display/app_fonts.dart' show AppFonts;
import 'package:flutter_education_app/design/app_notice.dart' show showAppNotice;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/core/screen_security.dart';
import 'package:flutter_education_app/core/live_focus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, t, asMapList;
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart' show kExamSettingsEventKind;
import 'package:flutter_education_app/features/admin/admin_money_p8.dart' show p8SaveBytes;
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/features/exams/exam_consent_screen.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/guest/exam_invite_page.dart' show GuestExamDonePage;
import 'package:flutter_education_app/features/exams/exam_integrity.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show QuestionReveal;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show ExamVerdict, ExamVerdictMark;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/exam_media.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show PauseState;
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/proctor/capture_info_sheet.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion_link.dart';
import 'package:flutter_education_app/features/exams/proctor/device_check.dart' show DeviceCheckPass;
import 'package:flutter_education_app/features/exams/proctor/device_check_screen.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_logic.dart' show FaceCalibration;
import 'package:flutter_education_app/features/exams/proctor/proctor_evidence.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_session.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_overlays.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/companion_mic.dart' show CompanionProctorMic;
import 'package:flutter_education_app/features/exams/proctor/exam_rules.dart';
import 'package:flutter_education_app/features/exams/proctor/exam_rules_screen.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';
import 'package:flutter_education_app/features/exams/proctor/screen_pin.dart';
import 'package:flutter_education_app/features/exams/proctor/sound_watch.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart' show CompanionStatus;
import 'package:flutter_education_app/features/messaging/notification/notification_service.dart';
import 'package:flutter_education_app/features/exams/stu_exam_parts.dart';
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistant;
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/api_client.dart';

/// Entry point from an exam list: consent → attempt → taking screen. Shows the server's refusal when there is one.
/// [onUnreachable]: the start never got an answer (no connection); true = it opened something else, so nothing is said.
Future<void> openEngineExam(BuildContext context, Map<String, dynamic> exam, {String? passcode, Future<bool> Function()? onUnreachable}) async {
  final api = ExamEngineApi();
  final examId = asInt(exam['id']);
  final title = '${exam['title'] ?? ''}';
  final deviceId = await DeviceIdService.instance.id();
  final platform = DeviceIdService.platform == 'web' ? 'web' : 'mobile';
  if (!context.mounted) return;

  // the exam hall (B7): the device check before the start when the list item says so, and again on a 428 (the item
  // came from somewhere without the brief, or the token expired); the token lives 10 minutes and is reused across
  // the consent's round trip
  final brief = ProctorBrief.fromItem(exam);
  DeviceCheckToken? token;

  // the strict hall (D-2490): the rules page first, one tick per rule; the acceptance goes with the start.
  // The information fields (back D-2730) are asked on the same page, under the rules (or alone)
  List<ExamRule>? accepted;
  var rulesAsked = 0;
  var infoFields = examInfoFieldsOf(exam['info_fields']);
  Map<String, String>? info;
  var infoAsked = 0;
  Future<bool> askStart(BuildContext ctx, List<Map<String, dynamic>> raw, {bool rules = true}) async {
    if (rules) rulesAsked++;
    final list = rules ? examRulesFor(raw, web: kIsWeb) : <ExamRule>[];
    final askInfo = infoFields.isNotEmpty;
    if (askInfo) infoAsked++;
    if (list.isEmpty && !askInfo) return true; // nothing for this device: the server's answer decides
    final got = await ExamRulesScreen.openStart(ctx, rules: list, examTitle: title, infoFields: infoFields, initialInfo: info ?? const {});
    if (got == null || !ctx.mounted) return false;
    if (list.isNotEmpty) accepted = got.rules;
    if (askInfo) info = got.info;
    return true;
  }
  Future<bool> askRules(BuildContext ctx, List<Map<String, dynamic>> raw) => askStart(ctx, raw);
  Future<bool> check(BuildContext ctx, ProctorBrief b) async {
    token = await DeviceCheckScreen.open(ctx, examId: examId, brief: b);
    return token != null && ctx.mounted;
  }

  // the phone of the check (choice B): its link goes with the start, and ends when the start does not reach a sitting
  DeviceCheckPass? passOf() => token is DeviceCheckPass ? token as DeviceCheckPass : null;
  final dropped = <Object>{};
  void dropPhone() {
    final phone = passOf()?.companion;
    if (phone is ExamCompanionSession && dropped.add(phone)) unawaited(phone.end().whenComplete(phone.dispose));
  }

  Future<void> start(BuildContext ctx, {bool rechecked = false}) async {
    if (brief.rulesAck && accepted == null && rulesAsked == 0) {
      if (!await askRules(ctx, brief.rules) || !ctx.mounted) return;
    } else if (infoFields.isNotEmpty && info == null && infoAsked == 0) {
      if (!await askStart(ctx, const [], rules: false) || !ctx.mounted) return;
    }
    if (brief.deviceCheck && !(token?.validAt(DateTime.now()) ?? false)) {
      dropPhone(); // an expired check's phone: the new check pairs again
      if (!await check(ctx, brief)) return;
    }
    final pass0 = passOf();
    final extra = <String, dynamic>{
      if (pass0 != null && pass0.viaCompanion)
        ...companionStartExtras(linkId: pass0.companionLinkId, v2Engine: true), // the engine took `via: companion`: it is v2
      if (accepted != null) ...rulesAckBody(accepted!),
      if (info != null) ...infoStartBody(infoFields, info!),
    };
    final r = await api.start(examId, platform: platform, deviceId: deviceId, passcode: passcode, deviceCheck: token?.token, extra: extra);
    if (!ctx.mounted) {
      dropPhone();
      return;
    }
    if (!r.ok) {
      if (r.code == 'rules_ack_required' && rulesAsked < 2) {
        // the list item had no brief (a shared link, a course gate) or the rules changed: the page from the refusal
        accepted = null;
        if (!await askRules(ctx, rulesOfRefusal(r.detail)) || !ctx.mounted) {
          dropPhone();
          return;
        }
        await start(ctx, rechecked: rechecked);
        return;
      }
      if (isInfoRefusal(r.code) && infoAsked < 3) {
        // the list item had no fields (a shared link, a course gate) or the teacher changed them: the page from the refusal
        final fromServer = infoFieldsOfRefusal(r.detail);
        if (fromServer.isNotEmpty) infoFields = fromServer;
        if (infoFields.isNotEmpty) {
          if (r.code == 'info_invalid') showAppNotice(infoFieldsCodeText(r.code) ?? r.message, error: true);
          if (!await askStart(ctx, const [], rules: false) || !ctx.mounted) {
            dropPhone();
            return;
          }
          await start(ctx, rechecked: rechecked);
          return;
        }
      }
      if (r.code != 'consent_required') dropPhone(); // the consent's round trip reuses this check and its phone
      if (r.code == 'device_check_required' && !rechecked) {
        final b = brief.deviceCheck ? brief : await proctorBriefFor(api, examId);
        if (!ctx.mounted) return;
        if (!await check(ctx, b) || !ctx.mounted) return;
        await start(ctx, rechecked: true);
        return;
      }
      if (r.code == 'proctored_online_only') {
        showAppNotice(pxw('px_online_only'), error: true);
        return;
      }
      final hall = r.code == 'device_check_required' || r.code == 'device_check_failed' ? proctorCodeText(r.code, r.detail) : null;
      if (hall != null) {
        showAppNotice(hall, error: true);
        return;
      }
      if (r.code == 'consent_required') {
        await Navigator.push(ctx, MaterialPageRoute(builder: (_) => ExamConsentScreen(examId: examId, exam: exam, onAccepted: (c2) async {
              Navigator.pop(c2);
              await start(ctx);
            })));
        return;
      }
      if (r.status == 0 && onUnreachable != null && await onUnreachable()) return;
      // never a silent tap: when it opens, the app's text for the code, or the server's own words (round 3 e2e)
      showAppNotice(examRefusalText(r.code, r.message, r.detail), error: true);
      return;
    }
    // the sitting is full-screen: on the root navigator, above any tab bar (D-081); the device check's neutral pose
    // and start photo go along (C4)
    final pass = passOf();
    final phone = pass != null && pass.viaCompanion ? pass.companion : null;
    await Navigator.of(ctx, rootNavigator: true).push(MaterialPageRoute(builder: (_) => ExamTakingScreen(examTitle: title, startReply: r.map, deviceId: deviceId,
        examId: examId, hasPaperFile: exam['has_paper_file'] == true, paperFile: exam['paper_file'] is Map ? asMap(exam['paper_file']) : null,
        calibration: pass?.calibration, startPhoto: pass?.startPhoto,
        companion: phone, cameraViaCompanion: phone != null && pass!.cameraViaCompanion, micViaCompanion: phone != null && pass!.micViaCompanion)));
    // the sitting owns (and ends) the link from here; an unused one ends now
    if (phone == null) dropPhone();
    token = null;
  }

  await start(context);
}

/// The exam's hall brief from the student's list, for a start that came without one (a course gate, a shared link).
/// When the list does not have it, the check asks for the camera and the microphone: sending more than the server
/// needs passes, sending less would not.
Future<ProctorBrief> proctorBriefFor(ExamEngineApi api, int examId) async {
  final r = await api.studentExams();
  if (r.ok) {
    for (final item in asMapList(r.map['items'] ?? r.map['value'])) {
      if (asInt(item['id']) == examId) {
        final b = ProctorBrief.fromItem(item);
        if (b.deviceCheck) return b;
      }
    }
  }
  return const ProctorBrief(deviceCheck: true, camera: true, mic: true, fullscreen: kIsWeb);
}

/// Closes whatever stands over the sitting [context] is in (the "Hand in now?" sheet, the questions, a question to
/// confirm), so a `pushReplacement` that follows replaces the sitting itself.
void closeExamSheets(BuildContext context) {
  final page = ModalRoute.of(context);
  if (page == null || !page.isActive || page.isCurrent) return;
  Navigator.of(context).popUntil((r) => r == page || r.isFirst);
}

class ExamTakingScreen extends StatefulWidget {
  const ExamTakingScreen({super.key, required this.examTitle, required this.startReply, required this.deviceId, this.examId, this.hasPaperFile = false, this.paperFile,
      this.calibration, this.startPhoto, this.companion, this.cameraViaCompanion = false, this.micViaCompanion = false, this.renewGuest});
  final String examTitle;

  /// Choice B: the phone's still-open link from the device check (an `ExamCompanionSession`); the sitting builds its
  /// camera on it, follows its losses and ends it when the sitting closes. Null: this device's own sensors.
  final CompanionFeed? companion;
  final bool cameraViaCompanion;
  final bool micViaCompanion;

  /// An invited guest's page: calls `/public/invites/start` again (a fresh guest token and session after a pause ended
  /// the old one); returns the new start reply, or null when it failed. Null outside the guest page.
  final Future<Map<String, dynamic>?> Function()? renewGuest;

  /// From the device check (C4): the neutral pose for the looking-away rule, and the start photo (JPEG, in memory)
  /// uploaded once the attempt exists when the frozen options take photos.
  final FaceCalibration? calibration;
  final Uint8List? startPhoto;
  final Map<String, dynamic> startReply;   // {attempt, exam_session, resumed, accommodation}
  final String deviceId;
  final int? examId;

  /// The exam is given as a file (quick exam): the app bar offers it for download.
  final bool hasPaperFile;
  final Map<String, dynamic>? paperFile;   // {name, content_type, size}

  @override
  State<ExamTakingScreen> createState() => _ExamTakingScreenState();
}

class _ExamTakingScreenState extends State<ExamTakingScreen> with WidgetsBindingObserver {
  final _api = ExamEngineApi();
  late int _attemptId;
  late String _session;
  late Paper _paper;
  late ServerClock _clock;

  /// The whole sitting in seconds (from its start to its deadline), for the timer's ring; null: the ring stays full.
  int? _totalSeconds;
  final _queue = AutosaveQueue();
  final _events = EventBuffer();
  late final ExamIntegrity _integrity;
  Timer? _ticker;
  Timer? _saver;

  /// The teacher paused the exam (E2 / F4): null while it runs. The clock is frozen at `seconds_left`, the paper is
  /// covered, the autosave queue waits, and a 30 s watch looks for the resume (an event brings it at once).
  PauseState? _pause;
  EventOrPoll? _pauseWatch;
  bool get _paused => _pause != null;

  /// The code of the last refused save (null after a good one): a submit from the pause overlay goes on past a queue the
  /// server refuses with 423 `exam_paused`.
  String? _lastSaveCode;
  int _index = 0;
  bool _locked = false;
  String? _lockReason;
  bool _submitting = false;
  bool _finished = false;
  String? _warning;

  /// "Save for review" marks of this sitting (question ids): the strip and the grid show them; nothing is sent.
  final Set<int> _flagged = {};

  // ── the exam hall (PROCTOR_PLAN B7) ──
  /// The frozen hall options of this attempt ([ProctorConfig.off] outside the hall: nothing below runs).
  late ProctorConfig _proctor;
  final _proctorApi = ProctorApi();

  /// The heartbeat (`POST /attempts/{aid}/pulse` every `pulse_seconds`). It is the one timer the sitting keeps on the
  /// server besides the autosave: the pulse IS the server's proof that the page is open (D-2411), so it is the
  /// allowed exception to the EventOrPoll rule. It also brings the teacher's unlock back to a locked screen.
  Timer? _pulser;
  bool _pulsing = false;

  /// The teacher changed the exam's time while it runs (D-2480): the engine's `job_updated {kind: exam_settings,
  /// id: <attempt>}` re-reads the clock at once; the slow poll is only the fallback while the stream is down.
  EventOrPoll? _settingsWatch;

  /// The page has the student's attention (no leave reported since the last return).
  bool _focused = true;

  /// The countdown while away (the overlay); its time comes from the server's `lock_in`.
  LeaveCountdown? _leave;

  /// The countdown reached 0 (or the student came back after it): the app asks the server, it never locks itself.
  bool _lockChecking = false;
  final _warns = WarnCounter();
  ProctorAction? _warnShown;
  bool _fullscreenAsk = false;
  bool _lockPhotoTaken = false;
  static const _returnNoticeId = 74007;

  // ── the face watch (PROCTOR_PLAN C4): camera + face rules while the frozen options use the camera ──
  /// Null outside a camera hall, while locked and after the sitting.
  ProctorSession? _faceWatch;
  ProctorSessionState _faceState = const ProctorSessionState();
  FaceCalibration? _calibration;

  /// The live picture of [_faceWatch]'s camera, made once per session (a web view must not be rebuilt each frame).
  Widget? _selfView;
  bool _selfViewOpen = true;
  bool _cameraRetrying = false;
  bool _startPhotoSent = false;

  // ── the phone as the camera / microphone (companion K11) ──
  CompanionFeed? _companion;

  /// The engine's word on the phone from the last pulse, and when it came (its `grace_left` counts from there).
  /// Null: no pulse answered yet, or the last one failed (then no countdown is shown, and nothing is counted here).
  PulseCompanion? _companionPulse;
  final Stopwatch _companionPulseAge = Stopwatch();
  CompanionFeedState _companionSeen = CompanionFeedState.live;
  bool _rePairing = false;

  // ── the strict hall (D-2490 – D-2492) ──
  /// The pinned phone screen while the sitting runs (released on hand-in, lock and close).
  final _pin = ScreenPin();

  /// The sound rule: the microphone's levels → `speech` events (the engine counts and locks).
  SoundWatch? _sound;
  ProctorMic? _soundMic;
  StreamSubscription<MicSample>? _soundSub;
  bool _micOffSent = false;

  /// With a total time away: what the sitting still has, from the server's last word.
  int? _awayLeft;

  @override
  void initState() {
    super.initState();
    AppAssistant.hide(); // full screen: no floating assistant bubble
    final attempt = asMap(widget.startReply['attempt']);
    _attemptId = asInt(attempt['id']);
    _session = '${widget.startReply['exam_session']}';
    _paper = Paper.fromJson(asMap(attempt['paper']));
    _clock = ServerClock.fromAttempt(attempt, DateTime.now(), elapsed: ServerClock.monotonic())!;
    final from = DateTime.tryParse('${attempt['started_at'] ?? ''}'), to = DateTime.tryParse('${attempt['deadline_at'] ?? ''}');
    if (from != null && to != null && to.isAfter(from)) _totalSeconds = to.difference(from).inSeconds;
    _pause = attemptPaused(attempt);
    _locked = attempt['locked'] == true || '${attempt['state']}' == 'locked';
    _lockReason = attempt['lock_reason'] as String?;
    _proctor = ProctorConfig.fromAttempt(attempt);
    _awayLeft = _proctor.awayLeft;
    // a resume while the server still counts a leave: the overlay picks up its `lock_in`
    if (_proctor.active && _proctor.leave.enabled && !_locked) {
      _leave = LeaveCountdown.fromConfig(_proctor, elapsed: ServerClock.monotonic());
      if (_leave != null) _focused = false;
    }
    _integrity = ExamIntegrity((kind, meta) {
      // the strict hall: back on the page but still outside full screen is not a return yet (the full-screen bar's
      // own return says it, D-2490)
      if (kind == 'resumed' && kIsWeb && _proctor.fullscreenIsLeave && !ExamIntegrity.isFullscreen()) {
        _focused = false;
        if (mounted) setState(() => _fullscreenAsk = true);
        return;
      }
      _events.add(kind, meta: meta);
      _onIntegrity(kind);
      final urgent = proctorUrgentKinds.contains(kind) || kind == 'resumed' || proctorLeaveKindsOf(_proctor).contains(kind);
      if (_events.hasUrgent || (_proctor.active && urgent)) _flushEvents();
    }, hall: _proctor.active)..start();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _saver = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!examHoldSaves(paused: _paused)) _flush();
    });
    _settingsWatch = EventOrPoll(
        kind: kExamSettingsEventKind, id: '$_attemptId', every: const Duration(minutes: 1), fallbackEvery: const Duration(minutes: 5),
        poll: () => _resyncClock(force: true))
      ..start();
    if (_proctor.active) {
      _pulser = Timer.periodic(Duration(seconds: _proctor.pulseSeconds), (_) => _pulse());
      WidgetsBinding.instance.addPostFrameCallback((_) => _pulse());
      _fullscreenAsk = kIsWeb && _proctor.fullscreen && !ExamIntegrity.isFullscreen();
    }
    _calibration = widget.calibration;
    _companion = widget.companion;
    final phone = _companion;
    if (phone is ExamCompanionSession) phone.attemptId = _attemptId;
    if (phone != null) {
      _companionSeen = phone.state;
      phone.addListener(_onCompanion);
    }
    // a resumed sitting already had its start photo
    _startPhotoSent = widget.startReply['resumed'] == true;
    if (_proctor.usesCamera && !_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _startFaceWatch());
    if (_proctor.audio.enabled && !_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _startSoundWatch());
    if (_proctor.pinScreen && !_locked && !_paused) unawaited(_pin.start());
    if (_paused) _startPauseWatch();
    _restorePending();
    _protectScreen(true);
    LiveFocus.enterExam(this); // no must-acknowledge card over a live exam (D-977)
    WidgetsBinding.instance.addObserver(this);
  }

  /// Back from the background (the phone may have slept, its clock may have moved): the server's clock again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _resyncClock();
    // back in the app during a timed sitting: a calm word that the time kept running (redesign S-C)
    if (state == AppLifecycleState.resumed && !_finished && _clock.timed) showAppNotice(t('عدتَ؟ واصل، فالوقت يمضي', 'Back? Carry on, your time is running'));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settingsWatch?.dispose();
    _pauseWatch?.dispose();
    _ticker?.cancel();
    _saver?.cancel();
    _pulser?.cancel();
    _stopFaceWatch();
    _stopSoundWatch();
    unawaited(_pin.stop());
    _endCompanion();
    _cancelReturnNotice();
    _integrity.stop();
    _protectScreen(false);
    LiveFocus.leaveExam(this);
    _persistPending();                                  // finished → the stored copy is removed
    AppAssistant.release();
    super.dispose();
  }

  // ── answers that must survive an app kill or a reload (Phase 9) ──
  String get _storeKey => 'exam.pending.$_attemptId';
  int _restored = 0;                                 // bumps the question cards' keys after a restore

  Future<void> _restorePending() async {
    try {
      final p = await SharedPreferences.getInstance();
      final n = _queue.restore(p.getString(_storeKey), _paper);
      if (n > 0 && mounted) {
        setState(() => _restored++);
        if (!_paused) _flush();
      }
    } catch (_) {}                                          // no device storage: the server copy stands
  }

  Future<void> _persistPending() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (_queue.isEmpty || _finished) {
        await p.remove(_storeKey);
      } else {
        await p.setString(_storeKey, _queue.toJson());
      }
    } catch (_) {}
  }

  /// No screenshots / recording of the paper on phones while the attempt is open (Android FLAG_SECURE, iOS blur).
  /// The web cannot prevent it — the consent screen says so.
  /// Owned through ScreenSecurity (D-083): another protected screen closing never switches this one off.
  Future<void> _protectScreen(bool on) =>
      on ? ScreenSecurity.instance.protect(this) : ScreenSecurity.instance.release(this);

  // ── timer ──
  void _tick() {
    if (!mounted || _finished) return;
    if (_paused) {
      setState(() {});                                // frozen: no time-up, no leave count
      return;
    }
    final left = _clock.remaining();
    setState(() {});
    final away = _leave;
    if (away != null && away.expired && !_locked && !_lockChecking) _leaveRanOut();
    if (left == null || left > 0) return;
    // zero on the wall clock only (a sleep, or a device clock set forward): the server decides, not this device
    if (_clock.wallAhead()) {
      _resyncClock();
    } else {
      _timeUp();
    }
  }

  // ── the exam hall: leave, heartbeat, lock ──

  /// An integrity signal as the hall sees it: a leave starts the overlay at once (the server's `lock_in` replaces
  /// its guess as soon as the reply comes), a return hides it, a full-screen exit asks for full screen again.
  void _onIntegrity(String kind) {
    if (!_proctor.active || _finished || !mounted || _paused) return;
    if (proctorLeaveKindsOf(_proctor).contains(kind)) {
      _focused = false;
      if (_proctor.leave.enabled && !_locked && _leave == null) {
        setState(() => _leave = LeaveCountdown.provisional(_proctor.leave, awayLeft: _awayLeft, elapsed: ServerClock.monotonic()));
      }
      if (kind == 'fullscreen_exit' && kIsWeb) setState(() => _fullscreenAsk = true);
      if (kind == 'background') _showReturnNotice();
    } else if (kind == 'resumed') {
      _focused = true;
      _cancelReturnNotice();
      final ranOut = _leave?.expired ?? false;
      setState(() {
        _leave = null;
        // back after the count ran out: the server answers this return; until then the lock screen asks
        if (ranOut && _proctor.leave.consequence == ProctorConsequence.lock && !_locked) _lockChecking = true;
      });
    } else if (kind == 'fullscreen_exit' && kIsWeb && _proctor.fullscreen) {
      setState(() => _fullscreenAsk = true);
    }
  }

  /// The overlay's count reached 0 while the student is still away: show "checking" (a lock) and ask the server.
  void _leaveRanOut() {
    if (_proctor.leave.consequence == ProctorConsequence.lock) {
      _lockChecking = true;
    } else {
      _leave = null;                                 // a flag or a warning: the server records it, the sitting goes on
    }
    _pulse();
  }

  /// One heartbeat. A failure (offline, throttled, a server error) never locks anything here: only the server's
  /// answer does, and the next beat tries again.
  Future<void> _pulse() async {
    if (_pulsing || _finished || !_proctor.active || !mounted) return;
    _pulsing = true;
    try {
      final r = await _proctorApi.pulse(_attemptId, focused: _focused, session: _session, deviceId: widget.deviceId);
      if (!mounted || _finished) return;
      // the phone: the server's word, or none at all after a failed beat (never a local penalty either way)
      _companionPulse = r.ok ? PulseCompanion.fromPulse(r.map) : null;
      _companionPulseAge
        ..reset()
        ..start();
      if (!r.ok) {
        if (_companion != null) setState(() {});
        switch (r.code) {
          case 'attempt_locked':
            _lockedByServer('${r.detail['reason'] ?? ''}');
          case 'exam_session_invalid':
            await _renewSession();
          case 'attempt_rejected' || 'attempt_submitted' || 'attempt_auto_submitted' || 'attempt_void' || 'deadline_passed':
            await _handleFailure(r);
        }
        return;
      }
      final p = PulseReply.fromJson(r.map);
      if (p.awayLeft != null) _awayLeft = p.awayLeft;
      _applyProctorActions(p.actions);
      if (!mounted || _finished) return;
      if (p.locked) {
        final reason = '${r.map['lock_reason'] ?? ''}';
        _lockedByServer(reason.isNotEmpty ? reason : p.actions.where((a) => a.locks).firstOrNull?.reason);
        return;
      }
      setState(() {
        if (_locked && p.state == 'in_progress') {
          // the teacher reopened the attempt while the lock screen was up
          _locked = false;
          _lockReason = null;
          _lockPhotoTaken = false;
          showAppNotice(pxw('px_reopened'));
          WidgetsBinding.instance.addPostFrameCallback((_) => _startFaceWatch());
          if (_proctor.audio.enabled) WidgetsBinding.instance.addPostFrameCallback((_) => _startSoundWatch());
          if (_proctor.pinScreen) unawaited(_pin.start());
        }
        if (p.away && p.lockIn != null && !_focused && _proctor.leave.enabled) {
          _leave = LeaveCountdown.fromServer(p.lockIn!, elapsed: ServerClock.monotonic());
          // the server's count is at 0 but its grace runs: keep asking, the next beat locks
          _lockChecking = p.lockIn! <= 0 && _proctor.leave.consequence == ProctorConsequence.lock;
        } else if (!p.away) {
          if (_focused) _leave = null;
          _lockChecking = false;
        }
      });
    } finally {
      _pulsing = false;
    }
  }

  // ── the face watch (C4) ──

  /// Starts the camera + face rules for this sitting (frozen options with the camera, not locked, not finished).
  /// Its events go into the buffer and are sent at once; what they cost is the server's answer, never this device's.
  void _startFaceWatch() {
    if (!mounted || _faceWatch != null || _finished || _locked || !_proctor.usesCamera) return;
    final watch = ProctorSession(
      config: _proctor,
      camera: _newCamera(),
      sink: _onFaceEvent,
      evidence: _proctor.takesPhotos ? EvidenceQueue.of(_proctor, (kind, jpeg) => _uploadEvidence(kind, jpeg)) : null,
      calibration: _calibration ?? FaceCalibration.none,
    );
    _faceWatch = watch;
    _selfView = null;
    watch.state.addListener(_onFaceState);
    unawaited(watch.start());
  }

  /// The uploader reads the CURRENT exam session (it may be renewed during the sitting).
  Future<String?> _uploadEvidence(String kind, Uint8List jpeg) =>
      proctorEvidenceUploader(_proctorApi, _attemptId, session: _session, deviceId: widget.deviceId)(kind, jpeg);

  /// Starts the microphone + the sound rule (D-2491) for this sitting: the phone's microphone when it is the
  /// microphone, else this device's. Only a sustained sound is reported; the engine counts it and locks.
  Future<void> _startSoundWatch() async {
    if (!mounted || _sound != null || _finished || _locked || !_proctor.audio.enabled) return;
    final phone = _companion;
    final mic = widget.micViaCompanion && phone != null ? CompanionProctorMic(phone) : ProctorMic();
    final watch = SoundWatch.of(_proctor.audio);
    _sound = watch;
    _soundMic = mic;
    try {
      final levels = await mic.start();
      if (!mounted || _sound != watch) {
        unawaited(mic.stop());
        return;
      }
      _soundSub = levels.listen((s) {
        if (_finished || _locked) return;
        final meta = watch.add(s.db, DateTime.now());
        if (meta == null) return;
        _events.add('speech', meta: meta);
        _flushEvents();
      }, onError: (Object _) => _micLost('error'), onDone: () => _micLost('ended'));
    } catch (_) {
      _micLost('start_failed');
    }
  }

  /// The microphone stopped during the sitting: one `mic_off` (the engine flags it; a dead mic is not "quiet").
  void _micLost(String why) {
    if (_finished || _locked || _micOffSent || _sound == null) return;
    _micOffSent = true;
    _events.add('mic_off', meta: {'via': why});
    _flushEvents();
  }

  void _stopSoundWatch() {
    final mic = _soundMic;
    _sound = null;
    _soundMic = null;
    unawaited(_soundSub?.cancel());
    _soundSub = null;
    if (mic != null) unawaited(mic.stop());
  }

  void _stopFaceWatch() {
    final watch = _faceWatch;
    if (watch == null) return;
    _faceWatch = null;
    _calibration = watch.calibration;
    watch.state.removeListener(_onFaceState);
    _selfView = null;
    _faceState = const ProctorSessionState();
    // stop first, dispose after: the session sets its state to `off` at the end of stop()
    unawaited(watch.stop().whenComplete(watch.dispose));
  }

  void _onFaceEvent(ProctorSessionEvent e) {
    if (_finished) return;
    _events.addRaw(e.toJson());
    _flushEvents(); // every face kind is urgent: the server's count and warning come back in the reply
  }

  void _onFaceState() {
    final watch = _faceWatch;
    if (watch == null || !mounted) return;
    final s = watch.state.value;
    final cameraRuns = s.status == ProctorFaceStatus.running ||
        (s.status == ProctorFaceStatus.unavailable && !(s.reason ?? '').startsWith('camera_'));
    setState(() {
      _faceState = s;
      if (cameraRuns) {
        _selfView ??= watch.camera.preview();
      } else {
        _selfView = null;
      }
    });
    if (cameraRuns) unawaited(_sendStartPhoto(watch));
  }

  /// The ONE start photo (§2.5): the device check's frame, or one from the running camera; only when the frozen
  /// options take photos, never on a resume. Best effort.
  Future<void> _sendStartPhoto(ProctorSession watch) async {
    if (_startPhotoSent || !_proctor.takesPhotos) return;
    _startPhotoSent = true;
    try {
      var jpeg = widget.startPhoto;
      for (var i = 0; i < 6 && (jpeg == null || jpeg.isEmpty); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        jpeg = await watch.camera.grabJpeg(maxSide: EvidenceQueue.maxSide);
      }
      if (jpeg == null || jpeg.isEmpty || jpeg.length > EvidenceQueue.maxJpegBytes || !mounted || _finished) return;
      final key = await _uploadEvidence('start', jpeg);
      if (key == null || !mounted || _finished) return;
      _events.add('note', meta: {'about': 'start_photo'}, evidenceKey: key);
      _flushEvents();
    } catch (_) {
      // no frame or no upload: the sitting goes on without a start photo
    }
  }

  /// "Start the camera" after it stopped: a fresh session (the old one cannot reopen), keeping the neutral pose.
  Future<void> _retryCamera() async {
    if (_cameraRetrying) return;
    setState(() => _cameraRetrying = true);
    _stopFaceWatch();
    await Future<void>.delayed(const Duration(milliseconds: 300)); // let the old track go before asking again
    if (!mounted) return;
    _startFaceWatch();
    setState(() => _cameraRetrying = false);
  }

  PillSensor get _cameraPill => switch (_faceState.status) {
        ProctorFaceStatus.running => PillSensor.on,
        ProctorFaceStatus.cameraLost => PillSensor.lost,
        ProctorFaceStatus.reconnecting => PillSensor.reconnecting,
        ProctorFaceStatus.unavailable => (_faceState.reason ?? '').startsWith('camera_') ? PillSensor.lost : PillSensor.limited,
        _ => PillSensor.starting,
      };

  // ── the phone as the camera / microphone (companion plan §3.2 steps 4–8) ──

  bool get _cameraViaPhone => _companion != null && widget.cameraViaCompanion;
  bool get _micViaPhone => _companion != null && widget.micViaCompanion;

  /// The sitting's camera: the phone's picture (choice B) or this device's own.
  ProctorCamera _newCamera() {
    final phone = _companion;
    return _cameraViaPhone && phone != null ? CompanionProctorCamera(phone) : createProctorCamera();
  }

  /// The phone's microphone dot (only when the phone is the microphone: this device's own is not listened to).
  PillSensor? get _micPill {
    final phone = _companion;
    if (!_micViaPhone || phone == null) return null;
    return switch (phone.state) {
      CompanionFeedState.live => phone.audio != null ? PillSensor.on : PillSensor.starting,
      CompanionFeedState.lost => PillSensor.reconnecting,
      CompanionFeedState.ended => PillSensor.lost,
      CompanionFeedState.waiting => _rePairing ? PillSensor.lost : PillSensor.starting,
    };
  }

  /// The phone dropped (soft), by what this device sees or by the server's last word.
  bool get _companionLost {
    final phone = _companion;
    if (phone == null || _companionEnded) return false;
    return phone.state == CompanionFeedState.lost || (_companionPulse?.lost ?? false);
  }

  /// The link ended for good (or a new one is being paired).
  bool get _companionEnded {
    final phone = _companion;
    if (phone == null) return false;
    return phone.state == CompanionFeedState.ended || _companionPulse?.status == CompanionStatus.ended || _rePairing;
  }

  /// The server's grace left now: its last `grace_left`, minus the time since that reply; null without one.
  int? get _companionGraceLeft {
    final p = _companionPulse;
    if (p == null || !p.lost) return null;
    final left = p.graceLeft - _companionPulseAge.elapsed.inSeconds;
    return left < 0 ? 0 : left;
  }

  void _onCompanion() {
    final phone = _companion;
    if (phone == null || !mounted || _finished) return;
    final now = phone.state;
    final was = _companionSeen;
    _companionSeen = now;
    if (now == was) {
      setState(() {});
      return;
    }
    if (now == CompanionFeedState.lost || now == CompanionFeedState.ended) {
      unawaited(_pulse()); // the server's grace, at once rather than at the next beat
    } else if (now == CompanionFeedState.live) {
      if (_rePairing) {
        unawaited(_attachNewPhone());
      } else if (was == CompanionFeedState.lost) {
        _companionPulse = null;
        showAppNotice(companionBackText());
      }
    }
    setState(() {});
  }

  /// «اربط هاتفًا آخر»: a new link for this attempt, the pairing sheet, then E4 once its picture / sound arrive.
  Future<void> _rePair() async {
    final phone = _companion;
    if (phone is! ExamCompanionSession || _rePairing) return;
    setState(() => _rePairing = true);
    unawaited(phone.rePair());
    await showAppSheet<void>(context, (_) => ExamPairSheet(session: phone));
    // closed before a phone came in: the button stays, the paper goes on
    if (mounted && _rePairing && phone.state != CompanionFeedState.live) setState(() => _rePairing = false);
  }

  /// E4: the engine checks the new link and swaps it in; the face watch starts over on the new picture.
  Future<void> _attachNewPhone() async {
    final phone = _companion;
    final id = phone is ExamCompanionSession ? phone.linkId : null;
    if (id == null) return;
    final r = await ExamCompanionEngine().attach(_attemptId, id, session: _session, deviceId: widget.deviceId);
    if (!mounted) return;
    setState(() => _rePairing = false);
    if (!r.ok) {
      showAppNotice(r.code == 'companion_not_connected' ? companionReconnectingTitle() : engineFailText(r), error: true);
      return;
    }
    _companionPulse = null;
    showAppNotice(companionBackText());
    if (_cameraViaPhone && !_locked) {
      _stopFaceWatch();
      _startFaceWatch();
    }
  }

  /// The sitting closed: the phone's link ends with it (the phone page says the exam is over).
  void _endCompanion() {
    final phone = _companion;
    _companion = null;
    if (phone == null) return;
    phone.removeListener(_onCompanion);
    if (phone is ExamCompanionSession) unawaited(phone.end().whenComplete(phone.dispose));
  }

  /// The hall's actions of an events or pulse reply: the leave countdown, the counted warnings, a lock.
  void _applyProctorActions(List<ProctorAction> actions) {
    for (final a in actions) {
      if (a.warns && a.isLeave) {
        if (!_focused && _proctor.leave.enabled && !_locked) {
          setState(() => _leave = LeaveCountdown.fromServer(a.lockIn!, elapsed: ServerClock.monotonic()));
        }
      } else if (a.warns && a.counted) {
        if (_warns.apply([a]).isNotEmpty) setState(() => _warnShown = a);
      } else if (a.locks) {
        _lockedByServer(a.reason ?? a.category);
      }
    }
  }

  /// The server says the attempt is locked: the lock screen (a hall lock) or the banner, and the lock photo.
  void _lockedByServer(String? reason) {
    if (!mounted) return;
    final r = (reason ?? '').isEmpty ? _lockReason : reason;
    setState(() {
      _locked = true;
      _lockReason = r;
      _leave = null;
      _lockChecking = false;
    });
    _cancelReturnNotice();
    _stopSoundWatch();
    unawaited(_pin.stop()); // locked: the student may leave the app (only the teacher reopens the attempt)
    if (_hallLock) closeExamSheets(context);
    // the lock photo first (from the face watch's camera when it runs), then the face watch rests until an unlock
    unawaited(_takeLockPhoto().whenComplete(() {
      if (mounted && _locked) setState(_stopFaceWatch);
    }));
  }

  /// A lock the hall decided (the leave rule or a counted rule): drawn as the full lock screen, not the banner.
  bool get _hallLock {
    final r = _lockReason ?? '';
    return _locked && (_proctor.active || r == 'leave_timeout' || r.startsWith('policy:'));
  }

  /// One photo when the exam is locked, when the hall takes photos (the student's consent names the camera; the
  /// server refuses it otherwise). Best effort: a camera that does not open just means no photo.
  Future<void> _takeLockPhoto() async {
    if (_lockPhotoTaken || !_proctor.evidence.photos || _paused) return;
    _lockPhotoTaken = true;
    ProctorCamera? cam;
    try {
      final live = _faceWatch;
      Uint8List? jpeg;
      if (live != null && _selfView != null) {
        jpeg = await live.camera.grabJpeg(maxSide: EvidenceQueue.maxSide);
      }
      if (jpeg == null) {
        cam = _newCamera();
        await cam.open();
      }
      for (var i = 0; i < 6 && jpeg == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        jpeg = await cam?.grabJpeg(maxSide: EvidenceQueue.maxSide);
      }
      if (jpeg == null) return;
      final up = await _proctorApi.uploadEvidence(_attemptId, kind: 'locked', jpeg: jpeg, session: _session, deviceId: widget.deviceId);
      final key = up.ok ? '${up.map['evidence_key'] ?? ''}' : '';
      if (key.isEmpty) return;
      await _api.events(_attemptId, [
        {'kind': 'note', 'client_at': DateTime.now().toUtc().toIso8601String(), 'meta': {'about': 'lock_photo'}, 'evidence_key': key},
      ], session: _session, deviceId: widget.deviceId);
    } catch (_) {
      // no camera, no permission, no plugin: the lock stands without a photo
    } finally {
      await cam?.dispose();
    }
  }

  /// Phones: the app went to the background during a hall sitting with the leave rule: a local notification brings
  /// the student back ("Return to the exam").
  void _showReturnNotice() {
    if (kIsWeb || !_proctor.leave.enabled || _locked) return;
    try {
      NotificationService.instance.show(
          id: _returnNoticeId, title: pxw('px_notify_title'), body: leaveWarningText(_proctor.leave.seconds, consequence: _proctor.leave.consequence)).catchError((Object _) {});
    } catch (_) {}
  }

  void _cancelReturnNotice() {
    if (kIsWeb || !_proctor.active) return;
    try {
      NotificationService.instance.cancel(_returnNoticeId).catchError((Object _) {});
    } catch (_) {}
  }

  /// "Back to the exam" on the overlay (a window beside the exam had the focus): the tap itself is the return.
  void _returnTapped() {
    if (_leave == null) return;
    _events.add('resumed', meta: {'via': 'tap'});
    _onIntegrity('resumed');
    _flushEvents();
  }

  Future<void> _enterFullscreen() async {
    final ok = await proctorEnterFullscreen();
    if (!mounted) return;
    setState(() => _fullscreenAsk = !ok);
    // the strict hall: back in full screen is the return the server waits for (D-2490)
    if (ok && _proctor.fullscreenIsLeave && !_focused && !_locked && !_finished) {
      _events.add('resumed', meta: {'via': 'fullscreen'});
      _onIntegrity('resumed');
      _flushEvents();
    }
  }

  Future<void> _leaveLocked() async {
    await _flush();
    if (mounted) Navigator.of(context).pop();
  }

  bool _resyncing = false;
  final _sinceResync = Stopwatch();

  /// Re-reads the attempt's `remaining_seconds` from the server and restarts the clock from it (at most every 10 s,
  /// so an offline phone does not ask every tick; the server ends the attempt at its own deadline anyway).
  /// [force]: the teacher's change event (or its fallback poll), also for an untimed sitting that may just have got a
  /// deadline, and without the 10 s spacing.
  Future<void> _resyncClock({bool force = false}) async {
    if (_resyncing || _finished || (!force && !_clock.timed)) return;
    if (!force && _sinceResync.isRunning && _sinceResync.elapsed < const Duration(seconds: 10)) return;
    _sinceResync..reset()..start();
    _resyncing = true;
    try {
      final r = await _api.attempt(_attemptId);
      if (!mounted || _finished) return;
      if (!r.ok) {
        if (r.status == 401 && await _renewGuest()) await _resyncClock(force: true);
        return;
      }
      if (r.map['result'] != null) {
        _finished = true;
        _showResult(asMap(r.map['result']));
        return;
      }
      if (_applyPause(r.map)) return;                 // still (or newly) paused: the frozen state, nothing else to read
      if (r.map['remaining_seconds'] == null && !(force && _clock.timed)) return;
      final to = DateTime.tryParse('${r.map['deadline_at'] ?? ''}');
      final from = DateTime.tryParse('${r.map['started_at'] ?? ''}');
      setState(() {
        _clock = ServerClock(remainingSeconds: r.map['remaining_seconds'] == null ? null : asInt(r.map['remaining_seconds']), receivedAt: DateTime.now(),
            deadlineAt: to ?? _clock.deadlineAt, elapsed: ServerClock.monotonic());
        if (from != null && to != null && to.isAfter(from)) _totalSeconds = to.difference(from).inSeconds;
      });
      if ((_clock.remaining() ?? 1) <= 0) _timeUp();
    } finally {
      _resyncing = false;
    }
  }

  // ── the teacher's pause (E2 / F4) ──

  /// Reads the pause off an attempt reply and moves the screen into / out of it. True while the attempt is paused.
  bool _applyPause(Map<String, dynamic> attempt) {
    final p = attemptPaused(attempt);
    final was = _pause;
    if (p != null) {
      setState(() => _pause = p);
      if (was == null) _enterPause();
      return true;
    }
    if (was != null) _leavePause(attempt);
    return false;
  }

  void _enterPause() {
    _leave = null;                                   // leaving the page during a pause is never counted or warned
    _lockChecking = false;
    _cancelReturnNotice();
    closeExamSheets(context);
    unawaited(_pin.stop());                          // the pin is released: the student may leave the app meanwhile
    _startPauseWatch();
    // once, now: the answers typed just before the pause go inside the 15 s the server still takes them (review S5);
    // the autosave then holds the queue until the resume
    unawaited(_flush());
  }

  void _startPauseWatch() {
    _pauseWatch?.dispose();
    // the event (status paused / resumed) brings the re-read at once; a reopen or close that ends a pause sends none, so
    // the poll stays at 30 s whether or not the stream is up
    _pauseWatch = EventOrPoll(
        kind: kExamSettingsEventKind, id: '$_attemptId', every: const Duration(seconds: 30), fallbackEvery: const Duration(seconds: 30),
        poll: () => _resyncClock(force: true))
      ..start();
  }

  /// The resume: the paper comes back (it was hidden), the held answers are put on it and sent, the pin is asked again.
  void _leavePause(Map<String, dynamic> attempt) {
    _pauseWatch?.dispose();
    _pauseWatch = null;
    final queued = _queue.toJson();
    setState(() {
      _pause = null;
      if (examPaperVisible(attempt)) {
        _paper = Paper.fromJson(asMap(attempt['paper']));
        _queue.restore(queued, _paper);
        _restored++;
        if (_index >= _paper.all.length) _index = 0;
      }
    });
    if (_proctor.pinScreen && !_locked) unawaited(_pin.start());
    _restorePending();
    unawaited(_flush());
  }

  /// A guest's token ended with the pause: start again for a fresh token and session. True when it worked.
  Future<bool> _renewGuest() async {
    final renew = widget.renewGuest;
    if (renew == null || !ExamGuestPass.active) return false;
    final r = await renew();
    if (r == null || !mounted) return false;
    final session = '${r['exam_session'] ?? ''}';
    if (session.isNotEmpty) _session = session;
    return true;
  }

  Future<void> _timeUp() async {
    if (_finished) return;
    await _flush();                                  // the last answers, inside the server's grace
    _finished = true;
    await _api.submit(_attemptId, session: _session, deviceId: widget.deviceId);   // finalise now rather than wait for the sweeper
    final r = await _api.attempt(_attemptId);
    if (!mounted) return;
    appToast(examCodeText('deadline_passed'));
    _showResult(r.ok ? asMap(r.map['result']) : {'visible': false, 'state': 'auto_submitted'});
  }

  // ── autosave ──
  Future<void> _flush({bool retried = false}) async {
    if (_queue.isEmpty || _finished) return _flushEvents();
    final batch = _queue.batch();
    final r = await _api.save(_attemptId, batch, session: _session, deviceId: widget.deviceId);
    if (!mounted) return;
    if (!r.ok && r.code == 'exam_session_invalid' && !retried) {
      // the session expired between two flushes: renew and send the SAME batch again, so a submit that follows
      // never finalises without it
      await _renewSession();
      if (mounted) return _flush(retried: true);
      return;
    }
    _lastSaveCode = r.ok ? null : r.code;
    if (r.ok) {
      _queue.ack(batch, [...(r.map['saved'] as List? ?? const []), ...(r.map['ignored'] as List? ?? const [])]);
      for (final rej in asMapList(r.map['rejected'])) {
        _queue.drop(asInt(rej['question_id']));          // refused for good (one-way): the queue moves on
        if ('${rej['code']}' == 'one_way_section') appToast(examCodeText('one_way_section'), error: true);
      }
      _persistPending();
      _clock = ServerClock(remainingSeconds: r.map['remaining_seconds'] == null ? null : asInt(r.map['remaining_seconds']), receivedAt: DateTime.now(),
          deadlineAt: _clock.deadlineAt, elapsed: ServerClock.monotonic());
    } else {
      await _handleFailure(r);
    }
    await _flushEvents();
  }

  Future<void> _flushEvents() async {
    if (_events.isEmpty || _finished) return;
    final events = _events.drain();
    final r = await _api.events(_attemptId, events, session: _session, deviceId: widget.deviceId);
    if (!mounted) return;
    if (!r.ok) {
      if (r.code == 'exam_session_invalid') await _renewSession();
      // transient (offline, expired session, throttled): the events wait for the next flush; a refusal the server
      // will repeat (not consented, unknown kind, too many) is dropped so it cannot block the buffer
      const permanent = {'event_not_consented', 'bad_event_kind', 'too_many_events', 'event_meta_too_large', 'bad_evidence_key'};
      if (!permanent.contains(r.code) && r.code != 'attempt_locked' && !(r.code ?? '').startsWith('attempt_')) _events.requeue(events);
      if (r.code == 'attempt_locked') _lockedByServer('${r.detail['reason'] ?? ''}');
      return;
    }
    // the hall's fields first (the leave countdown, "1 of 2", the lock's reason); then the plain actions as before
    final hallActions = proctorActionsOf(r.map);
    if (_proctor.active) _applyProctorActions(hallActions);
    for (final a in hallActions) {
      if (_proctor.active && !a.submits && (a.isLeave || a.counted || a.locks)) continue;   // done above
      if (a.warns) {
        final what = integrityReasonText(a.category);
        setState(() => _warning = what == null
            ? t('تنبيه: سُجّل سلوك مخالف لقواعد الاختبار', 'Warning: something against the exam rules was recorded')
            : t('تنبيه: سُجّل $what', 'Warning: ${what.toLowerCase()} was recorded'));
      }
      if (a.locks) _lockedByServer(a.reason ?? a.category);
      if (a.submits) {
        _finished = true;
        final res = await _api.attempt(_attemptId);
        if (!mounted) return;
        _showResult(res.ok ? asMap(res.map['result']) : {'visible': false, 'state': 'auto_submitted'});
        return;
      }
    }
    if ('${r.map['state']}' == 'locked' && !_locked) _lockedByServer(null);
    // back after the count ran out and the reply did not lock: the heartbeat asks the server once more
    if (_lockChecking && !_locked) _pulse();
  }

  Future<void> _handleFailure(EngineResult r) async {
    switch (r.code) {
      case 'exam_session_invalid':
        await _renewSession();
      case 'deadline_passed':
        if (_paused) return;
        await _timeUp();
      case 'exam_paused':
        // the 15 s the server still takes saves after a pause are over: the queue stays and goes after the resume
        unawaited(_resyncClock(force: true));
      case 'attempt_locked':
        _lockedByServer('${r.detail['reason'] ?? ''}');
      case 'attempt_rejected' || 'attempt_submitted' || 'attempt_auto_submitted' || 'attempt_void':
        _finished = true;
        final res = await _api.attempt(_attemptId);
        if (mounted) _showResult(res.ok ? asMap(res.map['result']) : {'visible': false, 'state': r.code!.substring(8)});
      case 'question_not_in_paper' || 'bad_answer' || 'answer_too_large':
        // this item can never be saved: drop it so the rest of the queue flows; the student is told when it is theirs to fix
        _queue.drop(asInt(r.detail['question_id']));
        if (r.code == 'answer_too_large') appToast(examCodeText('answer_too_large'), error: true);
      case 'too_many_requests':
        return;                                      // the next tick retries
      case 'one_way_section':
        appToast(examCodeText('one_way_section'), error: true);
      case 'device_mismatch':
        appToast(examCodeText('device_mismatch'), error: true);
      default:
        if (r.status == 401 && await _renewGuest()) return;   // a guest's token ended with a pause: the next flush retries
        if (r.status == 0) return;                   // offline: the queue keeps the answers, next flush retries
        appToast(r.message, error: true);
    }
  }

  Future<void> _renewSession() async {
    final r = await _api.refreshSession(_attemptId, deviceId: widget.deviceId);
    if (r.ok && mounted) _session = '${r.map['exam_session']}';
  }

  // ── answers / navigation ──
  void _answer(PaperQuestion q, Map<String, dynamic> answer) {
    if (_locked || _finished) return;
    setState(() => _queue.put(q, answer));
    _persistPending();
  }

  /// A `file_upload` answer goes straight to the server (not through the autosave queue).
  Future<void> _uploadFile(PaperQuestion q) async {
    if (_locked || _finished) return;
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['pdf', 'docx', 'doc', 'png', 'jpg', 'jpeg']);
    if (f == null || !mounted) return;
    final bytes = kIsWeb || f.path == null ? await f.readAsBytes() : null;
    final r = await _api.uploadAnswerFile(_attemptId, q.questionId,
        fileName: f.name, bytes: bytes, path: kIsWeb ? null : f.path, session: _session, deviceId: widget.deviceId);
    if (!mounted) return;
    if (!r.ok) return appToast(examCodeText(r.code ?? '') == (r.code ?? '') ? r.message : examCodeText(r.code ?? ''), error: true);
    setState(() => q.answer = {'file': asMap(r.map['file'])});
    appToast(t('رُفع ملف إجابتك', 'Your answer file is uploaded'));
  }

  Future<void> _downloadPaper() async {
    try {
      final bytes = await _api.paperFile(widget.examId!);
      final f = widget.paperFile;
      await p8SaveBytes(bytes, '${f?['name'] ?? 'exam.pdf'}', mime: '${f?['content_type'] ?? 'application/octet-stream'}');
    } catch (e) {
      appToast(apiErrorText(ApiException.from(e)), error: true);
    }
  }

  void _goTo(int i) {
    final all = _paper.all;
    if (i < 0 || i >= all.length) return;
    if (!_paper.canNavigate(all[_index], all[i])) {
      appToast(examCodeText('one_way_section'), error: true);
      return;
    }
    setState(() => _index = i);
  }

  Future<void> _submit() async {
    if (_submitting || _finished) return;           // a second tap while the first is on its way never sends twice
    final all = _paper.all;
    final ok = await showAppSheet<bool>(
        context,
        (_) => ExamSubmitSheet(
              answered: _paper.answeredCount,
              left: _paper.onlineCount - _paper.answeredCount,
              firstLeft: [for (var i = 0; i < all.length; i++) if (!all[i].answered) i + 1].firstOrNull,
              remainingSeconds: _clock.timed ? _clock.remaining() : null,
              saved: _flagged.length,
              answeredMap: {for (final x in all) x.questionId: x.answered},
              flagged: _flagged,
              current: _index,
              // a paused exam is not browsed: its questions are covered
              onJump: _paused ? null : _move,
            ));
    if (ok != true || !mounted || _submitting || _finished) return;
    setState(() => _submitting = true);
    for (var i = 0; i < 3 && !_queue.isEmpty && !_finished; i++) {
      await _flush();
    }
    if (!mounted) return;
    if (examSubmitBlockedByQueue(queueEmpty: _queue.isEmpty || _finished, paused: _paused, lastSaveCode: _lastSaveCode)) {
      // never finalise with answers still unsaved: the student is told and the queue keeps retrying (a paused exam whose
      // grace is over refuses them for good: the hand-in from the overlay goes on)
      setState(() => _submitting = false);
      appToast(t('لم تُحفظ كل إجاباتك بعد — تحقق من الاتصال ثم أعد التسليم', 'Not all your answers are saved yet — check the connection and submit again'), error: true);
      return;
    }
    final r = await _api.submit(_attemptId, session: _session, deviceId: widget.deviceId);
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!r.ok) {
      if (r.code == 'attempt_submitted' || r.code == 'deadline_passed') {
        final res = await _api.attempt(_attemptId);
        if (mounted) _showResult(res.ok ? asMap(res.map['result']) : {'visible': false});
        return;
      }
      if (r.status == 0) {
        // D-1135: the connection dropped on the way. Never a silent tap: the answers are saved, the exam is still
        // open, and a second submit is safe (a submit that did reach the server answers attempt_submitted)
        appToast(t('انقطع الاتصال قبل التسليم — إجاباتك محفوظة. أعد التسليم عند عودة الاتصال',
            'The connection dropped before the exam was submitted — your answers are saved. Submit again when you are back online'), error: true);
        return;
      }
      await _handleFailure(r);
      return;
    }
    _finished = true;
    _showResult(asMap(r.map['result']));
  }

  void _showResult(Map<String, dynamic> result) {
    _ticker?.cancel();
    _saver?.cancel();
    _pulser?.cancel();
    _stopFaceWatch();
    _stopSoundWatch();
    unawaited(_pin.stop());
    _endCompanion();
    _cancelReturnNotice();
    _integrity.stop();
    closeExamSheets(context); // the time ran out under an open sheet: the result replaces the sitting, not the sheet
    // an invited guest (D-2463) has no account to read a result with: a thank-you instead
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ExamGuestPass.active ? GuestExamDonePage(title: widget.examTitle) : ExamResultScreen(result: result, examTitle: widget.examTitle)));
  }

  /// Which way the last move went: the next question comes in from the reading end, the previous one from the start.
  bool _forward = true;

  @override
  Widget build(BuildContext context) {
    final all = _paper.all;
    final q = all.isEmpty ? null : all[_index.clamp(0, all.length - 1)];
    final left = examShownLeft(running: _clock.remaining(), paused: _paused, frozen: _pause?.secondsLeft);
    // the exam hall: the lock screen over the paper, the counted warning and the full-screen ask above it, the leave
    // overlay over everything
    final lockScreen = _hallLock || (_lockChecking && !_locked);
    final warn = _warnShown;
    // C4: the camera pill (dots + self view), a stopped camera with its retry, the face warnings from the server
    // K11: the pill is ALWAYS on while a sensor is in use (camera and / or the phone's microphone), even before the
    // camera runs and after it stopped, with where each comes from and what is kept; a tap says it all
    final watching = _faceWatch != null && _faceState.status != ProctorFaceStatus.off;
    final camPill = _proctor.usesCamera ? (watching ? _cameraPill : (_locked ? PillSensor.lost : PillSensor.starting)) : null;
    final micPill = _micPill;
    final phoneEnded = _companionEnded;
    final phoneLost = _companionLost;
    final cameraLost = watching && _cameraPill == PillSensor.lost && !(_cameraViaPhone && phoneEnded);
    final capture = _proctor.capture;
    final pillLine = capturePillLine(known: capture.known, photos: capture.photos, videoOrAudio: capture.videoStored || capture.audioStored);
    final sensors = camPill != null || micPill != null;
    bool fine(PillSensor? x) => x == null || x == PillSensor.on || x == PillSensor.limited;
    final sensorsFine = fine(camPill) && fine(micPill);
    Future<void> captureInfo() => showCaptureInfoSheet(context,
        facts: capture,
        camera: camPill,
        mic: micPill,
        cameraFromPhone: _cameraViaPhone,
        micFromPhone: _micViaPhone,
        onSelfView: _selfView == null || _selfViewOpen ? null : () => setState(() => _selfViewOpen = true));
    final notes = <Widget>[
      // the bar's own pill says it while all is well; the full one shows the self view, and whatever is not running
      if (sensors && !_finished && ((_selfViewOpen && _selfView != null) || !sensorsFine))
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ProctorStatusPill(
            camera: camPill,
            mic: micPill,
            cameraFromPhone: _cameraViaPhone,
            micFromPhone: _micViaPhone,
            line: pillLine,
            selfView: _selfView,
            expanded: _selfViewOpen,
            onToggle: () => setState(() => _selfViewOpen = !_selfViewOpen),
            onInfo: captureInfo,
          ),
        ),
      if (phoneEnded || phoneLost)
        CompanionLostOverlay(
          ended: phoneEnded,
          graceLeft: phoneEnded ? null : _companionGraceLeft,
          graceTotal: _proctor.companion?.graceSeconds ?? 0,
          onRePair: _companion is ExamCompanionSession ? _rePair : null,
          rePairing: _rePairing,
        ),
      if (cameraLost) CameraLostOverlay(onRetry: _retryCamera, retrying: _cameraRetrying),
      if (warn != null && kFaceWarnCategories.contains(warn.category))
        LookAwayWarning(
          category: warn.category,
          count: warn.count!,
          max: warn.max!,
          consequence: proctorConsequenceOf(_proctor, warn.category),
          onClose: () => setState(() => _warnShown = null),
        )
      else if (warn != null)
        ProctorWarnBanner(
          category: warn.category,
          count: warn.count!,
          max: warn.max!,
          consequence: proctorConsequenceOf(_proctor, warn.category),
          onClose: () => setState(() => _warnShown = null),
        ),
      if (_fullscreenAsk) FullscreenAskBar(onEnter: _enterFullscreen),
    ];
    final hallNotes = lockScreen || notes.isEmpty
        ? null
        // loose: the notes take what they need, at most a share of a small phone's height, and scroll past it
        : Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < notes.length; i++) ...[if (i > 0) AppSpace.gapXs, notes[i]],
              ]),
            ),
          );
    final away = _leave;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // the strict hall's pinned sitting (D-2492): Back does nothing until the exam is handed in (or locked)
        if (_proctor.pinScreen && !_locked && !_finished) {
          showAppNotice(t('ما تقدر تطلع قبل ما تسلّم الاختبار', 'You cannot leave before you hand in the exam'));
          return;
        }
        final leave = await appConfirm(context,
            message: t('إجاباتك محفوظة ويمكنك المتابعة لاحقًا. هل تريد الخروج الآن؟', 'Your answers are saved and you can continue later. Leave now?'),
            confirmLabel: t('خروج', 'Leave'));
        if (leave && context.mounted) {
          await _flush();
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: AppAreaScope(area: AppArea.exam, child: Stack(children: [BasePage(
        key: const ValueKey('exam.taking'),
        appBar: ExamSitBar(
          title: widget.examTitle,
          // under the title: whether every answer reached the server
          subtitle: q == null ? null : xw(_queue.isEmpty ? 'xw_p8_saved' : 'xw_p8_saving'),
          saved: q == null ? null : _queue.isEmpty,
          statusLabel: _queue.isEmpty
              ? t('كل الإجابات محفوظة', 'All answers saved')
              : t('جارٍ حفظ ${_queue.length} إجابة', 'Saving ${_queue.length} answers'),
          actions: [
            if (MediaQuery.sizeOf(context).width >= Breakpoints.mobile) const HelpInfoButton(pageId: 'exam.taking'),
            if (widget.hasPaperFile && widget.examId != null)
              AppIconButton(onPressed: _downloadPaper, icon: Icons.file_download_outlined, tooltip: t('ملف الامتحان', 'Exam file')),
            if (sensors && !_finished)
              ExamProctorPill(
                lost: !fine(camPill) && camPill != PillSensor.starting || !fine(micPill) && micPill != PillSensor.starting,
                semantics: ProctorStatusPill.labelOf(
                    camera: camPill, mic: micPill, cameraFromPhone: _cameraViaPhone, micFromPhone: _micViaPhone, line: pillLine),
                onTap: captureInfo,
              ),
            ExamTimerChip(remainingSeconds: left, timed: _paused ? _pause?.secondsLeft != null : _clock.timed, totalSeconds: _totalSeconds),
          ],
        ),
        child: lockScreen
            ? ExamLockedScreen(checking: !_locked, reason: proctorLockReasonText(_lockReason), onLeave: _leaveLocked)
            : q == null
            ? AppEmpty(icon: Icons.quiz_outlined, title: t('لا توجد أسئلة إلكترونية في هذه الورقة', 'No online questions in this paper'))
            : LayoutBuilder(builder: (context, page) {
                final wide = page.maxWidth >= Breakpoints.desktop;
                final answeredMap = {for (final x in all) x.questionId: x.answered};
                final ids = [for (final x in all) x.questionId];
                void openGrid() => showExamQuestionGrid(context, answered: answeredMap, questionIds: ids, current: _index, onJump: _move, flagged: _flagged,
                    onSubmit: _locked || _submitting ? null : _submit, helpPageId: 'exam.taking');
                final question = Expanded(
                  // Enter in an answer box goes to the next question — never to "Submit" (web / desktop keyboards)
                  child: EnterSubmits(
                    onSubmit: _index < all.length - 1 ? () => _goTo(_index + 1) : null,
                    child: ExamQuestionSwap(
                      forward: _forward,
                      child: ExamQuestionCard(
                        key: ValueKey('q.${q.questionId}.$_restored'),
                        question: q,
                        number: _index + 1,
                        section: _paper.sections[q.sectionIndex],
                        enabled: !_locked && !_finished,
                        onAnswer: (a) => _answer(q, a),
                        onPickFile: () => _uploadFile(q),
                        attemptId: _attemptId,
                        flagged: _flagged.contains(q.questionId),
                        onFlag: () => setState(() => _flagged.contains(q.questionId) ? _flagged.remove(q.questionId) : _flagged.add(q.questionId)),
                        saved: _queue.isEmpty,
                      ),
                    ),
                  ),
                );
                final progress = ExamProgressBar(index: _index, total: all.length, answered: _paper.answeredCount, locked: _locked, lockReason: _lockReason,
                    warning: _warning, pendingSaves: _queue.length, answeredFlags: [for (final x in all) x.answered],
                    savedFlags: [for (final x in all) _flagged.contains(x.questionId)], onOpenGrid: wide ? null : openGrid,
                    width: wide ? AppWidth.content : AppWidth.reading);
                final nav = ExamNavBar(
                  index: _index,
                  total: all.length,
                  canBack: _index > 0 && _paper.canNavigate(q, all[_index - 1]),
                  submitting: _submitting,
                  onBack: () => _move(_index - 1),
                  onNext: () => _move(_index + 1),
                  onJump: (i) => _move(i),
                  answered: answeredMap,
                  questionIds: ids,
                  onSubmit: _locked ? null : _submit,
                  showGrid: !wide,
                  onGrid: openGrid,
                  flagged: _flagged,
                  width: wide ? AppWidth.full : AppWidth.reading,
                );
                if (!wide) return Column(children: [?hallNotes, progress, question, nav]);
                // wide (Stu2Exams web): the question, and the questions card beside it with "Hand in the exam"
                return Column(children: [
                  ?hallNotes,
                  progress,
                  Expanded(
                    child: ExamPageWidth(
                      width: AppWidth.content,
                      builder: (side) => Padding(
                        padding: EdgeInsets.symmetric(horizontal: side - AppSpace.md),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: Column(children: [question])),
                          Padding(
                            padding: const EdgeInsetsDirectional.only(top: AppSpace.md, end: AppSpace.md),
                            child: SizedBox(
                              width: AppWidth.control - AppTouch.min,
                              child: ExamQuestionPanel(
                                answered: answeredMap,
                                questionIds: ids,
                                current: _index,
                                onJump: _move,
                                flagged: _flagged,
                                onSubmit: _locked || _submitting ? null : _submit,
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  nav,
                ]);
              }),
      ),
        if (_paused && !_locked)
          Positioned.fill(child: ExamPausedOverlay(note: _pause!.note, secondsLeft: _pause!.secondsLeft, onSubmit: _submitting ? null : _submit)),
        if (away != null && !_locked && !_lockChecking && !_paused)
          Positioned.fill(
            child: LeaveWarningOverlay(
              seconds: away.remaining(),
              total: _proctor.leave.seconds,
              consequence: _proctor.leave.consequence,
              onReturn: _returnTapped,
            ),
          ),
      ])),
    );
  }

  /// [_goTo] that remembers the direction for the question's entrance.
  void _move(int i) {
    _forward = i >= _index;
    _goTo(i);
  }
}

// ═══════════════════════════ presentational pieces (plain values; under the layout harness) ═══════════════════════

/// The time left (S02): a pill with the clock and the digits; the last five minutes on the full orange, the last minute
/// on the danger colour, each with its own glyph so the colour is never the only signal. The thin ring around the clock
/// empties with the sitting.
class ExamTimerChip extends StatelessWidget {
  const ExamTimerChip({super.key, required this.remainingSeconds, required this.timed, this.totalSeconds});
  final int? remainingSeconds;

  /// The whole sitting: the ring shows the share that is left (null: a full ring).
  final int? totalSeconds;
  final bool timed;

  static const double _ring = AppIconSize.lg;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!timed || remainingSeconds == null) return const SizedBox.shrink();
    final urgent = remainingSeconds! <= 300;
    final last = remainingSeconds! <= 60;
    final mins = (remainingSeconds! / 60).ceil();
    final warm = c.kit.warmTone, live = c.kit.live;
    final fill = last ? live.color : (urgent ? warm.color : warm.tint);
    final ink = last ? appInkOn(context, c.onHero, fill) : appInkOn(context, urgent ? c.textDark : warm.ink, fill);
    final share = totalSeconds == null || totalSeconds! <= 0 ? 1.0 : (remainingSeconds! / totalSeconds!).clamp(0.0, 1.0);
    // screen readers hear the time left once a minute (the label changes per minute), not every second
    return Semantics(
      label: t('الوقت المتبقي $mins دقيقة', '$mins minutes left'),
      liveRegion: urgent,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.xxs),
        child: Center(
          child: AnimatedContainer(
            duration: AppMotion.of(context).base,
            curve: AppEase.out,
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
            padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: _ring,
                  child: Stack(alignment: Alignment.center, children: [
                    Positioned.fill(
                      child: CircularProgressIndicator(
                        value: share,
                        strokeWidth: AppBorder.focus,
                        strokeCap: StrokeCap.round,
                        color: ink,
                        backgroundColor: ink.withValues(alpha: .18),
                      ),
                    ),
                    Icon(last ? Icons.hourglass_bottom_rounded : (urgent ? Icons.hourglass_top_rounded : Icons.schedule_rounded),
                        size: AppIconSize.xs, color: ink),
                  ]),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              Text(appDigits(clockText(remainingSeconds!)),
                  key: const ValueKey('exam.timer'),
                  textDirection: TextDirection.ltr,
                  style: AppType.bodyStrong(context).copyWith(
                      color: ink, fontWeight: FontWeight.w700, height: 1.2, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Where the student is (S02): "Question 3 of 7", "2 answered · 1 flagged", and a strip with one segment per question
/// (answered petrol, flagged orange, the open one ringed in orange), or one bar on a very long paper. A tap opens the
/// questions on a phone.
class ExamProgressBar extends StatelessWidget {
  const ExamProgressBar({super.key, required this.index, required this.total, required this.answered, required this.locked, this.lockReason,
      this.warning, required this.pendingSaves, this.answeredFlags, this.savedFlags, this.onOpenGrid,
      this.width = AppWidth.reading});
  final int index;
  final int total;
  final int answered;
  final bool locked;
  final String? lockReason;
  final String? warning;
  final int pendingSaves;

  /// One flag per question in paper order: drawn as segments (null = a single bar).
  final List<bool>? answeredFlags;

  /// The questions saved for review, in paper order (the sun segments).
  final List<bool>? savedFlags;

  /// Tapping the strip opens the questions (phones: Stu2Exams has no Questions button).
  final VoidCallback? onOpenGrid;

  /// The page's width role: the strip lines up with the page under it.
  final AppWidth width;

  /// Past this many questions the segments get too thin to read: one bar instead.
  static const int maxSegments = 60;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final flags = answeredFlags;
    final flagged = savedFlags?.where((x) => x).length ?? 0;
    final meta = AppType.meta(context);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Flexible(
          child: Text(xwFill('xw_p8_question_of', {'n': appDigits('${index + 1}'), 'all': appDigits('$total')}),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: meta.copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: AppSpace.xs),
        Flexible(
          child: Text(
              [
                xwFill('xw_p8_answered', {'n': appDigits('$answered')}),
                if (flagged > 0) xwFill('xw_p8_flagged', {'n': appDigits('$flagged')}),
              ].join(' · '),
              maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: meta),
        ),
      ]),
      const SizedBox(height: AppSpace.xs),
      ExcludeSemantics(
        child: flags != null && flags.length == total && total <= maxSegments
            ? _SegmentStrip(flags: flags, current: index, saved: savedFlags)
            : AppFill(
                value: total == 0 ? 0 : answered / total,
                builder: (_, v) => _SegmentStrip.bar(context, v),
              ),
      ),
    ]);
    return ExamPageWidth(width: width, builder: (side) => Padding(
      padding: EdgeInsetsDirectional.fromSTEB(side, AppSpace.sm, side, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (onOpenGrid == null)
          body
        else
          Semantics(
            button: true,
            label: '${t('الأسئلة', 'Questions')}، ${t('أُجيب $answered من $total', '$answered of $total answered')}',
            child: InkWell(onTap: onOpenGrid, borderRadius: BorderRadius.circular(AppRadius.chip), child: body),
          ),
        if (locked)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: AppBanner(icon: Icons.lock_rounded, color: c.warning, text: '${examCodeText('attempt_locked')}${integrityReasonText(lockReason) == null ? '' : ' (${integrityReasonText(lockReason)})'}'),
          )
        else if (warning != null)
          Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: AppBanner(icon: Icons.warning_amber_rounded, color: c.warning, text: warning!)),
      ]),
    ));
  }
}

/// What an integrity category means, in words (D-1135: the raw key such as "other_app" reached the student); null for
/// an empty or unknown one, so the caller leaves it out rather than show a code.
String? integrityReasonText(String? category) {
  final c = (category ?? '').trim();
  if (c.isEmpty) return null;
  final label = proctorKindLabel(c); // the hall's kinds too (camera_off, companion_lost, …)
  return label == c ? null : label;
}

/// The progress strip: a segment per question, answered = the primary, flagged = the orange, unanswered = the track,
/// the open one in ink inside an orange ring.
class _SegmentStrip extends StatelessWidget {
  const _SegmentStrip({required this.flags, required this.current, this.saved});
  final List<bool> flags;
  final int current;
  final List<bool>? saved;

  static const double height = AppSpace.xxs + AppSpace.hair;

  /// A single bar at [fraction] (very long papers).
  static Widget bar(BuildContext context, double fraction) {
    final c = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: SizedBox(
        height: height,
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: c.kit.track)),
          FractionallySizedBox(alignment: AlignmentDirectional.centerStart, widthFactor: fraction.clamp(0.0, 1.0), heightFactor: 1, child: ColoredBox(color: AppAreaScope.of(context).a)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final warm = c.kit.warmTone.color;
    return SizedBox(
      height: AppSpace.sm,
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        for (var i = 0; i < flags.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.xxs),
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.of(context).fast,
              curve: AppEase.out,
              height: i == current ? AppSpace.sm - AppSpace.hair : height,
              decoration: BoxDecoration(
                color: i == current ? c.kit.ink : ((saved?.length == flags.length && saved![i]) ? warm : (flags[i] ? set.a : c.kit.track)),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: i == current ? Border.all(color: warm, width: AppBorder.focus) : null,
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// A question's entrance: the next one comes in a short way from the reading end while the last one leaves, the
/// previous one from the start (it follows Next / Back). One move, 220 ms, nothing under Reduce motion.
class ExamQuestionSwap extends StatelessWidget {
  const ExamQuestionSwap({super.key, required this.forward, required this.child});
  final bool forward;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // the share of the width the question travels: enough to read as a page turn, short enough to never feel slow
    const travel = 0.06;
    final from = (forward ? travel : -travel) * (rtl ? -1 : 1);
    return AnimatedSwitcher(
      duration: AppMotion.of(context).base,
      switchInCurve: AppEase.out,
      switchOutCurve: AppEase.out,
      layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
      transitionBuilder: (child, animation) {
        final entering = child.key == this.child.key;
        final offset = Tween<Offset>(begin: Offset(entering ? from : -from, 0), end: Offset.zero).animate(animation);
        return FadeTransition(opacity: animation, child: SlideTransition(position: offset, child: child));
      },
      child: child,
    );
  }
}

/// The letter that marks an option: أ ب ج … in Arabic, A B C … in English, a number past the alphabet.
String examOptionMark(int i) {
  const ar = ['أ', 'ب', 'ج', 'د', 'هـ', 'و', 'ز', 'ح', 'ط', 'ي'];
  return t(i < ar.length ? ar[i] : '${i + 1}', i < 26 ? String.fromCharCode(65 + i) : '${i + 1}');
}

class ExamQuestionCard extends StatefulWidget {
  const ExamQuestionCard({super.key, required this.question, required this.section, required this.enabled, required this.onAnswer, this.onPickFile, this.attemptId, this.mediaApi, this.imageBytes, this.imageOmitted = false, this.number, this.flagged = false, this.onFlag, this.saved = true, this.reveal, this.imageLoader, this.pointsBadge, this.embedded = false});
  final PaperQuestion question;

  /// Drawn as one block inside another scrolling page (the student's returned answers): no scroll and no page padding
  /// of its own. False (the default) = the sitting's own scrolling page.
  final bool embedded;

  /// The answer key drawn on the question (a preview in key mode, a student's returned answers): the right choices in
  /// the ok tint with a check, a wrong pick in the live tint with a cross, the model answer and rubric under it.
  /// Null (the default) = the sitting, unchanged. Pass `enabled: false` with it: a revealed question is read-only.
  final QuestionReveal? reveal;

  /// Loads a question image by its media id when there is no attempt (a teacher's preview). Used only when [attemptId] is null.
  final Future<Uint8List> Function(String id)? imageLoader;

  /// The marks as a pill at the end of the header («٢ درجة», «درجتك ٢ من ٣»); null = the marks stay in the hint line.
  final String? pointsBadge;

  /// "Save for review" (this sitting only); null [onFlag]: no pill.
  final bool flagged;
  final VoidCallback? onFlag;

  /// Every answer reached the server (the written answer's "24 words, saved").
  final bool saved;
  final PaperSection section;
  final bool enabled;
  final void Function(Map<String, dynamic> answer) onAnswer;

  /// `file_upload`: pick and upload the answer file.
  final VoidCallback? onPickFile;

  /// The attempt the paper belongs to: with it the question's image is shown (null = no image, e.g. offline sittings).
  final int? attemptId;
  final QuestionMediaApi? mediaApi;

  /// Offline sittings: the image's bytes handed in directly (from the decrypted package), and [imageOmitted] when the
  /// package left the image out, which shows its alt text. Used only when [attemptId] is null.
  final Uint8List? imageBytes;
  final bool imageOmitted;

  /// The question's number on the whole paper (null = its place in its section).
  final int? number;

  @override
  State<ExamQuestionCard> createState() => _ExamQuestionCardState();
}

class _ExamQuestionCardState extends State<ExamQuestionCard> {
  /// An ordering list taller than this many rows scrolls inside the sheet.
  static const double _orderRowsShown = 6.5;

  /// The question's number at the start of its row (`.ex-qk b`).
  static const double _numberBox = 34;

  /// The unit picker beside a numeric answer.
  static const double _unitWidth = AppTouch.min * 2.5;

  /// A number's box never grows past this (`.ex-num`).
  static const double _numberWidth = 360;

  late TextEditingController _text;
  late List<TextEditingController> _blanks;
  late TextEditingController _unit;

  @override
  void initState() {
    super.initState();
    final a = widget.question.answer ?? const {};
    _text = TextEditingController(text: '${a['text'] ?? a['value'] ?? ''}');
    _unit = TextEditingController(text: '${a['unit'] ?? ''}');
    final n = (widget.question.body['blanks_count'] as num?)?.toInt() ?? RegExp(r'_{3,}').allMatches(widget.question.prompt).length.clamp(1, 20);
    final saved = (a['blanks'] as List?)?.map((e) => '$e').toList() ?? const <String>[];
    _blanks = List.generate(n, (i) => TextEditingController(text: i < saved.length ? saved[i] : ''));
  }

  @override
  void dispose() {
    _text.dispose();
    _unit.dispose();
    for (final b in _blanks) {
      b.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = widget.question;
    final a = q.answer ?? const {};
    final points = q.points == q.points.roundToDouble() ? q.points.toInt().toString() : q.points.toString();
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    final inline = q.type == 'fill_blank' && ExamBlankLine.fits(q.prompt, _blanks.length);
    return ExamPageWidth(
      width: AppWidth.reading,
      builder: (side) => ListView(
          shrinkWrap: widget.embedded,
          physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
          padding: widget.embedded ? EdgeInsets.zero : EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.xl),
          children: [
        if (widget.section.title.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, bottom: AppSpace.sm),
            child: Row(children: [
              Expanded(
                child: Text(widget.section.title,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
              ),
              if (widget.section.oneWay) ...[
                const SizedBox(width: AppSpace.xs),
                Flexible(child: AppStatusBadge(label: t('اتجاه واحد', 'one way'), icon: Icons.arrow_forward_rounded, dense: true)),
              ],
            ]),
          ),
        // the question's card (S02): what to do and the marks, "Flag for review" at the end, then the prompt. The number
        // is on the strip above; a question drawn away from its strip (a preview, the returned paper) carries its own.
        AppCard(
            padding: EdgeInsets.all(wide ? AppSpace.lg : AppSpace.md + AppSpace.hair),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                if (widget.onFlag == null) ...[
                  ExcludeSemantics(
                    child: Container(
                      constraints: const BoxConstraints(minWidth: _numberBox, minHeight: _numberBox),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                      decoration: BoxDecoration(color: AppAreaScope.of(context).tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
                      child: Text(appDigits('${widget.number ?? q.index + 1}'),
                          style: AppType.label(context).copyWith(color: AppAreaScope.of(context).ink, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                ],
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                      decoration: BoxDecoration(color: AppAreaScope.of(context).tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
                      child: Text(widget.pointsBadge == null ? examTypeHint(q.type, points) : examTypeWhat(q.type),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppType.label(context).copyWith(color: AppAreaScope.of(context).ink, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                if (widget.pointsBadge != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  Flexible(child: AppStatusBadge(label: widget.pointsBadge!, tone: AppTone.brand, dense: true)),
                ],
                if (widget.reveal?.verdict != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  ExamVerdictMark(verdict: _verdictOf(widget.reveal!.verdict!)),
                ],
                if (widget.onFlag != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppWidth.chip + AppSpace.xl),
                    child: ExamFlagPill(flagged: widget.flagged, onTap: widget.onFlag),
                  ),
                ],
              ]),
              const SizedBox(height: AppSpace.sm + AppSpace.hair),
              if (!inline)
                ExamRichText(q.prompt,
                    style: AppType.section(context).copyWith(fontFamilyFallback: AppFonts.fallback, fontSize: wide ? 20 : 17.5, height: 1.75, fontWeight: FontWeight.w700)),
              if (q.image != null && widget.attemptId != null) ...[
                const SizedBox(height: AppSpace.md),
                Center(child: QuestionImage.attempt(attemptId: widget.attemptId!, media: QuestionMedia(q.image!.id, q.image!.alt), api: widget.mediaApi)),
              ],
              if (q.image != null && widget.attemptId == null && widget.imageLoader != null) ...[
                const SizedBox(height: AppSpace.md),
                Center(child: QuestionImage(
                    cacheKey: 'loader:${q.questionId}:${q.image!.id}', load: () => widget.imageLoader!(q.image!.id), alt: q.image!.alt, maxHeight: 260)),
              ],
              if (q.image != null && widget.attemptId == null && widget.imageLoader == null && (widget.imageBytes != null || widget.imageOmitted)) ...[
                const SizedBox(height: AppSpace.md),
                Center(child: _InlineQuestionImage(bytes: widget.imageBytes, alt: q.image!.alt)),
              ],
              if (!inline) const SizedBox(height: AppSpace.sm + AppSpace.hair),
              ..._body(context, q, a),
              if (widget.reveal != null) _RevealBlock(reveal: widget.reveal!),
            ]),
        ),
      ]),
    );
  }

  /// The reveal state of one option: a right choice, or the student's wrong pick; null when nothing is revealed.
  ExamOptionReveal? _optionReveal(String id) {
    final r = widget.reveal;
    if (r == null) return null;
    if (r.correctIds.contains(id)) return ExamOptionReveal.correct;
    if (r.studentPickIds.contains(id)) return ExamOptionReveal.wrong;
    return null;
  }

  bool _picked(String id, bool local) => local || (widget.reveal?.studentPickIds.contains(id) ?? false);

  List<Widget> _body(BuildContext context, PaperQuestion q, Map<String, dynamic> a) {
    final enabled = widget.enabled;
    switch (q.type) {
      case 'mcq_single':
        return [
          for (final (i, o) in q.options.indexed)
            ExamOptionTile(text: '${o['text'] ?? o['id']}', mark: examOptionMark(i), selected: '${a['option'] ?? ''}' == '${o['id']}', last: i == q.options.length - 1,
                reveal: _optionReveal('${o['id']}'), picked: _picked('${o['id']}', '${a['option'] ?? ''}' == '${o['id']}'),
                onTap: enabled ? () => widget.onAnswer(encodeSingle('${o['id']}')) : null),
        ];
      case 'mcq_multi':
        final chosen = ((a['options'] as List?) ?? const []).map((e) => '$e').toSet();
        return [
          for (final (i, o) in q.options.indexed)
            ExamOptionTile(text: '${o['text'] ?? o['id']}', mark: examOptionMark(i), selected: chosen.contains('${o['id']}'), multi: true, last: i == q.options.length - 1,
                reveal: _optionReveal('${o['id']}'), picked: _picked('${o['id']}', chosen.contains('${o['id']}')),
                onTap: enabled ? () {
                  final next = Set<String>.from(chosen);
                  next.contains('${o['id']}') ? next.remove('${o['id']}') : next.add('${o['id']}');
                  widget.onAnswer(encodeMulti(next));
                } : null),
        ];
      case 'true_false':
        return [
          ExamTrueFalse(
              value: a['value'] is bool ? a['value'] as bool : null, onPick: enabled ? (v) => widget.onAnswer(encodeTrueFalse(v)) : null),
        ];
      case 'fill_blank':
        if (ExamBlankLine.fits(q.prompt, _blanks.length)) {
          return [
            ExamBlankLine(
              prompt: q.prompt,
              blanks: _blanks,
              enabled: enabled,
              bank: ((q.body['bank'] as List?) ?? const []).map((e) => '$e').toList(),
              onChanged: () => widget.onAnswer(encodeBlanks([for (final b in _blanks) b.text])),
            ),
          ];
        }
        return [
          for (var i = 0; i < _blanks.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: AppField(
                controller: _blanks[i],
                enabled: enabled,
                label: t('الفراغ ${i + 1}', 'Blank ${i + 1}'),
                onChanged: (_) => widget.onAnswer(encodeBlanks([for (final b in _blanks) b.text])),
              ),
            ),
        ];
      case 'matching':
        final left = ((q.body['left'] as List?) ?? const []).map((e) => '$e').toList();
        final right = ((q.body['right'] as List?) ?? const []).map((e) => '$e').toList();
        final pairs = Map<String, String>.from(((a['pairs'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v')));
        // Stu2Exams: tap an item, then its value (the same answer as before: left → right)
        return [
          ExamMatchBoard(left: left, right: right, pairs: pairs, onChanged: enabled ? (p) => widget.onAnswer(encodeMatching(p)) : null),
        ];
      case 'ordering':
        final items = ((q.body['items'] as List?) ?? const []).map((e) => '$e').toList();
        final order = ((a['order'] as List?) ?? items).map((e) => '$e').toList();
        const row = AppTouch.primary + AppSpace.xs;
        return [SizedBox(
          height: (order.length * row).toDouble().clamp(row, row * _orderRowsShown),
          child: ReorderableListView(
            buildDefaultDragHandles: enabled,
            onReorder: (from, to) {
              final next = List<String>.from(order);
              final item = next.removeAt(from);
              next.insert(to > from ? to - 1 : to, item);
              widget.onAnswer(encodeOrdering(next));
            },
            children: [
              for (var i = 0; i < order.length; i++)
                Padding(
                  key: ValueKey('ord.${order[i]}'),
                  padding: const EdgeInsets.only(bottom: AppSpace.xs),
                  child: _OrderRow(position: i + 1, text: order[i]),
                ),
            ],
          ),
        )];
      case 'numeric':
        final units = ((q.body['units'] as List?) ?? const []).map((e) => '$e').toList();
        final set = AppAreaScope.of(context);
        final only = units.length == 1 ? units.first : null;
        final edge = OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.tile), borderSide: BorderSide(color: Color.lerp(set.tint, set.a, .35)!, width: AppBorder.focus));
        // `.ex-num`: one large box, the unit beside it
        return [Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _numberWidth),
              child: Semantics(
                label: t('القيمة', 'Value'),
                child: TextField(
                  inputFormatters: const [AppLatinDigits()], controller: AppDigitsController(_text),
                  enabled: enabled,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.end,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  style: appFieldTextStyle(context).copyWith(fontSize: 22, fontWeight: FontWeight.w700),
                  decoration: appFieldDecoration(context, enabled: enabled).copyWith(
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                    enabledBorder: edge,
                    border: edge,
                    disabledBorder: edge,
                    focusedBorder: edge.copyWith(borderSide: BorderSide(color: set.a, width: AppBorder.focus)),
                  ),
                  onChanged: (v) => widget.onAnswer(encodeNumeric(v, unit: only ?? _unit.text)),
                ),
              ),
            ),
          ),
          if (only != null) ...[
            const SizedBox(width: AppSpace.xs),
            Container(
              constraints: const BoxConstraints(minHeight: AppTouch.primary + AppSpace.xxs, maxWidth: _unitWidth),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(only,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
              ),
            ),
          ] else if (units.isNotEmpty) ...[
            const SizedBox(width: AppSpace.sm),
            SizedBox(width: _unitWidth, child: AppDropdown<String>(
              value: _unit.text.isEmpty ? null : _unit.text,
              items: [for (final u in units) DropdownMenuItem(value: u, child: Text(u))],
              onChanged: enabled ? (u) { _unit.text = u ?? ''; widget.onAnswer(encodeNumeric(_text.text, unit: _unit.text)); } : null,
            )),
          ],
        ])];
      case 'short_answer':
      case 'essay':
        return [TextField(controller: _text, enabled: enabled, minLines: q.type == 'essay' ? 6 : 2, maxLines: q.type == 'essay' ? 20 : 4,
            style: appFieldTextStyle(context),
            decoration: appFieldDecoration(context, hint: t('اكتب إجابتك هنا', 'Write your answer here'), enabled: enabled),
            onChanged: (v) => widget.onAnswer(encodeText(v))),
          if (q.type == 'essay')
            ListenableBuilder(listenable: _text, builder: (_, _) => ExamWordCount(text: _text.text, saved: widget.saved)),
        ];
      case 'file_upload':
        final file = a['file'] is Map ? asMap(a['file']) : null;
        // Stu2Exams: the dashed "take a photo or upload it" box, then the uploaded file with "Change it"
        return [
          ExamUploadZone(fileName: file == null ? null : '${file['name'] ?? ''}', onPick: enabled ? widget.onPickFile : null),
        ];
      default:
        return [const ExamPaperNote()];
    }
  }
}

/// How an option is revealed against the answer key.
enum ExamOptionReveal { correct, wrong }

/// One choice of a question (S02): its letter (or [markIcon]) in a quiet box at the start; chosen, the row takes the
/// brand tint inside a brand edge, the letter box fills and a check stands at the end, so the choice reads by shape as
/// well as colour. A multi-choice question keeps its square box at the end. A press squashes (M9).
class ExamOptionTile extends StatelessWidget {
  const ExamOptionTile({super.key, required this.text, required this.selected, this.mark, this.markIcon, this.multi = false, this.last = false, this.onTap, this.reveal, this.picked = false});
  final String text;

  /// The answer key on this choice (default null: the sitting): [ExamOptionReveal.correct] = ok tint with a check,
  /// [ExamOptionReveal.wrong] = the student's wrong pick, live tint with a cross. [picked] outlines the student's choice.
  final ExamOptionReveal? reveal;
  final bool picked;

  /// The last choice keeps no room under it.
  final bool last;
  final bool selected;
  final String? mark;
  final IconData? markIcon;
  final bool multi;
  final VoidCallback? onTap;

  static const double _markSize = AppSpace.xl + AppSpace.xxs;
  static const double _ringSize = AppSpace.lg + AppSpace.xxs;

  /// From this row width the ring at the end is drawn (below it the letter box carries the check).
  static const double _wideFrom = AppTouch.min * 5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final motion = AppMotion.of(context);
    final enabled = onTap != null;
    final rv = reveal;
    final tone = rv == null ? null : (rv == ExamOptionReveal.correct ? c.kit.ok : c.kit.live);
    final markBox = AnimatedContainer(
      duration: motion.fast,
      curve: AppEase.out,
      width: _markSize,
      height: _markSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone != null ? tone.tint : selected ? set.a : c.inputBg, borderRadius: BorderRadius.circular(AppRadius.glyph)),
      child: tone != null
          ? Icon(rv == ExamOptionReveal.correct ? Icons.check_rounded : Icons.close_rounded, size: AppIconSize.md, color: tone.ink)
          : markIcon != null
          ? Icon(markIcon, size: AppIconSize.md, color: selected ? c.onHero : set.ink)
          : Text(mark ?? '', style: AppType.bodyStrong(context).copyWith(color: selected ? c.onHero : c.textDark)),
    );
    // a narrow row keeps the words: the end ring folds into the letter box (it fills and the check shows there)
    Widget markFor(bool narrow) => tone != null || !narrow || !selected
        ? markBox
        : AnimatedContainer(
            duration: motion.fast,
            width: _markSize,
            height: _markSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: set.a, borderRadius: BorderRadius.circular(AppRadius.glyph)),
            child: Icon(Icons.check_rounded, size: AppIconSize.md, color: c.onHero),
          );
    final ring = !multi ? Icon(Icons.check_rounded, size: AppIconSize.md, color: selected ? set.ink : Colors.transparent) : AnimatedContainer(
      duration: motion.fast,
      curve: AppEase.out,
      width: _ringSize,
      height: _ringSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? set.a : c.cardBg,
        borderRadius: BorderRadius.circular(AppSpace.xs),
        border: Border.all(color: selected ? set.a : Color.lerp(set.tint, set.a, .2)!, width: AppBorder.focus),
      ),
      child: selected ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero) : null,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.sm - AppSpace.hair),
      child: Semantics(
        container: true,
        button: true,
        enabled: enabled,
        checked: selected,
        inMutuallyExclusiveGroup: !multi,
        label: rv == null
            ? text
            : '$text, ${rv == ExamOptionReveal.correct ? t('الإجابة الصحيحة', 'correct answer') : t('إجابة خاطئة', 'wrong answer')}',
        excludeSemantics: true,
        onTap: onTap,
        child: AppJelly(
          enabled: enabled,
          wide: true,
          child: AnimatedContainer(
            duration: motion.fast,
            curve: AppEase.out,
            decoration: BoxDecoration(
              color: tone != null ? tone.tint : selected ? set.tint : c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(
                  color: tone != null ? (picked ? tone.ink : tone.color) : selected ? set.a : c.kit.line,
                  width: tone != null && picked ? AppBorder.focus : AppBorder.strong),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.xs),
                    child: LayoutBuilder(builder: (context, box) {
                      final narrow = box.maxWidth < _wideFrom;
                      return Row(children: [
                        markFor(narrow),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: ExamRichText(text,
                              style: AppType.bodyStrong(context).copyWith(
                                  fontFamilyFallback: AppFonts.fallback, fontSize: 16.5, color: enabled || selected ? c.textDark : c.textMedium, fontWeight: FontWeight.w700)),
                        ),
                        if (!narrow && tone == null) ...[
                          const SizedBox(width: AppSpace.sm),
                          AppPop(trigger: selected, child: ring),
                        ],
                      ]);
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One row of an ordering question: its place, the text, the drag handle.
class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.position, required this.text});
  final int position;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    // the same white well as a choice: its place in the tinted box, the handle at the end (drawn by the list where a
    // mouse drags, by the row on a phone, where the whole row is held)
    final own = switch (Theme.of(context).platform) {
      TargetPlatform.linux || TargetPlatform.windows || TargetPlatform.macOS => false,
      _ => true,
    };
    return Container(
      constraints: const BoxConstraints(minHeight: AppTouch.primary),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.xs),
      decoration: BoxDecoration(
          color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.tile), border: Border.all(color: c.kit.line, width: AppBorder.strong)),
      child: Row(children: [
        Container(
          width: AppSpace.xl,
          height: AppSpace.xl,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
          child: Text(appDigits('$position'),
              style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: ExamRichText(text, maxLines: 2, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700))),
        if (own) Icon(Icons.drag_indicator_rounded, size: AppIconSize.md, color: c.textLight) else const SizedBox(width: AppTouch.min - AppSpace.xs),
      ]),
    );
  }
}

class ExamNavBar extends StatelessWidget {
  const ExamNavBar({super.key, required this.index, required this.total, required this.canBack, required this.submitting, required this.onBack,
      required this.onNext, required this.onJump, required this.answered, required this.questionIds, required this.onSubmit,
      this.showGrid = true, this.onGrid, this.flagged = const {}, this.width = AppWidth.reading});

  /// Opens the questions (null: the bar opens its own sheet).
  final VoidCallback? onGrid;
  final int index;
  final int total;
  final bool canBack;
  final bool submitting;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final void Function(int index) onJump;
  final Map<int, bool> answered;
  final List<int> questionIds;
  final VoidCallback? onSubmit;

  /// The Questions button (off where the strip or a side card opens the questions).
  final bool showGrid;

  /// Questions saved for review (the grid's sun dots).
  final Set<int> flagged;

  /// The page's width role: the bar lines up with the page above it.
  final AppWidth width;

  /// Below this many touch targets of width (scaled with the text) the list of questions folds to its glyph.
  static const double narrowAt = 7;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final last = index >= total - 1;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: SafeArea(
        top: false,
        child: ExamPageWidth(width: width, builder: (side) => Padding(
          // in line with the question sheet above it (the icon button brings its own inset)
          padding: EdgeInsets.symmetric(horizontal: side - AppSpace.xxs, vertical: AppSpace.xs),
          child: LayoutBuilder(builder: (context, box) {
            // a narrow row (a small phone, large text): the question list keeps its glyph and tooltip, Next / Submit
            // keep their words
            final narrow = box.maxWidth < AppTouch.min * narrowAt * MediaQuery.textScalerOf(context).scale(1);
            void openGrid() => showExamQuestionGrid(context,
                answered: answered, questionIds: questionIds, current: index, onJump: onJump, flagged: flagged, onSubmit: submitting ? null : onSubmit);
            // S02: "Back" at the start, the questions beside it, the forward button filling the rest on a phone and at
            // the end on a wide page; the last question's button opens the review before handing in
            final roomy = box.maxWidth >= AppWidth.form.max;
            final primary = !last
                ? AppButton.primary(onPressed: onNext, label: t('التالي', 'Next'), trailingIcon: Icons.chevron_right_rounded, size: narrow ? AppButtonSize.md : AppButtonSize.lg, expand: !narrow && !roomy)
                : AppButton.hot(
                    key: const ValueKey('exam.submit'),
                    busy: submitting,
                    onPressed: submitting ? null : onSubmit,
                    icon: Icons.check_rounded,
                    label: xw('xw_p8_review_submit'),
                    size: narrow ? AppButtonSize.md : AppButtonSize.lg,
                    expand: !narrow && !roomy,
                  );
            return Row(children: [
              if (narrow)
                AppIconButton(onPressed: canBack ? onBack : null, icon: Icons.chevron_left_rounded, tooltip: t('السابق', 'Back'))
              else
                AppButton.secondary(onPressed: canBack ? onBack : null, icon: Icons.chevron_left_rounded, label: t('السابق', 'Back')),
              const SizedBox(width: AppSpace.xs),
              if (showGrid) ...[
                AppIconButton(onPressed: onGrid ?? openGrid, icon: Icons.grid_view_rounded, tooltip: t('الأسئلة', 'Questions'), variant: AppIconButtonVariant.standard),
                const SizedBox(width: AppSpace.xs),
              ],
              if (narrow)
                // the words never clip: on the narrowest rows the button scales down to the room it has
                Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: FittedBox(fit: BoxFit.scaleDown, child: primary)))
              else if (roomy) ...[
                const Spacer(),
                ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth / 2), child: FittedBox(fit: BoxFit.scaleDown, child: primary)),
              ] else
                Expanded(child: primary),
            ]);
          }),
        )),
      ),
    );
  }
}

class ExamQuestionGrid extends StatelessWidget {
  const ExamQuestionGrid({super.key, required this.answered, required this.questionIds, required this.current, required this.onJump});
  final Map<int, bool> answered;
  final List<int> questionIds;
  final int current;
  final void Function(int index) onJump;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (var i = 0; i < questionIds.length; i++)
        Builder(builder: (context) {
          final done = answered[questionIds[i]] == true;
          final here = i == current;
          final fill = done ? appTintOn(context, c.primary) : c.cardBg;
          return Semantics(
            button: true,
            selected: here,
            label: done ? t('السؤال ${i + 1}، تمت الإجابة', 'Question ${i + 1}, answered')
                : t('السؤال ${i + 1}، بلا إجابة', 'Question ${i + 1}, not answered'),
            excludeSemantics: true,
            child: Material(
              color: fill,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.controlAll,
                side: BorderSide(color: here ? c.textDark : (done ? c.primary : c.divider), width: here ? AppBorder.focus : AppBorder.hairline),
              ),
              child: InkWell(
                onTap: () => onJump(i),
                customBorder: RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
                child: SizedBox(
                  width: AppTouch.min + AppSpace.xs,
                  height: AppTouch.min + AppSpace.xs,
                  child: Stack(alignment: Alignment.center, children: [
                    Text('${i + 1}',
                        style: AppType.label(context).copyWith(
                            color: done ? appInkOn(context, c.primary, fill) : c.textDark,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()])),
                    if (done)
                      PositionedDirectional(
                        top: AppSpace.xxs,
                        end: AppSpace.xxs,
                        child: Icon(Icons.check_rounded, size: AppIconSize.xs, color: appInkOn(context, c.primary, fill)),
                      ),
                  ]),
                ),
              ),
            ),
          );
        }),
    ]);
  }
}

/// An image given as bytes (no network): drawn at the same size as the online one; no bytes = the alt text in a calm tile.
class _InlineQuestionImage extends StatelessWidget {
  const _InlineQuestionImage({required this.bytes, required this.alt});
  final Uint8List? bytes;
  final String alt;

  static const double _maxHeight = 260;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = alt.isEmpty ? t('صورة السؤال', 'Question image') : alt;
    Widget missing() => Container(
          constraints: const BoxConstraints(minWidth: AppTouch.min * 2),
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(color: c.inputBg, borderRadius: AppRadius.controlAll, border: Border.all(color: c.divider, width: AppBorder.hairline)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.image_not_supported_outlined, color: c.textLight),
            const SizedBox(width: AppSpace.xs),
            Flexible(child: Text(alt.isEmpty ? t('الصورة غير متاحة دون اتصال', 'Image not available offline') : alt, style: AppType.meta(context), maxLines: 4, overflow: TextOverflow.ellipsis)),
          ]),
        );
    if (bytes == null) return missing();
    return ClipRRect(
      borderRadius: AppRadius.controlAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: _maxHeight),
        // decoded at the box's height, not the photo's (a 4000 x 3000 picture is ~48 MB as pixels)
        child: Image.memory(bytes!, fit: BoxFit.contain, gaplessPlayback: true, height: _maxHeight, cacheHeight: (_maxHeight * MediaQuery.devicePixelRatioOf(context)).round(),
            semanticLabel: label, errorBuilder: (_, _, _) => missing()),
      ),
    );
  }
}

/// The line beside a question's number: what to do and what it is worth ("Choose, 2 marks").
String examTypeHint(String type, String points) {
  final what = examTypeWhat(type);
  final whole = int.tryParse(points);
  final marks = whole == null
      ? t('$points درجة', '$points marks') // a fraction ("1.5"): Arabic takes the singular after it
      : countText(whole, ar1: 'درجة', ar2: 'درجتان', arFew: '{n} درجات', arMany: '{n} درجة', en1: '1 mark', en: '{n} marks');
  return appDigits(t('$what، $marks', '$what, $marks'));
}

/// What to do for a question type ("Choose"), without its marks.
String examTypeWhat(String type) {
  return switch (type) {
    'mcq_single' => t('اختر', 'Choose'),
    'mcq_multi' => t('اختر كل الإجابات الصحيحة', 'Choose all that apply'),
    'true_false' => t('صح أو خطأ', 'True or false'),
    'fill_blank' => t('أكمل الفراغ', 'Fill the blank'),
    'matching' => t('وصّل', 'Match'),
    'ordering' => t('رتّب', 'Put in order'),
    'numeric' => t('اكتب الرقم', 'Write the number'),
    'short_answer' || 'essay' => t('اكتب إجابتك', 'Write your answer'),
    'file_upload' => t('ارفع حلّك', 'Upload your answer'),
    _ => t('على الورق', 'On paper'),
  };
}

ExamVerdict _verdictOf(String v) => switch (v) {
      'correct' => ExamVerdict.correct,
      'wrong' => ExamVerdict.wrong,
      'partial' => ExamVerdict.partial,
      _ => ExamVerdict.pending,
    };

/// "Hand in now?" (redesign S-C, Stu2Exams?sheet=submit): answered · left, the first question left unanswered (it
/// counts as zero) and the time still left, then "Yes, hand in" (forward) and "Back to the questions". Pops true on
/// hand in.
class ExamSubmitSheet extends StatelessWidget {
  const ExamSubmitSheet({super.key, required this.answered, required this.left, this.firstLeft, this.remainingSeconds, this.saved = 0,
      this.answeredMap = const {}, this.flagged = const {}, this.current = -1, this.onJump});

  /// Every question in paper order → answered: the grid of the review (empty: the figures alone).
  final Map<int, bool> answeredMap;
  final Set<int> flagged;
  final int current;

  /// A tap on a question closes the sheet and opens it; null: the questions cannot be opened now.
  final void Function(int index)? onJump;

  /// Questions saved for review in this sitting (a third figure when above 0).
  final int saved;

  final int answered;
  final int left;

  /// The number of the first question with no answer.
  final int? firstLeft;

  /// Null on an untimed exam.
  final int? remainingSeconds;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    Widget figure(int n, String label, KitTone tone) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.md),
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Column(children: [
              Text(appDigits('$n'), style: AppType.figureLarge(context).copyWith(color: tone.ink)),
              const SizedBox(height: AppSpace.xxs),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink)),
            ]),
          ),
        );
    Widget note(IconData icon, String text, KitTone tone) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Row(children: [
            Icon(icon, size: AppIconSize.md, color: tone.ink),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(appDigits(text), style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600))),
          ]),
        );
    final mins = remainingSeconds == null ? null : (remainingSeconds! / 60).ceil();
    // "Yes, hand in" fills the row, "Back to the questions" beside it (under it on a narrow sheet); in the footer, so a long grid never
    // hides them
    final buttons = LayoutBuilder(builder: (context, box) {
      final yes = AppButton.hot(key: const ValueKey('exam.submit.confirm'), label: t('نعم، سلّم', 'Yes, hand in'), expand: true, onPressed: () => Navigator.pop(context, true));
      final back = AppButton.secondary(label: t('ارجع إلى الأسئلة', 'Back to the questions'), onPressed: () => Navigator.pop(context, false));
      if (box.maxWidth < AppTouch.min * 5.5 * MediaQuery.textScalerOf(context).scale(1)) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [yes, AppSpace.gapXs, back]);
      }
      return Row(children: [Expanded(child: yes), const SizedBox(width: AppSpace.sm), ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .5), child: back)]);
    });
    return AppSheetContent(title: t('هل تسلّم الآن؟', 'Hand in now?'), footer: buttons, children: [
      Row(children: [
        figure(answered, t('أجبتَ عنها', 'Answered'), AppAreaScope.of(context).tone),
        const SizedBox(width: AppSpace.sm),
        figure(left, t('المتبقية', 'Left'), left == 0 ? k.ok : k.live),
        if (saved > 0) ...[
          const SizedBox(width: AppSpace.sm),
          figure(saved, 's7e_legend_saved'.tr, k.accent(AppAccent.sun)),
        ],
      ]),
      if (firstLeft != null) ...[
        AppSpace.gapSm,
        note(Icons.warning_amber_rounded,
            left == 1
                ? t('لم تُجب عن السؤال $firstLeft، وسيُحسب بصفر', "Question $firstLeft has no answer, it counts as zero")
                : t('${countText(left, ar1: 'سؤال', ar2: 'سؤالان', arFew: '{n} أسئلة', arMany: '{n} سؤال', en1: '1 question', en: '{n} questions')} لم تُجب عنها، وستُحسب بصفر',
                    '${countText(left, ar1: 'سؤال', ar2: 'سؤالان', arFew: '{n} أسئلة', arMany: '{n} سؤال', en1: '1 question', en: '{n} questions')} with no answer count as zero'),
            k.live),
      ],
      if (mins != null && mins > 0) ...[
        AppSpace.gapSm,
        note(
            Icons.schedule_rounded,
            t('بقي لك ${countText(mins, ar1: 'دقيقة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes')}',
                '${countText(mins, ar1: '', arFew: '', en1: '1 minute', en: '{n} minutes')} left'),
            AppAreaScope.of(context).tone),
      ],
      if (answeredMap.isNotEmpty && onJump != null) ...[
        AppSpace.gapMd,
        ExamQuestionDots(
          answered: answeredMap,
          questionIds: answeredMap.keys.toList(),
          current: current,
          flagged: flagged,
          onJump: (i) {
            Navigator.pop(context, false);
            onJump!(i);
          },
        ),
        AppSpace.gapSm,
        const ExamDotsLegend(),
      ],
    ]);
  }
}

/// Under a revealed question: the correct answer in words, the model answer and the rubric rows (ok tint, check).
class _RevealBlock extends StatelessWidget {
  const _RevealBlock({required this.reveal});
  final QuestionReveal reveal;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = c.kit.ok;
    Widget panel(String label, String text, {IconData icon = Icons.check_rounded}) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(color: ok.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: AppIconSize.md, color: ok.ink),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: AppType.label(context).copyWith(color: ok.ink, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpace.xxs),
                ExamRichText(text, style: AppType.body(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
        );
    final children = <Widget>[
      if (reveal.display != null && reveal.display!.isNotEmpty) panel(t('الإجابة الصحيحة', 'Correct answer'), reveal.display!),
      if (reveal.hasModel) panel(t('الإجابة النموذجية', 'Model answer'), reveal.modelText!, icon: Icons.lightbulb_outline_rounded),
      if (reveal.rubric.isNotEmpty)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(color: c.inputBg, borderRadius: BorderRadius.circular(AppRadius.tile), border: Border.all(color: c.kit.line, width: AppBorder.hairline)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('معايير التقييم', 'Marking criteria'), style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
            for (final r in reveal.rubric)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: ExamRichText(r.criterion, style: AppType.body(context))),
                  if (r.points != null) ...[
                    const SizedBox(width: AppSpace.xs),
                    Text(appDigits(r.points! == r.points!.roundToDouble() ? '${r.points!.toInt()}' : '${r.points}'),
                        style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
                  ],
                ]),
              ),
          ]),
        ),
    ];
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.xs), children[i]],
      ]),
    );
  }
}
