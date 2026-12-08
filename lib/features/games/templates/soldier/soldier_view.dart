// lib/features/games/templates/soldier/soldier_view.dart — the page of Soldier (v5 G4). A deferred library: only
// soldier.dart imports it.
//
//   SoldierView     the round: GameSessionShell (pause, timer, back guard) > GameControls (keys, mouse, the stick at
//                   the start side and the fire button at the end side) > FlameHost > SoldierGame, with the question
//                   panel on top and the end card over the yard
//   SoldierPanel    plain values: hearts, the round and the level, the points and the combo, the question
//   SoldierOutro    plain values: how the round ended (points, accuracy, best combo)
//
// Controls: arrows or WASD or the stick = walk; the mouse = aim (without one the blaster points where the cadet
// walks; a tap on the yard turns it there and shoots); Space, Enter, a click or the fire button = shoot, held =
// keeps shooting. On a phone the stick and the button stand beside the yard (a phone on its side) or under it, never
// on it; they swap sides with the reading direction (GameControls).
//
// Sounds reuse the games' set (no new audio): a shot is `tap`; a right board `correct` / `combo` and a wrong one
// `wrong` come from the shell (it follows the session); a right drone of a boss `correct`, a beaten boss `champion`,
// a round that ran out `wrong`, a new level `snap`. Vibration goes through GameFeedback, so the device's switches hold.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appText;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/bases/lane_runner.dart' show textIsRtl;
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/shell/game_shell.dart';

import 'soldier_art.dart';
import 'soldier_game.dart';
import 'soldier_round.dart';

/// Under this height (a phone on its side) the panel moves into the bar's own band.
const double _kShortScene = 480;

class SoldierView extends StatefulWidget {
  const SoldierView({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;

  /// The on-screen stick and fire button: null = where a finger plays ([gameTouchLikely]).
  final bool? touch;

  @override
  State<SoldierView> createState() => SoldierViewState();
}

class SoldierViewState extends State<SoldierView> {
  late final GameInput _input = GameInput(calm: s.calm);
  SoldierGame? _game;
  SoldierLook? _look;
  GamePalette? _palette;
  double _panelH = 0;

  GameSession get s => widget.session;

  /// The game and its input (tests drive them).
  SoldierGame get game => _game!;
  GameInput get input => _input;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) return;
    final scope = AgeThemeScope.of(context);
    var age = scope.age;
    final forced = s.settings.theme;
    if (forced != 'auto') age = GameAge.values.firstWhere((a) => a.name == forced, orElse: () => scope.age);
    final c = context.colors;
    final theme = AgeTheme.build(age, calm: s.calm, night: scope.night, primary: c.primary);
    final palette = _palette = theme.palette;
    // a calm round keeps its warnings out of red
    final look = _look = SoldierLook.from(palette,
        primary: c.primary, danger: s.calm ? palette.gold : c.danger, success: c.success, outline: theme.outline.clamp(0.55, 1.0));
    final round = translate('v5_game_soldier_round'), level = translate('v5_game_soldier_level');
    // the game keeps and draws the hearts: the session mirrors them (loseLife) and the shell draws no second row
    s.ownLives = true;
    s.onLeave = () => _game?.leave();
    List<SoldierRound> plan(List<GameItem> items, int from) => planSoldierRounds(items,
        lang: AppConfig.lang,
        yes: translate('v5_game_soldier_true'),
        no: translate('v5_game_soldier_false'),
        bossEvery: s.settings.bossEvery,
        from: from);
    _game = SoldierGame(
      input: _input,
      session: s,
      look: look,
      quiet: s.calm,
      lives: s.settings.lives,
      speed: s.settings.speed,
      seed: s.seed,
      textScale: MediaQuery.textScalerOf(context).scale(1),
      rounds: plan(s.items, 0),
      plan: plan,
      labels: SoldierLabels(
        round: (n) => '$round ${appDigits('$n')}',
        level: (n) => '$level ${appDigits('$n')}',
        boss: translate('v5_game_soldier_boss'),
        timeUp: translate('v5_game_soldier_time_up'),
      ),
    )..onCue = _cue;
  }

