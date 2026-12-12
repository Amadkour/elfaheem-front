// lib/features/games/core/game_session.dart — one round of a Games v4 template (Games v4 T12, CONTRACT §2, §4, §5).
//
//   GameSettings   the merged template settings of a draw, with the sacred override and the growing_tree rule
//   GameSession    owns the items, settings, trace, score, lives, timer, calm mode, pause and finish(); a template only
//                  draws the game and reports `s.answer(i, a)`. A ChangeNotifier: templates listen to it.
//
// v5 G1: a pause has a REASON ([GamePauseReason]) and the round runs only when no reason is left, so the person's own
// pause survives the app coming back from the background. While paused, the countdown's timer is cancelled (the part
// of a second already spent is kept) and `elapsedMs` stands still. The session watches the app lifecycle by itself
// once it starts: the app in the background, a hidden browser tab or a window that lost focus pauses the round with
// [GamePauseReason.background] and coming back lifts it. `onRestart` is what the pause sheet's Restart calls.
//
// Hubs U2: which question comes next is the session's GameDeck (core/game_deck.dart: the ladder, the hidden questions).
// A template asks for it and never counts by itself:
//   final i = s.next(_item, where: plays);   // the next question, on screen from now on; -1 = finish('done')
//   s.onLeave = _goOn;                       // the learner hid the question on screen: go on without an answer
// A game that plans its waves ahead reports `s.show(item)` and calls [replan] before each new wave.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:flutter_education_app/features/hubs/games_hub.dart' show GameLadder, gameUpgradeLevels;

import 'game_deck.dart';
import 'game_grade.dart';
import 'duel.dart';
import 'game_items.dart';

/// `boss_every` when the level sets none (the server's code default too).
const int kGameBossEveryDefault = 5;

/// The settings object of a draw (CONTRACT §2 "Settings"), after the sacred override.
class GameSettings {
  const GameSettings({
    this.timerS = 0,
    this.lives = 0,
    this.speed = 3,
    this.penalty = 'soft',
    this.theme = 'auto',
    this.music = true,
    this.hints = true,
    this.tilt = false,
    this.count = 8,
    this.calm = false,
    this.timeBonus = true,
    this.bossEvery = kGameBossEveryDefault,
  });

  /// 0 = no timer.
  final int timerS;

  /// 0 = unlimited.
  final int lives;
  final int speed, count;

  /// `none` / `soft` / `lives`.
  final String penalty;

  /// `auto` / `kids` / `teen` / `adult`.
  final String theme;
  final bool music, hints, tilt;

  /// A calm round: no flashing, no red, no time pressure shown (sacred text).
  final bool calm;

  /// False for a sacred round: the timer pays no time bonus.
  final bool timeBonus;

  /// The arcade templates (rocket_shooter, soldier): a boss after every n questions, 0 = no boss (`boss_every`, 0..20).
  final int bossEvery;

  static int _i(Object? v, int d, int lo, int hi) => v is num ? v.toInt().clamp(lo, hi) : d;
  static bool _b(Object? v, bool d) => v is bool ? v : d;

  /// Reads the draw's `settings` and applies the rules again on the device: a sacred draw turns `penalty: lives` into
  /// `soft`, adds `calm` and pays no time bonus; `growing_tree` is always untimed, lifeless and penalty-free.
  factory GameSettings.fromJson(Object? j, {required bool sacred, String template = ''}) {
    final m = j is Map ? j : const {};
    var penalty = m['penalty'] is String ? m['penalty'] as String : 'soft';
    if (!const ['none', 'soft', 'lives'].contains(penalty)) penalty = 'soft';
    var timerS = _i(m['timer_s'], 0, 0, 900);
    var lives = _i(m['lives'], 0, 0, 9);
    var calm = _b(m['calm'], false);
    if (sacred) {
      if (penalty == 'lives') penalty = 'soft';
      calm = true;
    }
    if (template == 'growing_tree') {
      timerS = 0;
      lives = 0;
      penalty = 'none';
    }
    final theme = m['theme'] is String ? m['theme'] as String : 'auto';
    return GameSettings(
      timerS: timerS,
      lives: lives,
      speed: _i(m['speed'], 3, 1, 5),
      penalty: penalty,
      theme: const ['auto', 'kids', 'teen', 'adult'].contains(theme) ? theme : 'auto',
      music: _b(m['music'], true),
      hints: _b(m['hints'], true),
      tilt: _b(m['tilt'], false),
      count: _i(m['count'], 8, 1, 30),
      calm: calm,
      timeBonus: !sacred,
      bossEvery: _i(m['boss_every'], kGameBossEveryDefault, 0, 20),
    );
  }
}

