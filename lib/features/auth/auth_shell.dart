// features/auth/auth_shell.dart
// ─────────────────────────────────────────────────────────────────────────────
// The page chrome of every auth screen (D-073; redesign Stu1Auth, phase 2 S-A):
//   AuthScaffold  – BasePage + AuthLayout + the language / theme switches; rebuilds when the language changes
//   AuthLayout    – plain values (no provider), so the layout harness can pump it. One student area scope (home):
//                   phone / tablet: the hero band (the area's radial gradient, the drifting shapes) with the brand row
//                   (back · logo + name · switches), the gold kicker and the hero line (one word carries the squiggle,
//                   M7); the form card rides up over the band's lower edge (AppHeroOverlap) with an optional glyph,
//                   its heading, one line and the form;
//                   wide (≥ 900): the same hero as a full-height panel on the reading-start side, the form card centred
//                   on the canvas beside it.
//   AuthHeroBar   – back · logo tile · wordmark / tagline · actions
//   AuthHeader    – title + subtitle inside the card (wide) or anywhere on a surface
//   AuthInfoBanner– a small sky-tinted hint with an icon
//   AuthTopBar    – a compact logo + name row (kept for screens that draw their own page)
//   AuthLangSwitch / AuthThemeSwitch / AuthSwitches – chips: glass on the hero, paper on the canvas
// The form scrolls (keyboard-aware, dismissed by a drag), safe areas are respected and every target is 48 dp.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';
import '../../core/app_identity.dart';
import '../../config/app_config.dart';
import '../../config/theme/theme_config_provider.dart';
import '../../core/app_digits.dart';
import '../../core/display/app_fonts.dart';
import '../../design/app_area.dart';
import '../../design/app_blocks.dart';
import '../../design/app_hero.dart';
import '../../design/app_icons.dart';
import '../../design/app_badges.dart' show AppTone, appKitTone;
import '../../design/app_motion_kit.dart' show AppEase, AppSquiggle;
import '../../design/app_responsive.dart' show Breakpoints;
import '../../design/app_tokens.dart';
import '../../design/app_kit.dart';
import 'package:flutter_education_app/features/profile/legal/legal_links.dart' show LegalLinksRow;
import 'auth_widgets.dart';

typedef AuthBodyBuilder = Widget Function(BuildContext context, bool isWide);

/// Window width from which the brand panel sits beside the form.
const double kAuthWideBreakpoint = 900;

/// The form card's width beside the panel (kit `.a1-card`), and the wider one of the pages with tiles (`.wide`).
const double kAuthCardWidth = 470;
const double kAuthCardWide = 540;

/// The room between two blocks of the card (`.a1-card{gap}`: 14 on a phone, 16 wide).
double authGap(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= Breakpoints.mobile ? AppSpace.md : AppSpace.md - AppSpace.hair;

/// The card's heading (`.a1-h h1`: 22 on a phone, 26 wide).
TextStyle authTitle(BuildContext context) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
  return AppType.heading(context, optical: wide ? 26 : 22, sans: wide ? 24 : 20);
}

/// The line under the heading.
TextStyle authSubtitle(BuildContext context) =>
    AppType.body(context).copyWith(fontSize: 14.5, color: context.colors.textMedium, height: 1.6);

