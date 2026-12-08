// lib/features/games/shell/game_result.dart — the end of a round (v11 S9, design Stu2Games `.gm-resc`, refs student/113–115):
// the white result card on the painted scene.
//
//   GameFinishView   three stars standing over the card's top edge (they fill in one by one), the title, the score
//                    line, up to three reward tiles (points, coins, today's rank), the new-badge / new-level row,
//                    the guest note, the forward button and the quiet links (play again, leaderboard, challenge a
//                    friend). Plain values; the page puts it inside [GameSceneBackdrop].
//   GameEarned       one badge earned
//
// Hubs U1, "what you missed": a second card under the result card, for every template that plays on a GameSession.
//   gameMissedOf     the questions of a finished round that lost points, read from the session's items and trace:
//                    the question, what the learner answered, the right answer, the explanation. It never throws: an
//                    item it cannot read gives what it can (at least the question) and a field it has not is null
//   GameMissed       one of them, plain values; `ref` is what "hide this question" sends (null = cannot be hidden)
//   GameMissedCard   the card: three questions, then "show all"; each one with "Hide this question" for a student
//                    (features/hubs/question_report.dart). A hidden one folds to one line and stays in the count
// A question of the Quran or the Hadith never shows the learner's wrong arrangement of the text: only the text as
// the server sent it. [GameFinishView.upgrade] is one more line in the card: something the play earned for good
// (the shooter's gun), in the badge row's look.
//
// The save state (saving / error / retry) sits under the card, on the scene. Keys `learn.result.*` and `games.finish`
// are kept for the existing tests.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/games/bases/lane_runner.dart' show textIsRtl;
import 'package:flutter_education_app/features/games/core/game_grade.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/shell/game_scene.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart' show GameBurstOnce, GameStarsFill;
import 'package:flutter_education_app/features/hubs/question_report.dart';
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';

export 'package:flutter_education_app/features/hubs/question_report.dart' show QuestionRef;

/// One thing earned (a badge) for [GameFinishView].
typedef GameEarned = ({IconData icon, String label});

class GameFinishView extends StatelessWidget {
  const GameFinishView({
    super.key,
    required this.score,
    required this.max,
    this.stars,
    this.theme,
    this.points = 0,
    this.coins,
    this.badges = const [],
    this.unlocked = 0,
    this.gameTitle,
    this.saving = false,
    this.saveError,
    this.onRetrySave,
    this.note,
    this.guest = false,
    this.onReplay,
    this.onDone,
    this.onBoard,
    this.onChallenge,
    this.onNext,
    this.rankToday,
    this.onSignIn,
    this.upgrade,
    this.levelUp,
    this.details,
    this.replayLabel,
    this.missed = const [],
    this.canHide,
    this.onHide,
  });

  /// Something the play earned for good (the shooter's gun): one line in the card. Null = none.
  final GameEarned? upgrade;

  /// The learner's level in the hub went up with this play ([gameLevelUpText]); null = it did not.
  final String? levelUp;

  /// Between the rewards and the buttons (a mix lists its rounds here).
  final Widget? details;

  /// Instead of "Play again".
  final String? replayLabel;

  /// The questions that lost points ([gameMissedOf]); empty = no card.
  final List<GameMissed> missed;

  /// "Hide this question" under each missed question: null = a student's own account with the switch on
  /// ([canHideQuestions]).
  final bool? canHide;

  /// Hides one question and says whether it is hidden now; null = the hubs' sheet ([showHideQuestion]).
  final Future<bool> Function(GameMissed question)? onHide;

  /// A guest's way to keep the stars: the forward button, Play again moves to the links.
  final VoidCallback? onSignIn;

  /// The next level or game when the play's data names one (an unlocked level): the forward button. Null = none, and
  /// Play again is the button.
  final VoidCallback? onNext;

  final int score, max;

  /// A ranked round's place in today's standings (`rank_today`, CONTRACT §2); null = not ranked.
  final int? rankToday;

