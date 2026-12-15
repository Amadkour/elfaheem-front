// lib/features/quran/memo/memo_steps.dart — the steps of the daily memorising session (quran_today_session.dart).
//
//   QuranMemoStep     with a reciter: repeat after me, read with me, fill the gaps, then some words hidden, most hidden,
//                     from memory. Without one the three listening steps are one silent "read it aloud" step
//   QuranGapDrill     "fill the gaps": the audio is per AYAH (no word timings), so a gap is a whole ayah. Every second
//                     ayah is hidden; the reciter recites up to a gap and stops, the learner says it in a timed turn
//                     (the ayah's own length × 1.2, ended early by "I'm done"), then the reciter recites it while it is
//                     shown, as the check. A second round swaps the gaps, so every ayah is a gap once. One ayah: its
//                     second half is hidden and the learner recites the whole of it first
//   QuranMemoCues     the short sound of a turn (the games' chime, under the games' sound switches); the recorded
//                     "repeat after me" (assets/sounds/quran/repeat_after_me.mp3) replaces it once per step when the
//                     app carries that file
//   QuranMemoStepper  the numbered steps with their short names (plain values)
//   QuranMemoCue      what to do now: the line, a mic that breathes on the learner's turn, the countdown (plain values)
//
// Hiding an ayah only makes its ink transparent (MemorizeView / AyahText): the text is never changed.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/motion/motion_budget.dart' show ScreenLoop;
import 'package:flutter_education_app/features/games/paths/path_kit.dart' show kHideAll, kHideSecondHalf;
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';

enum QuranMemoStep { repeat, readWith, gaps, aloud, some, most, memory }

/// The session's steps for a passage with a reciter ([audio]) or without one.
List<QuranMemoStep> quranMemoSteps({required bool audio}) => audio
    ? const [QuranMemoStep.repeat, QuranMemoStep.readWith, QuranMemoStep.gaps, QuranMemoStep.some, QuranMemoStep.most, QuranMemoStep.memory]
    : const [QuranMemoStep.aloud, QuranMemoStep.some, QuranMemoStep.most, QuranMemoStep.memory];

extension QuranMemoStepText on QuranMemoStep {
  /// How many words the step hides in every ayah ([QuranMemoStep.gaps] decides per ayah).
  int get hide => switch (this) {
        QuranMemoStep.some => 1,
        QuranMemoStep.most => 2,
        QuranMemoStep.memory => kHideAll,
        _ => 0,
      };

  /// The stepper's name.
  String get short => switch (this) {
        QuranMemoStep.repeat => 'hub_q_ms_short_repeat'.tr,
        QuranMemoStep.readWith => 'hub_q_ms_short_with'.tr,
        QuranMemoStep.gaps => 'hub_q_ms_short_gaps'.tr,
        QuranMemoStep.aloud => 'hub_q_ms_short_aloud'.tr,
        QuranMemoStep.some => 'hub_q_ms_short_some'.tr,
        QuranMemoStep.most => 'hub_q_ms_short_most'.tr,
        QuranMemoStep.memory => 'hub_q_ms_short_memory'.tr,
      };

  String get title => switch (this) {
        QuranMemoStep.repeat => 'hub_q_ms_repeat'.tr,
        QuranMemoStep.readWith => 'hub_q_ms_with'.tr,
        QuranMemoStep.gaps => 'hub_q_ms_gaps'.tr,
        QuranMemoStep.aloud => 'hub_q_ms_aloud'.tr,
        QuranMemoStep.some => 'hub_q_step_1'.tr,
        QuranMemoStep.most => 'hub_q_step_2'.tr,
        QuranMemoStep.memory => 'hub_q_step_3'.tr,
      };

  /// The line under the title ([oneAyah]: the passage is a single ayah).
  String sub({bool oneAyah = false}) => switch (this) {
        QuranMemoStep.repeat => 'hub_q_ms_repeat_sub'.tr,
        QuranMemoStep.readWith => 'hub_q_ms_with_sub'.tr,
        QuranMemoStep.gaps => oneAyah ? 'hub_q_ms_gaps_one_sub'.tr : 'hub_q_ms_gaps_sub'.tr,
        QuranMemoStep.aloud => 'hub_q_ms_aloud_sub'.tr,
        QuranMemoStep.some => 'hub_q_step_1_sub'.tr,
        QuranMemoStep.most => 'hub_q_step_2_sub'.tr,
        QuranMemoStep.memory => 'hub_q_step_3_sub'.tr,
      };
}

