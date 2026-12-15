// lib/features/games/templates/car_race/car_race.dart — Car Race (Games v4 T38, CONTRACT §2 `car_race`).
//
//   choose    mcq / true_false: the road forks, every road has the answer on a sign above it, drive through one
//   sequence  `next_word` (the Quran mode): the ayah is recited, the words so far stand on top of the screen and the
//             road forks; every road has a word on its sign, the right one continues the ayah. The next fork is the next
//             word, until the ayah is whole.
//             `next_ayah` (v5, stage 4 of a Quran path): the same with whole ayat. The ayah before the blank stands on
//             top; the answers are too long for a road sign, so they are written in a list under it (CarRaceAnswers),
//             each with its lane's number and colour, and the signs carry the numbers.
//   quote     an mcq with `body.quote.text` (`identify_surah`): the quoted ayah is shown on top, read-only, in the
//             Quran role; the roads are the surah names. The quote's reference is never shown (it is the answer).
//
// Controls (v5 G2, the shared GameInput): arrows / A D steer, a drag steers continuously, a tap picks the lane under
// the finger, Enter / Space drive through a waiting gate, tilt (setting `tilt`). The road and the round's clock stop
// together behind the pause sheet; the learner's bought vehicle and trail are drawn (not in a calm round).
//
// A calm round (sacred text, `session.calm`): the dawn palette, no speed lines, no shake, no red, NO speed bonus (the
// gate waits for a tap on the lane); a wrong road dims its sign, the ayah plays AGAIN and the same fork waits for another try
// (every try is a trace entry; only the first scores, CONTRACT §5). Otherwise a wrong road is a bump and the right sign
// lights up before the next fork.
//
//   CarGate / buildCarGates   pure: the forks of one item (labels per lane, the answer of every lane, which lane is right)
//   CarRaceHeader             plain values: the prompt, the quote, the words so far, the replay and reciter buttons
//   CarRaceAnswers            plain values: the long answers of a fork, one row per lane
//   CarRaceTemplate           the template; `registerCarRaceTemplate()` adds it to `kGameTemplates`
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appText;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/bases/lane_runner.dart';
import 'package:flutter_education_app/features/games/bases/runner_art.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate, quranTextStyle;
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  The forks of an item (pure)
// ─────────────────────────────────────────────────────────────────────────────

/// One fork: [labels] left to right, [values] the thing each lane reports (an option index, 1 / 0, or a token index).
class CarGate {
  const CarGate({required this.labels, required this.values, required this.correct, this.slot = -1, this.phrase = '', this.ayat = false});
  final List<String> labels;

  /// The lanes are whole ayat (`next_ayah`).
  final bool ayat;

  /// True when an answer is too long for a road sign: the answers are listed above the road and the signs carry the
  /// lane numbers.
  bool get wide => ayat || labels.any(carLabelLong);
  final List<int> values;

  /// The lanes that score (one, unless equal words are interchangeable).
  final Set<int> correct;

  /// The `sequence` slot this fork fills, -1 for a plain question.
  final int slot;

  /// The words already on the road (a `next_word` item).
  final String phrase;

  int get lanes => labels.length;
  int get correctLane => correct.first;
  bool isCorrect(int lane) => correct.contains(lane);

  /// The trace's `a` for a drive through [lane] (CONTRACT §5).
  Object answer(int lane) => slot >= 0 ? [slot, values[lane]] : values[lane];
}

/// True when [label] does not fit a road sign legibly: more than three words or more than 18 letters (marks apart).
bool carLabelLong(String label) {
  final words = label.trim().split(RegExp(r'\s+'));
  if (words.length > 3) return true;
  var letters = 0;
  for (final r in label.runes) {
    // Arabic marks (harakat, Quranic signs) take no room of their own
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || (r >= 0x06D6 && r <= 0x06ED) || r == 0x0640) continue;
    letters++;
  }
  return letters > 18;
}

/// The quoted ayah of an `identify_surah` question (`body.quote.text`), or ''.
String carQuoteOf(GameItem? item) {
  final q = item?.body['quote'];
  if (item == null || item.type != ItemType.mcq || q is! Map) return '';
  final text = q['text'];
  return text is String ? text.trim() : '';
}

