// lib/features/live/companion/companion_phone_parts.dart — the phone side of the companion device v2, plain values only
// (plan §3.2, §3.6, §4.4), so the layout harness pumps them without a Room:
//   CompanionCaptureChip      the always-visible "camera on · mic on" chip with the one-line promise; a tap opens
//   CompanionCapturePanel     «ما الذي نسجّله؟», built from CaptureFacts (exam) or the room's real state (meeting)
//   CompanionPhoneTicks       the "everything works" ticks: picture sent, mic works, link good
//   CompanionPhoneFrame       the phone page: chip + ticks on top, the CompanionPhoneLayout body, the dim screen
//   CompanionPhoneEndedView   the end, with its reason ("The exam ended. You can close this page")
//   CompanionGuestView        the signed-out guest page: the code, the number to match, the waits and the failures
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart';

/// The one line under the chip, from the frozen settings, never fixed text (§3.6).
String companionCaptureLine({required bool isExam, CaptureFacts facts = CaptureFacts.unknown, bool recording = false, bool meeting = true}) {
  if (!isExam) {
    if (!recording) return CompanionPhoneWords.meetingLive;
    return meeting ? CompanionPhoneWords.meetingRecording : CompanionPhoneWords.sessionRecording;
  }
  if (!facts.known) return CompanionPhoneWords.examUnknown;
  if (facts.videoStored || facts.audioStored) return facts.message();
  return facts.photos ? CompanionPhoneWords.examPhotosOn : CompanionPhoneWords.examPhotosOff;
}

/// "Camera on · Mic on" for what this phone provides.
String companionCaptureState({required bool hasCam, required bool camOn, required bool hasMic, required bool micOn}) => [
      if (hasCam) camOn ? CompanionPhoneWords.cameraOn : CompanionPhoneWords.cameraOff,
      if (hasMic) micOn ? CompanionPhoneWords.micOn : CompanionPhoneWords.micOff,
    ].join(' · ');

class CompanionCaptureChip extends StatelessWidget {
  const CompanionCaptureChip({super.key, required this.state, required this.line, required this.onTap, this.live = true});

  /// "Camera on · Mic on".
  final String state;
  final String line;
  final VoidCallback onTap;

  /// Something is captured right now (the dot is red); false: nothing is on.
  final bool live;

  @override
  Widget build(BuildContext context) {
    LivePalette.sync(context);
    final head = AppType.label(context).copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w700);
    final body = AppType.meta(context).copyWith(color: LivePalette.textMid);
    return Semantics(
      button: true,
      label: '$state. $line. ${CompanionPhoneWords.panelOpen}',
      excludeSemantics: true,
      child: Material(
        color: LivePalette.scrimLight,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: const BorderSide(color: LivePalette.glassBorder)),
        child: InkWell(
          key: const ValueKey('companion_phone.capture_chip'),
          borderRadius: AppRadius.cardAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Row(children: [
                Container(
                  width: AppSpace.xs,
                  height: AppSpace.xs,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: live ? LivePalette.danger : LivePalette.textLow),
                ),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(state, maxLines: 1, overflow: TextOverflow.ellipsis, style: head),
                    Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: body),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                const Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: LivePalette.textMid),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// «ما الذي نسجّله؟»: the promise in one paragraph, then one fact a row.
class CompanionCapturePanel extends StatelessWidget {
  const CompanionCapturePanel({super.key, required this.isExam, this.facts = CaptureFacts.unknown, this.recording = false, this.meeting = true});
  final bool isExam;
  final CaptureFacts facts;
  final bool recording;
  final bool meeting;

  List<CaptureRow> get _rows {
    if (isExam) {
      return [
        for (final r in facts.rows())
          if (r.label == t('مصدر الكاميرا', 'Camera')) CaptureRow(CompanionPhoneWords.panelSource, CompanionPhoneWords.panelPhone) else r,
      ];
    }
    String yn(bool v) => v ? t('نعم', 'Yes') : t('لا', 'No');
    return [
      CaptureRow(t('مشاهدة مباشرة', 'Live viewing'), yn(true)),
      CaptureRow(t('تسجيل', 'Recording'), yn(recording)),
      CaptureRow(CompanionPhoneWords.panelSource, CompanionPhoneWords.panelPhone),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = companionCaptureLine(isExam: isExam, facts: facts, recording: recording, meeting: meeting);
    return AppSheetContent(
      title: CompanionPhoneWords.panelTitle,
      icon: Icons.privacy_tip_outlined,
      footer: AppButton.primary(label: CompanionPhoneWords.panelClose, expand: true, onPressed: () => Navigator.of(context).maybePop()),
      children: [
        Text(line, key: const ValueKey('companion_phone.capture_line'), style: AppType.body(context)),
        if (isExam && facts.known && line != facts.message()) ...[
          const SizedBox(height: AppSpace.xs),
          Text(facts.message(), style: AppType.meta(context)),
        ],
        const SizedBox(height: AppSpace.md),
        for (final r in _rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(r.label, style: AppType.meta(context))),
              const SizedBox(width: AppSpace.sm),
              Flexible(child: Text(r.value, textAlign: TextAlign.end, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
            ]),
          ),
      ],
    );
  }
}

Future<void> showCompanionCapturePanel(BuildContext context, {required bool isExam, CaptureFacts facts = CaptureFacts.unknown, bool recording = false, bool meeting = true}) =>
    showAppSheet<void>(context, (_) => CompanionCapturePanel(isExam: isExam, facts: facts, recording: recording, meeting: meeting));

/// The phone's side of the "everything works" step: each tick is null when this phone does not provide it.
class CompanionPhoneTicks extends StatelessWidget {
  const CompanionPhoneTicks({super.key, this.camera, this.mic, required this.link});
  final bool? camera;
  final bool? mic;
  final CompanionLinkLevel link;

  @override
  Widget build(BuildContext context) {
    LivePalette.sync(context);
    Widget tick(String label, bool ok, Key key) => Container(
          key: key,
          constraints: const BoxConstraints(minHeight: AppSpace.xl),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: LivePalette.glass, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: AppIconSize.sm, color: ok ? LivePalette.success : LivePalette.textLow),
            const SizedBox(width: AppSpace.xxs),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: ok ? LivePalette.textHigh : LivePalette.textMid)),
            ),
          ]),
        );
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      if (camera != null) tick(CompanionPhoneWords.tickCamera, camera!, const ValueKey('companion_phone.tick_camera')),
      if (mic != null) tick(CompanionPhoneWords.tickMic, mic!, const ValueKey('companion_phone.tick_mic')),
      tick(link == CompanionLinkLevel.good ? CompanionPhoneWords.tickLink : companionLinkText(link), link == CompanionLinkLevel.good,
          const ValueKey('companion_phone.tick_link')),
    ]);
  }
}

