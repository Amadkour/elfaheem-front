// lib/features/games/bases/runner_art.dart — the vehicles and trails of the lane runner (v5 G2, review finding 6).
//
//   RunnerVehicle / RunnerTrail   what the wardrobe's `vehicle` and `trail` slots mean on the road. A key the app does
//                                 not know (an admin-added cosmetic) gets the hover pod / the sparks, never nothing.
//   paintRunnerCar                the REAR view of a car in a 100 x 80 box: the picture the game caches per mood and the
//                                 wardrobe's showroom draws large
//   paintRunnerRocket             the rocket of Space Rocket in an 80 x 130 box, with the same variants
//   RunnerTrailArt                the trail behind a vehicle, drawn every frame with reused paints and paths
//   RunnerGarage                  what the learner wears, remembered for the games that draw it (one request, then the
//                                 wardrobe keeps it fresh)
//
// Every colour comes from the GamePalette (D-1806): no raw colour here.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';

enum RunnerVehicle { classic, racer, rocket, pod }

enum RunnerTrail { none, stars, comet, sparks }

RunnerVehicle runnerVehicleOf(String? key) => switch (key) {
      null || '' => RunnerVehicle.classic,
      'vehicle_racer' => RunnerVehicle.racer,
      'vehicle_rocket' => RunnerVehicle.rocket,
      _ => RunnerVehicle.pod,
    };

RunnerTrail runnerTrailOf(String? key) => switch (key) {
      null || '' => RunnerTrail.none,
      'trail_stars' => RunnerTrail.stars,
      'trail_comet' => RunnerTrail.comet,
      _ => RunnerTrail.sparks,
    };

RRect _rr(double l, double t, double w, double h, double r) => RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));

Paint _fillOf(Color c) => Paint()..color = c;

Paint _vertical(double y0, double y1, List<Color> colors, [List<double>? stops]) =>
    Paint()..shader = ui.Gradient.linear(Offset(0, y0), Offset(0, y1), colors, stops);

void _driverIn(Canvas c, Path window, ui.Picture? driver, {double dx = 24, double dy = -2, double scale = 0.52}) {
  if (driver == null) return;
  c.save();
  c.clipPath(window);
  c.translate(dx, dy);
  c.scale(scale);
  c.drawPicture(driver);
  c.restore();
}

