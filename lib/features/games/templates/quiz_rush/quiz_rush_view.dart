// lib/features/games/templates/quiz_rush/quiz_rush_view.dart — the page of Quiz Rush (hubs E3). A deferred library: only
// quiz_rush.dart imports it.
//
//   QuizRushView   the round: the scene with its speed lines, the fuse with the owl running on it, the question, the
//                  answers
//   RushFuse       plain values: the seconds left as a burning bar
//   RushQuestion   plain values: the question card
//
// Controls: a tap or a click; 1..6; ↑ ↓ ← → move the mark and Enter or Space takes it (true / false: ← is false, → is
// true). Enter, Space or the button goes on from a lesson. A screen reader gets plain buttons and no clock.
//
// Sounds reuse the games' set: the answer's own sound is the shell's; the last seconds `tap`, a new level and a save at
// the last moment `combo`, a lesson `flip`.
//
// Strings: docs/hubs/strings/new_e3.json (hub_rush_*).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_kit.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import 'quiz_rush_game.dart';

class QuizRushView extends StatefulWidget {
  const QuizRushView({super.key, required this.session, this.silent = false});

  /// The host's round; the rush plays it on its own clock ([RushSession]).
  final GameSession session;
  final bool silent;

  @override
  State<QuizRushView> createState() => QuizRushViewState();
}

class QuizRushViewState extends State<QuizRushView> with SingleTickerProviderStateMixin, QuickLoop<QuizRushView> {
  final QuickBurst burst = QuickBurst();
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final GlobalKey _root = GlobalKey();

  /// Where the answers of the question [_asked] are (a new question gets new keys: the old one is still leaving).
  List<GlobalKey> _tiles = const [];
  int _asked = -1;
  late final RushSession _session = RushSession(widget.session);
  late final QuizRushGame game = QuizRushGame(
    session: session,
    lang: AppConfig.lang,
    yes: translate('hub_quick_true'),
    no: translate('hub_quick_false'),
    tank: widget.session.settings.timerS,
    onCue: _cue,
  );
  late final _SpeedLines _lines = _SpeedLines();
  late QuickLook _look;
  int _mark = -1, _hit = 0, _bump = 0;

  @override
  GameSession get session => _session;

  @override
  void initState() {
    super.initState();
    bindLoop();
    if (widget.session.started) session.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // a host that starts with its first frame, and one that has nothing to play
      if (widget.session.started && !session.started) session.start();
      if (game.total == 0) session.finish('done');
      wake();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look = QuickLook.of(context, quickTheme(context, session));
    burst
      ..off = appMotionOff(context)
      ..calm = _look.calm;
    game
      ..still = appMotionOff(context)
      ..patient = MediaQuery.accessibleNavigationOf(context);
  }

