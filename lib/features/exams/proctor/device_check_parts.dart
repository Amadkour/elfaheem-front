// The device check's presentational widgets (PROCTOR_PLAN B6): plain values only, no camera, no microphone, no
// provider, so the layout harness can pump every state. The screen (device_check_screen.dart) owns the platform objects
// and hands this body the preview widget and the numbers.
//
// The phone (COMPANION K10): the choice card (live/companion/device_choice_parts.dart) above the steps when this
// computer's camera / microphone cannot work, a quiet "use your phone instead" under a working camera, and, once the
// phone is in use, [PhoneLinkPanel] with the link's health and the ways out (stop, another phone).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion_link.dart' show PhoneLinkHealth, kPhoneRttLimitMs;
import 'package:flutter_education_app/features/exams/proctor/device_check.dart';
import 'package:flutter_education_app/features/live/companion/device_choice_parts.dart';

IconData _stepIcon(DeviceStep s) => switch (s) {
      DeviceStep.permissions => Icons.verified_user_outlined,
      DeviceStep.camera => Icons.videocam_outlined,
      DeviceStep.mic => Icons.mic_none_rounded,
      DeviceStep.fullscreen => Icons.fullscreen_rounded,
    };

String _stepTitle(DeviceStep s) => dcw(switch (s) {
      DeviceStep.permissions => 'dc_step_permissions',
      DeviceStep.camera => 'dc_step_camera',
      DeviceStep.mic => 'dc_step_mic',
      DeviceStep.fullscreen => 'dc_step_fullscreen',
    });

String _statusText(StepStatus s) => dcw(switch (s) {
      StepStatus.waiting => 'dc_st_waiting',
      StepStatus.working => 'dc_st_working',
      StepStatus.ok => 'dc_st_ok',
      StepStatus.failed => 'dc_st_failed',
      StepStatus.skipped => 'dc_st_skipped',
    });

/// One line of the checklist: the step's icon, its name and where it stands.
class CheckStepRow extends StatelessWidget {
  const CheckStepRow({super.key, required this.step, required this.status});
  final DeviceStep step;
  final StepStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final tone = switch (status) {
      StepStatus.ok => k.ok,
      StepStatus.failed => k.warn,
      _ => AppAreaScope.of(context).tone,
    };
    final done = status == StepStatus.ok;
    return Semantics(
      container: true,
      label: '${_stepTitle(step)}: ${_statusText(status)}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            AppIconBox(icon: done ? Icons.check_rounded : _stepIcon(step), tone: tone),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(_stepTitle(step), style: AppType.bodyStrong(context))),
            const SizedBox(width: AppSpace.xs),
            Flexible(
              child: Text(_statusText(status),
                  textAlign: TextAlign.end,
                  style: AppType.meta(context).copyWith(color: status == StepStatus.skipped || status == StepStatus.waiting ? c.textMedium : tone.ink)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A problem in plain words with the way out: retry, the phone's settings, or nothing when only another device helps.
class DeviceProblemView extends StatelessWidget {
  const DeviceProblemView({super.key, required this.problem, required this.web, this.onRetry, this.onSettings});
  final DeviceProblem problem;
  final bool web;
  final VoidCallback? onRetry;

  /// Phones only: the app's settings page.
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final (title, fix) = deviceProblemText(problem, web: web);
    final retry = onRetry != null && !problemIsFinal(problem);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppIconBox(icon: Icons.error_outline_rounded, tone: k.warn),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppType.bodyStrong(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(fix, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6)),
          ]),
        ),
      ]),
      if ((onSettings != null && problemNeedsSettings(problem) && !web) || retry) ...[
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (onSettings != null && problemNeedsSettings(problem) && !web)
            AppButton.primary(label: dcw('dc_settings'), icon: Icons.settings_outlined, onPressed: () async => onSettings!()),
          if (retry)
            AppButton.secondary(label: dcw('dc_retry'), icon: Icons.refresh_rounded, onPressed: () async => onRetry!()),
        ]),
      ],
    ]);
  }
}

/// The face part of the camera step: where it stands in one line, a quiet bar while the model loads, the honest
/// line when this device cannot check faces, and the start photo note.
class FaceCheckPanel extends StatelessWidget {
  const FaceCheckPanel({super.key, required this.face, this.photos = false});
  final FaceCheck face;

