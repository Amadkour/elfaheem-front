// lib/features/games/shell/game_scene.dart — the painted scene around a game and its chrome (v11 S9, design
// Stu2Games `.gm-scene`, refs student/109–116):
//
//   gameSceneTheme       `sea | night | garden | sand` (the server's `theme`) as the AgeTheme that paints it:
//                        sea = kids, night = teen, garden = the calm variant, sand = adult (age_theme.dart)
//   GameSceneBackdrop    the sky gradient, the night's stars and the two waves, with a child on top; used by the
//                        result screen and by the classic header band (the templates paint their own sky with the same
//                        palette: core/game_art.dart)
//   GameHudPill          one dark-glass pill of the play HUD (pause, round, score, lives, hint): white text on the
//                        glass, whatever the sky
//   GameHudProgress      the HUD's thin progress bar (gold to orange)
//   GameToast            the answer feedback: a green "Right!" pill, a white "Not quite" pill, popping in
//
// The painted colours come from the AgeTheme palette (the games' own art colours, age_theme.dart); text and icons
// that sit on the glass use the palette's paper. Nothing here reads a hex.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_keys.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';

/// The AgeTheme that paints the server's game theme [key] (null / unknown = sea, the design's default scene).
AgeTheme gameSceneTheme(String? key, {bool dark = false}) => switch (key) {
      'night' => AgeTheme.build(GameAge.teen),
      'garden' => AgeTheme.build(GameAge.adult, calm: true),
      'sand' => AgeTheme.build(GameAge.adult, night: dark),
      _ => AgeTheme.build(GameAge.kids, night: dark),
    };

/// A translated game string with `{name}` slots filled from [vars] (keys `s9_*`, polite فصحى in the sidecar).
String gt(String key, [Map<String, Object> vars = const {}]) {
  var out = key.tr;
  vars.forEach((k, v) => out = out.replaceAll('{$k}', '$v'));
  return out;
}

/// A window narrower than this is a phone: the HUD pills shrink (36) and the progress wraps under them.
const double kGamePhoneWidth = 760;

/// The pill height (the design: 42, 36 on a phone).
double gameHudPillHeight(double width) => width < kGamePhoneWidth ? 36 : 42;

// ─────────────────────────────────────────────────────────────────────────────
//  The scene
// ─────────────────────────────────────────────────────────────────────────────

/// The sky, the stars of a night sky and the two waves, under [child]. The waves are static (no decorative loop).
class GameSceneBackdrop extends StatelessWidget {
  const GameSceneBackdrop({super.key, required this.theme, required this.child, this.waves = true});

  final AgeTheme theme;
  final Widget child;

  /// False: the band of a header, no waves.
  final bool waves;

  @override
  Widget build(BuildContext context) {
    final p = theme.palette;
    return DecoratedBox(
      key: const ValueKey('games.scene'),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.skyTop, p.skyMid, p.skyBottom], stops: const [0, 0.45, 1]),
      ),
      child: Stack(children: [
        if (theme.night || theme.age == GameAge.teen) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _TwinklePainter(p.paper)))),
        if (waves) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _WavesPainter(back: p.far, front: p.near)))),
        child,
      ]),
    );
  }
}

/// 24 still stars (the design's `twinkle` list: x = j·37 mod 100 %, y = j·23 mod 60 %).
class _TwinklePainter extends CustomPainter {
  const _TwinklePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (var j = 0; j < 24; j++) {
      final x = (j * 37 % 100) / 100 * size.width;
      final y = (j * 23 % 60) / 100 * size.height;
      canvas.drawCircle(Offset(x, y), 1.5, Paint()..color = color.withValues(alpha: j % 3 == 0 ? 0.45 : 0.9));
    }
  }

  @override
  bool shouldRepaint(_TwinklePainter old) => old.color != color;
}

/// The design's two waves (viewBox 1400 × 150, stretched over 140 % of the width, 150 high at the bottom).
class _WavesPainter extends CustomPainter {
  const _WavesPainter({required this.back, required this.front});
  final Color back, front;