/// The rear view of [vehicle] in a 100 x 80 box, wheels on y = 80. [driver] is a 100 x 100 picture of the character,
/// seen through the rear window. Called once per cached picture (it allocates its own paints).
void paintRunnerCar(Canvas c, GamePalette p, RunnerVehicle vehicle, {double outline = 0, ui.Picture? driver}) {
  final glass = Color.lerp(p.skyTop, p.ink, 0.55)!;
  final tyre = Color.lerp(p.ink, p.paper, 0.06)!;
  final lamp = Color.lerp(p.gold, p.accent2, 0.35)!;
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6 * outline
    ..color = p.ink;
  void edge(RRect r) {
    if (outline > 0.4) c.drawRRect(r, line);
  }

  void wheels(double x0, double x1, double w, double top) {
    for (final x in [x0, x1]) {
      c.drawRRect(_rr(x, top, w, 80 - top, 5), _fillOf(tyre));
      c.drawRRect(_rr(x + w * 0.2, top + 3, w * 0.6, 3, 1.5), _fillOf(p.paper.withValues(alpha: 0.14)));
    }
  }

  switch (vehicle) {
    case RunnerVehicle.classic:
      final body = Color.lerp(p.accent, p.ink, 0.05)!;
      final dark = Color.lerp(p.accent, p.ink, 0.45)!;
      wheels(4, 78, 18, 56);
      final cabin = Path()
        ..moveTo(22, 40)
        ..lineTo(29, 8)
        ..quadraticBezierTo(50, 2, 71, 8)
        ..lineTo(78, 40)
        ..close();
      c.drawPath(cabin, _vertical(4, 40, [Color.lerp(body, p.paper, 0.25)!, body]));
      final win = Path()
        ..moveTo(27, 36)
        ..lineTo(33, 12)
        ..quadraticBezierTo(50, 8, 67, 12)
        ..lineTo(73, 36)
        ..close();
      c.drawPath(win, _fillOf(glass));
      _driverIn(c, win, driver);
      c.drawPath(win, Paint()..shader = ui.Gradient.linear(const Offset(27, 12), const Offset(73, 36), [p.paper.withValues(alpha: 0.24), p.paper.withValues(alpha: 0)]));
      // side mirrors
      for (final x in [15.0, 78.0]) {
        c.drawRRect(_rr(x, 30, 7, 5, 2), _fillOf(dark));
      }
      final lower = _rr(6, 36, 88, 38, 12);
      c.drawRRect(lower, _vertical(36, 74, [Color.lerp(body, p.paper, 0.2)!, body, dark], [0, 0.45, 1]));
      c.drawRRect(_rr(10, 38, 80, 4, 2), _fillOf(p.paper.withValues(alpha: 0.3)));
      for (final x in [12.0, 70.0]) {
        c.drawRRect(_rr(x, 46, 18, 9, 3.5), _fillOf(lamp));
        c.drawRRect(_rr(x + 2, 47.5, 9, 2.5, 1.2), _fillOf(p.paper.withValues(alpha: 0.6)));
      }
      c.drawRRect(_rr(36, 54, 28, 11, 2.5), _fillOf(p.paper));
      c.drawRect(const Rect.fromLTWH(36, 54, 28, 3), _fillOf(p.accent2));
      c.drawRRect(_rr(10, 68, 80, 6, 3), _fillOf(dark));
      edge(lower);

    case RunnerVehicle.racer:
      final body = Color.lerp(p.accent2, p.ink, 0.06)!;
      final dark = Color.lerp(p.accent2, p.ink, 0.5)!;
      final wing = Color.lerp(p.ink, p.accent2, 0.18)!;
      wheels(0, 78, 22, 52);
      // the spoiler: two posts and a wing with end plates
      for (final x in [25.0, 71.0]) {
        c.drawRRect(_rr(x, 16, 4, 28, 1.5), _fillOf(wing));
      }
      c.drawRRect(_rr(8, 10, 84, 9, 4), _fillOf(wing));
      c.drawRRect(_rr(8, 10, 84, 3, 1.5), _fillOf(p.paper.withValues(alpha: 0.22)));
      for (final x in [6.0, 88.0]) {
        c.drawRRect(_rr(x, 6, 6, 17, 2.5), _fillOf(p.gold));
      }
      final cabin = Path()
        ..moveTo(28, 44)
        ..lineTo(36, 22)
        ..quadraticBezierTo(50, 17, 64, 22)
        ..lineTo(72, 44)
        ..close();
      c.drawPath(cabin, _vertical(18, 44, [Color.lerp(body, p.paper, 0.3)!, body]));
      final win = Path()
        ..moveTo(33, 41)
        ..lineTo(39, 25)
        ..quadraticBezierTo(50, 21.5, 61, 25)
        ..lineTo(67, 41)
        ..close();
      c.drawPath(win, _fillOf(glass));
      _driverIn(c, win, driver, dx: 29, dy: 12, scale: 0.42);
      final lower = _rr(3, 40, 94, 31, 13);
      c.drawRRect(lower, _vertical(40, 71, [Color.lerp(body, p.paper, 0.24)!, body, dark], [0, 0.5, 1]));
      // two racing stripes over the tail
      c.save();
      c.clipRRect(lower);
      for (final x in [43.0, 52.0]) {
        c.drawRect(Rect.fromLTWH(x, 40, 5, 31), _fillOf(p.paper.withValues(alpha: 0.9)));
      }
      c.restore();
      // one light bar across the tail, in the other accent so it shows on the paint
      c.drawRRect(_rr(10, 46, 80, 5.5, 2.75), _fillOf(Color.lerp(p.accent, p.ink, 0.1)!));
      c.drawRRect(_rr(14, 47.2, 30, 1.8, 0.9), _fillOf(p.paper.withValues(alpha: 0.65)));
      c.drawRRect(_rr(14, 60, 72, 9, 3), _fillOf(dark));
      for (final x in [38.0, 62.0]) {
        c.drawCircle(Offset(x, 64.5), 4.2, _fillOf(Color.lerp(p.paper, p.ink, 0.35)!));
        c.drawCircle(Offset(x, 64.5), 2.6, _fillOf(p.ink));
      }
      edge(lower);

    case RunnerVehicle.rocket:
      final shell = Color.lerp(p.paper, p.skyTop, 0.12)!;
      final shade = Color.lerp(p.paper, p.ink, 0.34)!;
      wheels(8, 78, 14, 60);
      // tail fins
      for (final s in [-1.0, 1.0]) {
        final fin = Path()
          ..moveTo(50 + s * 34, 40)
          ..lineTo(50 + s * 49, 22)
          ..lineTo(50 + s * 46, 56)
          ..lineTo(50 + s * 36, 60)
          ..close();
        c.drawPath(fin, _fillOf(p.accent));
      }
      c.drawPath(
          Path()
            ..moveTo(46, 16)
            ..lineTo(50, 0)
            ..lineTo(54, 16)
            ..close(),
          _fillOf(p.accent));
      final dome = Path()..addOval(const Rect.fromLTWH(29, 8, 42, 38));
      c.drawPath(dome, _fillOf(glass));
      _driverIn(c, dome, driver, dx: 26, dy: 0, scale: 0.48);
      c.drawPath(dome, Paint()..shader = ui.Gradient.linear(const Offset(30, 10), const Offset(66, 40), [p.paper.withValues(alpha: 0.3), p.paper.withValues(alpha: 0)]));
      final lower = _rr(8, 32, 84, 40, 19);
      c.drawRRect(lower, _vertical(32, 72, [shell, shell, shade], [0, 0.45, 1]));
      c.save();
      c.clipRRect(lower);
      c.drawRect(const Rect.fromLTWH(8, 37, 84, 5), _fillOf(p.accent));
      c.restore();
      // the engine: a ring and a hot core
      c.drawCircle(const Offset(50, 56), 14, _fillOf(Color.lerp(p.ink, p.paper, 0.22)!));
      c.drawCircle(const Offset(50, 56), 10.5, Paint()..shader = ui.Gradient.radial(const Offset(50, 56), 10.5, [p.paper, p.gold, p.accent2], [0, 0.55, 1]));
      for (final x in [20.0, 80.0]) {
        c.drawCircle(Offset(x, 52), 3.4, _fillOf(lamp));
      }
      edge(lower);

    case RunnerVehicle.pod:
      // no wheels: it floats on a pad of light
      c.drawOval(const Rect.fromLTWH(12, 68, 76, 11), _fillOf(p.glow.withValues(alpha: 0.5)));
      c.drawOval(const Rect.fromLTWH(26, 71, 48, 6), _fillOf(p.paper.withValues(alpha: 0.6)));
      final dome = Path()..addOval(const Rect.fromLTWH(28, 6, 44, 40));
      c.drawPath(dome, _fillOf(glass));
      _driverIn(c, dome, driver, dx: 26, dy: -2, scale: 0.48);
      c.drawPath(dome, Paint()..shader = ui.Gradient.linear(const Offset(30, 8), const Offset(66, 40), [p.paper.withValues(alpha: 0.3), p.paper.withValues(alpha: 0)]));
      final hull = Path()..addOval(const Rect.fromLTWH(5, 30, 90, 38));
      c.drawPath(hull, Paint()..shader = ui.Gradient.linear(const Offset(5, 30), const Offset(95, 68), [p.accent, Color.lerp(p.accent, p.accent2, 0.6)!, p.accent2], const [0, 0.55, 1]));
      c.drawPath(hull, _vertical(30, 68, [p.paper.withValues(alpha: 0.22), p.paper.withValues(alpha: 0), p.ink.withValues(alpha: 0.24)], [0, 0.45, 1]));
      c.drawRRect(_rr(22, 47, 56, 4.5, 2.25), _fillOf(p.paper.withValues(alpha: 0.85)));
      for (final x in [22.0, 78.0]) {
        c.drawCircle(Offset(x, 60), 5, _fillOf(Color.lerp(p.ink, p.paper, 0.2)!));
        c.drawCircle(Offset(x, 60), 3, _fillOf(p.gold));
      }
      if (outline > 0.4) c.drawPath(hull, line);
  }
}

