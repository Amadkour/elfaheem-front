// lib/features/nahw/nahw_lesson_parts.dart — what a lesson teaches with, under its rule (hubs B5, `NahwLesson.extras`):
//
//   NahwExamplesCard    the examples: a plain sentence word by word with the roles its note names, or an ayah
//   NahwAyahExample     the ayah exactly as the server sent it (Quran face, word by word), its word marked with its role,
//                       the surah and the ayah number
//   NahwMistakesCard    the common mistakes: wrong, right, why
//   NahwHideButton      the quiet "Hide this question" under a question
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate, quranTextStyle;
import 'package:flutter_education_app/features/hubs/nahw_hub.dart' show NahwExample, NahwMistake;
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranAttribution;
import 'package:flutter_education_app/features/hubs/sources_page.dart' show QuranSourceLine;

import 'nahw_exercise_view.dart';
import 'nahw_roles.dart';

/// The line between two examples or mistakes.
Widget _rule(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
      child: Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.divider),
    );

TextStyle _noteStyle(BuildContext context) => AppType.body(context).copyWith(color: context.colors.textDark, height: 1.9, fontFamilyFallback: AppFonts.fallback);

class NahwExamplesCard extends StatelessWidget {
  const NahwExamplesCard({super.key, required this.examples, this.attribution});

  final List<NahwExample> examples;

  /// The Quran text's source: shown whenever the server sends it, and under any ayah.
  final QuranAttribution? attribution;

  @override
  Widget build(BuildContext context) {
    final list = [for (final e in examples) if (e.quran ? e.words.isNotEmpty : e.text.trim().isNotEmpty) e];
    if (list.isEmpty) return const SizedBox.shrink();
    return AppCard(
      key: const ValueKey('nahw.extras.examples'),
      title: 'nh_examples'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, e) in list.indexed) ...[
          if (i > 0) _rule(context),
          if (e.quran) NahwAyahExample(example: e) else _Plain(example: e),
        ],
        if (attribution != null || list.any((e) => e.quran)) ...[AppSpace.gapSm, QuranSourceLine(source: attribution)],
      ]),
    );
  }
}

class _Plain extends StatelessWidget {
  const _Plain({required this.example});

  final NahwExample example;

  @override
  Widget build(BuildContext context) {
    final words = example.text.trim().split(RegExp(r'\s+'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      NahwWordBoard(words: words, roles: nahwNoteRoles(words, example.note), plain: true),
      if (example.note.trim().isNotEmpty) ...[AppSpace.gapXs, AutoDirText(example.note, style: _noteStyle(context))],
    ]);
  }
}

class NahwAyahExample extends StatelessWidget {
  const NahwAyahExample({super.key, required this.example});

  final NahwExample example;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = example;
    final tone = c.kit.accent(nahwRoleAccent(e.role));
    final size = AppType.section(context).fontSize ?? AppIconSize.md;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.md),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.ok.color, width: AppBorder.hairline),
        ),
        child: quranFontGate(
          Semantics(
            // read as one ayah, not word by word
            label: [e.text, if (e.role.isNotEmpty) '${e.word}: ${e.role}'].join('، '),
            excludeSemantics: true,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, children: [
                for (final (i, w) in e.words.indexed)
                  if (i == e.wordIndex && e.role.isNotEmpty)
                    Container(
                      key: const ValueKey('nahw.ayah.word'),
                      padding: const EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.xs),
                      decoration: BoxDecoration(
                        color: tone.tint,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                        border: Border.all(color: tone.color, width: AppBorder.strong),
                      ),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(w, style: quranTextStyle(size, color: appInkOn(context, c.textDark, tone.tint))),
                        // a kasra of the Quran font hangs below its line
                        const SizedBox(height: AppSpace.sm),
                        NahwRoleTag(role: e.role, fill: tone.ink),
                      ]),
                    )
                  else
                    Text(w, style: quranTextStyle(size, color: c.textDark)),
              ]),
            ),
          ),
        ),
      ),
      AppSpace.gapXs,
      Text(
        'nh_ayah_ref'.tr.replaceAll('{s}', e.surahName.text).replaceAll('{n}', appDigits('${e.ayah}')),
        style: AppType.meta(context),
      ),
      if (e.note.trim().isNotEmpty) AutoDirText(e.note, style: _noteStyle(context)),
    ]);
  }
}

class NahwMistakesCard extends StatelessWidget {
  const NahwMistakesCard({super.key, required this.mistakes});

  final List<NahwMistake> mistakes;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = [for (final m in mistakes) if (m.wrong.trim().isNotEmpty && m.right.trim().isNotEmpty) m];
    if (list.isEmpty) return const SizedBox.shrink();
    Widget line(String label, String text, IconData icon, Color tone) {
      final tint = appTintOn(context, tone);
      return Semantics(
        label: '$label: $text',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Row(children: [
              Icon(icon, size: AppIconSize.md, color: appInkOn(context, tone, tint)),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(text, style: nahwArabicStyle(context, large: false).copyWith(color: appInkOn(context, c.textDark, tint)))),
            ]),
          ),
        ),
      );
    }

    return AppCard(
      key: const ValueKey('nahw.extras.mistakes'),
      title: 'nh_mistakes'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, m) in list.indexed) ...[
          if (i > 0) _rule(context),
          line('nh_wrong'.tr, m.wrong, Icons.close_rounded, c.warning),
          AppSpace.gapXs,
          line('nh_right'.tr, m.right, Icons.check_rounded, c.success),
          if (m.why.trim().isNotEmpty) ...[AppSpace.gapXs, AutoDirText(m.why, style: _noteStyle(context))],
        ],
      ]),
    );
  }
}

class NahwHideButton extends StatelessWidget {
  const NahwHideButton({super.key, required this.onPressed});

  final Future<void> Function()? onPressed;

  @override
  Widget build(BuildContext context) => AppButton.ghost(
        label: 'hub_hide_title'.tr,
        icon: Icons.visibility_off_outlined,
        size: AppButtonSize.sm,
        onPressed: onPressed,
      );
}
