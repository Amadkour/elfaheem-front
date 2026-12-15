// The Quran memorising flows where a mistake costs the student: the range a plan covers (surahs, pages, juz: what is
// refused before anything is sent, and what is sent), the daily goal's limits, a plan that is edited (only its goal),
// a server that refuses (the sheet stays with everything that was chosen), one save for two taps; the plans page,
// the review page and the test when the server fails; and a test graded with wrong answers.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/local_db.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_status.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/memo/plan_list_page.dart';
import 'package:flutter_education_app/features/quran/memo/plan_sheet.dart';
import 'package:flutter_education_app/features/quran/memo/plan_text.dart';
import 'package:flutter_education_app/features/quran/memo/quran_review_session.dart';
import 'package:flutter_education_app/features/quran/memo/quran_test_session.dart';
import 'package:flutter_education_app/features/quran/memo/range_fields.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';
import 'quran_test_kit.dart';

final List<Object?> _bodies = [for (final x in jsonDecode(File('test/fixtures/hubs/quran.json').readAsStringSync()) as List) (x as Map)['body']];
final _progress = QuranHubProgress.fromJson(_bodies[16]);
final _questions = [for (final i in [9, 10, 11, 12]) _bodies[i] as Map<String, dynamic>];
final _names = quranNames(quranFxIndex);

QuranMemoPlan _plan(int id, {String scope = 'surah', int from = 112, int to = 114, String state = 'active', int goal = 2}) => QuranMemoPlan(
    id: id, scope: scope, fromNo: from, toNo: to, state: state, dailyGoal: goal, ayatTotal: 15, ayatLearned: 4, percent: 26.7, next: (surah: 113, ayah: 1), daysLeft: 6);

/// What the form was asked to save, and what it answers.
class _Saves {
  final drafts = <QuranPlanDraft>[];
  final errors = <Object>[];
  Completer<void>? gate;

  Future<QuranMemoPlan> call(QuranPlanDraft d) async {
    drafts.add(d);
    await gate?.future;
    if (errors.isNotEmpty) throw errors.removeAt(0);
    return _plan(9, scope: d.scope, from: d.fromNo, to: d.toNo, goal: d.dailyGoal);
  }
}

class _Hub extends QuranHubApi {
  _Hub({List<QuranMemoPlan>? plans}) : items = plans ?? [];
  List<QuranMemoPlan> items;
  final log = <String>[];
  final errors = <Object>[];
  final submits = <Map<String, Object>>[];
  QuranTestResult Function(Map<String, Object> answers)? grade;

  T _answer<T>(String call, T Function() f) {
    log.add(call);
    if (errors.isNotEmpty) throw errors.removeAt(0);
    return f();
  }

  @override
  Future<QuranHubState> hub() async => const QuranHubState(enabled: true, chosen: true);
  @override
  Future<QuranSurahIndex> surahs() async => quranFxIndex;
  @override
  Future<({List<QuranMemoPlan> items, int max})> plans({bool archived = false}) async => _answer('plans', () => (items: items, max: 12));
  @override
  Future<QuranMemoPlan> createPlan({required String scope, required int fromNo, int? toNo, int? dailyGoal}) async =>
      _answer('create $scope $fromNo-$toNo $dailyGoal', () => _plan(9, scope: scope, from: fromNo, to: toNo!, goal: dailyGoal!));
  @override
  Future<QuranMemoPlan> updatePlan(int id, {int? dailyGoal, String? state}) async =>
      _answer('update $id $dailyGoal $state', () => _plan(id, goal: dailyGoal ?? 2, state: state ?? 'active'));
  @override
  Future<void> deletePlan(int id) async => _answer('delete $id', () {});
  @override
  Future<QuranHubProgress> progress() async => _answer('progress', () => _progress);
  @override
  Future<QuranToday> today({String? reciter}) async => _answer('today', () => QuranToday.fromJson(_bodies[6]));
  @override
  Future<QuranTestDraw> drawTest(QuranTestScope scope, {List<String>? kinds, int? count, bool? learnedOnly}) async =>
      _answer('draw ${jsonEncode(scope.toJson())}', () => QuranTestDraw.fromJson({'token': 'T', 'questions': _questions}));
  @override
  Future<QuranTestResult> submitTest(String token, Map<String, Object> answers) async {
    submits.add(answers);
    return _answer('submit', () => grade!(answers));
  }
}