  Path _wave(double sx, double sy, double dx, double y0, List<double> c) {
    // the design's `M0 y0 C 175 a 350 b 525 y0 S 875 a2 1050 y0 S 1400 b2 1400 y0 V150 H0z`, scaled
    double x(double v) => dx + v * sx;
    double y(double v) => v * sy;
    return Path()
      ..moveTo(x(0), y(y0))
      ..cubicTo(x(175), y(c[0]), x(350), y(c[1]), x(525), y(y0))
      ..cubicTo(x(700), y(2 * y0 - c[1]), x(875), y(c[0]), x(1050), y(y0))
      ..cubicTo(x(1225), y(2 * y0 - c[0]), x(1400), y(c[1]), x(1400), y(y0))
      ..lineTo(x(1400), y(150))
      ..lineTo(x(0), y(150))
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    const h = 150.0;
    final top = size.height - h;
    canvas.save();
    canvas.translate(0, top);
    final sx = size.width * 1.4 / 1400;
    final dx = -size.width * 0.2;
    canvas.drawPath(_wave(sx, 1, dx, 60, [20, 100]), Paint()..color = back.withValues(alpha: 0.6));
    canvas.drawPath(_wave(sx, 1, dx, 90, [50, 130]), Paint()..color = front);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WavesPainter old) => old.back != back || old.front != front;
}

// ─────────────────────────────────────────────────────────────────────────────
//  The HUD
// ─────────────────────────────────────────────────────────────────────────────

/// One pill of the HUD: dark glass (the palette's ink at .32, a paper hairline at .25), paper text. [onTap] = a button;
/// [icon] true = a round icon-only pill (pause, sound). Keep [child] a short run (an icon, a number).
class GameHudPill extends StatelessWidget {
  const GameHudPill({super.key, required this.theme, required this.child, this.onTap, this.icon = false, this.semantics, this.tint});

  final AgeTheme theme;
  final Widget child;
  final VoidCallback? onTap;
  final bool icon;
  final String? semantics;

  /// The text and icon colour (default: the palette's paper).
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final p = theme.palette;
    final h = gameHudPillHeight(MediaQuery.sizeOf(context).width);
    final fg = tint ?? p.paper;
    final pill = Container(
      height: h,
      constraints: icon ? BoxConstraints.tightFor(width: h) : null,
      padding: icon ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.ink.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: p.paper.withValues(alpha: 0.25), width: AppBorder.hairline),
      ),
      child: DefaultTextStyle.merge(
        style: appText(h < 40 ? 12.5 : 14, w: FontWeight.w700, c: fg),
        child: IconTheme.merge(data: IconThemeData(color: fg, size: AppIconSize.md), child: child),
      ),
    );
    if (onTap == null) return Semantics(label: semantics, container: semantics != null, child: pill);
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: semantics != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: StageFocus(onTap: onTap, release: true, radius: h / 2, child: pill),
      ),
    );
  }
}

/// The HUD's progress bar: a 14 px track of dark glass with a gold-to-orange fill from the start edge.
class GameHudProgress extends StatelessWidget {
  const GameHudProgress({super.key, required this.theme, required this.value});

  final AgeTheme theme;
  final double value;

  @override
  Widget build(BuildContext context) {
    final p = theme.palette;
    return Container(
      key: const ValueKey('games.hud.progress'),
      height: 14,
      decoration: BoxDecoration(
        color: p.ink.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: p.paper.withValues(alpha: 0.30), width: AppBorder.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: AppFill(
        value: value.clamp(0.0, 1.0),
        duration: AppMotion.of(context).slow,
        builder: (context, v) => FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: v,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.chip),
              gradient: LinearGradient(colors: [p.accent2, Color.lerp(p.accent2, context.colors.kit.hotA, 0.6)!]),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The answer feedback
// ─────────────────────────────────────────────────────────────────────────────

/// "Right! +10 points" (green) or "Not quite, try again" (white): a pill that pops in over the field.
class GameToast extends StatelessWidget {
  const GameToast({super.key, required this.ok, required this.text, this.compact = false});

  final bool ok;
  final String text;

  /// A small one (the classic header's row): the type 14, the padding 16 / 8.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = ok ? c.success : c.cardBg;
    final ink = ok ? c.onHero : c.danger;
    return AppPopIn(
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          key: ValueKey(ok ? 'games.toast.ok' : 'games.toast.no'),
          padding: EdgeInsets.symmetric(horizontal: compact ? AppSpace.md : AppSpace.lg, vertical: compact ? AppSpace.xs : AppSpace.sm),
          decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(compact ? AppRadius.control : AppRadius.cardWide)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: compact ? AppIconSize.md : AppIconSize.lg + 2, color: ink),
            const SizedBox(width: AppSpace.xs + AppSpace.hair),
            Flexible(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(compact ? 14 : 22, w: FontWeight.w700, c: ink))),
          ]),
        ),
      ),
    );
  }
}
