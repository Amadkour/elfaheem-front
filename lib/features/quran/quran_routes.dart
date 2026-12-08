// lib/features/quran/quran_routes.dart — every destination of the Quran section, one function each. The home, the
// reader, the plans and the progress page open each other only through here.
//
//   openQuranIndex · openQuranReader · pickQuranPlace   the mushaf (reader/)
//   openQuranPlans                                      the memorising plans (memo/plan_list_page.dart)
//   openQuranProgress                                   "My memorization" (quran_progress.dart)
//   openQuranGames                                      the Quran hub of the Games tab
//   openQuranToday · openQuranReview · openQuranTest · openQuranLearn
//
// A `…Ready` getter is false while the platform has that part switched off: its doors and buttons are not drawn.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show DeferredPage;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart' show quranLearnOff;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';

import 'learn/quran_learn_page.dart' deferred as learn;
import 'memo/plan_list_page.dart' deferred as plans;
import 'memo/quran_review_session.dart' deferred as review;
import 'memo/quran_test_session.dart' deferred as tests;
import 'memo/quran_today_session.dart' deferred as today;
import 'quran_progress.dart' deferred as progress;
import 'reader/quran_index_page.dart' deferred as index;
import 'reader/quran_place.dart';
import 'reader/quran_reader_page.dart' deferred as reader;

// ── the pages ────────────────────────────────────────────────────────────────

/// Today's new ayat (of one plan, or of every active plan).
Widget quranTodayPage({int? planId}) =>
    DeferredPage(id: 'quran_today', load: today.loadLibrary, builder: (_) => today.QuranTodayPage(planId: planId));

/// What is due for review today, how well each surah stays, and the review session.
Widget quranReviewPage() => DeferredPage(id: 'quran_review', load: review.loadLibrary, builder: (_) => review.QuranReviewPage());

/// A test over [scope] (null: the student chooses). [learnedOnly]: only the ayat they memorised (null: the server's rule).
Widget quranTestPage([QuranTestScope? scope, bool? learnedOnly]) => DeferredPage(
    id: 'quran_test', load: tests.loadLibrary, builder: (_) => tests.QuranTestPage(scope: scope, learnedOnly: learnedOnly));

/// The Learn notes, opened on a surah or a page (neither: where the person last read).
Widget quranLearnPage({int? surah, int? page}) =>
    DeferredPage(id: 'quran_learn', load: learn.loadLibrary, builder: (_) => learn.QuranLearnPage(surah: surah, page: page));

// ── is it there? ─────────────────────────────────────────────────────────────

bool get quranTodayReady => !quranMemorizeOff();
bool get quranReviewReady => !quranMemorizeOff();
bool get quranTestReady => !quranMemorizeOff();
bool get quranLearnReady => !quranLearnOff();

// ── openers (each ends when the person comes back) ───────────────────────────

Future<T?> _push<T>(BuildContext context, String name, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute<T>(settings: RouteSettings(name: name), builder: (_) => page));

/// A page of the signed-in student: a guest gets the sign-in sheet.
Future<void> _mine(BuildContext context, String name, Widget page) async {
  if (GuestGuard.ensure(context)) await _push<void>(context, name, page);
}

/// The contents: by surah, page or juz, with "continue".
Future<void> openQuranIndex(BuildContext context) => _push<void>(
    context, '/quran/read', DeferredPage(id: 'quran_index', load: index.loadLibrary, builder: (_) => index.QuranIndexPage()));

/// The contents as a chooser: answers the place picked (null = closed).
Future<QuranPlace?> pickQuranPlace(BuildContext context) => _push<QuranPlace>(context, '/quran/read/contents',
    DeferredPage(id: 'quran_index', load: index.loadLibrary, builder: (_) => index.QuranIndexPage(pick: true)));

Future<void> openQuranReader(BuildContext context, QuranPlace place) => _push<void>(context, '/quran/read/text',
    DeferredPage(id: 'quran_reader', load: reader.loadLibrary, builder: (_) => reader.QuranReaderPage(place: place)));

Future<void> openQuranPlans(BuildContext context) => _mine(
    context, '/quran/plans', DeferredPage(id: 'quran_plans', load: plans.loadLibrary, builder: (_) => plans.QuranPlansPage()));

Future<void> openQuranProgress(BuildContext context) => _mine(context, '/quran/progress',
    DeferredPage(id: 'quran_progress', load: progress.loadLibrary, builder: (_) => progress.QuranProgressPage.mine()));

Future<void> openQuranGames(BuildContext context) async {
  if (GuestGuard.ensure(context)) await AppNavigator.openModule('games_hub', kind: 'quran');
}

Future<void> openQuranToday(BuildContext context, {int? planId}) => _mine(context, '/quran/today', quranTodayPage(planId: planId));

Future<void> openQuranReview(BuildContext context) => _mine(context, '/quran/review', quranReviewPage());

/// No [scope]: the student chooses one first.
Future<void> openQuranTest(BuildContext context, [QuranTestScope? scope, bool? learnedOnly]) =>
    _mine(context, '/quran/test', quranTestPage(scope, learnedOnly));

Future<void> openQuranLearn(BuildContext context, {int? surah, int? page}) =>
    _mine(context, '/quran/learn', quranLearnPage(surah: surah, page: page));
