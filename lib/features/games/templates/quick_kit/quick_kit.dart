// lib/features/games/templates/quick_kit/quick_kit.dart — what the three quick games (tf_swipe, quiz_rush, memory_match;
// hubs E3) are drawn with, so they feel like one family with the basket and the runner.
//
//   QuickLook     the colours of a round, from the age theme and the kit (a calm round has no red)
//   QuickText     a question's text: its own direction, ﴿ ayah ﴾ in the Quran face
//   QuickScene    the page: the age's scene, the session shell, the owl, the keyboard and the burst layer
//   QuickStatus   points and the multiplier, on the HUD's dark glass
//   QuickWhy      the inside of a miss that teaches: the truth, why, "go on"
//   QuickOutro    how the round ended
//
// Strings: docs/hubs/strings/new_e3.json (hub_quick_*), folded into assets/translation.json by the registration task.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart' show gameTypingNow;
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';

import 'quick_burst.dart';
import 'quick_rules.dart';

export 'quick_burst.dart';
export 'quick_rules.dart';

/// Under this height (a phone on its side) a game uses its low layout and the owl stays home.
const double kQuickShort = 480;

// ─────────────────────────────────────────────────────────────────────────────
//  Colours
// ─────────────────────────────────────────────────────────────────────────────

class QuickLook {
  QuickLook._(this.theme, {required this.yes, required this.no, required this.bad, required this.accents, required this.hot});

  factory QuickLook.of(BuildContext context, AgeTheme theme) {
    final c = context.colors, kit = c.kit, p = theme.palette;
    Color on(Color x, [double ratio = 4.5]) => _readable(x, p.paper, p.ink, ratio);
    return QuickLook._(
      theme,
      yes: on(c.success),
      no: on(theme.calm ? p.accent2 : kit.accent(AppAccent.pink).color),
      bad: on(theme.calm ? p.accent2 : c.danger),
      accents: [for (final a in const [AppAccent.grape, AppAccent.sky, AppAccent.mint, AppAccent.pink]) on(kit.accent(a).color, 3)],
      hot: kit.hotA,
    );
  }

  final AgeTheme theme;

  /// "True" and a right answer, "false", a miss: each reads on [paper], and [paper] reads on each.
  final Color yes, no, bad;
  final Color hot;

  /// The card backs and bands (they say nothing about right or wrong).
  final List<Color> accents;

  bool get calm => theme.calm;
  Color get paper => theme.palette.paper;
  Color get ink => theme.palette.ink;
  Color get quiet => ink.withValues(alpha: 0.74);
  Color get gold => theme.palette.gold;

  /// Gold as a text colour on [paper].
  Color get goldInk => _readable(gold, paper, ink, 4.5);

  List<Color> get sparks => [gold, paper, hot, accents.last];

  Color tint(Color c, [double a = 0.14]) => Color.alphaBlend(c.withValues(alpha: a), paper);

  /// A card: paper on a solid edge, with one soft shadow.
  BoxDecoration card({Color? fill, Color? edge, double radius = AppRadius.cardWide}) => BoxDecoration(
        color: fill ?? paper,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: ink.withValues(alpha: 0.26), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.sm)),
          BoxShadow(color: edge ?? Color.lerp(paper, ink, 0.22)!, offset: const Offset(0, AppSpace.xxs)),
        ],
      );
}

/// [c] darkened toward [ink] until it reads on [paper] at [ratio].
Color _readable(Color c, Color paper, Color ink, double ratio) {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
  }

  var out = c;
  for (var i = 1; i <= 10 && contrast(out, paper) < ratio; i++) {
    out = Color.lerp(c, ink, i / 10)!;
  }
  return out;
}