  @override
  void dispose() {
    _game?.close();
    _input.dispose();
    super.dispose();
  }

  void _cue(SoldierCue cue) {
    final f = GameFeedback.instance;
    final silent = widget.silent;
    switch (cue) {
      case SoldierCue.shot:
        f.play(GameSound.tap, silent: silent);
      case SoldierCue.bossIn:
        f.play(GameSound.flip, silent: silent);
      case SoldierCue.bossHit:
        f.play(GameSound.correct, silent: silent);
        if (!silent) f.vibrate(GameHaptic.light, calm: s.calm);
      case SoldierCue.bossDown:
        f.play(GameSound.champion, silent: silent);
        if (!silent) f.vibrate(GameHaptic.medium, calm: s.calm);
      case SoldierCue.levelUp:
        f.play(GameSound.snap, silent: silent);
      case SoldierCue.miss:
        // a wrong board is an answer: the shell plays it. A wrong drone of a select_all boss is not one yet.
        if ((_game?.round?.multi ?? false) && !s.calm) f.play(GameSound.wrong, silent: silent);
        if (!silent) f.vibrate(GameHaptic.heavy, calm: s.calm);
      case SoldierCue.timeout:
        if (!s.calm) f.play(GameSound.wrong, silent: silent);
        if (!silent) f.vibrate(GameHaptic.heavy, calm: s.calm);
      case SoldierCue.hit:
        if (!silent) f.vibrate(GameHaptic.light, calm: s.calm);
      case SoldierCue.won:
      case SoldierCue.lost:
        break;
    }
  }

  void _panelSized(double h) {
    // the panel only ever takes more room: a longer question must not move the yard under the cadet twice
    if (mounted && h > _panelH + 0.5) setState(() => _panelH = h);
  }

