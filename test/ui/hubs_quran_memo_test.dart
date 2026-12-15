// Today's ayat, the tests, the review and Learn (hubs, U3b): no overflow on a phone and a wide window, ar / en, text 1.3, and
// what each must do. The questions are the server's own (test/fixtures/hubs/quran.json), the text is never changed.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/local_db.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_status.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/hubs/question_report_api.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';
import 'package:flutter_education_app/features/quran/learn/quran_learn_page.dart';
import 'package:flutter_education_app/features/quran/memo/memo_steps.dart';
import 'package:flutter_education_app/features/quran/memo/plan_text.dart';
import 'package:flutter_education_app/features/quran/memo/quran_question_view.dart';
import 'package:flutter_education_app/features/quran/memo/quran_review_session.dart';
import 'package:flutter_education_app/features/quran/memo/quran_test_session.dart';
import 'package:flutter_education_app/features/quran/memo/quran_today_session.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';

Object? _json(String f) => jsonDecode(File('test/fixtures/hubs/$f').readAsStringSync());
final _index = QuranSurahIndex.fromJson((_json('quran_reader.json')! as Map)['surahs']);
final _bodies = [for (final x in _json('quran.json')! as List) (x as Map)['body']];
final _names = quranNames(_index);
final _today = QuranToday.fromJson(_bodies[6]);
final _progress = QuranHubProgress.fromJson(_bodies[16]);

/// The four kinds, as the server sends them.
final _questions = [for (final i in [9, 10, 11, 12]) _bodies[i] as Map<String, dynamic>];
QuranTestDraw _draw([String token = 'T1']) => QuranTestDraw.fromJson({'token': token, 'questions': _questions});

const _right = <String, Map<String, dynamic>>{
  'missing_word:112:1': {'index': 1, 'word': 'هُوَ'},
  'next_ayah:112:1': {'index': 0, 'surah': 112, 'ayah': 2, 'text': 'ٱللَّهُ ٱلصَّمَدُ'},
  'order:112:1': {
    'order': [3, 2, 1, 0],
    'ayat': [
      {'surah': 112, 'ayah': 1},
      {'surah': 112, 'ayah': 2},
      {'surah': 112, 'ayah': 3},
      {'surah': 112, 'ayah': 4},
    ],
  },
  'which_surah:112:4': {
    'index': 2,
    'surah': {'number': 112, 'name_ar': 'الإخلاص', 'name_en': 'Al-Ikhlaas'},
  },
};

/// Graded as the server does: [wrong] keys are wrong, one without an answer is skipped, [out] keys leave the total.
QuranTestResult _grade(Map<String, Object> answers, {Set<String> wrong = const {}, Set<String> out = const {}}) {
  bool right(String k) => answers.containsKey(k) && !wrong.contains(k);
  return QuranTestResult.fromJson({
    'score': _right.keys.where(right).length,
    'total': _right.length - out.length,
    'answered': answers.length,
    'results': [
      for (final k in _right.keys)
        {
          'key': k,
          'kind': k.split(':').first,
          'right': right(k),
          'skipped': !answers.containsKey(k),
          'excluded': out.contains(k),
          'correct': answers.containsKey(k) ? _right[k] : null,
          'cards': const [],
        },
    ],
  });
}

class _Hub extends QuranHubApi {
  final log = <String>[];
  final submits = <(String, Map<String, Object>)>[];

  /// What the next calls refuse with, one each.
  final errors = <ApiException>[];
  Set<String> out = {}, wrong = {};
  int draws = 0;
  QuranToday day = _today;

  T _answer<T>(String call, T Function() f) {
    log.add(call);
    if (errors.isNotEmpty) throw errors.removeAt(0);
    return f();
  }

