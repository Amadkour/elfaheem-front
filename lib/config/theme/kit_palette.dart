// The redesign kit's palette (KIT_SPEC.md §2.1): the model of the theme response's `colors.kit` map. No colour
// value lives here; the defaults are `kit_palette_defaults.dart`, copied from tool/redesign/kit_palette.json.
//
// Widgets read `context.colors.kit` (a [KitColors]): the only place that looks at the brightness.

import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart' show immutable;

import '../../design/app_contrast.dart' show ensureContrast;
import 'kit_palette_defaults.dart' show kKitOneBrandHero;

/// "#AARRGGBB", the shape the theme cache writes.
String kitHex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

/// "#RRGGBB" or "#AARRGGBB" -> a colour; anything else -> null.
Color? kitParse(Object? v) {
  if (v is! String) return null;
  final h = v.startsWith('#') ? v.substring(1) : v;
  if (!RegExp(r'^([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(h)) return null;
  return Color(int.parse(h.length == 6 ? 'FF$h' : h, radix: 16));
}

Color _leaf(Map<String, dynamic> j, String key, Color fallback) => kitParse(j[key]) ?? fallback;

Map<String, dynamic> _sub(Map<String, dynamic> j, String key) {
  final v = j[key];
  return v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
}

/// A colour with its soft background and its text colour (light and dark).
@immutable
class KitTriple {
  const KitTriple({
    required this.c,
    required this.tint,
    required this.ink,
    required this.tintDark,
    required this.inkDark,
  });

  factory KitTriple.fromJson(Map<String, dynamic> j, KitTriple fb) => KitTriple(
        c: _leaf(j, 'c', fb.c),
        tint: _leaf(j, 'tint', fb.tint),
        ink: _leaf(j, 'ink', fb.ink),
        tintDark: _leaf(j, 'tint_dark', fb.tintDark),
        inkDark: _leaf(j, 'ink_dark', fb.inkDark),
      );

  final Color c, tint, ink, tintDark, inkDark;

  Map<String, dynamic> toJson() => {
        'c': kitHex(c),
        'tint': kitHex(tint),
        'ink': kitHex(ink),
        'tint_dark': kitHex(tintDark),
        'ink_dark': kitHex(inkDark),
      };
}

/// A subject: a [KitTriple] plus [fg], the label drawn ON the solid colour (a book cover).
@immutable
class KitSubject extends KitTriple {
  const KitSubject({
    required super.c,
    required super.tint,
    required super.ink,
    required super.tintDark,
    required super.inkDark,
    required this.fg,
  });

  factory KitSubject.fromJson(Map<String, dynamic> j, KitSubject fb) {
    final t = KitTriple.fromJson(j, fb);
    return KitSubject(
      c: t.c,
      tint: t.tint,
      ink: t.ink,
      tintDark: t.tintDark,
      inkDark: t.inkDark,
      fg: _leaf(j, 'fg', fb.fg),
    );
  }

  final Color fg;

  @override
  Map<String, dynamic> toJson() => {...super.toJson(), 'fg': kitHex(fg)};
}

/// One student area or one role accent.
@immutable
class KitAccentSet {
  const KitAccentSet({
    required this.a,
    required this.b,
    required this.heroA,
    required this.heroMid,
    this.heroEnd,
    required this.tint,
    required this.ink,
    required this.tintDark,
    required this.inkDark,
    required this.btnA,
    required this.btnB,
    required this.btnFg,
  });

  factory KitAccentSet.fromJson(Map<String, dynamic> j, KitAccentSet fb) => KitAccentSet(
        a: _leaf(j, 'a', fb.a),
        b: _leaf(j, 'b', fb.b),
        heroA: _leaf(j, 'hero_a', fb.heroA),
        heroMid: _leaf(j, 'hero_mid', fb.heroMid),
        heroEnd: kitParse(j['hero_end']) ?? fb.heroEnd,
        tint: _leaf(j, 'tint', fb.tint),
        ink: _leaf(j, 'ink', fb.ink),
        tintDark: _leaf(j, 'tint_dark', fb.tintDark),
        inkDark: _leaf(j, 'ink_dark', fb.inkDark),
        btnA: _leaf(j, 'btn_a', fb.btnA),
        btnB: _leaf(j, 'btn_b', fb.btnB),
        btnFg: _leaf(j, 'btn_fg', fb.btnFg),
      );

  final Color a, b, heroA, heroMid, tint, ink, tintDark, inkDark, btnA, btnB, btnFg;

  /// v11 review 2 (optional, D-2030): the hero's end stop, a non-brand area's own deep colour; null or `brand.deep` =
  /// the mode's deep end (`deep` / `deep_dark`).
  final Color? heroEnd;

  Map<String, dynamic> toJson() => {
        'a': kitHex(a),
        'b': kitHex(b),
        'hero_a': kitHex(heroA),
        'hero_mid': kitHex(heroMid),
        if (heroEnd != null) 'hero_end': kitHex(heroEnd!),
        'tint': kitHex(tint),
        'ink': kitHex(ink),
        'tint_dark': kitHex(tintDark),
        'ink_dark': kitHex(inkDark),
        'btn_a': kitHex(btnA),
        'btn_b': kitHex(btnB),
        'btn_fg': kitHex(btnFg),
      };
}

/// The keys of `kit.brand`, camelCase.
@immutable
class KitBrand {
  const KitBrand({
    required this.ink,
    required this.deep,
    required this.primary,
    required this.partner,
    required this.warm,
    required this.hot,
    required this.primaryTint,
    required this.primaryInk,
    required this.primaryTintDark,
    required this.primaryInkDark,
    required this.partnerTint,
    required this.partnerInk,
    required this.partnerTintDark,
    required this.partnerInkDark,
    required this.warmTint,
    required this.warmInk,
    required this.warmTintDark,
    required this.warmInkDark,
    required this.hotTint,
    required this.hotInk,
    required this.hotTintDark,
    required this.hotInkDark,
    required this.page,
    required this.text,
    required this.muted,
    required this.line,
    required this.well,
    required this.track,
    required this.fieldEdge,
    required this.topBar,
    required this.heroFlat,
    required this.warmOnDark,
    required this.hotA,
    required this.hotB,
    required this.hotFg,
    required this.heroDarkA,
    required this.heroDarkMid,
    required this.deepDark,
    this.navSel,
    this.navSelFg,
    this.navHover,
    this.glowA,
    this.glowB,
    this.cta,
    this.ctaHover,
    this.ctaFg,
    this.fieldA,
    this.fieldMid,
    this.decoA,
    this.decoB,
    this.avatarA,
    this.botA,
    this.botB,
    this.woodA,
    this.woodB,
    this.woodEdge,
    this.woodLight,
    this.woodDark,
  });

  /// A map without the dark stops (an older server, a palette saved before D-1910) keeps its own light stops in dark
  /// mode rather than another palette's.
  factory KitBrand.fromJson(Map<String, dynamic> j, KitBrand fb) {
    final b = KitBrand._light(j, fb);
    return b._withDark(
      heroDarkA: kitParse(j['hero_dark_a']) ?? (j.containsKey('primary') ? b.primary : fb.heroDarkA),
      heroDarkMid: kitParse(j['hero_dark_mid']) ?? (j.containsKey('ink') ? b.ink : fb.heroDarkMid),
      deepDark: kitParse(j['deep_dark']) ?? (j.containsKey('deep') ? b.deep : fb.deepDark),
    );
  }

  factory KitBrand._light(Map<String, dynamic> j, KitBrand fb) => KitBrand(
        ink: _leaf(j, 'ink', fb.ink),
        deep: _leaf(j, 'deep', fb.deep),
        primary: _leaf(j, 'primary', fb.primary),
        partner: _leaf(j, 'partner', fb.partner),
        warm: _leaf(j, 'warm', fb.warm),
        hot: _leaf(j, 'hot', fb.hot),
        primaryTint: _leaf(j, 'primary_tint', fb.primaryTint),
        primaryInk: _leaf(j, 'primary_ink', fb.primaryInk),
        primaryTintDark: _leaf(j, 'primary_tint_dark', fb.primaryTintDark),
        primaryInkDark: _leaf(j, 'primary_ink_dark', fb.primaryInkDark),
        partnerTint: _leaf(j, 'partner_tint', fb.partnerTint),
        partnerInk: _leaf(j, 'partner_ink', fb.partnerInk),
        partnerTintDark: _leaf(j, 'partner_tint_dark', fb.partnerTintDark),
        partnerInkDark: _leaf(j, 'partner_ink_dark', fb.partnerInkDark),
        warmTint: _leaf(j, 'warm_tint', fb.warmTint),
        warmInk: _leaf(j, 'warm_ink', fb.warmInk),
        warmTintDark: _leaf(j, 'warm_tint_dark', fb.warmTintDark),
        warmInkDark: _leaf(j, 'warm_ink_dark', fb.warmInkDark),
        hotTint: _leaf(j, 'hot_tint', fb.hotTint),
        hotInk: _leaf(j, 'hot_ink', fb.hotInk),
        hotTintDark: _leaf(j, 'hot_tint_dark', fb.hotTintDark),
        hotInkDark: _leaf(j, 'hot_ink_dark', fb.hotInkDark),
        page: _leaf(j, 'page', fb.page),
        text: _leaf(j, 'text', fb.text),
        muted: _leaf(j, 'muted', fb.muted),
        line: _leaf(j, 'line', fb.line),
        well: _leaf(j, 'well', fb.well),
        track: _leaf(j, 'track', fb.track),
        fieldEdge: _leaf(j, 'field_edge', fb.fieldEdge),
        topBar: _leaf(j, 'top_bar', fb.topBar),
        // a palette saved before D-1920 has no flat hero colour: its heroes draw its own primary
        heroFlat: kitParse(j['hero_flat']) ?? (j.containsKey('primary') ? _leaf(j, 'primary', fb.primary) : fb.heroFlat),
        warmOnDark: _leaf(j, 'warm_on_dark', fb.warmOnDark),
        hotA: _leaf(j, 'hot_a', fb.hotA),
        hotB: _leaf(j, 'hot_b', fb.hotB),
        hotFg: _leaf(j, 'hot_fg', fb.hotFg),
        heroDarkA: fb.heroDarkA,
        heroDarkMid: fb.heroDarkMid,
        deepDark: fb.deepDark,
        // D-1935: optional; a palette that sets its own primary without them keeps the glass selection
        navSel: _optional(j, 'nav_sel', fb.navSel),
        navSelFg: _optional(j, 'nav_sel_fg', fb.navSelFg),
        navHover: _optional(j, 'nav_hover', fb.navHover),
        glowA: _optional(j, 'glow_a', fb.glowA),
        glowB: _optional(j, 'glow_b', fb.glowB),
        // D-1940: optional; null = the button fill of before
        cta: _optional(j, 'cta', fb.cta),
        ctaHover: _optional(j, 'cta_hover', fb.ctaHover),
        ctaFg: _optional(j, 'cta_fg', fb.ctaFg),
        // v11: the design's gradient kit; optional, a palette that sets its own primary without them stays flat
        fieldA: _optional(j, 'field_a', fb.fieldA),
        fieldMid: _optional(j, 'field_mid', fb.fieldMid),
        decoA: _optional(j, 'deco_a', fb.decoA),
        decoB: _optional(j, 'deco_b', fb.decoB),
        avatarA: _optional(j, 'avatar_a', fb.avatarA),
        botA: _optional(j, 'bot_a', fb.botA),
        botB: _optional(j, 'bot_b', fb.botB),
        woodA: _optional(j, 'wood_a', fb.woodA),
        woodB: _optional(j, 'wood_b', fb.woodB),
        woodEdge: _optional(j, 'wood_edge', fb.woodEdge),
        woodLight: _optional(j, 'wood_light', fb.woodLight),
        woodDark: _optional(j, 'wood_dark', fb.woodDark),
      );

  /// An optional leaf (D-1935): its own value; else, when the map sets its own primary, none (the palette predates
  /// the key and must not borrow this product's orange); else the fallback's.
  static Color? _optional(Map<String, dynamic> j, String key, Color? fb) =>
      kitParse(j[key]) ?? (j.containsKey('primary') ? null : fb);

  KitBrand _withDark({required Color heroDarkA, required Color heroDarkMid, required Color deepDark}) => KitBrand(
        ink: ink, deep: deep, primary: primary, partner: partner, warm: warm, hot: hot,
        primaryTint: primaryTint, primaryInk: primaryInk, primaryTintDark: primaryTintDark,
        primaryInkDark: primaryInkDark, partnerTint: partnerTint, partnerInk: partnerInk,
        partnerTintDark: partnerTintDark, partnerInkDark: partnerInkDark, warmTint: warmTint, warmInk: warmInk,
        warmTintDark: warmTintDark, warmInkDark: warmInkDark, hotTint: hotTint, hotInk: hotInk,
        hotTintDark: hotTintDark, hotInkDark: hotInkDark, page: page, text: text, muted: muted, line: line,
        well: well, track: track, fieldEdge: fieldEdge, topBar: topBar, heroFlat: heroFlat, warmOnDark: warmOnDark, hotA: hotA,
        hotB: hotB, hotFg: hotFg, heroDarkA: heroDarkA, heroDarkMid: heroDarkMid, deepDark: deepDark,
        navSel: navSel, navSelFg: navSelFg, navHover: navHover, glowA: glowA, glowB: glowB,
        cta: cta, ctaHover: ctaHover, ctaFg: ctaFg,
        fieldA: fieldA, fieldMid: fieldMid, decoA: decoA, decoB: decoB, avatarA: avatarA, botA: botA, botB: botB,
        woodA: woodA, woodB: woodB, woodEdge: woodEdge,
        woodLight: woodLight, woodDark: woodDark,
      );

  final Color ink;
  final Color deep;
  final Color primary;
  final Color partner;
  final Color warm;
  final Color hot;
  final Color primaryTint;
  final Color primaryInk;
  final Color primaryTintDark;
  final Color primaryInkDark;
  final Color partnerTint;
  final Color partnerInk;
  final Color partnerTintDark;
  final Color partnerInkDark;
  final Color warmTint;
  final Color warmInk;
  final Color warmTintDark;
  final Color warmInkDark;
  final Color hotTint;
  final Color hotInk;
  final Color hotTintDark;
  final Color hotInkDark;
  final Color page;
  final Color text;
  final Color muted;
  final Color line;
  final Color well;
  final Color track;
  final Color fieldEdge;
  final Color topBar;

  /// The ONE colour of the window's field and the brand heroes (D-1920: flat, no gradient).
  final Color heroFlat;
  final Color warmOnDark;
  final Color hotA;
  final Color hotB;
  final Color hotFg;

  /// Dark mode's field and brand-hero stops (135°): start, middle, end (D-1910).
  final Color heroDarkA;
  final Color heroDarkMid;
  final Color deepDark;

  /// D-1935 (optional, null = the glass selection of before): the selected tab's fill on the petrol side panel (3:1 on
  /// every side surface), its text / icon ink (AA on it), the hover wash's colour (drawn at [KitColors.navHoverAlpha])
  /// and the two stops of the selected card's ring and the hover / focus glow.
  final Color? navSel;
  final Color? navSelFg;
  final Color? navHover;
  final Color? glowA;
  final Color? glowB;

  /// D-1940 (optional, null = the button fill of before): the primary button's orange fill, its hover and its ink.
  final Color? cta;
  final Color? ctaHover;
  final Color? ctaFg;

  /// v11 (optional): the design's gradient kit. [fieldA] + [fieldMid] both set = the field, the sidebar and every
  /// hero are real gradients (fieldA -> fieldMid -> deep). [decoA] the light accent (circle, glow, edge bar, active
  /// nav icon), [decoB] the squiggle / outline accent, [avatarA] the avatar's start, [woodA] / [woodB] / [woodEdge]
  /// the library shelf.
  final Color? fieldA;
  final Color? fieldMid;
  final Color? decoA;
  final Color? decoB;
  final Color? avatarA;

  /// The floating assistant face's two gradient colours; a palette without them uses [primary] and [hotA].
  final Color? botA;
  final Color? botB;
  final Color? woodA;
  final Color? woodB;
  final Color? woodEdge;

  /// The bookcase's beige ([woodLight]) and burnt brown ([woodDark]); null = the defaults of [KitColors.wood].
  final Color? woodLight;
  final Color? woodDark;

  Map<String, dynamic> toJson() => {
        'ink': kitHex(ink),
        'deep': kitHex(deep),
        'primary': kitHex(primary),
        'partner': kitHex(partner),
        'warm': kitHex(warm),
        'hot': kitHex(hot),
        'primary_tint': kitHex(primaryTint),
        'primary_ink': kitHex(primaryInk),
        'primary_tint_dark': kitHex(primaryTintDark),
        'primary_ink_dark': kitHex(primaryInkDark),
        'partner_tint': kitHex(partnerTint),
        'partner_ink': kitHex(partnerInk),
        'partner_tint_dark': kitHex(partnerTintDark),
        'partner_ink_dark': kitHex(partnerInkDark),
        'warm_tint': kitHex(warmTint),
        'warm_ink': kitHex(warmInk),
        'warm_tint_dark': kitHex(warmTintDark),
        'warm_ink_dark': kitHex(warmInkDark),
        'hot_tint': kitHex(hotTint),
        'hot_ink': kitHex(hotInk),
        'hot_tint_dark': kitHex(hotTintDark),
        'hot_ink_dark': kitHex(hotInkDark),
        'page': kitHex(page),
        'text': kitHex(text),
        'muted': kitHex(muted),
        'line': kitHex(line),
        'well': kitHex(well),
        'track': kitHex(track),
        'field_edge': kitHex(fieldEdge),
        'top_bar': kitHex(topBar),
        'hero_flat': kitHex(heroFlat),
        'warm_on_dark': kitHex(warmOnDark),
        'hot_a': kitHex(hotA),
        'hot_b': kitHex(hotB),
        'hot_fg': kitHex(hotFg),
        'hero_dark_a': kitHex(heroDarkA),
        'hero_dark_mid': kitHex(heroDarkMid),
        'deep_dark': kitHex(deepDark),
        if (navSel != null) 'nav_sel': kitHex(navSel!),
        if (navSelFg != null) 'nav_sel_fg': kitHex(navSelFg!),
        if (navHover != null) 'nav_hover': kitHex(navHover!),
        if (glowA != null) 'glow_a': kitHex(glowA!),
        if (glowB != null) 'glow_b': kitHex(glowB!),
        if (cta != null) 'cta': kitHex(cta!),
        if (ctaHover != null) 'cta_hover': kitHex(ctaHover!),
        if (ctaFg != null) 'cta_fg': kitHex(ctaFg!),
        if (fieldA != null) 'field_a': kitHex(fieldA!),
        if (fieldMid != null) 'field_mid': kitHex(fieldMid!),
        if (decoA != null) 'deco_a': kitHex(decoA!),
        if (decoB != null) 'deco_b': kitHex(decoB!),
        if (avatarA != null) 'avatar_a': kitHex(avatarA!),
        if (botA != null) 'bot_a': kitHex(botA!),
        if (botB != null) 'bot_b': kitHex(botB!),
        if (woodA != null) 'wood_a': kitHex(woodA!),
        if (woodB != null) 'wood_b': kitHex(woodB!),
        if (woodEdge != null) 'wood_edge': kitHex(woodEdge!),
        if (woodLight != null) 'wood_light': kitHex(woodLight!),
        if (woodDark != null) 'wood_dark': kitHex(woodDark!),
      };
}

/// The keys of `kit.status`, camelCase.
@immutable
class KitStatus {
  const KitStatus({
    required this.live,
    required this.liveFill,
    required this.liveTint,
    required this.liveInk,
    required this.liveTintDark,
    required this.liveInkDark,
    required this.ok,
    required this.okTint,
    required this.okInk,
    required this.okTintDark,
    required this.okInkDark,
    required this.warn,
    required this.warnTint,
    required this.warnInk,
    required this.warnTintDark,
    required this.warnInkDark,
    required this.lock,
    required this.lockInk,
    required this.lockDark,
    required this.lockInkDark,
    required this.error,
    required this.errorInk,
    required this.errorTint,
    required this.errorTintDark,
    required this.errorInkDark,
    this.liveA,
    this.liveB,
    this.liveC,
  });

  factory KitStatus.fromJson(Map<String, dynamic> j, KitStatus fb) => KitStatus(
        live: _leaf(j, 'live', fb.live),
        liveFill: _leaf(j, 'live_fill', fb.liveFill),
        liveTint: _leaf(j, 'live_tint', fb.liveTint),
        liveInk: _leaf(j, 'live_ink', fb.liveInk),
        liveTintDark: _leaf(j, 'live_tint_dark', fb.liveTintDark),
        liveInkDark: _leaf(j, 'live_ink_dark', fb.liveInkDark),
        ok: _leaf(j, 'ok', fb.ok),
        okTint: _leaf(j, 'ok_tint', fb.okTint),
        okInk: _leaf(j, 'ok_ink', fb.okInk),
        okTintDark: _leaf(j, 'ok_tint_dark', fb.okTintDark),
        okInkDark: _leaf(j, 'ok_ink_dark', fb.okInkDark),
        warn: _leaf(j, 'warn', fb.warn),
        warnTint: _leaf(j, 'warn_tint', fb.warnTint),
        warnInk: _leaf(j, 'warn_ink', fb.warnInk),
        warnTintDark: _leaf(j, 'warn_tint_dark', fb.warnTintDark),
        warnInkDark: _leaf(j, 'warn_ink_dark', fb.warnInkDark),
        lock: _leaf(j, 'lock', fb.lock),
        lockInk: _leaf(j, 'lock_ink', fb.lockInk),
        lockDark: _leaf(j, 'lock_dark', fb.lockDark),
        lockInkDark: _leaf(j, 'lock_ink_dark', fb.lockInkDark),
        error: _leaf(j, 'error', fb.error),
        errorInk: _leaf(j, 'error_ink', fb.errorInk),
        errorTint: _leaf(j, 'error_tint', fb.errorTint),
        errorTintDark: _leaf(j, 'error_tint_dark', fb.errorTintDark),
        errorInkDark: _leaf(j, 'error_ink_dark', fb.errorInkDark),
        liveA: kitParse(j['live_a']) ?? fb.liveA,
        liveB: kitParse(j['live_b']) ?? fb.liveB,
        liveC: kitParse(j['live_c']) ?? fb.liveC,
      );

  final Color live;
  final Color liveFill;
  final Color liveTint;
  final Color liveInk;
  final Color liveTintDark;
  final Color liveInkDark;
  final Color ok;
  final Color okTint;
  final Color okInk;
  final Color okTintDark;
  final Color okInkDark;
  final Color warn;
  final Color warnTint;
  final Color warnInk;
  final Color warnTintDark;
  final Color warnInkDark;
  final Color lock;
  final Color lockInk;
  final Color lockDark;
  final Color lockInkDark;
  final Color error;
  final Color errorInk;
  final Color errorTint;
  final Color errorTintDark;
  final Color errorInkDark;

  /// v11 (optional): the live banner's three gradient stops (120 deg), and [liveB] the shadow / button colour.
  final Color? liveA;
  final Color? liveB;
  final Color? liveC;

  Map<String, dynamic> toJson() => {
        'live': kitHex(live),
        'live_fill': kitHex(liveFill),
        'live_tint': kitHex(liveTint),
        'live_ink': kitHex(liveInk),
        'live_tint_dark': kitHex(liveTintDark),
        'live_ink_dark': kitHex(liveInkDark),
        'ok': kitHex(ok),
        'ok_tint': kitHex(okTint),
        'ok_ink': kitHex(okInk),
        'ok_tint_dark': kitHex(okTintDark),
        'ok_ink_dark': kitHex(okInkDark),
        'warn': kitHex(warn),
        'warn_tint': kitHex(warnTint),
        'warn_ink': kitHex(warnInk),
        'warn_tint_dark': kitHex(warnTintDark),
        'warn_ink_dark': kitHex(warnInkDark),
        'lock': kitHex(lock),
        'lock_ink': kitHex(lockInk),
        'lock_dark': kitHex(lockDark),
        'lock_ink_dark': kitHex(lockInkDark),
        'error': kitHex(error),
        'error_ink': kitHex(errorInk),
        'error_tint': kitHex(errorTint),
        'error_tint_dark': kitHex(errorTintDark),
        'error_ink_dark': kitHex(errorInkDark),
        if (liveA != null) 'live_a': kitHex(liveA!),
        if (liveB != null) 'live_b': kitHex(liveB!),
        if (liveC != null) 'live_c': kitHex(liveC!),
      };
}
/// The whole `colors.kit` map.
@immutable
class KitPalette {
  const KitPalette({
    required this.v,
    required this.brand,
    required this.accents,
    required this.status,
    required this.areas,
    required this.roles,
    required this.subjects,
    this.heroInks = const {},
  });

  /// Every leaf missing or malformed in [j] comes from [fallback], key by key. Unknown keys are ignored.
  factory KitPalette.fromJson(Map<String, dynamic> j, {required KitPalette fallback}) {
    Map<String, T> group<T>(String key, Map<String, T> fb, T Function(Map<String, dynamic>, T) parse) {
      final g = _sub(j, key);
      return {for (final e in fb.entries) e.key: parse(_sub(g, e.key), e.value)};
    }

    return KitPalette(
      v: fallback.v,
      brand: KitBrand.fromJson(_sub(j, 'brand'), fallback.brand),
      accents: group('accents', fallback.accents, KitTriple.fromJson),
      status: KitStatus.fromJson(_sub(j, 'status'), fallback.status),
      areas: group('areas', fallback.areas, KitAccentSet.fromJson),
      roles: group('roles', fallback.roles, KitAccentSet.fromJson),
      subjects: group('subjects', fallback.subjects, KitSubject.fromJson),
      heroInks: () {
        final g = _sub(j, 'hero_inks');
        return {for (final e in fallback.heroInks.entries) e.key: _leaf(g, e.key, e.value)};
      }(),
    );
  }

  final int v;
  final KitBrand brand;

  /// sun mint grape pink lime sky
  final Map<String, KitTriple> accents;
  final KitStatus status;

  /// home learn exam games store quran nahw sched chat money me
  final Map<String, KitAccentSet> areas;

  /// teacher parent admin super
  final Map<String, KitAccentSet> roles;

  /// math physics chem bio english arabic qudurat code quran islamic other
  final Map<String, KitSubject> subjects;

  /// v11 (optional): the stat icons on a hero, keys courses today progress streak.
  final Map<String, Color> heroInks;

  /// "#AARRGGBB" leaves, the same shape as the server's.
  Map<String, dynamic> toJson() => {
        'v': v,
        'brand': brand.toJson(),
        'accents': {for (final e in accents.entries) e.key: e.value.toJson()},
        'status': status.toJson(),
        'areas': {for (final e in areas.entries) e.key: e.value.toJson()},
        'roles': {for (final e in roles.entries) e.key: e.value.toJson()},
        'subjects': {for (final e in subjects.entries) e.key: e.value.toJson()},
        if (heroInks.isNotEmpty) 'hero_inks': {for (final e in heroInks.entries) e.key: kitHex(e.value)},
      };

  @override
  bool operator ==(Object other) => other is KitPalette && _deepEq(toJson(), other.toJson());

  @override
  int get hashCode => toJson().toString().hashCode;
}

bool _deepEq(Map<String, dynamic> a, Map<String, dynamic> b) {
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    final o = b[e.key];
    final v = e.value;
    if (v is Map<String, dynamic> && o is Map<String, dynamic>) {
      if (!_deepEq(v, o)) return false;
    } else if (v != o) {
      return false;
    }
  }
  return true;
}

// ── The reading side ─────────────────────────────────────────────────────────────────────────────────────────────

enum AppAccent { sun, mint, grape, pink, lime, sky }

/// D-2860: a colour in the band neither product draws: purple, magenta, pink and maroon (hue 255°-350°, any lightness),
/// and the light pinks just past it (hue 350°-10° at HSL lightness .72 and up). A strong red (a live dot, an error)
/// and the oranges stay out of it. Greys (saturation under .2) never count.
bool kitOffBrandHue(Color c) => _hue(c).off;

/// An orange or amber (hue 12°-50°): the forward button's stops.
bool kitOrangeHue(Color c) {
  final h = _hue(c);
  return h.s >= .2 && h.h >= 12 && h.h <= 50;
}

({double h, double s, bool off}) _hue(Color c) {
  final r = c.r, g = c.g, b = c.b;
  final mx = [r, g, b].reduce((x, y) => x > y ? x : y), mn = [r, g, b].reduce((x, y) => x < y ? x : y);
  final d = mx - mn, l = (mx + mn) / 2;
  if (d == 0) return (h: 0, s: 0, off: false);
  final s = l > .5 ? d / (2 - mx - mn) : d / (mx + mn);
  if (s < .2) return (h: 0, s: s, off: false);
  double h;
  if (mx == r) {
    h = ((g - b) / d) % 6;
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  h = (h * 60 + 360) % 360;
  return (h: h, s: s, off: (h >= 255 && h <= 350) || ((h > 350 || h < 10) && l >= .72));
}

enum AppArea { home, learn, exam, games, store, quran, nahw, sched, chat, money, me }

/// JSON keys: teacher parent admin super.
enum AppRoleAccent { teacher, parent, admin, superAdmin }

extension AppRoleAccentKey on AppRoleAccent {
  String get key => this == AppRoleAccent.superAdmin ? 'super' : name;
}

/// A colour, its soft background and its text colour, resolved for the brightness.
@immutable
class KitTone {
  const KitTone(this.color, this.tint, this.ink);

  final Color color, tint, ink;
}

/// A [KitAccentSet] resolved for the brightness.
@immutable
class KitSet {
  const KitSet({
    required this.a,
    required this.b,
    required this.heroA,
    required this.heroMid,
    required this.heroEnd,
    required this.tint,
    required this.ink,
    required this.btnA,
    required this.btnB,
    required this.btnFg,
    Color? mark,
    this.gradient = false,
    this.role = false,
  }) : mark = mark ?? a;

  final Color a, b, heroA, heroMid, heroEnd, tint, ink, btnA, btnB, btnFg;

  /// [a] as a mark on the card (a ring, a bar): in dark mode a lighter shade where [a] would not read.
  final Color mark;

  /// The kit is a gradient kit ([KitColors.gradient]): the hero stops are three distinct colours.
  final bool gradient;

  /// A role accent (teacher, parent, admin, super), not a student area.
  final bool role;

  /// The positions of [heroStops]: a role hero is the design's base hero (accent -> field_mid at .48 -> deep,
  /// D-2031), an area hero 0 · .45 · 1.
  List<double> get heroStopsAt => role ? const [0, .48, 1] : const [0, .45, 1];

  KitTone get tone => KitTone(mark, tint, ink);

  /// RadialGradient stops 0 · 0.45 · 1.
  List<Color> get heroStops => gradient ? [heroA, heroMid, heroEnd] : [heroA, heroMid, heroA];

  /// 120°: btnA -> btnB -> btnA under a gradient kit (the design's three-stop button, D-2029); flat btnA otherwise
  /// (D-1920).
  LinearGradient get button =>
      LinearGradient(begin: _from120, end: _to120, colors: gradient ? [btnA, btnB, btnA] : [btnA, btnA]);

  @override
  bool operator ==(Object other) =>
      other is KitSet && other.a == a && other.b == b && other.heroA == heroA && other.heroMid == heroMid &&
      other.heroEnd == heroEnd && other.tint == tint && other.ink == ink && other.btnA == btnA &&
      other.btnB == btnB && other.btnFg == btnFg && other.mark == mark && other.gradient == gradient &&
      other.role == role;

  @override
  int get hashCode => Object.hash(a, b, heroA, heroMid, heroEnd, tint, ink, btnA, btnB, btnFg, mark, gradient, role);
}

// 120° in CSS terms (0° = up, clockwise): from the bottom-left towards the top-right, a little flatter than 45°.
const Alignment _from120 = Alignment(-1, -0.58);
const Alignment _to120 = Alignment(1, 0.58);

/// The theme's own dark surfaces, which the kit reuses instead of a new hex (P14).
abstract interface class KitSurfaces {
  Color get inputBg;
  Color get divider;
  Color get fieldEdge;
  Color get cardBg;
}

/// The view widgets read (`context.colors.kit`).
class KitColors {
  const KitColors(this.palette, {required this.dark, this.surfaces});

  final KitPalette palette;
  final bool dark;

  /// The dark surface roles; null = the brand's light values (tests).
  final KitSurfaces? surfaces;

  KitBrand get _b => palette.brand;
  KitStatus get _s => palette.status;

  // brand
  Color get ink => _b.ink;
  Color get deep => _b.deep;
  Color get primary => _b.primary;
  Color get partner => _b.partner;
  Color get warm => _b.warm;
  Color get hot => _b.hot;
  Color get warmOnDark => _b.warmOnDark;
  Color get topBar => _b.topBar;
  Color get hotA => _b.hotA;

  /// The assistant face's two colours (palette `bot_a` / `bot_b`; else primary and hotA).
  Color get botA => _b.botA ?? _b.primary;
  Color get botB => _b.botB ?? _b.hotA;
  /// The forward colour's deep stop; one that is not an orange (Alfaheem's coral pink #F2545B made the forward button
  /// orange-to-pink) gives way to the warm accent (D-2860).
  Color get hotB => kitOrangeHue(_b.hotB) ? _b.hotB : _b.warm;
  Color get hotFg => _b.hotFg;

  // ── D-1935: orange on the petrol (optional keys; null = the look of before) ──

  /// The alpha the hover wash of [navHover] is drawn at (the palette script checks the on-hero ink over it).
  static const double navHoverAlpha = 0.14;

  /// The selected tab's fill on the side panel / phone bar, null = the glass tile (always, under a [gradient] kit).
  Color? get navSel => gradient || _b.navSel == null || _b.navSelFg == null ? null : _b.navSel;

  /// The selected tab's text and icon on [navSel].
  Color? get navSelFg => navSel == null ? null : _b.navSelFg;

  /// D-1940: the primary button's fill (orange on the petrol), null = the button's own fill (a palette without `cta`
  /// or without its ink).
  Color? get cta => _b.cta == null || _b.ctaFg == null ? null : _b.cta;

  /// The primary button's hover fill, null with [cta].
  Color? get ctaHover => cta == null ? null : (_b.ctaHover ?? _b.cta);

  /// The primary button's text and icon on [cta] (and [ctaHover]), null with [cta].
  Color? get ctaFg => cta == null ? null : _b.ctaFg;

  /// The hover wash on the side panel (already at [navHoverAlpha]); null = the on-hero divider.
  Color? get navHover => _b.navHover?.withValues(alpha: navHoverAlpha);

  /// The hover indicator on the side panel's start edge: the hover colour at full strength.
  Color? get navHoverEdge => _b.navHover;

  /// The two stops of a selected card's ring and the hover / focus glow (petrol -> orange); null = none.
  List<Color>? get glow => _b.glowA == null || _b.glowB == null ? null : [_b.glowA!, _b.glowB!];

  /// The orange accent as a tone (tabs, badges, progress, header rules), null when the palette carries no glow: a mark
  /// that reads at 3:1 on this mode's card (the deep orange on light, the orange on dark), its tint and its AA ink.
  /// [spark] where [set] is the brand's own (home, me, the admin role): an exam's purple or a game's pink keeps its
  /// own accent.
  KitTone? sparkFor(KitSet set) => set.a == _b.primary ? spark : null;

  /// The ring of a selected card, from the reading start: [glow] with its petrol stop lifted in dark mode until it
  /// keeps 3:1 on the card (as [primaryTone] does). Null without the glow keys.
  List<Color>? get glowRing {
    final g = glow;
    if (g == null) return null;
    return [_mark(g.first, _b.primaryInkDark), g.last];
  }

  KitTone? get spark => glow == null
      ? null
      : (dark ? KitTone(_b.warm, _b.warmTintDark, _b.warmInkDark) : KitTone(_b.hot, _b.warmTint, _b.warmInk));

  /// The window's field and the brand heroes: ONE flat colour (D-1920, the owner chose flat over the gradient),
  /// [KitBrand.heroFlat] in light mode and the palette's dark start in dark mode. Three equal stops so every
  /// radial / linear caller keeps working.
  List<Color> get field {
    if (gradient) return dark ? [_b.heroDarkA, _b.heroDarkMid, _b.deepDark] : [_b.fieldA!, _b.fieldMid!, _b.deep];
    final f = dark ? _b.heroDarkA : _b.heroFlat;
    return [f, f, f];
  }

  /// v11: the design's gradient kit (both field keys set): [field] is a real gradient, heroes and the sidebar draw it,
  /// with a straight bottom edge (no carve). False = the flat kit of D-1920, drawn exactly as before.
  bool get gradient => _b.fieldA != null && _b.fieldMid != null;

  /// The light accent: circle, glow, edge bar, the active nav icon. Falls back to the partner.
  Color get decoA => _b.decoA ?? _b.partner;

  /// The squiggle / outline accent. Falls back to the sun accent.
  Color get decoB => _b.decoB ?? palette.accents['sun']!.c;

  /// The active nav row's icon colour under the glass tile.
  Color get navIconOn => decoA;

  /// The avatar's gradient, 150 deg: [KitBrand.avatarA] (else hotA) -> hotB.
  LinearGradient get avatar => LinearGradient(
        begin: const Alignment(-0.5, -0.87),
        end: const Alignment(0.5, 0.87),
        colors: [_b.avatarA ?? _b.hotA, hotB],
      );

  /// The live banner, 120 deg over three stops; null without the three live keys.
  LinearGradient? get liveBanner => _s.liveA == null || _s.liveB == null || _s.liveC == null
      ? null
      : LinearGradient(begin: _from120, end: _to120, colors: [_s.liveA!, _s.liveB!, _s.liveC!], stops: const [0, .7, 1]);

  /// The live banner's shadow / halo colour.
  Color get liveShadow => (_s.liveB ?? _s.live).withValues(alpha: .7);

  /// A stat icon on a hero: key courses / today / progress / streak.
  Color heroInk(String key) {
    final fb = switch (key) {
      'courses' => 'sky',
      'today' => 'pink',
      'progress' => 'sun',
      _ => 'lime',
    };
    final ink = palette.heroInks[key] ?? palette.accents[fb]!.c;
    return kitOffBrandHue(ink) ? _b.warmOnDark : ink;
  }

  /// The library shelf: the board's two stops and its bottom edge.
  ({Color a, Color b, Color edge, Color light, Color dark}) get wood => (
        a: _b.woodA ?? const Color(0xFFFBF3E8),
        b: _b.woodB ?? const Color(0xFFF3E4D0),
        edge: _b.woodEdge ?? const Color(0xFFB98A57),
        light: _b.woodLight ?? const Color(0xFFE6CFAA),
        dark: _b.woodDark ?? const Color(0xFF5A3418),
      );

  /// The end stop of every hero in this mode.
  Color get heroEnd => dark ? _b.deepDark : _b.deep;

  /// [color] as a mark on this mode's card (a ring, a bar, a dot): in dark mode a colour under 3:1 on the card gives
  /// way to its lighter [inkDark] (a petrol ring vanished on a dark card, D-1910).
  Color _mark(Color color, Color inkDark) {
    if (!dark) return color;
    final card = surfaces?.cardBg;
    if (card == null) return color;
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
    }

    return ratio(color, card) < 3 ? inkDark : color;
  }

  KitTone get primaryTone => dark
      ? KitTone(_mark(_b.primary, _b.primaryInkDark), _b.primaryTintDark, _b.primaryInkDark)
      : KitTone(_b.primary, _b.primaryTint, _b.primaryInk);
  KitTone get partnerTone => dark
      ? KitTone(_mark(_b.partner, _b.partnerInkDark), _b.partnerTintDark, _b.partnerInkDark)
      : KitTone(_b.partner, _b.partnerTint, _b.partnerInk);
  KitTone get warmTone =>
      dark ? KitTone(_b.warm, _b.warmTintDark, _b.warmInkDark) : KitTone(_b.warm, _b.warmTint, _b.warmInk);
  KitTone get hotTone =>
      dark ? KitTone(_b.hot, _b.hotTintDark, _b.hotInkDark) : KitTone(_b.hot, _b.hotTint, _b.hotInk);

  /// The forward button, 120°: hotA -> hotB -> hotA under a gradient kit (D-2029); flat hotB otherwise (D-1920).
  LinearGradient get hotButton => LinearGradient(
      begin: _from120, end: _to120, colors: gradient ? [_b.hotA, hotB, _b.hotA] : [hotB, hotB]);

  // surfaces of the new widgets
  Color get well => dark && surfaces != null ? surfaces!.inputBg : _b.well;
  Color get track => dark && surfaces != null ? surfaces!.divider : _b.track;
  Color get line => dark && surfaces != null ? surfaces!.divider : _b.line;
  Color get fieldEdge => dark && surfaces != null ? surfaces!.fieldEdge : _b.fieldEdge;

  // functional
  ///
  /// D-2860: neither product draws pink, magenta, purple or maroon. The pink accent is the home set's tone (the brand
  /// primary), and any other accent the server sends in that band ([kitOffBrandHue]) is the warm accent.
  KitTone accent(AppAccent a) {
    if (a == AppAccent.pink) return area(AppArea.home).tone;
    final t = palette.accents[a.name]!;
    if (kitOffBrandHue(t.c)) return warmTone;
    return dark ? KitTone(t.c, t.tintDark, t.inkDark) : KitTone(t.c, t.tint, t.ink);
  }

  /// A set that starts on the brand primary is a brand hero: it draws the field's flat colour. Every other hero is
  /// flat on its own start colour, darkened only until white reads on it at 6:1 (D-1920: no hero gradient; the old
  /// middle stop leaned toward the petrol ink and turned the orange / yellow heroes brown).
  ///
  /// Under a gradient kit (D-2030 / D-2031): a set whose start is the primary or the field's bright corner is a brand
  /// hero and draws the field (the dark field in dark mode); a middle stop equal to the field's (every role hero) follows
  /// the mode's field; [KitAccentSet.heroEnd] is a non-brand area's own end, kept in both modes (it is dark already).
  KitSet _set(KitAccentSet s, {bool role = false, KitAccentSet? hero}) {
    final h = hero ?? s; // whose hero stops are drawn
    final brandHero = h.heroA == _b.primary || (gradient && h.heroA == _b.fieldA);
    final flat = brandHero ? field.first : ensureContrast(h.heroA, const [Color(0xFFFFFFFF)], min: 6.0);
    final heroA = gradient ? (brandHero ? field.first : h.heroA) : flat;
    final heroMid = gradient ? ((brandHero && dark) || h.heroMid == _b.fieldMid ? field[1] : h.heroMid) : flat;
    return KitSet(
      a: s.a,
      b: s.b,
      heroA: heroA,
      heroMid: heroMid,
      heroEnd: gradient && !brandHero && h.heroEnd != null && h.heroEnd != _b.deep ? h.heroEnd! : heroEnd,
      gradient: gradient,
      role: role,
      tint: dark ? s.tintDark : s.tint,
      ink: dark ? s.inkDark : s.ink,
      btnA: s.btnA,
      btnB: s.btnB,
      btnFg: s.btnFg,
      mark: _mark(s.a, s.inkDark),
    );
  }

  /// The product draws every hero in the brand field ([kKitOneBrandHero], the owner, D-2210): a role keeps its accent
  /// and buttons under the home's hero. Off = the design's own hero per role.
  bool get _oneHero => gradient && kKitOneBrandHero;

  /// Every student area wears the home's set, in a flat kit too (D-2860: every student page wears the home's theme;
  /// the server's per-area sets were pink / magenta / maroon). [a] is kept so a call names its area; the palette keeps
  /// its sets per area, unused.
  KitSet area(AppArea a) => _set(palette.areas[AppArea.home.name]!);

  KitSet role(AppRoleAccent r) =>
      _set(palette.roles[r.key]!, role: true, hero: _oneHero ? palette.areas[AppArea.home.name] : null);

  /// Unknown / null key -> 'other'.
  ({KitTone tone, Color fg}) subject(String? key) {
    final s = palette.subjects[key] ?? palette.subjects['other']!;
    return (tone: dark ? KitTone(s.c, s.tintDark, s.inkDark) : KitTone(s.c, s.tint, s.ink), fg: s.fg);
  }

  KitTone get live => dark ? KitTone(_s.live, _s.liveTintDark, _s.liveInkDark) : KitTone(_s.live, _s.liveTint, _s.liveInk);
  Color get liveFill => _s.liveFill;
  KitTone get ok => dark ? KitTone(_s.ok, _s.okTintDark, _s.okInkDark) : KitTone(_s.ok, _s.okTint, _s.okInk);
  KitTone get warn =>
      dark ? KitTone(_s.warn, _s.warnTintDark, _s.warnInkDark) : KitTone(_s.warn, _s.warnTint, _s.warnInk);

  /// error.ink = errorInk (P12).
  KitTone get error =>
      dark ? KitTone(_s.error, _s.errorTintDark, _s.errorInkDark) : KitTone(_s.error, _s.errorTint, _s.errorInk);
  Color get lock => dark ? _s.lockDark : _s.lock;
  Color get lockInk => dark ? _s.lockInkDark : _s.lockInk;
}

