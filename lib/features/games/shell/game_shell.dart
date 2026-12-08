// lib/features/games/shell/game_shell.dart — the frame every game is played in (Learning Hub v2 §3, D-1580..D-1582):
//
//   GameShell            a calm header on the game's theme tint (steps bar, "3 of 8", the score so far with the
//                        stars it is worth, the sound toggle), the engine under it, and a short right / wrong
//                        response: the feedback chip pops (AppBump) and a right answer throws a light burst of
//                        particles drawn by ONE CustomPainter. Under Reduce motion nothing moves; the chip still
//                        says it.
//   GameShellController  what the engine reports (`report(done:, score:, correct:)`); the header listens to it, the
//                        engine is never rebuilt by it. Games v3: the run of right answers (`streak`, the ×3 combo
//                        chip and a bigger burst, no points), the ranked round's trace (`record(i, a)`, CONTRACT §3:
//                        content indices, ms since the engine first showed) and the round's sounds (`sound(s)`)
//   GameShellScope       hands the controller to the engine: `GameShellScope.maybeOf(context)` (no dependency). An
//                        engine outside a shell (a test, the nahw exercises) draws its own progress header
//   GameFeedback         the sound + vibration and the per-device mute: game_sounds.dart (Games v3 §11, D-1741),
//                        exported from here
//   GameTheme            `sand | sea | night | garden` as block tones of the live theme (never a fixed colour):
//                        sand = peach, sea = sage, night = the forest hero (cream ink), garden = emerald
//   GameFinishView       the end: stars filling in one by one, the score, the points earned, new badges, the save
//                        state, Play again / Back (keys `learn.result.*`, as the learn kit's result); Games v3: a
//                        second burst and the "Rank 4 today" line of a ranked round
//
// v5 G1 (review findings 3, 5, 10; G0-6):
//   - GameSessionShell pauses through the kit sheet of game_pause.dart (Resume / Start again / End the round, the
//     Sound and Vibration switches). Only Resume lifts the pause: ending the round never resumes it first. Esc or P
//     opens it, and so does the app leaving the front (the person comes back to "Paused", not to a running game);
//   - both shells guard the back button while a round is in play: "Leave the round?" (PopScope);
//   - a classic game is sacred by its category (quran, tajweed, hadith) OR by its content: a `sacred: true` flag or
//     a Quran / Hadith source anywhere in its config ([gameConfigSacred]).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans, translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/core/game_audio.dart' show GameAudio;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_fx.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart' show gameTypingNow;
import 'package:flutter_education_app/features/games/core/game_items.dart' show GameItem;
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/shell/game_motion.dart';
import 'package:flutter_education_app/features/games/shell/game_pause.dart';
import 'package:flutter_education_app/features/games/shell/game_scene.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/hubs/question_report.dart';

export 'package:flutter_education_app/features/games/shell/game_pause.dart';
export 'package:flutter_education_app/features/games/shell/game_result.dart';
export 'package:flutter_education_app/features/games/shell/game_scene.dart';
export 'package:flutter_education_app/features/games/shell/game_sounds.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Theme
// ─────────────────────────────────────────────────────────────────────────────

/// The game themes the server stores (`theme`).
const List<String> kGameThemes = ['sand', 'sea', 'night', 'garden'];

String gameThemeName(String key) => switch (key) {
      'sea' => t('البحر', 'Sea'),
      'night' => t('الليل', 'Night'),
      'garden' => t('الحديقة', 'Garden'),
      _ => t('الرمال', 'Sand'),
    };

/// The block tone a theme is drawn in (an unknown or empty theme is sand).
AppBlockTone gameThemeTone(String? key) => switch (key) {
      'sea' => AppBlockTone.sky,
      'night' => AppBlockTone.forest,
      'garden' => AppBlockTone.emerald,
      _ => AppBlockTone.peach,
    };

AppBlockColors gameThemeColors(BuildContext context, String? key) => AppBlockColors.of(context, gameThemeTone(key));

// ─────────────────────────────────────────────────────────────────────────────
//  Sound / vibration
// ─────────────────────────────────────────────────────────────────────────────

// GameFeedback: game_sounds.dart (exported above).

// ─────────────────────────────────────────────────────────────────────────────
//  Controller + scope
// ─────────────────────────────────────────────────────────────────────────────

