// lib/features/games/templates/rocket_shooter/rocket_shooter_view.dart — the page of Rocket Shooter (v5 G3). A
// deferred library: only rocket_shooter.dart imports it.
//
//   RocketShooterView    the round: GameSessionShell (pause, timer, back guard) > GameControls (keys, mouse, a
//                        dragged finger, the fire button at the end side) > FlameHost > RocketShooterGame, with the
//                        question panel on top and the end card over the scene
//   RocketShooterPanel   plain values: hearts, the wave, the points, the question, the round's progress
//   RocketShooterOutro   plain values: how the round ended (points, accuracy, best combo)
//
// Controls: arrows or A / D, a moved mouse, a dragged finger = steer; Space, Enter, a click or the fire button =
// shoot (held = keeps shooting). The fire button swaps sides with the reading direction (GameControls).
//
// Sounds reuse the games' set (no new audio): a shot is `tap`, a hit `correct` / `combo` and a wrong hit `wrong`
// (the shell plays those from the session), a weak point of a boss `correct`, a beaten boss `champion`, a capsule
// that got away `wrong`. Vibration goes through GameFeedback, so the device's switches hold.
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
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/shell/game_shell.dart';

import 'rocket_shooter_art.dart';
import 'rocket_shooter_game.dart';
import 'rocket_shooter_round.dart';

/// A short (landscape phone) screen keeps the question panel clear of the bar's two corner buttons.
const double _sideClear = GameSessionShell.barHeight * 2;

/// Under this height (a phone on its side) the rocket keeps the whole height and gives the fire button its corner.
const double _kShortScene = 480;

class RocketShooterView extends StatefulWidget {
  const RocketShooterView({super.key, required this.session, this.silent = false, this.touch});
  final GameSession session;
  final bool silent;

  /// The on-screen fire button: null = where a finger plays ([gameTouchLikely]).
  final bool? touch;

  @override
  State<RocketShooterView> createState() => RocketShooterViewState();
}

class RocketShooterViewState extends State<RocketShooterView> {
  late final GameInput _input = GameInput(calm: s.calm);
  RocketShooterGame? _game;
  ShooterLook? _look;
  double _panelH = 0;

  GameSession get s => widget.session;

