// lib/features/hubs/games_hub.dart — the game hubs (culture · nahw · quran): models and calls. Server: B1
// (features/games/api/games_hubs_router.py, mix.py, levels.py, upgrades.py, skill.py).
//
//   GET  /api/v1/games/hubs               GameHubs: the hubs that are on, the four levels, my skill, unseen counts
//   POST /api/v1/games/hubs/{hub}/mix     GameHubMix: a playlist, every round is a V4Draw (hand `raw` to
//                                         GameSession.fromDraw, play it with GamesV4Api.play on `draw.gameId`)
//   GET  /api/v1/me/games/upgrades        [GameUpgrade] (rocket_shooter `gun` 1..3)
//
// What a draw and a play gained is on V4Draw ([V4DrawHub]: hub, level, ladder, upgrades) and V4PlayResult (skill,
// upgradesUnlocked, upgrades). Kill switches: `games.hub_mix` (these routes), `games.adaptive` (ladder and skill).
// 403 `quran_hub_off`: the student's own Quran switch is off ([GameHub.mine]); offer it (QuranHubApi.saveHub).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart' show V4Draw;

import 'hubs_json.dart';

const String kGamesHubMixFeature = 'games.hub_mix';
const String kGamesAdaptiveFeature = 'games.adaptive';
bool gamesHubMixOff() => AppConfig.disableList.contains(kGamesHubMixFeature);
bool gamesAdaptiveOff() => AppConfig.disableList.contains(kGamesAdaptiveFeature);

/// A link asked for a hub of the Games tab (`culture` | `nahw` | `quran`): the games home opens it, then sets null.
final ValueNotifier<String?> requestedGameHub = ValueNotifier<String?>(null);

/// One of the four levels: `easy` | `medium` | `hard` | `expert`.
class GameHubLevel {
  const GameHubLevel({required this.key, required this.name, this.from = 1, this.to = 5});
  factory GameHubLevel.fromJson(Map<String, dynamic> m) {
    final d = hubInts(m['difficulty']);
    return GameHubLevel(key: hubStr(m['key']), name: HubText.fields(m, 'name'), from: d.isEmpty ? 1 : d.first, to: d.isEmpty ? 5 : d.last);
  }

  final String key;
  final HubText name;

  /// The item difficulties (1..5) it holds.
  final int from, to;
}

/// My skill in a hub: `rating` 1.0–5.0, `level` the one it suggests.
class GameHubSkill {
  const GameHubSkill({required this.hub, this.rating = 3, this.level = 'medium', this.streak = 0, this.rounds = 0, this.was, this.levelWas});

  static GameHubSkill? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return GameHubSkill(
      hub: hubStr(m['hub']),
      rating: hubDbl(m['rating'], 3),
      level: hubStrN(m['level']) ?? 'medium',
      streak: hubInt(m['streak']),
      rounds: hubInt(m['rounds']),
      was: hubDblN(m['was']),
      levelWas: hubStrN(m['level_was']),
    );
  }

  final String hub, level;
  final double rating;

  /// Good rounds in a row (negative: bad ones).
  final int streak, rounds;

  /// Only on a play's answer: before the round.
  final double? was;
  final String? levelWas;

  bool get levelUp => was != null && rating > was! && levelWas != null && levelWas != level;
}

class GameHub {
  const GameHub({required this.key, required this.name, this.subjectIds = const [], this.templates = const [], this.skill, this.counts = const {}, this.mine});
  factory GameHub.fromJson(Map<String, dynamic> m) => GameHub(
        key: hubStr(m['key']),
        name: HubText.fields(m, 'name'),
        subjectIds: hubInts(m['subject_ids']),
        templates: hubStrs(m['templates']),
        skill: GameHubSkill.from(m['skill']),
        counts: {for (final l in hubMaps(m['levels'])) hubStr(l['key']): (total: hubInt(l['total']), unseen: hubInt(l['unseen']))},
        mine: m['mine'] is bool ? m['mine'] as bool : null,
      );

  /// `culture` | `nahw` | `quran`.
  final String key;
  final HubText name;
  final List<int> subjectIds;
  final List<String> templates;
  final GameHubSkill? skill;

  /// level key → questions there are, and those I have not met.
  final Map<String, ({int total, int unseen})> counts;

  /// The Quran hub only: the student's own switch (null = never set; every other hub is null too).
  final bool? mine;

  /// The Quran mix refuses until the student switches the hub on.
  bool get needsSwitch => key == 'quran' && mine != true;
}

/// `GET /games/hubs`.
class GameHubs {
  const GameHubs({
    this.hubs = const [],
    this.levels = const [],
    this.adaptive = false,
    this.upAfter = 3,
    this.downAfter = 2,
    this.roundsMin = 1,
    this.roundsMax = 8,
    this.roundsDefault = 5,
    this.stageBand,
    this.country,
  });

