// lib/features/games/paths/path_kit.dart — the drawn parts the path pages share (v5 G7).
//
//   AyahText        ONE ayah, read-only, in the Quran role (`quranTextStyle`), right to left, with the classic
//                   end-of-ayah mark after it. The string it draws is the server's, character for character: the
//                   spans only cut it at its own spaces (so a word can be faded in the hide-words mode), and the
//                   number mark is a drawn widget, never a character added to the text.
//   AyahMarker      the end-of-ayah rosette with the ayah's number
//   BasmalaHeader   the basmala over a passage that opens a surah (the server's `basmala`), a header only
//   MushafFrame     the page a passage sits on: paper inside a double rule, a name plate on top
//   PathStars       0..3 stars of a stage
//   PathStageNode   a stage of a path on its rail (passed · open · locked; icon + colour + word)
//   PathCyclePill   a small setting that steps through its values on a tap (repeat, speed, hide)
// Sacred text is never drawn in a danger colour and nothing here shakes or flashes.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranTextStyle;
import 'package:flutter_education_app/features/games/paths/paths_api.dart';

const String _indic = '٠١٢٣٤٥٦٧٨٩';

/// [n] in the digits a mushaf numbers its ayat with.
String ayahDigits(int n) => [for (final r in '$n'.runes) _indic[r - 0x30]].join();

bool _signOnly(String w) => w.isNotEmpty && w.runes.every((c) => c >= 0x06D6 && c <= 0x06ED);

/// The most the hide-words mode fades (0 = everything shown); [kHideAll] fades the whole ayah (the recite stage).
const int kHideLevels = 3;
const int kHideAll = kHideLevels + 1;

/// Fades the second half of an ayah's words (the daily session's gap in a one-ayah passage).
const int kHideSecondHalf = kHideAll + 1;

/// Whether the word [word] (0-based, pause marks not counted) is faded at [level]: a third of the words, two
/// thirds, then all but the opening word.
bool ayahWordHidden(int word, int level) => switch (level) {
      <= 0 => false,
      1 => word % 3 == 2,
      2 => word % 3 != 0,
      3 => word > 0,
      _ => true,
    };

class AyahText extends StatelessWidget {
  const AyahText({
    super.key,
    required this.ayah,
    this.size = 22,
    this.hide = 0,
    this.color,
    this.textAlign = TextAlign.center,
    this.marker = true,
  });

  final PathAyah ayah;

  /// The optical size of the Quran role.
  final double size;

  /// 0..[kHideLevels], [kHideAll] or [kHideSecondHalf].
  final int hide;
  final Color? color;
  final TextAlign textAlign;
  final bool marker;

  /// The ayah's own text cut at its spaces: joined again the spans are exactly [text].
  static List<InlineSpan> spans(String text, {required int hide, required TextStyle faded}) {
    if (hide <= 0) return [TextSpan(text: text)];
    final tokens = text.split(' ');
    // a pause mark belongs to the word before it
    final words = <int>[];
    var word = -1;
    for (final t in tokens) {
      if (!(_signOnly(t) && word >= 0)) word++;
      words.add(word);
    }
    final half = (word + 1) ~/ 2;
    final out = <InlineSpan>[];
    for (var i = 0; i < tokens.length; i++) {
      final piece = i == 0 ? tokens[i] : ' ${tokens[i]}';
      final hidden = hide == kHideSecondHalf ? words[i] >= half : ayahWordHidden(words[i], hide);
      out.add(TextSpan(text: piece, style: hidden ? faded : null));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = color ?? c.textDark;
    final faded = TextStyle(
      color: ink.withValues(alpha: 0),
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: c.textLight,
    );
    final mark = MediaQuery.textScalerOf(context).scale(size) * 1.5;
    return Text.rich(
      TextSpan(children: [
        ...spans(ayah.text, hide: hide, faded: faded),
        if (marker)
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpace.xs),
              child: AyahMarker(number: ayah.ayah, size: mark),
            ),
          ),
      ]),
      textDirection: TextDirection.rtl,
      textAlign: textAlign,
      style: quranTextStyle(size, color: ink),
    );
  }
}

/// The basmala over a passage that opens a surah: the server's string, centred, read-only, in the Quran role. A
/// header only: no number, no tap, no highlight, never faded by the hide-words mode.
class BasmalaHeader extends StatelessWidget {
  const BasmalaHeader({super.key, required this.text, this.size = 22, this.color});

  final String text;
  final double size;