  @override
  void dispose() {
    unbindLoop();
    game.dispose();
    burst.dispose();
    _frame.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  bool step(double dt) {
    final a = game.step(dt), b = burst.step(dt);
    if (!game.still && game.timed) _lines.step(dt, game.phase == RushPhase.ask || game.phase == RushPhase.right ? game.level : 0, _hit);
    _frame.value++;
    return a || b;
  }

  void _act(VoidCallback f) {
    f();
    setState(() {});
    wake();
  }

  final GlobalKey _fuse = GlobalKey();

  /// The middle of [key] in the burst layer.
  Offset _at(GlobalKey key) {
    final box = key.currentContext?.findRenderObject(), root = _root.currentContext?.findRenderObject();
    if (box is! RenderBox || root is! RenderBox || !box.hasSize) return Offset.zero;
    return box.localToGlobal(box.size.center(Offset.zero), ancestor: root);
  }

  void _cue(RushCue cue) {
    void play({GameSound? sound, GameHaptic? buzz}) => quickCue(session, sound: sound, buzz: buzz, silent: widget.silent);
    final g = game;
    switch (cue) {
      case RushCue.ask:
        _mark = -1;
      case RushCue.right:
        _hit++;
        _bump++;
        play(buzz: GameHaptic.light);
        final at = _at(_tiles[g.picked]);
        burst
          ..ring(at, _look.gold, reach: 80)
          ..sparks(at, _look.sparks, n: 12 + 2 * g.times, lean: const Offset(0, -120));
        if (g.timed) {
          burst.say(_under(clock: true), gt(g.fast ? 'hub_rush_fast' : 'hub_rush_gain', {'n': appNumber(g.time)}), color: _look.gold, edge: _look.ink, size: 30);
        } else if (!_look.calm) {
          burst.say(at, '+${appNumber(g.gained)}', color: _look.gold, edge: _look.ink, size: 30);
        }
      case RushCue.level:
        play(sound: GameSound.combo, buzz: GameHaptic.medium);
        burst.say(_under(), gt('hub_rush_level', {'n': appNumber(g.level)}), color: _look.paper, edge: _look.ink, size: 34);
      case RushCue.saved:
        play(sound: GameSound.combo, buzz: GameHaptic.medium);
        burst.say(_under(), translate('hub_rush_saved'), color: _look.paper, edge: _look.ink, size: 32);
      case RushCue.wrong:
        _bump++;
        play(buzz: GameHaptic.heavy);
        if (g.time < 0) burst.say(_under(clock: true), gt('hub_rush_loss', {'n': appNumber(-g.time)}), color: _look.paper, edge: _look.bad, size: 30);
      case RushCue.lesson:
        play(sound: GameSound.flip);
      case RushCue.second:
        play(sound: GameSound.tap, buzz: g.seconds.value <= 3 ? GameHaptic.medium : GameHaptic.select);
      case RushCue.timeUp:
        play(buzz: GameHaptic.medium);
      case RushCue.cleared:
      case RushCue.lost:
        break;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// Where words start, below the fuse and clear of the question: seconds rise into the [clock], a new level beside them.
  Offset _under({bool clock = false}) {
    final box = _fuse.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return Offset.zero;
    final start = Directionality.of(context) == TextDirection.rtl ? 1 : -1;
    return _at(_fuse) + Offset(start * box.size.width * (clock ? 0.4 : -0.2), box.size.height / 2 + AppSpace.xxxl + AppSpace.md);
  }

  bool _key(LogicalKeyboardKey k) {
    final g = game, n = g.options.length;
    if (quickPress(k)) {
      _act(() => g.phase == RushPhase.ask ? g.choose(_mark) : g.go());
      return true;
    }
    final digit = k.keyId - LogicalKeyboardKey.digit1.keyId, pad = k.keyId - LogicalKeyboardKey.numpad1.keyId;
    for (final d in [digit, pad]) {
      if (d >= 0 && d < 9) {
        if (d < n) _act(() => g.choose(d));
        return true;
      }
    }
    final left = k == LogicalKeyboardKey.arrowLeft, right = k == LogicalKeyboardKey.arrowRight;
    final up = k == LogicalKeyboardKey.arrowUp, down = k == LogicalKeyboardKey.arrowDown;
    if (!left && !right && !up && !down) return false;
    if (g.phase != RushPhase.ask) return true;
    if (n == 2 && g.options.first.value == 0 && g.item.body['options'] == null && (left || right)) {
      _act(() => g.choose(right ? 1 : 0));
      return true;
    }
    // the arrows walk the answers; sideways follows the reading order of the screen
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final next = down || (rtl ? left : right);
    setState(() => _mark = _mark < 0 ? (next ? 0 : n - 1) : (_mark + (next ? 1 : -1)) % n);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final g = game;
    return QuickScene(
      session: session,
      look: _look,
      kinds: const {MechanicKind.choose},
      burst: burst,
      silent: widget.silent,
      hits: g.hits,
      owl: !g.timed,
      onKey: _key,
      behind: g.timed ? CustomPaint(painter: _RushPainter(g, _lines, _look, _frame), size: Size.infinite) : null,
      builder: (context, box) {
        final short = box.maxHeight < 340;
        return KeyedSubtree(
          key: _root,
          child: g.phase == RushPhase.outro
              ? _outro()
              : Column(children: [
                  _top(box, short),
                  Expanded(child: _swap(g.phase == RushPhase.lesson ? _lesson() : _question(box, short))),
                ]),
        );
      },
    );
  }

  Widget _top(BoxConstraints box, bool short) {
    final g = game;
    final status = QuickStatus(
      look: _look,
      points: g.points,
      run: g.run,
      times: g.times,
      trailing: g.timed && g.level > 1
          ? GameHudPill(
              theme: _look.theme,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.speed_rounded, size: AppIconSize.sm),
                const SizedBox(width: AppSpace.xxs),
                Text(gt('hub_rush_level', {'n': appNumber(g.level)})),
              ]),
            )
          : null,
    );
    final fuse = RepaintBoundary(key: _fuse, child: RushFuse(look: _look, seconds: g.seconds, tank: g.tank, still: g.still, hits: g.hits));
    if (!g.timed) return SizedBox(height: AppSpace.xxl, child: Center(child: status));
    if (short) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        child: Row(children: [status, const SizedBox(width: AppSpace.md), Expanded(child: fuse)]),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
        child: Column(children: [SizedBox(height: AppSpace.xxl, child: Center(child: status)), fuse]),
      ),
    );
  }

  /// The next question comes in from the reading side; a sacred one fades.
  Widget _swap(Widget child) {
    final g = game, rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedSwitcher(
      duration: g.still ? Duration.zero : Duration(milliseconds: _look.calm ? 320 : math.max(170, 270 - 14 * g.level)),
      reverseDuration: g.still ? Duration.zero : const Duration(milliseconds: 120),
      switchInCurve: AppEase.out,
      layoutBuilder: stageSwitcherLayout,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: _look.calm
            ? child
            : AnimatedBuilder(
                animation: a,
                builder: (_, c) => Transform.translate(offset: Offset((rtl ? -1 : 1) * 90 * (1 - a.value), 0), child: c),
                child: child,
              ),
      ),
      child: child,
    );
  }

  Widget _question(BoxConstraints box, bool short) {
    final g = game, it = g.item, sf = StageSurface(_look.theme, context);
    if (_asked != g.turn!.serial) {
      _asked = g.turn!.serial;
      _tiles = [for (final _ in g.options) GlobalKey()];
    }
    final tf = it.body['options'] == null;
    final done = g.phase != RushPhase.ask;
    StageTileState stateOf(int i) {
      if (!done) return i == _mark ? StageTileState.selected : StageTileState.idle;
      if (g.options[i].right) return StageTileState.correct;
      return i == g.picked ? StageTileState.wrong : StageTileState.dim;
    }

    Widget tile(int i) {
      final o = g.options[i];
      return StageReact(
        key: _tiles[i],
        bump: done && o.right ? _bump : 0,
        shake: done && i == g.picked && !o.right && !_look.calm ? _bump : 0,
        child: StageTile(
          surface: sf,
          state: stateOf(i),
          badge: tf ? null : appNumber(i + 1),
          semanticsLabel: o.text,
          onTap: done ? null : () => _act(() => g.choose(i)),
          child: ExcludeSemantics(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (tf) ...[
                Icon(o.value == 1 ? Icons.check_rounded : Icons.close_rounded, size: AppIconSize.xl, color: o.value == 1 ? _look.yes : _look.no),
                const SizedBox(width: AppSpace.xs),
              ],
              if (o.image != null) ...[
                ClipRRect(borderRadius: BorderRadius.circular(AppRadius.chip), child: AppNetworkImage(url: o.image!, width: AppTouch.min, height: AppTouch.min, fit: BoxFit.cover)),
                const SizedBox(width: AppSpace.sm),
              ],
              Flexible(child: QuickText(o.text, size: tf ? 22 : quickSize(o.text.length, big: 20, small: 15), color: _look.ink, w: FontWeight.w800, h: 1.35)),
            ]),
          ),
        ),
      );
    }

    final cols = tf || box.maxWidth >= 560 ? 2 : 1;
    final answers = Column(mainAxisSize: MainAxisSize.min, children: [
          for (var r = 0; r < g.options.length; r += cols)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Row(
                // true stays on the right of the screen in both languages
                textDirection: tf ? TextDirection.ltr : null,
                children: [
                  for (var i = r; i < r + cols; i++) ...[
                    if (i > r) const SizedBox(width: AppSpace.sm),
                    Expanded(child: i < g.options.length ? tile(i) : const SizedBox.shrink()),
                  ],
                ],
              ),
            ),
        ]);
    final card = RushQuestion(look: _look, text: it.prompt.of(AppConfig.lang), quote: g.quote, image: it.media.image, again: g.turn!.again);
    return LayoutBuilder(
      key: ValueKey('q${g.turn!.serial}'),
      builder: (context, room) {
        final side = short && room.maxWidth >= 560;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: side ? AppWidth.content.max : AppWidth.reading.max * 0.85, minHeight: math.max(0, room.maxHeight)),
              child: side
                  ? Row(children: [Expanded(child: card), const SizedBox(width: AppSpace.md), Expanded(child: answers)])
                  : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const SizedBox(height: AppSpace.xs),
                      card,
                      const SizedBox(height: AppSpace.xs),
                      answers,
                      const SizedBox(height: AppSpace.md),
                    ]),
            ),
          ),
        );
      },
    );
  }

  Widget _lesson() {
    final g = game, it = g.item;
    return Center(
      key: const ValueKey('lesson'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.form.max * 0.85),
          child: Container(
            decoration: _look.card(),
            padding: const EdgeInsets.all(AppSpace.lg),
            width: double.infinity,
            child: QuickWhy(
              look: _look,
              title: it.prompt.of(AppConfig.lang),
              label: translate('hub_quick_answer'),
              answer: g.truth?.text ?? '',
              why: it.explain.of(AppConfig.lang),
              back: g.comesBack,
              onGo: () => _act(g.go),
            ),
          ),
        ),
      ),
    );
  }

  Widget _outro() {
    final g = game;
    return QuickOutro(
      look: _look,
      won: !g.lost && !g.dry,
      icon: g.lost ? Icons.heart_broken_rounded : (g.dry ? Icons.hourglass_bottom_rounded : Icons.emoji_events_rounded),
      title: translate(g.lost ? 'hub_quick_lost' : (g.dry ? 'hub_rush_time_up' : (g.timed ? 'hub_rush_cleared' : 'hub_rush_done'))),
      stats: [
        (icon: Icons.bolt_rounded, value: appNumber(g.points), label: translate('hub_quick_points')),
        (icon: Icons.check_circle_rounded, value: appNumber(g.hits), label: translate('hub_rush_right')),
        (icon: Icons.local_fire_department_rounded, value: appNumber(g.best), label: translate('hub_quick_best')),
      ],
      onGo: () => _act(g.go),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The question (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class RushQuestion extends StatelessWidget {
  const RushQuestion({super.key, required this.look, required this.text, this.quote = '', this.image, this.again = false});
  final QuickLook look;
  final String text, quote;
  final String? image;
  final bool again;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: AppSpace.xxxl * 2),
          decoration: look.card(),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.ml, vertical: AppSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (again)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.replay_rounded, size: AppIconSize.sm, color: look.goldInk),
                const SizedBox(width: AppSpace.xxs),
                Flexible(child: Text(translate('hub_swipe_again'), style: appText(13, w: FontWeight.w700, c: look.goldInk))),
              ]),
            if ((image ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  child: AppNetworkImage(url: image!, width: AppDashSize.courseTile, height: AppDashSize.courseTile * 0.55, fit: BoxFit.cover),
                ),
              ),
            QuickText(text, size: quickSize(text.length, big: 28, small: 19), color: look.ink, w: FontWeight.w800, h: 1.5),
            if (quote.isNotEmpty) QuickText(quote, size: 24, color: look.ink),
          ]),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  The clock (plain values)
