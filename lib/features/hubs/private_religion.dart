// lib/features/hubs/private_religion.dart — the student's optional religion choice (server: B4, api_private.md).
//
//   GET    /api/v1/legal/consents/religion   the consent text (public: the sign-up shows it)
//   GET | PUT | DELETE /api/v1/me/private/religion
//
// RULES, kept here and by every screen that uses this file:
//   * the value lives in the widget's memory only: no readThrough, outbox, storage, analytics event or log line (the
//     debug log never prints a body of `/me/private/…`, isPrivateLogPath in core/api_client.dart);
//   * nothing is pre-selected, the field is never required, only the signed-in owner sees it;
//   * the consent text is shown first and the `version` shown is what is sent;
//   * `asked: false` (a child account made by a parent) hides the field;
//   * while a super admin views the app as somebody else no call is made at all.
// Sign-up: [religionSignUpFields] adds the two optional fields of POST /auth/register; they can never fail it.
// Kill switch `profile.religion`.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart';

import 'hubs_json.dart';

const String kReligionFeature = 'profile.religion';
bool religionOff() => AppConfig.disableList.contains(kReligionFeature);

/// The consent text to show before saving.
class ReligionConsent {
  const ReligionConsent({
    required this.version,
    this.country = '',
    this.values = const [],
    this.labels = const {},
    this.title = const HubText('', ''),
    this.intro = const HubText('', ''),
    this.law = const HubText('', ''),
    this.points = const [],
    this.accept = const HubText('', ''),
    this.decline = const HubText('', ''),
    this.withdraw = const HubText('', ''),
  });

  factory ReligionConsent.fromJson(Object? v) {
    final m = hubMap(v);
    return ReligionConsent(
      version: hubStr(m['version']),
      country: hubStr(m['country']),
      values: hubStrs(m['values']),
      labels: {for (final e in hubMap(m['value_labels']).entries) e.key: HubText.of(e.value)},
      title: HubText.of(m['title']),
      intro: HubText.of(m['intro']),
      law: HubText.of(m['law']),
      points: [for (final p in hubMaps(m['points'])) HubText.of(p)],
      accept: HubText.of(m['accept']),
      decline: HubText.of(m['decline']),
      withdraw: HubText.of(m['withdraw']),
    );
  }

  final String version, country;

  /// `muslim` | `christian` | `other` | `prefer_not`, in the order to show.
  final List<String> values;
  final Map<String, HubText> labels;
  final HubText title, intro, law, accept, decline, withdraw;
  final List<HubText> points;
}

/// The student's own answer. It has no `toString` that tells the value.
class ReligionChoice {
  const ReligionChoice({this.asked = true, this.value, this.values = const [], this.updatedAt, this.consentGiven, this.consentVersion = '', this.quranHubSwitchedOn = false});

  factory ReligionChoice.fromJson(Object? v) {
    final m = hubMap(v);
    return ReligionChoice(
      asked: m['asked'] != false,
      value: hubStrN(m['value']),
      values: hubStrs(m['values']),
      updatedAt: hubUtc(m['updated_at']),
      consentGiven: hubStrN(hubMap(m['consent'])['version']),
      consentVersion: hubStr(m['consent_version']),
      quranHubSwitchedOn: m['quran_hub_switched_on'] == true,
    );
  }

  /// False = hide the field.
  final bool asked;

  /// Null = nothing saved.
  final String? value;
  final List<String> values;
  final DateTime? updatedAt;

  /// The version agreed to, and the current text's.
  final String? consentGiven;
  final String consentVersion;

  /// After a save: the Quran hub was switched on by it (read QuranHubApi.hub again).
  final bool quranHubSwitchedOn;
}

/// The two optional fields of POST /auth/register (empty when nothing was chosen, or without the consent shown).
Map<String, dynamic> religionSignUpFields(String? value, ReligionConsent? consent) => value == null || consent == null || consent.version.isEmpty
    ? const {}
    : {'religion': value, 'religion_consent_version': consent.version};

class ReligionApi {
  ReligionApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  /// The consent text has nothing private in it.
  Future<ReligionConsent> consent() async => ReligionConsent.fromJson(await _api.get('/api/v1/legal/consents/religion', auth: false));

  Future<ReligionChoice> load() async {
    _ownerOnly();
    return ReligionChoice.fromJson(await _api.get('/api/v1/me/private/religion'));
  }

  /// 409 `consent_outdated`: load [consent] again, show it, send its version.
  Future<ReligionChoice> save(String value, {required String consentVersion}) async {
    _ownerOnly();
    return ReligionChoice.fromJson(await _api.put('/api/v1/me/private/religion', body: {'value': value, 'consent_version': consentVersion}));
  }

  /// Withdraw: the value is deleted for good; the Quran hub switch stays as it is.
  Future<ReligionChoice> withdraw() async {
    _ownerOnly();
    return ReligionChoice.fromJson(await _api.delete('/api/v1/me/private/religion'));
  }

  /// "View as" never asks (the server refuses it too).
  void _ownerOnly() {
    if (ViewAsState.active) {
      throw const ApiException(statusCode: 403, message: '', code: 'private_field', type: ApiErrorType.forbidden);
    }
  }
}
