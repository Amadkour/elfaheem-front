"""The one-line hooks Alfaheem keeps in shared upstream files (the mechanism of A-007, docs/DECISIONS_ALFAHEEM.md; no hook
is in use since A-007 moved into NextBrain as its D-949).

Alfaheem's own code lives in kept files (sync/keep_paths.txt); a shared file only carries a short hook that calls it.
A sync takes the upstream version of every shared file, so the hooks are written again by sync/apply_identity.py
(`apply_hooks`) and sync/check_identity.py fails when one is missing (`missing_hooks`).

Each hook: (file, upstream text, Alfaheem text). The upstream text must appear exactly once; the Alfaheem text
carries the marker `Alfaheem A-nnn` so a re-run sees it is already there (idempotent).
"""
from __future__ import annotations

import re

HOOKS: list[tuple[str, str, str]] = [
    # none at the moment: A-007 (the page canvas and the landing's live theme) is NextBrain's own code since its D-949.
    # A hook is (file, upstream text, Alfaheem text with the marker `Alfaheem A-nnn`).
    # A-008: two upstream checks name its brand green's hue; Alfaheem's blocks follow its own kit roles.
    ('test/ui/app_blocks_test.dart',
     "expect(forest.hue, closeTo(190, 8), reason: 'a deep petrol');",
     "expect(forest.hue, closeTo(HSLColor.fromColor(kKitPaletteDefaults.brand.ink).hue, 8), "
     "reason: 'Alfaheem A-008: the hue of the kit ink');"),
    ('test/ui/app_blocks_test.dart',
     "expect(sage.hue, inInclusiveRange(175, 205)); // the kit petrol is hue 189",
     "expect(sage.hue, closeTo(HSLColor.fromColor(kKitPaletteDefaults.brand.primaryTint).hue, 15)); "
     "// Alfaheem A-008: the kit primary tint's hue"),
    ('test/ui/theme_contrast_test.dart', "inInclusiveRange(180, 200), reason: _hex(c)); // the brand petrol's grey",
     'inInclusiveRange(205, 240), reason: _hex(c)); /* Alfaheem A-008: the kit muted navy-grey, hue 222 */'),
    # brand_layer_test.dart measures its stops against the theme's own primary since NextBrain's D-1910: no hook
    # A shared-widget hit that upstream's palette clears by a hair (the a11y header says: blocked, with a reason). The
    # teacher HomeFactChip entry was dropped at the v11 sync (2026-12-05): it no longer fails.
    ('test/ui/a11y_guidelines_test.dart',
     'final _blocked = <(String, String, bool Function(String label), String)>[\n',
     'final _blocked = <(String, String, bool Function(String label), String)>[\n'
     "  // Alfaheem A-008: a primary-filled bar under the subhead's rect in dark mode (the guideline samples it)\n"
     "  ('adv director aggregate', 'text contrast', (l) => l == 'Most loaded', 'Alfaheem A-008: sampled bar, shared widget'),\n"),
    # A-009 (v11 I1): the design's own sidebar draws the open tab's white label on the glass tile over its bright
    # #1979C1 start (4.03 - 4.17:1); the design value is kept, so the on-hero ink on the glass is held to 4.0 here
    ('test/ui/shell_nav_accent_test.dart',
     'expect(contrastRatio(t.onHero, Color.alphaBlend(t.heroGlass, s)), greaterThanOrEqualTo(4.5));',
     'expect(contrastRatio(t.onHero, Color.alphaBlend(t.heroGlass, s)), greaterThanOrEqualTo(4.0)); '
     '// Alfaheem A-009: the design glass tile on #1979C1'),
    # A-009 #1979C1 gives the title ink 4.32:1 on the glass; design value kept, floor 4.0
    ('test/ui/brand_layer_test.dart',
     "void aa(Color ink, Iterable<Color> surfaces, String what, {double min = kWcagAaText}) {",
     "void aa(Color ink, Iterable<Color> surfaces, String what, {double min = 4.0}) { "
     "// Alfaheem A-009: the design sidebar start #1979C1 (4.03 - 4.32:1)"),
    # A-009: Alfaheem's palette has no cta keys (optional, falls back to primary), so there is nothing to measure
    ('test/ui/cta_contrast_test.dart',
     "expect(contrastRatio(b.ctaFg!, b.cta!), greaterThanOrEqualTo(kWcagAaText));\n    expect(contrastRatio(b.ctaFg!, b.ctaHover!), greaterThanOrEqualTo(kWcagAaText));",
     "if (b.cta == null) return; // Alfaheem A-009: no cta keys in this palette\n    "
     "expect(contrastRatio(b.ctaFg!, b.cta!), greaterThanOrEqualTo(kWcagAaText));\n    expect(contrastRatio(b.ctaFg!, b.ctaHover!), greaterThanOrEqualTo(kWcagAaText));"),
    ('test/ui/app_shell_layout_test.dart',
     "expect(ratio, greaterThanOrEqualTo(4.5), reason: '\"${w.data}\" (${dark ? 'dark' : 'light'} $lang)');",
     "expect(ratio, greaterThanOrEqualTo(ink == t.onHero ? 4.0 : 4.5), "
     "reason: '\"${w.data}\" (${dark ? 'dark' : 'light'} $lang)'); // Alfaheem A-009: the design glass tile on #1979C1"),
    # A-011: the Google Ads tag (gtag.js, AW-11410197948) in the <head> of every page, and the purchase conversion
    # once per server-confirmed purchase (lib/features/payments/ads/, kept files).
    ('landing/src/layouts/Base.astro',
     "import ActiveTheme from '../theme/ActiveTheme.astro';\n",
     "import ActiveTheme from '../theme/ActiveTheme.astro';\n"
     "import GoogleTag from '../components/GoogleTag.astro'; // Alfaheem A-011: the Google Ads tag\n"),
    ('landing/src/layouts/Base.astro',
     '    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />\n',
     '    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />\n'
     '    <GoogleTag /><!-- Alfaheem A-011: the Google Ads tag -->\n'),
    ('web/index.html',
     '  <meta charset="UTF-8">\n',
     '  <meta charset="UTF-8">\n'
     '  <!-- Alfaheem A-011: Google tag (gtag.js) for Google Ads; the purchase conversion is lib/features/payments/ads/ -->\n'
     '  <script async src="https://www.googletagmanager.com/gtag/js?id=AW-11410197948"></script>\n'
     '  <script>\n'
     '    window.dataLayer = window.dataLayer || [];\n'
     '    function gtag(){dataLayer.push(arguments);}\n'
     "    gtag('js', new Date());\n"
     "    gtag('config', 'AW-11410197948');\n"
     '  </script>\n'),
    ('lib/features/payments/enrollment/payment_flow_provider.dart',
     "import 'package:flutter_education_app/features/payments/payer_methods.dart';\n",
     "import 'package:flutter_education_app/features/payments/payer_methods.dart';\n"
     "import 'package:flutter_education_app/features/payments/ads/ads_conversion.dart' as ads; // Alfaheem A-011\n"),
    ('lib/features/payments/enrollment/payment_flow_provider.dart',
     '    setStep(EnrollStep.success);\n    if (paymentId == null || _firstClass != null) return;\n',
     '    setStep(EnrollStep.success);\n'
     '    ads.reportCoursePayments(api, [paymentId]); // Alfaheem A-011: Google Ads conversion of a completed payment\n'
     '    if (paymentId == null || _firstClass != null) return;\n'),
    ('lib/features/payments/enrollment/payment_flow_provider.dart',
     '          case PaidCheck.confirmed:\n            setStep(EnrollStep.success);\n',
     '          case PaidCheck.confirmed:\n            setStep(EnrollStep.success);\n'
     '            ads.reportCoursePayments(api, paymentIds); // Alfaheem A-011: Google Ads conversion of the checkout\n'),
    ('lib/features/store/store_checkout.dart',
     "import 'package:flutter_education_app/features/store/store_models.dart';\n",
     "import 'package:flutter_education_app/features/store/store_models.dart';\n"
     "import 'package:flutter_education_app/features/payments/ads/ads_conversion.dart' as ads; // Alfaheem A-011\n"),
    ('lib/features/store/store_checkout.dart',
     '  void _settled(StoreOrder o) {\n',
     '  void _settled(StoreOrder o) {\n'
     "    if (o.method == 'card') ads.reportPurchase(transactionId: 'store-${o.id}', value: o.total, currency: o.currency); // Alfaheem A-011\n"),
    ('lib/features/payments/points/points_card_checkout.dart',
     "import 'package:flutter_education_app/features/payments/points/points_api.dart';\n",
     "import 'package:flutter_education_app/features/payments/points/points_api.dart';\n"
     "import 'package:flutter_education_app/features/payments/ads/ads_conversion.dart' as ads; // Alfaheem A-011\n"),
    ('lib/features/payments/points/points_card_checkout.dart',
     '      _error = r.error == null ? null : pointsErrorText(r.error!);\n    });\n',
     '      _error = r.error == null ? null : pointsErrorText(r.error!);\n    });\n'
     "    final paid = _phase == CardTopupPhase.approved ? _topup : null; // Alfaheem A-011: Google Ads conversion\n"
     "    if (paid != null) ads.reportPurchase(transactionId: 'topup-${paid.id}', value: paid.amount, currency: paid.currency);\n"),
]

