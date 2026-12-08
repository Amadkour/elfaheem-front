// lib/features/sessions/video/vod_full_chrome.dart
//
// The player's chrome over the whole screen (SubjectProfile fs-video): one glass pill "صغّر الشاشة" in the top end
// corner with ⋮ beside it, a large white play disc in the middle, and ONE solid bar at the bottom: the lesson's title,
// the elapsed time, the sunny progress line, the length and the speed. On a phone the title takes its own line. What
// else the player can do (quality, captions, lectures, next, mute, rotation, download, listening, lock …) is in ⋮.
//
// The timeline (elapsed → line → length) stays left to right in Arabic too, like the rest of the player's chrome:
// the double tap, the arrow keys and the line agree (docs/guides/video-player.md).
//
// Plain values: the player passes its state; the goldens and test/ui/vod_player_layout_test.dart pump it alone.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase, AppPressScale;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/sessions/video/vod_player_parts.dart';

/// The play disc (`.fs-play`) and its halo, wide / phone; the line and the speed pill of the bar.
const double _kDiscWide = 96;
const double _kDiscPhone = 70;
const double _kHalo = 14;
const double kVodFullLine = 5;
const double _kSpeedPill = 30;

/// The bar's height: what captions, the resume chip and the notebook button keep clear of.
double vodFullBarHeight(double width) => width < Breakpoints.mobile ? 92 : 64;

/// One row of the full screen ⋮ menu.
class VodMenuItem {
  const VodMenuItem({required this.id, required this.icon, required this.label, required this.onTap, this.active = false});

  final String id;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Switched on (captions).
  final bool active;
}

class VodFullChrome extends StatelessWidget {
  const VodFullChrome({
    super.key,
    required this.title,
    required this.elapsed,
    required this.total,
    required this.speed,
    required this.seek,
    required this.center,
    required this.onExit,
    required this.onSpeed,
    this.onMore,
    this.padding = EdgeInsets.zero,
  });

  final String title;

  /// "08:12" and "23:00" (drawn in the app's digits).
  final String elapsed;
  final String total;

  /// "1.25×".
  final String speed;

  /// The timeline ([VodSeekBar]) and the transport in the middle.
  final Widget seek;
  final Widget center;
  final VoidCallback onExit;
  final VoidCallback onSpeed;

  /// ⋮: what the bar does not show; null hides it.
  final VoidCallback? onMore;

  /// The screen's cut-outs.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final phone = box.maxWidth < Breakpoints.mobile;
        final edge = phone ? AppSpace.sm : AppSpace.md;
        return Material(
          type: MaterialType.transparency,
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  center,
                  PositionedDirectional(
                    top: edge + padding.top,
                    end: edge + (Directionality.of(context) == TextDirection.rtl ? padding.left : padding.right),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onMore != null) ...[
                          _MoreDisc(onTap: onMore!),
                          const SizedBox(width: AppSpace.xs),
                        ],
                        VodExitPill(onTap: onExit),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _bar(context, phone: phone),
          ],
          ),
        );
      });

  Widget _bar(BuildContext context, {required bool phone}) {
    final c = context.colors;
    final text = vodText(AppType.label(context)).copyWith(fontWeight: FontWeight.w600, fontFeatures: vodTabular);
    final name = Semantics(
      header: true,
      child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.copyWith(fontWeight: FontWeight.w700)),
    );
    final timeline = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        // the two clocks keep their size: the line between them needs the width on a narrow phone
        Text(appDigits(elapsed), style: text, textScaler: TextScaler.noScaling),
        SizedBox(width: phone ? AppSpace.xs : AppSpace.sm),
        Expanded(child: seek),
        SizedBox(width: phone ? AppSpace.xs : AppSpace.sm),
        Text(appDigits(total), style: text, textScaler: TextScaler.noScaling),
      ]),
    );
    final pill = Semantics(
      button: true,
      label: '${'vod_speed'.tr} $speed',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('vod.full.speed'),
        behavior: HitTestBehavior.opaque,
        onTap: onSpeed,
        child: SizedBox(
          height: AppTouch.min,
          child: Center(
            child: Container(
              constraints: const BoxConstraints(minHeight: _kSpeedPill),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              decoration: BoxDecoration(color: VodInk.ink(.12), borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(appDigits(speed), textDirection: TextDirection.ltr, style: text),
              ),
            ),
          ),
        ),
      ),
    );
    final side = phone ? AppSpace.sm : AppSpace.lg;
    return Container(
      key: const ValueKey('vod.full.bar'),
      color: c.kit.deep,
      padding: EdgeInsets.fromLTRB(
        side + padding.left,
        phone ? AppSpace.sm : AppSpace.xs,
        side + padding.right,
        (phone ? AppSpace.xxs : AppSpace.xs) + padding.bottom,
      ),
      child: phone
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                name,
                Row(children: [Expanded(child: timeline), const SizedBox(width: AppSpace.xs), pill]),
              ],
            )
          : Row(children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .35),
                child: name,
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(child: timeline),
              const SizedBox(width: AppSpace.sm),
              pill,
            ]),
    );
  }
}