  /// The server's stars (null = from the score).
  final int? stars;

  /// The game's server theme; the stars' glow follows the scene.
  final String? theme;
  final int points;

  /// The coins this play earned (null or 0 = no tile).
  final int? coins;
  final List<GameEarned> badges;

  /// How many levels this play unlocked (the badge row says so).
  final int unlocked;

  /// The game's title, the start of the score line.
  final String? gameTitle;
  final bool saving;
  final String? saveError;
  final VoidCallback? onRetrySave, onReplay, onDone, onBoard, onChallenge;

  /// A line under the buttons (kept on this device).
  final String? note;

  /// A guest: the warning box asks to sign in to keep the stars.
  final bool guest;

  /// Under the card on the scene the text is the scene's, not the page's.
  static const double cardMaxWidth = 560;

  /// The room the stars row takes inside the card: 14 of its own height, 44 of gap under it.
  static const double _starsRoom = 14 + 44;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final age = gameSceneTheme(theme);
    final s = (stars ?? learnStars(score, max)).clamp(0, 3);
    final phone = MediaQuery.sizeOf(context).width < kGamePhoneWidth;
    final kit = c.kit;
    // "Sea balloons, 10 of 10": the design's one quiet line
    final scoreLine = [
      if (gameTitle != null && gameTitle!.isNotEmpty) gameTitle!,
      appDigits(gt('s9_x_of_y', {'a': score, 'b': max})),
    ].join(gt('s9_sep'));
    final tiles = <({String big, String label, AppAccent accent})>[
      if (points > 0) (big: appDigits('+${appNumber(points)}'), label: gt('s9_points'), accent: AppAccent.grape),
      if ((coins ?? 0) > 0) (big: appDigits('+${appNumber(coins!)}'), label: gt('s9_coins'), accent: AppAccent.sun),
      if (rankToday != null) (big: appNumber(rankToday!), label: gt('s9_rank_today'), accent: AppAccent.sky),
    ];
    final newBadge = badges.isNotEmpty || unlocked > 0;
    final badgeTitle = unlocked > 0
        ? appDigits(countText(unlocked,
            ar1: 'فتحتَ مستوىً جديداً',
            ar2: 'فتحتَ مستويين جديدين',
            arFew: 'فتحتَ $unlocked مستويات جديدة',
            arMany: 'فتحتَ $unlocked مستوىً جديداً',
            en1: 'You unlocked a new level',
            en: 'You unlocked $unlocked new levels'))
        : gt('s9_new_badge');
    final badgeSub = badges.isEmpty ? null : badges.map((b) => b.label).join(gt('s9_sep'));
    final medalIcon = unlocked > 0 ? Icons.lock_open_rounded : (badges.isNotEmpty ? badges.first.icon : Icons.workspace_premium_rounded);
    final gold = age.palette.gold;
    final warm = appKitTone(context, AppTone.gold);