  @override
  Future<QuranSurahIndex> surahs() async => _index;
  @override
  Future<QuranToday> today({String? reciter}) async => _answer('today', () => day);
  @override
  Future<({List<QuranMemoPlan> items, int max})> plans({bool archived = false}) async => (items: _progress.plans, max: 12);
  @override
  Future<QuranHubProgress> progress() async => _answer('progress', () => _progress);
  @override
  Future<QuranLearned> learned(List<String> refs) async => _answer('learned ${refs.join(' ')}', () => (
        created: refs.length,
        already: 0,
        cards: refs.length,
        plans: const <QuranMemoPlan>[],
      ));
  @override
  Future<QuranTestDraw> drawTest(QuranTestScope scope, {List<String>? kinds, int? count, bool? learnedOnly}) async =>
      _answer('draw ${jsonEncode(scope.toJson())} $count $learnedOnly', () => _draw('T${++draws}'));
  @override
  Future<QuranTestResult> submitTest(String token, Map<String, Object> answers) async {
    submits.add((token, answers));
    return _answer('submit', () => _grade(answers, wrong: wrong, out: out));
  }
}

class _Reports extends QuestionReportsApi {
  _Reports() : super(userId: () async => null);
  final sent = <String>[];
  Completer<void>? gate;

  @override
  Future<QuestionHide> hide(QuestionRef q, {required String reason, String? note}) async {
    sent.add(q.ref);
    await gate?.future;
    return QuestionHide(source: q.source, ref: q.ref, refs: [q.ref]);
  }
}

class _Notes extends RemindersHubApi {
  final log = <String>[];
  List<QuranNote> items = const [];
  ApiException? error;

  Future<List<QuranNote>> _get(String s) async {
    log.add(s);
    final e = error;
    if (e != null) throw e;
    return items;
  }

  @override
  Future<List<QuranNote>> surahNotes(int surah, {String? lang}) => _get('surah $surah');
  @override
  Future<List<QuranNote>> pageNotes(int page, {String? lang}) => _get('page $page');
}

class _Student extends ChangeNotifier implements MyAuthProvider {
  @override
  UserModel? get currentUser => UserModel.fromJson(const {'id': 3, 'name': 'S', 'gmail': '', 'role': 'student'});
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _frames(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(WidgetTester t, Widget w, {bool scaffold = false, bool student = false}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(390, 844);
  addTearDown(t.view.reset);
  final host = layoutHost(w, scale: 1, scaffold: scaffold);
  await t.pumpWidget(student ? ChangeNotifierProvider<MyAuthProvider>(create: (_) => _Student(), child: host) : host);
  await _frames(t);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

Finder _k(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_k(key));
  await _frames(t, 4);
  await t.tap(_k(key));
  await _frames(t);
}

/// Every text on the screen, spans and semantics labels included.
String _screen(WidgetTester t) => [
      for (final w in t.widgetList<RichText>(find.byType(RichText))) w.text.toPlainText(),
      for (final w in t.widgetList<Semantics>(find.byType(Semantics))) w.properties.label ?? '',
    ].join('\n');

Widget _session(_Hub hub, {_Reports? reports, VoidCallback? onAgain}) {
  final d = _draw();
  return QuranTestSession(
      draw: d, submit: (a) => hub.submitTest(d.token, a), surahName: _names, reports: reports, onAgain: onAgain ?? () {}, onChoose: () {}, onLeave: () {}, onRead: (_) {});
}

/// All four, right.
Future<void> _answerAll(WidgetTester t, {bool send = true}) async {
  await _tap(t, 'quran.q.option.1');
  await _tap(t, 'quran.q.next');
  await _tap(t, 'quran.q.option.0');
  await _tap(t, 'quran.q.next');
  for (final i in [3, 2, 1, 0]) {
    await _tap(t, 'quran.q.option.$i');
  }
  await _tap(t, 'quran.q.next');
  await _tap(t, 'quran.q.option.2');
  if (send) await _tap(t, 'quran.q.next');
}

Future<void> _hideHere(WidgetTester t) async {
  await _tap(t, 'quran.q.hide');
  await _tap(t, 'hide_question_unclear');
  await _tap(t, 'hide_question_send');
}

const _offline = ApiException(statusCode: 0, message: 'offline');
const _expired = ApiException(statusCode: 422, code: 'quran_test_expired', message: 'x');

void main() {
  setUpAll(() {
    translation = {
      ...jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>,
      for (final f in [File('docs/hubs/strings/new_u3b.json'), File('assets/_memo_steps_strings.json')])
        if (f.existsSync()) ...jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    };
  });
  late LocalDb db;
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
    db = MemoryLocalDb();
    final before = Outbox.instance;
    Outbox.instance = Outbox(open: () async => db, userId: () async => 3, available: () => true, status: SyncStatus());
    addTearDown(() => Outbox.instance = before);
  });

