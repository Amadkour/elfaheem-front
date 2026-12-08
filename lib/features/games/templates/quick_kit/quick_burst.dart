// lib/features/games/templates/quick_kit/quick_burst.dart — the effects and the loop of the quick games (hubs E3).
//
//   QuickLoop         one ticker per game: it runs only while something moves and stands still while the round is paused
//   QuickBurst        sparks, rings and rising words ("+200"): fixed pools, nothing allocated per frame
//   QuickBurstPainter the one painter that draws them
//
// A calm round (sacred text) gets the soft ring and the words, never sparks; Reduce motion gets nothing.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show isArabicText;
import 'package:flutter_education_app/features/games/core/game_session.dart';

/// One ticker. [step] moves the game by `dt` seconds and answers whether something still moves; [wake] starts it again.
mixin QuickLoop<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  /// The round: while it is paused nothing moves.
  GameSession get session;

  bool step(double dt);

  /// True while the loop runs (a still game costs nothing).
  bool get looping => _ticker.isActive;

  bool get _held => session.paused && !session.finished;

  void wake() {
    if (!mounted || _ticker.isActive || _held) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_held || (dt > 0 && !step(dt))) _ticker.stop();
  }

  void bindLoop() => session.addListener(wake);

  void unbindLoop() {
    session.removeListener(wake);
    _ticker.dispose();
  }
}

class _Spark {
  double x = 0, y = 0, vx = 0, vy = 0, age = 1, life = 1, size = 0, spin = 0;
  Color color = Colors.transparent;
  bool star = false;
}

class _Ring {
  double x = 0, y = 0, age = 1, reach = 60;
  Color color = Colors.transparent;
}

class _Words {
  final TextPainter text = TextPainter(textAlign: TextAlign.center);
  double x = 0, y = 0, age = 1;
}

class QuickBurst extends ChangeNotifier {
  static const int sparkCap = 32, ringCap = 4, wordCap = 4;

  final List<_Spark> _sparks = [for (var i = 0; i < sparkCap; i++) _Spark()];
  final List<_Ring> _rings = [for (var i = 0; i < ringCap; i++) _Ring()];
  final List<_Words> _words = [for (var i = 0; i < wordCap; i++) _Words()];
  final math.Random _r = math.Random(7);
  int _s = 0, _ring = 0, _w = 0;

  /// [calm]: no sparks. [off]: Reduce motion, nothing at all.
  bool calm = false, off = false;

  /// What is alive now (the frame budget's count).
  int get live {
    var n = 0;
    for (final p in _sparks) {
      if (p.age < p.life) n++;
    }
    for (final r in _rings) {
      if (r.age < 1) n++;
    }
    for (final w in _words) {
      if (w.age < 1) n++;
    }
    return n;
  }

  void ring(Offset at, Color color, {double reach = 70}) {
    if (off) return;
    _rings[_ring++ % ringCap]
      ..x = at.dx
      ..y = at.dy
      ..age = 0
      ..reach = reach
      ..color = color;
  }

  /// [lean]: added to every spark's speed (a card that left to the right throws its sparks to the right).
  void sparks(Offset at, List<Color> colors, {int n = 16, double power = 1, Offset lean = Offset.zero}) {
    if (off || calm) return;
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2 + _r.nextDouble() * 0.5, v = (130 + _r.nextDouble() * 230) * power;
      _sparks[_s++ % sparkCap]
        ..x = at.dx
        ..y = at.dy
        ..vx = math.cos(a) * v + lean.dx
        ..vy = math.sin(a) * v - 90 + lean.dy
        ..age = 0
        ..life = 0.5 + _r.nextDouble() * 0.4
        ..size = 3 + _r.nextDouble() * 5
        ..spin = _r.nextDouble() * 6
        ..star = i % 3 == 0
        ..color = colors[i % colors.length];
    }
  }

  /// Words that rise from [at]. Laid out once.
  void say(Offset at, String text, {required Color color, required Color edge, double size = 28}) {
    if (off) return;
    final w = _words[_w++ % wordCap];
    w.text
      ..textDirection = isArabicText(text) ? TextDirection.rtl : TextDirection.ltr
      ..text = TextSpan(
          text: text,
          style: appText(size, w: FontWeight.w900, c: color).copyWith(shadows: [Shadow(color: edge, blurRadius: 8), Shadow(color: edge, blurRadius: 2)]))
      ..layout();
    w
      ..x = at.dx
      ..y = at.dy
      ..age = 0;
  }

  bool step(double dt) {
    var alive = false;
    for (final p in _sparks) {
      if (p.age >= p.life) continue;
      p.age += dt;
      p.vy += 620 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      alive = true;
    }
    for (final r in _rings) {
      if (r.age >= 1) continue;
      r.age += dt / 0.6;
      alive = true;
    }
    for (final w in _words) {
      if (w.age >= 1) continue;
      w.age += dt / 0.95;
      alive = true;
    }
    if (alive) notifyListeners();
    return alive;
  }

  @override
  void dispose() {
    for (final w in _words) {
      w.text.dispose();
    }
    super.dispose();
  }
}

class QuickBurstPainter extends CustomPainter {
  QuickBurstPainter(this.burst) : super(repaint: burst);
  final QuickBurst burst;
  final Paint _fill = Paint();
  final Paint _line = Paint()..style = PaintingStyle.stroke;

  static final Path _star = () {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 1.0 : 0.46, a = -math.pi / 2 + i * math.pi / 5;
      i == 0 ? p.moveTo(math.cos(a) * r, math.sin(a) * r) : p.lineTo(math.cos(a) * r, math.sin(a) * r);
    }
    return p..close();
  }();

  @override
  void paint(Canvas canvas, Size size) {
    for (final r in burst._rings) {
      if (r.age >= 1) continue;
      final left = 1 - r.age;
      _line
        ..strokeWidth = 8 * left + 1
        ..color = r.color.withValues(alpha: left * 0.8);
      canvas.drawCircle(Offset(r.x, r.y), 14 + r.reach * (1 - left * left * left), _line);
    }
    for (final p in burst._sparks) {
      if (p.age >= p.life) continue;
      final k = p.age / p.life;
      _fill.color = p.color.withValues(alpha: k < 0.6 ? 1 : (1 - k) / 0.4);
      if (p.star) {
        canvas
          ..save()
          ..translate(p.x, p.y)
          ..rotate(p.spin + p.age * 5)
          ..scale(p.size * 1.5 * (1 - k * 0.4))
          ..drawPath(_star, _fill)
          ..restore();
      } else {
        canvas.drawCircle(Offset(p.x, p.y), p.size * (1 - k * 0.5), _fill);
      }
    }
    for (final w in burst._words) {
      if (w.age >= 1) continue;
      final left = 1 - w.age, half = w.text.width / 2 + AppSpace.xs;
      final pop = w.age < 0.16 ? 0.6 + w.age / 0.16 * 0.5 : math.max(1.0, 1.26 - w.age);
      canvas
        ..save()
        ..translate(size.width < half * 2 ? size.width / 2 : w.x.clamp(half, size.width - half), w.y - 64 * (1 - left * left * left))
        // it leaves by shrinking: fading it would need a layer
        ..scale(pop * (left < 0.25 ? left / 0.25 : 1));
      w.text.paint(canvas, Offset(-w.text.width / 2, -w.text.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(QuickBurstPainter old) => old.burst != burst;
}
