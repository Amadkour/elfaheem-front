// Shared by hubs_private_test.dart and the review renders of U4: the consent text as the server sends it (EG), the
// Quran text of test/fixtures/hubs/quran_reader.json (Tanzil, verbatim) and fakes that answer without a network. The
// hadith is a stand-in sentence, not a hadith: none is ever written from memory.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/hubs/private_religion.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';

Map<String, dynamic> _json(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void loadPrivateStrings() {
  if (translation.isEmpty) translation = _json('assets/translation.json');
  final f = File('docs/hubs/strings/new_u4.json');
  if (f.existsSync()) translation.addAll(_json(f.path));
}

ReligionConsent demoConsent({String? version}) =>
    ReligionConsent.fromJson({..._json('test/fixtures/hubs/consent_religion.json'), 'version': ?version});

class FakeReligion extends ReligionApi {
  FakeReligion({this.asked = true, this.value, this.loadError, this.version = 'EG-1', this.switchesHub = false});

  bool asked, switchesHub;
  String? value;
  Object? loadError;

  /// The text's current version.
  String version;
  String? _given;
  final calls = <String>[];

  ReligionChoice _choice([bool hub = false]) => ReligionChoice(
        asked: asked,
        value: value,
        values: demoConsent().values,
        consentGiven: value == null ? null : _given ?? version,
        consentVersion: version,
        quranHubSwitchedOn: hub,
      );

  @override
  Future<ReligionConsent> consent() async {
    calls.add('consent');
    return demoConsent(version: version);
  }

  @override
  Future<ReligionChoice> load() async {
    calls.add('load');
    if (loadError != null) throw loadError!;
    return _choice();
  }

  @override
  Future<ReligionChoice> save(String v, {required String consentVersion}) async {
    calls.add('save $v $consentVersion');
    if (consentVersion != version) {
      throw const ApiException(statusCode: 409, message: 'x', code: 'consent_outdated', type: ApiErrorType.conflict);
    }
    value = v;
    _given = consentVersion;
    return _choice(switchesHub);
  }

  @override
  Future<ReligionChoice> withdraw() async {
    calls.add('withdraw');
    value = null;
    return _choice();
  }
}

class FakeQuranHub extends QuranHubApi {
  FakeQuranHub([this.state = const QuranHubState(enabled: true, chosen: true)]);

  QuranHubState state;
  final saved = <Map<String, Object?>>[];

  @override
  Future<QuranHubState> hub() async => state;

  @override
  Future<QuranHubState> saveHub({bool? enabled, int? reminderPerWeek, List<String>? reminderKinds, bool? notify, int? dailyGoalAyat}) async {
    saved.add({'enabled': ?enabled, 'per_week': ?reminderPerWeek, 'kinds': ?reminderKinds, 'notify': ?notify});
    return state = QuranHubState(
      enabled: enabled ?? state.enabled,
      chosen: true,
      reminderPerWeek: reminderPerWeek ?? state.reminderPerWeek,
      reminderKinds: reminderKinds ?? state.reminderKinds,
      notify: notify ?? state.notify,
    );
  }
}

class FakeReminders extends RemindersHubApi {
  FakeReminders([this.state = const HubReminderState(state: 'off')]);

  HubReminderState state;
  final seenIds = <int>[];

  @override
  Future<HubReminderState> next() async => state;

  @override
  Future<void> seen(int id) async => seenIds.add(id);
}

/// `reminder` of /me/home: the first [ayat] ayat of surah 67.
Map<String, dynamic> ayahReminderJson({int ayat = 2, bool seen = false, String? note}) {
  final s = _json('test/fixtures/hubs/quran_reader.json')['surah_67'] as Map<String, dynamic>;
  final list = (s['ayat'] as List).cast<Map<String, dynamic>>().take(ayat).toList();
  final info = s['surah'] as Map<String, dynamic>;
  return {
    'id': 12,
    'kind': 'ayah',
    'note': note,
    'source_ref': 'Quran 67:1-$ayat',
    'seen': seen,
    'hadith': null,
    'ayah': {
      'surah': 67,
      'surah_name_ar': info['name_ar'],
      'surah_name_en': info['name_en'],
      'ayah_from': 1,
      'ayah_to': ayat,
      'ref': '67:1-$ayat',
      'ayat': [for (final a in list) {'ayah': a['ayah'], 'text': a['text']}],
      'attribution': s['attribution'],
    },
  };
}

const demoHadithText = 'هنا نص الحديث كاملًا كما يصل من الخادم، دون اختصار أو تعديل، وقد يمتد على أكثر من سطر في الشاشة الصغيرة.';
const demoHadithRef = 'Sahih Muslim, hadith-api no. 6853 (book 48)';

Map<String, dynamic> hadithReminderJson({bool seen = false}) => {
      'id': 31,
      'kind': 'hadith',
      'note': null,
      'source_ref': demoHadithRef,
      'seen': seen,
      'ayah': null,
      'hadith': {
        'id': 9, 'collection': 'muslim', 'collection_ar': 'صحيح مسلم', 'collection_en': 'Sahih Muslim', 'number': '6853', //
        'numbering': 'hadith-api', 'grade': '', 'text': demoHadithText,
      },
    };
