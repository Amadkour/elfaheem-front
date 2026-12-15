// Review renders of hubs U4, 390x844 and 1360x900, ar / en, light / dark, next to D:/platform/redesign-ref/ref/student/
// 001_* (home), 015_* (terms sheet), 016_* (study step). Not a CI suite. No real person in any of them.
//
//   flutter test test/visual/redesign/private_hub_golden_test.dart --update-goldens [--plain-name home]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/home/student/home_screen.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart';
import 'package:flutter_education_app/features/profile/private/religion_field.dart';
import 'package:flutter_education_app/features/profile/private/religion_sheet.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../ui/hubs_private_demo.dart';
import 'kit_golden_harness.dart';

late StorageService _storage;

Finder _k(String k) => find.byKey(ValueKey(k));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Widget _home(Map<String, dynamic> reminder) => SingleChildScrollView(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: AppAreaScope(
        area: AppArea.home,
        child: StudentHomeBody(
          onTab: (_) {},
          data: StudentHomeData(
            now: DateTime.utc(2026, 12, 8, 9),
            home: MeHome.fromJson({
              'role': 'student',
              'today_date': '2026-12-08',
              'courses_progress': [
                {'course_id': 1, 'name_ar': 'الرياضيات', 'name_en': 'Mathematics', 'progress': 38},
                {'course_id': 2, 'name_ar': 'الفيزياء', 'name_en': 'Physics', 'progress': 64},
              ],
              'reminder': reminder,
            }),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    loadPrivateStrings();
  });
  late FakeApi api;
  setUp(() {
    mockRequestPlugins();
    api = FakeApi({
      'GET /api/v1/me/study-profile': (_) => {
            'profile': {'stage': 'secondary', 'grade': 2, 'track': 'science'},
            'settings': {'signup_step': true, 'home_prompt': true, 'required': []},
            'missing': [],
          },
    }, fallback: (_) => const <String, dynamic>{}, latency: const Duration(milliseconds: 10))
      ..install();
  });
  tearDown(() => api.uninstall());

  Future<void> shot(WidgetTester t, String name, Widget Function() b, {bool scaffold = true, bool root = false, bool grow = true, Future<void> Function(WidgetTester)? act}) =>
      kitRender(t, 'u4_$name', b, storage: _storage, scaffold: scaffold, root: root, grow: grow, act: act);

  Widget opener(FakeReligion r) => SdArea(
        area: AppArea.me,
        child: Builder(
          builder: (c) => Center(child: TextButton(key: const ValueKey('go'), onPressed: () => showReligionSheet(c, api: r, onSave: (_) async {}), child: const SizedBox())),
        ),
      );

  testWidgets('home ayah', (t) => shot(t, 'home_ayah', () => _home(ayahReminderJson(ayat: 2))));
  testWidgets('home hadith', (t) => shot(t, 'home_hadith', () => _home(hadithReminderJson())));
  testWidgets('consent', (t) => shot(t, 'consent', () => opener(FakeReligion()), root: true, grow: false, act: (t) => _tap(t, _k('go'))));
  testWidgets('agree', (t) => shot(t, 'agree', () => opener(FakeReligion()), root: true, grow: false, act: (t) async {
        await _tap(t, _k('go'));
        if (_k('religion.agree').evaluate().isEmpty) await _tap(t, _k('religion.to_end'));
      }));
  testWidgets('values', (t) => shot(t, 'values', () => opener(FakeReligion()), root: true, grow: false, act: (t) async {
        await _tap(t, _k('go'));
        if (_k('religion.agree').evaluate().isEmpty) await _tap(t, _k('religion.to_end'));
        await _tap(t, _k('religion.agree'));
      }));
  testWidgets('field', (t) => shot(t, 'field', () => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: SdArea(
          area: AppArea.me,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.form.max),
              child: Column(children: [
                ReligionSection(api: FakeReligion()),
                ReligionSection(api: FakeReligion(value: 'prefer_not'), padding: const EdgeInsets.only(top: AppSpace.md)),
              ]),
            ),
          ),
        ),
      )));
  testWidgets('sign-up step', (t) {
    final busy = ValueNotifier(false);
    addTearDown(busy.dispose);
    return shot(
        t,
        'signup',
        () => StudyProfileStepPage(
              initial: const StudyProfile(stage: 'secondary', grade: 2),
              settings: const StudySettings(signupStep: true),
              busy: busy,
              onSubmit: (_) async {},
              onReligion: (_) {},
            ),
        scaffold: false);
  });
  testWidgets('settings', (t) => shot(
      t,
      'settings',
      () => QuranSettingsPage(
            hub: FakeQuranHub(const QuranHubState(enabled: true, chosen: true, reminderPerWeek: 3)),
            reminders: FakeReminders(HubReminderState(state: 'not_today', nextDate: DateTime(2026, 12, 10))),
          ),
      scaffold: false));
  testWidgets('settings off', (t) => shot(
      t, 'settings_off', () => QuranSettingsPage(hub: FakeQuranHub(const QuranHubState()), reminders: FakeReminders()), scaffold: false));
}