  /// The ink on a page of another colour (the Quran reader's page colours); null = the theme's.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = appKitTone(context, AppTone.gold);
    Widget rule() => Expanded(child: Container(height: AppBorder.hairline, color: gold.color));
    return Semantics(
      container: true,
      label: text,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
            text,
            key: const ValueKey('v5.path.basmala'),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: quranTextStyle(size, color: color ?? c.textDark),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
            child: Row(children: [
              rule(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                child: Icon(Icons.star_rounded, size: AppIconSize.xs, color: gold.color),
              ),
              rule(),
            ]),
          ),
        ]),
      ),
    );
  }
}

class AyahMarker extends StatelessWidget {
  const AyahMarker({super.key, required this.number, this.size = 32});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = appKitTone(context, AppTone.gold);
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _MarkerPainter(line: gold.color, fill: gold.tint),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.24),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                // the numerals of the mushaf, in its own face
                child: Text(
                  ayahDigits(number),
                  textDirection: TextDirection.rtl,
                  textScaler: TextScaler.noScaling,
                  style: quranTextStyle(size * 0.3, color: c.textDark).copyWith(height: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The rosette: an eight-point star (two squares) around a disc.
class _MarkerPainter extends CustomPainter {
  _MarkerPainter({required this.line, required this.fill});
  final Color line, fill;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final star = Path();
    for (var i = 0; i < 16; i++) {
      final rad = i.isEven ? r * 0.98 : r * 0.8;
      final a = -math.pi / 2 + i * math.pi / 8;
      final p = o + Offset(math.cos(a), math.sin(a)) * rad;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, r * 0.07)
      ..strokeJoin = StrokeJoin.round
      ..color = line;
    canvas.drawPath(star, Paint()..color = fill);
    canvas.drawPath(star, stroke);
    canvas.drawCircle(o, r * 0.62, stroke..strokeWidth = math.max(0.8, r * 0.05));
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.line != line || old.fill != fill;
}

/// The passage's page: paper inside a double rule, with [title] (and [caption]) on a plate at the top.
class MushafFrame extends StatelessWidget {
  const MushafFrame({super.key, required this.child, this.title, this.caption, this.trailing});

  final Widget child;
  final String? title, caption;

  /// A small control at the end of the name plate (the recite stage's "hide the text").
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = appKitTone(context, AppTone.gold);
    final brand = appKitTone(context, AppTone.brand);
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: AppRadius.blockAll,
        border: Border.all(color: brand.color, width: AppBorder.strong),
      ),
      padding: const EdgeInsets.all(AppSpace.xxs),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: gold.color, width: AppBorder.hairline),
        ),
        padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (title != null) ...[
            Container(
              decoration: BoxDecoration(
                color: brand.tint,
                borderRadius: AppRadius.controlAll,
                border: Border.all(color: gold.color, width: AppBorder.hairline),
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Row(children: [
                if (trailing != null) const SizedBox(width: AppTouch.min),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(title!,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.section(context).copyWith(color: brand.ink)),
                    if (caption != null)
                      Text(caption!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.meta(context).copyWith(color: c.textMedium)),
                  ]),
                ),
                ?trailing,
              ]),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          child,
        ]),
      ),
    );
  }
}

class PathStars extends StatelessWidget {
  const PathStars({super.key, required this.stars, this.size = AppIconSize.xs, this.max = 3});

  final int stars, max;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = appKitTone(context, AppTone.gold).color;
    return ExcludeSemantics(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < max; i++)
          Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i < stars ? gold : c.divider),
      ]),
    );
  }
}

/// A stage's glyph and name.
IconData pathStageIcon(String key) => switch (key) {
      'memorize' => Icons.headphones_rounded,
      'recite' => Icons.mic_rounded,
      'complete' => Icons.extension_rounded,
      'mastery' => Icons.emoji_events_rounded,
      'example' => Icons.lightbulb_rounded,
      'practice' => Icons.edit_rounded,
      'test' => Icons.fact_check_rounded,
      _ => Icons.play_arrow_rounded,
    };

String pathStageName(String key) => switch (key) {
      'memorize' => translate('v5_path_stage_memorize'),
      'recite' => translate('v5_path_stage_recite'),
      'complete' => translate('v5_path_stage_complete'),
      'mastery' => translate('v5_path_stage_mastery'),
      'example' => translate('v5_path_stage_example'),
      'practice' => translate('v5_path_stage_practice'),
      'test' => translate('v5_path_stage_test'),
      _ => translate('v5_path_stage'),
    };

