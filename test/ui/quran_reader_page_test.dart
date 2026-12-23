// The Quran reader's page (QuranReaderPage) against a server in memory: what it asks for and when, the reciter held
// by an open explanation and let go by Continue / the X / Play, failures that can be tried again, the kill switches,
// and whose reading place, text size and page colour are kept (the signed-in person's, never anyone else's).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/local_db.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_status.dart';
import 'package:flutter_education_app/design/app_states.dart' show AppNeedsConnection;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/core/recitation_cache.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show helpUserKeyOf;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/reader/quran_meanings.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/features/quran/reader/quran_reader_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';
import 'quran_test_kit.dart';

class _Voice implements AudioVoice, RatedVoice {
  final plays = <AudioRef>[];
  int stops = 0;
  final done = StreamController<void>.broadcast();

  @override
  Future<void> play(AudioRef ref, {int startMs = 0, double volume = 1}) async => plays.add(ref);
  @override
  Future<void> setRate(double rate) async {}
  @override
  Future<void> setVolume(double v) async {}
  @override
  Future<void> stop() async => stops++;
  @override
  Stream<int> get positionMs => const Stream<int>.empty();
  @override
  Stream<int> get durationMs => const Stream<int>.empty();
  @override
  Stream<void> get completed => done.stream;
  @override
  Future<void> dispose() async {}
}

class _NoCache extends RecitationCache {
  _NoCache() : super(root: () async => Directory.systemTemp, fetch: (u, f) async {});
  @override
  Future<File?> cached(String reciter, String url) async => null;
  @override
  Future<File?> ensure(String reciter, String url) async => null;
}

/// The passages of the fixture; with a reciter every ayah has its audio (unless [noAudio]).
class _Hub extends QuranHubApi {
  final log = <String>[];
  final errors = <Object>[];
  bool noAudio = false, empty = false;

  /// 113 and 114 are not in the fixture: they answer with another surah's text under their own number.
  static String _key(int n) => quranFx.containsKey('surah_$n') ? 'surah_$n' : 'surah_112';

  QuranPassage _answer(String call, String key, String? reciter) {
    log.add(call);
    if (errors.isNotEmpty) throw errors.removeAt(0);
    final m = Map<String, dynamic>.from(quranFx[key] as Map);
    if (empty) return QuranPassage.fromJson({...m, 'ayat': const []});
    if (reciter == null || noAudio) return QuranPassage.fromJson(m);
    return QuranPassage.fromJson({
      ...m,
      'ayat': [
        for (final a in m['ayat'] as List)
          {...a as Map, 'audio': {'url': 'https://audio.test/${a['surah']}_${a['ayah']}.mp3', 'start_ms': 0, 'end_ms': 4000, 'reciter': reciter}},
      ],
    });
  }

  @override
  Future<QuranSurahIndex> surahs() async => quranFxIndex;
  @override
  Future<QuranPassage> surah(int n, {int? from, int? to, String? reciter}) async => _answer('surah $n ${reciter ?? '-'}', _key(n), reciter);
  @override
  Future<QuranPassage> page(int p, {String? reciter}) async => _answer('page $p ${reciter ?? '-'}', 'page_604', reciter);
  @override
  Future<QuranPassage> juz(int n, {String? reciter}) async => _answer('juz $n ${reciter ?? '-'}', 'page_604', reciter);
}

class _Meanings extends QuranMeaningsApi {
  final log = <String>[];
  final tafsirErrors = <Object>[];
  bool passageFails = false;
  Completer<void>? tafsirGate;

  @override
  Future<QuranMeanings> passage(String by, int number) async {
    log.add('meanings $by $number');
    if (passageFails) throw const ApiException(statusCode: 500, message: 'x');
    return quranFxMeanings(quranFxPassage(by == 'surah' && quranFx.containsKey('surah_$number') ? 'surah_$number' : (by == 'surah' ? 'surah_112' : 'page_604')));
  }

  @override
  Future<QuranTafsir> tafsir(int surah, int ayah) async {
    log.add('tafsir $surah:$ayah');
    await tafsirGate?.future;
    if (tafsirErrors.isNotEmpty) throw tafsirErrors.removeAt(0);
    return QuranTafsir(surah: surah, ayah: ayah, full: 'explanation $surah:$ayah', sources: const [QuranSource(name: 'The full work', publisher: 'Its publisher')]);
  }
}

