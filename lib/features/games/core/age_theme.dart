// lib/features/games/core/age_theme.dart: the look of a game by the learner's age band (Games v4 T25, CONTRACT §8).
//
//   GameAge        kids (6-9) vivid cartoon, teen (10-17) dusk and neon, adult (18+) muted and elegant
//   GamePalette    every colour the painted art (game_art.dart) and the character (game_character.dart) draw with
//                  v11 S9: the four scenes of the design: kids = sea, teen = night, calm = garden, adult = sand
//   AgeTheme       a palette + the manner of the age (outline weight, bounce, parallax depth). `calm` is the variant
//                  of sacred content (Quran, Hadith): desaturated, no outline, slow and quiet. `night` follows dark mode.
//   AgeThemeScope  hands an AgeTheme down a game page; `AgeThemeScope.of(context)` falls back to the theme of the
//                  `adult` band, never throws.
//
// The palette is the one place the games' painted art keeps raw colour (hue / saturation / lightness seeds); the
// accent of teen and adult blends with the app theme's primary (`context.colors`), so a server palette still shows.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

enum GameAge {
  kids,
  teen,
  adult;

  /// `6-9` / `10-13` / `14-17` / `18+` (CONTRACT §8); null or unknown reads as teen, the middle look.
  static GameAge fromBand(String? band) {
    switch (band) {
      case '6-9':
        return GameAge.kids;
      case '10-13':
      case '14-17':
        return GameAge.teen;
      case '18+':
        return GameAge.adult;
    }
    return GameAge.teen;
  }
}

class GamePalette {
  const GamePalette({
    required this.skyTop,
    required this.skyMid,
    required this.skyBottom,
    required this.glow,
    required this.far,
    required this.mid,
    required this.near,
    required this.cloud,
    required this.accent,
    required this.accent2,
    required this.ink,
    required this.paper,
    required this.gold,
    required this.skin,
    required this.hair,
  });

  final Color skyTop, skyMid, skyBottom, glow;
  final Color far, mid, near, cloud;
  final Color accent, accent2, ink, paper, gold, skin, hair;

  GamePalette map(Color Function(Color) f) => GamePalette(
        skyTop: f(skyTop), skyMid: f(skyMid), skyBottom: f(skyBottom), glow: f(glow),
        far: f(far), mid: f(mid), near: f(near), cloud: f(cloud),
        accent: f(accent), accent2: f(accent2), ink: f(ink), paper: f(paper), gold: f(gold),
        skin: f(skin), hair: f(hair),
      );

  GamePalette copyWith({Color? accent, Color? accent2}) => GamePalette(
        skyTop: skyTop, skyMid: skyMid, skyBottom: skyBottom, glow: glow,
        far: far, mid: mid, near: near, cloud: cloud,
        accent: accent ?? this.accent, accent2: accent2 ?? this.accent2,
        ink: ink, paper: paper, gold: gold, skin: skin, hair: hair,
      );
}

Color _hsl(double h, double s, double l) => HSLColor.fromAHSL(1, h, s, l).toColor();

Color _tune(Color c, {double sat = 1, double light = 1, double lift = 0}) {
  final h = HSLColor.fromColor(c);
  return h.withSaturation((h.saturation * sat).clamp(0.0, 1.0)).withLightness((h.lightness * light + lift).clamp(0.0, 1.0)).toColor();
}

// v11 (S9): the four play scenes of the design (Stu2Games .gm-scene): kids = sea, teen = night, calm = garden, adult = sand.
// Sky top / middle / bottom and the waves (far = the back wave, near = the front one) are the design's.
final GamePalette _kids = GamePalette(
  skyTop: _hsl(218, 0.87, 0.30), skyMid: _hsl(205, 0.77, 0.43), skyBottom: _hsl(197, 0.94, 0.48),
  glow: _hsl(46, 1, 0.68),
  far: _hsl(197, 0.94, 0.48), mid: _hsl(195, 0.9, 0.43), near: _hsl(193, 0.88, 0.38),
  cloud: _hsl(200, 0.6, 0.99),
  accent: _hsl(346, 0.86, 0.62), accent2: _hsl(44, 1, 0.58),
  ink: _hsl(232, 0.46, 0.2), paper: _hsl(40, 0.7, 0.98), gold: _hsl(45, 0.98, 0.55),
  skin: _hsl(26, 0.72, 0.74), hair: _hsl(22, 0.55, 0.24),
);

final GamePalette _teen = GamePalette(
  skyTop: _hsl(222, 1, 0.13), skyMid: _hsl(236, 0.55, 0.24), skyBottom: _hsl(255, 0.6, 0.35),
  glow: _hsl(32, 0.96, 0.64),
  far: _hsl(255, 0.6, 0.35), mid: _hsl(250, 0.55, 0.32), near: _hsl(246, 0.51, 0.29),
  cloud: _hsl(300, 0.4, 0.7),
  accent: _hsl(174, 0.78, 0.5), accent2: _hsl(330, 0.82, 0.62),
  ink: _hsl(246, 0.5, 0.12), paper: _hsl(260, 0.3, 0.96), gold: _hsl(42, 0.95, 0.6),
  skin: _hsl(24, 0.55, 0.7), hair: _hsl(250, 0.3, 0.16),
);