/// True when a classic game's [config] holds sacred text: a `sacred: true` flag, or a Quran / Hadith source
/// (`source_kind`), on the config itself or on any of its questions / items.
bool gameConfigSacred(Object? config, [int depth = 0]) {
  if (config is Map) {
    if (config['sacred'] == true) return true;
    final kind = config['source_kind'] ?? config['sourceKind'];
    if (kind == 'quran' || kind == 'hadith') return true;
    return depth < 3 && config.values.any((v) => gameConfigSacred(v, depth + 1));
  }
  if (config is List) return depth < 3 && config.any((v) => gameConfigSacred(v, depth + 1));
  return false;
}

/// The categories whose games are always sacred.
const Set<String> kSacredGameCategories = {'quran', 'tajweed', 'hadith'};

/// One round's running state as the header draws it.
class GameShellController extends ChangeNotifier {
  GameShellController({this.total = 0, this.category = '', this.silent = false, this.sacredContent = false});

  /// Steps in the round (questions, pairs, items, words).
  int total;
  int done = 0, score = 0;

  /// Right answers in a row (a wrong one resets it). From [kGameComboFrom] the header shows the combo chip.
  int streak = 0;

  /// The game's category: those of [kSacredGameCategories] are [sacred].
  final String category;

  /// The game's own content is sacred whatever its category ([gameConfigSacred]).
  final bool sacredContent;

  /// No sound (the editor's preview).
  final bool silent;

  /// A quran / tajweed game: nothing is drawn over the text, no tile shakes, no `wrong` sound (§1, §11).
  bool get sacred => sacredContent || kSacredGameCategories.contains(category);

  /// The ranked round's trace (CONTRACT §3): `{i, a, ms}` in the order things happened, content indices only.
  final List<Map<String, Object>> trace = [];
  final Stopwatch _clock = Stopwatch()..start();

  /// Milliseconds since the engine first showed.
  int get elapsedMs => _clock.elapsedMilliseconds;

  /// One trace entry; [hint] marks a word_puzzle check after a hint (`h: true`); [ms] pins the time (order's Check).
  void record(int i, Object a, {bool hint = false, int? ms}) =>
      trace.add({'i': i, 'a': a, 'ms': ms ?? elapsedMs, if (hint) 'h': true});

  /// A sound of the round that is not an answer (a pick, a drop, a flip).
  void sound(GameSound s) => GameFeedback.instance.play(s, sacred: sacred, silent: silent);

  /// Bumps on every right / wrong answer; [lastCorrect] says which.
  final ValueNotifier<int> feedback = ValueNotifier<int>(0);
  bool? lastCorrect;

  /// The engine's report: steps done, the score so far, and whether this answer was right (null = no answer, e.g. an
  /// item placed but not checked yet).
  void report({int? done, int? score, bool? correct}) {
    if (done != null) this.done = done.clamp(0, math.max(total, done));
    if (score != null) this.score = score;
    if (correct != null) {
      lastCorrect = correct;
      streak = correct ? streak + 1 : 0;
      GameFeedback.instance.answer(correct, streak: streak, sacred: sacred, silent: silent);
      feedback.value++;
    }
    notifyListeners();
  }

  void reset({int? total}) {
    if (total != null) this.total = total;
    done = score = streak = 0;
    lastCorrect = null;
    trace.clear();
    _clock
      ..reset()
      ..start();
    notifyListeners();
  }

  @override
  void dispose() {
    feedback.dispose();
    super.dispose();
  }
}

class GameShellScope extends InheritedWidget {
  const GameShellScope({super.key, required this.controller, required super.child});

  final GameShellController controller;

  /// The shell around [context], or null (no dependency: a report never rebuilds the engine).
  static GameShellController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<GameShellScope>()?.controller;

  @override
  bool updateShouldNotify(GameShellScope old) => old.controller != controller;
}

// ─────────────────────────────────────────────────────────────────────────────
//  The shell
// ─────────────────────────────────────────────────────────────────────────────

class GameShell extends StatefulWidget {
  const GameShell({super.key, required this.controller, required this.child, this.theme, this.showMute = true});

  final GameShellController controller;

  /// `sand | sea | night | garden`.
  final String? theme;
  final Widget child;

  /// The sound toggle (off in the editor's preview).
  final bool showMute;

  @override
  State<GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<GameShell> {
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    GameFeedback.instance.load();
    GameFeedback.instance.attach();
  }