/// The rocket of Space Rocket in an 80 x 130 box (nose up, nozzle at y = 103). [porthole] is drawn inside the window.
void paintRunnerRocket(Canvas c, GamePalette p, RunnerVehicle vehicle, {double outline = 0, required Color deep, void Function(Canvas c, Offset centre, double radius)? porthole}) {
  final trim = switch (vehicle) {
    RunnerVehicle.classic => p.accent,
    RunnerVehicle.racer => p.accent2,
    RunnerVehicle.rocket => p.gold,
    RunnerVehicle.pod => Color.lerp(p.accent, p.accent2, 0.5)!,
  };
  final fin = Color.lerp(trim, p.ink, 0.15)!;
  final wide = vehicle == RunnerVehicle.rocket ? 44.0 : 38.0;
  for (final s in [-1.0, 1.0]) {
    final f = Path()
      ..moveTo(40 + s * 20, vehicle == RunnerVehicle.racer ? 54 : 66)
      ..lineTo(40 + s * wide, 102)
      ..quadraticBezierTo(40 + s * 30, 98, 40 + s * 18, 96)
      ..close();
    c.drawPath(f, _fillOf(fin));
  }
  final body = Path()
    ..moveTo(40, 0)
    ..quadraticBezierTo(68, 34, 61, 96)
    ..lineTo(19, 96)
    ..quadraticBezierTo(12, 34, 40, 0)
    ..close();
  c.drawRRect(_rr(28, 94, 24, 9, 3), _fillOf(Color.lerp(p.ink, p.paper, 0.2)!));
  c.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(16, 0), const Offset(64, 0), [p.paper, Color.lerp(p.paper, p.skyTop, 0.25)!, Color.lerp(p.paper, p.ink, 0.28)!], [0, 0.45, 1]));
  c.save();
  c.clipPath(body);
  c.drawRect(const Rect.fromLTWH(0, 0, 80, 30), _fillOf(trim));
  c.drawRect(const Rect.fromLTWH(0, 74, 80, 7), _fillOf(trim));
  if (vehicle == RunnerVehicle.racer) {
    for (final x in [34.0, 42.0]) {
      c.drawRect(Rect.fromLTWH(x, 0, 4, 96), _fillOf(p.paper.withValues(alpha: 0.85)));
    }
  } else if (vehicle == RunnerVehicle.pod) {
    c.drawRect(const Rect.fromLTWH(0, 84, 80, 4), _fillOf(p.gold));
  }
  c.restore();
  if (outline > 0.4) {
    c.drawPath(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * outline
          ..color = p.ink);
  }
  const wc = Offset(40, 52);
  c.drawCircle(wc, 15, _fillOf(Color.lerp(p.accent2, p.paper, 0.2)!));
  c.drawCircle(wc, 11.5, _fillOf(Color.lerp(deep, p.skyTop, 0.35)!));
  porthole?.call(c, wc, 11.5);
  c.drawCircle(wc.translate(-4, -5), 3.2, _fillOf(p.paper.withValues(alpha: 0.5)));
}