/// "صغّر الشاشة": 44 px of dark glass in a 48 px target.
class VodExitPill extends StatelessWidget {
  const VodExitPill({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: 'exit_fullscreen'.tr,
      excludeSemantics: true,
      child: AppPressScale(
        scale: .96,
        child: GestureDetector(
          key: const ValueKey('vod.full.exit'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.hair),
            child: Container(
              constraints: const BoxConstraints(minHeight: AppDashSize.ringSm),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              decoration: BoxDecoration(
                color: c.kit.deep.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: VodInk.ink(.25), width: AppBorder.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fullscreen_exit_rounded, size: AppIconSize.md, color: VodInk.textHigh),
                  const SizedBox(width: AppSpace.xs),
                  Text('p6_vod_shrink'.tr,
                      maxLines: 1, style: vodText(AppType.label(context)).copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreDisc extends StatelessWidget {
  const _MoreDisc({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'more'.tr,
        child: Semantics(
          button: true,
          label: 'more'.tr,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('vod.full.more'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox.square(
              dimension: AppTouch.min,
              child: Center(
                child: Container(
                  width: AppDashSize.ringSm,
                  height: AppDashSize.ringSm,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: context.colors.kit.deep.withValues(alpha: .55),
                    border: Border.all(color: VodInk.ink(.25), width: AppBorder.hairline),
                  ),
                  child: const Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: VodInk.textHigh),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The transport in the middle: a white disc in a soft halo, [back] and [forward] beside it.
class VodFullTransport extends StatelessWidget {
  const VodFullTransport({
    super.key,
    required this.playing,
    required this.onPlay,
    this.finished = false,
    this.buffering = false,
    this.back,
    this.forward,
  });

  final bool playing;
  final bool finished;
  final bool buffering;
  final VoidCallback onPlay;
  final Widget? back;
  final Widget? forward;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = MediaQuery.sizeOf(context).shortestSide < Breakpoints.mobile;
    final disc = phone ? _kDiscPhone : _kDiscWide;
    final gap = SizedBox(width: phone ? AppSpace.lg : AppSpace.xxl);
    final tint = c.kit.spark?.color ?? c.kit.hot;
    return Center(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (back != null) ...[back!, gap],
              Semantics(
                button: true,
                label: (finished ? 'vod_replay' : (playing ? 'vod_pause' : 'vod_play')).tr,
                excludeSemantics: true,
                child: AppPressScale(
                  scale: .95,
                  child: GestureDetector(
                    key: const ValueKey('vod.full.play'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onPlay,
                    child: Container(
                      padding: const EdgeInsets.all(_kHalo),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: VodInk.ink(.15)),
                      child: Container(
                        width: disc,
                        height: disc,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: VodInk.textHigh),
                        child: buffering
                            ? SizedBox.square(
                                dimension: AppIconSize.xl,
                                child: CircularProgressIndicator(strokeWidth: AppBorder.line, color: tint),
                              )
                            : Icon(
                                finished
                                    ? Icons.replay_rounded
                                    : (playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                                size: AppIconSize.hero,
                                color: tint,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              if (forward != null) ...[gap, forward!],
            ],
          ),
        ),
      ),
    );
  }
}

/// The rows of ⋮ (inside the player's sheet).
class VodFullMenu extends StatelessWidget {
  const VodFullMenu({super.key, required this.items, required this.onPick});

  final List<VodMenuItem> items;
  final void Function(VodMenuItem item) onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final i in items)
          Material(
            color: i.active ? c.kit.primaryTone.tint : Colors.transparent,
            borderRadius: AppRadius.controlAll,
            child: InkWell(
              key: ValueKey('vod.full.menu.${i.id}'),
              borderRadius: AppRadius.controlAll,
              onTap: () => onPick(i),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                  child: Row(children: [
                    Icon(i.icon, size: AppIconSize.md, color: i.active ? c.kit.primaryTone.ink : c.textMedium),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: Text(i.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
                    if (i.active) Icon(Icons.check_rounded, size: AppIconSize.md, color: c.kit.primaryTone.ink),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The controls of the lesson page's player (`.l1-ctl`): the timeline over ONE row — play, back and forward ten
/// seconds, the time, then the speed, listen only, the settings (everything else) and full screen at the end.
class VodPageBar extends StatelessWidget {
  const VodPageBar({
    super.key,
    required this.playing,
    required this.time,
    required this.speed,
    required this.seek,
    required this.onPlay,
    required this.onBack,
    required this.onForward,
    required this.onSpeed,
    required this.onSettings,
    required this.onFullScreen,
    this.onListen,
    this.finished = false,
    this.buffering = false,
  });

  final bool playing, finished, buffering;

  /// "18:24 / 38:10".
  final String time;
  final String speed;
  final Widget seek;
  final VoidCallback onPlay, onBack, onForward, onSpeed, onSettings, onFullScreen;

  /// Null: the lesson cannot be listened to.
  final VoidCallback? onListen;

  static const double line = 6;

  /// What the bar covers of the picture (captions stand above it).
  static double heightFor(double width) => width < Breakpoints.mobile ? 92 : 104;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= Breakpoints.mobile;
        final disc = wide ? 46.0 : 40.0;
        // seven controls and the time on a 320 px phone: the hit areas give a little, never the time
        final cell = wide ? AppTouch.min : ((box.maxWidth - disc - 132) / 6).clamp(26.0, 38.0).toDouble();
        Widget tool(IconData icon, String tip, VoidCallback onTap) => Tooltip(
              message: tip,
              child: Semantics(
                button: true,
                label: tip,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  child: SizedBox(
                    width: cell,
                    height: AppTouch.min,
                    child: Icon(icon, color: VodInk.textHigh, size: wide ? AppIconSize.lg - 2 : AppIconSize.md),
                  ),
                ),
              ),
            );
        final small = vodText(AppType.meta(context), VodInk.textHigh)
            .copyWith(fontSize: wide ? 13 : 11.5, fontWeight: FontWeight.w600, fontFeatures: vodTabular);
        return Material(
          type: MaterialType.transparency,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [VodInk.shade(0.85), VodInk.shade(0)],
              ),
            ),
            padding: EdgeInsets.fromLTRB(wide ? AppSpace.md : AppSpace.xs, wide ? AppSpace.ml : AppSpace.xs,
                wide ? AppSpace.md : AppSpace.xs, wide ? AppSpace.xs : AppSpace.hair),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              seek,
              Row(children: [
                Semantics(
                  button: true,
                  label: finished ? 'vod_replay'.tr : (playing ? 'vod_pause'.tr : 'vod_play'.tr),
                  child: Material(
                    color: VodInk.textHigh,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onPlay,
                      child: SizedBox.square(
                        dimension: disc,
                        child: buffering
                            ? const Padding(
                                padding: EdgeInsets.all(AppSpace.sm),
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Icon(
                                finished ? Icons.replay_rounded : (playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                                color: context.colors.kit.deep,
                                size: AppIconSize.lg,
                              ),
                      ),
                    ),
                  ),
                ),
                tool(Icons.replay_10_rounded, 'vod_back10'.tr, onBack),
                tool(Icons.forward_10_rounded, 'vod_fwd10'.tr, onForward),
                const SizedBox(width: AppSpace.xxs),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(time, textDirection: TextDirection.ltr, style: small),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'vod_speed'.tr,
                  value: speed,
                  excludeSemantics: true,
                  onTap: onSpeed,
                  child: InkWell(
                    onTap: onSpeed,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    child: SizedBox(
                      width: cell + AppSpace.xxs,
                      height: AppTouch.min,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(appDigits(speed), textDirection: TextDirection.ltr,
                              style: small.copyWith(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ),
                ),
                if (onListen != null) tool(Icons.headphones_outlined, 'vod_audio_only_title'.tr, onListen!),
                tool(Icons.settings_outlined, 'vod_settings'.tr, onSettings),
                tool(Icons.fullscreen_rounded, 'vod_fullscreen'.tr, onFullScreen),
              ]),
            ]),
          ),
        );
      });
}

/// The timeline: the buffered part, the played part and the thumb, with the time under the finger while scrubbing.
class VodSeekBar extends StatelessWidget {
  const VodSeekBar({
    required this.fraction,
    required this.buffered,
    required this.dragging,
    required this.accent,
    required this.previewLabel,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    this.line = 4,
  });

  /// The resting thickness of the line.
  final double line;

  final double fraction;
  final double buffered;
  final bool dragging;
  final Color accent;
  final String previewLabel;
  final void Function(double) onStart;
  final void Function(double) onUpdate;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final w = cons.maxWidth;
      double toFrac(Offset p) =>
          w <= 0 ? 0.0 : (p.dx / w).clamp(0.0, 1.0).toDouble();

      // the track thickens and the thumb grows under the finger: the bar says "you have it"
      final trackH = dragging ? line + 2 : line;
      final thumb = dragging ? 18.0 : 12.0;
      final x = (fraction * w).clamp(0.0, w).toDouble();
      final dur = AppMotion.of(context).fast;
      const bubbleW = AppSpace.xxxl;
      final radius = BorderRadius.circular(AppRadius.pill);

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          onStart(toFrac(d.localPosition));
          onEnd();
        },
        onHorizontalDragStart: (d) => onStart(toFrac(d.localPosition)),
        onHorizontalDragUpdate: (d) => onUpdate(toFrac(d.localPosition)),
        onHorizontalDragEnd: (_) => onEnd(),
        onHorizontalDragCancel: onEnd,
        child: SizedBox(
          height: AppSpace.xl + 2,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              // track
              AnimatedContainer(
                duration: dur,
                curve: AppEase.out,
                height: trackH,
                width: w,
                decoration: BoxDecoration(color: VodInk.ink(0.18), borderRadius: radius),
              ),
              // buffered
              AnimatedContainer(
                duration: dur,
                curve: AppEase.out,
                height: trackH,
                width: w * buffered,
                decoration: BoxDecoration(color: VodInk.ink(0.32), borderRadius: radius),
              ),
              // played
              AnimatedContainer(
                duration: dur,
                curve: AppEase.out,
                height: trackH,
                width: x,
                decoration: BoxDecoration(color: accent, borderRadius: radius),
              ),
              // thumb
              Positioned(
                left: x - thumb / 2,
                child: AnimatedContainer(
                  duration: dur,
                  curve: AppEase.out,
                  width: thumb,
                  height: thumb,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: VodInk.textHigh,
                    border: Border.all(color: accent, width: dragging ? 3 : 2),
                    boxShadow: [BoxShadow(color: VodInk.shade(0.35), blurRadius: AppSpace.xxs)],
                  ),
                ),
              ),
              // scrub-time bubble
              if (dragging)
                Positioned(
                  top: -AppSpace.xl,
                  left: (x - bubbleW / 2).clamp(0.0, (w - bubbleW).clamp(0.0, w)).toDouble(),
                  child: Container(
                    width: bubbleW,
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                    alignment: Alignment.center,
                    decoration: vodGlass(radius: AppRadius.chip, alpha: 0.8),
                    child: Text(previewLabel,
                        textDirection: TextDirection.ltr,
                        style: vodText(AppType.label(context)).copyWith(fontWeight: FontWeight.w600, fontFeatures: vodTabular)),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}
