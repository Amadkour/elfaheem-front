// lib/features/games/templates/memory_match/memory_match_view.dart — the page of Memory Match (hubs E3). A deferred
// library: only memory_match.dart imports it.
//
//   MemoryMatchView   the round: the scene, the strip that says what is open, the board
//   MemoFront/MemoBack  plain values: a card's two sides
//   MemoStrip         plain values: the question, or the two open cards in large type, or the truth after a known miss
//
// Controls: a tap or a click turns a card; the arrows move the mark and Enter or Space turns it. A press hurries what is
// only being read. A screen reader hears each card ("card 3, star" / its text) and nothing turns back by itself while it
// is on.
//
// Sounds reuse the games' set: a card turns `flip`, a wrong back `tap`, two that do not belong `snap`; a found pair and a
// known miss are answers, so the shell plays those.
//
// Strings: docs/hubs/strings/new_e3.json (hub_memo_*).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show MechanicKind;
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_kit.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import 'memory_match_game.dart';

class MemoryMatchView extends StatefulWidget {
  const MemoryMatchView({super.key, required this.session, this.silent = false});
  final GameSession session;
  final bool silent;

  @override
  State<MemoryMatchView> createState() => MemoryMatchViewState();
}

class MemoryMatchViewState extends State<MemoryMatchView> with SingleTickerProviderStateMixin, QuickLoop<MemoryMatchView> {
  final QuickBurst burst = QuickBurst();
  final ValueNotifier<int> _frame = ValueNotifier(0);
  late final MemoryMatchGame game = MemoryMatchGame(session: session, lang: AppConfig.lang, onCue: _cue);
  late QuickLook _look;

  /// The card the keyboard is on; -1 = the keyboard is not used.
  int _mark = -1;

  // the grid on the screen
  int _cols = 2;
  Size _card = Size.zero;
  Offset _origin = Offset.zero;
  static const double _gap = AppSpace.sm;

  @override
  GameSession get session => widget.session;

  @override
  void initState() {
    super.initState();
    session.ownLives = true;
    bindLoop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (game.boards.isEmpty) session.finish('done');
      wake();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look = QuickLook.of(context, quickTheme(context, session));
    game
      ..still = appMotionOff(context)
      ..patient = MediaQuery.accessibleNavigationOf(context)
      ..start();
    burst
      ..off = game.still
      ..calm = _look.calm || (game.boards.isNotEmpty && game.quiet);
  }

