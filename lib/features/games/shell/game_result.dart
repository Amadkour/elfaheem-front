// lib/features/games/shell/game_result.dart — the end of a round (v11 S9, design Stu2Games `.gm-resc`, refs student/113–115):
// the white result card on the painted scene.
//
//   GameFinishView   three stars standing over the card's top edge (they fill in one by one), the title, the score
//                    line, up to three reward tiles (points, coins, today's rank), the new-badge / new-level row,
//                    the guest note, the forward button and the quiet links (play again, leaderboard, challenge a
//                    friend). Plain values; the page puts it inside [GameSceneBackdrop].
//   GameEarned       one badge earned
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
import 'package:flutter_education_app/features/games/shell/game_scene.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart' show GameBurstOnce, GameStarsFill;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';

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
  });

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
                label: gt('s9_play_again'),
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
    ]);
  }

  List<Widget> _links(BuildContext context) {
    final entries = <(String, String, VoidCallback)>[
      if ((onNext != null || onSignIn != null) && onReplay != null) ('learn.result.replay', gt('s9_play_again'), onReplay!),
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
                textDirection: TextDirection.ltr,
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