  /// The exam keeps one start photo (said once the face is ready).
  final bool photos;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final area = AppAreaScope.of(context).tone;
    final (IconData icon, KitTone tone, String text) = switch (face) {
      FaceCheck.loading => (Icons.face_retouching_natural_rounded, area, dcw('dc_face_loading')),
      FaceCheck.noFace => (Icons.face_retouching_off_rounded, k.warn, dcw('dc_face_none')),
      FaceCheck.manyFaces => (Icons.groups_2_outlined, k.warn, dcw('dc_face_many')),
      FaceCheck.look => (Icons.center_focus_strong_rounded, area, dcw('dc_face_look')),
      FaceCheck.ready => (Icons.check_rounded, k.ok, dcw('dc_face_ready')),
      FaceCheck.unavailable => (Icons.info_outline_rounded, area, dcw('dc_face_unavailable')),
    };
    final busy = face == FaceCheck.loading || face == FaceCheck.look;
    return Semantics(
      key: ValueKey('dc.face.${face.name}'),
      container: true,
      liveRegion: true,
      label: '${dcw('dc_face_title')}: $text',
      child: ExcludeSemantics(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppIconBox(icon: icon, tone: tone),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(text,
                  style: AppType.body(context).copyWith(
                      color: face == FaceCheck.ready || face == FaceCheck.noFace || face == FaceCheck.manyFaces ? tone.ink : c.textDark,
                      height: 1.5)),
              if (face == FaceCheck.loading) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(dcw('dc_face_loading_sub'), style: AppType.meta(context).copyWith(color: c.textMedium)),
              ],
              if (busy) ...[
                const SizedBox(height: AppSpace.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(minHeight: AppSpace.xxs, color: area.color, backgroundColor: k.track),
                ),
              ],
              if (face == FaceCheck.ready && photos) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(dcw('dc_face_photo'), style: AppType.meta(context).copyWith(color: c.textMedium)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The camera step: the live picture in a 4:3 frame, or what went wrong; with [face], the face part below it.
class CameraCheckCard extends StatelessWidget {
  const CameraCheckCard(
      {super.key,
      required this.status,
      this.preview,
      this.problem,
      this.web = false,
      this.onRetry,
      this.onSettings,
      this.face,
      this.photos = false,
      this.viaPhone = false,
      this.onUsePhoneInstead});
  final StepStatus status;

  /// The picture comes from the phone (the hint becomes the placement hint).
  final bool viaPhone;

  /// The quiet "use your phone instead" under a working camera; null hides it.
  final VoidCallback? onUsePhoneInstead;

  /// The face part (null: the exam asks for no face check).
  final FaceCheck? face;
  final bool photos;

  /// The live picture (null while it starts or when it failed).
  final Widget? preview;
  final DeviceProblem? problem;
  final bool web;
  final VoidCallback? onRetry;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final live = preview != null && status != StepStatus.failed;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CheckStepRow(step: DeviceStep.camera, status: status),
        const SizedBox(height: AppSpace.xs),
        if (problem != null && status == StepStatus.failed)
          DeviceProblemView(problem: problem!, web: web, onRetry: onRetry, onSettings: onSettings)
        else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.control),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: ColoredBox(
                color: k.track,
                child: live
                    ? preview!
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.md),
                          child: Text(dcw('dc_cam_wait'), textAlign: TextAlign.center, style: AppType.meta(context)),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
              viaPhone
                  ? (status == StepStatus.ok ? dcw('dc_phone_cam') : dcw('dc_phone_place'))
                  : (status == StepStatus.ok ? dcw('dc_cam_live') : dcw('dc_cam_hint')),
              style: AppType.meta(context).copyWith(color: status == StepStatus.ok ? k.ok.ink : c.textMedium)),
          if (viaPhone && status == StepStatus.ok) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(dcw('dc_phone_place'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          ],
          if (face != null && status == StepStatus.ok) ...[
            const SizedBox(height: AppSpace.sm),
            FaceCheckPanel(face: face!, photos: photos),
          ],
          if (onUsePhoneInstead != null && !viaPhone && status == StepStatus.ok)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.link(
                  key: const ValueKey('dc.use_phone_instead'), label: dcw('dc_use_phone_instead'), onPressed: () async => onUsePhoneInstead!()),
            ),
        ],
      ]),
    );
  }
}

/// The live level bar: [level] 0...1 grows from the start edge; while it listens and hears nothing a small marker
/// breathes (a loop that tells something, but it still rests under Reduce motion).
class MicLevelBar extends StatefulWidget {
  const MicLevelBar({super.key, required this.level, required this.listening, this.floor = 0.25});
  final double level;
  final bool listening;

  /// Where the "heard" floor sits on the bar (0...1), drawn as a tick.
  final double floor;

  @override
  State<MicLevelBar> createState() => _MicLevelBarState();
}

