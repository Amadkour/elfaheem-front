// The exam hall's sitting overlays (PROCTOR_PLAN B7): plain values only, so the layout harness pumps every state.
//   - LeaveWarningOverlay: full screen while the student is away, with the SERVER's countdown;
//   - ExamLockedScreen: the attempt is locked (or the app is asking the server whether it is), with the reason;
//   - ProctorWarnBanner: a counted warning, "Warning 1 of 2";
//   - FullscreenAskBar: the exam wants full screen and the page left it (web);
//   - C4: ProctorStatusPill (camera / mic dots + the self view), LookAwayWarning (a counted face warning from the
//     server), CameraLostOverlay (the camera stopped, with a retry; never covers the paper).
// The screen (exam_taking_screen.dart) owns the timers and the calls; nothing here decides a lock.
// The copy says "you left the exam page", never "you opened site X": the app cannot know which site was opened.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart';

/// The overlays' own words (ar, en); the same keys are in D:/platform/_proctor_strings/B7.json.
const Map<String, (String, String)> kProctorOverlayWords = {
  'px_leave_title': ('خرجت من صفحة الاختبار', 'You left the exam page'),
  'px_leave_back': ('العودة إلى الاختبار', 'Back to the exam'),
  'px_leave_seconds': ('ثانية متبقية', 'seconds left'),
  'px_leave_server': ('يحسب الخادم هذا الوقت، لا جهازك.', 'The server counts this time, not your device.'),
  'px_locked_leave': ('العودة إلى اختباراتي', 'Back to my exams'),
  'px_locked_saved': ('إجاباتك المحفوظة باقية.', 'Your saved answers are kept.'),
  'px_reopened': ('أعاد معلمك فتح الاختبار — واصل', 'Your teacher reopened the exam — carry on'),
  'px_fs_text': ('يُؤدّى هذا الاختبار في وضع ملء الشاشة.', 'This exam is taken in full screen.'),
  'px_fs_button': ('ملء الشاشة', 'Full screen'),
  'px_close': ('إغلاق', 'Close'),
  'px_notify_title': ('عُد إلى الاختبار', 'Return to the exam'),
  'px_title_away': ('عُد إلى الاختبار', 'Return to the exam'),
  'px_online_only': ('هذا الاختبار يُؤدّى متصلًا بالإنترنت فقط لأنه في قاعة اختبار مراقبة.',
      'This exam is proctored, so it is taken online only.'),
  'px_rule_leave': ('إن خرجت من صفحة الاختبار يبدأ عدّ تنازلي، فعُد قبل انتهائه وإلا قد يُقفل الاختبار ولا يفتحه إلا معلمك.',
      'If you leave the exam page a countdown starts: come back before it ends, or the exam may be locked and only your teacher can reopen it.'),
  'px_rule_check': ('تفحص الكاميرا والميكروفون قبل البدء.', 'You check your camera and microphone before you start.'),
  'px_rule_camera': ('تبقى الكاميرا تعمل أثناء الاختبار، وقد تُلتقط صور صغيرة عند مخالفة القواعد يراها معلمك فقط.',
      'Your camera stays on during the exam; small photos may be taken when a rule is broken, seen only by your teacher.'),
  'px_rule_mic': ('يبقى الميكروفون يعمل لقياس مستوى الصوت فقط، ولا يُحفظ أي صوت.',
      'Your microphone stays on to measure the sound level only; no audio is saved.'),
  'px_rule_fullscreen': ('يُؤدّى الاختبار في وضع ملء الشاشة.', 'The exam is taken in full screen.'),
  // the camera during the sitting (C4)
  'px_cam_on': ('الكاميرا تعمل', 'Camera on'),
  'px_cam_limited': ('الكاميرا تعمل دون فحص الوجه', 'Camera on, no face check'),
  'px_cam_lost': ('الكاميرا متوقفة', 'Camera stopped'),
  'px_cam_starting': ('جارٍ تشغيل الكاميرا…', 'Starting the camera…'),
  'px_mic_on': ('الميكروفون يعمل', 'Microphone on'),
  'px_mic_lost': ('الميكروفون متوقف', 'Microphone stopped'),
  'px_self_hide': ('تصغير صورتك (تبقى الكاميرا تعمل)', 'Shrink your picture (the camera stays on)'),
  'px_self_show': ('إظهار صورتك', 'Show your picture'),
  'px_look_title': ('انظر إلى الشاشة', 'Look at the screen'),
  'px_noface_title': ('ابقَ أمام الكاميرا', 'Stay in front of the camera'),
  'px_many_title': ('يجب أن تكون وحدك أمام الكاميرا', 'Only you may be in view'),
  'px_camoff_title': ('أبقِ الكاميرا تعمل', 'Keep your camera on'),
  'px_cam_lost_title': ('توقفت الكاميرا', 'Your camera stopped'),
  'px_cam_lost_body': ('شغّلها مرة أخرى لتواصل؛ يُبلَّغ معلمك بتوقفها.', 'Start it again to carry on; your teacher is told it stopped.'),
  'px_cam_retry': ('تشغيل الكاميرا', 'Start the camera'),
};

