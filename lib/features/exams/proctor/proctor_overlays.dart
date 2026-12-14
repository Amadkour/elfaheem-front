// The exam hall's sitting overlays (PROCTOR_PLAN B7): plain values only, so the layout harness pumps every state.
//   - LeaveWarningOverlay: full screen while the student is away, with the SERVER's countdown;
//   - ExamLockedScreen: the attempt is locked (or the app is asking the server whether it is), with the reason;
//   - ProctorWarnBanner: a counted warning, "Warning 1 of 2";
//   - FullscreenAskBar: the exam wants full screen and the page left it (web).
// The screen (exam_taking_screen.dart) owns the timers and the calls; nothing here decides a lock.
// The copy says "you left the exam page", never "you opened site X": the app cannot know which site was opened.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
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
