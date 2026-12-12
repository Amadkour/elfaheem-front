// lib/features/admin/content/content_words.dart — the content manager's words and rules, with no page in it: what each
// bank is called, its filters and its form's fields, the values in words, and an error in words (a refusal says who can
// do it). Server: ../back/docs/hubs/api_content.md §2. Strings: `cm_*`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranHubApi;
import 'package:flutter_education_app/features/nahw/admin/nahw_admin_api.dart' show NahwAdminApi, nahwAdminErrorText;
import 'package:flutter_education_app/features/nahw/admin/nahw_exercise_draft.dart' show kNahwEditableKinds, nahwKindName, nahwStageName;

import '../admin_common.dart' show t;
import '../governance/admin_perms.dart';

/// The right of the whole content manager. The server checks it too.
const String kContentPerm = 'learning.manage';
bool contentCanEdit() => AdminPerms.instance.allows(kContentPerm);

/// An error in words; a missing right also says who can give it.
String contentErrorText(Object e) {
  final x = ApiException.from(e);
  if (x.statusCode == 403 && const {null, '', 'admin_only', 'permission_denied'}.contains(x.code)) return 'cm_403'.tr;
  return (x.code ?? '').startsWith('nahw_') ? nahwAdminErrorText(e) : apiErrorText(x);
}

String contentBankName(ContentBank b) => 'cm_b_${b.name}'.tr;

IconData contentBankIcon(ContentBank b) => switch (b) {
      ContentBank.reminders => Icons.notifications_active_outlined,
      ContentBank.quranNotes => Icons.menu_book_rounded,
      ContentBank.nahwRules => Icons.rule_rounded,
      ContentBank.nahwLessons => Icons.auto_stories_rounded,
      ContentBank.nahwExercises => Icons.quiz_outlined,
    };

/// The change history's name of a bank, and back.
String contentTable(ContentBank b) => switch (b) {
      ContentBank.reminders => 'reminders',
      ContentBank.quranNotes => 'quran_notes',
      ContentBank.nahwRules => 'nahw_rules',
      ContentBank.nahwLessons => 'nahw_lessons',
      ContentBank.nahwExercises => 'nahw_exercises',
    };

/// 'cm_x' in words, or [fallback] when a newer server names something this app does not know.
String contentWord(String key, String fallback) => translation.containsKey(key) ? key.tr : fallback;

/// The bank stores the grade as a word of the hadith sciences in Latin letters.
String contentHadithGrade(String g) => switch (g.trim().toLowerCase()) {
      'sahih' => t('صحيح', 'Sahih'),
      'hasan' => t('حسن', 'Hasan'),
      _ => g,
    };

String contentStatusName(String s) => contentWord('cm_v_status_$s', s);

/// A field of a bank, of an import row or of the change history.
String contentFieldName(String field) {
  final f = field.replaceAll(RegExp(r'\[\d+\]'), '').split('.').first;
  return contentWord('cm_f_$f', f);
}

/// An import row the file got wrong, in words. A pick that holds none of its values lists them: the word to read, and
/// what to type in the file when that differs ("Draft (type: draft)").
String contentImportWhyText(String field, String why, List<String> allowed) {
  final base = contentWhyText(why);
  if (why != 'unknown' || allowed.isEmpty) return base;
  final f = field.replaceAll(RegExp(r'\[\d+\]'), '').split('.').first;
  final list = [
    for (final a in allowed)
      if (contentWord('cm_v_${f}_$a', a) case final w when w != a) '$w (${t('اكتب', 'type')}: $a)' else a,
  ];
  return '$base: ${list.join(t('، ', ', '))}';
}

/// Hadith reminders and tajweed notes: only a second person makes them live.
bool contentNeedsReader(ContentBank b, Map<String, dynamic> row) =>
    b == ContentBank.reminders && row['kind'] == 'hadith' || b == ContentBank.quranNotes && row['kind'] == 'tajweed';

