// Quran memorization's screens (D-1347) on a phone and a wide window, ar / en, text 1.3: the teacher list with its
// filters, the teacher card, progress by surah and juz, the record sheet and the teacher's card editor.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppListSkeleton;
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranHubApi, QuranHubProgress, QuranHubState, QuranMemoPlan;
import 'package:flutter_education_app/features/hubs/reminders_hub.dart' show HubReminder;
import 'package:flutter_education_app/features/quran/quran_api.dart' show QuranApi;
import 'package:flutter_education_app/features/quran/quran_doors.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_progress.dart';
import 'package:flutter_education_app/features/quran/quran_record_sheet.dart';
import 'package:flutter_education_app/features/quran/quran_tab.dart';
import 'package:flutter_education_app/features/quran/quran_teacher_hub.dart';
import 'package:flutter_education_app/features/quran/quran_teacher_page.dart';
import 'package:flutter_education_app/features/quran/quran_teachers_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'hubs_private_demo.dart' show ayahReminderJson;
import 'layout_harness.dart';
import 'quran_models_test.dart' show quranTestMeta;

QuranTeacher _teacher(int id, {bool? genderOk, bool courses = true}) => QuranTeacher.fromJson({
      'user_id': id,
      'name': id.isEven ? 'الشيخة فاطمة عبد الرحمن محمد الأنصاري الحافظة' : 'Sheikh Abdullah ibn Mohammed Al-Qahtani the reciter',
      'gender': id.isEven ? 'f' : 'm',
      'bio': 'معلمة قرآن منذ خمس عشرة سنة، أحفّظ بالتكرار والربط بين الآيات وأتابع كل طالبة أسبوعياً. ' * 4,
      'ijazah': 'إجازة برواية حفص عن عاصم بالسند المتصل، وإجازة في الشاطبية والجزرية',
      'goals': ['memorization', 'tajweed', 'revision'],
      'session_types': ['individual', 'group'],
      'country_code': 'EG',
      'verified': id % 3 == 0,
      'courses': courses
          ? [
              for (var c = 1; c <= 2; c++)
                {
                  'id': id * 10 + c,
                  'name_ar': 'حلقة تحفيظ جزء عم للمبتدئين مع التجويد والمراجعة الأسبوعية',
                  'name_en': 'Juz Amma memorization circle for beginners with tajweed and a weekly revision',
                  'fees': c == 1 ? 0 : 12345.5,
                  'currency': 'EGP',
                  'delivery_mode': c == 1 ? 'online' : 'both',
                },
            ]
          : [],
      'gender_ok': genderOk,
    });

final _progress = QuranProgress.fromJson({
  'surahs': [
    {'surah': 1, 'memorized_ayahs': 7, 'total_ayahs': 7},
    {'surah': 2, 'memorized_ayahs': 141, 'total_ayahs': 286},
    for (var s = 78; s <= 114; s++) {'surah': s, 'memorized_ayahs': s.isEven ? 3 : 5, 'total_ayahs': 40},
  ],
  'juz': [for (var j = 1; j <= 30; j++) {'juz': j, 'percent': j == 1 ? 100.0 : (j == 30 ? 37.5 : (j == 2 ? 2.4 : 0.0))}],
  'recent': [
    for (var i = 0; i < 3; i++)
      {
        'id': i,
        'surah': 2,
        'from_ayah': 100 + i,
        'to_ayah': 141,
        'kind': quranKinds[i],
        'grade': i + 3,
        'note': 'أحسنت في المدود، راجع أحكام النون الساكنة والتنوين قبل الحصة القادمة ' * 2,
        'client_id': 'abcdefgh$i',
        'recorded_at': '2026-11-20T10:00:00',
      },
  ],
  'memorized_total': 300,
  'total_ayahs': 6236,
});

