// lib/features/hubs/reminders_hub.dart — the daily ayah / hadith reminder and the "Learn" notes of the Quran hub.
// Server: B6, ../back/docs/hubs/api_content.md §1.
//
//   GET  /api/v1/me/reminder/next        HubReminderState. The home card needs no request: `reminder` of GET /me/home is
//                                        the same object (HubReminder.from(home['reminder']))
//   POST /api/v1/me/reminder/{id}/seen   when the card was really shown or opened (repeat calls are fine)
//   GET  /api/v1/quran/notes?surah|page  [QuranNote]
//
// The choices (how many a week, which kinds, notify) are QuranHubApi.hub / saveHub. Texts are shown whole, as sent.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';

import 'hubs_json.dart';
import 'quran_hub.dart' show QuranAttribution;

const String kQuranLearnFeature = 'quran.learn';
const String kQuranRemindersFeature = 'quran.reminders';
bool quranLearnOff() => AppConfig.disableList.contains(kQuranLearnFeature);
bool quranRemindersOff() => AppConfig.disableList.contains(kQuranRemindersFeature);

/// The ayat of a reminder.
class ReminderAyah {
  const ReminderAyah({required this.surah, required this.surahName, this.from = 0, this.to = 0, this.ref = '', this.ayat = const [], this.attribution});

  static ReminderAyah? parse(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return ReminderAyah(
      surah: hubInt(m['surah']),
      surahName: HubText.fields(m, 'surah_name'),
      from: hubInt(m['ayah_from']),
      to: hubInt(m['ayah_to'], hubInt(m['ayah_from'])),
      ref: hubStr(m['ref']),
      ayat: [for (final a in hubMaps(m['ayat'])) (ayah: hubInt(a['ayah']), text: hubStr(a['text']))],
      attribution: QuranAttribution.from(m['attribution']),
    );
  }

  final int surah, from, to;
  final HubText surahName;
  final String ref;
  final List<({int ayah, String text})> ayat;
  final QuranAttribution? attribution;
}

class ReminderHadith {
  const ReminderHadith({required this.id, required this.collection, required this.collectionName, this.number = '', this.grade = '', required this.text});

  static ReminderHadith? parse(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return ReminderHadith(
      id: hubInt(m['id']),
      collection: hubStr(m['collection']),
      collectionName: HubText.fields(m, 'collection'),
      number: hubStr(m['number']),
      grade: hubStr(m['grade']),
      text: hubStr(m['text']),
    );
  }

  final int id;

  /// `bukhari` | `muslim`.
  final String collection;
  final HubText collectionName;
  final String number, grade, text;
}

/// Exactly one of [ayah] / [hadith] is set.
class HubReminder {
  const HubReminder({required this.id, this.kind = 'ayah', this.note, this.sourceRef = '', this.seen = false, this.ayah, this.hadith});

  static HubReminder? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    final ayah = ReminderAyah.parse(m['ayah']), hadith = ReminderHadith.parse(m['hadith']);
    if (ayah == null && hadith == null) return null;
    return HubReminder(
      id: hubInt(m['id']),
      kind: hubStr(m['kind']),
      note: hubStrN(m['note']),
      sourceRef: hubStr(m['source_ref']),
      seen: m['seen'] == true,
      ayah: ayah,
      hadith: hadith,
    );
  }

  final int id;
  final String kind, sourceRef;
  final String? note;
  final bool seen;
  final ReminderAyah? ayah;
  final ReminderHadith? hadith;
}

/// [state]: `ready` | `not_today` ([nextDate] says when) | `off` | `empty`.
class HubReminderState {
  const HubReminderState({this.state = 'off', this.date, this.nextDate, this.reminder});

  factory HubReminderState.fromJson(Object? v) {
    final m = hubMap(v);
    return HubReminderState(
      state: hubStrN(m['state']) ?? 'off',
      date: DateTime.tryParse(hubStr(m['date'])),
      nextDate: DateTime.tryParse(hubStr(m['next_date'])),
      reminder: HubReminder.from(m['reminder']),
    );
  }

  final String state;

  /// Plain days (the student's own calendar), not instants.
  final DateTime? date, nextDate;
  final HubReminder? reminder;
}

/// A note of the "Learn" page.
class QuranNote {
  const QuranNote({
    required this.id,
    this.scope = 'surah',
    this.refNo = 0,
    this.ayahFrom,
    this.ayahTo,
    this.kind = 'info',
    this.lang = 'ar',
    this.title = '',
    required this.body,
    this.sourceRef = '',
  });

  factory QuranNote.fromJson(Map<String, dynamic> m) => QuranNote(
        id: hubInt(m['id']),
        scope: hubStr(m['scope']),
        refNo: hubInt(m['ref_no']),
        ayahFrom: hubIntN(m['ayah_from']),
        ayahTo: hubIntN(m['ayah_to']),
        kind: hubStr(m['kind']),
        lang: hubStr(m['lang']),
        title: hubStr(m['title']),
        body: hubStr(m['body']),
        sourceRef: hubStr(m['source_ref']),
      );

  final int id, refNo;

  /// `surah` | `page`.
  final String scope;
  final int? ayahFrom, ayahTo;

  /// `tajweed` | `info`.
  final String kind;
  final String lang, title, body, sourceRef;
}

class RemindersHubApi {
  RemindersHubApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  Future<HubReminderState> next() async => HubReminderState.fromJson(await _api.get('/api/v1/me/reminder/next'));

  Future<void> seen(int id) => _api.post('/api/v1/me/reminder/$id/seen');

  Future<List<QuranNote>> surahNotes(int surah, {String? lang}) => _notes({'surah': surah, 'lang': ?lang});

  /// A page also gets the surah notes about its ayat.
  Future<List<QuranNote>> pageNotes(int page, {String? lang}) => _notes({'page': page, 'lang': ?lang});

  Future<List<QuranNote>> _notes(Map<String, dynamic> q) async {
    final r = await readThrough('quran.hub.notes.$q', () => _api.get('/api/v1/quran/notes', queryParams: q));
    return [for (final n in hubMaps(hubMap(r)['items'])) QuranNote.fromJson(n)];
  }
}