Finder _field(String key) => find.descendant(of: qk(key), matching: find.byType(EditableText));

Future<void> _type(WidgetTester t, String key, String text) async {
  await t.enterText(_field(key), text);
  await quranFrames(t, 3);
}

Future<void> _scope(WidgetTester t, String scope) async {
  await t.tap(find.descendant(of: qk('quran.plan.scope'), matching: find.text('hub_q_scope_$scope'.tr)));
  await quranFrames(t, 4);
}

/// The form in a sheet's place: a Navigator under it so a save can pop.
Widget _form(_Saves saves, {QuranMemoPlan? plan, String scope = 'surah', ValueChanged<QuranMemoPlan?>? onClosed}) => Builder(
      builder: (context) => Center(
        child: TextButton(
          key: const ValueKey('open'),
          onPressed: () async {
            final r = await Navigator.of(context).push<QuranMemoPlan>(
                MaterialPageRoute(builder: (_) => Scaffold(body: SingleChildScrollView(child: QuranPlanForm(index: quranFxIndex, plan: plan, initialScope: scope, onSave: saves.call)))));
            onClosed?.call(r);
          },
          child: const Text('open'),
        ),
      ),
    );

Future<void> _openForm(WidgetTester t, _Saves saves, {QuranMemoPlan? plan, String scope = 'surah', ValueChanged<QuranMemoPlan?>? onClosed}) async {
  await quranPump(t, _form(saves, plan: plan, scope: scope, onClosed: onClosed), size: const Size(390, 1400));
  await quranTap(t, 'open');
  expect(find.byType(QuranPlanForm), findsOneWidget);
}