// ── Page scaffold ────────────────────────────────────────────────────────────
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.builder,
    this.maxWidth = kAuthCardWidth,
    this.pageKey,
    required this.title,
    this.subtitle,
    this.showBack,
    this.header = true,
    this.legalLinks = true,
    this.kicker,
    this.heroTitle,
    this.squiggle,
    this.heroSubtitle,
    this.glyph,
    this.glyphTone,
    this.glyphTo,
    this.centered = false,
    this.extras,
  });

  /// Under the card, above the legal links: what the app offers beyond the design's card.
  final Widget? extras;

  /// Builds the page content. It is called again whenever the language changes,
  /// so every `.tr` text refreshes.
  final AuthBodyBuilder builder;

  /// The card's heading (on the hero when [heroTitle] is null).
  final String title;
  final String? subtitle;

  /// Max width of the form.
  final double maxWidth;

  /// The BasePage key (a `ValueKey('<feature id>')` turns the page into "coming soon" when switched off).
  final Key? pageKey;

  /// null = a back button only when there is a page to go back to.
  final bool? showBack;

  /// false = no heading in the card (the body draws its own heading).
  final bool header;

  /// "Privacy policy · Terms of service" under the form (D-308; kill switch terms.links).
  final bool legalLinks;

  /// The hero: the gold line above the title, the hero line, its ONE squiggled word and (wide only) one line under it.
  final String? kicker;
  final String? heroTitle;
  final String? squiggle;
  final String? heroSubtitle;

  /// A large glyph above the card's heading (the design's key, lock, hourglass…) in [glyphTone].
  final IconData? glyph;
  final KitTone? glyphTone;

  /// The glyph's second colour (default: a deeper shade of the tone).
  final Color? glyphTo;

  /// The card's heading and line centred (the design's kid-code screens) even without a glyph.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return Consumer<LangProvider>(
      builder: (context, l, _) => BasePage(
        key: pageKey,
        child: AuthLayout(
          title: title,
          subtitle: subtitle,
          maxWidth: maxWidth,
          showBack: showBack,
          header: header,
          kicker: kicker,
          heroTitle: heroTitle,
          squiggle: squiggle,
          heroSubtitle: heroSubtitle,
          glyph: glyph,
          glyphTone: glyphTone,
          glyphTo: glyphTo,
          centered: centered,
          extras: extras,
          actions: (onHero) => AuthSwitches(onHero: onHero),
          body: builder,
          footer: legalLinks ? const LegalLinksRow() : null,
        ),
      ),
    );
  }
}