  /// A round in play (something answered, not everything): the back button asks first. Never in the editor's preview.
  bool get _inPlay {
    final c = widget.controller;
    return !c.silent && c.done > 0 && (c.total <= 0 || c.done < c.total);
  }

  Future<void> _askLeave() async {
    if (_asking) return;
    _asking = true;
    final leave = await confirmLeaveRound(context);
    _asking = false;
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    GameFeedback.instance.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GameShellScope(
      controller: widget.controller,
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, child) => PopScope(
          canPop: !_inPlay,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _askLeave();
          },
          child: child!,
        ),
      // the web's sounds wait for a first touch (the autoplay rule)
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => GameFeedback.instance.userGesture(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(clipBehavior: Clip.none, children: [
          RepaintBoundary(
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => GameShellHeader(
                theme: widget.theme,
                done: widget.controller.done,
                total: widget.controller.total,
                score: widget.controller.score,
                feedbackSeq: widget.controller.feedback.value,
                lastCorrect: widget.controller.lastCorrect,
                streak: widget.controller.streak,
                showMute: widget.showMute,
              ),
            ),
          ),
          Positioned.fill(child: IgnorePointer(child: GameBurst(controller: widget.controller))),
        ]),
        const SizedBox(height: AppSpace.md),
        widget.child,
      ]),
      ),
      ),
    );
  }
}

/// The header with plain values (the layout harness pumps it directly).
class GameShellHeader extends StatelessWidget {
  const GameShellHeader({
    super.key,
    this.theme,
    required this.done,
    required this.total,
    required this.score,
    this.feedbackSeq = 0,
    this.lastCorrect,
    this.streak = 0,
    this.showMute = true,
  });

  final String? theme;
  final int done, total, score, feedbackSeq, streak;
  final bool? lastCorrect;
  final bool showMute;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scene = gameSceneTheme(theme, dark: c.isDark);
    final value = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final right = lastCorrect;
    // v11 S9: the design's HUD on the game's painted sky: dark-glass pills, a gold progress bar, the answer toast
    return ClipRRect(
      borderRadius: AppRadius.cardAll,
      child: GameSceneBackdrop(
        theme: scene,
        waves: false,
        child: Padding(
          key: const ValueKey('games.shell.header'),
          padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              GameHudPill(
                theme: scene,
                child: Text(
                  total <= 0 ? gt('s9_round') : appDigits(gt('s9_x_of_y', {'a': done, 'b': total})),
                  style: const TextStyle(fontFeatures: [FontFeature.liningFigures(), FontFeature.tabularFigures()]),
                ),
              ),
              AppBump(
                trigger: score,
                child: GameHudPill(
                  key: const ValueKey('games.shell.score'),
                  theme: scene,
                  semantics: gt('s9_score', {'n': appNumber(score)}),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star_rounded, size: AppIconSize.sm),
                    const SizedBox(width: AppSpace.xxs + AppSpace.hair),
                    Text(appNumber(score)),
                  ]),
                ),
              ),
              if (right != null)
                AppBump(
                  key: const ValueKey('games.shell.feedback'),
                  trigger: feedbackSeq,
                  child: GameToast(compact: true, ok: right, text: right ? gt('s9_right') : gt('s9_not_quite')),
                ),
              GameComboChip(streak: streak),
              if (showMute) _MuteButton(theme: scene),
            ]),
            const SizedBox(height: AppSpace.sm),
            Semantics(
              label: gt('s9_progress', {'a': appNumber(done), 'b': appNumber(total)}),
              excludeSemantics: true,
              child: GameHudProgress(theme: scene, value: value),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MuteButton extends StatelessWidget {
  const _MuteButton({required this.theme});

  final AgeTheme theme;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: GameFeedback.instance.muted,
      builder: (context, muted, _) => GameHudPill(
        key: const ValueKey('games.shell.mute'),
        theme: theme,
        icon: true,
        semantics: muted ? gt('s9_sound_on') : gt('s9_sound_off'),
        onTap: () => GameFeedback.instance.setMuted(!muted),
        child: Icon(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The burst
// ─────────────────────────────────────────────────────────────────────────────

/// A light burst of particles over the header after a right answer: one-shot (560 ms), one CustomPainter, nothing
/// under Reduce motion.
class GameBurst extends StatefulWidget {
  const GameBurst({super.key, required this.controller});

  final GameShellController controller;

  @override
  State<GameBurst> createState() => _GameBurstState();
}

class _GameBurstState extends State<GameBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    widget.controller.feedback.addListener(_onFeedback);
  }

  @override
  void didUpdateWidget(GameBurst old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.feedback.removeListener(_onFeedback);
      widget.controller.feedback.addListener(_onFeedback);
    }
  }

  void _onFeedback() {
    if (!mounted || widget.controller.lastCorrect != true || appMotionOff(context)) return;
    _c
      ..duration = AppMotion.of(context).slow * 2 // the burst: two slow beats
      ..forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.feedback.removeListener(_onFeedback);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final colors = [c.success, appToneColor(context, AppTone.gold), c.primary];
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => _c.isAnimating
            ? CustomPaint(
                painter: GameBurstPainter(
                  t: _c.value,
                  colors: colors,
                  seed: widget.controller.feedback.value,
                  // a combo throws the bigger burst (§1: 16 -> 24 particles)
                  count: widget.controller.streak >= kGameComboFrom ? GameBurstPainter.maxCount : GameBurstPainter.baseCount,
                ))
            : const SizedBox.expand(),
      ),
    );
  }
}

