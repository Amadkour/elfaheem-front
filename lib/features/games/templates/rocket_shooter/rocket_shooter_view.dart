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
//
// Hubs U1: the round starts on the gun the learner keeps (`session.upgrades`, from the
// draw). The panel shows the gun (three marks), the run towards the next one, a held shield
// and the seconds of slow time left; the end card names the gun the round reached. The twin and the triple gun, the
// bubbles and a new gun have their own sounds (rocket_shooter_sfx.dart).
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

import 'rocket_shooter_art.dart';
import 'rocket_shooter_game.dart';
import 'rocket_shooter_round.dart';
import 'rocket_shooter_sfx.dart';

/// A short (landscape phone) screen keeps the question panel clear of the bar's two corner buttons.
const double _sideClear = GameSessionShell.barHeight * 2;

/// Under this height (a phone on its side) the rocket keeps the whole height and gives the fire button its corner.
const double _kShortScene = 480;

class RocketShooterView extends StatefulWidget {
  const RocketShooterView({super.key, required this.session, this.silent = false, this.touch, this.gun, this.sounds});
  final GameSession session;
  final bool silent;

  /// The gun the round starts on: null = the one the learner keeps (`session.upgrades`).
  final int? gun;

  /// The shooter's own sounds (a test passes its own).
  final ShooterSounds? sounds;

  /// The on-screen fire button: null = where a finger plays ([gameTouchLikely]).
  final bool? touch;

  @override
  State<RocketShooterView> createState() => RocketShooterViewState();
}