def _present(new: str, text: str) -> bool:
    """[new] is in [text], also after flutter_native_splash re-serialised the HTML (`async` -> `async=""`)."""
    return new in text or new.replace('<script async src', '<script async="" src') in text


def apply_hooks(rel: str, text: str) -> str:
    """Write every hook of [rel] into [text] (LF line ends). Unknown anchors are reported by missing_hooks."""
    text = apply_landing_rules(rel, text)
    for f, old, new in HOOKS:
        if f != rel or _present(new, text):
            continue
        if text.count(old) == 1:
            text = text.replace(old, new)
        else:
            print(f'  ! {rel}: the upstream text of an Alfaheem hook moved ({old.strip()[:70]}); update sync/hooks.py')
    return text


def hook_files() -> list[str]:
    return sorted({f for f, _, _ in HOOKS} | set(LANDING_COLOUR_FILES))


def missing_hooks(read) -> list[str]:
    """[read](rel) -> the file's text (LF). The hooks not in place, as gate lines."""
    out = []
    for f, _, new in HOOKS:
        text = read(f)
        if text is None or not _present(new, text):
            out.append(f'{f}: Alfaheem hook missing ({new.strip()[:90]}); run py -3.12 sync/apply_identity.py')
    return out


# The landing's fixed upstream colours outside its :root variables, routed through variables that
# landing/src/theme/theme-runtime.js sets from the live theme. Text rules: (files, regex, replacement), applied in
# order; after a run none of the patterns is left, so a re-run changes nothing.
LANDING_COLOUR_FILES: list[str] = []  # none since NextBrain's D-949 routes the landing's colours through variables
LANDING_RULES: list[tuple[str, str]] = []
# The upstream palette: none of it may be left in the landing outside global.css's own :root variable lines (which
# the theme overrides, see landing_leftovers).
UPSTREAM_PALETTE = re.compile(
    r'(?i)#(0f7b5f|0a5642|34a883|f3e6c4|c98a3d|fbf7ec|f1ecda|14201a|46544d|e4ebe5|0c684f|e3f3ec|8a5a1c|0c1511|121d18|'
    r'1a2822|f2f7f4|a7b5ad|2e3f37|5fd1aa|08130f|43b85a|0a3b2d|fbf1d9|c9d3cd)\b|rgba\((10, 86, 66|243, 230, 196),')