/// The auth page layout from plain values. [actions] draws the switches; its argument says whether they sit on the
/// hero (glass) or on the canvas (paper).
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.body,
    required this.title,
    this.subtitle,
    this.maxWidth = kAuthCardWidth,
    this.showBack,
    this.header = true,
    this.actions,
    this.footer,
    this.kicker,
    this.heroTitle,
    this.squiggle,
    this.heroSubtitle,
    this.glyph,
    this.glyphTone,
    this.glyphTo,
    this.centered = false,
    this.extras,
  });

  final AuthBodyBuilder body;
  final String title;
  final String? subtitle;
  final double maxWidth;
  final bool? showBack;
  final bool header;
  final Widget Function(bool onHero)? actions;

  /// Under the form (the legal links).
  final Widget? footer;

  final String? kicker;
  final String? heroTitle;
  final String? squiggle;
  final String? heroSubtitle;
  final IconData? glyph;
  final KitTone? glyphTone;
  final Color? glyphTo;
  final bool centered;

  /// Under the card, above [footer].
  final Widget? extras;

  /// The hero line: [heroTitle], else the page title (then the card shows no second heading).
  String get _heroLine => (heroTitle?.trim().isNotEmpty ?? false) ? heroTitle! : title;
  bool get _cardHeading => header && (heroTitle?.trim().isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final canBack = showBack ?? (ModalRoute.of(context)?.canPop ?? false);
    return AppAreaScope(
      area: AppArea.home,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        // the phone hero is dark: light status-bar icons over it
        value: SystemUiOverlayStyle.light,
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= kAuthWideBreakpoint
              ? _wide(context, box, canBack)
              : _narrow(context, box, canBack),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, bool wide) => _AuthFormCard(
        title: title,
        subtitle: subtitle,
        heading: _cardHeading,
        // without a hero title the card still carries the page's one line under the hero
        lead: !_cardHeading && header ? subtitle : null,
        glyph: glyph,
        glyphTone: glyphTone,
        glyphTo: glyphTo,
        centered: centered,
        child: Builder(builder: (context) => body(context, wide)),
      );

  // ── phone / tablet ──────────────────────────────────────────────────────
  Widget _narrow(BuildContext context, BoxConstraints box, bool canBack) {
    final mq = MediaQuery.of(context);
    const overlap = AppHeroMetrics.overlapPhone;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: mq.padding.bottom + AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeroOverlap(
            overlap: overlap,
            // D-1900: the carved S bottom, like AppHero
            hero: AppCarvedHead(
              join: false,
              child: AppHeroSurface(
              shapes: false,
              child: AuthShapes(
                child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(AppSpace.md, mq.padding.top + AppSpace.xxs + AppSpace.hair, AppSpace.md,
                    AppHeroMetrics.padBottom(overlap) + AppCarvedHead.roomOf(context, join: false)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AuthHeroBar(showBack: canBack, onHero: true, actions: actions?.call(true)),
                    const SizedBox(height: AppSpace.xs),
                    AuthHeroText(kicker: kicker, title: _heroLine, squiggle: squiggle),
                  ],
                ),
              ),
              ),
            ),
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth + 2 * AppSpace.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                  child: AuthEntrance(rise: 8, child: _card(context, false)),
                ),
              ),
            ),
          ),
          if (extras != null) ...[
            const SizedBox(height: AppSpace.md),
            Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm), child: extras!),
          ],
          if (footer != null) ...[
            SizedBox(height: extras != null ? AppSpace.xs : AppSpace.lg),
            footer!,
          ],
        ],
      ),
    );
  }

  // ── wide: hero panel + form card ────────────────────────────────────────
  Widget _wide(BuildContext context, BoxConstraints box, bool canBack) {
    final panel = (box.maxWidth * 0.44).clamp(380.0, 900.0);
    return Row(
      children: [
        SizedBox(
          width: panel,
          child: AppHeroSurface(
            shapes: false,
            child: AuthShapes(
              wide: true,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl + AppSpace.sm, vertical: AppSpace.xl),
                  child: AuthHeroPanelBody(kicker: kicker, title: _heroLine, squiggle: squiggle, subtitle: heroSubtitle),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                  child: Row(
                    children: [
                      if (canBack) const AuthBackButton(onHero: false),
                      const Spacer(),
                      if (actions != null) actions!(false),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.xxl),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          AuthEntrance(child: _card(context, true)),
                          if (extras != null) ...[const SizedBox(height: AppSpace.sm), extras!],
                          if (footer != null) ...[
                            const SizedBox(height: AppSpace.md),
                            footer!,
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The hero's words: the gold kicker, then the hero line in the on-hero ink with ONE word squiggled (M7).
class AuthHeroText extends StatelessWidget {
  const AuthHeroText({super.key, this.kicker, required this.title, this.squiggle, this.subtitle, this.large = false});

  final String? kicker;
  final String title;
  final String? squiggle;
  final String? subtitle;

  /// The wide panel's display size.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = (large ? AppType.heading(context, optical: 38, sans: 34) : AppType.headline(context)).copyWith(color: c.onHero);
    final word = squiggle?.trim();
    final at = word == null || word.isEmpty ? -1 : title.indexOf(word);
    final line = at < 0
        ? Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: style)
        : Text.rich(
            TextSpan(children: [
              if (at > 0) TextSpan(text: title.substring(0, at)),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: AppSquiggle(color: c.kit.warmOnDark, child: Text(word!, style: style)), // the kicker's ink (D-1910)
              ),
              if (at + word.length < title.length) TextSpan(text: title.substring(at + word.length)),
            ]),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (kicker != null && kicker!.isNotEmpty) ...[
          Text(kicker!,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.kicker(context).copyWith(color: c.kit.warmOnDark)),
          const SizedBox(height: AppSpace.xxs),
        ],
        Semantics(header: true, label: title, child: ExcludeSemantics(child: line)),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Text(subtitle!, maxLines: 3, overflow: TextOverflow.ellipsis,
              style: AppType.body(context).copyWith(color: c.onHeroMuted, height: 1.5)),
        ],
      ],
    );
  }
}

/// The wide hero panel's content: the brand at the top, the hero words, three things the platform does as glass
/// rows, and the admin's tagline at the foot.
class AuthHeroPanelBody extends StatelessWidget {
  const AuthHeroPanelBody({super.key, this.kicker, required this.title, this.squiggle, this.subtitle});

  final String? kicker;
  final String title;
  final String? squiggle;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // measured outside the scroll view: a LayoutBuilder has no intrinsic height, and the filling sliver asks for it
    return LayoutBuilder(builder: (context, box) => CustomScrollView(slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const AuthLogoTile(size: AppTouch.min, hero: true),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: AuthBrandName(ink: c.onHero, tagline: false, large: true)),
          ]),
          const Spacer(),
          const SizedBox(height: AppSpace.xl),
          AuthHeroText(kicker: kicker, title: title, squiggle: squiggle, subtitle: subtitle, large: true),
          const SizedBox(height: AppSpace.xl),
          // three moments of a student's day float on the panel (`.a1-stk`): one at the start, one at the end lower
          // down, one back toward the start
          SizedBox(
            width: box.maxWidth,
            child: Stack(clipBehavior: Clip.none, children: [
                const SizedBox(height: _stickers),
                PositionedDirectional(
                  top: AppSpace.xxs + AppSpace.hair,
                  start: 0,
                  child: _FloatCard(
                    lead: _FloatGlyph(letter: 's7l_float_live_initial'.tr, tone: AppTone.gold),
                    title: 's7l_float_live_title'.tr,
                    subtitle: 's7l_float_live_sub'.tr,
                    live: true,
                  ),
                ),
                PositionedDirectional(
                  top: _stickers * .38,
                  end: 0,
                  child: _FloatCard(
                    lead: const _FloatGlyph(icon: Icons.check_rounded, tone: AppTone.success),
                    title: 's7l_float_exam_title'.tr,
                    subtitle: 's7l_float_exam_sub'.tr,
                  ),
                ),
                PositionedDirectional(
                  top: _stickers * .71,
                  start: box.maxWidth * .18,
                  child: _FloatCard(
                    lead: const _FloatGlyph(icon: Icons.local_fire_department_outlined, tone: AppTone.warning),
                    title: 's7l_float_streak_title'.tr,
                    subtitle: 's7l_float_streak_sub'.tr,
                  ),
                ),
              ]),
          ),
          const Spacer(),
          // the admin's tagline at the foot of the panel (`.a1-copy`)
          const _PanelTagline(),
        ]),
      ),
    ]));
  }
}

