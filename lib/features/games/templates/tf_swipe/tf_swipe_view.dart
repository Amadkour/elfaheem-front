// lib/features/games/templates/tf_swipe/tf_swipe_view.dart — the page of True or False (hubs E3). A deferred library:
// only tf_swipe.dart imports it.
//
//   TfSwipeView   the round: the scene, the stack (at most four cards drawn), the two answer buttons
//   SwipeFace     plain values: a card's face, the claim
//   SwipeBack     plain values: its back, the truth and why
//   SwipeStamp    plain values: صح / خطأ as a stamp
//
// Controls: swipe the card, or the two buttons, or ← / → (right is always "true", in Arabic too). Space, Enter or a tap
// goes on from a lesson. A screen reader has the two buttons and hears each claim; nothing cools while it is on.
//
// Sounds reuse the games' set: the answer's own sound is the shell's; a card armed by the finger is `tap`, a card turned
// over `flip`, a card leaving a lesson `snap`.
//
// Strings: docs/hubs/strings/new_e3.json (hub_swipe_*).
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

import 'tf_swipe_game.dart';

class TfSwipeView extends StatefulWidget {
  const TfSwipeView({super.key, required this.session, this.silent = false});
  final GameSession session;
  final bool silent;

  @override
  State<TfSwipeView> createState() => TfSwipeViewState();
}

class TfSwipeViewState extends State<TfSwipeView> with SingleTickerProviderStateMixin, QuickLoop<TfSwipeView> {
  final QuickBurst burst = QuickBurst();

  /// Ticks once a frame: the cards' poses, never their contents.
  final ValueNotifier<int> _frame = ValueNotifier(0);
  late final TfSwipeGame game = TfSwipeGame(session: session, lang: AppConfig.lang, onCue: _cue);
  late QuickLook _look;
  Offset _centre = Offset.zero;

  @override
  GameSession get session => widget.session;

