// lib/features/quran/memo/range_fields.dart — "from … to …" of the mushaf in surahs, pages or juz: the fields a new plan
// and a test's chooser share.
//
//   QuranRange         what is chosen, and what is wrong with it
//   QuranRangeFields   the surahs / pages / juz tabs and their two fields. A start past the end moves the end with it
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';

/// The scopes the server takes for a plan and for a test's range.
const List<String> kQuranPlanScopes = ['surah', 'pages', 'juz'];

class QuranRange {
  QuranRange(this.index, {this.scope = 'surah'});

  final QuranSurahIndex index;
  String scope;

  // the short surahs at the end are where most people start
  int fromSurah = 114, toSurah = 114;
  int fromJuz = 30, toJuz = 30;
  late final fromPage = TextEditingController(text: '${index.pages}');
  late final toPage = TextEditingController(text: '${index.pages}');

  static int? number(TextEditingController c) => int.tryParse(latinDigits(c.text.trim()));

  (int, int)? get value => switch (scope) {
        'pages' => switch ((number(fromPage), number(toPage))) { (final int a, final int b) => (a, b), _ => null },
        'juz' => (fromJuz, toJuz),
        _ => (fromSurah, toSurah),
      };

  /// What is wrong with it, in words.
  String? check() {
    final r = value, last = index.pages;
    if (scope == 'pages' && (r == null || r.$1 < 1 || r.$2 < 1 || r.$1 > last || r.$2 > last)) {
      return 'hub_q_page_range'.tr.replaceAll('{a}', appDigits('1')).replaceAll('{b}', appDigits('$last'));
    }
    return r == null || r.$1 > r.$2 ? 'hub_q_range_bad'.tr : null;
  }

  void dispose() {
    fromPage.dispose();
    toPage.dispose();
  }
}

class QuranRangeFields extends StatelessWidget {
  const QuranRangeFields({super.key, required this.range, required this.onChanged, this.id = 'quran.plan'});

  final QuranRange range;

  /// Something in [range] changed: rebuild.
  final VoidCallback onChanged;

  /// What the fields' keys start with.
  final String id;

  void _set(VoidCallback f) {
    f();
    onChanged();
  }

  Widget _surah(String key, String label, int value, ValueChanged<int> set) => AppDropdown<int>(
        key: ValueKey('$id.$key.surah'),
        decoration: InputDecoration(labelText: label),
        value: value,
        items: [
          for (final s in range.index.surahs)
            DropdownMenuItem(value: s.number, child: Text('${appDigits('${s.number}')}. ${s.name.text}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => v == null ? null : _set(() => set(v)),
      );

  Widget _juz(String key, String label, int value, ValueChanged<int> set) => AppDropdown<int>(
        key: ValueKey('$id.$key.juz'),
        decoration: InputDecoration(labelText: label),
        value: value,
        items: [
          for (var j = 1; j <= range.index.juz; j++)
            DropdownMenuItem(value: j, child: Text('hub_q_juz_n'.tr.replaceAll('{n}', appDigits('$j')), overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => v == null ? null : _set(() => set(v)),
      );

  Widget _page(String key, String label, TextEditingController c) => AppNumberField(
      key: ValueKey('$id.$key.page'), controller: c, label: label, min: 1, max: range.index.pages, onChanged: (_) => onChanged());

  @override
  Widget build(BuildContext context) {
    final r = range;
    final (from, to) = switch (r.scope) {
      'pages' => (_page('from', 'hub_q_from_page'.tr, r.fromPage), _page('to', 'hub_q_to_page'.tr, r.toPage)),
      'juz' => (
          _juz('from', 'hub_q_from_juz'.tr, r.fromJuz, (v) {
            r.fromJuz = v;
            if (r.toJuz < v) r.toJuz = v;
          }),
          _juz('to', 'hub_q_to_juz'.tr, r.toJuz, (v) {
            r.toJuz = v;
            if (r.fromJuz > v) r.fromJuz = v;
          }),
        ),
      _ => (
          _surah('from', 'hub_q_from_surah'.tr, r.fromSurah, (v) {
            r.fromSurah = v;
            if (r.toSurah < v) r.toSurah = v;
          }),
          _surah('to', 'hub_q_to_surah'.tr, r.toSurah, (v) {
            r.toSurah = v;
            if (r.fromSurah > v) r.fromSurah = v;
          }),
        ),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppTabs(
        key: ValueKey('$id.scope'),
        expand: true,
        index: kQuranPlanScopes.indexOf(r.scope).clamp(0, 2),
        onChanged: (i) => _set(() => r.scope = kQuranPlanScopes[i]),
        items: [for (final s in kQuranPlanScopes) AppTabItem('hub_q_scope_$s'.tr)],
      ),
      const SizedBox(height: AppSpace.md),
      from,
      const SizedBox(height: AppSpace.sm),
      to,
    ]);
  }
}