// ── fill the gaps ────────────────────────────────────────────────────────────

enum QuranGapPhase { idle, reciting, turn, check, done }

class QuranGapDrill extends ChangeNotifier {
  QuranGapDrill({required this.count, required this.recite, required this.canRecite, required this.ayahMs, this.onTurn});

  /// The ayat of the passage.
  final int count;

  /// Recites ayah i once: true when it ended by itself (PathPlayer.recite).
  final Future<bool> Function(int i) recite;
  final bool Function(int i) canRecite;

  /// How long ayah i takes (PathPlayer.ayahMs).
  final int Function(int i) ayahMs;

  /// A turn began (its sound).
  final VoidCallback? onTurn;

  /// The learner's turn is the ayah's own length times this.
  static const double turnFactor = 1.2;

  QuranGapPhase _phase = QuranGapPhase.idle;
  int _round = 0, _at = 0, _turnMs = 0, _turnId = 0, _run = 0;
  final Set<int> _revealed = {};
  Timer? _timer;
  Completer<bool>? _turn;
  bool _disposed = false;

  QuranGapPhase get phase => _phase;
  bool get oneAyah => count == 1;
  int get rounds => count < 2 ? 1 : 2;

  /// 0-based.
  int get round => _round;

  /// The ayah the drill is on.
  int get at => _at;

  /// The length of the turn now, and a new id for each turn (the countdown starts again with it).
  int get turnMs => _turnMs;
  int get turnId => _turnId;
  bool get running => _phase == QuranGapPhase.reciting || _phase == QuranGapPhase.turn || _phase == QuranGapPhase.check;

  /// The ayat hidden in round [r]: every second one, the other half in the second round; a single ayah is its own gap.
  Set<int> gapsOf(int r) => oneAyah ? {0} : {for (var i = 0; i < count; i++) if (i % 2 == (r == 0 ? 1 : 0)) i};

  /// What ayah [i] hides now.
  int hideAt(int i) => !gapsOf(_round).contains(i) || _revealed.contains(i) ? 0 : (oneAyah ? kHideSecondHalf : kHideAll);

  /// Starts, or goes on from where it stopped (from the top once it was done).
  void start() {
    if (running || _disposed) return;
    if (_phase == QuranGapPhase.done) {
      _round = 0;
      _at = 0;
      _revealed.clear();
    }
    unawaited(_go(++_run));
  }

  /// Stops the reciter's part and the turn (the caller stops the audio).
  void stop() {
    _run++;
    _endTurn(false);
    if (running) {
      _phase = QuranGapPhase.idle;
      _notify();
    }
  }

  /// "I'm done": the turn ends now.
  void finishTurn() {
    if (_phase == QuranGapPhase.turn) _endTurn(true);
  }

  void _endTurn(bool ok) {
    _timer?.cancel();
    _timer = null;
    final t = _turn;
    _turn = null;
    if (t != null && !t.isCompleted) t.complete(ok);
  }

  Future<void> _go(int run) async {
    while (run == _run) {
      if (_at >= count) {
        if (_round + 1 < rounds) {
          _round++;
          _at = 0;
          _revealed.clear();
          continue;
        }
        _phase = QuranGapPhase.done;
        _notify();
        return;
      }
      final i = _at;
      if (gapsOf(_round).contains(i) && !_revealed.contains(i)) {
        _turnMs = (ayahMs(i) * turnFactor).round();
        _turnId++;
        _phase = QuranGapPhase.turn;
        _notify();
        onTurn?.call();
        final t = _turn = Completer<bool>();
        _timer = Timer(Duration(milliseconds: _turnMs), () => _endTurn(true));
        if (!await t.future || run != _run) return;
        _revealed.add(i);
        _phase = QuranGapPhase.check;
      } else {
        _phase = QuranGapPhase.reciting;
      }
      _notify();
      if (canRecite(i) && !await recite(i)) {
        // stopped from outside the drill
        if (run == _run) {
          _phase = QuranGapPhase.idle;
          _notify();
        }
        return;
      }
      if (run != _run) return;
      _at++;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    super.dispose();
  }
}

// ── the sound of a turn ──────────────────────────────────────────────────────

class QuranMemoCues {
  QuranMemoCues({GameVoice? Function(String asset)? voices, Future<bool> Function(String asset)? exists})
      : _make = voices ?? gameEffectVoice,
        _exists = exists ?? _inBundle {
    unawaited(GameFeedback.instance.load().catchError((Object _) {}));
  }