/// The stickers' field on the wide panel.
const double _stickers = 240;

class _PanelTagline extends StatelessWidget {
  const _PanelTagline();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppIdentity.instance,
        builder: (context, _) {
          final id = AppIdentity.instance;
          return Text(id.tagline.isNotEmpty ? id.tagline : 'learning_platform'.tr,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: context.colors.onHeroMuted));
        },
      );
}

/// The auth hero's three quiet shapes at the design's places (`.a1-shp`): a disc past the top end corner, a squircle
/// outline and a tilted plus. The kit's AppDriftShapes keeps the dashboards' places; these sit round the form.
class AuthShapes extends StatelessWidget {
  const AuthShapes({super.key, required this.child, this.wide = false});

  final Widget child;
  final bool wide;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _AuthShapesPainter(
          wide: wide,
          rtl: Directionality.of(context) == TextDirection.rtl,
          disc: context.colors.kit.decoA.withValues(alpha: .2),
          ring: context.colors.kit.decoB.withValues(alpha: .3),
          plus: context.colors.onHero.withValues(alpha: .12),
        ),
        child: child,
      );
}

class _AuthShapesPainter extends CustomPainter {
  const _AuthShapesPainter({required this.wide, required this.rtl, required this.disc, required this.ring, required this.plus});

