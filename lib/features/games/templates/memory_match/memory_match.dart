// lib/features/games/templates/memory_match/memory_match.dart — Memory Match (learning hubs E3, HUBS_PLAN §4): the pairs of
// a `pair` item as face-down cards of two backs. Turn one of each; two that belong together stay up.
//
// Facts about the Quran are welcome: on a sacred board the cards fade in and turn slowly, and a found pair gets a soft ring
// and a line of light, no hop and no sparks (memory_match_game.dart `quiet`).
//
// This file is the small, eager half; the game is the deferred library memory_match_view.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_loader.dart';

import 'memory_match_view.dart' deferred as view;

/// The registry key of Memory Match (`games.engine`).
const String kMemoryMatchKey = 'memory_match';

class MemoryMatchTemplate extends GameTemplate {
  const MemoryMatchTemplate({this.silent = false});

  /// No sounds or vibration (tests, the editor's preview).
  final bool silent;

  @override
  String get key => kMemoryMatchKey;
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.pair};
  @override
  Set<ItemType> get accepts => const {ItemType.pair};
  @override
  bool get sacredAllowed => true;
  @override
  String get nameAr => 'بطاقات الذاكرة';
  @override
  String get nameEn => 'Memory match';
  @override
  IconData get icon => Icons.grid_view_rounded;

  @override
  Widget build(GameSession s) =>
      QuickLoader(session: s, name: key, load: view.loadLibrary, builder: (_) => view.MemoryMatchView(session: s, silent: silent));
}