    return Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: cardMaxWidth),
        child: Container(
          key: const ValueKey('games.finish'),
          padding: EdgeInsets.fromLTRB(phone ? AppSpace.md : AppSpace.lg + AppSpace.xxs, phone ? AppSpace.lg - AppSpace.xxs : AppSpace.lg + AppSpace.xxs,
              phone ? AppSpace.md : AppSpace.lg + AppSpace.xxs, phone ? AppSpace.lg - AppSpace.xxs : AppSpace.lg + AppSpace.xxs),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.hero - AppSpace.hair),
            boxShadow: [BoxShadow(color: age.palette.ink.withValues(alpha: 0.28), blurRadius: 56, offset: const Offset(0, 26))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // the stars row (84 high) starts 70 above the content: 14 of it takes room, the rest stands over the card's edge
            // (the design's flex gap and the stars' line box add 44 under them)
            SizedBox(
              height: _starsRoom,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: -70,
                  height: 84,
                  child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    Positioned.fill(child: IgnorePointer(child: GameBurstOnce(play: s > 0))),
                    Center(child: GameStarsFill(stars: s, sizes: const [64, 84, 64], lift: true, color: gold)),
                  ]),
                ),
              ]),
            ),
            Text(learnResultTitle(s),
                textAlign: TextAlign.center, style: AppType.display(context).copyWith(color: c.textDark, fontSize: phone ? 26 : 30, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.sm),
            Text(scoreLine,
                key: const ValueKey('learn.result.score'),
                textAlign: TextAlign.center,
                style: AppType.body(context).copyWith(color: c.textMedium, fontFeatures: const [FontFeature.liningFigures()])),
            if (tiles.isNotEmpty) ...[
              const SizedBox(height: AppSpace.sm + AppSpace.hair),
              Row(children: [
                for (var i = 0; i < tiles.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.xs + AppSpace.hair),
                  Expanded(child: _RewardTile(big: tiles[i].big, label: tiles[i].label, tone: kit.accent(tiles[i].accent), phone: phone)),
                ],
              ]),
            ],
            if (newBadge) ...[
              const SizedBox(height: AppSpace.sm + AppSpace.hair),
              AppPopIn(
                child: Container(
                  key: const ValueKey('games.finish.badge'),
                  padding: const EdgeInsets.all(AppSpace.sm),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [warm.tint, Color.lerp(warm.tint, gold, 0.28)!],
                    ),
                  ),
                  child: Row(children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(gold, c.cardBg, 0.25)!, Color.lerp(gold, age.palette.ink, 0.12)!]),
                        boxShadow: [BoxShadow(color: warm.tint, spreadRadius: 4)],
                      ),
                      child: Icon(medalIcon, color: c.cardBg, size: AppIconSize.lg),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(badgeTitle, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                        if (badgeSub != null) Text(badgeSub, style: AppType.meta(context).copyWith(color: c.textMedium)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ],
            for (final (key, e) in [
              if (levelUp != null) ('games.finish.levelUp', (icon: Icons.keyboard_double_arrow_up_rounded, label: levelUp!)),
              if (upgrade != null) ('games.finish.upgrade', upgrade!),
            ]) ...[
              const SizedBox(height: AppSpace.sm + AppSpace.hair),
              AppPopIn(
                child: Container(
                  key: ValueKey(key),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs + AppSpace.hair),
                  decoration: BoxDecoration(color: warm.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                  child: Row(children: [
                    Icon(e.icon, color: warm.ink, size: AppIconSize.lg),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: Text(e.label, style: AppType.bodyStrong(context).copyWith(color: warm.ink))),
                  ]),
                ),
              ),
            ],
            if (details != null) ...[const SizedBox(height: AppSpace.sm + AppSpace.hair), details!],
            if (guest) ...[
              const SizedBox(height: AppSpace.sm + AppSpace.hair),
              _GuestNote(text: gt('s9_guest_note')),
            ],
            const SizedBox(height: AppSpace.md),
            if (onSignIn != null)
              AppButton.hot(
                key: const ValueKey('games.finish.signin'),
                label: 'c1_gm_signin'.tr,
                expand: true,
                onPressed: onSignIn,
              )
            else if (onNext != null)
              AppButton.hot(
                key: const ValueKey('games.finish.next'),
                label: gt('s9_next_level'),
                icon: Icons.arrow_forward_rounded,
                expand: true,
                onPressed: onNext,
              )
            else if (onReplay != null)
              AppButton.hot(
                key: const ValueKey('learn.result.replay'),
                label: replayLabel ?? gt('s9_play_again'),
                icon: Icons.replay_rounded,
                expand: true,
                onPressed: onReplay,
              )
            else
              AppButton.hot(key: const ValueKey('learn.result.done'), label: gt('s9_back'), expand: true, onPressed: onDone),
            const SizedBox(height: AppSpace.xs),
            Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: _links(context)),
            if (note != null && !guest) ...[
              const SizedBox(height: AppSpace.xs),
              Text(note!, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ],
          ]),
        ),
      ),
      if (saving) ...[
        const SizedBox(height: AppSpace.sm),
        Text(gt('s9_saving'), textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: age.onSky)),
      ] else if (saveError != null) ...[
        const SizedBox(height: AppSpace.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Text(saveError!, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.danger)),
        ),
        if (onRetrySave != null)
          Align(
            child: AppButton.secondary(
              key: const ValueKey('learn.result.retry'),
              label: gt('s9_retry'),
              icon: Icons.refresh_rounded,
              onPressed: onRetrySave,
            ),
          ),
      ],
      if (missed.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: cardMaxWidth),
          child: GameMissedCard(items: missed, canHide: canHide, onHide: onHide, shade: age.palette.ink),
        ),
      ],
    ]);
  }

  List<Widget> _links(BuildContext context) {
    final entries = <(String, String, VoidCallback)>[
      if ((onNext != null || onSignIn != null) && onReplay != null) ('learn.result.replay', replayLabel ?? gt('s9_play_again'), onReplay!),
      if (onReplay != null && onDone != null) ('learn.result.done', gt('s9_back'), onDone!),
      if (onBoard != null) ('games.finish.board', gt('s9_board_title'), onBoard!),
      if (onChallenge != null) ('games.finish.challenge', gt('s9_challenge'), onChallenge!),
    ];
    final out = <Widget>[];
    for (var i = 0; i < entries.length; i++) {
      if (i > 0) out.add(ExcludeSemantics(child: Text(gt('s9_comma'), style: AppType.label(context))));
      out.add(_LinkText(key: ValueKey(entries[i].$1), label: entries[i].$2, onTap: entries[i].$3));
    }
    return out;
  }
}

