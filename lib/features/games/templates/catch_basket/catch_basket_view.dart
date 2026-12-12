// lib/features/games/templates/catch_basket/catch_basket_view.dart — the page of Catch Basket (hubs E1). A deferred
// library: only catch_basket.dart imports it.
//
//   CatchBasketView     the round: GameSessionShell (pause, timer, back guard) > the design's scene (GameSceneBackdrop:
//                       sea, night, garden or sand, with the owl on the hill) > GameControls (finger, mouse, keys) >
//                       FlameHost > CatchBasketGame, with the question card on top
//   CatchBasketCard     plain values: hearts, points, what to catch (the design's white card)
//   CatchBasketLesson   plain values: the miss that teaches (what it was, the right answer, why)
//   CatchBasketOutro    plain values: how the round ended (points, accuracy, best combo)
//
// Controls: the basket follows a finger or the mouse, or the arrows / A D push it. A press goes on from a lesson. A
// screen reader gets one action per answer in the sky ("Catch …"): the basket then waits for that one.
//
// Sounds reuse the games' set: an answer is `correct` / `combo` / `wrong` (the shell plays those from the session), a
// pick of a "catch them all" wave `correct`, a star `snap`, the rim `tap`, a new wave `flip`, the golden basket
// `combo`. Vibration goes through GameFeedback, so the device's switches hold.
//
// Strings: docs/hubs/strings/new_e1.json (hub_catch_*), folded into assets/translation.json by the registration task.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/games/bases/lane_runner.dart' show textIsRtl;
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';

import 'catch_basket_art.dart';
import 'catch_basket_game.dart';
import 'catch_basket_round.dart';

/// Under this height (a phone on its side) the card is one line and the owl stays home.
const double _kShortScene = 480;

/// The game's colours on [theme]: its palette, the kit's accents for the fruit (the design's balloon colours; they say
/// nothing about right or wrong). A [calm] round keeps its warnings out of red.
CatchLook catchLookOf(BuildContext context, AgeTheme theme, {bool calm = false}) {
  final c = context.colors, kit = c.kit;
  return CatchLook.from(
    theme,
    fruits: [for (final a in const [AppAccent.pink, AppAccent.grape, AppAccent.sun, AppAccent.mint, AppAccent.sky]) kit.accent(a).color],
    ribbon: kit.hotA,
    leaf: kit.accent(AppAccent.lime).color,
    success: c.success,
    danger: calm ? theme.palette.gold : c.danger,
  );
}

class CatchBasketView extends StatefulWidget {
  const CatchBasketView({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;

  /// Which control hint is shown: null = the finger's where a finger plays ([gameTouchLikely]).
  final bool? touch;

  @override
  State<CatchBasketView> createState() => CatchBasketViewState();
}

class CatchBasketViewState extends State<CatchBasketView> {
  late final GameInput _input = GameInput(calm: s.calm);
  CatchBasketGame? _game;
  late AgeTheme _theme;
  double _cardH = 0;

  GameSession get s => widget.session;

  /// The game and its input (tests drive them).
  CatchBasketGame get game => _game!;
  GameInput get input => _input;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) return;
    final c = context.colors;
    final forced = GameAge.values.where((a) => a.name == s.settings.theme).firstOrNull;
    _theme = forced == null ? AgeThemeScope.of(context) : AgeTheme.build(forced, night: c.isDark, primary: c.primary);
    final look = catchLookOf(context, _theme, calm: s.calm);
    // the game keeps and draws the hearts: the session mirrors them (loseLife) and the shell draws no second row
    s.ownLives = true;
    s.onLeave = () => _game?.leave();
    List<CatchWave> plan(List<GameItem> items, int from) =>
        planCatchWaves(items, lang: AppConfig.lang, yes: translate('hub_catch_true'), no: translate('hub_catch_false'));
    _game = CatchBasketGame(
      input: _input,
      session: s,
      look: look,
      quiet: s.calm,
      lives: s.settings.lives,
      textScale: MediaQuery.textScalerOf(context).scale(1),
      dpr: MediaQuery.devicePixelRatioOf(context),
      waves: plan(s.items, 0),
      plan: plan,
      labels: CatchLabels(
        wave: (n) => gt('hub_catch_wave', {'n': appNumber(n)}),
        combo: (n) => gt('hub_catch_combo', {'n': appNumber(n)}),
        number: appNumber,
        close: translate('hub_catch_close'),
        slow: translate('hub_catch_slow'),
        finale: translate('hub_catch_finale'),
      ),
    )..onCue = _cue;
  }

