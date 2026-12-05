// lib/design/app_live.dart
//
// "Live" in the redesign kit (KIT_SPEC §5.10):
//
//   AppLiveTag(label:)                 a pill: the pulsing live dot + "Live" in the live ink (onDark: glass + on-hero)
//   AppLiveBanner(title:, subtitle:, tag:, host:, actionLabel:, onAction:)
//                                      a room that is live now: the live gradient, the host, ONE breathing action
//
// Privacy (DESIGN_SYSTEM 1.2): the banner shows no participant count and no avatar but the host's. Do not add one.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'app_motion_kit.dart';
import 'app_responsive.dart' show Breakpoints;
import 'stu_home_tokens.dart';
import 'app_tokens.dart';
import 'home_kit.dart' show HomePulseDot;

/// The live pill.
class AppLiveTag extends StatelessWidget {
  const AppLiveTag({super.key, this.label, this.onDark = false, this.slap = true, this.stu = false});

  /// Default: 'kit_live_now'.tr.
  final String? label;
  final bool onDark;

  /// Enters with AppSlap (tilt −3, student areas only).
  final bool slap;

  /// The student home's tag (StuHome .sh-live-tag): h 24, pad 0 10, radius 12, dot 7, gap 6, 12/700.
  final bool stu;

  static const double _dot = 8;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final live = c.kit.live;
    final ink = onDark ? c.onHero : live.ink;
    final dotColor = onDark ? c.onHero : live.color;
    final label0 = label ?? 'kit_live_now'.tr;
    final pill = stu
        ? Container(
            constraints: const BoxConstraints(minHeight: StuHome.liveTagH),
            padding: const EdgeInsets.symmetric(horizontal: StuHome.tagPadH),
            decoration: BoxDecoration(
              color: onDark ? c.heroGlass : c.cardBg,
              borderRadius: BorderRadius.circular(StuHome.tagRadius),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              HomePulseDot(color: dotColor, size: StuHome.liveTagDot),
              const SizedBox(width: StuHome.liveTagGap),
              Flexible(
                child: Text(label0,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StuHomeType.topSmall(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
              ),
            ]),
          )
        : Container(
            constraints: const BoxConstraints(minHeight: AppSpace.lg),
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xs, _tagPadV, AppSpace.sm, _tagPadV),
            decoration: BoxDecoration(
              color: onDark ? c.heroGlass : c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: onDark ? Border.all(color: c.heroGlassBorder, width: AppBorder.hairline) : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              HomePulseDot(color: dotColor, size: _dot),
              Flexible(
                child: Text(label0,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.overline(context).copyWith(color: ink, letterSpacing: 0)),
              ),
            ]),
          );
    return slap ? AppSlap(child: pill) : pill;
  }
}

/// A room that is live now (see the file header). Phone: a column, the action full width and 56 high; from 700 px
/// one row with the action at the end, 48 high.
class AppLiveBanner extends StatelessWidget {
  const AppLiveBanner({
    super.key,
    required this.title,
    this.subtitle,
    this.tag,
    this.host,
    this.hostInitial,
    required this.actionLabel,
    required this.onAction,
    this.index = 0,
    this.onTap,
  });

  final String title;
  final String? subtitle;

  /// The tag's text ("Live · 12:04"); null = 'kit_live_now'.
  final String? tag;

  /// The host's picture (fills a 44 px circle); null draws [hostInitial].
  final Widget? host;
  final String? hostInitial;
  final String actionLabel;
  final VoidCallback onAction;

  /// The banner's place in a list: only the first one's tag slaps in.
  final int index;

  /// A tap on the banner outside the action; null = none.
  final VoidCallback? onTap;

  static const double _colGap = 2;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.mobile;
    final radius = BorderRadius.circular(StuHome.liveRadius);

    final avatar = ExcludeSemantics(
      child: Container(
        width: StuHome.liveHost,
        height: StuHome.liveHost,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.heroGlass,
          border: Border.all(color: c.heroGlassBorder, width: StuHome.liveHostBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: host ??
            Center(
              child: Text((hostInitial ?? '').trim().isEmpty ? '' : hostInitial!.trim().characters.first,
                  maxLines: 1, style: StuHomeType.liveTitlePhone(context).copyWith(color: c.onHero, height: 1.1)),
            ),
      ),
    );

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      AppLiveTag(label: tag, onDark: false, slap: index == 0, stu: true),
      const SizedBox(height: _colGap),
      Text(title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: (wide ? StuHomeType.liveTitle(context) : StuHomeType.liveTitlePhone(context)).copyWith(color: c.onHero)),
      if (subtitle != null && subtitle!.isNotEmpty) ...[
        const SizedBox(height: _colGap),
        Text(subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StuHomeType.liveSub(context).copyWith(color: c.onHero.withValues(alpha: .88))),
      ],
    ]);

    // the button's shadow `0 10 22 -8`: the live colour mixed 60 % toward black at 50 %
    final btnShadow = Color.lerp(kit.liveBanner?.colors.first ?? kit.live.color, const Color(0xFF000000), .6)!.withValues(alpha: .5);
    final action = AppBreathe(
      color: c.onHero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(StuHome.liveButtonRadius),
          boxShadow: [BoxShadow(color: btnShadow, offset: const Offset(0, 10), blurRadius: 22, spreadRadius: -8)],
        ),
        child: Semantics(
        button: true,
        child: Material(
          color: c.cardBg,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          shadowColor: Colors.transparent,
          child: InkWell(
            onTap: onAction,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: StuHome.liveButtonH),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: StuHome.liveButtonPadH),
                child: Row(mainAxisSize: wide ? MainAxisSize.min : MainAxisSize.max, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.play_arrow_rounded, size: StuHome.liveButtonIcon, color: kit.live.ink), // KIT_SPEC 5.10: the live ink
                  const SizedBox(width: StuHome.liveButtonGap),
                  Flexible(
                    child: Text(actionLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StuHomeType.liveButton(context).copyWith(color: kit.live.ink)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
      ),
    );

    final content = wide
        ? Row(children: [
            avatar,
            const SizedBox(width: StuHome.liveGapWide),
            Expanded(child: text),
            const SizedBox(width: StuHome.liveGapWide),
            // the action hugs the end (KIT_SPEC 5.10: "the action at the end")
            Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: action)),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            // the host first, as on a wide window (KIT_SPEC 5.10, StuHome .sh-live)
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              avatar,
              const SizedBox(width: StuHome.liveGapPhone),
              Expanded(child: text),
            ]),
            const SizedBox(height: StuHome.liveGapPhone),
            action,
          ]);

    final banner = Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: kit.liveBanner ??
            LinearGradient(
              begin: const Alignment(-1, -0.58),
              end: const Alignment(1, 0.58),
              colors: [kit.liveFill, kit.live.color],
            ),
        boxShadow: [BoxShadow(color: kit.liveShadow, offset: const Offset(0, 18), blurRadius: 36, spreadRadius: -14)],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: wide ? StuHome.livePadWide : StuHome.livePadPhone, child: content),
        ),
      ),
    );
    return Semantics(container: true, child: banner);
  }
}

/// The live tag's vertical padding: half the smallest step.
const double _tagPadV = AppSpace.xxs / 2;