/// One reward tile: the figure over its caption, on the accent's tint.
class _RewardTile extends StatelessWidget {
  const _RewardTile({required this.big, required this.label, required this.tone, required this.phone});

  final String big, label;
  final KitTone tone;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    return AppPopIn(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.xs),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(big,
                // "+٣٠" reads from the right, so its plus stands on the right (ref Stu2Games result)
                textDirection: AppDigits.arabicIndic ? TextDirection.rtl : TextDirection.ltr,
                style: appText(phone ? 17 : 20, w: FontWeight.w700, c: tone.ink).copyWith(fontFeatures: const [FontFeature.liningFigures()])),
          ),
          const SizedBox(height: AppSpace.hair),
          Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: appText(12.5, w: FontWeight.w700, c: tone.ink)),
        ]),
      ),
    );
  }
}

class _GuestNote extends StatelessWidget {
  const _GuestNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final warn = appKitTone(context, AppTone.warning);
    return Container(
      key: const ValueKey('games.finish.guest'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: warn.tint, borderRadius: BorderRadius.circular(AppRadius.tile - AppSpace.hair)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Icon(Icons.lock_outline_rounded, size: AppIconSize.md - 2, color: warn.ink)),
        const SizedBox(width: AppSpace.xs + AppSpace.hair),
        Expanded(child: Text(text, style: appText(13.5, w: FontWeight.w500, c: warn.ink, h: 1.7))),
      ]),
    );
  }
}

class _LinkText extends StatelessWidget {
  const _LinkText({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair),
          child: Center(widthFactor: 1, child: Text(label, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700))),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  What you missed (Hubs U1)
// ─────────────────────────────────────────────────────────────────────────────

/// One question of a finished round that lost points.
class GameMissed {
  const GameMissed({required this.prompt, this.yours, this.right, this.explain, this.source, this.ref, this.unanswered = false});

  /// The question as it was asked (may be empty when the item carries none).
  final String prompt;

  /// What the learner answered and the right answer, as text; null = not known or not shown.
  final String? yours, right;

  /// The item's explanation and where it comes from (the source's label); null = none.
  final String? explain, source;

  /// What "hide this question" sends; null = this question cannot be hidden (no id).
  final QuestionRef? ref;