void main() {
  setUpAll(loadQuranStrings);
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
    final db = MemoryLocalDb();
    final before = Outbox.instance;
    Outbox.instance = Outbox(open: () async => db, userId: () async => 3, available: () => true, status: SyncStatus());
    addTearDown(() => Outbox.instance = before);
  });

  group('a range of the mushaf', () {
    QuranRange range(String scope) => QuranRange(quranFxIndex, scope: scope);

    test('it starts where most people start: the last surah, the last juz, the last page', () {
      final r = range('surah');
      addTearDown(r.dispose);
      expect(r.value, (114, 114));
      expect(r.check(), isNull);
      r.scope = 'juz';
      expect(r.value, (30, 30));
      r.scope = 'pages';
      expect(r.value, (quranFxIndex.pages, quranFxIndex.pages));
      expect(r.check(), isNull);
    });

    test('pages: 1 to the last page only, numbers only, in order; Arabic-Indic digits are numbers', () {
      final r = range('pages');
      addTearDown(r.dispose);
      final last = quranFxIndex.pages;
      String? check(String a, String b) {
        r.fromPage.text = a;
        r.toPage.text = b;
        return r.check();
      }

      final outside = 'hub_q_page_range'.tr.replaceAll('{a}', appDigits('1')).replaceAll('{b}', appDigits('$last'));
      for (final (a, b) in [('0', '5'), ('1', '${last + 1}'), ('-3', '5'), ('', '5'), ('5', ''), ('abc', '5'), ('1.5', '3'), ('5', '0'), (' ', ' ')]) {
        expect(check(a, b), outside, reason: '"$a"-"$b"');
      }
      expect(check('9', '3'), 'hub_q_range_bad'.tr, reason: 'the end is before the start');
      expect(check('1', '1'), isNull, reason: 'one page is a range');
      expect(check('1', '$last'), isNull, reason: 'the whole mushaf');
      expect(check(' 3 ', ' 9 '), isNull, reason: 'spaces round a number');
      expect(check('٣', '٩'), isNull);
      expect(r.value, (3, 9), reason: 'Arabic-Indic digits are read as the numbers they are');
    });

    test('surahs and juz: a start after its end is refused, one of each is fine', () {
      final r = range('surah');
      addTearDown(r.dispose);
      r
        ..fromSurah = 114
        ..toSurah = 112;
      expect(r.check(), 'hub_q_range_bad'.tr);
      r.toSurah = 114;
      expect(r.check(), isNull);
      r
        ..fromSurah = 1
        ..toSurah = 114;
      expect(r.check(), isNull);
      r
        ..scope = 'juz'
        ..fromJuz = 30
        ..toJuz = 29;
      expect(r.check(), 'hub_q_range_bad'.tr);
      r.fromJuz = 29;
      expect(r.check(), isNull);
      expect(r.value, (29, 29));
    });

    testWidgets('the three kinds fit a 320 phone and a wide window, ar / en, text 1.3', (t) async {
      for (final scope in kQuranPlanScopes) {
        await expectNoLayoutErrors(t, () => SingleChildScrollView(child: QuranPlanForm(index: quranFxIndex, initialScope: scope, onSave: _Saves().call)));
      }
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: QuranPlanForm(index: quranFxIndex, plan: _plan(2, scope: 'pages', from: 1, to: 20), onSave: _Saves().call)));
    });
  });

  group('a new plan', () {
    testWidgets('pages: a bad range is said in words and NOTHING is sent; put right, exactly what was typed is sent', (t) async {
      final saves = _Saves();
      QuranMemoPlan? saved;
      await _openForm(t, saves, onClosed: (p) => saved = p);
      await _scope(t, 'pages');
      await _type(t, 'quran.plan.from.page', '9');
      await _type(t, 'quran.plan.to.page', '3');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts, isEmpty);
      expect(find.text('hub_q_range_bad'.tr), findsOneWidget);
      await _type(t, 'quran.plan.to.page', '9999');
      expect(find.text('hub_q_range_bad'.tr), findsNothing, reason: 'a change clears the old message');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts, isEmpty);
      expect(find.textContaining('${quranFxIndex.pages}'), findsWidgets, reason: 'it says how far the pages go');
      await _type(t, 'quran.plan.to.page', '12');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts, [(scope: 'pages', fromNo: 9, toNo: 12, dailyGoal: 3)]);
      expect(find.byType(QuranPlanForm), findsNothing, reason: 'saved = the sheet closes');
      expect(saved?.scope, 'pages');
      await quranClose(t);
    });

    testWidgets('one page, and one ayah a day, are a plan', (t) async {
      final saves = _Saves();
      await _openForm(t, saves, scope: 'pages');
      await _type(t, 'quran.plan.from.page', '1');
      await _type(t, 'quran.plan.to.page', '1');
      await _type(t, 'quran.plan.goal', '1');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts, [(scope: 'pages', fromNo: 1, toNo: 1, dailyGoal: 1)]);
      await quranClose(t);
    });

    testWidgets('juz and surahs send their own numbers, never the other kind\'s', (t) async {
      final saves = _Saves();
      await _openForm(t, saves);
      await _scope(t, 'pages');
      await _type(t, 'quran.plan.from.page', '7'); // typed, then the student changes their mind
      await _scope(t, 'juz');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts.single, (scope: 'juz', fromNo: 30, toNo: 30, dailyGoal: 3));
      await _openForm(t, saves);
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts.last, (scope: 'surah', fromNo: 114, toNo: 114, dailyGoal: 3));
      await quranClose(t);
    });

    testWidgets('the daily goal: 1 to $kQuranGoalMax, a number; anything else is refused before it is sent', (t) async {
      final saves = _Saves();
      await _openForm(t, saves);
      final bad = 'hub_q_goal_bad'.tr.replaceAll('{a}', appDigits('1')).replaceAll('{b}', appDigits('$kQuranGoalMax'));
      for (final g in ['0', '${kQuranGoalMax + 1}', '', '-1', 'abc', '2.5', '999999999999999999999']) {
        await _type(t, 'quran.plan.goal', g);
        await quranTap(t, 'quran.plan.save');
        expect(saves.drafts, isEmpty, reason: 'goal "$g" was sent');
        expect(find.text(bad), findsOneWidget, reason: 'goal "$g"');
        expect(find.byType(QuranPlanForm), findsOneWidget);
      }
      await _type(t, 'quran.plan.goal', '$kQuranGoalMax');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts.single.dailyGoal, kQuranGoalMax);
      await _openForm(t, saves);
      await _type(t, 'quran.plan.goal', '٥');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts.last.dailyGoal, 5, reason: 'an Arabic keyboard\'s digits');
      await quranClose(t);
    });

    testWidgets('the estimate counts the ayat of the surahs chosen, and is not guessed for pages or a bad goal', (t) async {
      final saves = _Saves();
      await _openForm(t, saves);
      final ayat = quranFxIndex.surah(114)!.ayat;
      expect(qk('quran.plan.estimate'), findsOneWidget);
      expect(find.descendant(of: qk('quran.plan.estimate'), matching: find.textContaining(quranAyatText(ayat))), findsOneWidget);
      await _type(t, 'quran.plan.goal', '0');
      expect(qk('quran.plan.estimate'), findsNothing, reason: 'no days out of a goal of nothing');
      await _type(t, 'quran.plan.goal', '2');
      expect(qk('quran.plan.estimate'), findsOneWidget);
      await _scope(t, 'pages');
      expect(qk('quran.plan.estimate'), findsNothing, reason: 'the index does not count a page\'s ayat');
      await quranClose(t);
    });

    testWidgets('the server refuses: the sheet stays with everything chosen, says why, and the next save sends the same', (t) async {
      final saves = _Saves()..errors.addAll([
        const ApiException(statusCode: 409, code: 'quran_plan_exists', message: 'x'),
        const ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network),
      ]);
      await _openForm(t, saves, scope: 'pages');
      await _type(t, 'quran.plan.from.page', '20');
      await _type(t, 'quran.plan.to.page', '25');
      await _type(t, 'quran.plan.goal', '7');
      for (var i = 0; i < 2; i++) {
        await quranTap(t, 'quran.plan.save');
        expect(find.byType(QuranPlanForm), findsOneWidget, reason: 'refusal ${i + 1}');
        expect(t.widget<EditableText>(_field('quran.plan.from.page')).controller.text, '20');
        expect(t.widget<EditableText>(_field('quran.plan.to.page')).controller.text, '25');
        expect(t.widget<EditableText>(_field('quran.plan.goal')).controller.text, '7');
        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget, reason: 'it says something went wrong');
      }
      await quranTap(t, 'quran.plan.save');
      expect(find.byType(QuranPlanForm), findsNothing);
      expect(saves.drafts, List.filled(3, (scope: 'pages', fromNo: 20, toNo: 25, dailyGoal: 7)));
      await quranClose(t);
    });

    testWidgets('two quick taps on Start are one plan', (t) async {
      final saves = _Saves()..gate = Completer<void>();
      await _openForm(t, saves);
      await t.tap(qk('quran.plan.save'));
      await t.pump();
      await t.tap(qk('quran.plan.save'), warnIfMissed: false);
      await t.pump();
      await t.tap(qk('quran.plan.save'), warnIfMissed: false);
      await quranFrames(t, 3);
      expect(saves.drafts, hasLength(1));
      saves.gate!.complete();
      await quranFrames(t);
      expect(find.byType(QuranPlanForm), findsNothing);
      expect(saves.drafts, hasLength(1));
      await quranClose(t);
    });
  });

  group('an existing plan', () {
    testWidgets('editing changes the daily goal only: what it covers is shown, not offered, and is not checked again', (t) async {
      final saves = _Saves();
      final plan = _plan(4, scope: 'pages', from: 1, to: 20, goal: 6);
      await _openForm(t, saves, plan: plan);
      expect(qk('quran.plan.scope'), findsNothing);
      expect(qk('quran.plan.from.page'), findsNothing);
      expect(find.text(quranPlanTitle(plan, _names)), findsOneWidget);
      expect(find.text('hub_q_range_fixed'.tr), findsOneWidget);
      expect(t.widget<EditableText>(_field('quran.plan.goal')).controller.text, '6', reason: 'it opens on the plan\'s own goal');
      expect(qk('quran.plan.estimate'), findsNothing);
      await _type(t, 'quran.plan.goal', '0');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts, isEmpty);
      await _type(t, 'quran.plan.goal', '10');
      await quranTap(t, 'quran.plan.save');
      expect(saves.drafts.single.dailyGoal, 10);
      await quranClose(t);
    });

    testWidgets('the page: an edit sends the goal alone; pause and resume; a delete asks first and a "no" deletes nothing', (t) async {
      final hub = _Hub(plans: [_plan(2), _plan(3, scope: 'juz', from: 30, to: 30, state: 'paused')]);
      await quranPump(t, QuranPlansPage(api: hub), scaffold: false);
      await quranTap(t, 'quran.plan.edit.2');
      await _type(t, 'quran.plan.goal', '8');
      await quranTap(t, 'quran.plan.save');
      expect(hub.log.last, 'update 2 8 null', reason: 'no range, no state');
      await quranTap(t, 'quran.plan.toggle.2');
      expect(hub.log.last, 'update 2 null paused');
      await quranTap(t, 'quran.plan.toggle.3');
      expect(hub.log.last, 'update 3 null active');
      final before = hub.log.length;
      await quranTap(t, 'quran.plan.delete.3');
      expect(hub.log, hasLength(before), reason: 'it asks first');
      await t.tap(find.text('hub_q_cancel'.tr).last);
      await quranFrames(t);
      expect(hub.log.where((l) => l.startsWith('delete')), isEmpty);
      expect(qk('quran.plan.3'), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('the page: a refused pause or delete leaves the plan as it was, and says so', (t) async {
      final hub = _Hub(plans: [_plan(2)]);
      await quranPump(t, QuranPlansPage(api: hub), scaffold: false);
      hub.errors.add(const ApiException(statusCode: 500, message: 'x'));
      await quranTap(t, 'quran.plan.toggle.2');
      expect(find.text('hub_q_state_paused'.tr), findsNothing, reason: 'not drawn as paused when the server said no');
      expect(qk('quran.plan.2'), findsOneWidget);
      hub.errors.add(const ApiException(statusCode: 500, message: 'x'));
      await quranTap(t, 'quran.plan.delete.2');
      await t.tap(find.text('hub_q_delete'.tr).last);
      await quranFrames(t);
      expect(qk('quran.plan.2'), findsOneWidget, reason: 'still there: the delete failed');
      await quranClose(t);
    });

    testWidgets('the page: no plans is an empty state with a way to start; a failed load can be tried again', (t) async {
      final hub = _Hub();
      await quranPump(t, QuranPlansPage(api: hub), scaffold: false);
      expect(qk('quran.plan.empty'), findsOneWidget);
      await t.tap(find.text('hub_q_plan_start'.tr));
      await quranFrames(t);
      expect(find.byType(QuranPlanForm), findsOneWidget, reason: 'the empty state leads to a new plan');
      await quranClose(t);

      final failing = _Hub(plans: [_plan(2)])..errors.add(const ApiException(statusCode: 500, message: 'x'));
      await quranPump(t, QuranPlansPage(api: failing), scaffold: false);
      expect(qk('quran.plan.2'), findsNothing);
      await t.tap(find.text('retry'.tr).hitTestable().first);
      await quranFrames(t);
      expect(qk('quran.plan.2'), findsOneWidget);
      await quranClose(t);
    });
  });

  group('review and a test when things go wrong', () {
    testWidgets('review: a failed load is an error with a retry, and the retry shows the surahs', (t) async {
      final hub = _Hub()..errors.add(const ApiException(statusCode: 500, message: 'x'));
      await quranPump(t, QuranReviewPage(api: hub), scaffold: false);
      expect(find.byType(QuranReviewView), findsNothing);
      await t.tap(find.text('retry'.tr).hitTestable().first);
      await quranFrames(t);
      expect(find.byType(QuranReviewView), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('review: the memorising part is switched off: nothing is asked for', (t) async {
      AppConfig.disableList = ['quran.memorize'];
      final hub = _Hub();
      await quranPump(t, QuranReviewPage(api: hub), scaffold: false);
      expect(hub.log.where((l) => l == 'progress'), isEmpty);
      expect(find.byType(QuranReviewView), findsNothing);
      await quranClose(t);
    });

    testWidgets('a test that cannot be drawn says so and can be tried again, without leaving', (t) async {
      final hub = _Hub()..errors.add(const ApiException(statusCode: 500, message: 'x'));
      await quranPump(t, QuranTestPage(scope: const QuranTestScope.due(), api: hub), scaffold: false);
      expect(qk('quran.q.next'), findsNothing);
      await t.tap(find.text('retry'.tr).hitTestable().first);
      await quranFrames(t);
      expect(qk('quran.q.next'), findsOneWidget);
      expect(hub.log.where((l) => l.startsWith('draw')), hasLength(2));
      await quranClose(t);
    });

    testWidgets('wrong answers: every answer is sent as given, the score is the server\'s, and each wrong one shows what was right', (t) async {
      final hub = _Hub();
      hub.grade = (answers) => QuranTestResult.fromJson({
            'score': 1,
            'total': 4,
            'answered': answers.length,
            'results': [
              {'key': 'missing_word:112:1', 'kind': 'missing_word', 'right': false, 'skipped': false, 'correct': {'index': 1, 'word': 'هُوَ'}, 'cards': const []},
              {'key': 'next_ayah:112:1', 'kind': 'next_ayah', 'right': true, 'skipped': false, 'correct': {'index': 0, 'surah': 112, 'ayah': 2, 'text': 'ٱللَّهُ ٱلصَّمَدُ'}, 'cards': const []},
              {'key': 'order:112:1', 'kind': 'order', 'right': false, 'skipped': true, 'correct': null, 'cards': const []},
              {'key': 'which_surah:112:4', 'kind': 'which_surah', 'right': false, 'skipped': false, 'correct': {'index': 2, 'surah': {'number': 112, 'name_ar': 'الإخلاص', 'name_en': 'Al-Ikhlaas'}}, 'cards': const []},
            ],
          });
      final draw = QuranTestDraw.fromJson({'token': 'T', 'questions': _questions});
      await quranPump(
          t,
          QuranTestSession(draw: draw, submit: (a) => hub.submitTest(draw.token, a), surahName: _names, onAgain: () {}, onChoose: () {}, onLeave: () {}, onRead: (_) {}),
          size: const Size(390, 3000));
      await quranTap(t, 'quran.q.option.0'); // wrong: the word is option 1
      await quranTap(t, 'quran.q.next');
      await quranTap(t, 'quran.q.option.0');
      await quranTap(t, 'quran.q.next');
      await quranTap(t, 'quran.q.skip'); // the order question
      await quranTap(t, 'quran.q.option.0'); // wrong surah
      await quranTap(t, 'quran.q.next');
      expect(hub.submits, hasLength(1));
      expect(hub.submits.single, {'missing_word:112:1': 0, 'next_ayah:112:1': 0, 'which_surah:112:4': 0}, reason: 'what the student chose, the skipped one left out');
      expect(qk('quran.result'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        expect(qk('quran.result.$i'), findsOneWidget, reason: 'every question is in the result');
      }
      final screen = [
        for (final w in t.widgetList<RichText>(find.byType(RichText))) w.text.toPlainText(),
      ].join('\n');
      expect(screen, contains('هُوَ'), reason: 'the right word, as sent');
      expect(screen, contains('Al-Ikhlaas'), reason: 'the right surah');
      expect(screen.contains('missing_word:112:1') || screen.contains('"T"'), isFalse, reason: 'no keys and no token on the screen');
      await quranClose(t);
    });
  });
}