  @override
  void dispose() {
    _game?.onCue = null;
    _input.dispose();
    super.dispose();
  }

  void _cue(CatchCue cue) {
    final f = GameFeedback.instance;
    void play(GameSound x) => f.play(x, silent: widget.silent);
    void buzz(GameHaptic h) {
      if (!widget.silent) f.vibrate(h, calm: s.calm);
    }

    final many = _game?.wave?.mode == CatchMode.many;
    switch (cue) {
      case CatchCue.wave:
      case CatchCue.again:
        play(GameSound.flip);
      case CatchCue.pick:
        play(GameSound.correct);
        buzz(GameHaptic.light);
      case CatchCue.right:
      case CatchCue.clear:
        // the answer's own sound is the shell's
        buzz(GameHaptic.light);
      case CatchCue.wrong:
        // in a "catch them all" wave a wrong catch is not an answer yet: the shell is silent on it
        if (many && !s.calm) play(GameSound.wrong);
        buzz(GameHaptic.heavy);
      case CatchCue.missed:
        if (!s.calm && !many) play(GameSound.wrong);
        buzz(GameHaptic.heavy);
      case CatchCue.rim:
        play(GameSound.tap);
        buzz(GameHaptic.select);
      case CatchCue.star:
        play(GameSound.snap);
      case CatchCue.clock:
      case CatchCue.hot:
        play(GameSound.combo);
        buzz(GameHaptic.medium);
      case CatchCue.won:
      case CatchCue.lost:
        break;
    }
  }

  void _cardSized(double h) {
    if (mounted && (h - _cardH).abs() > 0.5) setState(() => _cardH = h);
  }