/// The theme a round is played in: the level's forced age or the page's, calm for sacred text.
AgeTheme quickTheme(BuildContext context, GameSession s) {
  final c = context.colors;
  final calm = s.calm || s.sacred || s.deck.drawn.any((i) => i.sacred);
  final forced = GameAge.values.where((a) => a.name == s.settings.theme).firstOrNull;
  if (forced == null) return stageThemeOf(context, calm: calm);
  return AgeTheme.build(forced, calm: calm, night: c.isDark && !calm, primary: c.primary);
}

// ─────────────────────────────────────────────────────────────────────────────
//  Text
// ─────────────────────────────────────────────────────────────────────────────

/// The type size of a text in a card: big when short.
double quickSize(int chars, {double big = 30, double small = 17}) => chars <= 18
    ? big
    : chars >= 110
        ? small
        : big + (small - big) * math.sqrt((chars - 18) / 92);

class QuickText extends StatelessWidget {
  const QuickText(this.text, {super.key, required this.size, required this.color, this.w = FontWeight.w700, this.maxLines, this.h = 1.45});
  final String text;
  final double size, h;
  final Color color;
  final FontWeight w;
  final int? maxLines;

  static final RegExp _ayah = RegExp('﴿[^﴾]*﴾');

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in _ayah.allMatches(text)) {
      if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
      spans.add(TextSpan(text: m.group(0), style: quranTextStyle(size * 0.92, color: color)));
      at = m.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(style: appText(size, w: w, c: color, h: h), children: spans),
      textAlign: TextAlign.center,
      textDirection: textDirectionOf(text, TextDirection.ltr),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The page
// ─────────────────────────────────────────────────────────────────────────────

/// The keys that press a button in every quick game.
bool quickPress(LogicalKeyboardKey k) =>
    k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter;

/// A game's own sounds and vibration, through the games' one seam (the mute and the vibration switch hold).
void quickCue(GameSession s, {GameSound? sound, GameHaptic? buzz, bool silent = false}) {
  if (silent) return;
  if (sound != null) GameFeedback.instance.play(sound, sacred: s.sacred);
  if (buzz != null) GameFeedback.instance.vibrate(buzz, calm: s.calm || s.sacred);
}

/// The scene of a quick game. [builder] gets the room under the HUD (the burst layer has the same origin); [onKey]
/// answers true when the game used the key.
class QuickScene extends StatefulWidget {
  const QuickScene({
    super.key,
    required this.session,
    required this.look,
    required this.kinds,
    required this.burst,
    required this.builder,
    required this.onKey,
    this.behind,
    this.hits = 0,
    this.onHint,
    this.owl = true,
    this.silent = false,
  });

  final GameSession session;
  final QuickLook look;
  final Set<MechanicKind> kinds;
  final QuickBurst burst;
  final Widget Function(BuildContext context, BoxConstraints box) builder;
  final bool Function(LogicalKeyboardKey key) onKey;

  /// Between the scene and the game (the swipe's side glow, the rush's speed lines).
  final Widget? behind;

  /// Right answers so far: the owl hops on each.
  final int hits;
  final VoidCallback? onHint;
  final bool owl, silent;

  @override
  State<QuickScene> createState() => _QuickSceneState();
}

class _QuickSceneState extends State<QuickScene> {
  final FocusNode _focus = FocusNode(debugLabel: 'quick game');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent || gameTypingNow() || HardwareKeyboard.instance.isControlPressed) return KeyEventResult.ignored;
    return widget.onKey(e.logicalKey) ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.look.theme;
    final page = AgeThemeScope(
      theme: theme,
      child: GameSessionShell(
        session: widget.session,
        kinds: widget.kinds,
        silent: widget.silent,
        onHint: widget.onHint,
        onScene: theme.onSky,
        overlay: true,
        // the game draws its own effects and words; the shell's answer sounds still play
        fx: false,
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _key,
          child: Listener(
            onPointerDown: (_) {
              if (!_focus.hasFocus && !gameTypingNow()) _focus.requestFocus();
            },
            child: LayoutBuilder(builder: (context, box) {
              final pad = MediaQuery.paddingOf(context);
              final short = box.maxHeight < kQuickShort, wide = box.maxWidth >= kGamePhoneWidth;
              final top = pad.top + (short && wide ? GameSessionShell.barHeight - AppSpace.ml : GameSessionShell.barHeight);
              return Stack(children: [
                Positioned.fill(child: RepaintBoundary(child: GameSceneBackdrop(theme: theme, child: const SizedBox.expand()))),
                if (widget.behind != null) Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: widget.behind))),
                if (widget.owl && box.maxWidth >= AppWidth.reading.max && !short)
                  PositionedDirectional(
                    start: AppSpace.xxl,
                    bottom: pad.bottom + AppSpace.xl,
                    child: IgnorePointer(child: AppBump(trigger: widget.hits, child: const GamesOwl(width: AppDashSize.disc + AppSpace.xxl))),
                  ),
                Positioned(top: top, left: pad.left, right: pad.right, bottom: pad.bottom, child: LayoutBuilder(builder: widget.builder)),
                Positioned(
                  top: top,
                  left: pad.left,
                  right: pad.right,
                  bottom: 0,
                  child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: QuickBurstPainter(widget.burst), size: Size.infinite))),
                ),
              ]);
            }),
          ),
        ),
      ),
    );
    // the web fetches the Quran face on demand
    return widget.session.deck.drawn.any(quickSacred) ? quranFontGate(page) : page;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Points and the run (plain values)