/// The trail behind a vehicle. One instance per game or painter: its path and its star are built once.
class RunnerTrailArt {
  RunnerTrailArt() {
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 1.0 : 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      i == 0 ? _star.moveTo(math.cos(a) * r, math.sin(a) * r) : _star.lineTo(math.cos(a) * r, math.sin(a) * r);
    }
    _star.close();
  }

  final Path _star = Path();
  final Path _path = Path();

  /// Draws [trail] from the origin (the middle of the vehicle's tail) down the +y axis for [length] pixels. [width] is
  /// the vehicle's width, [phase] any growing number (seconds), [strength] 0..1 scales the opacity.
  void paint(Canvas c, GamePalette p, RunnerTrail trail, Paint fill, {required double width, required double length, required double phase, double strength = 1}) {
    if (trail == RunnerTrail.none || length <= 2 || strength <= 0) return;
    if (trail == RunnerTrail.comet) {
      // two tapered streaks from the corners of the tail, each in three nested layers
      for (final s in const [-1.0, 1.0]) {
        final x = s * width * 0.3;
        final sway = math.sin(phase * 5 + s) * width * 0.02;
        for (var l = 0; l < 3; l++) {
          final k = 1 - l * 0.3;
          final hw = width * 0.11 * k;
          final len = length * (0.55 + 0.45 * k);
          _path
            ..reset()
            ..moveTo(x - hw, 0)
            ..quadraticBezierTo(x - hw * 0.7 + sway, len * 0.5, x + sway * 2, len)
            ..quadraticBezierTo(x + hw * 0.7 + sway, len * 0.5, x + hw, 0)
            ..close();
          fill.color = (l == 0 ? p.accent2 : (l == 1 ? p.gold : p.paper)).withValues(alpha: (l == 0 ? 0.45 : (l == 1 ? 0.7 : 0.9)) * strength);
          c.drawPath(_path, fill);
        }
      }
      return;
    }
    const n = 8;
    for (var i = 0; i < n; i++) {
      final ph = (phase * 1.3 + i / n) % 1.0;
      final s = i.isEven ? -1.0 : 1.0;
      final x = s * width * (0.2 + 0.16 * ph) + math.sin(i * 2.4 + phase * 3) * width * 0.04;
      final y = ph * length;
      final a = ((1 - ph) * strength).clamp(0.0, 1.0);
      fill.color = (i % 3 == 0 ? p.paper : p.gold).withValues(alpha: a);
      if (trail == RunnerTrail.stars) {
        final r = width * 0.085 * (1 - ph * 0.55);
        c.save();
        c.translate(x, y);
        c.rotate(phase * 2 + i);
        c.scale(r);
        c.drawPath(_star, fill);
        c.restore();
      } else {
        c.drawCircle(Offset(x, y), width * 0.035 * (1 - ph * 0.6), fill);
      }
    }
  }
}