/// True when Car Race can play [item] (`sequence` only in the `next_word` and `next_ayah` modes).
bool carRaceSupports(GameItem item) {
  switch (item.type) {
    case ItemType.mcq:
    case ItemType.trueFalse:
      return true;
    case ItemType.sequence:
      return item.body['mode'] == 'next_word' || item.body['mode'] == 'next_ayah';
    default:
      return false;
  }
}

List<String> _strings(Object? v) => [for (final e in (v as List? ?? const [])) '$e'];

/// The forks of [item]: one for a question, one per `blanks` slot for a `next_word` sequence. [seed] orders the lanes of
/// a sequence (a question keeps the draw's own `show` order). At most 4 lanes, at least 2.
List<CarGate> buildCarGates(GameItem item, {int seed = 0, int maxLanes = 3}) {
  final b = item.body;
  switch (item.type) {
    case ItemType.trueFalse:
      final ans = b['answer'] == true || b['answer'] == 1;
      return [
        CarGate(labels: [t('صح', 'True'), t('خطأ', 'False')], values: const [1, 0], correct: {ans ? 0 : 1}),
      ];
    case ItemType.mcq:
      final opts = [for (final o in (b['options'] as List? ?? const [])) '${(o as Map)['text']}'];
      final answer = (b['answer'] as num).toInt();
      final order = item.show.where((i) => i >= 0 && i < opts.length).toList();
      final keep = <int>{answer};
      for (final i in order) {
        if (keep.length >= math.min(4, opts.length)) break;
        keep.add(i);
      }
      final lane = [for (final i in order) if (keep.contains(i)) i];
      return [CarGate(labels: [for (final i in lane) opts[i]], values: lane, correct: {lane.indexOf(answer)})];
    case ItemType.sequence:
      final tokens = _strings(b['tokens']);
      final ayat = b['mode'] == 'next_ayah' || b['unit'] == 'ayah';
      final extra = _strings(b['extra']);
      final eq = item.intList('eq');
      final n = tokens.length;
      final blanks = item.intList('blanks');
      final out = <CarGate>[];
      for (final slot in blanks) {
        if (slot < 0 || slot >= n) continue;
        final rng = math.Random(seed * 7919 + item.n * 131 + slot * 17 + 1);
        final others = <int>[
          for (var k = 0; k < extra.length; k++) if (extra[k] != tokens[slot]) n + k,
          ...([for (var j = 0; j < n; j++) if (j != slot && tokens[j] != tokens[slot] && (j >= eq.length || slot >= eq.length || eq[j] != eq[slot])) j]..shuffle(rng)),
        ];
        // a duplicate word is never offered twice
        final seen = <String>{tokens[slot]};
        final picked = <int>[slot];
        for (final o in others) {
          final w = o < n ? tokens[o] : extra[o - n];
          if (seen.add(w)) picked.add(o);
          if (picked.length >= maxLanes) break;
        }
        if (picked.length < 2) continue;
        picked.shuffle(rng);
        String word(int i) => i < n ? tokens[i] : extra[i - n];
        out.add(CarGate(
          labels: [for (final i in picked) word(i)],
          values: picked,
          correct: {picked.indexOf(slot)},
          slot: slot,
          // whole ayat: only the one before the blank (the question is "what comes after it")
          phrase: ayat ? (slot > 0 ? tokens[slot - 1] : '') : tokens.sublist(0, slot).join(' '),
          ayat: ayat,
        ));
      }
      return out;
    default:
      return const [];
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The header (plain values)
// ─────────────────────────────────────────────────────────────────────────────

class CarRaceHeader extends StatelessWidget {
  const CarRaceHeader({
    super.key,
    required this.prompt,
    required this.palette,
    this.phrase = '',
    this.quote = '',
    this.showBlank = false,
    this.calm = false,
    this.quran = false,
    this.onReplay,
    this.onReciter,
  });

  /// A quoted ayah the question is about (`identify_surah`): read-only, always in the Quran role.
  final String quote;

  /// The phrase is Quran or Hadith text: drawn in the Quran role.
  final bool quran;

  final String prompt, phrase;

  /// A `next_word` item: the words so far end with a blank to fill.
  final bool showBlank;
  final bool calm;
  final GamePalette palette;
  final VoidCallback? onReplay, onReciter;

  @override
  Widget build(BuildContext context) {
    final rtl = textIsRtl(phrase.isEmpty ? prompt : phrase);
    final ink = palette.ink;
    final bare = phrase.isEmpty && !showBlank && quote.isEmpty;
    // a long ayah is set smaller, never cut in the middle of a line
    double sized(String s, double size) => s.length > 150 ? size * 0.68 : (s.length > 80 ? size * 0.8 : size);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.paper.withValues(alpha: calm ? 0.9 : 0.94),
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: Color.lerp(palette.paper, palette.accent, 0.45)!, width: calm ? 1 : 2),
            boxShadow: [BoxShadow(color: palette.ink.withValues(alpha: 0.14), blurRadius: 14, offset: const Offset(0, 5))],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(children: [
              if (onReplay != null)
                IconButton(
                  tooltip: t('أعد التلاوة', 'Hear it again'),
                  onPressed: onReplay,
                  icon: Icon(Icons.replay_rounded, color: palette.accent),
                ),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (prompt.isNotEmpty)
                    Text(prompt,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: bare
                            ? appText(22, w: FontWeight.w800, c: ink, h: 1.5)
                            : appText(14, w: FontWeight.w600, c: ink.withValues(alpha: 0.72), h: 1.4)),
                  if (phrase.isNotEmpty || showBlank)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xxs),
                      child: Directionality(
                        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                        child: Text(
                          showBlank ? '$phrase …' : phrase,
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: quran && rtl ? quranTextStyle(sized(phrase, 24), color: ink) : appText(sized(phrase, 26), w: FontWeight.w800, c: ink, h: 1.9),
                        ),
                      ),
                    ),
                  if (quote.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xxs),
                      child: Semantics(
                        readOnly: true,
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Text(
                            '﴿ $quote ﴾',
                            key: const ValueKey('car.quote'),
                            textAlign: TextAlign.center,
                            maxLines: 5,
                            overflow: TextOverflow.ellipsis,
                            style: quranTextStyle(sized(quote, 23), color: ink),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
              if (onReciter != null)
                IconButton(
                  tooltip: t('غيّر القارئ', 'Change reciter'),
                  onPressed: onReciter,
                  icon: Icon(Icons.record_voice_over_rounded, color: palette.accent),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The long answers of a fork (plain values)
// ─────────────────────────────────────────────────────────────────────────────

/// The answers of a fork whose answers do not fit a road sign (whole ayat, sentences): one row per lane, in the lane's
/// colour and with its number, the same number the sign over that lane carries. A wide screen puts them side by side
/// in the order of the lanes. A tap on a row picks its lane.
class CarRaceAnswers extends StatelessWidget {
  const CarRaceAnswers({
    super.key,
    required this.labels,
    required this.palette,
    this.selected = -1,
    this.quran = false,
    this.calm = false,
    this.onPick,
  });

  /// One per lane, left to right on the road.
  final List<String> labels;
  final GamePalette palette;

  /// The lane the car is in.
  final int selected;
  final bool quran, calm;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final across = box.maxWidth >= 720;
      final rows = [
        for (var i = 0; i < labels.length; i++)
          _AnswerRow(
            key: ValueKey('car.answer.$i'),
            n: i + 1,
            label: labels[i],
            color: runnerLaneColor(palette, i),
            palette: palette,
            on: i == selected,
            quran: quran,
            calm: calm,
            lines: across ? 6 : 3,
            onTap: onPick == null ? null : () => onPick!(i),
          ),
      ];
      if (across) {
        // side by side, each above its own lane (lanes do not mirror in Arabic)
        return IntrinsicHeight(
          child: Row(textDirection: TextDirection.ltr, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.sm),
              Expanded(child: rows[i]),
            ],
          ]),
        );
      }
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          rows[i],
        ],
      ]);
    });
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    super.key,
    required this.n,
    required this.label,
    required this.color,
    required this.palette,
    required this.on,
    required this.quran,
    required this.calm,
    required this.lines,
    this.onTap,
  });
  final int n, lines;
  final String label;
  final Color color;
  final GamePalette palette;
  final bool on, quran, calm;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = textIsRtl(label);
    final ink = palette.ink;
    final size = label.length > 110 ? 14.0 : (label.length > 60 ? 16.0 : 18.0);
    final onColor = color.computeLuminance() > 0.42 ? palette.ink : palette.paper;
    return ExcludeSemantics(
      child: Material(
        color: Color.alphaBlend(color.withValues(alpha: on ? 0.16 : 0), palette.paper.withValues(alpha: 0.96)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: on ? color : Color.lerp(palette.paper, color, 0.55)!, width: on ? AppBorder.line : AppBorder.focus),
        ),
        elevation: on && !calm ? 3 : 0,
        shadowColor: palette.ink,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
              child: Row(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, children: [
                Container(
                  width: AppIconSize.xl,
                  height: AppIconSize.xl,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                  child: Text('$n', textScaler: TextScaler.noScaling, style: appText(16, w: FontWeight.w800, c: onColor, h: 1.1)),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    label,
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    textAlign: TextAlign.start,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    style: quran && rtl ? quranTextStyle(size, color: ink).copyWith(height: 1.9) : appText(size, w: FontWeight.w700, c: ink, h: rtl ? 1.7 : 1.35),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The template
// ─────────────────────────────────────────────────────────────────────────────

class CarRaceTemplate extends GameTemplate {
  const CarRaceTemplate({this.silent = false});

  /// No sounds or vibration (tests).
  final bool silent;

  @override
  String get key => 'car_race';
  @override
  Set<MechanicKind> get kinds => const {MechanicKind.choose, MechanicKind.sequence};
  @override
  Set<ItemType> get accepts => const {ItemType.mcq, ItemType.trueFalse, ItemType.sequence};
  @override
  bool get sacredAllowed => true;
  @override
  String get nameAr => 'سباق السيارات';
  @override
  String get nameEn => 'Car Race';
  @override
  IconData get icon => Icons.directions_car_rounded;

  @override
  Widget build(GameSession s) => CarRaceView(session: s, silent: silent);
}

void registerCarRaceTemplate() => registerGameTemplate(const CarRaceTemplate());

class CarRaceView extends StatefulWidget {
  const CarRaceView({super.key, required this.session, this.silent = false, this.tiltEvents});
  final GameSession session;
  final bool silent;
  final Stream<({double x, double y})>? tiltEvents;

  @override
  State<CarRaceView> createState() => CarRaceViewState();
}

class CarRaceViewState extends State<CarRaceView> {
  LaneRunnerGame? _game;
  AgeTheme? _theme;
  List<CarGate> _gates = const [];
  int _item = -1, _gate = 0;
  bool _hint = false, _retrying = false, _ready = false;

  /// A lane was driven through while the round was paused: the same fork is shown again when it runs.
  bool _again = false;

  GameSession get s => widget.session;

  /// The game (tests drive it).
  LaneRunnerGame get game => _game!;
  int get itemIndex => _item;
  CarGate? get currentGate => _gate < _gates.length ? _gates[_gate] : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) return;
    final scope = AgeThemeScope.of(context);
    var age = scope.age;
    final forced = s.settings.theme;
    if (forced != 'auto') age = GameAge.values.firstWhere((a) => a.name == forced, orElse: () => scope.age);
    final calm = s.calm || s.sacred;
    _theme = (scope.age == age && scope.calm == calm)
        ? scope
        : AgeTheme.build(age, calm: calm, night: scope.night, primary: context.colors.primary);
    final c = context.colors;
    final garage = RunnerGarage.instance;
    _game = LaneRunnerGame(theme: _theme!, speed: s.settings.speed, lanes: 3, good: c.success, bad: c.danger, equipped: _wear())
      ..onChosen = _onChosen
      ..onResolved = _onResolved;
    // the bought vehicle and trail: what the wardrobe knows now, and what the server says when it answers
    garage.equipped.addListener(_onWear);
    if (!widget.silent && !calm) unawaited(garage.load());
    s.addListener(_onSession);
    s.onLeave = _leave;
    _nextItem();
  }

  Map<String, String?> _wear() => RunnerGarage.instance.off ? const {} : RunnerGarage.instance.equipped.value;

  void _onWear() => _game?.equipped = _wear();

  @override
  void dispose() {
    RunnerGarage.instance.equipped.removeListener(_onWear);
    s.removeListener(_onSession);
    unawaited(_stopAudio());
    super.dispose();
  }

  Future<void> _stopAudio() async {
    try {
      await GameAudio.instance.stopRecitation();
    } catch (_) {}
  }

  void _onSession() {
    if (s.finished) {
      _game?.pauseEngine();
      unawaited(_stopAudio());
    } else if (_again && !s.paused) {
      _again = false;
      _present();
    }
  }

  // ---- the flow ----

  /// The learner hid this question (GameSession.onLeave): on to the next one, with no answer.
  void _leave() {
    if (!mounted || s.finished) return;
    _again = false;
    unawaited(_stopAudio());
    _nextItem();
  }

  void _nextItem() {
    final i = s.next(_item, where: (it) => carRaceSupports(it) && buildCarGates(it, seed: s.seed).isNotEmpty);
    if (i >= 0) {
      final gates = buildCarGates(s.items[i], seed: s.seed);
      _item = i;
      _gates = gates;
      _gate = 0;
      _play();
      _present();
      return;
    }
    _item = s.items.length;
    _gates = const [];
    // after this frame: the last fork resolves inside the game's update, never finish the round from there
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !s.finished) s.finish('done');
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    _refresh();
  }

  void _refresh() {
    if (mounted && _ready) setState(() {});
  }

  void _present() {
    final g = _gates[_gate];
    _hint = false;
    _retrying = false;
    _game!.showGate(_runnerGate(g));
    _refresh();
  }

  /// The road's view of a fork: the answers on the signs, or the lane numbers when the answers are listed above.
  RunnerGate _runnerGate(CarGate g) {
    if (g.wide) return RunnerGate(labels: [for (var i = 0; i < g.lanes; i++) '${i + 1}'], badges: true, wait: true);
    return RunnerGate(labels: g.labels, quran: _sacredText(_item >= 0 && _item < s.items.length ? s.items[_item] : null) && (g.slot >= 0 || _surahNames));
  }

  /// An `identify_surah` question: the signs are surah names, drawn in the Quran role like the quote.
  bool get _surahNames => _item >= 0 && _item < s.items.length && carQuoteOf(s.items[_item]).isNotEmpty;

  void _pick(int lane) {
    final game = _game!;
    game.moveTo(lane);
    if (game.waits) game.commit(lane);
  }

  void _onChosen(int lane) {
    if (_item >= s.items.length || _gate >= _gates.length) return;
    final g = _gates[_gate];
    final r = s.answer(_item, g.answer(lane), hint: _hint);
    if (r == null) {
      // the round is over or paused: nothing was recorded. The same fork comes again once the round runs (never
      // while it is held: that was the loop behind the pause sheet)
      if (!s.finished) {
        if (s.paused) {
          _again = true;
        } else {
          _game!.showGate(_runnerGate(g));
        }
      }
      return;
    }
    _hint = false;
    final ok = g.isCorrect(lane);
    _retrying = !ok && _theme!.calm;
    _game!.resolve(correct: ok, correctLane: g.correctLane, retry: _retrying);
  }

  void _onResolved() {
    if (s.finished) return;
    if (_retrying) {
      // wrong in a calm round: the ayah again, the same fork waits
      _retrying = false;
      _play();
      return;
    }
    _gate++;
    if (_gate < _gates.length) {
      _present();
    } else {
      _nextItem();
    }
  }

  void _hintPressed() {
    final g = currentGate;
    if (g == null) return;
    _hint = true;
    _game!.hintLane(g.correctLane);
  }

  // ---- the ayah ----

  List<RecitationSegment> _segments() {
    if (_item < 0 || _item >= s.items.length) return const [];
    final a = s.items[_item].media.audio;
    if (a == null) return const [];
    return [for (final e in a) RecitationSegment(url: e.url, startMs: e.startMs, endMs: e.endMs, reciter: e.reciter, ref: e.ref)];
  }

  bool get hasAudio => _segments().isNotEmpty;

  void _play() {
    final seg = _segments();
    if (seg.isEmpty) return;
    unawaited(() async {
      try {
        await GameAudio.instance.playRecitation(seg, reciter: s.reciter?['key'] as String?);
      } catch (_) {}
    }());
  }

  Future<void> _reciter() async {
    GameReciterList list;
    try {
      list = await GameAudio.instance.loadReciters();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    // the round waits while the list is open and until the new voice is set
    await s.heldDuring(() => _pickReciter(list));
  }

  Future<void> _pickReciter(GameReciterList list) async {
    final key = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final r in list.items)
            ListTile(
              leading: Icon(r.key == (list.effective ?? list.mine) ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded),
              title: Text(AppConfig.lang == 'ar' ? r.nameAr : r.nameEn),
              onTap: () => Navigator.pop(ctx, r.key),
            ),
        ]),
      ),
    );
    if (key != null) {
      try {
        await GameAudio.instance.switchReciter(key);
      } catch (_) {}
    }
  }

  // ---- the page ----

  @override
  Widget build(BuildContext context) {
    _ready = true;
    final theme = _theme!;
    final item = (_item >= 0 && _item < s.items.length) ? s.items[_item] : null;
    final g = currentGate;
    final lang = AppConfig.lang;
    final audio = hasAudio;
    final page = _page(theme, item, g, lang, audio);
    return s.sacred ? quranFontGate(page) : page;
  }

  Widget _page(AgeTheme theme, GameItem? item, CarGate? g, String lang, bool audio) {
    return GameSessionShell(
      session: s,
      kinds: kinds,
      onHint: _hintPressed,
      silent: widget.silent,
      onScene: theme.onSky,
      overlay: true,
      child: Stack(children: [
        Positioned.fill(
          child: LaneRunnerView(
            game: _game!,
            session: s,
            silent: widget.silent,
            tilt: s.settings.tilt,
            tiltEvents: widget.tiltEvents,
            semanticLabel: t('سباق السيارات: اختر الطريق الصحيح', 'Car race: drive through the right road'),
            laneLabels: g?.labels ?? const [],
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: SafeArea(
            bottom: false,
            minimum: const EdgeInsets.only(top: GameSessionShell.barHeight),
            child: LayoutBuilder(builder: (context, box) {
              final header = CarRaceHeader(
                prompt: item?.prompt.of(lang) ?? '',
                phrase: g?.phrase ?? '',
                quote: carQuoteOf(item),
                showBlank: g != null && g.slot >= 0,
                palette: theme.palette,
                calm: theme.calm,
                quran: _sacredText(item),
                onReplay: audio ? _play : null,
                onReciter: audio ? _reciter : null,
              );
              if (g == null || !g.wide) return header;
              // the long answers under the question. Together they never take more than the sky and the far road:
              // every answer stays on the screen (no scrolling in a game), the list is drawn smaller when it must
              final width = math.min(box.maxWidth - AppSpace.sm * 2, AppWidth.reading.max);
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * 0.64),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  header,
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xs),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: width,
                          child: ValueListenableBuilder<int>(
                            valueListenable: _game!.lane,
                            builder: (context, lane, _) => CarRaceAnswers(
                              labels: g.labels,
                              palette: theme.palette,
                              selected: lane,
                              quran: _sacredText(item),
                              calm: theme.calm,
                              onPick: _pick,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              );
            }),
          ),
        ),
        if (theme.calm || (g != null && g.wide))
          Align(
            alignment: Alignment.bottomCenter,
            child: IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Text('v5_game_lane_pick'.tr,
                    textAlign: TextAlign.center, style: appText(13, w: FontWeight.w600, c: theme.palette.paper.withValues(alpha: 0.9))),
              ),
            ),
          ),
      ]),
    );
  }

  static bool _sacredText(GameItem? it) => it != null && (it.sacred || it.sourceKind == 'quran' || it.sourceKind == 'hadith');

  static const Set<MechanicKind> kinds = {MechanicKind.choose, MechanicKind.sequence};
}

/// The registry key of Car Race (`games.engine`).
const String kCarRaceKey = 'car_race';
