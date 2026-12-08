// lib/features/games/templates/jump_runner/jump_runner_view.dart — the page of Jump Runner (hubs E2). A deferred
// library: only jump_runner.dart imports it.
//
//   JumpRunnerView     the round: GameSessionShell (pause, timer, back guard) > the design's sky (GameSceneBackdrop: sea,
//                      night, garden or sand; the game draws the moving hills) > GameControls (finger, mouse, keys) >
//                      FlameHost > JumpRunnerGame, with the question card on top
//   JumpRunnerCard     plain values: hearts, points, what is asked (the design's white card)
//   JumpRunnerLesson   plain values: the miss that teaches (what it was, the right answer, why)
//   JumpRunnerOutro    plain values: how the round ended (points, coins, accuracy, best combo)
//
// Controls: a tap, a click, Space, Enter, ↑ or W jumps (again in the air: higher; held: higher); a swipe down, ↓ or S
// ducks. A press goes on from a lesson. With a screen reader on, the signs wait for a choice: one action per answer
// ("Choose …"), and the owl takes the road by itself.
//
// Sounds reuse the games' set: an answer is `correct` / `combo` / `wrong` (the shell plays those from the session), a
// jump `tap`, a coin `snap`, the signs coming `flip`, a shield and the golden owl `combo`. Vibration goes through
// GameFeedback, so the device's switches hold.
//
// Strings: docs/hubs/strings/new_e2.json (hub_run_*), folded into assets/translation.json by the registration task.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/games/bases/lane_runner.dart' show textIsRtl;
import 'package:flutter_education_app/features/games/bases/runner_art.dart' show RunnerGarage;
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/shell/game_shell.dart';

import 'jump_runner_art.dart';
import 'jump_runner_game.dart';
import 'jump_runner_round.dart';

/// Under this height (a phone on its side) the card is one line.
const double _kShortScene = 480;

/// The game's colours on [theme]: its palette, the kit's accents for the signs (the design's balloon colours; they say
/// nothing about right or wrong) and the colours of the games' owl (learner/games_owl.dart). A [calm] round keeps its
/// warnings out of red.
RunLook runLookOf(BuildContext context, AgeTheme theme, {bool calm = false, String hat = ''}) {
  final c = context.colors, kit = c.kit;
  final sky = kit.accent(AppAccent.sky);
  return RunLook.from(
    theme,
    signs: [for (final a in const [AppAccent.pink, AppAccent.grape, AppAccent.sun, AppAccent.mint, AppAccent.sky]) kit.accent(a).color],
    leaf: kit.accent(AppAccent.lime).color,
    body: kit.accent(AppAccent.grape).color,
    belly: sky.tint,
    dark: kit.deep,
    cap: kit.ink,
    beak: kit.warmTone.color,
    scarf: sky.color,
    shoe: kit.accent(AppAccent.pink).color,
    success: c.success,
    danger: calm ? theme.palette.gold : c.danger,
    hat: hat,
  );
}