// ─────────────────────────────────────────────────────────────────────────────

/// The seconds left: a bar that burns from its end, the owl on the part that is left, the number at its start.
class RushFuse extends StatelessWidget {
  const RushFuse({super.key, required this.look, required this.seconds, required this.tank, required this.hits, this.still = false});
  final QuickLook look;
  final ValueNotifier<double> seconds;
  final double tank;
  final int hits;
  final bool still;

  static const double height = AppSpace.xxxl + AppSpace.xxs;

  @override
  Widget build(BuildContext context) {
    const disc = AppDashSize.avatarSm, owl = AppSpace.xxl - AppSpace.xxs;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      child: LayoutBuilder(builder: (context, box) {
        // the bar starts at the middle of the disc
        final room = math.max(1.0, box.maxWidth - disc / 2 - owl / 2);
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: CustomPaint(painter: _FusePainter(look, seconds, tank, rtl: rtl, disc: disc, room: room, still: still))),
          ValueListenableBuilder<double>(
            valueListenable: seconds,
            builder: (context, s, child) {
              final end = disc / 2 + room * (s / tank).clamp(0.0, 1.0);
              return PositionedDirectional(start: math.max(disc * 0.75, end - owl * 0.62), top: -AppSpace.xxs, child: child!);
            },
            child: ExcludeSemantics(child: AppBump(trigger: hits, child: const GamesOwl(width: owl))),
          ),
          PositionedDirectional(
            start: 0,
            bottom: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: seconds,
              builder: (context, s, _) {
                final n = s.ceil(), hot = s <= kRushUrgent;
                return _Seconds(n: n, hot: hot, look: look, size: disc);
              },
            ),
          ),
        ]);
      }),
    );
  }
}