  group('today', () {
    test('passages end with the surah, at a gap and after five', () {
      QuranAyah a(int s, int n) => QuranAyah(surah: s, ayah: n, text: 'x');
      final l = [for (var i = 1; i <= 6; i++) a(67, i), a(67, 9), a(112, 1)];
      expect([for (final p in quranPassages(l)) [for (final x in p) x.ref]], [
        ['67:1', '67:2', '67:3', '67:4', '67:5'],
        ['67:6'],
        ['67:9'],
        ['112:1'],
      ]);
    });

    testWidgets('the day, a done day and no plan fit', (t) async {
      final met = QuranToday(plans: [QuranTodayPlan(plan: _today.plans.first.plan, goal: 2, learnedToday: 2)], learnedToday: 2, dueTotal: 12);
      for (final d in [_today, met, const QuranToday()]) {
        await expectNoLayoutErrors(
            t, () => QuranTodayView(today: d, surahName: _names, onStart: (_) {}, onReview: () {}, onTest: () {}, onPlans: () {}));
      }
      await expectNoLayoutErrors(t, () => QuranMemoSession(ayat: _today.plans.first.ayat, api: _Hub(), index: _index), scaffold: false);
    });

    testWidgets('six steps with a reciter, then learned with the refs; a failure keeps the step; the end leads to a test', (t) async {
      final hub = _Hub();
      final plan = _today.plans.first;
      await _pump(t, QuranTodayPage(api: hub));
      await _tap(t, 'quran.today.start.${plan.plan.id}');
      for (final a in plan.ayat) {
        expect(_screen(t), contains(a.text), reason: 'the text as sent');
      }
      final steps = quranMemoSteps(audio: true);
      for (final s in steps.take(steps.length - 1)) {
        expect(find.text(s.title), findsOneWidget);
        await _tap(t, 'v5.path.memorized');
      }
      expect(find.text('hub_q_step_3'.tr), findsOneWidget);
      expect(hub.log, ['today'], reason: 'nothing is learned before the last step');
      hub.errors.add(_offline);
      await _tap(t, 'v5.path.memorized');
      expect(find.text('hub_q_step_3'.tr), findsOneWidget);
      await _tap(t, 'v5.path.memorized');
      final refs = plan.ayat.map((a) => a.ref).join(' ');
      expect(hub.log, ['today', 'learned $refs', 'learned $refs']);
      expect(_k('quran.done'), findsOneWidget);
      await _tap(t, 'quran.memo.leave');
      expect(hub.log.last, 'today', reason: 'the day is read again');
      await _close(t);
    });

    testWidgets('a failure can be tried again; switched off asks nothing', (t) async {
      final hub = _Hub()..errors.add(_offline);
      await _pump(t, QuranTodayPage(api: hub));
      expect(_k('quran.today.start.5'), findsNothing);
      await t.tap(find.text('retry'.tr).hitTestable().first);
      await _frames(t);
      expect(_k('quran.today.start.5'), findsOneWidget);
      await _close(t);
      final off = _Hub();
      AppConfig.disableList = ['quran.memorize'];
      await _pump(t, QuranTodayPage(api: off));
      expect(off.log, isEmpty);
      await _close(t);
    });
  });