  @override
  Widget build(BuildContext context) {
    final look = _look!, game = _game!, palette = _palette!;
    final touch = widget.touch ?? gameTouchLikely();
    return GameSessionShell(
      session: s,
      kinds: const {MechanicKind.choose, MechanicKind.selectAll},
      silent: widget.silent,
      // the bar floats on the grass round the yard
      onScene: look.paper,
      overlay: true,
      // the yard draws its own hearts, bursts and shake
      showLives: false,
      fx: false,
      child: LayoutBuilder(builder: (context, box) {
        final pad = MediaQuery.paddingOf(context);
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final short = box.maxHeight < _kShortScene;
        final beside = short || box.maxWidth > box.maxHeight * 1.25;
        const stickZone = GameControlSize.stick + AppSpace.md * 2;
        const fireZone = GameControlSize.fire + AppSpace.md * 2;
        var bottom = pad.bottom + AppSpace.xs, left = pad.left, right = pad.right;
        if (touch && beside) {
          // a wide screen: the stick and the button stand beside the yard
          left += rtl ? fireZone : stickZone;
          right += rtl ? stickZone : fireZone;
        } else if (touch) {
          bottom = pad.bottom + stickZone;
        } else {
          // the line of the keys
          bottom += AppSpace.lg;
        }
        // a phone on its side: the panel sits in the bar's own band, between the hearts and the pause button
        final panelTop = short ? AppSpace.xs : GameSessionShell.barHeight;
        final sideGap = short ? GameSessionShell.barHeight * 2 : 0.0;
        game.setInsets(top: pad.top + panelTop + _panelH + AppSpace.xxs, bottom: bottom, left: left, right: right);
        return Stack(children: [
          Positioned.fill(
            child: GameControls(
              input: _input,
              session: s,
              touch: touch,
              // a tap on the yard shoots there, with the fire button on screen too
              pointerFires: true,
              onScene: look.paper,
              fireIcon: Icons.water_drop_rounded,
              fireLabel: translate('v5_game_soldier_fire'),
              fireColor: palette.accent,
              child: FlameHost(
                game: game,
                session: s,
                semanticLabel: translate('v5_game_soldier_label'),
                onReduceMotion: game.setReduced,
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              bottom: false,
              minimum: EdgeInsets.only(top: panelTop, left: sideGap, right: sideGap),
              // the mouse aims through the panel too
              child: IgnorePointer(
                child: _Measured(
                  onHeight: _panelSized,
                  child: ValueListenableBuilder<SoldierHud>(
                    valueListenable: game.hud,
                    builder: (context, hud, _) => SoldierPanel(hud: hud, look: look, compact: short),
                  ),
                ),
              ),
            ),
          ),
          if (!touch)
            PositionedDirectional(
              start: AppSpace.md,
              end: AppSpace.md,
              bottom: pad.bottom + AppSpace.xxs,
              child: IgnorePointer(
                child: ValueListenableBuilder<SoldierHud>(
                  valueListenable: game.hud,
                  builder: (context, hud, _) => AnimatedOpacity(
                    opacity: hud.round <= 1 && hud.outcome == null ? 1 : 0,
                    duration: AppMotion.of(context).slow,
                    child: Text(
                      translate('v5_game_soldier_keys'),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(12, w: FontWeight.w700, c: look.paper.withValues(alpha: 0.92)),
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<SoldierHud>(
                valueListenable: game.hud,
                builder: (context, hud, _) => hud.outcome == null ? const SizedBox.shrink() : SoldierOutro(hud: hud, look: look),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

/// The paper of the cards on the yard.
BoxDecoration _paper(SoldierLook look, {Color? edge, double width = 2}) => BoxDecoration(
      color: look.paper.withValues(alpha: 0.97),
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: edge ?? Color.lerp(look.paper, look.wood, 0.55)!, width: width),
      boxShadow: [BoxShadow(color: look.ink.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 5))],
    );

// ─────────────────────────────────────────────────────────────────────────────
//  The question panel (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class SoldierPanel extends StatelessWidget {
  const SoldierPanel({super.key, required this.hud, required this.look, this.compact = false});
  final SoldierHud hud;
  final SoldierLook look;

  /// A phone on its side: one line of question, smaller.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final rtl = textIsRtl(hud.prompt);
    final ink = look.ink, quiet = look.ink.withValues(alpha: 0.72);
    final round = hud.round.clamp(1, hud.rounds < 1 ? 1 : hud.rounds);
    final where = '${translate('v5_game_soldier_round')} ${appDigits('$round/${hud.rounds}')}'
        '  ·  ${translate('v5_game_soldier_level')} ${appDigits('${hud.level}')}';
    final font = compact ? 15.0 : 18.0;
    final promptStyle = appText(font, w: FontWeight.w800, c: ink, h: 1.4);
    final lineH = MediaQuery.textScalerOf(context).scale(font) * 1.4;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: AppWidth.form.max),
        child: DecoratedBox(
          decoration: _paper(look, edge: hud.boss ? look.gold : null, width: hud.boss ? 3 : 2),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.xs),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // each end takes a third of the row at most (nine hearts, a long score): it shrinks, the row never overflows
              LayoutBuilder(builder: (context, box) => Row(children: [
                if (hud.maxLives > 0)
                  _End(max: box.maxWidth * 0.34, child: Semantics(
                    label: '${translate('v5_game_soldier_lives')} ${hud.lives}',
                    child: ExcludeSemantics(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (var i = 0; i < hud.maxLives; i++)
                          Icon(i < hud.lives ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              size: hud.maxLives > 5 ? AppIconSize.sm : AppIconSize.md, color: i < hud.lives ? look.danger : ink.withValues(alpha: 0.3)),
                      ]),
                    ),
                  )),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (hud.boss) ...[
                          DecoratedBox(
                            decoration: BoxDecoration(color: look.gold, borderRadius: BorderRadius.circular(AppRadius.chip)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppBorder.hairline),
                              child: Text(translate('v5_game_soldier_boss'), style: appText(11.5, w: FontWeight.w900, c: ink)),
                            ),
                          ),
                          const SizedBox(width: AppSpace.xs),
                        ],
                        Text(where, style: appText(12, w: FontWeight.w700, c: quiet)),
                      ]),
                    ),
                  ),
                ),
                _End(max: box.maxWidth * 0.36, child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (hud.combo >= 2) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(color: look.paints[0], borderRadius: BorderRadius.circular(AppRadius.chip)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppBorder.hairline),
                      child: Text(appDigits('×${soldierMultiplier(hud.combo)}'),
                          textDirection: TextDirection.ltr, style: appText(12, w: FontWeight.w900, c: look.paper)),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                ],
                Semantics(
                  label: '${translate('v5_game_soldier_points')} ${hud.points}',
                  child: ExcludeSemantics(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.star_rounded, size: AppIconSize.md, color: look.gold),
                      Text(appDigits('${hud.points}'),
                          textDirection: TextDirection.ltr,
                          style: appText(15, w: FontWeight.w900, c: ink).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                    ]),
                  ),
                ),
                ])),
              ])),
              const SizedBox(height: AppSpace.xxs),
              // room for two lines from the start, so a longer question does not move the yard
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact ? lineH : lineH * 2),
                child: Center(
                  child: Semantics(
                    liveRegion: true,
                    child: Directionality(
                      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                      child: Text(hud.prompt,
                          textAlign: TextAlign.center, maxLines: compact ? 2 : 3, overflow: TextOverflow.ellipsis, style: promptStyle),
                    ),
                  ),
                ),
              ),
              if (hud.multi)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Text(translate('v5_game_soldier_boss_hint'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: appText(12, w: FontWeight.w700, c: Color.lerp(look.gold, ink, 0.45))),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The end card (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class SoldierOutro extends StatelessWidget {
  const SoldierOutro({super.key, required this.hud, required this.look});
  final SoldierHud hud;
  final SoldierLook look;

  @override
  Widget build(BuildContext context) {
    final won = hud.outcome == SoldierOutcome.won;
    final tone = won ? look.gold : Color.lerp(look.uniform, look.ink, 0.1)!;
    Widget stat(IconData icon, String value, String label) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: AppIconSize.md, color: tone),
            const SizedBox(height: AppSpace.xxs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, textDirection: TextDirection.ltr, style: appText(20, w: FontWeight.w900, c: look.ink)),
            ),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: appText(11.5, w: FontWeight.w600, c: look.ink.withValues(alpha: 0.72))),
          ]),
        );
    final card = Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: _paper(look, edge: tone, width: 3),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(won ? Icons.emoji_events_rounded : Icons.flag_rounded, size: AppIconSize.hero, color: tone),
            const SizedBox(height: AppSpace.xs),
            Text(translate(won ? 'v5_game_soldier_won' : 'v5_game_soldier_lost'),
                textAlign: TextAlign.center, style: appText(21, w: FontWeight.w900, c: look.ink, h: 1.3)),
            const SizedBox(height: AppSpace.sm),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stat(Icons.star_rounded, appDigits('${hud.points}'), translate('v5_game_soldier_points')),
              stat(Icons.gps_fixed_rounded, appDigits('${hud.accuracy}%'), translate('v5_game_soldier_accuracy')),
              stat(Icons.local_fire_department_rounded, appDigits('×${hud.bestCombo}'), translate('v5_game_soldier_best_combo')),
            ]),
          ]),
        ),
      ),
    );
    final motion = AppMotion.of(context);
    // above the middle: the cadet cheers under it
    return Align(
      alignment: const Alignment(0, -0.3),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.form.max * 0.6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: motion.slow,
            curve: AppMotion.curve,
            builder: (context, v, child) => Opacity(
              opacity: v,
              child: Transform.scale(scale: motion.off ? 1 : 0.92 + 0.08 * v, child: child),
            ),
            child: card,
          ),
        ),
      ),
    );
  }
}

/// One end of the panel's top row: at most [max] wide, scaled down past that.
class _End extends StatelessWidget {
  const _End({required this.max, required this.child});
  final double max;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ConstrainedBox(constraints: BoxConstraints(maxWidth: max), child: FittedBox(fit: BoxFit.scaleDown, child: child));
}

/// Tells [onHeight] how tall its child was laid out (after the frame).
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onHeight, super.child});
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