// ─────────────────────────────────────────────────────────────────────────────

/// The points and the multiplier. [heat] (0..1) is how long the multiplier still holds; null = it does not cool.
class QuickStatus extends StatelessWidget {
  const QuickStatus({super.key, required this.look, required this.points, required this.run, required this.times, this.heat, this.trailing});
  final QuickLook look;
  final int points, run, times;
  final ValueNotifier<double>? heat;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final hot = times >= 3;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        GameHudPill(
          theme: look.theme,
          semantics: gt('hub_quick_points_n', {'n': appNumber(points)}),
          child: ExcludeSemantics(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.bolt_rounded, size: AppIconSize.md, color: look.gold),
              const SizedBox(width: AppSpace.xxs),
              Text(appNumber(points), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ),
        if (run >= 2) ...[
          const SizedBox(width: AppSpace.xs),
          AppBump(
            trigger: run,
            child: Semantics(
              label: gt('hub_quick_run_n', {'n': appNumber(run)}),
              excludeSemantics: true,
              child: Container(
                height: gameHudPillHeight(MediaQuery.sizeOf(context).width),
                padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, end: AppSpace.sm),
                decoration: BoxDecoration(color: hot ? look.gold : look.paper, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox.square(
                    dimension: AppSpace.lg + AppSpace.xxs,
                    child: Stack(alignment: Alignment.center, children: [
                      if (heat != null)
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(painter: _HeatPainter(heat!, hot ? look.ink : look.hot, look.ink.withValues(alpha: 0.14))),
                          ),
                        ),
                      Icon(Icons.local_fire_department_rounded, size: AppIconSize.sm, color: look.ink),
                    ]),
                  ),
                  const SizedBox(width: AppSpace.xxs),
                  Text('×${appNumber(times)}', textDirection: TextDirection.ltr, style: appText(16, w: FontWeight.w900, c: look.ink)),
                ]),
              ),
            ),
          ),
        ],
        if (trailing != null) ...[const SizedBox(width: AppSpace.xs), trailing!],
      ]),
    );
  }
}

/// The ring around the flame: what is left of the multiplier's time.
class _HeatPainter extends CustomPainter {
  _HeatPainter(this.heat, this.color, this.track) : super(repaint: heat);
  final ValueNotifier<double> heat;
  final Color color, track;
  final Paint _p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = AppBorder.line;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(AppBorder.strong);
    canvas.drawArc(r, 0, math.pi * 2, false, _p..color = track);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * heat.value.clamp(0.0, 1.0), false, _p..color = color);
  }

  @override
  bool shouldRepaint(_HeatPainter old) => old.color != color || old.track != track || old.heat != heat;
}

