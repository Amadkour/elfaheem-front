// lib/features/admin/content/content_parts.dart — the small parts the content manager's pages share, over plain values.
//
//   ContentStatusBadge    draft / waiting for review / live / not accepted
//   ContentReaderBanner   "stays hidden from students until a qualified person reviews it", and who that may be
//   ContentSacredText     a reminder's ayat or hadith exactly as the server sent it, whole and read-only, with its source
//   ContentAyat           ayat in the Quran face
//   ContentRowTile        one row of a bank, the same in the list and the import preview
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate, quranTextStyle;
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';
import 'package:flutter_education_app/features/hubs/sources_page.dart' show QuranSourceLine;
import 'package:flutter_education_app/features/nahw/admin/nahw_exercise_draft.dart' show nahwKindName, nahwStageName;

import '../adm_kit.dart';
import '../admin_common.dart' show t;
import 'bank_frame.dart';
import 'content_words.dart';

class ContentStatusBadge extends StatelessWidget {
  const ContentStatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) => AppStatusBadge(label: contentStatusName(status), tone: bankStatusTone(status), dense: true);
}

class ContentReaderBanner extends StatelessWidget {
  const ContentReaderBanner({super.key, required this.bank, this.live = false});

  final ContentBank bank;

  /// Already reviewed: what a change of it does.
  final bool live;

  @override
  Widget build(BuildContext context) => AdmNoticeBanner(
        key: const ValueKey('content.reader'),
        icon: live ? Icons.verified_outlined : Icons.visibility_off_outlined,
        tone: live ? context.colors.kit.ok : context.colors.kit.warn,
        text: live ? 'cm_reader_live'.tr : '${'cm_reader_${bank.name}'.tr} ${'cm_reader_who'.tr}',
      );
}

/// "Surah name 5–6": the place of the ayat.
String contentAyahRef(ContentRow r) {
  final a = r.ayah;
  if (a == null) return '';
  return '${a.surahName.text} ${appDigits(a.to > a.from ? '${a.from}–${a.to}' : '${a.from}')}';
}

String contentHadithRef(ContentRow r) {
  final h = r.hadith;
  return h == null ? '' : '${h.collectionName.isEmpty ? contentValueText('collection', h.collection) : h.collectionName.text} ${appDigits(h.number)}';
}

class ContentAyat extends StatelessWidget {
  const ContentAyat(this.ayat, {super.key});
  final List<({int ayah, String text})> ayat;

  @override
  Widget build(BuildContext context) => quranFontGate(Text.rich(
        TextSpan(children: [
          for (final a in ayat) TextSpan(text: ayat.length > 1 ? '${a.text} (${appDigits('${a.ayah}')}) ' : a.text),
        ]),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
        style: quranTextStyle(AppType.body(context).fontSize ?? AppSpace.md, color: context.colors.textDark),
      ));
}

class ContentSacredText extends StatelessWidget {
  const ContentSacredText({super.key, required this.row});
  final ContentRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ayah = row.ayah, hadith = row.hadith;
    if (ayah == null && hadith == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.kit.ok.tint.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(ayah != null ? contentAyahRef(row) : contentHadithRef(row), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
        AppSpace.gapXs,
        if (ayah != null)
          ContentAyat(ayah.ayat)
        else
          Text(hadith!.text, textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: AppType.body(context).copyWith(color: c.textDark)),
        if ((hadith?.grade ?? '').isNotEmpty) ...[
          AppSpace.gapXs,
          Text('${t('الدرجة', 'Grade')}: ${contentHadithGrade(hadith!.grade)}', style: AppType.meta(context)),
        ],
        if (ayah != null) QuranSourceLine(source: ayah.attribution),
      ]),
    );
  }
}

/// What a row is called in a list.
String contentRowTitle(ContentBank b, ContentRow r) {
  final t = switch (b) {
    ContentBank.reminders => r.kind == 'hadith' ? contentHadithRef(r) : contentAyahRef(r),
    ContentBank.quranNotes => hubStr(r.raw['title']).isNotEmpty ? hubStr(r.raw['title']) : hubStr(r.raw['body']).split('\n').first,
    ContentBank.nahwExercises => hubStr(r.raw['prompt']),
    _ => r.title.text,
  };
  return t.trim().isNotEmpty ? t : '#${appDigits('${r.id ?? ''}')}';
}