final GamePalette _calmPalette = GamePalette(
  skyTop: _hsl(201, 0.77, 0.61), skyMid: _hsl(196, 0.8, 0.8), skyBottom: _hsl(141, 0.5, 0.89),
  glow: _hsl(40, 0.9, 0.74),
  far: _hsl(153, 0.6, 0.5), mid: _hsl(153, 0.64, 0.43), near: _hsl(153, 0.68, 0.36),
  cloud: _hsl(42, 0.7, 0.97),
  accent: _hsl(172, 0.34, 0.36), accent2: _hsl(38, 0.68, 0.58),
  ink: _hsl(190, 0.3, 0.2), paper: _hsl(44, 0.7, 0.97), gold: _hsl(40, 0.7, 0.58),
  skin: _hsl(24, 0.46, 0.72), hair: _hsl(24, 0.3, 0.24),
);

final GamePalette _adult = GamePalette(
  skyTop: _hsl(24, 1, 0.74), skyMid: _hsl(33, 1, 0.83), skyBottom: _hsl(38, 1, 0.92),
  glow: _hsl(38, 0.5, 0.82),
  far: _hsl(41, 1, 0.65), mid: _hsl(40, 1, 0.55), near: _hsl(40, 1, 0.45),
  cloud: _hsl(30, 0.3, 0.97),
  accent: _hsl(200, 0.38, 0.4), accent2: _hsl(34, 0.5, 0.56),
  ink: _hsl(214, 0.28, 0.18), paper: _hsl(36, 0.3, 0.97), gold: _hsl(40, 0.6, 0.56),
  skin: _hsl(24, 0.42, 0.7), hair: _hsl(24, 0.3, 0.22),
);

class AgeTheme {
  const AgeTheme._({
    required this.age,
    required this.palette,
    required this.outline,
    required this.bounce,
    required this.parallax,
    required this.calm,
    required this.night,
  });

  final GameAge age;
  final GamePalette palette;

  /// Outline weight as a share of the art's unit (kids 1, teen 0.45, adult / calm 0).
  final double outline;

  /// How lively the idle motion is (1 = kids).
  final double bounce;

  /// How far the layers drift (0 = still).
  final double parallax;

  /// The sacred variant: quiet colour, no outline, no bounce.
  final bool calm;

  /// Dark mode: a night sky, stars.
  final bool night;

  /// Text and icons drawn straight on the painted sky (the shell's timer and buttons, a round counter): light on a
  /// night sky, ink on a day one. Never `context.colors.text*` there: the scene, not the page, is behind them.
  Color get onSky => darkSky ? palette.paper : palette.ink;

  /// The sky is dark where the text sits (sea, night, and any scene in dark mode): light ink on it. Read from the
  /// middle of the sky, not from [night], because the kids' sea is a deep blue by day.
  bool get darkSky => palette.skyMid.computeLuminance() < 0.25;

  factory AgeTheme.build(GameAge age, {bool calm = false, bool night = false, Color? primary}) {
    var p = switch (age) { GameAge.kids => _kids, GameAge.teen => _teen, GameAge.adult => _adult };
    if (primary != null && age != GameAge.kids) {
      p = p.copyWith(accent: Color.lerp(p.accent, primary, 0.55));
    }
    if (night && age != GameAge.teen) {
      final sky = {p.skyTop, p.skyMid, p.skyBottom, p.far, p.mid, p.near};
      p = p.map((c) => sky.contains(c) ? _tune(c, sat: 0.9, light: 0.42) : c);
    }
    if (calm) {
      // a warm dawn: the same for every age, with the person's own skin and hair kept
      p = _calmPalette.copyWith(accent: primary == null ? null : Color.lerp(_calmPalette.accent, primary, 0.25));
      night = false;
    }
    return AgeTheme._(
      age: age,
      palette: p,
      outline: calm ? 0.3 : switch (age) { GameAge.kids => 1, GameAge.teen => 0.45, GameAge.adult => 0.3 },
      bounce: calm ? 0.35 : switch (age) { GameAge.kids => 1, GameAge.teen => 0.7, GameAge.adult => 0.45 },
      parallax: calm ? 0.3 : switch (age) { GameAge.kids => 1, GameAge.teen => 0.8, GameAge.adult => 0.5 },
      calm: calm,
      night: !calm && (night || age == GameAge.teen),
    );
  }

  /// From the learner's band, the page's sacred flag and the app's light / dark mode.
  factory AgeTheme.of(BuildContext context, {String? band, GameAge? age, bool sacred = false}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AgeTheme.build(age ?? GameAge.fromBand(band),
        calm: sacred, night: dark, primary: context.colors.primary);
  }
}

class AgeThemeScope extends InheritedWidget {
  const AgeThemeScope({super.key, required this.theme, required super.child});
  final AgeTheme theme;

  static AgeTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AgeThemeScope>()?.theme ?? AgeTheme.build(GameAge.adult);

  @override
  bool updateShouldNotify(AgeThemeScope old) => old.theme != theme;
}