// ─────────────────────────────────────────────────────────────────────────────
//  A miss that teaches, and the end (plain values)
// ─────────────────────────────────────────────────────────────────────────────

/// What a miss says: [title] (the question again), [label] + [answer] (the truth), [why]. The caller gives the paper.
class QuickWhy extends StatelessWidget {
  const QuickWhy({
    super.key,
    required this.look,
    required this.label,
    required this.answer,
    this.title = '',
    this.why = '',
    this.back = false,
    this.onGo,
    this.answerColor,
  });
  final QuickLook look;
  final String title, label, answer, why;

  /// The question comes back later: say so.
  final bool back;
  final VoidCallback? onGo;
  final Color? answerColor;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        container: true,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (title.isNotEmpty) ...[
            QuickText(title, size: title.length > 60 ? 15 : 17, color: look.quiet, w: FontWeight.w600),
            const SizedBox(height: AppSpace.sm),
          ],
          Text(label, textAlign: TextAlign.center, style: appText(13, w: FontWeight.w600, c: look.quiet)),
          const SizedBox(height: AppSpace.xxs),
          QuickText(answer, size: quickSize(answer.length, big: 27), color: answerColor ?? look.yes, w: FontWeight.w900),
          if (why.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            QuickText(why, size: 15.5, color: look.ink, w: FontWeight.w500, h: 1.55),
          ],
          const SizedBox(height: AppSpace.md),
          if (back) ...[
            Text(translate('hub_quick_back'), textAlign: TextAlign.center, style: appText(13, w: FontWeight.w700, c: look.goldInk)),
            const SizedBox(height: AppSpace.xs),
          ],
          QuickGo(look: look, onTap: onGo),
        ]),
      );
}

/// "Go on": the one button of a lesson.
class QuickGo extends StatelessWidget {
  const QuickGo({super.key, required this.look, required this.onTap});
  final QuickLook look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: AppPressScale(
          child: GestureDetector(
            key: const ValueKey('quick.go'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppSpace.xxxl * 2.5),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xs),
              decoration: BoxDecoration(color: look.ink, borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(translate('hub_quick_go'), textAlign: TextAlign.center, style: appText(16, w: FontWeight.w800, c: look.paper)),
              ),
            ),
          ),
        ),
      );
}

typedef QuickStat = ({IconData icon, String value, String label});

class QuickOutro extends StatelessWidget {
  const QuickOutro({super.key, required this.look, required this.title, required this.icon, required this.stats, this.won = true, this.onGo});
  final QuickLook look;
  final String title;
  final IconData icon;
  final List<QuickStat> stats;
  final bool won;
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppWidth.form.max * 0.7),
            child: AppPopIn(
              from: 0.86,
              child: Semantics(
                liveRegion: true,
                container: true,
                child: Container(
                  decoration: look.card(),
                  padding: AppSpace.block,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: AppDashSize.avatar,
                      height: AppDashSize.avatar,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: won ? look.gold : look.tint(look.ink, 0.1)),
                      child: Icon(icon, size: AppIconSize.hero, color: look.ink),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(title, textAlign: TextAlign.center, style: appText(25, w: FontWeight.w900, c: look.ink, h: 1.3)),
                    const SizedBox(height: AppSpace.ml),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final s in stats)
                        Expanded(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(s.icon, size: AppIconSize.lg, color: look.goldInk),
                            const SizedBox(height: AppSpace.xxs),
                            FittedBox(fit: BoxFit.scaleDown, child: Text(s.value, style: appText(23, w: FontWeight.w900, c: look.ink))),
                            Text(s.label,
                                textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(13, w: FontWeight.w600, c: look.quiet)),
                          ]),
                        ),
                    ]),
                    const SizedBox(height: AppSpace.ml),
                    QuickGo(look: look, onTap: onGo),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}