  group('test', () {
    testWidgets('chooser, every kind and its result fit', (t) async {
      await expectNoLayoutErrors(
          t, () => QuranTestPicker(index: _index, due: 3, learnedToday: 2, plans: _progress.plans, onStart: (_, _) {}),
          act: (t) => _tap(t, 'quran.test.choice.range'));
      final d = _draw();
      for (final q in d.questions) {
        await expectNoLayoutErrors(
            t,
            () => SingleChildScrollView(
                child: QuranQuestionView(key: ValueKey(q.kind), question: q, answer: null, surahName: _names, onChanged: (_) {})));
        for (final r in [
          _grade({q.key: 1}),
          _grade({q.key: 1}, wrong: {q.key}),
          _grade(const {}, out: {q.key}),
        ]) {
          await expectNoLayoutErrors(
              t,
              () => SingleChildScrollView(
                  child: QuranAnswerTile(
                      number: 1,
                      question: q,
                      surahName: _names,
                      given: q.kind == 'order' ? const [0, 1, 2, 3] : 1,
                      result: r.results.firstWhere((x) => x.key == q.key),
                      onRead: (_) {},
                      onHide: () async {})));
        }
      }
      await expectNoLayoutErrors(t, () => _session(_Hub()), scaffold: true);
    });

    testWidgets('the chooser sends the scope and the count that were chosen', (t) async {
      final hub = _Hub();
      await _pump(t, QuranTestPage(api: hub));
      expect(_k('quran.test.choice.due'), _today.dueTotal > 0 ? findsOneWidget : findsNothing);
      await _tap(t, 'quran.test.choice.plan.5');
      await _tap(t, 'quran.test.start');
      expect(hub.log.last, 'draw {"type":"plan","plan_id":5} 10 null');
      expect(_k('quran.q.next'), findsOneWidget);
      await _close(t);
    });

    testWidgets('all four kinds: what is sent, the score, the right text; the keys and the token are never on screen', (t) async {
      final hub = _Hub();
      await _pump(t, _session(hub), scaffold: true);
      final seen = StringBuffer();
      await _tap(t, 'quran.q.option.1');
      seen.write(_screen(t));
      expect(_k('quran.q.gap'), findsOneWidget, reason: 'a picked word is never put into the ayah');
      await _tap(t, 'quran.q.next');
      seen.write(_screen(t));
      await _tap(t, 'quran.q.back');
      await _answerAll(t);
      expect(hub.submits.single.$1, 'T1');
      expect(hub.submits.single.$2, {
        'missing_word:112:1': 1,
        'next_ayah:112:1': 0,
        'order:112:1': [3, 2, 1, 0],
        'which_surah:112:4': 2,
      });
      expect(find.textContaining('4 of 4'), findsOneWidget);
      expect(_k('quran.result.0'), findsOneWidget);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await _frames(t);
      seen.write(_screen(t));
      for (final k in [..._right.keys, 'T1']) {
        expect(seen.toString(), isNot(contains(k)));
      }
      await _close(t);
    });

    testWidgets('a typed word', (t) async {
      final hub = _Hub();
      await _pump(t, _session(hub), scaffold: true);
      await _tap(t, 'quran.q.typing');
      await t.enterText(find.byType(EditableText), ' هو ');
      await _frames(t);
      await _tap(t, 'quran.q.next');
      for (var i = 0; i < 3; i++) {
        await _tap(t, 'quran.q.skip');
      }
      expect(hub.submits.single.$2, {'missing_word:112:1': 'هو'});
      expect(find.text('hub_q_not_counted'.tr), findsNWidgets(3));
      await _close(t);
    });

    testWidgets('a lost answer is sent again with the same token and the same answers', (t) async {
      final hub = _Hub()..errors.add(_offline);
      await _pump(t, _session(hub), scaffold: true);
      await _answerAll(t);
      expect(_k('quran.q.error'), findsOneWidget);
      await _tap(t, 'quran.q.next');
      expect(hub.submits, hasLength(2));
      expect(hub.submits[1].$1, hub.submits[0].$1);
      expect(hub.submits[1].$2, hub.submits[0].$2);
      expect(_k('quran.result.0'), findsOneWidget);
      await _close(t);
    });

    testWidgets('an expired test offers a new one', (t) async {
      final hub = _Hub();
      await _pump(t, QuranTestPage(scope: const QuranTestScope.due(), api: hub));
      hub.errors.add(_expired);
      await _answerAll(t);
      expect(_k('quran.test.dead'), findsOneWidget);
      await t.tap(find.text('hub_q_test_new'.tr));
      await _frames(t);
      expect(hub.draws, 2);
      expect(_k('quran.q.next'), findsOneWidget);
      await _close(t);
    });

    testWidgets('nothing to ask: another test can be chosen', (t) async {
      final hub = _Hub()..errors.add(const ApiException(statusCode: 409, code: 'quran_no_questions', message: 'x'));
      await _pump(t, QuranTestPage(scope: const QuranTestScope.due(), api: hub));
      expect(_k('quran.test.none'), findsOneWidget);
      await t.tap(find.text('hub_q_test_other'.tr));
      await _frames(t);
      expect(_k('quran.test.start'), findsOneWidget);
      await _close(t);
    });

    testWidgets('nothing answered is not sent; leaving with answers asks first', (t) async {
      final hub = _Hub();
      await _pump(t, _session(hub), scaffold: true);
      for (var i = 0; i < 4; i++) {
        await _tap(t, 'quran.q.skip');
      }
      expect(hub.submits, isEmpty);
      expect(_k('quran.q.error'), findsOneWidget);
      await _tap(t, 'quran.q.option.1');
      await t.binding.handlePopRoute();
      await _frames(t);
      expect(find.text('hub_q_leave_ask'.tr), findsOneWidget);
      await _close(t);
    });

    testWidgets('hidden during the test: no answer is sent, the total is the server\'s, and it is drawn as left out', (t) async {
      final hub = _Hub()..out = {'missing_word:112:1'};
      final reports = _Reports()..gate = Completer<void>();
      await _pump(t, _session(hub, reports: reports), scaffold: true, student: true);
      await _tap(t, 'quran.q.option.1'); // answered, then hidden: the answer goes too
      await _hideHere(t);
      expect(reports.sent, ['missing_word:112:1']);
      // the sheet is closed before the server answered: the round waits
      await t.binding.handlePopRoute();
      await _frames(t);
      expect(_k('quran.q.gap'), findsOneWidget);
      expect(t.widget<AppButton>(_k('quran.q.next')).onPressed, isNull);
      reports.gate!.complete();
      await _frames(t);
      expect(_k('quran.q.gap'), findsNothing, reason: 'on to the next question');
      expect(find.textContaining('1 of 3'), findsWidgets);
      await _tap(t, 'quran.q.option.0');
      await _tap(t, 'quran.q.next');
      await _tap(t, 'quran.q.skip');
      await _tap(t, 'quran.q.option.2');
      await _tap(t, 'quran.q.next');
      expect(hub.submits.single.$2, {'next_ayah:112:1': 0, 'which_surah:112:4': 2});
      expect(find.textContaining('2 of 3'), findsOneWidget);
      expect(find.text('hub_q_left_out'.tr), findsOneWidget);
      expect(find.text('hub_q_not_counted'.tr), findsOneWidget);
      await _close(t);
    });

    testWidgets('a guest has no hide button; every question hidden = a new test', (t) async {
      await _pump(t, _session(_Hub()), scaffold: true);
      expect(_k('quran.q.hide'), findsNothing);
      await _close(t);
      var again = 0;
      await _pump(t, _session(_Hub(), reports: _Reports(), onAgain: () => again++), scaffold: true, student: true);
      for (var i = 0; i < 4; i++) {
        await _hideHere(t);
        await _tap(t, 'hide_question_close');
      }
      expect(again, 1);
      await _close(t);
    });
  });