  /// The game and its input (tests drive them).
  RocketShooterGame get game => _game!;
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
    final palette = AgeTheme.build(age, night: true, primary: c.primary).palette;
    // a calm round keeps its warnings out of red
    final look = _look = ShooterLook.from(palette, danger: s.calm ? palette.gold : c.danger, success: c.success);
    final wave = translate('v5_game_shooter_wave');
    // the game keeps and draws the hearts: the session mirrors them (loseLife) and the shell draws no second row
    s.ownLives = true;
    _game = RocketShooterGame(
      input: _input,
      session: s,
      look: look,
      quiet: s.calm,
      lives: s.settings.lives,
      textScale: MediaQuery.textScalerOf(context).scale(1),
      waves: planShooterWaves(s.items,
          lang: AppConfig.lang,
          yes: translate('v5_game_shooter_true'),
          no: translate('v5_game_shooter_false'),
          bossEvery: s.settings.bossEvery),
      labels: ShooterLabels(
        wave: (n) => '$wave ${appDigits('$n')}',
        boss: translate('v5_game_shooter_boss'),
        combo: translate('v5_game_shooter_combo'),
      ),
    )..onCue = _cue;
  }

  @override
  void dispose() {
    _game?.onCue = null;
    _input.dispose();
    super.dispose();
  }

  void _cue(ShooterCue cue) {
    final f = GameFeedback.instance;
    final silent = widget.silent;
    final multi = _game?.wave?.multi ?? false;
    switch (cue) {
      case ShooterCue.shot:
        f.play(GameSound.tap, silent: silent);
      case ShooterCue.bossWave:
        f.play(GameSound.flip, silent: silent);
      case ShooterCue.bossHit:
        f.play(GameSound.correct, silent: silent);
      case ShooterCue.bossDown:
        f.play(GameSound.champion, silent: silent);
        if (!silent) f.vibrate(GameHaptic.medium, calm: s.calm);
      case ShooterCue.miss:
        // a wrong capsule is an answer: the shell plays it. A wrong weak point is not one yet.
        if (multi && !s.calm) f.play(GameSound.wrong, silent: silent);
        if (!silent) f.vibrate(GameHaptic.heavy, calm: s.calm);
      case ShooterCue.escape:
        if (!s.calm) f.play(GameSound.wrong, silent: silent);
        if (!silent) f.vibrate(GameHaptic.heavy, calm: s.calm);
      case ShooterCue.hit:
      case ShooterCue.wave:
      case ShooterCue.won:
      case ShooterCue.lost:
        break;
    }
  }

  void _panelSized(double h) {
    if (mounted && (h - _panelH).abs() > 0.5) setState(() => _panelH = h);
  }

  @override
  Widget build(BuildContext context) {
    final look = _look!, game = _game!;
    final touch = widget.touch ?? gameTouchLikely();
    return GameSessionShell(
      session: s,
      kinds: const {MechanicKind.choose, MechanicKind.selectAll},
      silent: widget.silent,
      // the scene is always deep space: light text and icons on it
      onScene: look.text,
      overlay: true,
      // the scene draws its own hearts, bursts and shake
      showLives: false,
      fx: false,
      child: LayoutBuilder(builder: (context, box) {
        final pad = MediaQuery.paddingOf(context);
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final short = box.maxHeight < _kShortScene;
        const fireZone = GameControlSize.fire + AppSpace.md * 2;
        var bottom = pad.bottom + (touch ? AppSpace.xs : AppSpace.xl);
        var left = pad.left, right = pad.right;
        if (touch && short) {
          // the fire button's corner is out of the field, so the rocket never hides under it
          if (rtl) {
            left += fireZone;
          } else {
            right += fireZone;
          }
        } else if (touch) {
          bottom = pad.bottom + GameControlSize.fire + AppSpace.md + AppSpace.xs;
        }
        // a phone on its side: the panel sits in the bar's own band, between the timer and the pause button
        final panelTop = short ? AppSpace.xs : GameSessionShell.barHeight;
        game.setInsets(
          top: pad.top + panelTop + _panelH + AppSpace.xs,
          bottom: bottom,
          left: left,
          right: right,
          rtl: rtl,
        );
        return Stack(children: [
          Positioned.fill(
            child: GameControls(
              input: _input,
              session: s,
              joystick: false,
              touch: touch,
              onScene: look.text,
              fireColor: look.trim,
              child: FlameHost(
                game: game,
                session: s,
                semanticLabel: translate('v5_game_shooter_label'),
                onReduceMotion: game.setReduced,
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              bottom: false,
              minimum: EdgeInsets.only(top: panelTop, left: short ? _sideClear : 0, right: short ? _sideClear : 0),
              // the mouse steers through the panel too
              child: IgnorePointer(
                child: _Measured(
                  onHeight: _panelSized,
                  child: ValueListenableBuilder<ShooterHud>(
                    valueListenable: game.hud,
                    builder: (context, hud, _) => RocketShooterPanel(hud: hud, look: look, multi: hud.boss && (game.wave?.multi ?? false)),
                  ),
                ),
              ),
            ),
          ),
          if (!(touch && short))
            PositionedDirectional(
              start: AppSpace.md,
              end: touch ? fireZone : AppSpace.md,
              bottom: pad.bottom + AppSpace.xs,
              child: IgnorePointer(
                child: ValueListenableBuilder<ShooterHud>(
                  valueListenable: game.hud,
                  builder: (context, hud, _) => AnimatedOpacity(
                    opacity: hud.wave <= 1 && hud.outcome == null ? 1 : 0,
                    duration: AppMotion.of(context).slow,
                    child: Text(
                      translate(touch ? 'v5_game_shooter_touch' : 'v5_game_shooter_keys'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: appText(12, w: FontWeight.w600, c: look.text.withValues(alpha: 0.78)),
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<ShooterHud>(
                valueListenable: game.hud,
                builder: (context, hud, _) => hud.outcome == null ? const SizedBox.shrink() : RocketShooterOutro(hud: hud, look: look),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

/// The glass of the panels on the scene.
BoxDecoration _glass(ShooterLook look, {Color? edge}) => BoxDecoration(
      color: Color.lerp(look.deep, look.glass, 0.14)!.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: (edge ?? look.glass).withValues(alpha: 0.55), width: 1.5),
    );

// ─────────────────────────────────────────────────────────────────────────────
//  The question panel (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class RocketShooterPanel extends StatelessWidget {
  const RocketShooterPanel({super.key, required this.hud, required this.look, this.multi = false});
  final ShooterHud hud;
  final ShooterLook look;

  /// A select_all boss: the panel says that several answers are right.
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final rtl = textIsRtl(hud.prompt);
    final quiet = look.text.withValues(alpha: 0.8);
    final wave = '${translate('v5_game_shooter_wave')} ${appDigits('${hud.wave.clamp(1, hud.waves < 1 ? 1 : hud.waves)}/${hud.waves}')}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: AppWidth.form.max),
        child: DecoratedBox(
          decoration: _glass(look, edge: hud.boss ? look.gold : null),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.xs),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Semantics(
                  label: '${translate('v5_game_shooter_lives')} ${hud.lives}',
                  child: ExcludeSemantics(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      for (var i = 0; i < hud.maxLives; i++)
                        Icon(i < hud.lives ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            size: AppIconSize.md, color: i < hud.lives ? look.danger : look.text.withValues(alpha: 0.4)),
                    ]),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (hud.boss) ...[
                          Icon(Icons.warning_amber_rounded, size: AppIconSize.sm, color: look.gold),
                          const SizedBox(width: AppSpace.xxs),
                          Text(translate('v5_game_shooter_boss'), style: appText(12, w: FontWeight.w900, c: look.gold)),
                          const SizedBox(width: AppSpace.xs),
                        ],
                        Text(wave, style: appText(12, w: FontWeight.w700, c: quiet)),
                      ]),
                    ),
                  ),
                ),
                Semantics(
                  label: '${translate('v5_game_shooter_points')} ${hud.points}',
                  child: ExcludeSemantics(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.bolt_rounded, size: AppIconSize.md, color: look.gold),
                      Text(appDigits('${hud.points}'),
                          textDirection: TextDirection.ltr,
                          style: appText(15, w: FontWeight.w900, c: look.text).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: AppSpace.xxs),
              Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: Text(hud.prompt,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: appText(18, w: FontWeight.w800, c: look.text, h: 1.45)),
              ),
              if (multi)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Text(translate('v5_game_shooter_boss_hint'),
                      textAlign: TextAlign.center, style: appText(12, w: FontWeight.w600, c: look.gold)),
                ),
              const SizedBox(height: AppSpace.xs),
              // the round so far: one mark a wave
              ExcludeSemantics(
                child: Row(children: [
                  for (var i = 0; i < hud.waves.clamp(1, 24); i++)
                    Expanded(
                      child: Container(
                        height: AppSpace.xxs,
                        margin: const EdgeInsets.symmetric(horizontal: AppBorder.hairline),
                        decoration: BoxDecoration(
                          color: i < hud.wave - 1 ? look.gold : (i == hud.wave - 1 ? look.text : look.text.withValues(alpha: 0.2)),
                          borderRadius: BorderRadius.circular(AppRadius.chip),
                        ),
                      ),
                    ),
                ]),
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

class RocketShooterOutro extends StatelessWidget {
  const RocketShooterOutro({super.key, required this.hud, required this.look});
  final ShooterHud hud;
  final ShooterLook look;

  @override
  Widget build(BuildContext context) {
    final won = hud.outcome == ShooterOutcome.won;
    final tone = won ? look.gold : look.danger;
    Widget stat(IconData icon, String value, String label) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: AppIconSize.md, color: tone),
            const SizedBox(height: AppSpace.xxs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, textDirection: TextDirection.ltr, style: appText(20, w: FontWeight.w900, c: look.text)),
            ),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: appText(11.5, w: FontWeight.w600, c: look.text.withValues(alpha: 0.78))),
          ]),
        );
    final card = Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: _glass(look, edge: tone),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(won ? Icons.emoji_events_rounded : Icons.heart_broken_rounded, size: AppIconSize.hero, color: tone),
            const SizedBox(height: AppSpace.xs),
            Text(translate(won ? 'v5_game_shooter_won' : 'v5_game_shooter_lost'),
                textAlign: TextAlign.center, style: appText(22, w: FontWeight.w900, c: look.text, h: 1.3)),
            const SizedBox(height: AppSpace.sm),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stat(Icons.bolt_rounded, appDigits('${hud.points}'), translate('v5_game_shooter_points')),
              stat(Icons.gps_fixed_rounded, appDigits('${hud.accuracy}%'), translate('v5_game_shooter_accuracy')),
              stat(Icons.local_fire_department_rounded, appDigits('×${hud.bestCombo}'), translate('v5_game_shooter_best_combo')),
            ]),
          ]),
        ),
      ),
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.form.max * 0.6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: AppMotion.of(context).slow,
            curve: AppMotion.curve,
            builder: (context, v, child) => Opacity(
              opacity: v,
              child: Transform.scale(scale: AppMotion.of(context).off ? 1 : 0.92 + 0.08 * v, child: child),
            ),
            child: card,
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