  /// No answer was given at all.
  final bool unanswered;
}

/// The text of anything an item's body may hold: a string, a number, `{text}`, `{label}`, `{ar, en}`.
String _bodyText(Object? v, String lang) {
  if (v is String) return isolateMath(v);
  if (v is num) return isolateMath('$v');
  if (v is Map) {
    if (v['text'] != null) return _bodyText(v['text'], lang);
    if (v['label'] != null) return _bodyText(v['label'], lang);
    if (v.containsKey('ar') || v.containsKey('en')) return GameText.from(v).of(lang);
  }
  return '';
}

List _list(Object? v) => v is List ? v : const [];

String? _join(Iterable<String> parts, {String by = '، '}) {
  final out = [for (final p in parts) if (p.trim().isNotEmpty) p];
  return out.isEmpty ? null : out.join(by);
}

/// A fraction in its lowest terms, kept left to right.
String _fraction(int n, int d) {
  int gcd(int a, int b) => b == 0 ? a.abs() : gcd(b, a % b);
  final g = gcd(n, d);
  return isolateMath(g > 1 ? '${n ~/ g}/${d ~/ g}' : '$n/$d');
}

/// What the learner answered and the right answer of [it], from its trace [entries] (in order). Either may be null.
({String? yours, String? right}) _missedTexts(GameItem it, List<Object?> entries, String lang, String and, bool sacred) {
  final b = it.body;
  // only the first try of a unit counts (the grader's rule): the later ones are not "the answer"
  final first = entries.isEmpty ? null : entries.first;
  switch (it.type) {
    case ItemType.mcq:
      final o = _list(b['options']);
      String? at(Object? i) => i is int && i >= 0 && i < o.length ? _join([_bodyText(o[i], lang)]) : null;
      return (yours: at(first), right: at(b['answer']));
    case ItemType.trueFalse:
      String word(bool v) => (v ? 'hub_missed_true' : 'hub_missed_false').tr;
      final ans = b['answer'];
      return (yours: first is int ? word(first == 1) : null, right: ans is bool ? word(ans) : (ans is num ? word(ans == 1) : null));
    case ItemType.selectAll:
      final o = _list(b['options']);
      String? of(Object? picks) => _join([for (final i in _list(picks)) if (i is int && i >= 0 && i < o.length) _bodyText(o[i], lang)], by: and);
      return (yours: of(first), right: of(b['answers']));
    case ItemType.sequence:
      final tokens = _list(b['tokens']), all = [...tokens, ..._list(b['extra'])];
      final gap = b['unit'] == 'letter' ? '' : ' ';
      final right = _join([[for (final t in tokens) _bodyText(t, lang)].join(gap)]);
      // sacred text is shown only as it is: never the learner's wrong arrangement of it
      if (sacred || entries.isEmpty) return (yours: null, right: right);
      final mine = [for (final t in tokens) _bodyText(t, lang)];
      final seen = <int>{};
      for (final e in entries) {
        if (e is! List || e.length != 2 || e[0] is! int || e[1] is! int) continue;
        final slot = e[0] as int, tok = e[1] as int;
        if (slot < 0 || slot >= mine.length || tok < 0 || tok >= all.length || !seen.add(slot)) continue;
        mine[slot] = _bodyText(all[tok], lang);
      }
      final blanks = _list(b['blanks']);
      for (var i = 0; i < mine.length; i++) {
        if (blanks.contains(i) && !seen.contains(i)) mine[i] = '…';
      }
      return (yours: _join([mine.join(gap)]), right: right);
    case ItemType.classify:
      final tokens = _list(b['tokens']), buckets = _list(b['buckets']), cases = _list(b['cases']);
      String label(List from, Object? key) {
        for (final x in from) {
          if (x is Map && x['key'] == key) return _bodyText(x, lang);
        }
        return '';
      }

      final wrong = <String>[], fix = <int>{};
      final seen = <String>{};
      for (final e in entries) {
        if (e is! List || e.length < 2 || e[0] is! int || e[1] is! int) continue;
        final t = e[0] as int;
        if (t < 0 || t >= tokens.length || tokens[t] is! Map) continue;
        final tok = tokens[t] as Map;
        if (e.length == 3) {
          final c = e[2];
          if (c is! int || c < 0 || c >= cases.length || !seen.add('c$t')) continue;
          if ((cases[c] as Map)['key'] != tok['case']) {
            wrong.add('${_bodyText(tok, lang)}: ${_bodyText(cases[c], lang)}');
            fix.add(t);
          }
        } else {
          final k = e[1] as int;
          if (k < 0 || k >= buckets.length || !seen.add('b$t')) continue;
          if ((buckets[k] as Map)['key'] != tok['bucket']) {
            wrong.add('${_bodyText(tok, lang)}: ${_bodyText(buckets[k], lang)}');
            fix.add(t);
          }
        }
      }
      // the right place of every word that went wrong; with none tried, of every word
      final show = fix.isEmpty ? [for (var i = 0; i < tokens.length; i++) i] : (fix.toList()..sort());
      final right = <String>[];
      for (final t in show.take(8)) {
        final tok = tokens[t];
        if (tok is! Map) continue;
        final place = _join([label(buckets, tok['bucket']), if (tok['case'] != null) label(cases, tok['case'])], by: and) ?? '';
        right.add('${_bodyText(tok, lang)}: $place');
      }
      return (yours: _join(wrong.take(8), by: and), right: _join(right, by: and));
    case ItemType.pair:
      final pairs = _list(b['pairs']);
      String side(int i, String k) => i >= 0 && i < pairs.length && pairs[i] is Map ? _bodyText((pairs[i] as Map)[k], lang) : '';
      final wrong = <String>[], fix = <int>{}, seen = <int>{};
      for (final e in entries) {
        if (e is! List || e.length != 2 || e[0] is! int || e[1] is! int || !seen.add(e[0] as int)) continue;
        if (e[0] != e[1]) {
          wrong.add('${side(e[0] as int, 'a')} ↔ ${side(e[1] as int, 'b')}');
          fix.add(e[0] as int);
        }
      }
      for (var i = 0; i < pairs.length; i++) {
        if (!seen.contains(i)) fix.add(i);
      }
      final order = fix.toList()..sort();
      return (yours: _join(wrong.take(8), by: and), right: _join([for (final i in order.take(8)) '${side(i, 'a')} ↔ ${side(i, 'b')}'], by: and));
    case ItemType.fraction:
      int? n, d;
      if (b.containsKey('op')) {
        final x = _list(b['a']), y = _list(b['b']);
        if (x.length == 2 && y.length == 2 && [...x, ...y].every((v) => v is int)) {
          final an = x[0] as int, ad = x[1] as int, bn = y[0] as int, bd = y[1] as int;
          n = b['op'] == 'add' ? an * bd + bn * ad : an * bd - bn * ad;
          d = ad * bd;
        }
      } else if (b['n'] is int && b['d'] is int) {
        n = b['n'] as int;
        d = b['d'] as int;
      }
      final mine = first is List && first.length == 2 && first[0] is int && first[1] is int ? _fraction(first[0] as int, first[1] as int) : null;
      return (yours: mine, right: n == null || d == null || d == 0 ? null : _fraction(n, d));
    case ItemType.combine:
      final ing = _list(b['ingredients']);
      String byKey(Object? key) {
        for (final x in ing) {
          if (x is Map && x['key'] == key) return _bodyText(x, lang);
        }
        return '';
      }

      return (
        yours: _join([for (final i in _list(first)) if (i is int && i >= 0 && i < ing.length) _bodyText(ing[i], lang)], by: and),
        right: _join([for (final k in _list(b['answer'])) byKey(k)], by: and),
      );
    case ItemType.program:
      // a program has many right answers: the question and its explanation are what can be shown
      return (yours: null, right: null);
  }
}

/// The questions of [session]'s finished round that lost points, in the order of the draw, without the ones the learner
/// hid ([leftOut]: the server's `excluded_ids`) and, with a ladder, the ones never shown. A question with no
/// answer at all is listed only when the round was played to its end (`done`): after a timer, lost lives or a quit
/// the rest was never shown. Empty for a null session, a round still running, or one that has nothing to tell.
List<GameMissed> gameMissedOf(GameSession? session, {String? lang, Iterable<int> leftOut = const []}) {
  if (session == null || !session.finished) return const [];
  final l = lang ?? AppConfig.lang;
  final and = l == 'ar' ? '، ' : ', ';
  final out = <GameMissed>[];
  try {
    final items = session.items;
    final trace = session.trace;
    // the same rules the round was scored by, one entry at a time, so one odd entry never hides the rest
    final state = GradeState(items);
    final by = <int, List<Object?>>{};
    for (var k = 0; k < trace.length; k++) {
      final e = trace[k];
      try {
        state.add(e, last: k == trace.length - 1);
      } catch (_) {}
      final i = e['i'];
      if (i is int && i >= 0) (by[i] ??= []).add(e['a']);
    }
    final whole = session.endedBy == 'done';
    for (var n = 0; n < items.length; n++) {
      final it = items[n];
      final entries = by[n] ?? const <Object?>[];
      if (session.deck.isHidden(n) || (it.id > 0 && leftOut.contains(it.id))) continue;
      if (session.deck.ladder != null && !session.deck.wasShown(n)) continue;
      if (state.perItem[n] >= it.max || (entries.isEmpty && !whole)) continue;
      String? yours, right;
      try {
        final sacred = session.sacred || it.sacred || it.sourceKind == 'quran' || it.sourceKind == 'hadith';
        (:yours, :right) = _missedTexts(it, entries, l, and, sacred);
      } catch (_) {}
      String? text(GameText t) {
        final v = t.of(l).trim();
        return v.isEmpty ? null : v;
      }

      out.add(GameMissed(
        prompt: it.prompt.of(l).trim(),
        yours: yours,
        right: right,
        explain: text(it.explain),
        source: text(it.sourceLabel),
        ref: it.id > 0 ? QuestionRef.game(it.id) : null,
        unanswered: entries.isEmpty,
      ));
    }
  } catch (_) {
    // a draw this app cannot read: what was gathered so far
  }
  return out;
}

class GameMissedCard extends StatefulWidget {
  const GameMissedCard({super.key, required this.items, this.canHide, this.onHide, this.shade});
  final List<GameMissed> items;