  @override
  void initState() {
    super.initState();
    // the game takes the hearts, so the last miss is taught before the round ends
    session.ownLives = true;
    bindLoop();
    if (game.total == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) session.finish('done');
      });
    }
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

  void _cue(SwipeCue cue) {
    void play({GameSound? sound, GameHaptic? buzz}) => quickCue(session, sound: sound, buzz: buzz, silent: widget.silent);
    switch (cue) {
      case SwipeCue.armed:
        play(sound: GameSound.tap, buzz: GameHaptic.select);
        return;
      case SwipeCue.right:
        play(buzz: GameHaptic.light);
        final at = _centre + Offset(game.x.value + (game.said ? 1 : -1) * game.card.width * 0.3, -game.card.height * 0.1);
        // nothing is drawn over a card that leaves calmly
        if (game.calmOf(game.top!)) break;
        burst
          ..ring(at, _look.gold, reach: 60 + 14.0 * game.times)
          ..sparks(at, _look.sparks, n: 12 + 3 * game.times, lean: Offset(game.said ? 140 : -140, 0));
        if (!_look.calm) burst.say(at - const Offset(0, AppSpace.xl), '+${appNumber(game.gained)}', color: _look.gold, edge: _look.ink);
      case SwipeCue.wrong:
        play(buzz: GameHaptic.heavy);
      case SwipeCue.lesson:
        play(sound: GameSound.flip);
      case SwipeCue.next:
        play(sound: GameSound.snap);
      case SwipeCue.cooled:
      case SwipeCue.won:
      case SwipeCue.lost:
        break;
    }
    // a cue can come from inside a frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  bool _key(LogicalKeyboardKey k) {
    if (quickPress(k)) {
      _act(game.go);
      return true;
    }
    final yes = k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD;
    if (!yes && k != LogicalKeyboardKey.arrowLeft && k != LogicalKeyboardKey.keyA) return false;
    _act(() => game.press(yes));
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
      onKey: _key,
      behind: _look.calm ? null : CustomPaint(painter: _SidesPainter(g, _look, _frame), size: Size.infinite),
      builder: (context, box) {
        if (g.phase == SwipePhase.outro) return _outro();
        final beside = box.maxWidth >= kGamePhoneWidth || (box.maxWidth > box.maxHeight && box.maxWidth >= 480);
        const status = AppSpace.xxl, buttons = AppTouch.primary + AppSpace.xl, peek = AppSpace.lg + AppSpace.xs;
        final w = math.min(box.maxWidth - (beside ? 2 * (AppDashSize.disc + AppSpace.xxxl) : AppSpace.xxl), AppWidth.form.max * 0.78);
        final h = math.min(box.maxHeight - status - peek - (beside ? AppSpace.lg : buttons), math.min(w * 1.25, 460.0));
        g
          ..field = box.biggest
          ..card = Size(w, math.max(h, 120));
        final free = box.maxHeight - status - peek - (beside ? AppSpace.lg : buttons) - g.card.height;
        _centre = Offset(box.maxWidth / 2, status + math.max(0, free) / 2 + g.card.height / 2);
        final no = _Answer(key: const ValueKey('swipe.no'), yes: false, look: _look, big: beside, frame: _frame, lean: () => -g.lean, onTap: () => _act(() => g.press(false)));
        final yes = _Answer(key: const ValueKey('swipe.yes'), yes: true, look: _look, big: beside, frame: _frame, lean: () => g.lean, onTap: () => _act(() => g.press(true)));
        final asking = g.phase == SwipePhase.ask || g.phase == SwipePhase.hold || g.phase == SwipePhase.stamp;
        Widget shown(Widget child) => IgnorePointer(
              ignoring: !asking,
              child: ExcludeSemantics(
                excluding: !asking,
                child: AnimatedOpacity(opacity: asking ? 1 : 0.25, duration: AppMotion.of(context).fast, child: child),
              ),
            );
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(
            top: 0,
            left: AppSpace.md,
            right: AppSpace.md,
            height: status,
            child: Center(child: QuickStatus(look: _look, points: g.points, run: g.run, times: g.times, heat: _look.calm ? null : g.heat)),
          ),
          if (beside) ...[
            Positioned(left: _centre.dx - w / 2 - AppDashSize.disc - AppSpace.xl, top: _centre.dy - AppTouch.primary, child: shown(no)),
            Positioned(left: _centre.dx + w / 2 + AppSpace.xl, top: _centre.dy - AppTouch.primary, child: shown(yes)),
          ] else
            Positioned(
              left: AppSpace.md,
              right: AppSpace.md,
              bottom: AppSpace.md,
              // left is false and right is true on the screen, whatever the language
              child: shown(Row(textDirection: TextDirection.ltr, children: [Expanded(child: no), const SizedBox(width: AppSpace.sm), Expanded(child: yes)])),
            ),
          // over the buttons: a card that leans covers them, never the other way round
          ..._cards(),
        ]);
      },
    );
  }

  /// At most four cards: two that wait, the one in play, the one that leaves. Each keeps its element as it moves up, so
  /// its text is laid out once.
  List<Widget> _cards() {
    final g = game, size = g.card;
    Widget at(QuickTurn t, Widget Function(BuildContext context, Widget face) pose, {bool back = false}) {
      final it = g.itemOf(t);
      final face = RepaintBoundary(
        child: back
            ? SwipeBack(look: _look, claim: it.prompt.of(AppConfig.lang), truth: g.truthOf(t), why: it.explain.of(AppConfig.lang), comesBack: g.comesBack, onGo: () => _act(g.go))
            : SwipeFace(look: _look, claim: it.prompt.of(AppConfig.lang), image: it.media.image, accent: _look.accents[t.item % _look.accents.length], again: t.again, ink: (text) => _ink(t, text)),
      );
      return Positioned(
        key: ValueKey('card.${t.serial}'),
        left: _centre.dx - size.width / 2,
        top: _centre.dy - size.height / 2,
        width: size.width,
        height: size.height,
        child: AnimatedBuilder(animation: _frame, builder: (context, child) => pose(context, child!), child: face),
      );
    }

    Widget waiting(QuickTurn t, int depth) => at(t, (_, face) {
          // the stack comes up a little while the top card leans away, and all the way once it has gone
          final up = depth - g.rise.value.clamp(0.0, 1.15) + 1 - g.lean.abs() * 0.3;
          return Transform.translate(
            offset: Offset(0, AppSpace.sm * up),
            child: Transform.scale(scale: 1 - 0.05 * up, alignment: Alignment.bottomCenter, child: ExcludeSemantics(child: face)),
          );
        });

    final t = g.top, out = g.gone;
    final calm = t != null && g.calmOf(t);
    return [
      for (var n = 1; n >= 0; n--)
        if (g.under(n) != null && !g.lost) waiting(g.under(n)!, n + 1),
      if (out != null && g.leave == SwipeLeave.tuck) at(out, _leaving, back: true),
      if (t != null)
        at(
          t,
          (_, face) => Transform.translate(
            offset: Offset(g.x.value, g.y.value + AppSpace.sm * (1 - g.rise.value)),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..rotateZ(g.angle)
                ..rotateY(_turnAngle(g.turn))
                // it grows from its foot, as it did while it waited
                ..translateByDouble(0, size.height * 0.025 * (1 - g.rise.value), 0, 1)
                ..scaleByDouble(0.95 + 0.05 * g.rise.value, 0.95 + 0.05 * g.rise.value, 1, 1),
              child: GestureDetector(
                key: const ValueKey('swipe.top'),
                onPanStart: (d) => _act(() => g.grab(d.localPosition.dy / size.height)),
                onPanUpdate: (d) {
                  g.drag(d.delta.dx, d.delta.dy);
                  _frame.value++;
                },
                onPanEnd: (d) => _act(() => g.release(d.velocity.pixelsPerSecond.dx, d.velocity.pixelsPerSecond.dy)),
                onPanCancel: () => _act(() => g.release(0, 0)),
                onTap: g.phase == SwipePhase.lesson ? () => _act(g.go) : null,
                child: Stack(fit: StackFit.expand, children: [
                  face,
                  if (g.phase != SwipePhase.lesson && g.turn < 0.5) _stamps(g.phase == SwipePhase.wrong ? (g.said ? 1 : -1) : g.lean, calm),
                ]),
              ),
            ),
          ),
          back: g.turn >= 0.5,
        ),
      if (out != null && g.leave != SwipeLeave.tuck) at(out, _leaving),
    ];
  }

  /// 0..1 of a calm leave.
  double get _slid => Curves.easeInOutCubic.transform((game.gAge / 0.42).clamp(0.0, 1.0));

  /// While a card fades away calmly, the words of the next one wait: two texts never show through each other.
  Widget _ink(QuickTurn t, Widget text) => AnimatedBuilder(
        animation: _frame,
        builder: (_, child) {
          final wait = game.gone != null && game.leave == SwipeLeave.slide && t.serial != game.gone!.serial;
          return Opacity(opacity: wait ? ((_slid - 0.8) / 0.2).clamp(0.0, 1.0) : 1, child: child);
        },
        child: text,
      );

  /// The card's turn around its upright axis: the face goes to a quarter turn, the back comes from the other one, so
  /// neither is ever mirrored.
  double _turnAngle(double t) => t < 0.5 ? t * math.pi : (t - 1) * math.pi;

  Widget _leaving(BuildContext context, Widget face) {
    final g = game;
    final still = ExcludeSemantics(child: IgnorePointer(child: face));
    switch (g.leave) {
      case SwipeLeave.fly:
        return Transform.translate(
          offset: Offset(g.gx, g.gy),
          child: Transform.rotate(angle: g.gr, child: Stack(fit: StackFit.expand, children: [still, _stamps(g.said ? 1 : -1, false)])),
        );
      case SwipeLeave.slide:
        final k = _slid;
        return Transform.translate(
          offset: Offset(g.gx + (g.said ? 1 : -1) * g.card.width * 0.35 * k, 0),
          child: Opacity(opacity: (1 - k / 0.8).clamp(0.0, 1.0), child: still),
        );
      case SwipeLeave.tuck:
        final k = Curves.easeOutCubic.transform((g.gAge / 0.28).clamp(0.0, 1.0));
        return Transform.translate(
          offset: Offset(0, AppSpace.xl * k),
          child: Transform.scale(scale: 1 - 0.14 * k, child: Opacity(opacity: 1 - k, child: still)),
        );
    }
  }

  Widget _stamps(double lean, bool calm) {
    final k = lean.abs();
    if (k < 0.08) return const SizedBox.shrink();
    final yes = lean > 0;
    // it lands: large and faint far from the answer, full size once the card would go
    return Align(
      alignment: Alignment(yes ? -0.82 : 0.82, -0.9),
      child: Transform.rotate(
        angle: calm ? 0 : (yes ? -0.2 : 0.2),
        child: Transform.scale(
          scale: calm || game.still ? 1 : 1.5 - 0.5 * k,
          child: Opacity(opacity: math.min(1, k * 1.15), child: SwipeStamp(yes: yes, look: _look)),
        ),
      ),
    );
  }

  Widget _outro() {
    final g = game, all = g.hits + g.misses;
    return QuickOutro(
      look: _look,
      won: !g.lost,
      icon: g.lost ? Icons.heart_broken_rounded : (g.misses == 0 ? Icons.workspace_premium_rounded : Icons.style_rounded),
      title: translate(g.lost ? 'hub_quick_lost' : (g.misses == 0 ? 'hub_swipe_perfect' : 'hub_swipe_won')),
      stats: [
        (icon: Icons.bolt_rounded, value: appNumber(g.points), label: translate('hub_quick_points')),
        (icon: Icons.gps_fixed_rounded, value: appDigits('${all == 0 ? 0 : (g.hits * 100 / all).round()}%'), label: translate('hub_quick_accuracy')),
        (icon: Icons.local_fire_department_rounded, value: appNumber(g.best), label: translate('hub_quick_best')),
      ],
      onGo: () => _act(g.go),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The card (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class SwipeFace extends StatelessWidget {
  const SwipeFace({super.key, required this.look, required this.claim, required this.accent, this.image, this.again = false, this.ink});
  final QuickLook look;
  final String claim;
  final Color accent;
  final String? image;

  /// The card is back after a miss.
  final bool again;

  /// Wraps the card's words (to hold them back for a moment).
  final Widget Function(Widget text)? ink;

  Widget _words(Widget text) => ink?.call(text) ?? text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          decoration: look.card(),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(builder: (context, box) {
            final band = (box.maxHeight * 0.2).clamp(AppTouch.min, AppDashSize.ring + AppSpace.xs);
            final pic = (image ?? '').isNotEmpty && box.maxHeight > 280;
            return Column(children: [
              SizedBox(
                height: band,
                width: double.infinity,
                child: CustomPaint(
                  painter: _BandPainter(accent, look.paper),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _words(Row(mainAxisSize: MainAxisSize.min, children: [
                          if (again) ...[Icon(Icons.replay_rounded, size: AppIconSize.md, color: look.paper), const SizedBox(width: AppSpace.xs)],
                          Text(translate(again ? 'hub_swipe_again' : 'hub_swipe_ask'), style: appText(17, w: FontWeight.w800, c: look.paper)),
                        ])),
                      ),
                    ),
                  ),
                ),
              ),
              if (pic)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    child: AppNetworkImage(url: image!, width: box.maxWidth * 0.6, height: box.maxHeight * 0.28, fit: BoxFit.cover),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.ml, vertical: AppSpace.sm),
                  // a long claim is set smaller, never cut
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: math.max(0, box.maxWidth - 2 * AppSpace.ml),
                        child: _words(QuickText(claim, size: quickSize(claim.length, big: 34, small: 21), color: look.ink, w: FontWeight.w800, h: 1.55)),
                      ),
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      );
}

class SwipeBack extends StatelessWidget {
  const SwipeBack({super.key, required this.look, required this.claim, required this.truth, this.why = '', this.comesBack = false, this.onGo});
  final QuickLook look;
  final String claim, why;
  final bool truth, comesBack;
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) => Container(
        decoration: look.card(),
        padding: const EdgeInsets.all(AppSpace.ml),
        child: LayoutBuilder(
          builder: (context, box) => Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: math.max(box.maxWidth, 220),
                child: QuickWhy(
                  look: look,
                  title: claim,
                  label: translate('hub_swipe_truth'),
                  answer: translate(truth ? 'hub_swipe_is_true' : 'hub_swipe_is_false'),
                  answerColor: truth ? look.yes : look.no,
                  why: why,
                  back: comesBack,
                  onGo: onGo,
                ),
              ),
            ),
          ),
        ),
      );
}