String pxw(String key) {
  final w = kProctorOverlayWords[key];
  return w == null ? key : t(w.$1, w.$2);
}

/// The hall's rules for the consent screen's honest list (what the sitting will do), from the exam's brief.
List<String> proctorHallRules(ProctorBrief brief) => [
      if (brief.any) pxw('px_rule_leave'),
      if (brief.deviceCheck) pxw('px_rule_check'),
      if (brief.camera) pxw('px_rule_camera'),
      if (brief.mic) pxw('px_rule_mic'),
      if (brief.fullscreen) pxw('px_rule_fullscreen'),
    ];

/// What happens when a counted category goes over its limit, for the warning's "then …" line.
ProctorConsequence proctorConsequenceOf(ProctorConfig config, String category) => switch (category) {
      'looking_away' || 'no_face' || 'multiple_faces' || 'camera_off' => config.look.enabled ? config.look.consequence : ProctorConsequence.flag,
      'speech' || 'other_voice' => config.audio.enabled ? config.audio.consequence : ProctorConsequence.flag,
      _ => ProctorConsequence.flag,
    };

/// Full screen while the student is away: the countdown from the server's `lock_in`, and the way back.
class LeaveWarningOverlay extends StatelessWidget {
  const LeaveWarningOverlay({super.key, required this.seconds, required this.total, this.consequence = ProctorConsequence.lock, this.onReturn});

  /// Seconds left, as the server counts them.
  final int seconds;

  /// The whole allowance (`leave.seconds`), for the ring.
  final int total;
  final ProctorConsequence consequence;