class _MicLevelBarState extends State<MicLevelBar> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.listening) {
      syncMotionLoop(context, _pulse, reverse: true, rest: 0);
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void didUpdateWidget(MicLevelBar old) {
    super.didUpdateWidget(old);
    if (old.listening != widget.listening) didChangeDependencies();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final over = widget.level >= widget.floor;
    final fill = over ? k.ok.color : AppAreaScope.of(context).tone.color;
    return Semantics(
      label: dcw('dc_mic_level'),
      value: '${(widget.level * 100).round()}%',
      child: ExcludeSemantics(
        child: SizedBox(
          height: AppIconSize.xs,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            return Stack(alignment: AlignmentDirectional.centerStart, children: [
              Container(
                height: 10,
                decoration: BoxDecoration(color: k.track, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                height: 10,
                width: (w * widget.level.clamp(0.0, 1.0)).clamp(4.0, w),
                decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
              PositionedDirectional(
                start: w * widget.floor.clamp(0.0, 1.0),
                child: Container(width: 2, height: 14, color: c.textMedium.withValues(alpha: 0.6)),
              ),
              if (widget.listening && widget.level < widget.floor)
                PositionedDirectional(
                  start: (w * widget.floor - 14).clamp(0.0, w),
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) => Opacity(
                      opacity: 0.35 + 0.65 * _pulse.value,
                      child: Container(width: 6, height: 6, decoration: BoxDecoration(color: fill, shape: BoxShape.circle)),
                    ),
                  ),
                ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// The microphone step: the sentence to read and a live level that must pass the floor for a second.
class MicCheckCard extends StatelessWidget {
  const MicCheckCard({
    super.key,
    required this.status,
    required this.level,
    this.heard = false,
    this.problem,
    this.web = false,
    this.onRetry,
    this.onSettings,
    this.viaPhone = false,
  });
  final StepStatus status;

  /// The sound comes from the phone.
  final bool viaPhone;

  /// The live level 0...1.
  final double level;

  /// The student was heard long enough.
  final bool heard;
  final DeviceProblem? problem;
  final bool web;
  final VoidCallback? onRetry;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final listening = status == StepStatus.working;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CheckStepRow(step: DeviceStep.mic, status: status),
        const SizedBox(height: AppSpace.xs),
        if (problem != null && status == StepStatus.failed)
          DeviceProblemView(problem: problem!, web: web, onRetry: onRetry, onSettings: onSettings)
        else ...[
          if (viaPhone) ...[
            Text(dcw('dc_phone_mic'), style: AppType.meta(context).copyWith(color: k.ok.ink)),
            const SizedBox(height: AppSpace.xxs),
          ],
          Text(dcw('dc_mic_hint'), style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6)),
          const SizedBox(height: AppSpace.sm),
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(color: AppAreaScope.of(context).tint, borderRadius: BorderRadius.circular(AppRadius.control)),
            child: Text(dcw('dc_mic_sentence'), textAlign: TextAlign.center, style: AppType.section(context).copyWith(height: 1.6)),
          ),
          const SizedBox(height: AppSpace.md),
          MicLevelBar(level: level, listening: listening && !heard),
          const SizedBox(height: AppSpace.xs),
          Text(
            status == StepStatus.waiting
                ? dcw('dc_mic_wait')
                : heard || status == StepStatus.ok
                    ? dcw('dc_mic_heard')
                    : dcw('dc_mic_silent'),
            style: AppType.meta(context).copyWith(color: heard || status == StepStatus.ok ? k.ok.ink : c.textMedium),
          ),
        ],
      ]),
    );
  }
}

/// The phone in use: what it stands in for, how its link is (the round trip must stay under 800 ms for "start"),
/// and the ways out.
class PhoneLinkPanel extends StatelessWidget {
  const PhoneLinkPanel(
      {super.key, required this.health, this.rttMs, this.camera = false, this.mic = false, this.onStop, this.onAnother});
  final PhoneLinkHealth health;
  final int? rttMs;
  final bool camera, mic;
  final VoidCallback? onStop;
  final VoidCallback? onAnother;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final area = AppAreaScope.of(context).tone;
    final (IconData icon, KitTone tone, String text) = switch (health) {
      PhoneLinkHealth.waiting => (Icons.phonelink_ring_rounded, area, dcw('dc_phone_waiting')),
      PhoneLinkHealth.good => (Icons.check_rounded, k.ok, dcw('dc_phone_good')),
      PhoneLinkHealth.slow => (Icons.network_check_rounded, k.warn, dcw('dc_phone_slow')),
      PhoneLinkHealth.lost => (Icons.signal_wifi_connected_no_internet_4_rounded, k.warn, dcw('dc_phone_lost')),
      PhoneLinkHealth.ended => (Icons.link_off_rounded, k.warn, dcw('dc_phone_ended')),
    };
    final uses = [if (camera) dcw('dc_phone_cam'), if (mic) dcw('dc_phone_mic')].join(' · ');
    final rtt = rttMs;
    return AppCard(
      key: ValueKey('dc.phone.${health.name}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          container: true,
          liveRegion: true,
          label: '${dcw('dc_phone_title')}: $text',
          child: ExcludeSemantics(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppIconBox(icon: icon, tone: tone),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(dcw('dc_phone_title'), style: AppType.bodyStrong(context)),
                  if (uses.isNotEmpty) Text(uses, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(text,
                      style: AppType.body(context)
                          .copyWith(color: health == PhoneLinkHealth.good || health == PhoneLinkHealth.waiting ? c.textDark : tone.ink, height: 1.5)),
                  if (rtt != null && health != PhoneLinkHealth.ended) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text('${dcw('dc_phone_rtt')}: $rtt ms',
                        style: AppType.meta(context).copyWith(color: rtt < kPhoneRttLimitMs ? c.textMedium : k.warn.ink)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
        if (onStop != null || onAnother != null) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (onAnother != null)
              AppButton.secondary(
                  key: const ValueKey('dc.phone.another'),
                  label: dcw('dc_phone_another'),
                  icon: Icons.qr_code_rounded,
                  onPressed: () async => onAnother!()),
            if (onStop != null)
              AppButton.link(key: const ValueKey('dc.phone.stop'), label: dcw('dc_phone_stop'), onPressed: () async => onStop!()),
          ]),
        ],
      ]),
    );
  }
}