class JumpRunnerView extends StatefulWidget {
  const JumpRunnerView({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;

  /// Which control hint is shown: null = the finger's where a finger plays ([gameTouchLikely]).
  final bool? touch;

  @override
  State<JumpRunnerView> createState() => JumpRunnerViewState();
}

class JumpRunnerViewState extends State<JumpRunnerView> {
  late final GameInput _input = GameInput(calm: s.calm);
  JumpRunnerGame? _game;
  late AgeTheme _theme;
  double _cardH = 0;

  GameSession get s => widget.session;

  /// The game and its input (tests drive them).
  JumpRunnerGame get game => _game!;
  GameInput get input => _input;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _game?.assist = MediaQuery.accessibleNavigationOf(context);
    if (_game != null) return;
    final c = context.colors;
    final forced = GameAge.values.where((a) => a.name == s.settings.theme).firstOrNull;
    _theme = forced == null ? AgeThemeScope.of(context) : AgeTheme.build(forced, night: c.isDark, primary: c.primary);
    // what the wardrobe already knows; a round never waits for it
    final garage = RunnerGarage.instance;
    final look = runLookOf(context, _theme, calm: s.calm, hat: garage.off || s.calm ? '' : garage.equipped.value['hat'] ?? '');
    // the game keeps and draws the hearts: the session mirrors them (loseLife) and the shell draws no second row
    s.ownLives = true;
    s.onLeave = () => _game?.leave();
    List<RunStep> plan(List<GameItem> items, int from) =>
        planRunSteps(items, lang: AppConfig.lang, yes: translate('hub_run_true'), no: translate('hub_run_false'));
    _game = JumpRunnerGame(
      input: _input,
      session: s,
      look: look,
      rtl: Directionality.of(context) == TextDirection.rtl,
      quiet: s.calm,
      lives: s.settings.lives,
      textScale: MediaQuery.textScalerOf(context).scale(1),
      dpr: MediaQuery.devicePixelRatioOf(context),
      steps: plan(s.items, 0),
      plan: plan,
      labels: RunLabels(
        go: translate('hub_run_go'),
        faster: translate('hub_run_faster'),
        oops: translate('hub_run_oops'),
        shield: translate('hub_run_shield'),
        finale: translate('hub_run_finale'),
        combo: (n) => gt('hub_run_combo', {'n': appNumber(n)}),
        number: appNumber,
      ),
    )
      ..assist = MediaQuery.accessibleNavigationOf(context)
      ..onCue = _cue;
  }

  @override
  void dispose() {
    _game?.onCue = null;
    _input.dispose();
    super.dispose();
  }

  void _cue(RunCue cue) {
    final f = GameFeedback.instance;
    void play(GameSound x) => f.play(x, silent: widget.silent);
    void buzz(GameHaptic h) {
      if (!widget.silent) f.vibrate(h, calm: s.calm);
    }

    switch (cue) {
      case RunCue.gate:
      case RunCue.again:
        play(GameSound.flip);
      case RunCue.jump:
      case RunCue.flap:
        play(GameSound.tap);
        buzz(GameHaptic.select);
      case RunCue.coin:
        play(GameSound.snap);
      case RunCue.right:
        // the answer's own sound is the shell's
        buzz(GameHaptic.light);
      case RunCue.wrong:
        buzz(GameHaptic.heavy);
      case RunCue.missed:
        if (!s.calm) play(GameSound.wrong);
        buzz(GameHaptic.heavy);
      case RunCue.stumble:
        play(GameSound.tap);
        buzz(GameHaptic.medium);
      case RunCue.shield:
      case RunCue.hot:
      case RunCue.faster:
        play(GameSound.combo);
        buzz(GameHaptic.medium);
      case RunCue.step:
      case RunCue.land:
      case RunCue.duck:
      case RunCue.won:
      case RunCue.lost:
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
        kinds: const {MechanicKind.choose, MechanicKind.classify, MechanicKind.sequence},
        silent: widget.silent,
        onScene: _theme.onSky,
        overlay: true,
        // the game draws its own hearts, bursts and feedback
        showLives: false,
        fx: false,
        child: LayoutBuilder(builder: (context, box) {
          final pad = MediaQuery.paddingOf(context);
          final short = box.maxHeight < _kShortScene;
          final cardTop = pad.top + (short ? GameSessionShell.barHeight - AppSpace.ml : GameSessionShell.barHeight);
          // the road, with room under it for the thumb and the hint
          final ground = pad.bottom + (short ? AppSpace.xl : math.min(box.maxHeight * 0.17, AppTouch.primary * 2.6));
          game.setInsets(top: cardTop + _cardH, bottom: ground, left: pad.left, right: pad.right);
          return Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: GameSceneBackdrop(theme: _theme, waves: false, child: const SizedBox.expand()))),
            Positioned.fill(
              child: GameControls(
                input: _input,
                session: s,
                joystick: false,
                fire: false,
                touch: touch,
                child: ValueListenableBuilder<RunHud>(
                  valueListenable: game.hud,
                  builder: (context, hud, scene) => Semantics(
                    customSemanticsActions: hud.options.isEmpty
                        ? null
                        : {
                            for (final o in hud.options)
                              CustomSemanticsAction(label: gt('hub_run_action', {'w': o.text})): () => game.chase(o.value),
                          },
                    child: scene,
                  ),
                  child: FlameHost(game: game, session: s, semanticLabel: translate('hub_run_label'), onReduceMotion: game.setReduced),
                ),
              ),
            ),
            Positioned(
              top: cardTop,
              left: AppSpace.sm,
              right: AppSpace.sm,
              // a tap on the card jumps too
              child: IgnorePointer(
                child: Center(
                  child: _Measured(
                    onHeight: _cardSized,
                    child: ValueListenableBuilder<RunHud>(
                      valueListenable: game.hud,
                      builder: (context, hud, _) => AnimatedOpacity(
                        opacity: hud.outcome == null ? 1 : 0,
                        duration: AppMotion.of(context).fast,
                        child: JumpRunnerCard(hud: hud, look: game.look, compact: short),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<RunHud>(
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
  Widget _words(BuildContext context, RunHud hud, double top, {required bool touch, required double bottom}) {
    if (hud.outcome != null) return JumpRunnerOutro(hud: hud, look: game.look);
    final m = hud.message;
    if (m != null && m.holds) {
      return Padding(
        padding: EdgeInsets.only(top: game.lessonY, bottom: AppSpace.xs),
        // a screen with little room under the sign shows it smaller, never cut
        child: Align(
          alignment: Alignment.topCenter,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: (MediaQuery.sizeOf(context).width).clamp(0.0, AppWidth.form.max * 0.7),
              child: Center(child: JumpRunnerLesson(key: ValueKey(m), message: m, look: game.look)),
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
              ok: m.said == RunSaid.right || m.said == RunSaid.perfect,
              text: switch (m.said) {
                RunSaid.right => gt('hub_run_right', {'n': appNumber(m.points)}),
                RunSaid.perfect => gt('hub_run_perfect', {'n': appNumber(m.points)}),
                RunSaid.fix => m.asked.isEmpty ? gt('hub_run_next_word', {'w': m.answer}) : gt('hub_run_is', {'w': m.asked, 'g': m.answer}),
                _ => translate('hub_run_again'),
              },
            ),
          ),
        ),
      Positioned(
        left: AppSpace.md,
        right: AppSpace.md,
        bottom: bottom + AppSpace.xs,
        child: AnimatedOpacity(
          opacity: hud.step <= 2 ? 1 : 0,
          duration: AppMotion.of(context).slow,
          child: Text(
            translate(touch ? 'hub_run_touch' : 'hub_run_keys'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: appText(13, w: FontWeight.w700, c: _onRoad),
          ),
        ),
      ),
    ]);
  }

  /// The ink on the road.
  Color get _onRoad => game.look.soilDark.computeLuminance() > 0.3 ? _theme.palette.ink : _theme.palette.paper;
}

/// The design's white card on the sky.
BoxDecoration _paper(RunLook look) => BoxDecoration(
      color: look.paper,
      borderRadius: BorderRadius.circular(AppRadius.cardWide),
      boxShadow: [BoxShadow(color: look.ink.withValues(alpha: 0.28), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.sm))],
    );

// ─────────────────────────────────────────────────────────────────────────────
//  The question card (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class JumpRunnerCard extends StatelessWidget {
  const JumpRunnerCard({super.key, required this.hud, required this.look, this.compact = false});
  final RunHud hud;
  final RunLook look;

  /// One line: the hearts, what is asked, the points (a phone on its side).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final quiet = look.ink.withValues(alpha: 0.72);
    final big = hud.finale ? translate('hub_run_finale') : (hud.mode == RunMode.sort ? hud.focus : hud.prompt);
    final small = hud.finale
        ? translate('hub_run_finale_hint')
        : switch (hud.mode) {
            RunMode.pick => translate('hub_run_pick'),
            RunMode.sort => hud.prompt.isEmpty ? translate('hub_run_sort') : hud.prompt,
            RunMode.word => hud.prompt.isEmpty ? translate('hub_run_word') : hud.prompt,
          };
    final gold = Color.lerp(look.gold, look.ink, 0.35)!;
    Widget question(double size, int lines) => hud.mode == RunMode.word && !hud.finale
        ? JumpRunnerSentence(hud: hud, look: look, size: size, around: compact ? 2 : 4)
        : Directionality(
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
                label: gt('hub_run_lives', {'n': appNumber(hud.lives)}),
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
                      if (hud.gates > 1 && hud.gate > 0 && !hud.finale)
                        _Chip(icon: Icons.flag_rounded, text: gt('hub_run_gate', {'a': appNumber(hud.gate), 'b': appNumber(hud.gates)}), fill: look.ink.withValues(alpha: 0.08), ink: look.ink),
                      if (hud.combo >= 2) ...[
                        const SizedBox(width: AppSpace.xxs),
                        AppBump(
                          trigger: hud.combo,
                          child: _Chip(
                              icon: Icons.local_fire_department_rounded,
                              text: '×${appNumber(runMultiplier(hud.combo))}',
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
                label: '${translate('hub_run_points')} ${appNumber(hud.points)}',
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

/// The sentence that is being collected: the words that are in, the place that is asked for, the empty ones. A long one
/// shows the part around the place ([around] words on each side), so the card keeps its height.
class JumpRunnerSentence extends StatelessWidget {
  const JumpRunnerSentence({super.key, required this.hud, required this.look, this.size = 20, this.around = 4});
  final RunHud hud;
  final RunLook look;
  final double size;
  final int around;

  @override
  Widget build(BuildContext context) {
    final words = hud.words, n = words.length;
    final span = math.min(n, around * 2 + 1);
    final from = (hud.place - around).clamp(0, n - span), to = from + span;
    final quiet = look.ink.withValues(alpha: 0.45);
    final type = appText(math.min(size, 20), w: FontWeight.w800, c: look.ink, h: 1.35);
    Widget dots() => Text('…', style: type.copyWith(color: quiet));
    return Directionality(
      textDirection: n > 0 && textIsRtl(words.join()) ? TextDirection.rtl : TextDirection.ltr,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.xs,
        runSpacing: AppSpace.hair,
        children: [
          if (from > 0) dots(),
          for (var i = from; i < to; i++)
            if (!hud.blanks.contains(i))
              Text(words[i], style: i == hud.place ? type.copyWith(color: look.success) : type)
            else
              // every empty place is as wide: its length says nothing
              Container(
                width: AppSpace.xxl,
                height: math.min(size, 20) * 1.35,
                decoration: BoxDecoration(
                  color: i == hud.place ? look.gold.withValues(alpha: 0.45) : look.ink.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: i == hud.place ? Border.all(color: Color.lerp(look.gold, look.ink, 0.2)!, width: AppBorder.strong) : null,
                ),
              ),
          if (to < n) dots(),
        ],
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

class JumpRunnerLesson extends StatelessWidget {
  const JumpRunnerLesson({super.key, required this.message, required this.look});
  final RunMessage message;
  final RunLook look;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final wrong = m.said == RunSaid.wrong;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: AppWidth.form.max * 0.5, maxWidth: AppWidth.form.max * 0.7),
        // the stumble is seen first, then its lesson; a screen reader hears it at once
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: appMotionOff(context) ? 1 : 0, end: 1),
          duration: AppMotion.of(context).slow * 2.6,
          curve: const Interval(0.6, 1, curve: Curves.easeOutCubic),
          builder: (_, t, child) => Opacity(opacity: t, alwaysIncludeSemantics: true, child: Transform.scale(scale: 0.94 + 0.06 * t, child: child)),
          child: Semantics(
            liveRegion: true,
            container: true,
            child: DecoratedBox(
              decoration: _paper(look),
              child: Padding(
                padding: AppSpace.card,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(wrong ? Icons.close_rounded : Icons.directions_run_rounded, size: AppIconSize.md, color: look.danger),
                    const SizedBox(width: AppSpace.xs),
                    Flexible(
                      child: Text(wrong ? gt('hub_run_wrong_title', {'w': m.word}) : translate('hub_run_missed_title'),
                          maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: appText(15, w: FontWeight.w700, c: look.danger)),
                    ),
                  ]),
                  const SizedBox(height: AppSpace.xs),
                  Text(m.asked.isEmpty ? translate('hub_run_answer') : m.asked, style: appText(13, w: FontWeight.w600, c: look.ink.withValues(alpha: 0.72))),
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
                  Text(translate('hub_run_go_on'), style: appText(12.5, w: FontWeight.w700, c: look.ink.withValues(alpha: 0.72))),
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

class JumpRunnerOutro extends StatelessWidget {
  const JumpRunnerOutro({super.key, required this.hud, required this.look});
  final RunHud hud;
  final RunLook look;

  @override
  Widget build(BuildContext context) {
    final won = hud.outcome == RunOutcome.won;
    final gold = Color.lerp(look.gold, look.ink, 0.35)!;
    Widget stat(IconData icon, String value, String label) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: AppIconSize.lg, color: gold),
            const SizedBox(height: AppSpace.xxs),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: appText(20, w: FontWeight.w800, c: look.ink))),
            Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(12.5, w: FontWeight.w600, c: look.ink.withValues(alpha: 0.72))),
          ]),
        );
    return Align(
      // over the road, so the owl is seen too
      alignment: const Alignment(0, -0.35),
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
                      child: Icon(won ? Icons.flag_rounded : Icons.heart_broken_rounded, size: AppIconSize.xl, color: won ? look.ink : look.danger),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(translate(won ? 'hub_run_won' : 'hub_run_lost'), textAlign: TextAlign.center, style: appText(24, w: FontWeight.w800, c: look.ink, h: 1.3)),
                    const SizedBox(height: AppSpace.md),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      stat(Icons.bolt_rounded, appNumber(hud.points), translate('hub_run_points')),
                      stat(Icons.stars_rounded, appNumber(hud.coins), translate('hub_run_coins')),
                      stat(Icons.gps_fixed_rounded, appDigits('${hud.accuracy}%'), translate('hub_run_accuracy')),
                      stat(Icons.local_fire_department_rounded, appNumber(hud.bestCombo), translate('hub_run_best')),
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