/// [t] 0..1: [count] particles (16, a combo 24, never more: §1) fly out from the centre, shrink and fade.
class GameBurstPainter extends CustomPainter {
  GameBurstPainter({required this.t, required this.colors, this.seed = 0, int count = baseCount}) : count = count.clamp(0, maxCount);

  static const int baseCount = 16, maxCount = 24;

  final double t;
  final List<Color> colors;
  final int seed, count;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1 || colors.isEmpty) return;
    final r = math.Random(seed);
    final centre = Offset(size.width / 2, size.height / 2);
    final reach = math.min(size.width, size.height * 3) * 0.45;
    final ease = Curves.easeOutCubic.transform(t);
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final a = (i / count) * math.pi * 2 + r.nextDouble() * 0.4;
      final d = reach * (0.5 + r.nextDouble() * 0.5) * ease;
      paint.color = colors[i % colors.length].withValues(alpha: (1 - t).clamp(0.0, 1.0));
      canvas.drawCircle(centre + Offset(math.cos(a) * d, math.sin(a) * d * 0.6), 2 + 3 * (1 - t), paint);
    }
  }

  @override
  bool shouldRepaint(GameBurstPainter old) => old.t != t || old.seed != seed || old.count != count;
}

/// One burst of [GameBurstPainter.maxCount] particles when it first shows (the finish view's second burst); nothing
/// under Reduce motion or when [play] is false.
class GameBurstOnce extends StatefulWidget {
  const GameBurstOnce({super.key, this.play = true});

  final bool play;

  @override
  State<GameBurstOnce> createState() => _GameBurstOnceState();
}

class _GameBurstOnceState extends State<GameBurstOnce> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final m = GameMotion.of(context);
    if (!widget.play || m.off) return;
    _c
      ..duration = m.celebrate
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final colors = [c.success, appToneColor(context, AppTone.gold), c.primary];
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => _c.isAnimating
            ? CustomPaint(painter: GameBurstPainter(t: _c.value, colors: colors, seed: 7, count: GameBurstPainter.maxCount))
            : const SizedBox.expand(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Finish
// ─────────────────────────────────────────────────────────────────────────────

/// Three stars that fill in one after another (150 ms apart); all at once under Reduce motion.
class GameStarsFill extends StatelessWidget {
  const GameStarsFill({super.key, required this.stars, this.size = 44, this.sizes, this.lift = false, this.color});

  /// The filled stars' colour (null = the theme's gold).
  final Color? color;

  final int stars;
  final double size;

  /// One size per star (the result card's 64 / 84 / 64, the middle one tallest); null = [size] for all.
  final List<double>? sizes;

  /// A soft gold glow under each filled star (the result card).
  final bool lift;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = color ?? appToneColor(context, AppTone.gold);
    final still = appMotionOff(context);
    Widget star(int i) {
      final on = i < stars;
      final size = sizes != null && i < sizes!.length ? sizes![i] : this.size;
      final icon = Icon(Icons.star_rounded,
          size: size,
          color: on ? gold : c.kit.track,
          shadows: on && lift ? [Shadow(color: gold.withValues(alpha: 0.45), blurRadius: 8, offset: const Offset(0, 6))] : null);
      if (!on || still) return icon;
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 320 + 150 * i),
        curve: Curves.easeOutBack,
        builder: (context, v, child) {
          // each star waits its turn: the first 150 ms × i of its own timeline are the delay
          final start = (150 * i) / (320 + 150 * i);
          final k = v <= start ? 0.0 : ((v - start) / (1 - start)).clamp(0.0, 1.2);
          return Stack(alignment: Alignment.center, children: [
            Icon(Icons.star_rounded, size: size, color: c.kit.track),
            Transform.scale(scale: k, child: child),
          ]);
        },
        child: icon,
      );
    }

    return Semantics(
      label: t('$stars من 3 نجوم', '$stars of 3 stars'),
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0 && lift) const SizedBox(width: AppSpace.xs),
          star(i),
        ],
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Games v4 (T26): the session shell
// ─────────────────────────────────────────────────────────────────────────────