  final bool wide, rtl;
  final Color disc, ring, plus;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    // the design measures from the physical left of an Arabic page: the reading end
    if (!rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawCircle(wide ? const Offset(70, 30) : const Offset(45, 5), wide ? 150 : 85, Paint()..color = disc);
    final side = wide ? 150.0 : 64.0;
    final at = wide ? Offset(size.width * .10, size.height - 110 - side) : Offset(size.width * .31, 56);
    canvas.drawRRect(
      RRect.fromRectAndRadius(at & Size.square(side), Radius.circular(side * .31)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = wide ? 3 : 2.5
        ..color = ring,
    );
    final p = wide ? 70.0 : 34.0, bar = wide ? 20.0 : 10.0;
    canvas.translate((wide ? size.width * .34 : size.width * .08) + p / 2, (wide ? size.height * .16 : 86) + p / 2);
    canvas.rotate(.24);
    canvas.drawPath(
      Path.combine(
        PathOperation.union,
        Path()..addRect(Rect.fromCenter(center: Offset.zero, width: p, height: bar)),
        Path()..addRect(Rect.fromCenter(center: Offset.zero, width: bar, height: p)),
      ),
      Paint()..color = plus,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AuthShapesPainter old) =>
      old.wide != wide || old.rtl != rtl || old.disc != disc || old.ring != ring || old.plus != plus;
}

/// A floating glass card on the wide hero panel: a glyph tile, a bold line and a small line (a live dot before it
/// on the live card). Decorative: one label for screen readers.
class _FloatCard extends StatelessWidget {
  const _FloatCard({required this.lead, required this.title, required this.subtitle, this.live = false});

  final Widget lead;
  final String title;
  final String subtitle;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$title. $subtitle',
      child: ExcludeSemantics(
        child: Container(
          constraints: BoxConstraints(maxWidth: AppWidth.reading.max / 2),
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: c.heroGlass,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
            boxShadow: AppShadow.card(context),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            lead,
            const SizedBox(width: AppSpace.sm),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(appDigits(title), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppType.row(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpace.xxs),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (live) ...[
                    Container(
                      width: AppSpace.xs,
                      height: AppSpace.xs,
                      decoration: BoxDecoration(color: c.liveBase, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpace.xxs),
                  ],
                  Flexible(
                    child: Text(appDigits(subtitle), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(
                            color: live ? c.kit.warmOnDark : c.onHeroMuted, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The floating card's glyph tile: a letter (the live teacher) or an icon, on the tone's solid fill.
class _FloatGlyph extends StatelessWidget {
  const _FloatGlyph({this.letter, this.icon, required this.tone});

  final String? letter;
  final IconData? icon;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final t = appKitTone(context, tone);
    // the letter sits on the hot (forward) fill, an icon on its tone's glass
    return Container(
      width: AppTouch.min - AppSpace.xs,
      height: AppTouch.min - AppSpace.xs,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: letter != null ? kit.hotButton : null,
        color: letter != null ? null : t.color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(letter != null ? AppRadius.pill : AppRadius.glyph),
      ),
      child: letter != null
          ? Text(letter!, style: AppType.row(context).copyWith(color: kit.hotFg, fontWeight: FontWeight.w700))
          : Icon(icon, size: AppIconSize.md, color: t.color),
    );
  }
}

/// The form card: paper with the kit shadow, the card radius of the width, an optional large glyph, the heading and
/// its one line (centred under a glyph, at the start otherwise), then the form.
class _AuthFormCard extends StatelessWidget {
  const _AuthFormCard({
    required this.title,
    required this.subtitle,
    required this.heading,
    required this.child,
    this.lead,
    this.glyph,
    this.glyphTone,
    this.glyphTo,
    this.centered = false,
  });

  final bool centered;
  final String title;
  final String? subtitle;
  final bool heading;
  final String? lead;
  final IconData? glyph;
  final KitTone? glyphTone;
  final Color? glyphTo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= Breakpoints.mobile;
    final centred = glyph != null || centered;
    final align = centred ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final textAlign = centred ? TextAlign.center : TextAlign.start;
    return Container(
      padding: wide ? const EdgeInsets.all(AppSpace.xl) : const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.ml),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(wide ? AppRadius.cardWide + AppSpace.xxs : AppRadius.cardWide),
        boxShadow: AppShadow.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (glyph != null) ...[
            Center(child: AuthGlyph(icon: glyph!, tone: glyphTone, to: glyphTo)),
            SizedBox(height: authGap(context)),
          ],
          if (heading) ...[
            Semantics(
              header: true,
              child: Text(title, textAlign: textAlign, style: authTitle(context)),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(subtitle!, textAlign: textAlign, style: authSubtitle(context)),
            ],
            SizedBox(height: authGap(context)),
          ] else if (lead != null && lead!.isNotEmpty) ...[
            Column(crossAxisAlignment: align, children: [
              Text(lead!, textAlign: textAlign, style: authSubtitle(context)),
            ]),
            SizedBox(height: authGap(context)),
          ],
          child,
        ],
      ),
    );
  }
}

/// The design's large squircle glyph (72, `.a1-icon`): the tone running into [to], the icon dark on the sun and on-hero
/// on every other tone.
class AuthGlyph extends StatelessWidget {
  const AuthGlyph({super.key, required this.icon, this.tone, this.to});

  final IconData icon;

  /// Default: the sun accent (the design's key and hourglass), running into the kit's warm orange.
  final KitTone? tone;
  final Color? to;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = tone == null;
    final t = tone ?? c.kit.accent(AppAccent.sun);
    return ExcludeSemantics(
      child: Container(
        width: AppDashSize.avatar,
        height: AppDashSize.avatar,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.cardWide),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [t.color, to ?? (sun ? Color.lerp(t.color, c.kit.hotButton.colors.first, .8)! : Color.lerp(t.color, t.ink, .55)!)],
          ),
        ),
        child: Icon(icon, size: AppIconSize.xl, color: sun ? t.ink : c.onHero),
      ),
    );
  }
}

