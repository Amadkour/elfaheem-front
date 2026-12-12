// lib/features/hubs/sources_page.dart — "Sources and credits": where the app's Quran text, hadith, places and facts come
// from, with the licence each one asks us to name (the list is the server's data/games_seed/MANIFEST.json). Opened from
// the end of the About page. [QuranSourceLine] is the one-line credit under any Quran text.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart' show SdHeroColumn;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'quran_hub.dart' show QuranAttribution;

/// [name] and [licence] are proper names: the same in both languages. What it is used for is `hub_src_<key>`.
typedef ContentSource = ({String key, String name, String licence, String url, String credit});

/// Every data source the content was made from. A new dataset in the manifest gets a row here.
const List<ContentSource> kContentSources = [
  (key: 'tanzil', name: 'Tanzil Project', licence: 'CC BY 3.0', url: 'https://tanzil.net', credit: 'Quran text: Tanzil.net (https://tanzil.net). Copyright (C) 2007-2026 Tanzil Project'),
  (key: 'hadith', name: 'fawazahmed0/hadith-api', licence: 'The Unlicense', url: 'https://github.com/fawazahmed0/hadith-api', credit: ''),
  (key: 'recitation', name: 'EveryAyah', licence: '', url: 'https://everyayah.com', credit: ''),
  (key: 'recitation2', name: 'MP3Quran', licence: '', url: 'https://mp3quran.net', credit: ''),
  (key: 'geonames', name: 'GeoNames', licence: 'CC BY 4.0', url: 'https://www.geonames.org', credit: 'Places: GeoNames (https://www.geonames.org), CC BY 4.0'),
  (key: 'wikidata', name: 'Wikidata', licence: 'CC0 1.0', url: 'https://www.wikidata.org', credit: ''),
  (key: 'countries', name: 'datasets/country-codes', licence: 'ODC PDDL 1.0', url: 'https://github.com/datasets/country-codes', credit: ''),
];

Future<void> openSourcesPage(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/about/sources'), builder: (_) => const SourcesPage()));

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key});

  @override
  Widget build(BuildContext context) => AppAreaScope(
        area: AppArea.me,
        child: BasePage(
          useWebCard: true,
          width: AppWidth.reading,
          appBar: ScreenAppBar(title: 'hub_src_title'.tr),
          child: SdHeroColumn(
            title: 'hub_src_title'.tr,
            subtitle: AppConfig.lang == 'ar' ? 'من أين أخذنا القرآن والأحاديث والمعلومات' : 'Where our Quran text, hadith and facts come from',
            child: ListView(
              padding: const EdgeInsets.all(AppSpace.lg),
              children: [
                for (final s in kContentSources) ...[_SourceCard(s), AppSpace.gapMd],
              ],
            ),
          ),
        ),
      );
}

class _SourceCard extends StatelessWidget {
  const _SourceCard(this.s);
  final ContentSource s;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: ValueKey('source_${s.key}'),
      onTap: () => openExternalLink(s.url),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('hub_src_${s.key}'.tr, style: AppType.bodyStrong(context)),
            AppSpace.gapXs,
            Text(s.licence.isEmpty ? s.name : '${s.name} · ${s.licence}', textDirection: TextDirection.ltr, style: AppType.meta(context)),
            if (s.credit.isNotEmpty) ...[
              AppSpace.gapXs,
              Text(s.credit, textDirection: TextDirection.ltr, style: AppType.meta(context)),
            ],
          ]),
        ),
        AppSpace.gapSm,
        Icon(Icons.open_in_new_rounded, size: AppIconSize.md, color: c.textLight, semanticLabel: 'hub_src_open'.tr),
      ]),
    );
  }
}

/// "Quran text: Tanzil.net" under a text, a link to the source. [source] is the answer's `attribution` (null = Tanzil).
class QuranSourceLine extends StatelessWidget {
  const QuranSourceLine({super.key, this.source});
  final QuranAttribution? source;

  @override
  Widget build(BuildContext context) {
    final s = source;
    final name = s == null || s.text.isEmpty ? 'Tanzil.net' : s.text;
    final url = s == null || s.url.isEmpty ? 'https://tanzil.net' : s.url;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppButton.ghost(
        label: 'hub_src_quran_line'.tr.replaceAll('{n}', name),
        size: AppButtonSize.sm,
        onPressed: () => openExternalLink(url),
      ),
    );
  }
}