/// The phone page around [body] (the CompanionPhoneLayout): the chip and the ticks above it, a hint line, and the
/// near-black battery-saver screen when [dimmed] (a touch anywhere calls [onWake]).
class CompanionPhoneFrame extends StatelessWidget {
  const CompanionPhoneFrame({
    super.key,
    required this.body,
    required this.chip,
    required this.ticks,
    required this.dimmed,
    required this.onWake,
    this.hint,
    this.healthy = true,
  });

  final Widget body;
  final Widget chip;
  final Widget ticks;
  final String? hint;
  final bool dimmed;
  final VoidCallback onWake;

  /// The dim screen's dot: connected and answering (green) or not (amber).
  final bool healthy;

  @override
  Widget build(BuildContext context) {
    LivePalette.sync(context);
    final top = MediaQuery.paddingOf(context).top;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => onWake(),
      child: Stack(fit: StackFit.expand, children: [
        ColoredBox(
          color: LivePalette.bg,
          child: Column(children: [
            Padding(
              padding: EdgeInsets.fromLTRB(AppSpace.sm, top + AppSpace.xs, AppSpace.sm, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                chip,
                const SizedBox(height: AppSpace.xs),
                ticks,
                if (hint != null) ...[
                  const SizedBox(height: AppSpace.xs),
                  Text(hint!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: LivePalette.textMid)),
                ],
              ]),
            ),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: body)),
          ]),
        ),
        if (dimmed)
          Positioned.fill(
            child: Semantics(
              button: true,
              label: CompanionPhoneWords.dimTap,
              child: ColoredBox(
                key: const ValueKey('companion_phone.dim'),
                color: LivePalette.shade(0.96),
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: AppSpace.sm,
                      height: AppSpace.sm,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: healthy ? LivePalette.success : LivePalette.warning),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(CompanionPhoneWords.dimSaver, style: AppType.label(context).copyWith(color: LivePalette.textLow)),
                    const SizedBox(height: AppSpace.xxs),
                    Text(CompanionPhoneWords.dimTap, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: LivePalette.textLow)),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The end of the link, on the phone, with why. No button needed: the page is done; the browser tab can close.
class CompanionPhoneEndedView extends StatelessWidget {
  const CompanionPhoneEndedView({super.key, required this.text, this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    LivePalette.sync(context);
    return ColoredBox(
      color: LivePalette.bg,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: AppWidthBox(
              width: AppWidth.form,
              gutters: false,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(error ? Icons.link_off_rounded : Icons.check_circle_outline_rounded,
                    size: AppIconSize.hero, color: error ? LivePalette.warning : LivePalette.success),
                const SizedBox(height: AppSpace.md),
                Text(CompanionPhoneWords.endedTitle, textAlign: TextAlign.center,
                    style: AppType.headline(context).copyWith(color: LivePalette.textHigh)),
                const SizedBox(height: AppSpace.xs),
                Semantics(
                  liveRegion: true,
                  child: Text(text, key: const ValueKey('companion_phone.ended'), textAlign: TextAlign.center,
                      style: AppType.body(context).copyWith(color: LivePalette.textMid)),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(CompanionPhoneWords.closeHint, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: LivePalette.textLow)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

enum CompanionGuestStep { code, claiming, resuming, matching, approved, failed }

/// The signed-out phone: type the code (or arrive by QR), show the number, wait for the other device's pick.
class CompanionGuestView extends StatelessWidget {
  const CompanionGuestView({
    super.key,
    required this.step,
    required this.codeController,
    required this.onSubmitCode,
    required this.onRetry,
    this.matchCode,
    this.originLabel,
    this.secondsLeft = 0,
    this.error,
    this.codeError,
    this.onCancel,
  });

  final CompanionGuestStep step;
  final TextEditingController codeController;
  final VoidCallback onSubmitCode;
  final VoidCallback onRetry;
  final VoidCallback? onCancel;
  final String? matchCode;
  final String? originLabel;
  final int secondsLeft;

  /// The failure's sentence ([CompanionGuestStep.failed]).
  final String? error;

  /// Under the code field.
  final String? codeError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = appInk(context, c.primary);
    final Widget body = switch (step) {
      CompanionGuestStep.code => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(CompanionPhoneWords.codeTitle, style: AppType.section(context)),
          const SizedBox(height: AppSpace.sm),
          AppField(
            key: const ValueKey('companion_guest.code'),
            controller: codeController,
            label: CompanionPhoneWords.codeLabel,
            hint: CompanionPhoneWords.codeHint,
            keyboard: TextInputType.number,
            ltr: true,
            autofocus: true,
            maxLength: 6,
            errorText: codeError,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) => onSubmitCode(),
          ),
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(key: const ValueKey('companion_guest.next'), label: CompanionPhoneWords.codeNext, expand: true, onPressed: onSubmitCode),
          const SizedBox(height: AppSpace.sm),
          Text(CompanionPhoneWords.noSignIn, style: AppType.meta(context)),
        ]),
      CompanionGuestStep.claiming || CompanionGuestStep.resuming || CompanionGuestStep.approved =>
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            liveRegion: true,
            child: Text(
              step == CompanionGuestStep.approved
                  ? CompanionPhoneWords.approved
                  : (step == CompanionGuestStep.resuming ? CompanionPhoneWords.resuming : CompanionPhoneWords.claiming),
              key: const ValueKey('companion_guest.wait'),
              style: AppType.section(context),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          const AppListSkeleton(items: 1),
        ]),
      CompanionGuestStep.matching => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(CompanionPhoneWords.matchTitle, textAlign: TextAlign.center, style: AppType.section(context)),
          const SizedBox(height: AppSpace.md),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl, vertical: AppSpace.md),
              decoration: BoxDecoration(color: c.primaryFill.withValues(alpha: 0.12), borderRadius: AppRadius.cardAll),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Semantics(
                  label: matchCode ?? '',
                  child: Text(matchCode ?? '--', key: const ValueKey('companion_guest.match'),
                      style: AppType.display(context).copyWith(color: ink, letterSpacing: AppSpace.xxs)),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          if (originLabel != null) Text(CompanionPhoneWords.matchFrom(originLabel!), textAlign: TextAlign.center, style: AppType.body(context)),
          const SizedBox(height: AppSpace.xxs),
          Text(CompanionPhoneWords.matchWhy, textAlign: TextAlign.center, style: AppType.meta(context)),
          if (secondsLeft > 0) ...[
            const SizedBox(height: AppSpace.xs),
            Text(CompanionPhoneWords.secondsLeft(secondsLeft), textAlign: TextAlign.center, style: AppType.meta(context)),
          ],
          if (onCancel != null) ...[
            const SizedBox(height: AppSpace.md),
            AppButton.ghost(key: const ValueKey('companion_guest.cancel'), label: CompanionPhoneWords.cancel, onPressed: onCancel),
          ],
        ]),
      CompanionGuestStep.failed => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Icon(Icons.link_off_rounded, size: AppIconSize.xl, color: ink),
          const SizedBox(height: AppSpace.sm),
          Text(CompanionPhoneWords.failedTitle, style: AppType.section(context)),
          const SizedBox(height: AppSpace.xxs),
          Semantics(
            liveRegion: true,
            child: Text(error ?? CompanionPhoneWords.network, key: const ValueKey('companion_guest.error'), style: AppType.body(context)),
          ),
          const SizedBox(height: AppSpace.md),
          AppButton.primary(key: const ValueKey('companion_guest.retry'), label: CompanionPhoneWords.tryAgain, expand: true, onPressed: onRetry),
        ]),
    };
    return ColoredBox(
      color: c.background,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: AppWidthBox(
            width: AppWidth.form,
            gutters: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.phone_iphone_rounded, color: ink, size: AppIconSize.lg),
                const SizedBox(width: AppSpace.xs),
                Expanded(child: Text(CompanionPhoneWords.title, style: AppType.pageTitle(context))),
              ]),
              const SizedBox(height: AppSpace.md),
              AppCard(child: body),
            ]),
          ),
        ),
      ),
    );
  }
}
