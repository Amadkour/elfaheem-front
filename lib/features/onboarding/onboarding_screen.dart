// First-run onboarding: three calm pages (learn with the best teachers / study anywhere safely / try it), a page
// indicator, Skip and Next, a language switch on the first page. The last step leads to the guest search.
//
// Redesign (Stu1Auth?screen=onboard, S-A): the whole page is the home area's hero surface (the radial gradient, no
// shapes); each page draws a glass disc with its mark inside two dashed orbits and three glass chips
// around it, then the gold kicker, the headline and one line in the on-hero inks; the open page's dot is gold and
// Next is the area's button (jelly press). Skip is a glass pill.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../config/theme/theme_config_provider.dart';
import '../../design/app_area.dart';
import '../../design/app_hero.dart' show AppHeroSurface;
import '../../design/app_language_switch.dart';
import '../../design/app_responsive.dart' show Breakpoints;
import '../../design/app_tokens.dart';
import '../auth/auth_shell.dart' show AuthLangButton;
import '../../design/app_buttons.dart';
import '../auth/auth_widgets.dart' show AuthBrandName, AuthLogoTile;
import 'onboarding_store.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onLanguage, this.onFinish});

  /// Switches the app language (default: LangProvider through [switchAppLanguage]).
  final ValueChanged<String>? onLanguage;

  /// Called on Skip / the last step (default: remember it and open `/guest-search`).
  final VoidCallback? onFinish;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  static const _count = 3;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _finish() {
    if (widget.onFinish != null) return widget.onFinish!();
    OnboardingStore.markSeen();
    Navigator.of(context).pushReplacementNamed('/guest-search');
  }

  void _next() {
    if (_index >= _count - 1) return _finish();
    _pages.nextPage(duration: AppMotion.of(context).base, curve: AppMotion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final last = _index == _count - 1;
    final items = <_Slide>[
      _Slide(icon: Icons.videocam_outlined, kicker: 'sa_ob_kicker1'.tr, title: 'ob_p1_title'.tr, body: 'ob_p1_body'.tr),
      _Slide(icon: Icons.verified_user_rounded, kicker: 'sa_ob_kicker2'.tr, title: 'ob_p2_title'.tr, body: 'ob_p2_body'.tr),
      _Slide(icon: Icons.explore_rounded, kicker: 'sa_ob_kicker3'.tr, title: 'ob_p3_title'.tr, body: 'ob_p3_body'.tr),
    ];
    return AppAreaScope(
      area: AppArea.home,
      child: Scaffold(
        backgroundColor: c.kit.deep,
        body: AppHeroSurface(
          shapes: false,
          child: SafeArea(
            child: Column(children: [
              // the brand at the reading start, the language (first page) and Skip at the end (the design's top row)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
                child: Row(children: [
                  const AuthLogoTile(size: AppTouch.min - AppSpace.sm, hero: true),
                  const SizedBox(width: AppSpace.xs + AppSpace.hair),
                  Expanded(child: AuthBrandName(ink: c.onHero, tagline: false)),
                  const SizedBox(width: AppSpace.xs),
                  // at large text on a small phone the two buttons shrink rather than run off the row
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: math.max(AppTouch.min, MediaQuery.sizeOf(context).width - AppTouch.min * 2 - AppSpace.md)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (_index == 0)
                          AuthLangButton(
                            arabic: AppConfig.lang == 'ar',
                            onHero: true,
                            onTap: () => (widget.onLanguage ?? (v) => switchAppLanguage(context, v))(AppConfig.lang == 'ar' ? 'en' : 'ar'),
                          ),
                        if (_index == 0) const SizedBox(width: AppSpace.xs),
                        if (!last)
                          TextButton(
                            onPressed: _finish,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(AppTouch.min, AppTouch.min),
                              padding: EdgeInsets.zero,
                              foregroundColor: c.onHero,
                            ),
                            child: Container(
                              height: AppTouch.min - AppSpace.xs - AppSpace.hair,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                                border: Border.all(color: c.heroGlassBorder, width: AppBorder.strong),
                              ),
                              child: Text('ob_skip'.tr,
                                  style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.onHero, height: 1.2)),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ]),
              ),
              // the art, the words, the dots and Next as ONE centred group
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final wide = box.maxWidth >= Breakpoints.mobile;
                  final slide = math.min(box.maxHeight - _foot, (wide ? _SlideView.ringWide : _SlideView.ringPhone) + _words);
                  return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                      child: SizedBox(
                        height: math.max(slide, AppTouch.min),
                        width: math.min(box.maxWidth, AppWidth.form.max),
                        child: PageView.builder(
                          controller: _pages,
                          itemCount: _count,
                          onPageChanged: (i) => setState(() => _index = i),
                          itemBuilder: (_, i) => _SlideView(slide: items[i]),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Semantics(
                      label: 'ob_page_of'.tr.replaceAll('{n}', '${_index + 1}').replaceAll('{total}', '$_count'),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        for (var i = 0; i < _count; i++)
                          AnimatedContainer(
                            duration: AppMotion.of(context).slow,
                            curve: AppMotion.curve,
                            margin: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                            height: AppSpace.xs,
                            width: i == _index ? AppSpace.xl - AppSpace.hair : AppSpace.xs,
                            decoration: BoxDecoration(
                              color: i == _index ? c.kit.accent(AppAccent.sun).color : c.heroGlassBorder,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: AppSpace.ml),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md + AppSpace.hair),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppWidth.strip),
                        child: Row(children: [
                          // back from the second page on
                          if (_index > 0) ...[
                            TextButton(
                              key: const ValueKey('onboarding.back'),
                              onPressed: () => _pages.previousPage(duration: AppMotion.of(context).base, curve: AppMotion.curve),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(AppTouch.min, AppTouch.min),
                                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                                foregroundColor: c.onHero,
                                shape: StadiumBorder(side: BorderSide(color: c.heroGlassBorder, width: AppBorder.strong)),
                              ),
                              child: Text('su_back'.tr,
                                  style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700, color: c.onHero)),
                            ),
                            const SizedBox(width: AppSpace.xs + AppSpace.hair),
                          ],
                          Expanded(
                            child: AppButton.hot(
                              key: const ValueKey('onboarding.next'),
                              expand: true,
                              label: last ? 'ob_start'.tr : 'ob_next'.tr,
                              onPressed: _next,
                            ),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                  ]);
                }),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// The room the words need under the art, and the dots, the button and their gaps under the slide.
  static const double _words = 170, _foot = 108;
}

class _Slide {
  const _Slide({required this.icon, required this.kicker, required this.title, required this.body});
  final IconData? icon; // null = the app logo
  final String kicker;
  final String title;
  final String body;
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
        final full = wide ? ringWide : ringPhone;
        // the art never towers on a short window
        final art = math.min(full, math.max(box.maxHeight * .58, AppSpace.xxxl * 2));
        final scale = art / full;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(
                  child: Center(
                    child: SizedBox.square(
                      dimension: art,
                      child: FittedBox(
                        child: SizedBox.square(dimension: full, child: _art(context, wide)),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: AppSpace.lg * scale),
                Text(slide.kicker,
                    textAlign: TextAlign.center, style: AppType.kicker(context).copyWith(color: c.kit.warmOnDark)),
                Semantics(
                  header: true,
                  child: Text(slide.title,
                      textAlign: TextAlign.center,
                      style: AppType.heading(context, optical: wide ? 32 : 25, sans: wide ? 29 : 23).copyWith(color: c.onHero)),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(slide.body,
                    textAlign: TextAlign.center,
                    style: AppType.body(context).copyWith(fontSize: wide ? 16 : 14.5, height: 1.6, color: c.onHeroMuted)),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The outer ring's width (`.a1-orb`).
  static const double ringWide = 300, ringPhone = 250;

  /// The two rings, the glass squircle and three chips, each at its place in the ring's own box.
  Widget _art(BuildContext context, bool wide) {
    final c = context.colors;
    final core = wide ? 124.0 : 104.0;
    final icon = Icon(slide.icon ?? Icons.videocam_outlined, size: AppIconSize.hero + AppSpace.xxs, color: c.onHero);
    return CustomPaint(
      painter: _OrbitPainter(
        color: c.onHero.withValues(alpha: 0.28),
        outer: (wide ? ringWide : ringPhone) / 2,
        inner: 100,
        dotA: c.kit.accent(AppAccent.sun).color,
        dotB: c.kit.accent(AppAccent.sky).color,
      ),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Container(
          width: core,
          height: core,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.onHero.withValues(alpha: .28), c.onHero.withValues(alpha: .1)],
            ),
            borderRadius: BorderRadius.circular(core * .325),
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
          ),
          alignment: Alignment.center,
          child: slide.icon == null
              ? Padding(
                  padding: EdgeInsets.all(core * 0.22),
                  child: Image.asset('assets/images/logo_mark_on_dark.png', errorBuilder: (_, _, _) => icon),
                )
              : icon,
        ),
        // three white chips on the orbit (decorative)
        PositionedDirectional(
          top: AppSpace.ml,
          start: -AppSpace.xxs,
          child: _OrbitChip(icon: Icons.videocam_outlined, label: 'sa_ob_chip_live'.tr, tone: c.kit.live.color, tilt: .07),
        ),
        PositionedDirectional(
          bottom: 54,
          end: -AppSpace.ml,
          child: _OrbitChip(
              icon: Icons.play_arrow_rounded, label: 'sa_ob_chip_recorded'.tr, tone: c.kit.accent(AppAccent.sun).color, tilt: -.09),
        ),
        PositionedDirectional(
          bottom: 0,
          start: AppSpace.lg,
          child: _OrbitChip(icon: Icons.menu_book_outlined, label: 'sa_ob_chip_book'.tr, tone: c.kit.subject('math').tone.color, tilt: .03),
        ),
      ]),
    );
  }
}

/// A white chip on the orbit: a coloured glyph disc and a short word, a little tilted.
class _OrbitChip extends StatelessWidget {
  const _OrbitChip({required this.icon, required this.label, required this.tone, this.tilt = 0});

  final IconData icon;
  final String label;
  final Color tone;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppDashSize.courseTile * .7),
      child: Transform.rotate(
      angle: tilt,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xs, AppSpace.xxs + AppBorder.hairline, AppSpace.sm, AppSpace.xxs + AppBorder.hairline),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          boxShadow: AppShadow.card(context),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: AppIconSize.lg,
            height: AppIconSize.lg,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            child: Icon(icon, size: AppIconSize.xs, color: c.onHero),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
          ),
        ]),
      ),
      ),
    );
  }
}

/// Two dashed orbits around the disc: the page's one drawn detail, in the faint on-hero ink.
class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({required this.color, required this.outer, required this.inner, required this.dotA, required this.dotB});

  final Color color;

  /// The rings' radii.
  final double outer, inner;

  /// The two small planets riding the orbits (the design's sun dot on the outer one, the sky dot on the inner one).
  final Color dotA, dotB;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.hairline
      ..color = color;
    final centre = size.center(Offset.zero);
    for (final r in [inner, outer]) {
      const dash = AppSpace.xxs;
      final n = (2 * math.pi * r / dash).floor();
      for (var k = 0; k < n; k += 2) {
        final a = 2 * math.pi * k / n, b = 2 * math.pi * (k + 1) / n;
        canvas.drawArc(Rect.fromCircle(center: centre, radius: r), a, b - a, false, paint);
      }
    }
    canvas.drawCircle(centre + Offset.fromDirection(-math.pi * 0.36, outer), AppSpace.xs, Paint()..color = dotA);
    canvas.drawCircle(centre + Offset.fromDirection(-math.pi * 0.78, inner), AppSpace.xs, Paint()..color = dotB);
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.color != color || old.outer != outer || old.inner != inner || old.dotA != dotA || old.dotB != dotB;
}