class SwipeStamp extends StatelessWidget {
  const SwipeStamp({super.key, required this.yes, required this.look});
  final bool yes;
  final QuickLook look;

  @override
  Widget build(BuildContext context) {
    final c = yes ? look.yes : look.no;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xxs),
        decoration: BoxDecoration(
          color: look.paper,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: c, width: AppSpace.xxs),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(yes ? Icons.check_rounded : Icons.close_rounded, size: AppIconSize.xl, color: c),
            const SizedBox(width: AppSpace.xxs),
            Text(translate(yes ? 'hub_quick_true' : 'hub_quick_false'), style: appText(32, w: FontWeight.w900, c: c, h: 1.3)),
          ]),
        ),
      ),
    );
  }
}

/// One of the two answers. It swells and fills as the card leans its way.
class _Answer extends StatelessWidget {
  const _Answer({super.key, required this.yes, required this.look, required this.big, required this.frame, required this.lean, required this.onTap});
  final bool yes, big;
  final QuickLook look;
  final Listenable frame;
  final double Function() lean;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = yes ? look.yes : look.no;
    final icon = Icon(yes ? Icons.check_rounded : Icons.close_rounded, size: big ? AppIconSize.hero : AppIconSize.xl, color: look.paper);
    final text = Text(translate(yes ? 'hub_quick_true' : 'hub_quick_false'), maxLines: 1, style: appText(19, w: FontWeight.w900, c: big ? look.theme.onSky : look.paper));
    final edge = [BoxShadow(color: Color.lerp(c, look.ink, 0.45)!, offset: const Offset(0, AppSpace.xxs + AppSpace.hair))];
    return Semantics(
      button: true,
      label: translate(yes ? 'hub_quick_true' : 'hub_quick_false'),
      excludeSemantics: true,
      onTap: onTap,
      child: AppPressScale(
        scale: 0.94,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedBuilder(
            animation: frame,
            builder: (_, child) => Transform.scale(scale: 1 + 0.1 * lean().clamp(0.0, 1.0), child: child),
            child: big
                ? SizedBox(
                    width: AppDashSize.disc,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: AppDashSize.disc,
                        height: AppDashSize.disc,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: c, border: Border.all(color: look.paper, width: AppBorder.line), boxShadow: edge),
                        child: icon,
                      ),
                      const SizedBox(height: AppSpace.sm),
                      FittedBox(fit: BoxFit.scaleDown, child: text),
                    ]),
                  )
                : Container(
                    height: AppTouch.primary + AppSpace.xs,
                    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(AppRadius.pill), border: Border.all(color: look.paper, width: AppBorder.focus), boxShadow: edge),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(textDirection: yes ? TextDirection.rtl : TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
                        const SizedBox(width: AppSpace.md),
                        icon,
                        const SizedBox(width: AppSpace.xs),
                        text,
                        const SizedBox(width: AppSpace.md),
                      ]),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The coloured head of a card: the accent with two large quiet circles.