String contentItemCount(int n) =>
    countText(n, ar0: 'لا توجد عناصر', ar1: 'عنصر واحد', ar2: 'عنصران', arFew: '{n} عناصر', arMany: '{n} عنصرًا', en0: 'No items', en1: '1 item', en: '{n} items');

// ── the form and the filters as data ─────────────────────────────────────────

enum ContentInput { text, lines, number, pick, toggle, examples, mistakes }

class ContentField {
  const ContentField(
    this.key,
    this.input, {
    this.options = const [],
    this.lookup,
    this.max,
    this.min,
    this.required = false,
    this.ltr = false,
    this.onceOnly = false,
    this.initial,
    this.shown,
  });

  final String key;
  final ContentInput input;

  /// pick: the fixed values (`cm_v_<key>_<value>`), or the name of a [ContentLookups] list.
  final List<Object> options;
  final String? lookup;

  /// text: the longest; number: the range.
  final int? min, max;
  final bool required, ltr;

  /// Never changes after the creation.
  final bool onceOnly;
  final Object? initial;
  final bool Function(Map<String, dynamic> row)? shown;

  String get label => 'cm_f_$key'.tr;
  String? get helper => translation.containsKey('cm_h_$key') ? 'cm_h_$key'.tr : null;
  bool isShown(Map<String, dynamic> row) => shown?.call(row) ?? true;
}

bool _ayah(Map<String, dynamic> r) => r['kind'] == 'ayah';
bool _hadith(Map<String, dynamic> r) => r['kind'] == 'hadith';
bool _surahNote(Map<String, dynamic> r) => r['scope'] == 'surah';
bool _pageNote(Map<String, dynamic> r) => r['scope'] == 'page';

const _statuses = ['draft', 'pending_review', 'approved'];
const kContentBands = ['kg', 'primary', 'middle', 'secondary', 'university'];

/// The form's fields in their order. An exercise has its own editor (NahwExerciseEditor).
List<ContentField> contentFields(ContentBank b) => switch (b) {
      ContentBank.reminders => const [
          ContentField('kind', ContentInput.pick, options: ['ayah', 'hadith'], required: true, initial: 'ayah'),
          ContentField('surah', ContentInput.pick, lookup: 'surah', required: true, shown: _ayah),
          ContentField('ayah_from', ContentInput.number, min: 1, max: 286, required: true, shown: _ayah),
          ContentField('ayah_to', ContentInput.number, min: 1, max: 286, shown: _ayah),
          ContentField('collection', ContentInput.pick, options: ['bukhari', 'muslim'], required: true, shown: _hadith, initial: 'bukhari'),
          ContentField('number', ContentInput.text, required: true, ltr: true, shown: _hadith),
          ContentField('note', ContentInput.lines, max: 500),
          ContentField('source_ref', ContentInput.text, max: 500),
          ContentField('status', ContentInput.pick, options: _statuses, required: true, initial: 'draft'),
        ],
      ContentBank.quranNotes => const [
          ContentField('kind', ContentInput.pick, options: ['tajweed', 'info'], required: true, initial: 'info'),
          ContentField('scope', ContentInput.pick, options: ['surah', 'page'], required: true, initial: 'surah'),
          ContentField('ref_no', ContentInput.pick, lookup: 'surah', required: true, shown: _surahNote),
          ContentField('ref_no', ContentInput.number, min: 1, max: 604, required: true, shown: _pageNote),
          ContentField('ayah_from', ContentInput.number, min: 1, max: 286, shown: _surahNote),
          ContentField('ayah_to', ContentInput.number, min: 1, max: 286, shown: _surahNote),
          ContentField('lang', ContentInput.pick, options: ['ar', 'en'], required: true, initial: 'ar'),
          ContentField('title', ContentInput.text, max: 200),
          ContentField('body', ContentInput.lines, max: 4000, required: true),
          ContentField('source_ref', ContentInput.text, max: 500),
          ContentField('sort', ContentInput.number, min: -9999, max: 9999, initial: 0),
          ContentField('status', ContentInput.pick, options: _statuses, required: true, initial: 'draft'),
        ],
      ContentBank.nahwRules => const [
          ContentField('title_ar', ContentInput.text, max: 200, required: true),
          ContentField('title_en', ContentInput.text, max: 200, required: true, ltr: true),
          ContentField('key', ContentInput.text, max: 40, required: true, ltr: true, onceOnly: true),
          ContentField('band', ContentInput.pick, options: kContentBands),
          ContentField('level', ContentInput.pick, options: [1, 2, 3, 4], required: true, initial: 1),
          ContentField('summary', ContentInput.lines, max: 4000),
          ContentField('sort', ContentInput.number, min: -9999, max: 9999, initial: 0),
          ContentField('active', ContentInput.toggle, initial: true),
        ],
      ContentBank.nahwLessons => const [
          ContentField('level_id', ContentInput.pick, lookup: 'level_id', required: true),
          ContentField('title_ar', ContentInput.text, max: 200, required: true),
          ContentField('title_en', ContentInput.text, max: 200, required: true, ltr: true),
          ContentField('rule_key', ContentInput.pick, lookup: 'rule_key'),
          ContentField('body_ar', ContentInput.lines, max: 20000),
          ContentField('examples', ContentInput.examples),
          ContentField('mistakes', ContentInput.mistakes),
          ContentField('sort', ContentInput.number, min: -9999, max: 9999, initial: 0),
          ContentField('active', ContentInput.toggle, initial: true),
        ],
      ContentBank.nahwExercises => const [],
    };

