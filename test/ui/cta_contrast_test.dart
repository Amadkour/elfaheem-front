// D-1940: the orange primary button keeps its ink at AA on the fill and on the hover, and a palette without the optional
// keys (Alfaheem, an older server) keeps the button fill of before.
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/kit_palette_defaults.dart';
import 'package:flutter_education_app/design/app_contrast.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final b = kKitPaletteDefaults.brand;

  test('cta_fg reads at AA on cta and on cta_hover', () {
    if (b.cta == null) return; // Alfaheem A-009: no cta keys in this palette
    expect(contrastRatio(b.ctaFg!, b.cta!), greaterThanOrEqualTo(kWcagAaText));
    expect(contrastRatio(b.ctaFg!, b.ctaHover!), greaterThanOrEqualTo(kWcagAaText));
  });

  test('a palette that sets its own primary without the keys has no cta', () {
    final own = KitBrand.fromJson({'primary': '#123456'}, b);
    expect((own.cta, own.ctaHover, own.ctaFg), (null, null, null));
    final json = own.toJson();
    expect(json.containsKey('cta'), isFalse);
  });

  test('the cta keys round-trip through json', () {
    final back = KitBrand.fromJson(b.toJson(), b);
    expect(back.cta, b.cta);
    expect(back.ctaFg, b.ctaFg);
  });
}
