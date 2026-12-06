// D-2032 (one palette): a theme that carries a `kit` derives every legacy colour role from it. Production's theme row
// (saved 2026-12-06) still has the old green preset in its legacy keys under a petrol kit; none of the green may
// reach the app.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/kit_palette_defaults.dart';
import 'package:flutter_education_app/config/theme/theme_config_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _prodColors() {
  final raw = File('test/fixtures/payloads/theme_web_prod_2026_12_06.json').readAsStringSync();
  return ((jsonDecode(raw) as Map<String, dynamic>)['colors'] as Map).cast<String, dynamic>();
}

void main() {
  test('the production theme: the kit wins over the old green legacy keys', () {
    final j = _prodColors();
    expect(j['primary'], '#0F7B5F'); // the fixture really carries the old preset
    final m = ThemeConfigModel.fromJson(j);
    final b = m.kit!.brand;
    expect(m.primary, const Color(0xFF0E5E6B));
    expect(m.primary, b.primary);
    expect(m.primaryDark, b.ink);
    expect(m.primaryLight, b.primaryInkDark);
    expect(m.textAction, b.primaryInk);
    expect(m.background, b.page);
    expect(m.divider, b.line);
    expect(m.inputBg, b.well);
    expect(m.textFieldBackground, b.well);
    expect(m.accent2, b.warm);
    expect(m.success, m.kit!.status.ok);
    expect(m.danger, m.kit!.status.error);
    expect(m.warning, m.kit!.status.warn);
    expect(m.gradientPrimary, [b.ink, b.primary]);
    // no legacy green survives anywhere in the light roles
    const green = [Color(0xFF0F7B5F), Color(0xFF0A5642), Color(0xFF34A883), Color(0xFFF1F4F0), Color(0xFFE4EBE5)];
    final all = m.toJson().entries.where((e) => e.key != 'kit').expand((e) => e.value is List ? e.value as List : [e.value]);
    for (final g in green) {
      final hex = '#FF${g.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
      expect(all, isNot(contains(hex)), reason: 'legacy $hex leaked');
    }
  });

  test('with the current kit defaults the page is the review-2 page', () {
    final j = {..._prodColors(), 'kit': kKitPaletteDefaults.toJson()};
    final m = ThemeConfigModel.fromJson(j);
    expect(m.primary, const Color(0xFF0E5E6B));
    expect(m.background, const Color(0xFFF3F8FA));
  });

  test('a theme without a kit keeps its own legacy colours', () {
    final j = _prodColors()..remove('kit');
    final m = ThemeConfigModel.fromJson(j);
    expect(m.primary, const Color(0xFF0F7B5F));
    expect(m.kit, isNull);
  });

  test('the derived model survives the cache round trip', () {
    final m = ThemeConfigModel.fromJson(_prodColors());
    final again = ThemeConfigModel.fromJson(jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>);
    expect(again.primary, m.primary);
    expect(again.background, m.background);
  });
}