/// The full-screen step (browser only).
class FullscreenCheckCard extends StatelessWidget {
  const FullscreenCheckCard({super.key, required this.status, this.problem, this.onEnter});
  final StepStatus status;
  final DeviceProblem? problem;
  final VoidCallback? onEnter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CheckStepRow(step: DeviceStep.fullscreen, status: status),
        const SizedBox(height: AppSpace.xs),
        if (problem != null && status == StepStatus.failed) ...[
          DeviceProblemView(problem: problem!, web: true),
          const SizedBox(height: AppSpace.sm),
        ] else
          Text(status == StepStatus.ok ? dcw('dc_fs_on') : dcw('dc_fs_hint'),
              style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6)),
        if (status != StepStatus.ok) ...[
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.secondary(label: dcw('dc_fs_button'), icon: Icons.fullscreen_rounded, onPressed: onEnter == null ? null : () async => onEnter!()),
          ),
        ],
      ]),
    );
  }
}

/// "What is recorded / what is not": honest and short; each line shows only when it is true for this exam.
class DeviceRulesList extends StatelessWidget {
  const DeviceRulesList({super.key, this.camera = false, this.mic = false, this.photos = false});
  final bool camera, mic, photos;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    Widget line(IconData icon, Color color, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: AppSpace.hair), child: Icon(icon, size: AppIconSize.sm, color: color)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(text, style: AppType.body(context).copyWith(color: c.textDark, height: 1.55))),
          ]),
        );
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(dcw('dc_rules_title'), style: AppType.section(context)),
        const SizedBox(height: AppSpace.sm),
        Text(dcw('dc_rec_title'), style: AppType.label(context).copyWith(color: c.textMedium)),
        line(Icons.check_circle_outline_rounded, k.ok.ink, dcw('dc_rec_leave')),
        if (camera || mic) line(Icons.check_circle_outline_rounded, k.ok.ink, dcw('dc_rec_sensor')),
        if (photos) line(Icons.check_circle_outline_rounded, k.ok.ink, dcw('dc_rec_photos')),
        const SizedBox(height: AppSpace.sm),
        Text(dcw('dc_not_title'), style: AppType.label(context).copyWith(color: c.textMedium)),
        if (mic) line(Icons.block_rounded, c.textMedium, dcw('dc_not_audio')),
        if (camera) line(Icons.block_rounded, c.textMedium, dcw('dc_not_video')),
        line(Icons.block_rounded, c.textMedium, dcw('dc_not_screen')),
      ]),
    );
  }
}