void main() {
  final meta = quranTestMeta();
  final teachers = [for (var i = 1; i <= 4; i++) _teacher(i, genderOk: i == 2 ? false : true)];

  setUpAll(() {
    // the tab's new strings live in a sidecar until they are merged into assets/translation.json
    translation = {
      ...jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>,
      for (final f in [File('docs/hubs/strings/new_u3a.json'), File('assets/_quran_tab_strings.json')])
        if (f.existsSync()) ...jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    };
  });
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });

  group('the home', () {
    void f() {}
    final reminder = HubReminder.from(ayahReminderJson(seen: true));
    const next = QuranNextStep(id: 'read', icon: Icons.menu_book_rounded, title: 'Continue reading', sub: 'Page 604, Surah Al-Ikhlaas, Ayah 3', onTap: _noop);
    QuranDoors allDoors({QuranNextStep? step}) =>
        QuranDoors(onRead: f, onMemorize: f, onReview: f, onLearn: f, onGames: f, onTeachers: f, due: 1234, next: step);
    List<QuranTeacher> many(int n) => [for (var i = 1; i <= n; i++) _teacher(i, genderOk: i == 2 ? false : true)];

    testWidgets('every state fits', (tester) async {
      final states = <String, Widget Function()>{
        'progress, reminder, continue, 7 teachers': () => QuranBrowseView(
              progress: _progress,
              due: 12,
              onProgress: f,
              reminder: reminder,
              onReminderRead: (_) {},
              onReminderSettings: f,
              doors: allDoors(step: next),
              teachers: many(7),
              onOpenTeacher: (_) {},
              onMoreTeachers: f,
            ),
        'nothing yet, no reminder, no continue, no teachers': () => QuranBrowseView(
              progress: const QuranProgress(),
              onProgress: f,
              doors: allDoors(),
            ),
        'progress loading': () => QuranBrowseView(progressLoading: true, doors: const AppListSkeleton(items: 2, padding: EdgeInsets.zero)),
        'switch off': () => QuranBrowseView(
              progress: _progress,
              onProgress: f,
              doors: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                QuranHubOffCard(onTurnOn: f),
                const SizedBox(height: 16),
                QuranDoors(onRead: f, onTeachers: f),
              ]),
              teachers: many(2),
              onOpenTeacher: (_) {},
              onMoreTeachers: f,
            ),
        'guest': () => QuranBrowseView(onProgress: f, doors: QuranDoors(onRead: f, onGames: f, onTeachers: f), teachers: many(3), onOpenTeacher: (_) {}),
      };
      for (final s in states.entries) {
        await expectNoLayoutErrors(tester, s.value);
      }
    });

    testWidgets('the journey: progress beside the reminder, alone without one, a first step with none', (tester) async {
      await _pumpAt(tester, const Size(1400, 900), QuranBrowseView(progress: _progress, due: 12, onProgress: f, reminder: reminder));
      expect(find.byKey(const ValueKey('quran.journey')), findsOneWidget);
      expect(find.byKey(const ValueKey('home.reminder')), findsOneWidget);
      final pane = tester.getRect(find.byKey(const ValueKey('quran.progress.card')));
      final rem = tester.getRect(find.byKey(const ValueKey('home.reminder')));
      expect((pane.top - rem.top).abs(), lessThan(1), reason: 'side by side on a wide window');
      expect(find.text('300'), findsOneWidget); // ayat memorised: the server's number, not invented
      expect(find.text('12'), findsOneWidget); // due today

      await _pumpAt(tester, const Size(320, 640), QuranBrowseView(progress: _progress, onProgress: f, reminder: reminder));
      final p2 = tester.getRect(find.byKey(const ValueKey('quran.progress.card')));
      final r2 = tester.getRect(find.byKey(const ValueKey('home.reminder')));
      expect(r2.top, greaterThan(p2.bottom), reason: 'stacked on a phone');

      await _pumpAt(tester, const Size(1400, 900), QuranBrowseView(progress: _progress, onProgress: f));
      expect(find.byKey(const ValueKey('home.reminder')), findsNothing);
      final card = tester.getRect(find.byKey(const ValueKey('quran.journey')));
      final alone = tester.getRect(find.byKey(const ValueKey('quran.progress.card')));
      expect(alone.width, greaterThan(card.width * .8), reason: 'the progress takes the whole width');

      for (final p in [null, const QuranProgress()]) {
        await _pumpAt(tester, const Size(320, 640), QuranBrowseView(progress: p, onProgress: f));
        expect(find.byKey(const ValueKey('quran.journey.first')), findsOneWidget);
        expect(find.text('0'), findsNothing, reason: 'a warm first step, never zeros');
      }
    });

    testWidgets('five teachers and a More ghost; none = no strip', (tester) async {
      var more = 0;
      final opened = <int>[];
      await _pumpAt(tester, const Size(1400, 900),
          QuranBrowseView(teachers: many(8), onOpenTeacher: (t) => opened.add(t.userId), onMoreTeachers: () => more++));
      expect(find.byKey(const ValueKey('quran.teachers.strip')), findsOneWidget);
      for (var i = 1; i <= 8; i++) {
        expect(find.byKey(ValueKey('quran.strip.teacher.$i')), i <= 5 ? findsOneWidget : findsNothing);
      }
      await _tapKey(tester, const ValueKey('quran.teachers.more'));
      await _tapKey(tester, const ValueKey('quran.strip.teacher.3'));
      expect(more, 1);
      expect(opened, [3]);
      await _pumpAt(tester, const Size(1400, 900), QuranBrowseView(onOpenTeacher: (_) {}, onMoreTeachers: f));
      expect(find.byKey(const ValueKey('quran.teachers.strip')), findsNothing);
    });

    testWidgets('the continue card comes first, and only when there is one', (tester) async {
      var went = 0;
      await _pumpAt(
          tester,
          const Size(320, 640),
          ListView(children: [
            QuranDoors(onRead: f, onTeachers: f, next: QuranNextStep(id: 'today', icon: Icons.auto_stories_rounded, title: 'Today', sub: 'Goal', onTap: () => went++)),
          ]));
      final step = tester.getRect(find.byKey(const ValueKey('quran.next.today')));
      expect(step.bottom, lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('quran.door.read'))).top));
      await _tapKey(tester, const ValueKey('quran.next.today'));
      expect(went, 1);
      await _pumpAt(tester, const Size(320, 640), ListView(children: [QuranDoors(onRead: f, onTeachers: f)]));
      expect(find.byKey(const ValueKey('quran.next.today')), findsNothing);
      expect(find.byKey(const ValueKey('quran.next.read')), findsNothing);
    });

    test('two doors across on a phone, three or four on a wide window', () {
      expect(QuranDoors.columnsFor(320, 6), 2);
      expect(QuranDoors.columnsFor(800, 6), 3);
      expect(QuranDoors.columnsFor(1300, 6), 3);
      expect(QuranDoors.columnsFor(1300, 4), 4);
      expect(QuranDoors.columnsFor(1300, 5), 5);
      expect(QuranDoors.columnsFor(1300, 7), 4);
      expect(QuranDoors.columnsFor(1300, 2), 2);
    });

    testWidgets('targets are 48 px and labelled for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpAt(
          tester,
          const Size(390, 844),
          QuranBrowseView(
              progress: _progress, due: 12, onProgress: f, doors: allDoors(step: next), teachers: many(6), onOpenTeacher: (_) {}, onMoreTeachers: f),
          scale: 1);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      for (final label in ['Memorise', 'Review', 'Teachers', 'Suggested for you', 'My memorization', 'More teachers']) {
        expect(find.bySemanticsLabel(RegExp(label)), findsWidgets, reason: label);
      }
      handle.dispose();
    });
  });

  group('the tab', () {
    late FakeApi fake;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      fake = FakeApi({
        'GET /api/v1/me/reminder/next': (_) => {'state': 'ready', 'reminder': ayahReminderJson(seen: true)},
        // what the pages pushed behind the cards ask for themselves (the progress page does not catch a 404)
        'GET /api/v1/me/quran/progress': (_) => {'surahs': [], 'juz': [], 'recent': [], 'total_ayahs': 6236},
      }, latency: Duration.zero)
        ..install();
    });
    tearDown(() => fake.uninstall());

    testWidgets('one request each on opening; each card opens its page; More opens the list without asking again', (tester) async {
      final api = _Teachers(many: 7);
      final hub = _Hub();
      final nav = _Pushes();
      Future<void> host() async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1400, 1600);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const SizedBox()); // a fresh navigator: nothing pushed is left over
        await tester.pumpWidget(_tabHost(QuranTab(api: api, hub: hub), nav));
        await _frames(tester);
      }

      await host();
      expect(api.calls, 1);
      expect((hub.hubCalls, hub.progressCalls), (1, 1));
      expect(fake.calls.where((c) => c.path.endsWith('/me/reminder/next')).length, 1);
      expect(find.byKey(const ValueKey('home.reminder')), findsOneWidget);
      expect(find.byKey(const ValueKey('quran.next.today')), findsOneWidget); // the active plan's day comes first

      for (final (key, route) in [
        ('quran.door.read', '/quran/read'),
        ('quran.door.memo', '/quran/plans'),
        ('quran.door.review', '/quran/review'),
        ('quran.door.learn', '/quran/learn'),
        ('quran.next.today', '/quran/today'),
        ('quran.progress.card', '/quran/progress'),
        ('quran.strip.teacher.2', '/quran/teachers/2'),
        ('quran.door.teachers', '/quran/teachers'),
        ('quran.teachers.more', '/quran/teachers'),
      ]) {
        nav.names.clear();
        await host();
        await _tapKey(tester, ValueKey(key));
        expect(nav.names, contains(route), reason: key);
      }
      // the last push is the full list: its filters are there and it reused the home's answer
      await _frames(tester);
      expect(find.byType(QuranTeachersPage), findsOneWidget);
      expect(find.byKey(const ValueKey('quran_filters.chips')), findsOneWidget);
      final before = api.calls;
      await _frames(tester);
      expect(api.calls, before);
      await tester.tap(find.byKey(const ValueKey('quran_filters.f')));
      await _frames(tester);
      expect(api.calls, before + 1); // a filter asks
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('teacher list', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => QuranTeacherListView(
        filters: const QuranFilters(gender: 'f', goal: 'memorization', sessionType: 'individual'),
        onFilters: (_) {},
        items: teachers,
        total: 4,
        genderMatching: 'same',
      ),
    );
  });

  testWidgets('teacher list: empty, loading, error', (tester) async {
    for (final v in [
      QuranTeacherListView(filters: const QuranFilters(goal: 'tajweed'), onFilters: (_) {}, items: const [], total: 0),
      QuranTeacherListView(filters: QuranFilters.empty, onFilters: (_) {}, items: const [], notify: const Text('Tell me')),
      QuranTeacherListView(filters: QuranFilters.empty, onFilters: (_) {}, items: const [], loading: true),
      QuranTeacherListView(filters: QuranFilters.empty, onFilters: (_) {}, items: const [], error: 'No connection'),
    ]) {
      await expectNoLayoutErrors(tester, () => v);
    }
  });

  testWidgets('filter sheet', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => QuranFilterBar(value: const QuranFilters(goal: 'revision'), resultCount: 12, onChanged: (_) {}),
      act: (tester) async {
        final open = find.byKey(const ValueKey('quran_filters.open'));
        if (open.evaluate().isNotEmpty) await tester.tap(open);
      },
    );
  });

  testWidgets('teacher card', (tester) async {
    await expectNoLayoutErrors(tester, () => QuranTeacherView(teacher: _teacher(3), genderOk: true, onBook: (_) {}));
    await expectNoLayoutErrors(tester, () => QuranTeacherView(teacher: _teacher(2, courses: false), genderOk: false));
  });

  testWidgets('progress by surah and juz', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => QuranProgressView(meta: meta, progress: _progress, onRecord: () {}),
      act: (tester) async {
        await _tapVisible(tester, const ValueKey('quran.juz.30'));
      },
    );
    await expectNoLayoutErrors(
      tester,
      () => QuranProgressView(meta: meta, progress: const QuranProgress(), mine: false),
      act: (tester) async {
        await _tapVisible(tester, const ValueKey('quran.juz.1'));
      },
    );
  });

  testWidgets('record sheet', (tester) async {
    Future<String?> submit(Map<String, dynamic> _) async => 'This student is not enrolled in one of your courses';
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: QuranRecordForm(
          meta: meta,
          courses: teachers.first.courses,
          loadStudents: (_) async => [(id: 1, name: 'Abdelrahman Mohamed Abdelaziz El-Sayed', imageUrl: null)],
          onSubmit: submit,
        ),
      ),
      act: (tester) async {
        await _tapVisible(tester, const ValueKey('quran.record.save'));
      },
    );
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: QuranRecordForm(meta: meta, selfLog: true, initialSurah: 2, onSubmit: submit),
      ),
    );
  });

  testWidgets('teacher card editor', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: QuranCardForm(
          initial: QuranTeacher.fromJson({'user_id': 1, 'status': null, 'goals': [], 'session_types': [], 'courses': []}),
          countries: const [('EG', 'جمهورية مصر العربية'), ('SA', 'المملكة العربية السعودية')],
          onSave: (_) async => 'A value on the card is not accepted. Check the choices.',
        ),
      ),
      act: (tester) async {
        await _tapVisible(tester, const ValueKey('quran.card.draft'));
      },
    );
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: QuranCardForm(
          initial: QuranTeacher.fromJson({...{'status': 'pending', 'verified': true}, 'user_id': 2, 'gender': 'm', 'country_code': 'KW',
            'goals': ['tajweed'], 'session_types': ['group'], 'courses': []}),
          locked: true,
          onSave: (_) async => null,
        ),
      ),
    );
  });
}