  /// Phones: a tap brings the student back (the overlay shows while a system sheet covers the app).
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final left = seconds < 0 ? 0 : seconds;
    final share = total <= 0 ? 0.0 : (left / total).clamp(0.0, 1.0);
    const ring = AppTouch.min * 3;
    return Semantics(
      liveRegion: true,
      container: true,
      label: leaveWarningText(left, consequence: consequence),
      child: Material(
        key: const ValueKey('proctor.leave'),
        color: c.background,
        child: SafeArea(
          child: ExamPageWidth(
            width: AppWidth.form,
            builder: (side) => Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: side, vertical: AppSpace.lg),
                child: AppCard(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: ring,
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: share,
                              strokeWidth: AppSpace.xs,
                              color: k.warn.color,
                              backgroundColor: k.warn.tint,
                            ),
                          ),
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(leaveSecondsText(left), style: AppType.display(context).copyWith(color: k.warn.ink)),
                            Text(pxw('px_leave_seconds'), style: AppType.meta(context).copyWith(color: c.textMedium), textAlign: TextAlign.center),
                          ]),
                        ]),
                      ),
                    ),
                    AppSpace.gapMd,
                    Text(pxw('px_leave_title'), style: AppType.headline(context), textAlign: TextAlign.center),
                    AppSpace.gapSm,
                    Text(leaveWarningText(left, consequence: consequence),
                        style: AppType.body(context).copyWith(height: 1.6), textAlign: TextAlign.center),
                    AppSpace.gapXs,
                    Text(pxw('px_leave_server'), style: AppType.meta(context).copyWith(color: c.textMedium), textAlign: TextAlign.center),
                    if (onReturn != null) ...[
                      AppSpace.gapMd,
                      AppButton.primary(
                        key: const ValueKey('proctor.leave.back'),
                        label: pxw('px_leave_back'),
                        icon: Icons.assignment_return_rounded,
                        expand: true,
                        onPressed: () async => onReturn!(),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The attempt is locked: why, and that only the teacher reopens it. While [checking], the app is still asking the
/// server (the countdown reached 0): no reason, no way out yet.
class ExamLockedScreen extends StatelessWidget {
  const ExamLockedScreen({super.key, this.reason, this.checking = false, this.onLeave});

  /// The lock reason in words (`proctorLockReasonText`); null when the server gave none.
  final String? reason;
  final bool checking;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final tone = checking ? k.warn : k.error;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        key: ValueKey(checking ? 'proctor.checking' : 'proctor.locked'),
        color: c.background,
        child: ExamPageWidth(
          width: AppWidth.form,
          builder: (side) => Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: side, vertical: AppSpace.lg),
              child: AppCard(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: AppIconBox(icon: checking ? Icons.hourglass_top_rounded : Icons.lock_rounded, tone: tone, size: AppTouch.min * 1.5)),
                  AppSpace.gapMd,
                  Text(checking ? proctorCheckingLock() : proctorLockedTitle(), style: AppType.headline(context), textAlign: TextAlign.center),
                  if (!checking && reason != null) ...[
                    AppSpace.gapSm,
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                      decoration: BoxDecoration(color: k.error.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
                      child: Text(reason!, style: AppType.bodyStrong(context).copyWith(color: k.error.ink), textAlign: TextAlign.center),
                    ),
                  ],
                  if (!checking) ...[
                    AppSpace.gapSm,
                    Text(proctorLockedBody(), style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6), textAlign: TextAlign.center),
                  ],
                  if (!checking && onLeave != null) ...[
                    AppSpace.gapMd,
                    AppButton.primary(
                      key: const ValueKey('proctor.locked.leave'),
                      label: pxw('px_locked_leave'),
                      icon: Icons.arrow_back_rounded,
                      expand: true,
                      onPressed: () async => onLeave!(),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A counted warning: "Warning 1 of 2 — Looking away. 1 more warning, then the exam is locked".
class ProctorWarnBanner extends StatelessWidget {
  const ProctorWarnBanner({super.key, required this.category, required this.count, required this.max, this.consequence = ProctorConsequence.lock, this.onClose});
  final String category;
  final int count;
  final int max;
  final ProctorConsequence consequence;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey('proctor.warn'),
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
        decoration: BoxDecoration(color: k.warn.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
        child: Row(children: [
          Icon(Icons.warning_amber_rounded, size: AppIconSize.sm, color: k.warn.ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(warnBannerText(category, count, max, consequence: consequence),
                style: AppType.meta(context).copyWith(color: k.warn.ink, fontWeight: FontWeight.w600)),
          ),
          if (onClose != null)
            IconButton(
              onPressed: onClose,
              tooltip: pxw('px_close'),
              icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: k.warn.ink),
            ),
        ]),
      ),
    );
  }
}

/// Web: the exam wants full screen and the page is not in it.
class FullscreenAskBar extends StatelessWidget {
  const FullscreenAskBar({super.key, required this.onEnter});
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = AppAreaScope.of(context).tone;
    return Container(
      key: const ValueKey('proctor.fullscreen'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.fullscreen_rounded, size: AppIconSize.sm, color: tone.ink),
            const SizedBox(width: AppSpace.xs),
            Flexible(child: Text(pxw('px_fs_text'), style: AppType.meta(context).copyWith(color: c.textDark))),
          ]),
          AppButton.primary(label: pxw('px_fs_button'), icon: Icons.fullscreen_rounded, size: AppButtonSize.sm, onPressed: () async => onEnter()),
        ],
      ),
    );
  }
}