// ── Hero bar: [back] logo wordmark ............ [switches] ───────────────────
class AuthHeroBar extends StatelessWidget {
  const AuthHeroBar({super.key, this.showBack = false, this.actions, this.onHero = false});

  final bool showBack;
  final Widget? actions;

  /// On the hero band: the name in the on-hero ink, the back chip glass.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // a narrow phone with large text keeps back and the switches (targets stay 48 dp); the brand gives way first
    return LayoutBuilder(builder: (context, box) {
      final roomy = box.maxWidth >= 360 || MediaQuery.textScalerOf(context).scale(1) <= 1;
      return Row(
        children: [
          if (showBack) ...[AuthBackButton(onHero: onHero), const SizedBox(width: AppSpace.xxs)],
          if (roomy) ...[
            const AuthLogoTile(size: AppTouch.min - AppSpace.xs, hero: true),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: onHero ? AuthBrandName(ink: c.onHero, tagline: false) : const AuthBrandName(onHero: false),
            ),
          ] else
            const Spacer(),
          const SizedBox(width: AppSpace.xs),
          if (actions != null) actions!,
        ],
      );
    });
  }
}

/// A back button (48 dp): glass on the hero, a paper chip on the canvas. The arrow mirrors itself in Arabic.
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key, this.onHero = true});

  final bool onHero;

  @override
  Widget build(BuildContext context) => _RoundButton(
        tooltip: AppConfig.lang == 'ar' ? 'رجوع' : 'Back',
        onHero: onHero,
        onTap: () => Navigator.of(context).maybePop(),
        child: Icon(Icons.arrow_back_rounded, size: AppIconSize.md, color: onHero ? context.colors.onHero : context.colors.textDark),
      );
}