String _join(List<String?> x) => [for (final p in x) if (p != null && p.trim().isNotEmpty) p.trim().replaceFirst(RegExp(r'[.،,]$'), '')].join(AppConfig.lang == 'ar' ? '، ' : ', ');

String contentRowLine(ContentBank b, ContentRow r, ContentLookups? names) {
  final m = r.raw;
  return switch (b) {
    ContentBank.reminders => _join([hubStrN(m['note']), r.sourceRef]),
    ContentBank.quranNotes => _join([contentNotePlace(r, names), r.sourceRef]),
    ContentBank.nahwRules => _join([
        hubStrN(m['summary']),
        'cm_rule_use'.tr.replaceAll('{l}', appNumber(hubInt(m['lessons']))).replaceAll('{i}', appNumber(hubInt(m['items']))),
      ]),
    ContentBank.nahwLessons => _join([HubText.fields(m, 'level_title').text, names?.name('rule_key', m['rule_key'])]),
    ContentBank.nahwExercises => HubText.fields(m, 'lesson_title').text,
  };
}

/// "Surah Al-Baqarah 1–5" or "Page 12".
String contentNotePlace(ContentRow r, ContentLookups? names) {
  final m = r.raw;
  final n = hubInt(m['ref_no']);
  if (m['scope'] == 'page') return 'cm_place_page'.tr.replaceAll('{n}', appDigits('$n'));
  final name = names?.name('surah', n) ?? '';
  final from = hubIntN(m['ayah_from']), to = hubIntN(m['ayah_to']);
  final place = 'cm_place_surah'.tr.replaceAll('{n}', name.isEmpty ? appDigits('$n') : name);
  return from == null ? place : '$place ${appDigits(to == null || to == from ? '$from' : '$from–$to')}';
}

class ContentRowTile extends StatelessWidget {
  const ContentRowTile({super.key, required this.bank, required this.row, this.names, this.selected = false, this.onTap});

  final ContentBank bank;
  final ContentRow row;
  final ContentLookups? names;
  final bool selected;
  final VoidCallback? onTap;

  static (IconData, KitTone) mark(BuildContext context, ContentBank bank, String kind) {
    final kit = context.colors.kit;
    return switch (bank) {
      ContentBank.reminders => kind == 'hadith' ? (Icons.format_quote_rounded, kit.accent(AppAccent.grape)) : (Icons.menu_book_rounded, kit.ok),
      ContentBank.quranNotes =>
        kind == 'tajweed' ? (Icons.record_voice_over_outlined, kit.accent(AppAccent.mint)) : (Icons.info_outline_rounded, kit.accent(AppAccent.sky)),
      ContentBank.nahwRules => (contentBankIcon(bank), kit.accent(AppAccent.sky)),
      ContentBank.nahwLessons => (contentBankIcon(bank), kit.accent(AppAccent.mint)),
      ContentBank.nahwExercises => (contentBankIcon(bank), kit.accent(AppAccent.sun)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final m = row.raw;
    final status = row.status;
    final (icon, tone) = mark(context, bank, row.kind);
    AppStatusBadge tag(String s, [AppTone t = AppTone.neutral]) => AppStatusBadge(label: s, tone: t, dense: true);
    return AdmPickRow(
      leading: AdmGlyph(icon, tone),
      title: contentRowTitle(bank, row),
      tags: [
        if (status != null && bank.reviewed) ContentStatusBadge(status),
        if (!bank.reviewed && !row.active) tag(contentValueText('active', false), AppTone.warning),
        ...switch (bank) {
          ContentBank.reminders || ContentBank.quranNotes => [tag(contentValueText('kind', row.kind))],
          ContentBank.nahwRules => [
              tag(m['band'] == null ? 'cm_band_all'.tr : contentValueText('band', m['band'])),
              tag(contentValueText('level', hubInt(m['level'], 1))),
            ],
          ContentBank.nahwLessons => [if (m['exercises'] != null) tag('cm_n_exercises'.tr.replaceAll('{n}', appNumber(hubInt(m['exercises']))))],
          ContentBank.nahwExercises => [
              tag(nahwKindName(row.kind)),
              tag(nahwStageName(hubStr(m['stage']))),
              tag(contentValueText('difficulty', hubInt(m['difficulty'], 1))),
            ],
        },
      ],
      line: contentRowLine(bank, row, names),
      selected: selected,
      onTap: onTap,
    );
  }
}