class _BandPainter extends CustomPainter {
  const _BandPainter(this.color, this.light);
  final Color color, light;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = color);
    final p = Paint()..color = light.withValues(alpha: 0.13);
    canvas
      ..drawCircle(Offset(size.width * 0.1, size.height * 0.1), size.height * 0.75, p)
      ..drawCircle(Offset(size.width * 0.93, size.height), size.height * 0.6, p);
  }

  @override
  bool shouldRepaint(_BandPainter old) => old.color != color || old.light != light;
}

/// The two sides of the scene light up as the card leans to an answer.
class _SidesPainter extends CustomPainter {
  _SidesPainter(this.game, this.look, Listenable frame) : super(repaint: frame);
  final TfSwipeGame game;
  final QuickLook look;
  final Paint _p = Paint();
  Size _size = Size.zero;
  Shader? _yes, _no;

  @override
  void paint(Canvas canvas, Size size) {
    final l = game.lean;
    if (l.abs() < 0.04) return;
    final w = math.max(size.width * 0.34, 140.0);
    if (size != _size) {
      _size = size;
      Shader side(Color c, bool right) => LinearGradient(
            begin: right ? Alignment.centerRight : Alignment.centerLeft,
            end: right ? Alignment.centerLeft : Alignment.centerRight,
            colors: [c, c.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(right ? size.width - w : 0, 0, w, size.height));
      _yes = side(look.yes, true);
      _no = side(look.no, false);
    }
    _p
      ..shader = l > 0 ? _yes : _no
      ..color = look.ink.withValues(alpha: l.abs());
    canvas.drawRect(Rect.fromLTWH(l > 0 ? size.width - w : 0, 0, w, size.height), _p);
  }

  @override
  bool shouldRepaint(_SidesPainter old) => old.look != look || old.game != game;
}