// ── the camera during the sitting (PROCTOR_PLAN C4) ────────────────────────────────────────────────────────────────

/// One sensor's dot on the status pill.
enum PillSensor {
  /// Starting up.
  starting,

  /// Running (and, for the camera, the face check runs).
  on,

  /// The camera runs but this device cannot check faces.
  limited,

  /// It stopped.
  lost,
}

String _cameraWord(PillSensor s) => pxw(switch (s) {
      PillSensor.starting => 'px_cam_starting',
      PillSensor.on => 'px_cam_on',
      PillSensor.limited => 'px_cam_limited',
      PillSensor.lost => 'px_cam_lost',
    });

String _micWord(PillSensor s) => pxw(s == PillSensor.lost ? 'px_mic_lost' : 'px_mic_on');

/// The camera / microphone dots and a small self view. The student may collapse the picture (the camera keeps
/// running) but never switch the camera off: there is no such button.
class ProctorStatusPill extends StatelessWidget {
  const ProctorStatusPill({
    super.key,
    required this.camera,
    this.mic,
    this.selfView,
    this.expanded = true,
    this.onToggle,
  });

  final PillSensor camera;

  /// Null: the sitting does not use the microphone (no dot).
  final PillSensor? mic;

  /// The live picture; null while it starts or when it stopped.
  final Widget? selfView;
  final bool expanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    Color dot(PillSensor s) => switch (s) {
          PillSensor.on => k.ok.color,
          PillSensor.limited || PillSensor.starting => k.warn.color,
          PillSensor.lost => k.error.color,
        };
    Widget sensor(IconData icon, PillSensor s, String word) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: dot(s), shape: BoxShape.circle)),
          const SizedBox(width: AppSpace.xxs),
          Icon(icon, size: AppIconSize.sm, color: c.textMedium, semanticLabel: word),
        ]);
    final showView = expanded && selfView != null;
    final label = [_cameraWord(camera), if (mic != null) _micWord(mic!)].join(' · ');
    return Semantics(
      container: true,
      label: label,
      child: Container(
        key: const ValueKey('proctor.pill'),
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xs, AppSpace.xxs, AppSpace.xxs, AppSpace.xxs),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: camera == PillSensor.lost ? k.error.color : c.textMedium.withValues(alpha: 0.25)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (showView) ...[
            ClipRRect(
              key: const ValueKey('proctor.pill.view'),
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: SizedBox(width: AppTouch.min * 2, height: AppTouch.min * 1.5, child: ColoredBox(color: k.track, child: selfView)),
            ),
            const SizedBox(width: AppSpace.xs),
          ],
          Flexible(
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              sensor(camera == PillSensor.lost ? Icons.videocam_off_outlined : Icons.videocam_outlined, camera, _cameraWord(camera)),
              if (mic != null) sensor(mic == PillSensor.lost ? Icons.mic_off_outlined : Icons.mic_none_rounded, mic!, _micWord(mic!)),
            ]),
          ),
          if (onToggle != null && selfView != null)
            IconButton(
              key: const ValueKey('proctor.pill.toggle'),
              onPressed: onToggle,
              tooltip: pxw(expanded ? 'px_self_hide' : 'px_self_show'),
              icon: Icon(expanded ? Icons.close_fullscreen_rounded : Icons.open_in_full_rounded, size: AppIconSize.sm, color: c.textMedium),
            ),
        ]),
      ),
    );
  }
}

