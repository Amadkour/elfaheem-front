// lib/features/games/templates/tf_swipe/tf_swipe.dart — True or False (learning hubs E3, HUBS_PLAN §4): a stack of cards,
// each one a claim. Swipe right for true, left for false; a miss turns the card over and says why.
//
// Quran and Hadith (the owner's lock: their text is never thrown): the template takes facts about the Quran, so it is not
// locked. Of the two respectful ways (refuse such a card, or let it leave calmly) it takes the second: a card of a sacred
// subject, or any card that quotes an ayah, is never tilted, thrown or turned over. It slides aside and fades.
//
// This file is the small, eager half; the game is the deferred library tf_swipe_view.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_loader.dart';

import 'tf_swipe_view.dart' deferred as view;

/// The registry key of True or False (`games.engine`).
const String kTfSwipeKey = 'tf_swipe';

class TfSwipeTemplate extends GameTemplate {
  const TfSwipeTemplate({this.silent = false});

  /// No sounds or vibration (tests, the editor's preview).
  final bool silent;

  @override
  String get key => kTfSwipeKey;
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose};
  @override
  Set<ItemType> get accepts => const {ItemType.trueFalse};
  @override
  bool get sacredAllowed => true;
  @override
  String get nameAr => 'صح أم خطأ';
  @override
  String get nameEn => 'True or false swipe';
  @override
  IconData get icon => Icons.swipe_rounded;

  @override
  Widget build(GameSession s) =>
      QuickLoader(session: s, name: key, load: view.loadLibrary, builder: (_) => view.TfSwipeView(session: s, silent: silent));
}