class _Seconds extends StatelessWidget {
  const _Seconds({required this.n, required this.hot, required this.look, required this.size});
  final int n;
  final bool hot;
  final QuickLook look;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: gt('hub_rush_left', {'n': appNumber(n)}),
        excludeSemantics: true,
        // each of the last seconds lands
        child: AppBump(
          trigger: hot ? n : -1,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(AppSpace.xs),
            decoration: BoxDecoration(shape: BoxShape.circle, color: hot ? look.bad : look.paper, border: Border.all(color: hot ? look.paper : look.gold, width: AppSpace.xxs)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(appNumber(n), style: appText(22, w: FontWeight.w900, c: hot ? look.paper : look.ink).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ),
        ),
      );
}

class _FusePainter extends CustomPainter {
  _FusePainter(this.look, this.seconds, this.tank, {required this.rtl, required this.disc, required this.room, required this.still}) : super(repaint: seconds);
  final QuickLook look;
  final ValueNotifier<double> seconds;
  final double tank, disc, room;
  final bool rtl, still;

  late final Paint _track = Paint()..color = look.ink.withValues(alpha: 0.34);
  late final Paint _rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = AppBorder.strong
    ..color = look.paper.withValues(alpha: 0.5);
  final Paint _fill = Paint();
  late final Paint _shine = Paint()..color = look.paper.withValues(alpha: 0.35);
  late final Paint _glow = Paint()..color = look.gold.withValues(alpha: 0.4);
  late final Paint _core = Paint()..color = look.paper;