class _Person extends ChangeNotifier implements MyAuthProvider {
  _Person(this.id);
  final int id;
  @override
  UserModel? get currentUser => UserModel.fromJson({'id': id, 'name': 'S', 'gmail': '', 'role': 'student'});
  @override
  bool get isAuthenticated => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Lets the audio's own futures run (they belong to the root zone), then draws.
Future<void> _settle(WidgetTester t, [int n = 5]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(WidgetTester t, Widget page, {int? person, Size size = const Size(390, 2400)}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  final host = layoutHost(page, scale: 1, scaffold: false);
  await t.pumpWidget(person == null ? host : ChangeNotifierProvider<MyAuthProvider>(create: (_) => _Person(person), child: host));
  await _settle(t, 8);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(qk(key));
  await quranFrames(t, 4);
  await t.tap(qk(key));
  await _settle(t);
}

void main() {
  setUpAll(loadQuranStrings);

  late FakeApi fake;
  late _Voice voice;
  late _Hub hub;
  late _Meanings meanings;
  late LocalDb db;
  final audio = GameAudio.instance;
  List<Map<String, String>> reciters = const [];

  setUp(() async {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
    db = MemoryLocalDb();
    final before = Outbox.instance;
    Outbox.instance = Outbox(open: () async => db, userId: () async => 3, available: () => true, status: SyncStatus());
    addTearDown(() => Outbox.instance = before);
    await audio.reset();
    voice = _Voice();
    audio
      ..voiceFactory = (() => voice)
      ..cache = _NoCache()
      ..saveReciter = (_) async {};
    reciters = const [
      {'key': 'a', 'name_ar': 'الحصري', 'name_en': 'Al-Husary'},
      {'key': 'b', 'name_ar': 'المنشاوي', 'name_en': 'Al-Minshawi'},
    ];
    mockRequestPlugins();
    fake = FakeApi({
      'GET /api/v1/games/reciters': (_) => {'items': reciters, 'default_key': 'a'},
    }, latency: Duration.zero)
      ..install();
    hub = _Hub();
    meanings = _Meanings();
    // the page's help button is not what is tested here
    final help = helpUserKeyOf;
    helpUserKeyOf = (_) => null;
    addTearDown(() => helpUserKeyOf = help);
  });
  tearDown(() async {
    fake.uninstall();
    await audio.reset();
    QuranReading.clear();
  });

  Widget page([QuranPlace place = const QuranPlace.surah(112)]) => QuranReaderPage(place: place, api: hub, meanings: meanings);

  group('what is asked for', () {
    testWidgets('one passage without audio, its meanings once, and no explanation until it is asked for', (t) async {
      await _open(t, page());
      expect(hub.log, ['surah 112 -'], reason: 'reading asks for no audio');
      expect(meanings.log, ['meanings surah 112']);
      expect(quranShownTexts(t), quranFxRawTexts('surah_112'));
      expect(qk('quran.read.audio'), findsOneWidget, reason: 'the reciters came');
      await quranClose(t);
    });

    testWidgets('a page and a juz ask by their own kind', (t) async {
      await _open(t, page(const QuranPlace.page(604)));
      expect(hub.log, ['page 604 -']);
      expect(meanings.log, ['meanings page 604']);
      await _open(t, KeyedSubtree(key: UniqueKey(), child: page(const QuranPlace.juz(30))));
      expect(hub.log.last, 'juz 30 -');
      expect(meanings.log.last, 'meanings juz 30');
      await quranClose(t);
    });

    for (final lang in ['ar', 'en']) {
      testWidgets('the media transport is previous-left, next-right, unmirrored ($lang)', (t) async {
        AppConfig.lang = lang;
        await _open(t, page());
        final prev = t.getCenter(qk('quran.read.ayah.prev'));
        final next = t.getCenter(qk('quran.read.ayah.next'));
        expect(next.dx, greaterThan(prev.dx));
        for (final (k, data) in [('quran.read.ayah.prev', Icons.skip_previous_rounded), ('quran.read.ayah.next', Icons.skip_next_rounded)]) {
          final icon = t.widget<Icon>(find.descendant(of: qk(k), matching: find.byType(Icon)));
          expect(icon.icon, data);
          expect(icon.icon!.matchTextDirection, isFalse);
        }
        await quranClose(t);
      });
    }

    testWidgets('the meanings are switched off: never asked for, nothing drawn, the reader reads on', (t) async {
      AppConfig.disableList = [kQuranMeaningsKey];
      await _open(t, page());
      expect(meanings.log, isEmpty);
      await _tap(t, 'quran.read.ayah.next');
      expect(qk('quran.read.meaning'), findsNothing);
      expect(qk('quran.read.meaning.show'), findsNothing);
      expect(quranShownTexts(t), quranFxRawTexts('surah_112'));
      await quranClose(t);
    });

    testWidgets('the meanings failed: the text is there, with no card and no error in the way', (t) async {
      meanings.passageFails = true;
      await _open(t, page());
      expect(quranShownTexts(t), quranFxRawTexts('surah_112'));
      await _tap(t, 'quran.read.ayah.next');
      expect(qk('quran.read.meaning'), findsNothing);
      expect(find.text(translate('retry')), findsNothing);
      await quranClose(t);
    });

    testWidgets('the whole section is switched off: nothing is asked for at all', (t) async {
      AppConfig.disableList = ['student_tab_quran'];
      await _open(t, page());
      expect(hub.log, isEmpty);
      expect(meanings.log, isEmpty);
      expect(fake.calls.where((c) => c.path.contains('reciters')), isEmpty);
      expect(find.text('hub_q_unavailable'.tr), findsOneWidget);
      await quranClose(t);
    });
  });

  group('failures', () {
    testWidgets('the passage failed: an error with a retry, and the retry reads it', (t) async {
      hub.errors.add(const ApiException(statusCode: 500, message: 'x'));
      await _open(t, page());
      expect(find.byType(AyahText), findsNothing);
      await t.tap(find.text(translate('retry')).first);
      await _settle(t, 8);
      expect(quranShownTexts(t), quranFxRawTexts('surah_112'));
      expect(hub.log, ['surah 112 -', 'surah 112 -']);
      expect(meanings.log, ['meanings surah 112'], reason: 'the meanings are asked for once the text came');
      await quranClose(t);
    });

    testWidgets('offline: "needs a connection", not a server error', (t) async {
      hub.errors.add(const ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network));
      await _open(t, page());
      expect(find.byType(AppNeedsConnection), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('the server says the feature is off: the plain "unavailable" state, no retry loop', (t) async {
      hub.errors.add(const ApiException(statusCode: 403, code: 'feature_disabled', message: 'x'));
      await _open(t, page());
      expect(find.text('hub_q_unavailable'.tr), findsOneWidget);
      expect(hub.log, hasLength(1));
      await quranClose(t);
    });

    testWidgets('an empty passage: an empty state that leads to the contents, never a blank page', (t) async {
      hub.empty = true;
      await _open(t, page());
      expect(find.text('hub_q_empty'.tr), findsOneWidget);
      expect(find.byType(AyahText), findsNothing);
      expect(qk('quran.read.audio'), findsNothing);
      await quranClose(t);
    });

    testWidgets('no reciters (the list is empty, or its request failed): no audio bar, the text is read', (t) async {
      reciters = const [];
      await _open(t, page());
      expect(qk('quran.read.audio'), findsNothing);
      expect(qk('quran.read.reciter'), findsNothing);
      expect(quranShownTexts(t), quranFxRawTexts('surah_112'));
      fake.routes['GET /api/v1/games/reciters'] = (_) => throw const ApiException(statusCode: 500, message: 'x');
      await _open(t, KeyedSubtree(key: UniqueKey(), child: page()));
      expect(qk('quran.read.audio'), findsNothing);
      expect(quranShownTexts(t), quranFxRawTexts('surah_112'));
      await quranClose(t);
    });

    testWidgets('the reciter has no audio for this passage: it says so and plays nothing', (t) async {
      hub.noAudio = true;
      await _open(t, page());
      await _tap(t, 'quran.read.play');
      expect(hub.log.last, 'surah 112 a');
      expect(voice.plays, isEmpty);
      expect(t.widget<QuranReaderView>(find.byType(QuranReaderView)).player.playing, isFalse);
      expect(t.widget<QuranReaderView>(find.byType(QuranReaderView)).audioBusy, isFalse, reason: 'the play button is not left spinning');
      await quranClose(t);
    });
  });

  group('the reciter and the explanation', () {
    Future<void> playFrom(WidgetTester t, int ayah) async {
      await _tap(t, 'quran.read.ayah.$ayah');
      expect(hub.log.last, 'surah 112 a', reason: 'the audio is asked for the first time it is needed');
      expect(voice.plays, isNotEmpty);
    }

    bool playing(WidgetTester t) => t.widget<QuranReaderView>(find.byType(QuranReaderView)).player.playing;

    testWidgets('the audio is asked for once: a second play does not ask again', (t) async {
      await _open(t, page());
      await playFrom(t, 0);
      await _tap(t, 'quran.read.play'); // pause
      expect(playing(t), isFalse);
      await _tap(t, 'quran.read.ayah.2');
      expect(playing(t), isTrue);
      expect(hub.log.where((l) => l.endsWith(' a')), hasLength(1));
      await quranClose(t);
    });

    testWidgets('opening the explanation stops the reciter and holds him; Continue lets him go on from that ayah', (t) async {
      await _open(t, page());
      await playFrom(t, 1);
      final stops = voice.stops, plays = voice.plays.length;
      await _tap(t, 'quran.read.meaning');
      expect(meanings.log.last, 'tafsir 112:2', reason: 'the explanation of the ayah being recited');
      expect(playing(t), isFalse, reason: 'held');
      expect(voice.stops, greaterThan(stops));
      expect(find.textContaining('explanation 112:2'), findsOneWidget);
      expect(find.text('hub_q_tafsir_continue'.tr), findsOneWidget, reason: 'he was reciting: the button is Continue');
      // time passes: he stays stopped
      await _settle(t, 10);
      expect(playing(t), isFalse);
      expect(voice.plays, hasLength(plays));
      await _tap(t, 'quran.read.tafsir.done');
      expect(qk('quran.read.tafsir'), findsNothing);
      expect(playing(t), isTrue);
      expect(voice.plays.length, greaterThan(plays));
      expect(t.widget<QuranReaderView>(find.byType(QuranReaderView)).player.current, 1);
      await quranClose(t);
    });

    testWidgets('he was not reciting: the button is Hide, and closing starts nothing', (t) async {
      await _open(t, page());
      await _tap(t, 'quran.read.ayah.next');
      await _tap(t, 'quran.read.meaning');
      expect(find.text('hub_q_tafsir_hide'.tr), findsOneWidget);
      await _tap(t, 'quran.read.tafsir.done');
      expect(playing(t), isFalse);
      expect(voice.plays, isEmpty);
      expect(hub.log, ['surah 112 -'], reason: 'no audio was ever asked for');
      await quranClose(t);
    });

    testWidgets('the X on the explanation: it closes, the meanings are put away, and the held reciter goes on', (t) async {
      await _open(t, page());
      await playFrom(t, 1);
      await _tap(t, 'quran.read.meaning');
      expect(playing(t), isFalse);
      await t.tap(find.descendant(of: qk('quran.read.tafsir'), matching: qk('quran.read.meaning.hide')));
      await _settle(t);
      expect(qk('quran.read.tafsir'), findsNothing);
      expect(qk('quran.read.meaning'), findsNothing);
      expect(QuranReading.meaningOff, isTrue);
      expect(playing(t), isTrue, reason: 'nothing holds him any more');
      expect(qk('quran.read.meaning.show'), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('Play while the explanation is open is a Continue: it closes and he recites once, not twice', (t) async {
      await _open(t, page());
      await playFrom(t, 0);
      await _tap(t, 'quran.read.meaning');
      final plays = voice.plays.length;
      await _tap(t, 'quran.read.play');
      expect(qk('quran.read.tafsir'), findsNothing);
      expect(playing(t), isTrue);
      expect(voice.plays.length - plays, 1, reason: 'one start, not the Continue and the Play both');
      await quranClose(t);
    });

    testWidgets('the explanation is loading, then fails: a retry asks for the same ayah and shows it', (t) async {
      await _open(t, page());
      await _tap(t, 'quran.read.ayah.next');
      await _tap(t, 'quran.read.ayah.next');
      meanings.tafsirGate = Completer<void>();
      meanings.tafsirErrors.add(const ApiException(statusCode: 500, message: 'x'));
      await _tap(t, 'quran.read.meaning');
      expect(qk('quran.read.tafsir'), findsOneWidget, reason: 'the panel is there while it loads');
      expect(find.text('hub_q_mean_failed'.tr), findsNothing);
      meanings.tafsirGate!.complete();
      meanings.tafsirGate = null;
      await _settle(t);
      expect(find.text('hub_q_mean_failed'.tr), findsOneWidget);
      await _tap(t, 'quran.read.tafsir.retry');
      expect(meanings.log.where((l) => l.startsWith('tafsir')), ['tafsir 112:2', 'tafsir 112:2']);
      expect(find.textContaining('explanation 112:2'), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('an answer that comes after the panel was closed is dropped', (t) async {
      await _open(t, page());
      await _tap(t, 'quran.read.ayah.next');
      meanings.tafsirGate = Completer<void>();
      await _tap(t, 'quran.read.meaning');
      await _tap(t, 'quran.read.tafsir.done');
      meanings.tafsirGate!.complete();
      await _settle(t);
      expect(qk('quran.read.tafsir'), findsNothing);
      expect(find.textContaining('explanation 112:1'), findsNothing);
      expect(t.takeException(), isNull);
      await quranClose(t);
    });

    testWidgets('the next surah: he stops, the explanation closes, the new text and its own meanings come', (t) async {
      await _open(t, page());
      await playFrom(t, 0);
      await _tap(t, 'quran.read.meaning');
      await _tap(t, 'quran.read.audio.next');
      expect(hub.log.last, 'surah 113 -');
      expect(meanings.log.last, 'meanings surah 113');
      expect(qk('quran.read.tafsir'), findsNothing);
      expect(playing(t), isFalse, reason: 'a new surah does not start by itself');
      expect(find.byType(AyahText), findsWidgets);
      // and the surah after it, to the end of the mushaf
      await _tap(t, 'quran.read.audio.next');
      expect(hub.log.last, 'surah 114 -');
      expect(qk('quran.read.audio.next'), findsNothing, reason: 'nothing after An-Naas');
      expect(qk('quran.read.audio'), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('leaving the page stops the reciter', (t) async {
      await _open(t, page());
      await playFrom(t, 0);
      final stops = voice.stops;
      await t.pumpWidget(const SizedBox());
      await _settle(t);
      expect(voice.stops, greaterThan(stops));
      await t.pump(const Duration(seconds: 10));
    });
  });

  group('whose place, size and colour', () {
    testWidgets('a signed-in person: where they are, the size and the colour are kept for them', (t) async {
      await _open(t, page(), person: 3);
      expect(QuranReading.placeOf('3'), const QuranPlace.surah(112, ayah: 1), reason: 'opened = at its first ayah');
      await _tap(t, 'quran.read.ayah.next');
      await _tap(t, 'quran.read.ayah.next');
      expect(QuranReading.placeOf('3'), const QuranPlace.surah(112, ayah: 2), reason: 'the place follows the ayah stepped to');
      await _tap(t, 'quran.read.size.more');
      expect(QuranReading.sizeOf('3'), QuranTextSize.phone + 1);
      await _tap(t, 'quran.read.paper.cream');
      expect(QuranReading.paperOf('3'), QuranPaper.cream);
      // nobody else reads them
      for (final other in ['4', '33', '', null]) {
        expect(QuranReading.placeOf(other), isNull, reason: 'place for "$other"');
        expect(QuranReading.sizeOf(other), isNull, reason: 'size for "$other"');
        expect(QuranReading.paperOf(other), isNull, reason: 'paper for "$other"');
      }
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty, reason: 'never in the device\'s shared preferences');
      await quranClose(t);
    });

    testWidgets('the next visit opens in the size and the colour that were kept', (t) async {
      QuranReading.keepSize('3', 5);
      QuranReading.keepPaper('3', QuranPaper.dusk);
      await _open(t, page(), person: 3);
      expect(t.widget<AyahText>(find.byType(AyahText).first).size, QuranTextSize.steps[5]);
      expect(t.widget<QuranReaderView>(find.byType(QuranReaderView)).paper, QuranPaper.dusk);
      await quranClose(t);
    });

    testWidgets('another person on this device starts clean, and takes nothing of the first', (t) async {
      QuranReading.stoppedAt('3', const QuranPlace.surah(67, ayah: 9));
      QuranReading.keepSize('3', 6);
      QuranReading.keepPaper('3', QuranPaper.dark);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      // the second person signs in: the kept reads are theirs now (ReadCache is per user)
      Outbox.instance = Outbox(open: () async => db, userId: () async => 4, available: () => true, status: SyncStatus());
      await _open(t, page(), person: 4);
      expect(t.widget<AyahText>(find.byType(AyahText).first).size, QuranTextSize.steps[QuranTextSize.phone], reason: 'not the first person\'s size');
      expect(t.widget<QuranReaderView>(find.byType(QuranReaderView)).paper, isNull);
      expect(QuranReading.placeOf('4'), const QuranPlace.surah(112, ayah: 1));
      await quranClose(t);
    });

    testWidgets('nobody signed in: nothing is kept at all', (t) async {
      await _open(t, page());
      await _tap(t, 'quran.read.ayah.next');
      await _tap(t, 'quran.read.size.more');
      await _tap(t, 'quran.read.paper.dark');
      for (final who in ['3', '0', 'null', null]) {
        expect(QuranReading.placeOf(who), isNull);
        expect(QuranReading.sizeOf(who), isNull);
        expect(QuranReading.paperOf(who), isNull);
      }
      // the choice still works for this visit
      expect(t.widget<QuranReaderView>(find.byType(QuranReaderView)).paper, QuranPaper.dark);
      await quranClose(t);
    });
  });
}