/// 48 dp hit area around a 40 dp chip (wider when [child] is): glass on the hero, paper with a hairline on the
/// canvas, radius pill, a press that sinks it a little (none under Reduce motion).
class _RoundButton extends StatefulWidget {
  const _RoundButton({required this.tooltip, required this.onTap, required this.child, this.semanticLabel, this.onHero = false});

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final String? semanticLabel;
  final bool onHero;

  @override
  State<_RoundButton> createState() => _RoundButtonState();
}

class _RoundButtonState extends State<_RoundButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final plate = widget.onHero ? AppTouch.min - AppSpace.md + AppSpace.hair : AppTouch.min - AppSpace.sm;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.semanticLabel ?? widget.tooltip,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
          child: Center(
            widthFactor: 1,
            child: AnimatedScale(
              scale: _down ? 0.94 : 1,
              duration: AppMotion.of(context).fast,
              curve: AppEase.out,
              child: Material(
                color: widget.onHero ? c.heroGlass : c.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  side: BorderSide(color: widget.onHero ? c.heroGlassBorder : c.divider, width: AppBorder.hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onTap();
                  },
                  onHighlightChanged: (v) => setState(() => _down = v),
                  child: Container(
                    constraints: BoxConstraints(minWidth: plate, minHeight: plate),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair),
                    alignment: Alignment.center,
                    child: widget.child,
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

// ── Header: title + subtitle (on a surface) ──────────────────────────────────
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: AppType.headline(context)),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(subtitle!, style: AppType.body(context).copyWith(height: 1.5)),
          ],
        ],
      ),
    );
  }
}

// ── Compact logo + name row (for screens that draw their own page) ───────────
class AuthTopBar extends StatelessWidget {
  const AuthTopBar({super.key, this.compact = false, this.showBack});

  /// Smaller logo, for long forms.
  final bool compact;

  /// Kept for older callers; the back button lives in the page chrome now.
  final bool? showBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AuthLogoTile(size: compact ? AppTouch.min - AppSpace.xs : AppTouch.min + AppSpace.xxs),
        const SizedBox(width: AppSpace.sm),
        const Flexible(child: AuthBrandName(onHero: false)),
      ],
    );
  }
}

// ── Small tinted hint (icon + text) ──────────────────────────────────────────

/// A short piece of information: the sky block tint (system.md §5: sky = information), the icon and the line in the
/// block's ink.
class AuthInfoBanner extends StatelessWidget {
  const AuthInfoBanner({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tone = AppBlockColors.of(context, AppBlockTone.sky);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: tone.surface,
        borderRadius: AppRadius.cardAll,
        border: tone.border == null ? null : Border.all(color: tone.border!, width: AppBorder.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? Icons.info_outline_rounded, size: AppIconSize.md, color: tone.ink),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(text, style: AppType.label(context).copyWith(color: tone.ink, height: 1.5)),
          ),
        ],
      ),
    );
  }
}

// ── Switches ─────────────────────────────────────────────────────────────────

/// The design's "?" and the language, side by side; the theme toggle sits inside the "?" sheet.
class AuthSwitches extends StatelessWidget {
  const AuthSwitches({super.key, this.onHero = true});

  final bool onHero;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [AuthLangSwitch(onHero: onHero), AuthHelpButton(onHero: onHero)],
      );
}

/// The "?" of every auth page (Stu1Auth): a short sheet of three answers and the dark-mode switch, which used to be
/// a button of its own on the hero.
class AuthHelpButton extends StatelessWidget {
  const AuthHelpButton({super.key, this.onHero = true});

  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    return _RoundButton(
      tooltip: ar ? 'مساعدة' : 'Help',
      onHero: onHero,
      onTap: () => showAppSheet<void>(context, (_) => const AuthHelpSheet()),
      child: Text('?', style: AppType.label(context).copyWith(color: onHero ? c.onHero : c.textDark, fontWeight: FontWeight.w800, height: 1.1)),
    );
  }
}