  /// See [GameFinishView.canHide] / [GameFinishView.onHide].
  final bool? canHide;
  final Future<bool> Function(GameMissed question)? onHide;

  /// The scene's ink, for the card's shadow (null = the theme's text colour).
  final Color? shade;

  /// How many questions show before "show all".
  static const int first = 3;

  @override
  State<GameMissedCard> createState() => _GameMissedCardState();
}

class _GameMissedCardState extends State<GameMissedCard> {
  final Set<int> _hidden = {};
  bool _all = false;
  int? _busy;

  Future<void> _hide(int i) async {
    if (_busy != null) return;
    final q = widget.items[i];
    setState(() => _busy = i);
    var done = false;
    try {
      if (widget.onHide != null) {
        done = await widget.onHide!(q);
      } else if (q.ref != null) {
        done = await showHideQuestion(context, q.ref!) != null;
      }
    } catch (_) {
      // the sheet keeps its own failure text; nothing changes here
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (done) _hidden.add(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = widget.items;
    final shown = _all ? items.length : items.length.clamp(0, GameMissedCard.first);
    final canHide = widget.canHide ?? canHideQuestions(context);
    final phone = MediaQuery.sizeOf(context).width < kGamePhoneWidth;
    return Container(
      key: const ValueKey('games.finish.missed'),
      padding: EdgeInsets.all(phone ? AppSpace.md : AppSpace.lg),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.hero - AppSpace.hair),
        boxShadow: [BoxShadow(color: (widget.shade ?? c.textDark).withValues(alpha: 0.2), blurRadius: 40, offset: const Offset(0, 18))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          header: true,
          child: Row(children: [
            Icon(Icons.fact_check_outlined, size: AppIconSize.md, color: c.textMedium),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text('hub_missed_title'.tr, style: AppType.section(context).copyWith(color: c.textDark))),
            const SizedBox(width: AppSpace.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
              decoration: BoxDecoration(color: c.textDark.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(AppRadius.chip)),
              child: Text(appDigits('${items.length}'),
                  style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.xxs),
        Text('hub_missed_sub'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        for (var i = 0; i < shown; i++) ...[
          Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.sm), child: Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.textDark.withValues(alpha: 0.08))),
          if (_hidden.contains(i))
            Row(key: ValueKey('games.missed.hidden.$i'), children: [
              Icon(Icons.visibility_off_outlined, size: AppIconSize.sm, color: c.textMedium),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text('hub_missed_hidden'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))),
            ])
          else
            _MissedItem(
              key: ValueKey('games.missed.$i'),
              index: i,
              item: items[i],
              busy: _busy == i,
              onHide: canHide && (widget.onHide != null || items[i].ref != null) ? () => _hide(i) : null,
            ),
        ],
        if (shown < items.length) ...[
          const SizedBox(height: AppSpace.sm),
          Align(
            child: _LinkText(
              key: const ValueKey('games.missed.all'),
              label: appDigits('hub_missed_all'.tr.replaceAll('{n}', '${items.length}')),
              onTap: () => setState(() => _all = true),
            ),
          ),
        ],
      ]),
    );
  }
}

