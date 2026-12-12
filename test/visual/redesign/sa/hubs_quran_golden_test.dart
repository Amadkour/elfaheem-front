// Review renders of the Quran hub (U3a): the home with its doors, the home while the section is off, the contents, the
// reader, the plans, the plan sheet and the student's progress. 390x844 and 1360x900, next to
// D:/platform/redesign-ref/ref/student/125_* … 129_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/hubs_quran_golden_test.dart --update-goldens [--plain-name reader]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeIconButton;
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/memo/plan_list_page.dart';
import 'package:flutter_education_app/features/quran/memo/plan_sheet.dart';
import 'package:flutter_education_app/features/quran/memo/plan_text.dart';
import 'package:flutter_education_app/features/quran/quran_doors.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart' show HubReminder;
import 'package:flutter_education_app/features/quran/quran_models.dart' show QuranProgress;
import 'package:flutter_education_app/features/quran/quran_progress.dart';
import 'package:flutter_education_app/features/quran/quran_tab.dart';
import 'package:flutter_education_app/features/quran/reader/quran_index_page.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/features/quran/reader/quran_reader_page.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../ui/hubs_private_demo.dart' show ayahReminderJson;
import '../kit_golden_harness.dart';
import 'quran_nahw_golden_test.dart' show demoQuranMeta, demoQuranProgress, demoQuranTeachers, demoSlState;

late StorageService _storage;
final Map<String, dynamic> _fx = jsonDecode(File('test/fixtures/hubs/quran_reader.json').readAsStringSync()) as Map<String, dynamic>;
final _index = QuranSurahIndex.fromJson(_fx['surahs']);

QuranMemoPlan _plan(int id, String scope, int from, int to, int total, int learned, {String state = 'active', int goal = 3, (int, int)? next, int? left}) =>
    QuranMemoPlan(
        id: id,
        scope: scope,
        fromNo: from,
        toNo: to,
        dailyGoal: goal,
        state: state,
        ayatTotal: total,
        ayatLearned: learned,
        percent: learned * 100 / total,
        next: next == null ? null : (surah: next.$1, ayah: next.$2),
        daysLeft: left);

final _plans = [
  _plan(1, 'surah', 67, 67, 30, 12, next: (67, 13), left: 6),
  _plan(2, 'pages', 582, 586, 173, 40, state: 'paused', goal: 5, next: (79, 1)),
  _plan(3, 'surah', 112, 114, 15, 15, state: 'done'),
];

Widget _area(Widget child, String title, {List<Widget> actions = const []}) => SdArea(
      area: AppArea.quran,
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: Colors.transparent,
          appBar: ScreenAppBar(title: title, actions: actions),
          body: child,
        ),
      ),
    );

void _f() {}

/// [first] = nothing memorised yet and no reminder; [next] = the suggested card.
Widget _home({bool off = false, bool full = false, bool first = false, bool next = true}) => SdArea(
      area: AppArea.quran,
      child: QuranBrowseView(
        teachers: [...demoQuranTeachers(), ...demoQuranTeachers()],
        onOpenTeacher: (_) {},
        onMoreTeachers: _f,
        onProgress: () {},
        progress: first ? const QuranProgress() : demoQuranProgress(demoQuranMeta()),
        due: first ? 0 : 12,
        reminder: first || off ? null : HubReminder.from(ayahReminderJson(seen: true)),
        onReminderRead: (_) {},
        onReminderSettings: _f,
        daily: demoSlState(),
        onDaily: () {},
        learnTabs: const ['games', 'quran', 'nahw', 'store'],
        onLearnTab: (_) {},
        doors: off
            ? const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                QuranHubOffCard(onTurnOn: _f),
                SizedBox(height: AppSpace.md),
                QuranDoors(onRead: _f, onTeachers: _f),
              ])
            : QuranDoors(
                onRead: _f,
                onMemorize: _f,
                onReview: full ? _f : null,
                onLearn: full ? _f : null,
                onGames: _f,
                onTeachers: _f,
                due: 12,
                next: next && !first
                    ? QuranNextStep(
                        id: 'today', icon: Icons.auto_stories_rounded, title: 'hub_q_today'.tr, sub: 'hub_q_tab_today_goal'.tr.replaceAll('{n}', '3'), onTap: _f)
                    : null),
      ),
    );