  @override
  Widget build(BuildContext context) {
    final game = _game!;
    final touch = widget.touch ?? gameTouchLikely();
    return AgeThemeScope(
      theme: _theme,
      child: GameSessionShell(
        session: s,
        kinds: const {MechanicKind.choose, MechanicKind.selectAll, MechanicKind.classify},
        silent: widget.silent,
        onScene: _theme.onSky,
        overlay: true,
        // the game draws its own hearts, bursts and feedback
        showLives: false,
        fx: false,
        child: LayoutBuilder(builder: (context, box) {
          final pad = MediaQuery.paddingOf(context);
          final short = box.maxHeight < _kShortScene, wide = box.maxWidth >= kGamePhoneWidth;
          final cardTop = pad.top + (short ? GameSessionShell.barHeight - AppSpace.ml : GameSessionShell.barHeight);
          // the basket stands on the near hill, with room under it for the thumb
          final ground = pad.bottom + (short ? AppSpace.lg : AppSpace.xxl + AppSpace.xs);
          game.setInsets(top: cardTop + _cardH, bottom: ground, left: pad.left, right: pad.right);
          return Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: GameSceneBackdrop(theme: _theme, child: const SizedBox.expand()))),
            if (!short)
              PositionedDirectional(
                start: wide ? AppSpace.xl : AppSpace.sm,
                bottom: ground - AppSpace.md,
                child: IgnorePointer(
                  child: ValueListenableBuilder<CatchHud>(
                    valueListenable: game.hud,
                    builder: (context, hud, owl) => AppBump(trigger: hud.hits, child: owl!),
                    child: GamesOwl(width: wide ? AppDashSize.ring : AppDashSize.avatarSm),
                  ),
                ),
              ),
            Positioned.fill(
              child: GameControls(
                input: _input,
                session: s,
                joystick: false,
                fire: false,
                touch: touch,
                child: ValueListenableBuilder<CatchHud>(
                  valueListenable: game.hud,
                  builder: (context, hud, scene) => Semantics(
                    customSemanticsActions: hud.options.isEmpty
                        ? null
                        : {
                            for (final o in hud.options)
                              CustomSemanticsAction(label: gt('hub_catch_action', {'w': o.text})): () => game.chase(o.value),
                          },
                    child: scene,
                  ),
                  child: FlameHost(game: game, session: s, semanticLabel: translate('hub_catch_label'), onReduceMotion: game.setReduced),
                ),
              ),
            ),
            Positioned(
              top: cardTop,
              left: AppSpace.sm,
              right: AppSpace.sm,
              // the mouse steers through the card too
              child: IgnorePointer(
                child: Center(
                  child: _Measured(
                    onHeight: _cardSized,
                    child: ValueListenableBuilder<CatchHud>(
                      valueListenable: game.hud,
                      builder: (context, hud, _) => AnimatedOpacity(
                        opacity: hud.outcome == null ? 1 : 0,
                        duration: AppMotion.of(context).fast,
                        child: CatchBasketCard(hud: hud, look: game.look, compact: short),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<CatchHud>(
                  valueListenable: game.hud,
                  builder: (context, hud, _) => _words(context, hud, cardTop + _cardH, touch: touch, bottom: pad.bottom),
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }

  /// The words over the field: a short toast under the card, a lesson, the control hint, the end card.
  Widget _words(BuildContext context, CatchHud hud, double top, {required bool touch, required double bottom}) {
    if (hud.outcome != null) return CatchBasketOutro(hud: hud, look: game.look);
    final m = hud.message;
    if (m != null && m.holds) {
      return Padding(
        padding: EdgeInsets.only(top: game.lessonY, bottom: AppSpace.xs),
        // a screen with little room under the fruit shows it smaller, never cut
        child: Align(
          alignment: Alignment.topCenter,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: (MediaQuery.sizeOf(context).width).clamp(0.0, AppWidth.form.max * 0.7),
              child: Center(child: CatchBasketLesson(key: ValueKey(m), message: m, mode: hud.mode, look: game.look)),
            ),
          ),
        ),
      );
    }
    return Stack(children: [
      if (m != null)
        Positioned(
          top: top + AppSpace.sm,
          left: AppSpace.md,
          right: AppSpace.md,
          child: Center(
            child: GameToast(
              key: ValueKey(m),
              compact: true,
              ok: m.said == CatchSaid.right || m.said == CatchSaid.perfect,
              text: switch (m.said) {
                CatchSaid.right => gt('hub_catch_right', {'n': appNumber(m.points)}),
                CatchSaid.perfect => gt('hub_catch_perfect', {'n': appNumber(m.points)}),
                CatchSaid.fix => m.answer.isEmpty ? gt('hub_catch_not_one', {'w': m.word}) : gt('hub_catch_is', {'w': m.word, 'g': m.answer}),
                _ => translate('hub_catch_again'),
              },
            ),
          ),
        ),
      Positioned(
        left: AppSpace.md,
        right: AppSpace.md,
        bottom: bottom + AppSpace.xs,
        child: AnimatedOpacity(
          opacity: hud.wave <= 1 ? 1 : 0,
          duration: AppMotion.of(context).slow,
          child: Text(
            translate(touch ? 'hub_catch_touch' : 'hub_catch_keys'),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: appText(13, w: FontWeight.w700, c: _onHill),
          ),
        ),
      ),
    ]);
  }

  /// The ink on the near hill.
  Color get _onHill => _theme.palette.near.computeLuminance() > 0.3 ? _theme.palette.ink : _theme.palette.paper;
}

/// The design's white card on the sky.
BoxDecoration _paper(CatchLook look) => BoxDecoration(
      color: look.paper,
      borderRadius: BorderRadius.circular(AppRadius.cardWide),
      boxShadow: [BoxShadow(color: look.ink.withValues(alpha: 0.28), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.sm))],
    );

// ─────────────────────────────────────────────────────────────────────────────
//  The question card (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class CatchBasketCard extends StatelessWidget {
  const CatchBasketCard({super.key, required this.hud, required this.look, this.compact = false});
  final CatchHud hud;
  final CatchLook look;

  /// One line: the hearts, what to catch, the points (a phone on its side).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final quiet = look.ink.withValues(alpha: 0.72);
    final sort = hud.mode == CatchMode.sort;
    final big = hud.finale ? translate('hub_catch_finale') : (sort ? gt('hub_catch_target', {'g': hud.target}) : hud.prompt);
    final small = hud.finale ? translate('hub_catch_finale_hint') : (sort ? hud.prompt : translate(hud.mode == CatchMode.many ? 'hub_catch_many' : 'hub_catch_one'));
    final gold = Color.lerp(look.gold, look.ink, 0.35)!;
    Widget question(double size, int lines) => Directionality(
          textDirection: textIsRtl(big) ? TextDirection.rtl : TextDirection.ltr,
          child: Text(big,
              textAlign: TextAlign.center, maxLines: lines, overflow: TextOverflow.ellipsis, style: appText(size, w: FontWeight.w800, c: look.ink, h: 1.4)),
        );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: AppWidth.form.max),
      child: DecoratedBox(
        decoration: _paper(look),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: compact ? AppSpace.xs : AppSpace.sm),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Semantics(
                label: gt('hub_catch_lives', {'n': appNumber(hud.lives)}),
                child: ExcludeSemantics(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < hud.maxLives; i++)
                      Icon(i < hud.lives ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: AppIconSize.sm + AppSpace.hair, color: i < hud.lives ? look.danger : look.ink.withValues(alpha: 0.35)),
                  ]),
                ),
              ),
              if (compact) Expanded(flex: 4, child: Padding(padding: const EdgeInsetsDirectional.only(start: AppSpace.sm), child: question(17, 2))),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const SizedBox(width: AppSpace.xs),
                      if (hud.mode != CatchMode.one && !hud.finale)
                        _Chip(icon: Icons.shopping_basket_rounded, text: gt('hub_catch_got', {'a': appNumber(hud.got), 'b': appNumber(hud.want)}), fill: look.ink.withValues(alpha: 0.08), ink: look.ink),
                      if (hud.combo >= 2) ...[
                        const SizedBox(width: AppSpace.xxs),
                        AppBump(
                          trigger: hud.combo,
                          child: _Chip(
                              icon: Icons.local_fire_department_rounded,
                              text: '×${appNumber(catchMultiplier(hud.combo))}',
                              fill: hud.hot ? look.gold : look.gold.withValues(alpha: 0.28),
                              ink: look.ink),
                        ),
                      ],
                      const SizedBox(width: AppSpace.xs),
                    ]),
                  ),
                ),
              ),
              Semantics(
                label: '${translate('hub_catch_points')} ${appNumber(hud.points)}',
                child: ExcludeSemantics(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.bolt_rounded, size: AppIconSize.sm + AppSpace.hair, color: gold),
                    Text(appNumber(hud.points),
                        style: appText(15, w: FontWeight.w800, c: look.ink).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                  ]),
                ),
              ),
            ]),
            if (!compact) ...[
              const SizedBox(height: AppSpace.xxs),
              if (small.isNotEmpty)
                Text(small, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(13, w: FontWeight.w600, c: quiet, h: 1.4)),
              question(big.length <= 22 ? 24 : (big.length <= 60 ? 19 : 17), 3),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, required this.fill, required this.ink});
  final IconData icon;
  final String text;
  final Color fill, ink;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: AppIconSize.xs, color: ink),
          const SizedBox(width: AppSpace.xxs),
          Text(text, style: appText(13, w: FontWeight.w800, c: ink)),
        ]),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  The lesson of a miss (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class CatchBasketLesson extends StatelessWidget {
  const CatchBasketLesson({super.key, required this.message, required this.mode, required this.look});
  final CatchMessage message;
  final CatchMode mode;
  final CatchLook look;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final wrong = m.said == CatchSaid.wrong;
    final belongs = wrong && mode == CatchMode.sort;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: AppWidth.form.max * 0.5, maxWidth: AppWidth.form.max * 0.7),
        child: AppPopIn(
          child: Semantics(
            liveRegion: true,
            container: true,
            child: DecoratedBox(
              decoration: _paper(look),
              child: Padding(
                padding: AppSpace.card,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(wrong ? Icons.close_rounded : Icons.south_rounded, size: AppIconSize.md, color: look.danger),
                    const SizedBox(width: AppSpace.xs),
                    Flexible(
                      child: Text(wrong ? gt('hub_catch_wrong_title', {'w': m.word}) : translate('hub_catch_missed_title'),
                          maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: appText(15, w: FontWeight.w700, c: look.danger)),
                    ),
                  ]),
                  const SizedBox(height: AppSpace.xs),
                  Text(translate(belongs ? 'hub_catch_belongs' : 'hub_catch_answer'), style: appText(13, w: FontWeight.w600, c: look.ink.withValues(alpha: 0.72))),
                  Text(m.answer,
                      textAlign: TextAlign.center,
                      textDirection: textIsRtl(m.answer) ? TextDirection.rtl : TextDirection.ltr,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: appText(22, w: FontWeight.w800, c: look.success, h: 1.4)),
                  if (m.explain.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(m.explain,
                        textAlign: TextAlign.center,
                        textDirection: textIsRtl(m.explain) ? TextDirection.rtl : TextDirection.ltr,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: appText(14, w: FontWeight.w500, c: look.ink, h: 1.5)),
                  ],
                  const SizedBox(height: AppSpace.sm),
                  Text(translate('hub_catch_go_on'), style: appText(12.5, w: FontWeight.w700, c: look.ink.withValues(alpha: 0.72))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The end card (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class CatchBasketOutro extends StatelessWidget {
  const CatchBasketOutro({super.key, required this.hud, required this.look});
  final CatchHud hud;
  final CatchLook look;

  @override
  Widget build(BuildContext context) {
    final won = hud.outcome == CatchOutcome.won;
    final gold = Color.lerp(look.gold, look.ink, 0.35)!;
    Widget stat(IconData icon, String value, String label) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: AppIconSize.lg, color: gold),
            const SizedBox(height: AppSpace.xxs),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: appText(22, w: FontWeight.w800, c: look.ink))),
            Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(12.5, w: FontWeight.w600, c: look.ink.withValues(alpha: 0.72))),
          ]),
        );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.form.max * 0.65),
          child: AppPopIn(
            child: Semantics(
              liveRegion: true,
              container: true,
              child: DecoratedBox(
                decoration: _paper(look),
                child: Padding(
                  padding: AppSpace.block,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: AppDashSize.disc,
                      height: AppDashSize.disc,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: won ? look.gold : look.ink.withValues(alpha: 0.1)),
                      child: Icon(won ? Icons.shopping_basket_rounded : Icons.heart_broken_rounded, size: AppIconSize.xl, color: won ? look.ink : look.danger),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(translate(won ? 'hub_catch_won' : 'hub_catch_lost'), textAlign: TextAlign.center, style: appText(24, w: FontWeight.w800, c: look.ink, h: 1.3)),
                    const SizedBox(height: AppSpace.md),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      stat(Icons.bolt_rounded, appNumber(hud.points), translate('hub_catch_points')),
                      stat(Icons.gps_fixed_rounded, appDigits('${hud.accuracy}%'), translate('hub_catch_accuracy')),
                      stat(Icons.local_fire_department_rounded, appNumber(hud.bestCombo), translate('hub_catch_best')),
                    ]),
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

/// Reports its child's height after every layout that changed it.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onHeight, required super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasured(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured renderObject) => renderObject.onHeight = onHeight;
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onHeight);
  ValueChanged<double> onHeight;
  double _last = -1;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h == _last) return;
    _last = h;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(h);
    });
  }
}