class _MissedItem extends StatelessWidget {
  const _MissedItem({super.key, required this.index, required this.item, required this.busy, this.onHide});
  final int index;
  final GameMissed item;
  final bool busy;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bad = appKitTone(context, AppTone.danger), good = appKitTone(context, AppTone.success);
    TextDirection dir(String s) => textIsRtl(s) ? TextDirection.rtl : TextDirection.ltr;
    Widget line(String label, String value, KitTone tone, IconData icon, String key) => Container(
          key: ValueKey('games.missed.$index.$key'),
          margin: const EdgeInsets.only(top: AppSpace.xs),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: AppSpace.hair), child: Icon(icon, size: AppIconSize.sm, color: tone.ink)),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
                SizedBox(
                  width: double.infinity,
                  child: Text(value, textDirection: dir(value), style: AppType.body(context).copyWith(color: tone.ink)),
                ),
              ]),
            ),
          ]),
        );
    final yours = item.yours ?? (item.unanswered ? 'hub_missed_none'.tr : null);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (item.prompt.isNotEmpty)
        Text(item.prompt, textDirection: dir(item.prompt), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
      if (yours != null) line('hub_missed_yours'.tr, yours, bad, Icons.close_rounded, 'yours'),
      if (item.right != null) line('hub_missed_right'.tr, item.right!, good, Icons.check_rounded, 'right'),
      if (item.explain != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(item.explain!, key: ValueKey('games.missed.$index.explain'), textDirection: dir(item.explain!), style: AppType.body(context).copyWith(color: c.textMedium)),
      ],
      if (item.source != null) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(item.source!, textDirection: dir(item.source!), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ],
      if (onHide != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Opacity(
            opacity: busy ? 0.5 : 1,
            child: InkWell(
              key: ValueKey('games.missed.$index.hide'),
              onTap: busy ? null : onHide,
              borderRadius: BorderRadius.circular(AppRadius.chip),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.visibility_off_outlined, size: AppIconSize.sm, color: c.textMedium),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(child: Text('hub_hide_title'.tr, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