/// True when a template with these [kinds] can give a hint (a program or a combine round has nothing to point at).
bool gameKindsGiveHints(Set<MechanicKind> kinds) => kinds.any((k) => const {
      MechanicKind.choose,
      MechanicKind.selectAll,
      MechanicKind.sequence,
      MechanicKind.classify,
      MechanicKind.pair,
      MechanicKind.fraction,
    }.contains(k));

/// The frame of a Games v4 round: lives, the timer, pause, quit and a hint button over the template's game, with the
/// effects of [GameFxLayer] (sound through [GameFeedback]). A calm session (sacred content) shows no timer, no red,
/// plays no buzzer and no explosion; a wrong answer is a quiet "try again" and costs nothing. The round ends through
/// `session.finish` (`timer`, `lives`, `quit`, `done`: the end entry is the session's).
class GameSessionShell extends StatefulWidget {
  const GameSessionShell({
    super.key,
    required this.session,
    required this.child,
    this.kinds = const {},
    this.onHint,
    this.silent = false,
    this.onScene,
    this.fxUnder = false,
    this.overlay = false,
    this.guardBack = true,
    this.showLives = true,
    this.fx = true,
    this.fxOrigin,
  });

  /// False: the bar draws no heart row (a template that keeps and draws its own hearts: `session.ownLives`).
  final bool showLives;

  /// False: the shell draws no confetti, ring or shake (the template has its own effects); its sounds still play.
  final bool fx;

  /// Where the shell's effects start, 0..1 of the frame (null = the centre).
  final Offset? fxOrigin;

  /// The back button asks "Leave the round?" while the round is in play. False for an embedded preview.
  final bool guardBack;

  /// The height of the bar: a template whose scene fills the frame ([overlay]) keeps its own header below it.
  static const double barHeight = 84;

  /// The colour of the timer, the icons and the retry line when the bar sits on a painted scene
  /// (`AgeTheme.onSky`); null = on the page background.
  final Color? onScene;

  /// True: the bar floats over [child], which fills the whole frame (a full-bleed scene: LaneRunner, FloatingTokens).
  /// False: the bar takes its own row above [child] (the caller paints one backdrop behind both: StageFrame).
  final bool overlay;

  /// Draw the effects under [child] (a card layout whose cards are opaque), so particles never cover text.
  final bool fxUnder;

  final GameSession session;
  final Widget child;

  /// The template's mechanics ([GameTemplate.kinds]); decides whether the hint button is offered.
  final Set<MechanicKind> kinds;

  /// Called when the player asks for a hint; the template marks the next answer with `hint: true`.
  final VoidCallback? onHint;
  final bool silent;

  @override
  State<GameSessionShell> createState() => _GameSessionShellState();
}