  @override
  void dispose() {
    unbindLoop();
    burst.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  bool step(double dt) {
    final a = game.step(dt), b = burst.step(dt);
    _frame.value++;
    return a || b;
  }

  void _act(VoidCallback f) {
    f();
    setState(() {});
    wake();
  }

  Offset _centre(int i) => _origin + Offset((i % _cols) * (_card.width + _gap), (i ~/ _cols) * (_card.height + _gap)) + _card.center(Offset.zero) + _rowShift(i);

  /// A broken last row stands in the middle.
  Offset _rowShift(int i) {
    final n = game.cards.length, rest = n % _cols;
    if (rest == 0 || i < n - rest) return Offset.zero;
    return Offset((_cols - rest) * (_card.width + _gap) / 2, 0);
  }

  void _cue(MemoCue cue) {
    void play({GameSound? sound, GameHaptic? buzz}) => quickCue(session, sound: sound, buzz: buzz, silent: widget.silent);
    final g = game;
    switch (cue) {
      case MemoCue.deal:
        burst.calm = g.quiet || session.calm;
      case MemoCue.peek:
      case MemoCue.down:
        play(sound: GameSound.flip);
      case MemoCue.flip:
        play(sound: GameSound.flip, buzz: GameHaptic.select);
      case MemoCue.side:
        play(sound: GameSound.tap, buzz: GameHaptic.select);
      case MemoCue.match:
        play(buzz: GameHaptic.medium);
        _pop = true;
      case MemoCue.miss:
        play(sound: GameSound.snap, buzz: GameHaptic.light);
      case MemoCue.knew:
        play(buzz: GameHaptic.heavy);
      case MemoCue.clear:
        if (!g.quiet) play(sound: GameSound.combo);
      case MemoCue.outro:
        break;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// A found pair waits for its second card to be up, then bursts.
  bool _pop = false;

  void _burstPair() {
    _pop = false;
    final g = game, a = _centre(g.one), b = _centre(g.two), reach = _card.longestSide * 0.75;
    // nothing is drawn over sacred words: the green edge and the check say it
    if (g.quiet) return;
    for (final at in [a, b]) {
      burst
        ..ring(at, _look.gold, reach: reach)
        ..sparks(at, _look.sparks, n: 14);
    }
    burst.say((a + b) / 2, g.run >= 2 ? gt('hub_memo_run', {'n': appNumber(g.gained)}) : '+${appNumber(g.gained)}', color: _look.gold, edge: _look.ink, size: 32);
    for (final i in [g.one, g.two]) {
      g.cards[i].hop = g.still ? 1 : 0;
    }
  }

  bool _key(LogicalKeyboardKey k) {
    final g = game, n = g.cards.length;
    if (quickPress(k)) {
      _act(() => g.phase == MemoPhase.explain || g.phase == MemoPhase.outro ? g.go() : g.press(_mark));
      return true;
    }
    final (dx, dy) = switch (k) {
      LogicalKeyboardKey.arrowLeft => (-1, 0),
      LogicalKeyboardKey.arrowRight => (1, 0),
      LogicalKeyboardKey.arrowUp => (0, -1),
      LogicalKeyboardKey.arrowDown => (0, 1),
      _ => (0, 0),
    };
    if (dx == 0 && dy == 0) return false;
    if (n == 0) return true;
    setState(() {
      if (_mark < 0 || _mark >= n) {
        _mark = 0;
        return;
      }
      // the cards lie left to right on the screen, whatever the language
      final next = _mark + dx + dy * _cols;
      if (next >= 0 && next < n) _mark = next;
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final g = game;
    return QuickScene(
      session: session,
      look: _look,
      kinds: const {MechanicKind.pair},
      burst: burst,
      silent: widget.silent,
      hits: g.matches,
      onKey: _key,
      onHint: g.boards.isEmpty ? null : () => _act(g.hint),
      builder: (context, box) {
        if (g.phase == MemoPhase.outro) return _outro();
        final low = box.maxHeight < 340, wide = box.maxWidth >= AppWidth.reading.max;
        final strip = low ? AppTouch.min : math.min(AppSpace.xxxl + AppSpace.xl, box.maxHeight * 0.17);
        const status = AppSpace.xxl;
        final top = (low ? 0 : status) + strip + AppSpace.md;
        // a wide screen keeps the owl's corner free
        final side = wide ? AppSpace.xxxl * 2.5 : AppSpace.md;
        final room = Size(box.maxWidth - 2 * side, math.max(60, box.maxHeight - top - AppSpace.md));
        final grid = memoGrid(g.cards.length, room, gap: _gap);
        _cols = grid.cols;
        _card = grid.card;
        final rows = (g.cards.length / _cols).ceil();
        _origin = Offset(
          (box.maxWidth - _cols * _card.width - (_cols - 1) * _gap) / 2,
          top + math.max(0, room.height - rows * _card.height - (rows - 1) * _gap) * 0.4,
        );
        final bar = QuickStatus(
          look: _look,
          points: g.points,
          run: g.run,
          times: g.times,
          trailing: GameHudPill(
            theme: _look.theme,
            semantics: gt('hub_memo_found', {'a': appNumber(g.found), 'b': appNumber(g.pairs)}),
            child: ExcludeSemantics(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.link_rounded, size: AppIconSize.md),
                const SizedBox(width: AppSpace.xxs),
                Text(gt('s9_x_of_y', {'a': appNumber(g.found), 'b': appNumber(g.pairs)})),
              ]),
            ),
          ),
        );
        final words = ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.form.max + AppSpace.xxxl), child: _strip());
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _act(() => g.press(-1)),
          child: Stack(children: [
            if (low)
              Positioned(
                top: 0,
                left: AppSpace.md,
                right: AppSpace.md,
                height: strip,
                child: Row(children: [bar, const SizedBox(width: AppSpace.sm), Expanded(child: _strip())]),
              )
            else ...[
              Positioned(top: 0, left: AppSpace.md, right: AppSpace.md, height: status, child: Center(child: bar)),
              Positioned(top: status, left: AppSpace.md, right: AppSpace.md, height: strip, child: Center(child: words)),
            ],
            for (var i = 0; i < g.cards.length; i++) _place(i, box),
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BeamPainter(this, _frame)))),
            if (g.phase == MemoPhase.explain) Positioned.fill(child: _explain()),
          ]),
        );
      },
    );
  }

  Widget _place(int i, BoxConstraints box) {
    final g = game, c = g.cards[i], at = _centre(i), size = _card;
    final accent = _look.accents[c.first ? 0 : 1];
    final truth = g.knew && g.phase == MemoPhase.miss && g.one >= 0 && i == g.partner(g.one);
    final front = RepaintBoundary(
      child: MemoFront(
        look: _look,
        text: c.text,
        image: c.image,
        accent: accent,
        state: c.found
            ? MemoState.found
            : (g.phase == MemoPhase.miss && (i == g.one || i == g.two) ? (g.knew ? MemoState.bad : MemoState.off) : MemoState.open),
      ),
    );
    final back = RepaintBoundary(child: MemoBack(look: _look, accent: accent, first: c.first, dim: g.one >= 0 && g.two < 0 && i != g.one && g.cards[g.one].first == c.first));
    final from = Offset(box.maxWidth / 2, box.maxHeight + size.height) - at;
    return Positioned(
      key: ValueKey('memo.${g.board}.$i'),
      left: at.dx - size.width / 2,
      top: at.dy - size.height / 2,
      width: size.width,
      height: size.height,
      child: Semantics(
        button: !c.found,
        label: c.up || c.found ? c.text : gt(c.first ? 'hub_memo_card_a' : 'hub_memo_card_b', {'n': appNumber(i + 1)}),
        value: c.found ? translate('hub_memo_done') : null,
        excludeSemantics: true,
        onTap: () => _act(() => g.press(i)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _mark = -1;
            _act(() => g.press(i));
          },
          child: AnimatedBuilder(
            animation: _frame,
            builder: (context, _) {
              if (_pop && g.two == i && c.face > 0.8) _burstPair();
              final quiet = g.quiet;
              final t = Curves.easeInOutCubic.transform(c.face), d = Curves.easeOutCubic.transform(c.dealt);
              // it lifts off the table while it turns
              final lift = math.sin(t * math.pi), hop = math.sin(c.hop * math.pi);
              final angle = t < 0.5 ? t * math.pi : (t - 1) * math.pi;
              final shake = c.shake < 1 ? math.sin(c.shake * math.pi * 6) * 7 * (1 - c.shake) : 0.0;
              final body = Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0014)
                  ..rotateY(angle)
                  ..scaleByDouble(1 + 0.1 * lift * (quiet ? 0.3 : 1) + 0.12 * hop, 1 + 0.1 * lift * (quiet ? 0.3 : 1) + 0.12 * hop, 1, 1),
                child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                  t < 0.5 ? back : front,
                  if (truth || _mark == i)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.tile),
                        border: Border.all(color: truth ? _look.yes : _look.gold, width: AppSpace.xxs + AppBorder.hairline),
                      ),
                    ),
                ]),
              );
              if (quiet) return Opacity(opacity: d, child: Transform.translate(offset: Offset(shake, 0), child: body));
              return Transform.translate(
                offset: from * (1 - d) + Offset(shake, -10 * lift - 16 * hop),
                child: Transform.rotate(angle: (1 - d) * (i.isEven ? 0.7 : -0.7), child: body),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _strip() {
    final g = game;
    if (g.boards.isEmpty) return const SizedBox.shrink();
    final prompt = g.item.prompt.of(AppConfig.lang);
    if (g.phase == MemoPhase.peek || g.phase == MemoPhase.deal) return MemoStrip(look: _look, text: prompt, note: translate('hub_memo_look'));
    if (g.one < 0) return MemoStrip(look: _look, text: prompt);
    final one = g.cards[g.one], two = g.two < 0 ? null : g.cards[g.two];
    final known = g.knew && g.phase == MemoPhase.miss;
    final other = known ? g.cards[g.partner(g.one)] : two;
    return MemoStrip(
      look: _look,
      text: one.first ? one.text : (other?.text ?? ''),
      other: one.first ? (other?.text ?? '') : one.text,
      pair: true,
      state: known ? MemoState.found : (two == null ? MemoState.open : (two.found ? MemoState.found : MemoState.off)),
      note: known ? translate('hub_memo_truth') : (two == null ? translate(one.first ? 'hub_memo_find_b' : 'hub_memo_find_a') : ''),
    );
  }

  Widget _explain() => Container(
        color: _look.ink.withValues(alpha: 0.45),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppWidth.form.max * 0.8),
            child: AppPopIn(
              from: 0.9,
              child: Container(
                width: double.infinity,
                decoration: _look.card(),
                padding: const EdgeInsets.all(AppSpace.lg),
                child: QuickWhy(
                  look: _look,
                  label: game.item.prompt.of(AppConfig.lang),
                  answer: translate('hub_memo_cleared'),
                  why: game.item.explain.of(AppConfig.lang),
                  onGo: () => _act(game.go),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _outro() {
    final g = game;
    return QuickOutro(
      look: _look,
      won: !g.lost,
      icon: g.lost ? Icons.heart_broken_rounded : Icons.psychology_rounded,
      title: translate(g.lost ? 'hub_quick_lost' : 'hub_memo_won'),
      stats: [
        (icon: Icons.bolt_rounded, value: appNumber(g.points), label: translate('hub_quick_points')),
        (icon: Icons.touch_app_rounded, value: appNumber(g.turns), label: translate('hub_memo_turns')),
        (icon: Icons.local_fire_department_rounded, value: appNumber(g.best), label: translate('hub_quick_best')),
      ],
      onGo: () => _act(g.go),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The card (plain values)
// ─────────────────────────────────────────────────────────────────────────────

/// open = being read; off = it does not belong; bad = a known miss; found = it stays.
enum MemoState { open, off, bad, found }

class MemoFront extends StatelessWidget {
  const MemoFront({super.key, required this.look, required this.text, required this.accent, this.image, this.state = MemoState.open});
  final QuickLook look;
  final String text;
  final String? image;
  final Color accent;
  final MemoState state;

  @override
  Widget build(BuildContext context) {
    final found = state == MemoState.found;
    final line = switch (state) { MemoState.found => look.yes, MemoState.bad => look.bad, MemoState.off => Color.lerp(look.paper, look.ink, 0.3)!, MemoState.open => accent };
    return Container(
      decoration: look.card(fill: found ? look.tint(look.yes, 0.16) : null, edge: line, radius: AppRadius.tile),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.tile), border: Border.all(color: line, width: AppBorder.line)),
      padding: const EdgeInsets.all(AppSpace.xs),
      child: LayoutBuilder(builder: (context, box) {
        final pic = (image ?? '').isNotEmpty && box.maxHeight > 80;
        return Stack(children: [
          Positioned.fill(
            child: Column(children: [
              if (pic)
                Expanded(
                  flex: 3,
                  child: ClipRRect(borderRadius: BorderRadius.circular(AppRadius.chip), child: AppNetworkImage(url: image!, width: box.maxWidth, fit: BoxFit.cover)),
                ),
              Expanded(
                flex: 2,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: math.max(40, box.maxWidth),
                      child: QuickText(text, size: quickSize(text.length + 6, big: math.min(27, box.maxWidth * 0.22), small: 14), color: look.ink, w: FontWeight.w800, h: 1.35),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          if (found) PositionedDirectional(top: 0, end: 0, child: Icon(Icons.check_circle_rounded, size: AppIconSize.md, color: look.yes)),
        ]);
      }),
    );
  }
}

class MemoBack extends StatelessWidget {
  const MemoBack({super.key, required this.look, required this.accent, required this.first, this.dim = false});
  final QuickLook look;
  final Color accent;

  /// Which side of a pair: a star or a moon, so colour is never the only sign.
  final bool first;

  /// Its back does not fit this turn.
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final fill = dim ? Color.lerp(accent, look.ink, 0.45)! : accent;
    return Container(
      decoration: look.card(fill: fill, edge: Color.lerp(fill, look.ink, 0.4), radius: AppRadius.tile),
      padding: const EdgeInsets.all(AppSpace.xxs + AppSpace.hair),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.glyph),
          border: Border.all(color: look.paper.withValues(alpha: 0.55), width: AppBorder.strong),
        ),
        child: CustomPaint(
          painter: _BackPainter(look.paper),
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.46,
              heightFactor: 0.46,
              child: FittedBox(child: Icon(first ? Icons.star_rounded : Icons.nightlight_round, color: look.paper.withValues(alpha: dim ? 0.5 : 1))),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quiet lattice on the back of a card.
class _BackPainter extends CustomPainter {
  const _BackPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.glyph)));
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.hairline
      ..color = color.withValues(alpha: 0.2);
    const gap = AppSpace.ml;
    for (var x = -size.height; x < size.width; x += gap) {
      canvas
        ..drawLine(Offset(x, 0), Offset(x + size.height, size.height), p)
        ..drawLine(Offset(x + size.height, 0), Offset(x, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_BackPainter old) => old.color != color;
}

/// The line above the board.
class MemoStrip extends StatelessWidget {
  const MemoStrip({super.key, required this.look, required this.text, this.other = '', this.note = '', this.pair = false, this.state = MemoState.open});
  final QuickLook look;
  final String text, other, note;

  /// True: [text] and [other] are the two sides of a turn (either may still be unknown).
  final bool pair;
  final MemoState state;

  @override
  Widget build(BuildContext context) {
    final c = state == MemoState.found ? look.yes : (state == MemoState.off ? look.quiet : look.ink);
    Widget side(String s) => Expanded(
          child: s.isEmpty
              ? Center(child: Container(width: AppSpace.xxl, height: AppSpace.xs, decoration: BoxDecoration(color: look.tint(look.ink, 0.16), borderRadius: BorderRadius.circular(AppRadius.pill))))
              : QuickText(s, size: quickSize(s.length, big: 22, small: 15), color: c, w: FontWeight.w800, h: 1.35),
        );
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        decoration: look.card(radius: AppRadius.tile),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
        child: LayoutBuilder(
          builder: (context, box) => Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: math.max(box.maxWidth, 200),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (note.isNotEmpty) Text(note, textAlign: TextAlign.center, style: appText(13, w: FontWeight.w700, c: state == MemoState.found ? look.yes : look.goldInk)),
                  if (!pair)
                    QuickText(text, size: quickSize(text.length, big: 22, small: 16), color: look.ink, w: FontWeight.w800, h: 1.4)
                  else
                    Row(children: [
                      side(text),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                        child: Icon(state == MemoState.off ? Icons.link_off_rounded : Icons.link_rounded, size: AppIconSize.lg, color: c),
                      ),
                      side(other),
                    ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The line of light between two cards that belong together.
class _BeamPainter extends CustomPainter {
  _BeamPainter(this.view, Listenable frame) : super(repaint: frame);
  final MemoryMatchViewState view;
  final Paint _wide = Paint()..strokeCap = StrokeCap.round, _thin = Paint()..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final g = view.game;
    if (g.phase != MemoPhase.match || g.one < 0 || g.two < 0 || g.still || g.cards[g.two].face < 0.8) return;
    final k = ((g.clock - 0.26) / 0.6).clamp(0.0, 1.0), from = view._centre(g.one), to = view._centre(g.two);
    if (k <= 0 || k >= 1) return;
    // from the edge of the first card to the edge of the second, never across their words; then it thins out
    final d = to - from, card = view._card;
    final cut = d * math.min(0.5, math.min(d.dx == 0 ? 1.0 : card.width / 2 / d.dx.abs(), d.dy == 0 ? 1.0 : card.height / 2 / d.dy.abs()));
    final a = from + cut, b = to - cut;
    final head = Offset.lerp(a, b, Curves.easeOutCubic.transform(math.min(1, k * 2.2)))!, left = 1 - k;
    _wide
      ..strokeWidth = 18 * left
      ..color = view._look.gold.withValues(alpha: 0.4 * left);
    _thin
      ..strokeWidth = 6 * left
      ..color = view._look.paper.withValues(alpha: 0.95 * left);
    canvas
      ..drawLine(a, head, _wide)
      ..drawLine(a, head, _thin);
  }

  @override
  bool shouldRepaint(_BeamPainter old) => true;
}
