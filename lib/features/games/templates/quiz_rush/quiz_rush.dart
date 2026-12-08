// lib/features/games/templates/quiz_rush/quiz_rush.dart — Quiz Rush (learning hubs E3, HUBS_PLAN §4): questions against a
// tank of seconds. A right answer fills it, and gives a little less at each level; the last seconds beat.
//
// Facts about the Quran are welcome: a sacred round has no clock, no speed lines and no red, and its questions change by
// a fade (quiz_rush_game.dart, quick_rules.dart `quickSacred`).
//
// This file is the small, eager half; the game is the deferred library quiz_rush_view.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_loader.dart';

import 'quiz_rush_view.dart' deferred as view;

/// The registry key of Quiz Rush (`games.engine`).
const String kQuizRushKey = 'quiz_rush';

class QuizRushTemplate extends GameTemplate {
  const QuizRushTemplate({this.silent = false});

  /// No sounds or vibration (tests, the editor's preview).
  final bool silent;

  @override
  String get key => kQuizRushKey;
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose};
  @override
  Set<ItemType> get accepts => const {ItemType.mcq, ItemType.trueFalse};
  @override
  bool get sacredAllowed => true;
  @override
  String get nameAr => 'سباق الأسئلة';
  @override
  String get nameEn => 'Quiz rush';
  @override
  IconData get icon => Icons.timer_rounded;

  @override
  Widget build(GameSession s) =>
      QuickLoader(session: s, name: key, load: view.loadLibrary, builder: (_) => view.QuizRushView(session: s, silent: silent));
}
