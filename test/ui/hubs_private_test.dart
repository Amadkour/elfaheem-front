// Hubs U4: the private religion field (consent first, nothing marked, skipping costs nothing, one tap to withdraw, the
// value in widget memory only), the Quran section's settings and the daily reminder's card: what each must do, and no
// overflow on a phone and a wide window, ar / en, text 1.3.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/offline/sync/read_cache.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/auth/auth_step_progress.dart';
import 'package:flutter_education_app/features/home/student/home_screen.dart';
import 'package:flutter_education_app/features/hubs/private_religion.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminder_card.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart';
import 'package:flutter_education_app/features/profile/private/religion_field.dart';
import 'package:flutter_education_app/features/profile/private/religion_sheet.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'hubs_private_demo.dart';
import 'layout_harness.dart';

class _KeptReads extends ReadCache {
  final bodies = <String, Object?>{};

  @override
  Future<void> put(String key, Object? body, {String? etag}) async => bodies[key] = body;
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<void> _frames(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _frames(t);
}

Future<void> _phone(WidgetTester t, Widget w, {Size size = const Size(390, 844)}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(layoutHost(w, scale: 1));
  await _frames(t, 4);
}

/// The consent text to its end, "I agree", then [value].
Future<void> _agree(WidgetTester t) async {
  if (_k('religion.agree').evaluate().isEmpty) await _tap(t, _k('religion.to_end'));
  await _tap(t, _k('religion.agree'));
}

Widget _section(FakeReligion api) => SingleChildScrollView(child: ReligionSection(api: api));

void main() {
  late StorageService storage;

  setUpAll(loadPrivateStrings);
  setUp(() async {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    storage = await StorageService.getInstance();
  });
  tearDown(() {
    AppConfig.disableList = [];
    if (ViewAsState.active) ViewAsState.instance.stop();
  });

  group('religion', () {
    testWidgets('the whole text comes first, nothing is marked, the shown version is sent', (t) async {
      final api = FakeReligion();
      await _phone(t, _section(api));
      expect(_k('religion.value'), findsNothing);
      await _tap(t, _k('religion.edit'));

      final k = demoConsent();
      for (final text in [k.title, k.intro, k.law, ...k.points]) {
        expect(find.text(text.ar), findsOneWidget);
      }
      // not before the end of the text was on screen
      expect(_k('religion.agree'), findsNothing);
      expect(_k('religion.decline'), findsOneWidget);
      await _agree(t);

      for (final v in k.values) {
        expect(t.widget<AppChip>(_k('religion.value.$v')).selected, isFalse);
      }
      await t.tap(_k('religion.save'), warnIfMissed: false);
      await _frames(t);
      expect(api.calls, ['load', 'consent']);

      await _tap(t, _k('religion.value.other'));
      await _tap(t, _k('religion.save'));
      expect(api.calls.last, 'save other EG-1');
      expect(find.text('ديانة أخرى'), findsOneWidget);
      // nothing about it on the device
      final prefs = await SharedPreferences.getInstance();
      expect({for (final x in prefs.getKeys()) x: '${prefs.get(x)}'}.toString(), isNot(contains('religion')));
    });

    testWidgets('declining sends nothing', (t) async {
      final api = FakeReligion();
      await _phone(t, _section(api));
      await _tap(t, _k('religion.edit'));
      await _tap(t, _k('religion.decline'));
      expect(_k('religion.consent'), findsNothing);
      expect(api.calls, ['load', 'consent']);
    });

    testWidgets('change needs no second reading of the same text; one tap withdraws', (t) async {
      final api = FakeReligion(value: 'other');
      await _phone(t, _section(api));
      expect(find.text('ديانة أخرى'), findsOneWidget);
      await _tap(t, _k('religion.edit'));
      expect(_k('religion.consent'), findsNothing);
      await _tap(t, _k('religion.value.prefer_not'));
      await _tap(t, _k('religion.save'));
      expect(api.calls.last, 'save prefer_not EG-1');
      await _tap(t, _k('religion.remove'));
      expect(api.calls.last, 'withdraw');
      expect(_k('religion.value'), findsNothing);
      expect(_k('religion.remove'), findsNothing);
    });

    testWidgets('a text that changed is shown again before anything is saved', (t) async {
      final api = FakeReligion();
      await _phone(t, _section(api));
      await _tap(t, _k('religion.edit'));
      await _agree(t);
      await _tap(t, _k('religion.value.other'));
      api.version = 'EG-2';
      await _tap(t, _k('religion.save'));
      expect(api.value, isNull);
      expect(_k('religion.consent'), findsOneWidget);
      await _agree(t);
      await _tap(t, _k('religion.save'));
      expect(api.calls.last, 'save other EG-2');
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('not asked, switched off, "view as", refused: no field', (t) async {
      for (final (name, api, before) in <(String, FakeReligion, void Function())>[
        ('not asked', FakeReligion(asked: false), () {}),
        ('refused', FakeReligion(loadError: const ApiException(statusCode: 403, message: '', code: 'private_field', type: ApiErrorType.forbidden)), () {}),
        ('older server', FakeReligion(loadError: const ApiException(statusCode: 404, message: '', type: ApiErrorType.notFound)), () {}),
        ('kill switch', FakeReligion(value: 'other'), () => AppConfig.disableList = [kReligionFeature]),
      ]) {
        before();
        await t.pumpWidget(const SizedBox());
        await _phone(t, _section(api));
        expect(_k('religion.card'), findsNothing, reason: name);
        AppConfig.disableList = [];
      }
      final api = FakeReligion(value: 'other');
      ViewAsState.instance.start(id: 5, name: 'x', role: 'student');
      await t.pumpWidget(const SizedBox());
      await _phone(t, _section(api));
      expect(_k('religion.card'), findsNothing);
      expect(api.calls, isEmpty);
    });

    testWidgets('no connection: a retry, in words that name nothing', (t) async {
      final api = FakeReligion(loadError: const ApiException(statusCode: 0, message: '', type: ApiErrorType.network));
      await _phone(t, _section(api));
      expect(find.textContaining('الديانة'), findsNothing);
      api.loadError = null;
      await _tap(t, _k('religion.retry'));
      expect(_k('religion.edit'), findsOneWidget);
    });

    testWidgets('the sign-up: optional, and "skip" drops it', (t) async {
      final busy = ValueNotifier(false);
      addTearDown(busy.dispose);
      final kept = <ReligionPick?>[];
      final sent = <StudyProfile>[];
      final fake = FakeApi(const {}, fallback: (_) => const <String, dynamic>{})..install();
      addTearDown(fake.uninstall);
      Widget step({ReligionPick? pick, bool field = true}) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
              ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
            ],
            child: layoutHost(
              StudyProfileStepPage(
                initial: const StudyProfile(stage: 'secondary', grade: 1),
                settings: const StudySettings(signupStep: true),
                busy: busy,
                onSubmit: (v) async => sent.add(v),
                religion: pick,
                onReligion: field ? kept.add : null,
              ),
              scale: 1,
              scaffold: false,
            ),
          );
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 2400);
      addTearDown(t.view.reset);
      await t.pumpWidget(step());
      await _frames(t);
      expect(_k('religion.edit'), findsOneWidget);
      await _tap(t, _k('study.submit'));
      expect((sent.length, kept.length), (1, 0));

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(step(pick: ReligionPick('other', demoConsent())));
      await _frames(t);
      expect(find.text('ديانة أخرى'), findsOneWidget);
      await _tap(t, _k('religion.remove'));
      expect(kept.last, isNull);

      await t.pumpWidget(const SizedBox());
      kept.clear();
      await t.pumpWidget(step(pick: ReligionPick('other', demoConsent())));
      await _frames(t);
      await _tap(t, find.descendant(of: find.byType(AuthStepProgress), matching: find.byType(TextButton)));
      expect((sent.length, kept.length, kept.last), (2, 1, null));

      AppConfig.disableList = [kReligionFeature];
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(step());
      await _frames(t);
      expect(_k('religion.edit'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('POST /auth/register carries the two fields only when they were chosen', (t) async {
      final bodies = <Map>[];
      final fake = FakeApi({
        'POST /api/v1/auth/register': (o) {
          bodies.add(o.data is String ? jsonDecode(o.data as String) as Map : o.data as Map);
          return {'gmail': 'a@b.c', 'pending_channels': ['email']};
        },
      })
        ..install();
      addTearDown(fake.uninstall);
      final auth = MyAuthProvider(storage: storage);
      auth.selectedRole = auth.roles.firstWhere((r) => r['text'] == 'student');
      Future<void> register(ReligionPick? p) async {
        final done = auth.register(name: 'n', gmail: 'a@b.c', password: 'p', privateFields: religionSignUpFields(p?.value, p?.consent));
        await _frames(t);
        expect(await done, isTrue);
      }

      await register(null);
      expect(bodies.last.keys.where((k) => '$k'.contains('religion')), isEmpty);
      await register(ReligionPick('other', demoConsent()));
      expect(bodies.last['religion'], 'other');
      expect(bodies.last['religion_consent_version'], demoConsent().version);
    });

    test('only the owner\'s own pages read it, and none of them can keep it', () {
      final use = RegExp(r'ReligionApi|ReligionSection|ReligionField|ReligionPick|religionSignUpFields|me/private/religion');
      final users = {
        for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart') && use.hasMatch(f.readAsStringSync())) f.path.replaceAll(r'\', '/'),
      };
      expect(users, {
        'lib/features/auth/auth_provider.dart', // passes the two sign-up fields on, see the test above
        'lib/features/auth/register_screen.dart',
        'lib/features/hubs/private_religion.dart',
        'lib/features/profile/private/religion_field.dart',
        'lib/features/profile/private/religion_sheet.dart',
        'lib/features/profile/study_profile/study_profile_pages.dart',
      });
      final keeps = RegExp(r'readThrough\(|ReadCache|SharedPreferences|StorageService|Outbox|debugPrint|print\(|logEvent|Analytics');
      for (final p in users.where((p) => p.contains('/private'))) {
        expect(keeps.hasMatch(File(p).readAsStringSync()), isFalse, reason: p);
      }
    });

    testWidgets('a saved choice can be withdrawn whatever is switched off', (t) async {
      AppConfig.disableList = [kReligionFeature, 'profile.study', 'profile.account', 'profile.settings'];
      for (final api in [FakeReligion(value: 'other'), FakeReligion(value: 'other', asked: false)]) {
        await t.pumpWidget(const SizedBox());
        await _phone(t, ReligionWithdrawTile(api: api));
        expect(find.text('ديانة أخرى'), findsNothing); // the row never tells the value
        await _tap(t, _k('religion.withdraw'));
        expect(api.calls, ['load']); // asked first
        await _tap(t, find.text('delete'.tr));
        expect((api.calls.last, api.value), ('withdraw', null));
        expect(_k('religion.withdraw'), findsNothing);
      }
      // nothing saved, a server that refuses: no row. A failure can be tried again
      ApiException err(int s) => ApiException(statusCode: s, message: 'x');
      for (final api in [FakeReligion(), FakeReligion(value: 'other', loadError: err(403)), FakeReligion(value: 'other', loadError: err(404))]) {
        await t.pumpWidget(const SizedBox());
        await _phone(t, ReligionWithdrawTile(api: api));
        expect(find.byType(AppSettingsTile), findsNothing);
      }
      final api = FakeReligion(value: 'other', loadError: err(500));
      await t.pumpWidget(const SizedBox());
      await _phone(t, ReligionWithdrawTile(api: api));
      api.loadError = null;
      await _tap(t, _k('religion.withdraw.retry'));
      expect(_k('religion.withdraw'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      ViewAsState.instance.start(id: 5, name: 'x', role: 'student');
      final other = FakeReligion(value: 'other');
      await _phone(t, ReligionWithdrawTile(api: other));
      expect((find.byType(AppSettingsTile).evaluate().length, other.calls.length), (0, 0));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });

    testWidgets('the words of agreeing and withdrawing are never cut', (t) async {
      void whole(String key) {
        final texts = t.renderObjectList<RenderParagraph>(find.descendant(of: _k(key), matching: find.byType(RichText), matchRoot: true));
        expect(texts, isNotEmpty);
        for (final p in texts) {
          expect(p.didExceedMaxLines, isFalse, reason: '$key: ${p.text.toPlainText()}');
        }
      }

      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        await t.pumpWidget(const SizedBox());
        await _phone(t, _section(FakeReligion(value: 'prefer_not')));
        whole('religion.remove');
        await t.pumpWidget(const SizedBox());
        await _phone(t, Align(alignment: Alignment.bottomCenter, child: ReligionSheet(api: FakeReligion())));
        if (_k('religion.agree').evaluate().isEmpty) await _tap(t, _k('religion.to_end'));
        whole('religion.agree');
        expect(t.widget<Text>(_k('religion.accept')).data, demoConsent().accept.text);
        whole('religion.accept');
      }
    });

    testWidgets('layout', (t) async {
      await expectNoLayoutErrors(t, () => _section(FakeReligion(value: 'prefer_not')));
      await expectNoLayoutErrors(t, () => ReligionWithdrawTile(api: FakeReligion(value: 'prefer_not')));
      await expectNoLayoutErrors(t, () => Align(alignment: Alignment.bottomCenter, child: ReligionSheet(api: FakeReligion())), act: _agree);
      await expectNoLayoutErrors(
          t,
          () => Builder(
              builder: (c) => TextButton(key: const ValueKey('go'), onPressed: () => showReligionSheet(c, api: FakeReligion()), child: const Text('go'))),
          act: (t) => _tap(t, _k('go')));
    });
  });

  group('Quran section settings', () {
    testWidgets('a switch of its own; the notification starts off', (t) async {
      final hub = FakeQuranHub(const QuranHubState());
      final epoch = quranHubEpoch.value;
      await _phone(t, QuranSettingsPage(hub: hub, reminders: FakeReminders()));
      expect(_k('quran.set.reminder'), findsNothing);
      Future<void> flip(String id) => _tap(t, find.descendant(of: _k('quran.set.$id'), matching: find.byType(AppSwitch)));
      await flip('enabled');
      expect(hub.saved.last, {'enabled': true});
      expect(quranHubEpoch.value, epoch + 1);
      expect(hub.state.notify, isFalse);

      await flip('hadith');
      expect(hub.saved.last['kinds'], ['ayah', 'hadith']);
      await flip('ayah');
      expect(hub.saved.last['kinds'], ['hadith']);
      final n = hub.saved.length;
      await flip('hadith'); // the last kind stays
      expect(hub.saved.length, n);
      await flip('notify');
      expect(hub.saved.last, {'notify': true});

      await _tap(t, _k('quran.set.days'));
      await _tap(t, find.text('3 أيام في الأسبوع').evaluate().isNotEmpty ? find.text('3 أيام في الأسبوع') : find.text('٣ أيام في الأسبوع'));
      expect(hub.saved.last, {'per_week': 3});
      await flip('reminder');
      expect(hub.saved.last, {'per_week': 0});
      expect(_k('quran.set.notify'), findsNothing);
      await flip('reminder');
      expect(hub.saved.last, {'per_week': 3});
      await flip('enabled');
      expect(hub.saved.last, {'enabled': false});
      expect(_k('quran.set.reminder'), findsNothing);
    });

    test('its words neither ask nor tell why', () {
      final words = jsonDecode(File('docs/hubs/strings/new_u4.json').readAsStringSync()) as Map<String, dynamic>;
      final text = [for (final e in words.entries) if (e.key.startsWith('hub_qs') || e.key.startsWith('hub_rem')) '${e.value}'].join(' ').toLowerCase();
      for (final w in ['ديان', 'مسلم', 'religio', 'muslim', 'christian', 'مسيحي']) {
        expect(text, isNot(contains(w)));
      }
    }, skip: !File('docs/hubs/strings/new_u4.json').existsSync());

    testWidgets('layout', (t) async {
      const full = QuranHubState(enabled: true, chosen: true, reminderPerWeek: 3, reminderKinds: ['ayah', 'hadith'], notify: true);
      await expectNoLayoutErrors(t, () => QuranSettingsPage(hub: FakeQuranHub(full), reminders: FakeReminders(HubReminderState(state: 'not_today', nextDate: DateTime(2026, 12, 10)))),
          scaffold: false);
      await expectNoLayoutErrors(t, () => QuranSettingsPage(hub: FakeQuranHub(const QuranHubState()), reminders: FakeReminders()), scaffold: false);
    });
  });

  group('reminder card', () {
    final now = DateTime.utc(2026, 12, 8, 9);
    MeHome home(Object? reminder, {String day = '2026-12-08'}) =>
        MeHome.fromJson({'role': 'student', 'today_date': day, 'today': [], 'upcoming': [], 'courses_progress': [], 'reminder': reminder});

    test('nothing without one, with a switch off, or from another day', () {
      expect(hubReminderOf(home(ayahReminderJson()), now)?.id, 12);
      expect(hubReminderOf(home(null), now), isNull);
      expect(hubReminderOf(home(ayahReminderJson(), day: '2026-12-07'), now), isNull);
      for (final k in ['quran.reminders', 'student_tab_quran']) {
        AppConfig.disableList = [k];
        expect(hubReminderOf(home(ayahReminderJson()), now), isNull);
      }
    });

    testWidgets('the ayat reach the screen character for character; the source has its link', (t) async {
      final json = ayahReminderJson(ayat: 3);
      ReminderAyah? read;
      await _phone(t, SingleChildScrollView(child: HubReminderCard(reminder: HubReminder.from(json)!, onRead: (a) => read = a)));
      final shown = t.widgetList<RichText>(find.byType(RichText)).map((w) => w.text.toPlainText(includePlaceholders: false)).toList();
      for (final a in ((json['ayah'] as Map)['ayat'] as List).cast<Map>()) {
        expect(shown, contains(a['text']));
      }
      expect(find.textContaining('Tanzil.net'), findsOneWidget);
      await _tap(t, _k('home.reminder.read'));
      expect((read?.surah, read?.from), (67, 1));
    });

    testWidgets('a hadith shows source_ref as sent and nothing made of collection + number', (t) async {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        await t.pumpWidget(const SizedBox());
        await _phone(t, SingleChildScrollView(child: HubReminderCard(reminder: HubReminder.from(hadithReminderJson())!)));
        expect(find.text(demoHadithText), findsOneWidget);
        expect(t.widget<Text>(_k('home.reminder.ref')).data, demoHadithRef);
        expect(find.textContaining('6853'), findsOneWidget); // in source_ref only
        expect(find.textContaining('صحيح مسلم'), findsNothing);
      }
    });

    testWidgets('seen: once, and only when it was on screen', (t) async {
      final seen = <int>[];
      Widget page(double above, {bool done = false, bool front = true}) => TickerMode(
            enabled: front,
            child: ListView(children: [
              SizedBox(height: above),
              HubReminderCard(reminder: HubReminder.from(ayahReminderJson(seen: done))!, onSeen: seen.add),
              const SizedBox(height: 900),
            ]),
          );
      await _phone(t, page(820)); // built, but below the window
      expect(seen, isEmpty);
      await t.drag(find.byType(ListView), const Offset(0, -500));
      await _frames(t, 5);
      expect(seen, isEmpty); // not yet a second
      await t.drag(find.byType(ListView), const Offset(0, 500)); // scrolled past: it does not count
      await _frames(t, 15);
      expect(seen, isEmpty);
      await t.drag(find.byType(ListView), const Offset(0, -500));
      await _frames(t, 15);
      expect(seen, [12]);
      await t.drag(find.byType(ListView), const Offset(0, 300));
      await _frames(t);
      expect(seen, [12]);

      seen.clear();
      await t.pumpWidget(const SizedBox());
      await _phone(t, page(0, done: true));
      await _frames(t, 12);
      expect(seen, isEmpty);

      await t.pumpWidget(const SizedBox());
      await _phone(t, page(0, front: false)); // a tab behind another one
      await _frames(t, 12);
      expect(seen, isEmpty);
      await _phone(t, page(0));
      await _frames(t, 12);
      expect(seen, [12]);
    });

    testWidgets('"view as" never marks it for the student', (t) async {
      final api = FakeReminders();
      hubReminderSeen(12, api: api);
      ViewAsState.instance.start(id: 5, name: 'x', role: 'student');
      hubReminderSeen(13, api: api);
      expect(api.seenIds, [12]);
    });

    testWidgets('the student home draws it from /me/home', (t) async {
      final fake = FakeApi(const {}, fallback: (_) => const <String, dynamic>{})..install();
      addTearDown(fake.uninstall);
      Widget body(Object? r) => SingleChildScrollView(child: StudentHomeBody(data: StudentHomeData(home: home(r), now: now), onTab: (_) {}));
      await _phone(t, body(null), size: const Size(390, 3000));
      expect(_k('home.reminder'), findsNothing);
      expect(fake.calls, isEmpty);
      await _phone(t, body(ayahReminderJson()), size: const Size(390, 3000));
      expect(fake.calls, isEmpty);
      await _frames(t, 12);
      expect(_k('home.reminder'), findsOneWidget);
      expect(fake.calls.map((c) => c.key), ['POST /api/v1/me/reminder/12/seen']);
    });

    test('/me/home is kept on the device without the reminder', () async {
      final was = ReadCache.instance, kept = _KeptReads();
      ReadCache.instance = kept;
      addTearDown(() => ReadCache.instance = was);
      final svc = MeHomeService(
        fetch: (p, {query}) async => {'role': 'student', 'today_date': '2026-12-08', 'reminder': ayahReminderJson()},
        token: () async => 't',
        scope: () => const {'scope': 'personal'},
      );
      await svc.refresh();
      expect(svc.home!.raw['reminder'], isNotNull); // the screen still has it
      expect(kept.bodies.keys, ['me.home.personal:']);
      expect(kept.bodies.values.single, {'role': 'student', 'today_date': '2026-12-08'});
    });

    testWidgets('the Quran page\'s slot', (t) async {
      final api = FakeReminders(HubReminderState(state: 'ready', reminder: HubReminder.from(ayahReminderJson())));
      await _phone(t, SingleChildScrollView(child: HubReminderSlot(api: api)));
      expect(_k('home.reminder'), findsOneWidget);
      await _frames(t, 12);
      expect(api.seenIds, [12]);
      await t.pumpWidget(const SizedBox());
      await _phone(t, SingleChildScrollView(child: HubReminderSlot(api: FakeReminders())));
      expect(_k('home.reminder'), findsNothing);
    });

    testWidgets('layout', (t) async {
      for (final j in [ayahReminderJson(ayat: 5, note: 'كلمة قصيرة من المشرف عن الآيات ومتى تقرؤها في يومك.'), hadithReminderJson()]) {
        await expectNoLayoutErrors(
            t, () => SingleChildScrollView(child: HubReminderCard(reminder: HubReminder.from(j)!, onRead: (_) {}, onSettings: () {})));
      }
    });
  });
}