  /// Under the `assets/` prefix the audio package adds.
  static const String chime = 'sounds/games/chime.mp3';
  static const String prompt = 'sounds/quran/repeat_after_me.mp3';

  final GameVoice? Function(String asset) _make;
  final Future<bool> Function(String asset) _exists;
  final Map<String, GameVoice?> _voices = {};
  Future<bool>? _hasPrompt;
  bool _prompted = false, _disposed = false;

  /// Whether the app carries [asset] (never throws).
  static Future<bool> _inBundle(String asset) async {
    try {
      await rootBundle.load('assets/$asset');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// A new step began: its first turn may say "repeat after me" again.
  void newStep() => _prompted = false;

  /// The learner's turn began. [prompt]: the step's first turn says "repeat after me" when the app has the recording.
  Future<void> turn({bool prompt = false}) async {
    var asset = chime;
    if (prompt && !_prompted) {
      _prompted = true;
      var has = false;
      try {
        has = await (_hasPrompt ??= _exists(QuranMemoCues.prompt));
      } catch (_) {}
      if (has) asset = QuranMemoCues.prompt;
    }
    _play(asset);
  }

  void _play(String asset) {
    try {
      if (_disposed || !GameFeedback.instance.soundAllowed()) return;
      final v = _voices.putIfAbsent(asset, () => _make(asset));
      v?.play().catchError((Object _) {});
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    for (final v in _voices.values) {
      try {
        v?.dispose().catchError((Object _) {});
      } catch (_) {}
    }
    _voices.clear();
  }
}

// ── the stepper and the cue ──────────────────────────────────────────────────

class QuranMemoStepper extends StatelessWidget {
  const QuranMemoStepper({super.key, required this.steps, required this.index});

  final List<QuranMemoStep> steps;

  /// The open one; those before it are done.
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final brand = appKitTone(context, AppTone.brand);
    return Semantics(
      label: '${'hub_q_ms_steps'.tr}: ${[for (final (i, s) in steps.indexed) '${appDigits('${i + 1}')} ${s.short}'].join('، ')}',
      excludeSemantics: true,
      child: Wrap(
        key: const ValueKey('quran.memo.stepper'),
        spacing: AppSpace.xxs,
        runSpacing: AppSpace.xxs,
        children: [
          for (final (i, s) in steps.indexed)
            Container(
              key: ValueKey('quran.memo.step.$i'),
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, AppSpace.xxs, AppSpace.xs, AppSpace.xxs),
              decoration: BoxDecoration(
                color: i == index ? brand.tint : (i < index ? k.ok.tint : k.well),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: i == index ? brand.color : (i < index ? k.ok.tint : k.line), width: AppBorder.hairline),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: AppIconSize.lg,
                  height: AppIconSize.lg,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i == index ? brand.color : c.cardBg),
                  child: i < index
                      ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: k.ok.color)
                      : Text(appDigits('${i + 1}'),
                          style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700, color: i == index ? c.onHero : c.textMedium)),
                ),
                const SizedBox(width: AppSpace.xxs),
                Text(
                  s.short,
                  style: AppType.meta(context).copyWith(
                    fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                    color: i < index ? appInkOn(context, k.ok.ink, k.ok.tint) : (i == index ? c.textDark : c.textMedium),
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

class QuranMemoCue extends StatefulWidget {
  const QuranMemoCue({super.key, required this.text, this.turn = false, this.turnMs, this.turnId, this.meta, this.actions = const []});

  final String text;

  /// The learner's turn: the mic breathes.
  final bool turn;

  /// A countdown of this many ms, started again for each new [turnId].
  final int? turnMs;
  final Object? turnId;

  /// A quiet line under it ("Round 1 of 2").
  final String? meta;
  final List<Widget> actions;

  @override
  State<QuranMemoCue> createState() => _QuranMemoCueState();
}

class _QuranMemoCueState extends State<QuranMemoCue> with SingleTickerProviderStateMixin, ScreenLoop {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  void _sync() {
    if (widget.turn) {
      syncMotionLoop(context, _a, granted: loopGranted);
    } else {
      _a
        ..stop()
        ..value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(QuranMemoCue old) {
    super.didUpdateWidget(old);
    if (old.turn != widget.turn) _sync();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final brand = appKitTone(context, AppTone.brand);
    final turn = widget.turn;
    final ms = widget.turnMs;
    final icon = Icon(turn ? Icons.mic_rounded : Icons.headphones_rounded, size: AppIconSize.lg, color: turn ? c.onHero : brand.color);
    final mic = SizedBox(
      width: AppTouch.primary,
      height: AppTouch.primary,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _a,
            builder: (context, _) {
              // at rest (1.0) the halo is gone
              final t = Curves.easeOut.transform(_a.value);
              return Stack(alignment: Alignment.center, children: [
                if (turn)
                  Container(
                    width: AppTouch.min + (AppTouch.primary - AppTouch.min) * t,
                    height: AppTouch.min + (AppTouch.primary - AppTouch.min) * t,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: brand.color.withValues(alpha: 0.35 * (1 - t))),
                  ),
                Container(
                  width: AppTouch.min,
                  height: AppTouch.min,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: turn ? brand.color : brand.tint),
                  child: icon,
                ),
              ]);
            },
          ),
        ),
      ),
    );
    return Container(
      key: const ValueKey('quran.memo.cue'),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: turn ? brand.tint : k.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: turn ? brand.color : k.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          mic,
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(liveRegion: true, child: Text(widget.text, style: AppType.tileTitle(context).copyWith(color: c.textDark))),
              if (widget.meta != null) Text(widget.meta!, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          if (ms != null && ms > 0) ...[
            const SizedBox(width: AppSpace.xs),
            QuranCountdown(key: ValueKey(('quran.memo.countdown', widget.turnId)), ms: ms),
          ],
        ]),
        if (widget.actions.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: widget.actions),
        ],
      ]),
    );
  }
}