class RocketShooterViewState extends State<RocketShooterView> {
  late final GameInput _input = GameInput(calm: s.calm);
  RocketShooterGame? _game;
  ShooterLook? _look;
  late final ShooterSounds _sfx = widget.sounds ?? ShooterSounds();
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
    s.onLeave = () => _game?.leave();
    List<ShooterWave> plan(List<GameItem> items, int from) => planShooterWaves(items,
        lang: AppConfig.lang,
        yes: translate('v5_game_shooter_true'),
        no: translate('v5_game_shooter_false'),
        bossEvery: s.settings.bossEvery,
        from: from);
    _game = RocketShooterGame(
      input: _input,
      session: s,
      look: look,
      quiet: s.calm,
      lives: s.settings.lives,
      gun: widget.gun ?? shooterGun(s.upgrades[kShooterGunKey]),
      textScale: MediaQuery.textScalerOf(context).scale(1),
      waves: plan(s.items, 0),
      plan: plan,
      labels: ShooterLabels(
        wave: (n) => '$wave ${appDigits('$n')}',
        boss: translate('v5_game_shooter_boss'),
        combo: translate('v5_game_shooter_combo'),
        gun: (n) => translate(n >= 3 ? 'hub_shooter_gun_3' : 'hub_shooter_gun_2'),
        shield: translate('hub_shooter_shield'),
        slow: translate('hub_shooter_slow'),
        saved: translate('hub_shooter_saved'),
      ),
    )..onCue = _cue;
  }

  @override
  void dispose() {
    _game?.onCue = null;
    if (widget.sounds == null) _sfx.dispose();
    _input.dispose();
    super.dispose();
  }

  void _cue(ShooterCue cue) {
    final f = GameFeedback.instance;
    final silent = widget.silent;
    final multi = _game?.wave?.multi ?? false;
    switch (cue) {
      case ShooterCue.shot:
        // gun 1 keeps the games' tap; the bigger guns have their own voice
        if ((_game?.gun ?? 1) >= 2) {
          _sfx.play(ShooterSfx.shot, silent: silent);
        } else {
          f.play(GameSound.tap, silent: silent);
        }
      case ShooterCue.gunUp:
        _sfx.play(ShooterSfx.gunUp, silent: silent);
        if (!silent) f.vibrate(GameHaptic.medium, calm: s.calm);
      case ShooterCue.power:
        _sfx.play(ShooterSfx.power, silent: silent);
      case ShooterCue.shield:
        _sfx.play(ShooterSfx.shield, silent: silent);
        if (!silent) f.vibrate(GameHaptic.select, calm: s.calm);
      case ShooterCue.slow:
        _sfx.play(ShooterSfx.slow, silent: silent);
        if (!silent) f.vibrate(GameHaptic.select, calm: s.calm);
      case ShooterCue.saved:
        _sfx.play(ShooterSfx.saved, silent: silent);
        if (!silent) f.vibrate(GameHaptic.light, calm: s.calm);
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

/// A text of the app with its `{name}` places filled.
String _fill(String key, Map<String, Object> vars) {
  var out = translate(key);
  vars.forEach((k, v) => out = out.replaceAll('{$k}', appDigits('$v')));
  return out;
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
              Row(children: [
                // the gun: three marks, and the run of right answers towards the next one
                Semantics(
                  key: const ValueKey('shooter.gun'),
                  label: [
                    _fill('hub_shooter_guns_sem', {'a': hud.gun, 'b': kShooterGunMax}),
                    if (hud.nextRun != null) _fill('hub_shooter_run_sem', {'a': hud.run.clamp(0, hud.nextRun!), 'b': hud.nextRun!}),
                  ].join(' · '),
                  child: ExcludeSemantics(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.rocket_launch_rounded, size: AppIconSize.xs, color: look.gold),
                      const SizedBox(width: AppSpace.xxs),
                      for (var i = 1; i <= kShooterGunMax; i++)
                        Container(
                          width: AppSpace.xs,
                          height: AppSpace.xs,
                          margin: const EdgeInsetsDirectional.only(end: AppSpace.hair),
                          decoration: BoxDecoration(
                            color: i <= hud.gun ? look.gold : look.text.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(AppSpace.hair),
                          ),
                        ),
                      if (hud.nextRun != null) ...[
                        const SizedBox(width: AppSpace.hair),
                        Text(appDigits('${hud.run.clamp(0, hud.nextRun!)}/${hud.nextRun}'),
                            textDirection: TextDirection.ltr,
                            style: appText(11, w: FontWeight.w700, c: quiet).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                      ],
                    ]),
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                // the round so far: one mark a wave
                Expanded(
                  child: ExcludeSemantics(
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
                ),
                if (hud.shield) ...[
                  const SizedBox(width: AppSpace.xs),
                  Semantics(
                    key: const ValueKey('shooter.shield'),
                    label: translate('hub_shooter_shield_on'),
                    child: Icon(Icons.shield_rounded, size: AppIconSize.sm, color: look.tints[0]),
                  ),
                ],
                if (hud.slowS > 0) ...[
                  const SizedBox(width: AppSpace.xs),
                  Semantics(
                    key: const ValueKey('shooter.slow'),
                    label: _fill('hub_shooter_slow_on', {'n': hud.slowS}),
                    child: ExcludeSemantics(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.hourglass_bottom_rounded, size: AppIconSize.sm, color: look.tints[1]),
                        Text(appDigits('${hud.slowS}'),
                            textDirection: TextDirection.ltr,
                            style: appText(11, w: FontWeight.w800, c: look.text).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                      ]),
                    ),
                  ),
                ],
              ]),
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
            if (hud.gun >= 2) ...[
              const SizedBox(height: AppSpace.sm),
              // the gun the round reached (what is kept is the server's word, on the result page)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.rocket_launch_rounded, size: AppIconSize.sm, color: look.gold),
                const SizedBox(width: AppSpace.xxs),
                Flexible(
                  child: Text(translate(hud.gun >= 3 ? 'hub_shooter_gun_name_3' : 'hub_shooter_gun_name_2'),
                      key: const ValueKey('shooter.outro.gun'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: appText(13, w: FontWeight.w800, c: look.gold)),
                ),
              ]),
            ],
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