/// The headline of a counted face warning.
String faceWarnTitle(String category) => pxw(switch (category) {
      'no_face' => 'px_noface_title',
      'multiple_faces' => 'px_many_title',
      'camera_off' => 'px_camoff_title',
      _ => 'px_look_title',
    });

/// «تنبيه 1 من 2» / "Warning 1 of 2".
String faceWarnCountText(int count, int max) {
  final m = countText(max, ar1: '{n}', arFew: '{n}', en1: '{n}', en: '{n}');
  return countText(count, ar1: 'تنبيه {n} من $m', arFew: 'تنبيه {n} من $m', en1: 'Warning {n} of $m', en: 'Warning {n} of $m');
}

/// The face categories the server counts (they get [LookAwayWarning], not the plain banner).
const Set<String> kFaceWarnCategories = {'looking_away', 'no_face', 'multiple_faces', 'camera_off'};

/// A counted face warning from the SERVER's action: «انظر إلى الشاشة — تنبيه 1 من 2» and what the next one does.
class LookAwayWarning extends StatelessWidget {
  const LookAwayWarning({
    super.key,
    required this.count,
    required this.max,
    this.category = 'looking_away',
    this.consequence = ProctorConsequence.lock,
    this.onClose,
  });
  final String category;
  final int count;
  final int max;
  final ProctorConsequence consequence;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final icon = switch (category) {
      'no_face' => Icons.face_retouching_off_rounded,
      'multiple_faces' => Icons.groups_2_outlined,
      'camera_off' => Icons.videocam_off_outlined,
      _ => Icons.visibility_outlined,
    };
    final head = '${faceWarnTitle(category)} — ${faceWarnCountText(count, max)}';
    final tail = warnRemainText(count, max, consequence: consequence);
    return Semantics(
      liveRegion: true,
      container: true,
      label: '$head. $tail',
      child: Container(
        key: const ValueKey('proctor.look'),
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
        decoration: BoxDecoration(color: k.warn.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
        child: ExcludeSemantics(
          child: Row(children: [
            Icon(icon, size: AppIconSize.md, color: k.warn.ink),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(head, style: AppType.bodyStrong(context).copyWith(color: k.warn.ink)),
                Text(tail, style: AppType.meta(context).copyWith(color: k.warn.ink)),
              ]),
            ),
            if (onClose != null)
              IconButton(
                onPressed: onClose,
                tooltip: pxw('px_close'),
                icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: k.warn.ink),
              ),
          ]),
        ),
      ),
    );
  }
}

/// The camera stopped during the sitting: said plainly, with a way to start it again. It never covers the paper:
/// the exam goes on, and only the server decides what a stopped camera means.
class CameraLostOverlay extends StatelessWidget {
  const CameraLostOverlay({super.key, this.onRetry, this.retrying = false});
  final VoidCallback? onRetry;
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey('proctor.camera_lost'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: BoxDecoration(color: k.error.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
        child: Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.videocam_off_outlined, size: AppIconSize.md, color: k.error.ink),
              const SizedBox(width: AppSpace.xs),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(pxw('px_cam_lost_title'), style: AppType.bodyStrong(context).copyWith(color: k.error.ink)),
                  Text(pxw('px_cam_lost_body'), style: AppType.meta(context).copyWith(color: k.error.ink)),
                ]),
              ),
            ]),
            if (onRetry != null)
              AppButton.primary(
                key: const ValueKey('proctor.camera_lost.retry'),
                label: pxw('px_cam_retry'),
                icon: Icons.videocam_outlined,
                size: AppButtonSize.sm,
                busy: retrying,
                onPressed: retrying ? null : () async => onRetry!(),
              ),
          ],
        ),
      ),
    );
  }
}