/// A ring that empties over [ms], with the seconds left in it. It tells time, so it runs under Reduce motion too.
class QuranCountdown extends StatelessWidget {
  const QuranCountdown({super.key, required this.ms});

  final int ms;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brand = appKitTone(context, AppTone.brand);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: Duration(milliseconds: ms),
      builder: (context, v, _) {
        final left = (v * ms / Duration.millisecondsPerSecond).ceil();
        return Semantics(
          label: 'hub_q_ms_time_left'.tr.replaceAll('{n}', appDigits('$left')),
          excludeSemantics: true,
          child: SizedBox(
            width: AppTouch.min,
            height: AppTouch.min,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(
                child: CircularProgressIndicator(
                  value: v,
                  strokeWidth: AppBorder.strong + AppBorder.hairline,
                  color: brand.color,
                  backgroundColor: c.kit.track,
                ),
              ),
              Text(appDigits('$left'), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
            ]),
          ),
        );
      },
    );
  }
}

/// The cue's words for the gap drill's [phase].
String quranGapCueText(QuranGapPhase phase, {required bool oneAyah}) => switch (phase) {
      QuranGapPhase.idle => 'hub_q_ms_cue_ready'.tr,
      QuranGapPhase.reciting => 'hub_q_ms_cue_listen'.tr,
      QuranGapPhase.turn => oneAyah ? 'hub_q_ms_cue_gap_one'.tr : 'hub_q_ms_cue_gap'.tr,
      QuranGapPhase.check => 'hub_q_ms_cue_check'.tr,
      QuranGapPhase.done => 'hub_q_ms_cue_done'.tr,
    };