/// The whole page body. Narrow: one column; from 760 px the camera sits beside the microphone and full screen.
class DeviceCheckBody extends StatelessWidget {
  const DeviceCheckBody({
    super.key,
    required this.state,
    this.cameraPreview,
    this.web = false,
    this.photos = false,
    this.onRetryCamera,
    this.onRetryMic,
    this.onSettings,
    this.onEnterFullscreen,
    this.onStart,
    this.onBack,
    this.onUsePhone,
    this.onStopPhone,
    this.onAnotherPhone,
  });
  final DeviceCheckState state;
  final Widget? cameraPreview;

  /// Choice B for the sensors named (camera, microphone); null: the phone is not offered here.
  final void Function(bool camera, bool mic)? onUsePhone;
  final VoidCallback? onStopPhone, onAnotherPhone;
  final bool web;

  /// The exam takes evidence photos (the rules list says so).
  final bool photos;
  final VoidCallback? onRetryCamera, onRetryMic, onSettings, onEnterFullscreen, onStart, onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = state.needs;
    final (phoneCam, phoneMic) = phoneChoiceFor(state);
    final usePhone = onUsePhone;
    final choice = usePhone != null && (phoneCam || phoneMic)
        ? MissingDeviceChoiceCard(
            cameraMissing: phoneCam,
            micMissing: phoneMic,
            // the phone stands in for every sensor that is not working here
            onUsePhone: () => usePhone(phoneCam || (n.camera && state.camera != StepStatus.ok && !state.cameraViaPhone),
                phoneMic || (n.mic && state.mic != StepStatus.ok && !state.micViaPhone)),
          )
        : null;
    final phonePanel = state.usesPhone
        ? PhoneLinkPanel(
            health: state.phoneLink,
            rttMs: state.phoneRttMs,
            camera: state.cameraViaPhone,
            mic: state.micViaPhone,
            onStop: onStopPhone,
            onAnother: onAnotherPhone,
          )
        : null;
    final cam = n.camera
        ? CameraCheckCard(
            status: state.camera,
            preview: cameraPreview,
            problem: state.cameraProblem,
            web: web,
            onRetry: onRetryCamera,
            onSettings: onSettings,
            face: n.face ? state.face : null,
            photos: photos,
            viaPhone: state.cameraViaPhone,
            onUsePhoneInstead: usePhone == null ? null : () => usePhone(true, n.mic && state.mic != StepStatus.ok && !state.micViaPhone),
          )
        : null;
    final others = <Widget>[
      if (n.mic)
        MicCheckCard(
          status: state.mic,
          level: state.level,
          heard: state.heardProgress >= 1,
          problem: state.micProblem,
          web: web,
          onRetry: onRetryMic,
          onSettings: onSettings,
          viaPhone: state.micViaPhone,
        ),
      if (n.fullscreen) FullscreenCheckCard(status: state.fullscreen, problem: state.fullscreenProblem, onEnter: onEnterFullscreen),
    ];
    final start = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppButton.hot(
        key: const ValueKey('dc.start'),
        label: dcw('dc_start'),
        icon: Icons.play_arrow_rounded,
        size: AppButtonSize.lg,
        expand: true,
        busy: state.sending,
        onPressed: state.canStart && onStart != null ? () async => onStart!() : null,
      ),
      const SizedBox(height: AppSpace.xs),
      Text(state.sending ? dcw('dc_sending') : (state.canStart ? '' : dcw('dc_start_locked')),
          textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
      if (onBack != null) AppButton.link(label: dcw('dc_back'), expand: true, onPressed: () async => onBack!()),
    ]);
    final rules = DeviceRulesList(camera: n.camera, mic: n.mic, photos: photos);

    return AppAreaScope(
      area: AppArea.exam,
      child: ExamPageWidth(
        width: AppWidth.reading,
        builder: (side) => LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 760;
          final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dcw('dc_title'), style: AppType.section(context).copyWith(fontSize: 22)),
            const SizedBox(height: AppSpace.xxs),
            Text(dcw('dc_sub'), style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6)),
          ]);
          final body = <Widget>[
            head,
            AppSpace.gapMd,
            if (choice != null) ...[choice, AppSpace.gapSm],
            if (phonePanel != null) ...[phonePanel, AppSpace.gapSm],
            if (wide && cam != null && others.isNotEmpty)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: cam),
                AppSpace.gapSm,
                Expanded(child: Column(children: [for (var i = 0; i < others.length; i++) ...[if (i > 0) AppSpace.gapSm, others[i]]])),
              ])
            else ...[
              ?cam,
              for (final o in others) ...[AppSpace.gapSm, o],
            ],
            AppSpace.gapSm,
            rules,
            AppSpace.gapMd,
            start,
          ];
          return ListView(
            padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.xl),
            children: body,
          );
        }),
      ),
    );
  }
}