/// Why a round stands still. The round runs again when every reason is lifted.
///   user        the pause sheet is open (the pause button, Esc / P, or the back guard's question)
///   background  the app is not in front (set and lifted by the session itself)
///   guard       the template crashed and the guard's "try again" view is shown
///   loading     the template's deferred part is still downloading (core/deferred_hold.dart)
enum GamePauseReason { user, background, guard, loading }

/// One round in progress. Create it from a draw ([GameSession.fromDraw]) or from parts (tests, preview).
class GameSession extends ChangeNotifier with WidgetsBindingObserver {
  GameSession({
    required List<GameItem> items,
    GameLadder? ladder,
    GameDeck? deck,
    this.upgrades = const {},
    this.settings = const GameSettings(),
    this.templateKey = '',
    this.sacred = false,
    this.difficulty = 'medium',
    this.drawId,
    this.roundId,
    this.seed = 0,
    this.reciter,
    this.onFinished,
    int Function()? nowMs,
  })  : _now = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch),
        deck = deck ?? GameDeck(items, ladder: ladder),
        _lives = settings.lives,
        _remainingS = settings.timerS;

  /// Builds the session from a `POST /games/{id}/draw` answer (or one `GET /pool` round). Null when the draw has no
  /// items or has an item this app cannot read (a newer server): the caller shows "needs a newer version".
  static GameSession? fromDraw(Map draw, {GameFinishedCallback? onFinished, int Function()? nowMs}) {
    final raw = draw['items'];
    if (raw is! List || raw.isEmpty) return null;
    final items = parseGameItems(raw);
    if (items.length != raw.length) return null;
    // sacred when the draw says so OR any item is Quran / Hadith: every consumer (calm look, no buzzer, no red, no
    // time bonus) reads this one flag
    final sacred =
        draw['sacred'] == true || items.any((i) => i.sacred || i.sourceKind == 'quran' || i.sourceKind == 'hadith');
    final template = (draw['template'] ?? '') as String;
    return GameSession(
      items: items,
      ladder: GameLadder.from(draw['ladder']),
      upgrades: gameUpgradeLevels(draw['upgrades']),
      settings: GameSettings.fromJson(draw['settings'], sacred: sacred, template: template),
      templateKey: template,
      sacred: sacred,
      difficulty: (draw['difficulty'] as String?) ?? 'medium',
      drawId: draw['draw_id'] as String?,
      roundId: draw['round_id'] as String?,
      seed: (draw['seed'] as num?)?.toInt() ?? 0,
      reciter: draw['reciter'] is Map ? Map<String, dynamic>.from(draw['reciter'] as Map) : null,
      onFinished: onFinished,
      nowMs: nowMs,
    );
  }

  /// Which questions, in which order.
  final GameDeck deck;

  /// The round's questions as the template counts them (`answer(i, …)`). With a ladder, one not shown yet may change.
  List<GameItem> get items => deck.items;

  /// What the learner keeps (`{gun: 2}`): the round starts with it.
  final Map<String, int> upgrades;

  final GameSettings settings;
  final String templateKey;
  final bool sacred;
  final String difficulty;
  final String? drawId, roundId;
  final int seed;

  /// Ghost Duel only: the recorded opponent the play page fetched (null = the training partner). Set before the template builds.
  DuelGhost? ghost;

  /// The draw's effective reciter (`{key, name_ar, name_en}`) or null.
  final Map<String, dynamic>? reciter;

  /// Called once, when the round ends (also when the timer or the lives end it, or the player quits).
  GameFinishedCallback? onFinished;

  /// Starts the level again from a fresh draw (the play page sets it). Null = the pause sheet offers no Restart.
  /// The owner disposes this session: nothing may be called on it afterwards.
  VoidCallback? onRestart;

  /// The learner confirmed that they leave the round with Back: the owner goes on in its own way (a mix: to its next round).
  /// Null = the page closes.
  VoidCallback? onExit;

  /// Leaves the question on screen for the next one, without an answer, a lost heart or a sound: the learner hid it. The
  /// template sets it; null = the round offers no "hide this question".
  VoidCallback? onLeave;

  /// True: the template keeps the hearts itself (rocket_shooter, soldier). [answer] then takes no life; the template
  /// mirrors each heart it loses with [loseLife] and ends the round with `finish('lives')` after its own last-heart
  /// animation. Pair it with `GameSessionShell(showLives: false)` so only the template's heart row is drawn.
  bool ownLives = false;

  final int Function() _now;
  late final GradeState _state = GradeState(items);
  final List<Map<String, dynamic>> _trace = [];
  Timer? _timer;
  int _lives;
  int _remainingS;
  int _startedAt = -1;
  int _pausedTotal = 0;
  int _pausedAt = -1;
  final Set<GamePauseReason> _pauses = {};

  /// Milliseconds of the current countdown second already spent when the round was paused.
  int _tickCarry = 0;
  int _tickAt = 0;
  bool _watching = false;
  bool _disposed = false;
  int _lastMs = 0;
  bool _finished = false;
  String _ended = 'done';
  GradeResult? _result;

  /// The trace so far, in the shape the server takes (CONTRACT §5); the end entry is last once finished.
  List<Map<String, dynamic>> get trace => List.unmodifiable(_trace);
  int get score => _state.score;

  /// The total to show: over the questions the server grades, without the ones the learner hid.
  int get maxScore => deck.max;
  int get lives => _lives;
  bool get hasLives => settings.lives > 0 && settings.penalty == 'lives';

  /// Seconds left; only meaningful when [hasTimer].
  int get remainingS => _remainingS;
  bool get hasTimer => settings.timerS > 0;
  bool get calm => settings.calm;
  bool get paused => _pausedAt >= 0;

  /// True once the clock started.
  bool get started => _startedAt >= 0;

  /// True while [by] holds the round.
  bool pausedBy(GamePauseReason by) => _pauses.contains(by);

  /// True while the round is being played: started, not paused, not over. A game loop moves only then.
  bool get running => _startedAt >= 0 && !_finished && !paused;
  bool get finished => _finished;

  /// The graded result, set by [finish]; null before, and null when the round had no counted answer.
  GradeResult? get result => _result;

  /// How the round ended: `done` / `timer` / `lives` / `quit`, null while it runs.
  String? get endedBy => _finished ? _ended : null;

  /// Milliseconds since the round first showed, pauses excluded, never decreasing.
  int get elapsedMs {
    if (_startedAt < 0) return 0;
    final at = _pausedAt >= 0 ? _pausedAt : _now();
    final v = at - _startedAt - _pausedTotal;
    if (v > _lastMs) _lastMs = v;
    return _lastMs;
  }

  /// Starts the clock (and the countdown). Safe to call again.
  void start() {
    if (_startedAt >= 0 || _finished) return;
    _startedAt = _now();
    // a reason given before the start (a part still loading, a crash shown) holds the round from its first moment
    if (_pauses.isNotEmpty) _pausedAt = _startedAt;
    _watch();
    _armTimer();
    notifyListeners();
  }

  /// The countdown: one [tick] a second, the first one after what is left of the second a pause interrupted.
  void _armTimer() {
    _timer?.cancel();
    _timer = null;
    if (!hasTimer || _finished || paused) return;
    _tickAt = _now() - _tickCarry;
    void every() {
      _tickAt = _now();
      tick();
    }

    final first = (1000 - _tickCarry).clamp(1, 1000);
    _tickCarry = 0;
    _timer = Timer(Duration(milliseconds: first), () {
      if (_finished || paused || _disposed) return;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => every());
      every();
    });
  }

  void _watch() {
    if (_watching) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _watching = true;
      final now = WidgetsBinding.instance.lifecycleState;
      if (now != null && now != AppLifecycleState.resumed) pause(GamePauseReason.background);
    } catch (_) {
      // no binding (a plain unit test): nothing to watch
    }
  }

  void _unwatch() {
    if (!_watching) return;
    _watching = false;
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
  }

  /// The app left the front (background, a hidden tab, a window without focus) or came back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      resume(GamePauseReason.background);
    } else {
      pause(GamePauseReason.background);
    }
  }

  /// One second of the countdown; ends the round with `timer` at zero. The internal timer calls it; tests may too.
  void tick() {
    if (!hasTimer || _finished || paused) return;
    if (_remainingS > 0) _remainingS--;
    if (_remainingS <= 0) {
      finish('timer');
    } else {
      notifyListeners();
    }
  }

  /// Holds the round for [by]: the countdown and [elapsedMs] stop, [answer] records nothing. Safe to call again.
  /// Before [start] the reason is kept and the round starts held.
  void pause([GamePauseReason by = GamePauseReason.user]) {
    if (_disposed || _finished) return;
    _pauses.add(by);
    if (_pausedAt >= 0 || _startedAt < 0) return;
    _pausedAt = _now();
    if (_timer != null) {
      _tickCarry = (_pausedAt - _tickAt).clamp(0, 999);
      _timer!.cancel();
      _timer = null;
    }
    notifyListeners();
  }

  /// Holds the round while [body] runs (a sheet over the game: the reciter list), unless the person's own pause holds
  /// it already; lifted when [body] ends, also when it throws.
  Future<T> heldDuring<T>(Future<T> Function() body) async {
    final mine = !pausedBy(GamePauseReason.user);
    if (mine) pause(GamePauseReason.user);
    try {
      return await body();
    } finally {
      if (mine) resume(GamePauseReason.user);
    }
  }

  /// Lifts [by]; the round runs again when no other reason holds it.
  void resume([GamePauseReason by = GamePauseReason.user]) {
    if (_disposed || !_pauses.remove(by) || _pauses.isNotEmpty || !paused) return;
    _pausedTotal += _now() - _pausedAt;
    _pausedAt = -1;
    if (!_finished) _armTimer();
    notifyListeners();
  }

  /// A template reports an answer: item [i], answer [a] in the shape of CONTRACT §5, [hint] when a hint was used for
  /// the unit first. Returns what the entry did, or null when the round is over, paused or the answer is malformed
  /// (nothing is recorded then). A wrong first try costs a life when `penalty` is `lives`; the last life ends the
  /// round (`lives`).
  EntryResult? answer(int i, Object? a, {bool hint = false}) {
    if (_finished || paused) return null;
    if (_startedAt < 0) start();
    final e = <String, dynamic>{'i': i, 'a': a, 'ms': elapsedMs, if (hint) 'h': true};
    final EntryResult r;
    try {
      r = _state.add(e, last: false);
    } on BadTrace {
      return null;
    }
    _trace.add(e);
    // a program's later runs can still raise its points
    if (r.counted || items[i].type == ItemType.program) deck.answer(i, _state.perItem[i]);
    if (!ownLives && r.counted && r.points == 0 && hasLives && _lives > 0) {
      _lives--;
      if (_lives == 0) {
        finish('lives');
        return r;
      }
    }
    notifyListeners();
    return r;
  }

  /// The question after [after] that [where] takes: it is on screen from now on. -1 = there is none.
  int next(int after, {bool Function(GameItem item)? where}) => deck.next(after, where: where);

  /// Question [i] is on screen (a game that plans its waves ahead); [again] = a repeat that reports nothing.
  void show(int i, {bool again = false}) => deck.show(i, again: again);

  int _planned = 0;

  /// Before wave [next] of a game that planned its [waves]: when the questions still to come changed (the ladder moved,
  /// one was hidden), the waves from [next] on are planned again. [itemOf] = a wave's question; [plan] gets the questions
  /// not shown yet and how many waves are already out. A question of several waves is never cut, unless it was hidden.
  void replan<W>(List<W> waves, int next, int Function(W wave) itemOf, List<W> Function(List<GameItem> left, int from) plan) {
    if (next > 0 && next < waves.length) {
      final i = itemOf(waves[next]);
      if (i == itemOf(waves[next - 1]) && (!deck.isHidden(i) || deck.answered(i))) return;
    }
    deck.close();
    if (deck.version == _planned) return;
    _planned = deck.version;
    waves
      ..removeRange(math.min(next, waves.length), waves.length)
      ..addAll(plan(deck.upcoming, next));
  }

  /// Takes the questions [ids] out of the round (the learner hid them). The one on screen is left for the next one; one
  /// that already has an answer stays and counts. True = it was left.
  bool hide(Iterable<int> ids) {
    if (_disposed || _finished) return false;
    final leave = deck.hide(ids);
    if (leave) onLeave?.call();
    if (!_finished && !_disposed) notifyListeners();
    return leave;
  }

  /// One heart less, from a template that keeps its own ([ownLives]): a hit taken, a target that got away. Only on a
  /// lives level ([hasLives]). At zero it ends the round with `lives` when [end] is true; otherwise the template ends
  /// it after its own animation. Returns the lives left.
  int loseLife({bool end = false}) {
    if (_finished || _disposed || !hasLives || _lives <= 0) return _lives;
    _lives--;
    if (_lives == 0 && end) {
      finish('lives');
      return 0;
    }
    notifyListeners();
    return _lives;
  }

  /// Ends the round (idempotent): adds the end entry, grades the trace and calls [onFinished]. [by] is `done`,
  /// `timer`, `lives` or `quit`. Returns the result, null when nothing counted.
  GradeResult? finish([String by = 'done']) {
    if (_finished) return _result;
    _finished = true;
    _timer?.cancel();
    _timer = null;
    _unwatch();
    _ended = by;
    if (by != 'done') _trace.add({'i': -1, 'a': by, 'ms': elapsedMs});
    try {
      _result = gradeTrace(items, _trace, max: deck.max);
    } on BadTrace {
      _result = null;
    }
    notifyListeners();
    onFinished?.call(this);
    return _result;
  }

  /// Stars, rank points and the ghost of the finished round; null before [finish] or when nothing counted.
  int? get rankPointsNow => _result == null
      ? null
      : rankPoints(
          items: items,
          score: _result!.score,
          max: _result!.maxScore,
          durationMs: _result!.durationMs,
          difficulty: difficulty,
          sacred: sacred,
          template: templateKey,
        );

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _unwatch();
    super.dispose();
  }
}

typedef GameFinishedCallback = void Function(GameSession session);