  @override
  void paint(Canvas canvas, Size size) {
    const bar = AppSpace.ml;
    final y = size.height - disc / 2, s = seconds.value;
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final x0 = disc / 2;
    final whole = RRect.fromLTRBR(x0, y - bar / 2, size.width, y + bar / 2, const Radius.circular(bar / 2));
    canvas
      ..drawRRect(whole, _track)
      ..drawRRect(whole, _rim);
    final end = x0 + room * (s / tank).clamp(0.0, 1.0);
    _fill.color = s <= kRushUrgent ? look.bad : Color.lerp(look.hot, look.gold, ((s / tank - 0.15) / 0.5).clamp(0.0, 1.0))!;
    canvas
      ..drawRRect(RRect.fromLTRBR(x0, y - bar / 2 + 2, end, y + bar / 2 - 2, const Radius.circular(bar / 2)), _fill)
      ..drawRRect(RRect.fromLTRBR(x0 + disc / 2, y - bar / 2 + 5, math.max(x0 + disc / 2, end - 8), y - bar / 2 + 8, const Radius.circular(2)), _shine);
    // the burning end
    final flick = still ? 0.0 : math.sin(s * 31) * 2 + math.sin(s * 17) * 1.5;
    canvas
      ..drawCircle(Offset(end, y), 15 + flick, _glow)
      ..drawCircle(Offset(end, y), 6.5 + flick * 0.4, _core);
  }

