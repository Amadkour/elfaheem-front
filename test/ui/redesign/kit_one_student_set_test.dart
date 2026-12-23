// D-2860: every student area wears the home's set (hero, buttons, tint, ink), in the gradient kit and in a flat kit,
// light and dark; the pink accent and the server's pink / magenta / maroon values never reach the screen.
import 'package:flutter/painting.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/kit_palette_defaults.dart';
import 'package:flutter_test/flutter_test.dart';

KitPalette _flat() {
  final j = kKitPaletteDefaults.toJson();
  final brand = Map<String, dynamic>.from(j['brand'] as Map)
    ..remove('field_a')
    ..remove('field_mid');
  return KitPalette.fromJson({...j, 'brand': brand}, fallback: kKitPaletteDefaults);
}

void main() {
  final kits = {'gradient': kKitPaletteDefaults, 'flat': _flat()};

  for (final e in kits.entries) {
    for (final dark in [false, true]) {
      test('${e.key} ${dark ? 'dark' : 'light'}: every area is the home set', () {
        final kit = KitColors(e.value, dark: dark);
        expect(kit.gradient, e.key == 'gradient');
        final home = kit.area(AppArea.home);
        for (final a in AppArea.values) {
          final s = kit.area(a);
          expect(s.heroStops, home.heroStops, reason: a.name);
          expect(s, home, reason: a.name);
        }
      });
    }
  }

  test('the pink accent is the home tone; no accent or hero ink is in the pink band', () {
    for (final dark in [false, true]) {
      final kit = KitColors(kKitPaletteDefaults, dark: dark);
      final home = kit.area(AppArea.home).tone;
      final pink = kit.accent(AppAccent.pink);
      expect([pink.color, pink.tint, pink.ink], [home.color, home.tint, home.ink]);
      for (final a in AppAccent.values) {
        expect(kitOffBrandHue(kit.accent(a).color), isFalse, reason: a.name);
      }
      for (final k in ['courses', 'today', 'progress', 'streak']) {
        expect(kitOffBrandHue(kit.heroInk(k)), isFalse, reason: k);
      }
    }
  });

  test('the forward button stays orange: a coral pink deep stop gives way to the warm accent', () {
    final j = kKitPaletteDefaults.toJson();
    final brand = Map<String, dynamic>.from(j['brand'] as Map)..['hot_b'] = '#F2545B';
    final kit = KitColors(KitPalette.fromJson({...j, 'brand': brand}, fallback: kKitPaletteDefaults), dark: false);
    expect(kit.hotB, kit.warm);
    expect(kit.hotButton.colors.contains(const Color(0xFFF2545B)), isFalse);
    expect(KitColors(kKitPaletteDefaults, dark: false).hotB, kKitPaletteDefaults.brand.hotB);
  });

  test('the pink band', () {
    // the server's area colours that drew pink / magenta / maroon
    for (final c in [0xFFFF5FA2, 0xFF9A2A5A, 0xFF7A2E5E, 0xFFCE3F7D, 0xFF8C2F5A, 0xFF8A2F4A, 0xFFFF9AA0, 0xFF7C3AED]) {
      expect(kitOffBrandHue(Color(c)), isTrue, reason: c.toRadixString(16));
    }
    // petrol, orange, coral, the live red, blue, grey stay
    for (final c in [0xFF0E5E6B, 0xFFFF8A2B, 0xFFFF7A59, 0xFFF0524A, 0xFFF2545B, 0xFF1979C1, 0xFF64748B, 0xFFFFFFFF]) {
      expect(kitOffBrandHue(Color(c)), isFalse, reason: c.toRadixString(16));
    }
  });
}
