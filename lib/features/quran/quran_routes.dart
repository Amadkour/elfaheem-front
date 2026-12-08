// lib/features/quran/quran_routes.dart — every destination of the Quran section, one function each. The home, the
// reader, the plans and the progress page open each other only through here.
//
//   openQuranIndex · openQuranReader · pickQuranPlace   the mushaf (reader/)
//   openQuranPlans                                      the memorising plans (memo/plan_list_page.dart)
//   openQuranProgress                                   "My memorization" (quran_progress.dart)
//   openQuranGames                                      the Quran hub of the Games tab
//   openQuranToday · openQuranReview · openQuranTest · openQuranLearn
//
// The last four are U3b's. It fills in the `quran…Page` functions below; while one answers null its `…Ready` getter is
// false, and every door and button that leads there is hidden.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show DeferredPage;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart' show kQuranLearnFeature;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';

import 'memo/plan_list_page.dart' deferred as plans;
import 'quran_progress.dart' deferred as progress;
import 'reader/quran_index_page.dart' deferred as index;
import 'reader/quran_place.dart';
import 'reader/quran_reader_page.dart' deferred as reader;

// ── filled in by U3b ─────────────────────────────────────────────────────────

/// Today's new ayat (of one plan, or of every active plan).
Widget? quranTodayPage({int? planId}) => null;

/// The ayat due for review today (`QuranTestScope.due()`).
Widget? quranReviewPage() => null;

/// A test over [scope].
Widget? quranTestPage(QuranTestScope scope) => null;

/// The Learn notes (of one surah or page, or the list).
Widget? quranLearnPage({int? surah, int? page}) => null;

// ── is it there? ─────────────────────────────────────────────────────────────

bool get quranTodayReady => !quranMemorizeOff() && quranTodayPage() != null;
bool get quranReviewReady => !quranMemorizeOff() && quranReviewPage() != null;
bool get quranLearnReady => !AppConfig.disableList.contains(kQuranLearnFeature) && quranLearnPage() != null;

// ── openers (each ends when the person comes back) ───────────────────────────

Future<T?> _push<T>(BuildContext context, String name, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute<T>(settings: RouteSettings(name: name), builder: (_) => page));

/// A page of the signed-in student: a guest gets the sign-in sheet, a page that is not built yet nothing.
Future<void> _mine(BuildContext context, String name, Widget? page) async {
  if (page == null || !GuestGuard.ensure(context)) return;
  await _push<void>(context, name, page);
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

Future<void> openQuranTest(BuildContext context, QuranTestScope scope) => _mine(context, '/quran/test', quranTestPage(scope));

Future<void> openQuranLearn(BuildContext context, {int? surah, int? page}) =>
    _mine(context, '/quran/learn', quranLearnPage(surah: surah, page: page));