class _Reader extends StatefulWidget {
  const _Reader(this.place, this.passage);
  final QuranPlace place;
  final QuranPassage passage;

  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> {
  late final _player = PathPlayer()..load([for (final a in widget.passage.ayat) quranPathAyah(a)]);

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => QuranReaderView(
        place: widget.place,
        passage: widget.passage,
        index: _index,
        player: _player,
        onSize: (_) {},
        reciters: const [GameReciter(key: 'a', nameAr: 'محمود خليل الحصري', nameEn: 'Mahmoud Khalil Al-Husary')],
        reciter: 'a',
        onReciter: (_) {},
        onPlay: (_) {},
        previous: widget.place.neighbour(-1),
        next: widget.place.neighbour(1),
        onGo: (_) {},
      );
}

Widget _reader(QuranPlace place, String key) => _area(
      _Reader(place, QuranPassage.fromJson(_fx[key])),
      quranPlaceTitle(place, _index),
      actions: [ChromeIconButton(icon: Icons.toc_rounded, label: 'hub_q_index'.tr, onTap: () {})],
    );

void main() {
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    for (final f in Directory('docs/hubs/strings').listSync().whereType<File>()) {
      if (f.path.endsWith('.json')) translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    }
    final tab = File('assets/_quran_tab_strings.json'); // merged into assets/translation.json later
    if (tab.existsSync()) translation.addAll(jsonDecode(tab.readAsStringSync()) as Map<String, dynamic>);
  });

  testWidgets('home', (t) async {
    await kitRender(t, 'hubs_quran_home', _home, storage: _storage);
    await kitRender(t, 'hubs_quran_home_full', () => _home(full: true), storage: _storage, modes: [false]);
    await kitRender(t, 'hubs_quran_home_first', () => _home(first: true), storage: _storage, modes: [false]);
  });

  testWidgets('off', (t) async => kitRender(t, 'hubs_quran_off', () => _home(off: true), storage: _storage));

  testWidgets('contents', (t) async {
    const stopped = QuranPlace(QuranReadBy.surah, 67, surah: 67, ayah: 9);
    for (final tab in QuranReadBy.values) {
      await kitRender(
          t,
          'hubs_quran_index_${tab.name}',
          () => _area(
              QuranIndexView(key: ValueKey(tab), index: _index, onOpen: (_) {}, initialTab: tab, stopped: stopped), 'hub_q_index'.tr),
          storage: _storage,
          grow: false,
          modes: tab == QuranReadBy.surah ? [false, true] : [false]);
    }
  });

  testWidgets('reader', (t) async {
    await kitRender(t, 'hubs_quran_reader', () => _reader(const QuranPlace.surah(67), 'surah_67'), storage: _storage, grow: false);
    await kitRender(t, 'hubs_quran_page', () => _reader(const QuranPlace.page(604), 'page_604'), storage: _storage, langs: ['ar'], modes: [false]);
  });

  testWidgets('plans', (t) async {
    Widget view(List<QuranMemoPlan> plans) => _area(
        QuranPlansView(
            plans: plans, surahName: quranNames(_index), onNew: _f, onEdit: (_) {}, onToggle: (_) {}, onDelete: (_) {}, onOpen: (_) {}),
        'hub_q_plans'.tr);
    await kitRender(t, 'hubs_quran_plans', () => view(_plans), storage: _storage);
    await kitRender(t, 'hubs_quran_plans_empty', () => view(const []), storage: _storage, langs: ['ar'], modes: [false]);
    await kitRender(
      t,
      'hubs_quran_plan_sheet',
      () => Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showAppSheet<void>(context, (_) => QuranPlanForm(index: _index, onSave: (_) async => _plans.first)),
            child: const Text('open'),
          ),
        ),
      ),
      storage: _storage,
      grow: false,
      root: true,
      act: (t) async => t.tap(find.text('open')),
    );
  });

  testWidgets('progress', (t) async {
    final meta = demoQuranMeta();
    await kitRender(
      t,
      'hubs_quran_progress',
      () {
        final base = demoQuranProgress(meta);
        return _area(
            QuranProgressView(
              meta: meta,
              progress: base,
              own: QuranHubProgress(
                  base: base, cardsTotal: 90, cardsDue: 12, cardsWeak: 3, byBox: const {1: 12, 2: 18, 3: 24, 4: 16, 5: 20}, plans: _plans),
              onPlans: _f,
              onReview: _f,
              onSurah: (_) {},
              onRecord: _f,
            ),
            AppConfig.lang == 'ar' ? 'تقدّمي في الحفظ' : 'My memorization');
      },
      storage: _storage,
    );
  });
}