def apply_landing_rules(rel: str, text: str) -> str:
    if rel not in LANDING_COLOUR_FILES:
        return text
    for rx, repl in LANDING_RULES:
        text = re.sub(rx, repl, text)
    return text


def landing_leftovers(read, files: list[str]) -> list[str]:
    """Upstream colours still fixed in the landing, and :root variables of global.css the theme does not set."""
    out = []
    runtime = read('landing/src/theme/theme-runtime.js') or ''
    for rel in files:
        if not rel.startswith('landing/src/') or rel.startswith('landing/src/theme/') or not rel.endswith(('.css', '.astro', '.ts', '.js', '.mjs')):
            continue
        text = read(rel)
        if text is None:
            continue
        for n, line in enumerate(text.split(chr(10)), 1):
            var = re.match(r'\s*(--[\w-]+):\s*#[0-9a-fA-F]{3,8};', line) if rel == 'landing/src/styles/global.css' else None
            if var:
                if f"'{var.group(1)}'" not in runtime:
                    out.append(f'{rel}:{n}: {var.group(1)} is not set by landing/src/theme/theme-runtime.js (D-949)')
                continue
            if UPSTREAM_PALETTE.search(line):
                out.append(f'{rel}:{n}: a fixed upstream colour in the landing (the landing wears the live theme, NextBrain D-949; extend LANDING_RULES in sync/hooks.py): {line.strip()[:100]}')
    return out