/// The server's filters of a bank, besides the search.
List<ContentField> contentFilters(ContentBank b) => switch (b) {
      ContentBank.reminders => const [
          ContentField('kind', ContentInput.pick, options: ['ayah', 'hadith']),
          ContentField('status', ContentInput.pick, options: [..._statuses, 'rejected']),
          ContentField('surah', ContentInput.pick, lookup: 'surah'),
        ],
      ContentBank.quranNotes => const [
          ContentField('kind', ContentInput.pick, options: ['tajweed', 'info']),
          ContentField('scope', ContentInput.pick, options: ['surah', 'page']),
          ContentField('lang', ContentInput.pick, options: ['ar', 'en']),
          ContentField('status', ContentInput.pick, options: [..._statuses, 'rejected']),
        ],
      ContentBank.nahwRules => const [
          ContentField('band', ContentInput.pick, options: kContentBands),
          ContentField('level', ContentInput.pick, options: [1, 2, 3, 4]),
          ContentField('active', ContentInput.pick, options: [true, false]),
        ],
      ContentBank.nahwLessons => const [
          ContentField('level_id', ContentInput.pick, lookup: 'level_id'),
          ContentField('rule_key', ContentInput.pick, lookup: 'rule_key'),
          ContentField('active', ContentInput.pick, options: [true, false]),
        ],
      ContentBank.nahwExercises => const [
          ContentField('level_id', ContentInput.pick, lookup: 'level_id'),
          ContentField('rule_key', ContentInput.pick, lookup: 'rule_key'),
          ContentField('kind', ContentInput.pick, lookup: 'exercise_kind'),
          ContentField('stage', ContentInput.pick, lookup: 'exercise_stage'),
          ContentField('difficulty', ContentInput.pick, options: [1, 2, 3, 4, 5]),
          ContentField('active', ContentInput.pick, options: [true, false]),
        ],
    };

/// Lists the fields choose from: the surahs, the grammar levels and rules. One that could not be read is empty (the
/// form then takes the number itself).
class ContentLookups {
  ContentLookups({AdminContentApi? api, NahwAdminApi? nahw, QuranHubApi? quran})
      : _api = api ?? AdminContentApi(),
        _nahw = nahw ?? NahwAdminApi(),
        _quran = quran ?? QuranHubApi();

