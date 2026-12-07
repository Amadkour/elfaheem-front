// lib/design/app_avatar_fill.dart
//
// The fill of a person's initials (the design's `AV` list in Tea1Class / Tea2Chat / Pa2Kids): one of five gradients,
// picked from the name so a person keeps their colour on every screen. The colours are the kit's accents.
library;

import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'app_area.dart' show AppAccent;
import 'app_contrast.dart' show ensureContrast;

/// The gradient and the letter's colour. [size] is the avatar's: a small letter needs the stronger contrast. Gold keeps
/// its brightness and takes the deep ink (white on gold is unreadable, and gold dark enough for white is brown).
({LinearGradient fill, Color ink}) appAvatarFill(BuildContext context, String name, {double size = 40}) {
  final c = context.colors;
  final kit = c.kit;
  final sun = kit.accent(AppAccent.sun).color;
  final tones = <Color>[
    kit.accent(AppAccent.sky).color,
    kit.hotB,
    kit.accent(AppAccent.mint).color,
    kit.accent(AppAccent.grape).color,
    sun,
  ];
  final seed = name.trim().runes.fold<int>(0, (a, r) => (a * 31 + r) & 0x7fffffff);
  final tone = tones[seed % tones.length];
  final gold = tone == sun;
  final from = gold ? tone : ensureContrast(tone, [c.onHero], min: size >= 34 ? 3 : 4.5);
  return (
    fill: LinearGradient(
      begin: const Alignment(-0.5, -0.87), // 150 deg
      end: const Alignment(0.5, 0.87),
      colors: gold ? [Color.lerp(from, c.onHero, .3)!, from] : [from, Color.lerp(from, kit.deep, .22)!],
    ),
    ink: gold ? kit.deep : c.onHero,
  );
}