  @override
  bool shouldRepaint(_FusePainter old) => old.look != look || old.rtl != rtl || old.room != room || old.tank != tank || old.still != still || old.seconds != seconds;
}

// ─────────────────────────────────────────────────────────────────────────────
//  The rush behind the question
// ─────────────────────────────────────────────────────────────────────────────

/// Lines of light that run with the level; a right answer pushes them.
class _SpeedLines {
  static const int count = 20;
  final List<double> x = List.filled(count, 0), y = List.filled(count, 0), w = List.filled(count, 0), v = List.filled(count, 0);
  double pace = 0;
  int _hit = 0;

  _SpeedLines() {
    final r = math.Random(11);
    for (var i = 0; i < count; i++) {
      x[i] = r.nextDouble();
      y[i] = 0.08 + r.nextDouble() * 0.8;
      w[i] = 0.06 + r.nextDouble() * 0.16;
      v[i] = 0.5 + r.nextDouble();
    }
  }

  void step(double dt, int level, int hit) {
    if (hit != _hit) {
      _hit = hit;
      pace += 1.6;
    }
    final want = level == 0 ? 0.0 : 0.12 + 0.11 * level;
    pace += (want - pace) * math.min(1, dt * 3.5);
    for (var i = 0; i < count; i++) {
      x[i] += dt * pace * v[i];
      if (x[i] > 1.25) x[i] -= 1.5;
    }
  }
}

class _RushPainter extends CustomPainter {
  _RushPainter(this.game, this.lines, this.look, Listenable frame) : super(repaint: frame);
  final QuizRushGame game;
  final _SpeedLines lines;
  final QuickLook look;
  final Paint _p = Paint()..strokeCap = StrokeCap.round;
  final Paint _edge = Paint();
  Size _size = Size.zero;

  @override
  void paint(Canvas canvas, Size size) {
    final pace = lines.pace.clamp(0.0, 1.6);
    if (!game.still && pace > 0.02) {
      for (var i = 0; i < _SpeedLines.count; i++) {
        final len = size.width * lines.w[i] * (0.35 + pace), px = lines.x[i] * size.width, py = lines.y[i] * size.height;
        _p
          ..strokeWidth = 1.5 + lines.v[i] * 1.6
          ..color = look.paper.withValues(alpha: (0.06 + 0.16 * pace * lines.v[i]).clamp(0.0, 0.34));
        canvas.drawLine(Offset(px - len, py), Offset(px, py), _p);
      }
    }
    if (!game.urgent) return;
    // the last seconds: the edges close in, one beat a second, two in the last three
    if (size != _size) {
      _size = size;
      _edge.shader = RadialGradient(radius: 0.95, colors: [look.bad.withValues(alpha: 0), look.bad], stops: const [0.45, 1])
          .createShader(Offset.zero & size);
    }
    final s = game.seconds.value, f = (s * (s <= 3 ? 2 : 1)) % 1.0;
    final beat = game.still ? 0.4 : f * f;
    _edge.color = look.ink.withValues(alpha: 0.28 + 0.5 * (1 - s / kRushUrgent) * 0.6 + 0.3 * beat);
    canvas.drawRect(Offset.zero & size, _edge);
  }

  @override
  bool shouldRepaint(_RushPainter old) => old.look != look || old.game != game;
}