  group('review', () {
    testWidgets('fits; nothing memorised leads to memorising', (t) async {
      final clear = QuranHubProgress.fromJson({
        ..._bodies[16] as Map<String, dynamic>,
        'surahs': const [
          {'surah': 112, 'card_ayahs': 4, 'due': 0, 'weak': 0},
        ],
        'cards': const {'total': 4, 'due': 0, 'weak': 0},
      });
      final none = QuranHubProgress.fromJson(const {'surahs': [], 'juz': [], 'recent': []});
      for (final p in [_progress, clear, none]) {
        await expectNoLayoutErrors(
            t, () => QuranReviewView(own: p, surahName: _names, onStart: () {}, onSurah: (_) {}, onTest: () {}, onMemorize: () {}));
      }
      var go = 0;
      await _pump(t, QuranReviewView(own: none, surahName: _names, onStart: () {}, onMemorize: () => go++), scaffold: true);
      await t.tap(find.text('hub_q_memo_start'.tr));
      expect(go, 1);
      await _close(t);
    });

    testWidgets('start and a surah', (t) async {
      final log = <Object>[];
      await _pump(t, QuranReviewView(own: _progress, surahName: _names, onStart: () => log.add('due'), onSurah: log.add), scaffold: true);
      await _tap(t, 'quran.due.start');
      await _tap(t, 'quran.review.112');
      expect(log, ['due', 112]);
      await _close(t);
    });
  });