/// The state of a stage in words (a screen reader and the node's tooltip).
String pathStageState(PathStage s) => s.skipped
    ? translate('v5_path_state_skipped')
    : s.passed
        ? translate('v5_path_state_done')
        : s.locked
            ? translate('v5_path_state_locked')
            : translate('v5_path_state_open');

/// One stage on a path's rail. The rail's line runs through the node's row: [first] / [last] end it, [walkedIn] /
/// [walkedOut] colour the half before / after the node.
class PathStageNode extends StatelessWidget {
  const PathStageNode({
    super.key,
    required this.stage,
    this.onTap,
    this.first = false,
    this.last = false,
    this.walkedIn = false,
    this.walkedOut = false,
  });

  final PathStage stage;
  final VoidCallback? onTap;
  final bool first, last, walkedIn, walkedOut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brand = appKitTone(context, AppTone.brand);
    final s = stage;
    final dim = s.locked || s.skipped;
    final Color fill = s.passed && !s.skipped ? brand.color : (dim ? c.inputBg : c.cardBg);
    final Color ink = s.passed && !s.skipped ? c.onHero : (dim ? c.textLight : brand.ink);
    final Color ring = s.passed && !s.skipped ? brand.color : (dim ? c.divider : brand.color);
    final icon = s.locked ? Icons.lock_rounded : (s.skipped ? Icons.remove_rounded : pathStageIcon(s.key));
    const dot = AppTouch.min - AppSpace.xs;
    Widget line(bool show, bool walked) => Expanded(
          child: show
              ? Container(height: AppBorder.focus, color: walked ? brand.color : c.divider)
              : const SizedBox.shrink(),
        );
    final name = pathStageName(s.key);
    return Semantics(
      button: onTap != null,
      enabled: !s.locked,
      label: '${translate('v5_path_stage')} ${s.stage}, $name, ${pathStageState(s)}'
          '${s.passed && !s.skipped ? ', ${translate('v5_path_stars_of').replaceAll('{n}', '${s.stars}').replaceAll('{m}', '3')}' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.controlAll,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: AppTouch.min,
              child: Row(children: [
                line(!first, walkedIn),
                Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fill,
                    border: Border.all(color: ring, width: s.current ? AppBorder.focus : AppBorder.hairline),
                  ),
                  child: Icon(icon, size: AppIconSize.md, color: ink),
                ),
                line(!last, walkedOut),
              ]),
            ),
            PathStars(stars: s.skipped ? 0 : s.stars),
            const SizedBox(height: AppSpace.xxs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppType.meta(context).copyWith(color: dim ? c.textLight : c.textMedium)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A path's stages as one rail.
class PathStageRail extends StatelessWidget {
  const PathStageRail({super.key, required this.stages, this.onStage});

  final List<PathStage> stages;
  final ValueChanged<PathStage>? onStage;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, s) in stages.indexed)
          Expanded(
            child: PathStageNode(
              key: ValueKey('v5.path.stage.${s.stage}'),
              stage: s,
              first: i == 0,
              last: i == stages.length - 1,
              walkedIn: i > 0 && stages[i - 1].passed,
              walkedOut: s.passed,
              onTap: onStage == null ? null : () => onStage!(s),
            ),
          ),
      ]);
}

/// A setting that steps to its next value on a tap: [label] above, the chosen [value] under it.
class PathCyclePill extends StatelessWidget {
  const PathCyclePill({super.key, required this.label, required this.value, required this.icon, this.onTap, this.active = false});

  final String label, value;
  final IconData icon;
  final VoidCallback? onTap;

  /// Not at its resting value: drawn in the brand ink.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brand = appKitTone(context, AppTone.brand);
    return Semantics(
      button: true,
      label: label,
      value: value,
      hint: translate('v5_path_tap_change'),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: active ? brand.tint : c.inputBg,
        borderRadius: AppRadius.controlAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.controlAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
              child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: c.textMedium)),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: AppIconSize.sm, color: active ? brand.ink : c.textMedium),
                  const SizedBox(width: AppSpace.xxs),
                  Flexible(
                    child: Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(color: active ? brand.ink : c.textDark)),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// [s] kept left to right inside Arabic text (a "3 / 4" count must not flip to "4 / 3").
String ltrCount(String s) => '${String.fromCharCode(0x2066)}$s${String.fromCharCode(0x2069)}';

String ayatCountText(int n) => countText(n,
    ar1: 'آية واحدة', ar2: 'آيتان', arFew: '{n} آيات', arMany: '{n} آية', en1: '1 ayah', en: '{n} ayat');