class AuthHelpSheet extends StatelessWidget {
  const AuthHelpSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final provider = context.watch<ProfileProvider>();
    final ar = AppConfig.lang == 'ar';
    Widget line(IconData icon, String ar_, String en) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: AppIconSize.md, color: c.primary),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(ar ? ar_ : en, style: AppType.body(context))),
          ]),
        );
    return AppSheetContent(
      title: ar ? 'تحتاج مساعدة؟' : 'Need a hand?',
      children: [
        line(DirIcons.login, 'سجّل دخولك ببريدك أو هاتفك أو اسم المستخدم، ثم كلمة المرور.',
            'Sign in with your email, phone or username, then your password.'),
        line(Icons.lock_reset_rounded, 'نسيت كلمة المرور؟ اضغط «نسيت كلمة المرور» وسنرسل لك رمزًا.',
            'Forgot your password? Tap "Forgot password" and we will send you a code.'),
        line(Icons.family_restroom_rounded, 'إن أنشأ لك ولي أمرك حسابًا، ادخل بالكود الذي أعطاك إياه.',
            'If a parent made your account, sign in with the code they gave you.'),
        AppSwitchTile(
          key: const ValueKey('auth.help.dark'),
          icon: Icons.dark_mode_rounded,
          title: ar ? 'الوضع الداكن' : 'Dark mode',
          value: provider.darkMode,
          onChanged: (v) => provider.changeMode(v),
        ),
      ],
    );
  }
}

class AuthThemeSwitch extends StatelessWidget {
  const AuthThemeSwitch({super.key, this.onHero = true});

  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    return AuthThemeButton(
      dark: provider.darkMode,
      onHero: onHero,
      onTap: () => provider.changeMode(!provider.darkMode),
    );
  }
}

/// The theme toggle from plain values: a sun / moon in ink that turns as it swaps.
class AuthThemeButton extends StatelessWidget {
  const AuthThemeButton({super.key, required this.dark, required this.onTap, this.onHero = true});

  final bool dark;

  /// Glass on the hero, paper on the canvas.
  final bool onHero;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    final tip = dark ? (ar ? 'الوضع الفاتح' : 'Light mode') : (ar ? 'الوضع الداكن' : 'Dark mode');
    return _RoundButton(
      tooltip: tip,
      onHero: onHero,
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context).slow,
        switchInCurve: AppEase.out,
        transitionBuilder: (child, a) => RotationTransition(
          turns: Tween(begin: 0.75, end: 1.0).animate(a),
          child: FadeTransition(opacity: a, child: child),
        ),
        child: Icon(
          dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
          key: ValueKey(dark),
          size: AppIconSize.md,
          color: onHero ? c.onHero : c.textDark,
        ),
      ),
    );
  }
}

class AuthLangSwitch extends StatelessWidget {
  const AuthLangSwitch({super.key, this.onHero = true});

  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final ar = AppConfig.lang == 'ar';
    return AuthLangButton(
      arabic: ar,
      onHero: onHero,
      onTap: () => context.read<LangProvider>().changeLang(ar ? 'en' : 'ar'),
    );
  }
}

/// The language toggle from plain values: names the language it switches TO, in that language.
class AuthLangButton extends StatelessWidget {
  const AuthLangButton({super.key, required this.arabic, required this.onTap, this.onHero = true});

  final bool arabic;

  /// Glass on the hero, paper on the canvas.
  final bool onHero;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _RoundButton(
      tooltip: arabic ? 'English' : 'العربية',
      semanticLabel: arabic ? 'Switch to English' : 'التبديل إلى العربية',
      onHero: onHero,
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context).base,
        child: Text(
          arabic ? 'English' : 'عربي',
          key: ValueKey(arabic),
          // the other language's name: its own font is the fallback (Inter has no Arabic letters)
          style: AppType.label(context).copyWith(
              color: onHero ? c.onHero : c.textDark, fontWeight: FontWeight.w700, height: 1.1, fontFamilyFallback: AppFonts.fallback),
        ),
      ),
    );
  }
}