  group('learn', () {
    // not facts about the Quran: these only stand for what the team will write
    const notes = [
      QuranNote(id: 1, scope: 'surah', refNo: 67, lang: 'en', title: 'A title', body: 'First line\nsecond line', sourceRef: 'A book, p. 12'),
      QuranNote(id: 2, scope: 'surah', refNo: 67, ayahFrom: 2, ayahTo: 4, kind: 'tajweed', lang: 'en', body: 'A rule'),
      QuranNote(id: 3, scope: 'surah', refNo: 67, lang: 'ar', body: 'نص'),
    ];

    testWidgets('fits with notes and without', (t) async {
      for (final l in [notes, const <QuranNote>[]]) {
        for (final p in [const QuranPlace.surah(67), const QuranPlace.page(604)]) {
          await expectNoLayoutErrors(t, () => QuranNotesView(place: p, index: _index, notes: l, onChange: () {}, onRead: () {}));
        }
      }
    });

    testWidgets('the text as sent, a source only where there is one, the app\'s language', (t) async {
      final api = _Notes()..items = notes;
      await _pump(t, QuranLearnPage(surah: 67, api: _Hub(), notes: api));
      expect(api.log, ['surah 67']);
      expect(find.text('First line\nsecond line'), findsOneWidget);
      expect(_k('quran.note.1.source'), findsOneWidget);
      expect(find.textContaining('A book, p. 12'), findsOneWidget);
      expect(_k('quran.note.2'), findsOneWidget);
      expect(_k('quran.note.2.source'), findsNothing);
      expect(_k('quran.note.3'), findsNothing);
      await _close(t);
      expect(quranNotesHere([notes.last]), [notes.last]);
    });

    testWidgets('a failure, and the switch off', (t) async {
      final api = _Notes()..error = _offline;
      await _pump(t, QuranLearnPage(page: 604, api: _Hub(), notes: api));
      expect(_k('quran.learn.read'), findsNothing);
      api.error = null;
      await t.tap(find.text('retry'.tr).hitTestable().first);
      await _frames(t);
      expect(api.log, ['page 604', 'page 604']);
      expect(_k('quran.learn.empty'), findsOneWidget);
      await _close(t);
      AppConfig.disableList = ['quran.learn'];
      final off = _Notes();
      await _pump(t, QuranLearnPage(page: 604, api: _Hub(), notes: off));
      expect(off.log, isEmpty);
      expect(find.text('hub_q_learn_off'.tr), findsOneWidget);
      await _close(t);
    });
  });

  test('where the person stopped and the text size survive a restart', () async {
    QuranReading.stoppedAt('3', const QuranPlace.surah(67, ayah: 5));
    QuranReading.keepSize('3', 3);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    QuranReading.clear(); // the app was closed
    expect(QuranReading.placeOf('3'), isNull);
    await QuranReading.restore('3');
    expect(QuranReading.placeOf('3'), const QuranPlace.surah(67, ayah: 5));
    expect(QuranReading.sizeOf('3'), 3);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    // another person on this device
    QuranReading.clear();
    Outbox.instance = Outbox(open: () async => db, userId: () async => 4, available: () => true, status: SyncStatus());
    await QuranReading.restore('4');
    expect(QuranReading.placeOf('4'), isNull);
  });
}