  final AdminContentApi _api;
  final NahwAdminApi _nahw;
  final QuranHubApi _quran;
  final Map<String, Map<Object, HubText>> _lists = {};

  Future<void> _read(String name, Future<Map<Object, HubText>> Function() f) async {
    if ((_lists[name] ?? const {}).isNotEmpty) return;
    try {
      _lists[name] = await f();
    } catch (_) {}
  }

  Future<void> load(ContentBank b) => Future.wait([
        if (b == ContentBank.reminders || b == ContentBank.quranNotes || b == ContentBank.nahwLessons)
          _read('surah', () async => {for (final s in (await _quran.surahs()).surahs) s.number: s.name}),
        if (b == ContentBank.nahwLessons || b == ContentBank.nahwExercises) ...[
          _read('level_id', () async => {for (final l in await _nahw.levels()) l.id: HubText(l.titleAr, l.titleEn)}),
          _read('rule_key', () async => {
                for (final r in (await _api.list(ContentBank.nahwRules, limit: 200)).items) hubStr(r.raw['key']): r.title,
              }),
        ],
      ]);

  Map<Object, String> options(ContentField f) => switch (f.lookup) {
        null => {for (final o in f.options) o: contentValueText(f.key, o)},
        'surah' => {for (final e in (_lists['surah'] ?? const <Object, HubText>{}).entries) e.key: '${appDigits('${e.key}')}. ${e.value.text}'},
        'exercise_kind' => {for (final k in [...kNahwEditableKinds, 'order']) k: nahwKindName(k)},
        'exercise_stage' => {for (final k in const ['example', 'practice', 'test']) k: nahwStageName(k)},
        final l => {for (final e in (_lists[l] ?? const <Object, HubText>{}).entries) e.key: e.value.text},
      };

  /// The name of one value ('' when unknown).
  String name(String lookup, Object? v) => v == null ? '' : _lists[lookup]?[v]?.text ?? '';
}

/// One stored value in words (the filters, the facts and the change history).
String contentValueText(String field, Object? v) {
  if (v == null || v == '') return '—';
  if (v is bool) return contentWord('cm_v_${field}_$v', v ? 'cm_yes'.tr : 'cm_no'.tr);
  if (field == 'level' || field == 'difficulty') return 'cm_v_${field}_n'.tr.replaceAll('{n}', appDigits('$v'));
  if (v is num) return appDigits('$v');
  if (v is List) return v.isEmpty ? '—' : contentItemCount(v.length);
  if (v is Map) {
    final t = HubText(hubStr(v['ar']), hubStr(v['en']));
    return t.isEmpty ? [for (final e in v.entries) if (e.value is! Map && e.value is! List) '${e.value}'].join('، ') : t.text;
  }
  if (field.endsWith('_at')) {
    final at = hubUtc(v);
    if (at != null) return appDigits(AppTime.dateTime(at));
  }
  if (field == 'platforms_off') {
    return switch ('$v') {
      'android' => t('أندرويد', 'Android'),
      'ios' => t('آيفون', 'iPhone'),
      'web' => t('المتصفح', 'Web'),
      _ => '$v',
    };
  }
  return contentWord('cm_v_${field}_$v', '$v');
}

/// The server's note on a revert ("#3 before: why") in words; any other note as it is.
String contentRevisionNote(String note) {
  final m = RegExp(r'^#(\d+) (before|after)(?:: ([\s\S]*))?$').firstMatch(note.trim());
  if (m == null) return note;
  final n = appDigits(m[1]!);
  final what = m[2] == 'before' ? t('تراجُع عن التغيير رقم $n', 'Change $n was undone') : t('رجوع إلى النسخة رقم $n', 'Version $n was brought back');
  return [what, if ((m[3] ?? '').trim().isNotEmpty) m[3]!.trim()].join(AppConfig.lang == 'ar' ? '، ' : ', ');
}