/// What the learner wears (`{hat, outfit, vehicle, trail: key}`), remembered for the games that draw it. The wardrobe
/// writes it after a load or a change; a game asks once ([load]) and draws what it gets. Nothing is asked while the
/// cosmetics are switched off (`games.cosmetics`).
class RunnerGarage {
  RunnerGarage._();
  static final RunnerGarage instance = RunnerGarage._();

  /// The cosmetics kill switch (the same key as the wardrobe's).
  static const String featureKey = 'games.cosmetics';

  final ValueNotifier<Map<String, String?>> equipped = ValueNotifier(const {});
  bool _known = false;
  Future<void>? _loading;

  /// True once the equipped set came from the server or the wardrobe.
  bool get known => _known;

  bool get off => AppConfig.disableList.contains(featureKey);

  void remember(Map<String, String?> eq) {
    _known = true;
    equipped.value = Map.unmodifiable({
      for (final e in eq.entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value,
    });
  }

  /// Forgets everything (sign-out, tests).
  void reset() {
    _known = false;
    _loading = null;
    equipped.value = const {};
  }

  /// Asks the server once; failures leave the default look.
  Future<void> load({GamesV4Api? api}) {
    if (_known || off) return Future.value();
    return _loading ??= () async {
      try {
        remember((await (api ?? GamesV4Api()).profile()).equipped);
      } catch (_) {
        // a guest, no network: the default car
      } finally {
        _loading = null;
      }
    }();
  }
}