class _GameSessionShellState extends State<GameSessionShell> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GameFxController _fx = GameFxController();
  late final GameFxSession _bind;
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  bool _retry = false;

  /// The answer feedback pill (the design's `.gm-toast`): ok, its text, a key that restarts its pop.
  ({bool ok, String text, int n})? _toast;
  int _toastN = 0;
  int _scoreSeen = 0;
  Timer? _toastTimer;
  int _hintsUsed = 0;
  bool _sheetOpen = false;
  bool _asking = false;
  ModalRoute<dynamic>? _route;

  /// This shell holds [GameAudio] (the round is paused): the music and the recitation wait for it.
  bool _audioHeld = false;

  GameSession get s => widget.session;
  bool get _calm => s.calm || s.sacred;

  @override
  void initState() {
    super.initState();
    // the device's sound and vibration switches (the pause sheet shows them), and the short sounds preloaded
    GameFeedback.instance.load();
    GameFeedback.instance.attach();
    _bind = GameFxSession(s, _fx);
    _fx.addListener(_onFx);
    s.addListener(_onSession);
    _syncAudio();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  /// The round is being played: started and not over.
  bool get _inPlay => s.started && !s.finished;

  /// The app left the front: the person comes back to the pause sheet, never to a game that ran on without them.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted && !s.finished && (_route?.isCurrent ?? true)) _pause();
  }

  /// Esc or P pauses (not while typing, not under another route).
  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || !mounted || s.finished || _sheetOpen || _asking) return false;
    if (e.logicalKey != LogicalKeyboardKey.escape && e.physicalKey != PhysicalKeyboardKey.keyP) return false;
    if (!(_route?.isCurrent ?? true) || gameTypingNow()) return false;
    _pause();
    return true;
  }

  void _onFx() {
    final k = _fx.last?.kind;
    if (k == null) return;
    final sound = GameFeedback.instance;
    final gained = s.score - _scoreSeen;
    _scoreSeen = s.score;
    switch (k) {
      case GameFxKind.correct:
      case GameFxKind.combo:
        _showToast(true, gained);
        sound.answer(true, streak: _bind.streak, sacred: s.sacred, silent: widget.silent);
      case GameFxKind.wrong:
        if (_calm) {
          // sacred: no buzzer, no shake; the gentle retry line only
          setState(() => _retry = true);
          Future<void>.delayed(const Duration(milliseconds: 1600), () {
            if (mounted) setState(() => _retry = false);
          });
        } else {
          _showToast(false, 0);
          sound.answer(false, sacred: false, silent: widget.silent);
        }
      case GameFxKind.finish:
        if (!_calm) sound.play(GameSound.finish, sacred: s.sacred, silent: widget.silent);
      case GameFxKind.levelUp:
        sound.play(GameSound.champion, sacred: s.sacred, silent: widget.silent);
    }
  }

  void _showToast(bool ok, int gained) {
    if (!widget.fx || widget.silent || !mounted) return;
    final text = ok
        ? (gained > 0
            ? appDigits(countText(gained,
                ar1: 'صحيح! +{n} نقطة',
                ar2: 'صحيح! +{n} نقطتان',
                arFew: 'صحيح! +{n} نقاط',
                arMany: 'صحيح! +{n} نقطة',
                en1: 'Right! +{n} point',
                en: 'Right! +{n} points'))
            : gt('s9_right_bang'))
        : gt('s9_try_again_toast');
    _toastTimer?.cancel();
    setState(() => _toast = (ok: ok, text: text, n: ++_toastN));
    _toastTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _onSession() {
    _syncAudio();
    if (mounted) setState(() {});
  }

  /// The music and the recitation follow the round: held while it is paused (the sheet, the back question, the app
  /// in the background), going on when it runs again. A round that ended while held only forgets the hold.
  void _syncAudio() {
    final hold = s.paused && !s.finished;
    if (hold == _audioHeld) return;
    _audioHeld = hold;
    final audio = GameAudio.instance;
    unawaited(hold ? audio.pause() : (s.finished ? audio.endPause() : audio.resume()));
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
    s.removeListener(_onSession);
    _fx.removeListener(_onFx);
    _bind.dispose();
    _fx.dispose();
    _pulse.dispose();
    if (_audioHeld) unawaited(GameAudio.instance.endPause());
    GameFeedback.instance.detach();
    super.dispose();
  }

  String _clock(int sec) => '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';

  /// Opens the pause sheet over a held round. Only Resume (or closing the sheet) lets the round go on: ending it
  /// finishes the paused session as it stands, and Start again hands over to the page.
  Future<void> _pause() async {
    if (_sheetOpen || _asking || s.finished) return;
    _sheetOpen = true;
    final session = s;
    session.pause();
    final total = session.deck.length;
    final shown = _shown;
    final done = {for (final e in session.trace) if (e['i'] is int && (e['i'] as int) >= 0) e['i'] as int}.length;
    final choice = await showGamePauseSheet(context,
        canRestart: session.onRestart != null,
        canHide: shown != null,
        score: session.score, progress: total > 1 ? gt('s9_x_of_y', {'a': done, 'b': total}) : null);
    _sheetOpen = false;
    switch (choice) {
      case GamePauseChoice.quit:
        session.finish('quit');
      case GamePauseChoice.restart:
        final again = session.onRestart;
        if (again != null) {
          again();
        } else {
          session.resume();
        }
      case GamePauseChoice.resume:
        session.resume();
      case GamePauseChoice.hide:
        // the round stays held until the report was answered
        if (shown != null && mounted) await _hideQuestion(shown);
    }
  }

  /// The question on screen when a student may hide it ("hide this question"), else null.
  GameItem? get _shown {
    final i = s.deck.current;
    if (s.onLeave == null || s.finished || i < 0 || s.items[i].id <= 0 || s.deck.isHidden(i)) return null;
    return canHideQuestions(context) ? s.items[i] : null;
  }

  /// Hides [item] for this student. The round is held until the server answered, so the play is never sent before the
  /// report; then the question is left with no answer. One that already has an answer is played to its end.
  Future<void> _hideQuestion(GameItem item) async {
    if (_sheetOpen || _asking) return;
    _sheetOpen = true;
    final session = s;
    QuestionHide? hidden;
    session.pause();
    try {
      hidden = await showHideQuestion(context, QuestionRef.game(item.id));
    } finally {
      _sheetOpen = false;
      session.resume();
    }
    if (hidden == null) return;
    final left = session.hide({item.id, for (final r in hidden.refs) ?int.tryParse(r)});
    if (!left && mounted && !session.finished) showAppNotice('hub_hide_counts'.tr);
  }

  /// The back button during a round: hold it, ask, and leave only on a yes.
  Future<void> _askLeave() async {
    if (_asking || _sheetOpen) return;
    _asking = true;
    final session = s;
    session.pause();
    final leave = await confirmLeaveRound(context);
    _asking = false;
    if (leave && mounted) {
      final out = session.onExit;
      out == null ? Navigator.of(context).pop() : out();
    } else {
      session.resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final low = s.hasTimer && !_calm && s.remainingS <= 10 && !s.finished;
    final lives = s.hasLives && widget.showLives;
    // the low-time pulse is a decorative loop: syncMotionLoop parks it under Reduce motion
    if (low) {
      syncMotionLoop(context, _pulse, reverse: true, rest: 0);
    } else if (_pulse.isAnimating) {
      _pulse.stop();
    }
    final c = context.colors;
    final canHint = s.settings.hints && widget.onHint != null && gameKindsGiveHints(widget.kinds) && !s.finished;
    final scene = AgeThemeScope.of(context);
    final on = widget.onScene;
    final bar = _hud(context, scene, lives: lives, low: low, canHint: canHint);
    final retry = !_retry
        ? null
        : Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Text(t('حاول مرة أخرى', 'Try again'), style: AppType.label(context).copyWith(color: on ?? c.primary, fontWeight: FontWeight.w700)),
            ),
          );
    final game = GameFxLayer(
        controller: _fx, calm: _calm, under: widget.fxUnder, enabled: widget.fx, origin: widget.fxOrigin, child: widget.child);
    return PopScope(
      canPop: !(widget.guardBack && _inPlay),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askLeave();
      },
      child: _frame(bar, retry, game),
    );
  }

  /// The design's HUD (`.gm-hud`): pause, the answered count, the score, hearts, the clock, hint, on dark glass over the
  /// scene. Wide: one row with the progress bar between the pause button and the pills; a phone: the pills, the bar
  /// under them.
  Widget _hud(BuildContext context, AgeTheme scene, {required bool lives, required bool low, required bool canHint}) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= kGamePhoneWidth;
    final total = s.deck.length;
    final answered = {for (final e in s.trace) if (e['i'] is int && (e['i'] as int) >= 0) e['i'] as int}.length;
    final shown = _shown;
    final heart = Color.lerp(c.danger, scene.palette.paper, 0.4)!;
    final pause = GameHudPill(
      key: const ValueKey('games.shell.pause'),
      theme: scene,
      icon: true,
      semantics: translate('v5_game_pause'),
      onTap: s.finished ? null : _pause,
      child: const Icon(Icons.pause_rounded, size: AppIconSize.md - 2),
    );
    final pills = <Widget>[
      if (total > 1)
        GameHudPill(
          key: const ValueKey('games.hud.count'),
          theme: scene,
          child: Text(appDigits(gt('s9_x_of_y', {'a': answered, 'b': total})),
              style: const TextStyle(fontFeatures: [FontFeature.liningFigures(), FontFeature.tabularFigures()])),
        ),
      GameHudPill(
        key: const ValueKey('games.hud.score'),
        theme: scene,
        semantics: gt('s9_score', {'n': appNumber(s.score)}),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, size: AppIconSize.sm),
          const SizedBox(width: AppSpace.xxs + AppSpace.hair),
          Text(appNumber(s.score)),
        ]),
      ),
      if (lives)
        GameHudPill(
          key: const ValueKey('games.hud.lives'),
          theme: scene,
          semantics: gt('s9_lives', {'n': appNumber(s.lives)}),
          tint: heart,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < s.settings.lives; i++)
              Opacity(opacity: i < s.lives ? 1 : 0.35, child: Icon(Icons.favorite_rounded, size: AppIconSize.sm + 1, color: heart)),
          ]),
        ),
      if (s.hasTimer && !_calm)
        AnimatedBuilder(
          animation: _pulse,
          builder: (_, child) => Opacity(opacity: low ? 1 - 0.35 * _pulse.value : 1, child: child),
          child: GameHudPill(
            key: const ValueKey('games.hud.timer'),
            theme: scene,
            tint: low ? heart : null,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.timer_outlined, size: AppIconSize.sm + 1),
              const SizedBox(width: AppSpace.xxs + AppSpace.hair),
              Text(_clock(s.remainingS),
                  textDirection: TextDirection.ltr, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ),
      if (canHint)
        GameHudPill(
          key: const ValueKey('games.hud.hint'),
          theme: scene,
          semantics: gt('s9_hint'),
          onTap: () {
            setState(() => _hintsUsed++);
            widget.onHint!();
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lightbulb_outline_rounded, size: AppIconSize.sm + 1),
            const SizedBox(width: AppSpace.xxs + AppSpace.hair),
            Text(_hintsUsed > 0 ? appDigits(gt('s9_hint_n', {'n': _hintsUsed})) : gt('s9_hint')),
          ]),
        ),
      // on a phone it is in the pause sheet
      if (wide && shown != null)
        GameHudPill(
          key: const ValueKey('games.hud.hide'),
          theme: scene,
          icon: true,
          semantics: 'hub_hide_title'.tr,
          onTap: () => _hideQuestion(shown),
          child: const Icon(Icons.visibility_off_outlined, size: AppIconSize.md - 2),
        ),
      // the design hides the sound button on a phone (the pause sheet has it)
      if (wide && !widget.silent) _MuteButton(theme: scene),
    ];
    final progress = total > 1 ? GameHudProgress(theme: scene, value: answered / total) : null;
    final pad = wide
        ? const EdgeInsets.symmetric(horizontal: AppSpace.ml, vertical: AppSpace.sm + AppSpace.hair)
        : const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - AppSpace.hair);
    if (wide) {
      return Padding(
        padding: pad,
        child: LayoutBuilder(builder: (context, box) => Row(children: [
          pause,
          const SizedBox(width: AppSpace.sm - AppSpace.hair),
          Expanded(child: progress ?? const SizedBox.shrink()),
          const SizedBox(width: AppSpace.sm - AppSpace.hair),
          // the pills shrink before they overflow (a window just over a phone's width)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(0, box.maxWidth - AppTouch.primary - AppDashSize.disc - AppSpace.ml)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < pills.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm - AppSpace.hair), pills[i]],
              ]),
            ),
          ),
        ])),
      );
    }
    return Padding(
      padding: pad,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            pause,
            for (final p in pills) ...[const SizedBox(width: AppSpace.xs - AppSpace.hair), p],
          ]),
        ),
        if (progress != null) ...[const SizedBox(height: AppSpace.xs), progress],
      ]),
    );
  }

  Widget _frame(Widget bar, Widget? retry, Widget game) {
    final toast = _toast;
    final pop = toast == null
        ? null
        : Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, -0.1),
                child: GameToast(key: ValueKey('games.toast.${toast.n}'), ok: toast.ok, text: toast.text),
              ),
            ),
          );
    if (widget.overlay) {
      return Stack(children: [
        Positioned.fill(child: game),
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: SafeArea(bottom: false, child: Column(mainAxisSize: MainAxisSize.min, children: [bar, ?retry])),
        ),
        ?pop,
      ]);
    }
    return Stack(children: [
      Column(children: [bar, ?retry, Expanded(child: game)]),
      ?pop,
    ]);
  }
}