void _noop() {}

class _Teachers extends QuranApi {
  _Teachers({this.many = 0});

  final int many;
  int calls = 0;

  @override
  Future<QuranTeacherList> teachers(QuranFilters f) async {
    calls++;
    final items = [for (var i = 1; i <= many; i++) _teacher(i)];
    return QuranTeacherList(items: items, total: items.length);
  }

  @override
  Future<QuranTeacher> teacher(int id) async => _teacher(id);
}

class _Hub extends QuranHubApi {
  int hubCalls = 0, progressCalls = 0;

  @override
  Future<QuranHubState> hub() async {
    hubCalls++;
    return const QuranHubState(enabled: true);
  }

  @override
  Future<QuranHubProgress> progress() async {
    progressCalls++;
    return QuranHubProgress(
      base: _progress,
      cardsDue: 12,
      plans: const [QuranMemoPlan(id: 4, ayatTotal: 15, ayatLearned: 4, percent: 26.7, next: (surah: 113, ayah: 1))],
    );
  }
}

/// The names of the routes pushed.
class _Pushes extends NavigatorObserver {
  final names = <String>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final n = route.settings.name;
    if (n != null) names.add(n);
  }
}

Widget _tabHost(Widget child, NavigatorObserver nav) => ThemeConfigScope(
      provider: ThemeConfigProvider(api: ApiClient()),
      child: MaterialApp(debugShowCheckedModeBanner: false, navigatorObservers: [nav], home: child),
    );

Future<void> _frames(WidgetTester tester, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpAt(WidgetTester tester, Size size, Widget w, {double scale = 1.3}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(layoutHost(w, scale: scale));
  await _frames(tester);
}

Future<void> _tapKey(WidgetTester tester, Key key) async {
  final f = find.byKey(key);
  await tester.ensureVisible(f);
  await _frames(tester, 4);
  await tester.tap(f);
  await _frames(tester, 4);
}

/// Scrolls the first scrollable until [key] is built and on screen, then taps it.
Future<void> _tapVisible(WidgetTester tester, Key key) async {
  final f = find.byKey(key);
  await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  await tester.tap(f);
}