  factory GameHubs.fromJson(Object? v) {
    final m = hubMap(v), lad = hubMap(m['ladder']), r = hubMap(m['rounds']);
    return GameHubs(
      hubs: [for (final h in hubMaps(m['hubs'])) GameHub.fromJson(h)],
      levels: [for (final l in hubMaps(m['levels'])) GameHubLevel.fromJson(l)],
      adaptive: m['adaptive'] == true,
      upAfter: hubInt(lad['up_after'], 3),
      downAfter: hubInt(lad['down_after'], 2),
      roundsMin: hubInt(r['min'], 1),
      roundsMax: hubInt(r['max'], 8),
      roundsDefault: hubInt(r['default'], 5),
      stageBand: hubStrN(m['stage_band']),
      country: hubStrN(m['country']),
    );
  }

  final List<GameHub> hubs;
  final List<GameHubLevel> levels;
  final bool adaptive;
  final int upAfter, downAfter, roundsMin, roundsMax, roundsDefault;
  final String? stageBand, country;

  GameHub? hub(String key) => hubs.where((h) => h.key == key).firstOrNull;
  GameHubLevel? level(String key) => levels.where((l) => l.key == key).firstOrNull;
}

/// One step of a round's ladder: the positions (in the draw's `items`) of one level.
class GameLadderStep {
  const GameLadderStep({required this.level, required this.positions});
  final String level;
  final List<int> positions;
}

/// The ladder of a round: start on [centre], one step harder after [upAfter] right in a row, one easier after
/// [downAfter] wrong, [count] questions in all. The play sends `picked` = the positions served, in order, and the
/// trace's `i` counts in that order.
class GameLadder {
  const GameLadder({required this.centre, required this.count, this.upAfter = 3, this.downAfter = 2, required this.steps});

  static GameLadder? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    final steps = [for (final s in hubMaps(m['steps'])) GameLadderStep(level: hubStr(s['level']), positions: hubInts(s['positions']))];
    if (steps.isEmpty) return null;
    return GameLadder(centre: hubStr(m['centre']), count: hubInt(m['count']), upAfter: hubInt(m['up_after'], 3), downAfter: hubInt(m['down_after'], 2), steps: steps);
  }

  final String centre;
  final int count, upAfter, downAfter;

  /// Easiest first.
  final List<GameLadderStep> steps;
}

Map<String, int> gameUpgradeLevels(Object? v) => {for (final e in hubMap(v).entries) if (e.value is num) e.key: (e.value as num).toInt()};

/// What the hubs added to a draw.
extension V4DrawHub on V4Draw {
  /// The level the round is played on (a mix round's carrier too).
  int get gameId => hubInt(raw['game_id']);
  String? get hub => hubStrN(raw['hub']);
  String? get level => hubStrN(raw['level']);

  /// Null = play every item in order.
  GameLadder? get ladder => GameLadder.from(raw['ladder']);

  /// Upgrade key → my level (`{gun: 2}`): what the round starts with.
  Map<String, int> get upgrades => gameUpgradeLevels(raw['upgrades']);

  /// The round's number in its mix (1…), 0 outside one.
  int get mixRound => hubInt(raw['round']);
}

/// `POST /games/hubs/{hub}/mix`.
class GameHubMix {
  const GameHubMix({required this.mixId, required this.hub, required this.level, required this.rounds, this.skill});
  factory GameHubMix.fromJson(Object? v) {
    final m = hubMap(v);
    return GameHubMix(
      mixId: hubStr(m['mix_id']),
      hub: hubStr(m['hub']),
      level: hubStr(m['level']),
      rounds: [for (final r in hubMaps(m['rounds'])) V4Draw(r)],
      skill: GameHubSkill.from(m['skill']),
    );
  }

  final String mixId, hub, level;
  final List<V4Draw> rounds;
  final GameHubSkill? skill;
}

/// An upgrade the learner keeps.
class GameUpgrade {
  const GameUpgrade({required this.template, required this.key, this.level = 1, this.max = 1, this.nextRun});
  factory GameUpgrade.fromJson(Map<String, dynamic> m) => GameUpgrade(
        template: hubStr(m['template']), key: hubStr(m['key']), level: hubInt(m['level'], 1), max: hubInt(m['max'], 1), nextRun: hubIntN(m['next_run']));

  static List<GameUpgrade> listFrom(Object? v) => [for (final m in hubMaps(v)) GameUpgrade.fromJson(m)];

  final String template, key;
  final int level, max;

  /// Right answers in a row for the next level (null = the top).
  final int? nextRun;
}

class GamesHubApi {
  GamesHubApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  Future<GameHubs> hubs() async => GameHubs.fromJson(await _api.get('/api/v1/games/hubs'));

  /// [level] null = the level my skill suggests; [rounds] 1–8 (null = 5); [ladder] false = one level only.
  Future<GameHubMix> mix(String hub, {String? level, int? rounds, bool ladder = true}) async => GameHubMix.fromJson(
      await _api.post('/api/v1/games/hubs/$hub/mix', body: {'level': ?level, 'rounds': ?rounds, if (!ladder) 'ladder': false}));

  Future<List<GameUpgrade>> upgrades() async => GameUpgrade.listFrom(hubMap(await _api.get('/api/v1/me/games/upgrades'))['items']);
}
