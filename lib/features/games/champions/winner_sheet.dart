// lib/features/games/champions/winner_sheet.dart — my win, said once (Games v3 §2.4, CONTRACT §6; kill switch
// `games.champions`).
//
//   WinnerSeen         the champion ids whose sheet this device has shown (SharedPreferences; the last 50)
//   showWinnerSheet    the sheet: a laurel in gold with ONE burst, "ما شاء الله، أنت بطل اليوم", the scope and the
//                      day, the reward (the coupon from GET /me/rewards when one was issued, "being checked" while
//                      pending) and "Use it" → My rewards on that coupon
//   WinnerSheetBody    the sheet's body with plain values (test/ui/champions_layout_test.dart)
//   HomeChampionLine   the line on the student home from the `champion` block of GET /me/home (no request of its
//                      own); the first time a win is drawn on this device it opens the sheet
//   WinnerBurstPainter at most 24 particles, one shot, nothing under Reduce motion
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPopIn, appMotionOff;
import 'package:flutter_education_app/design/kit_line_icons.dart' show KitLineIcon;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/champions/champions_models.dart';
import 'package:flutter_education_app/features/games/champions/trophy.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/learner/coupon_unlock_card.dart' show unlockProgressText;
import 'package:flutter_education_app/features/games/learner/games_kit.dart';
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/features/rewards/rewards_api.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WinnerSeen {
  WinnerSeen._();

  static const String prefKey = 'games.champion.seen.v1';
  static const int keepLast = 50;

  /// [ids] with [id] added at the end, the oldest dropped past [keepLast].
  static List<String> add(List<String> ids, int id) {
    final out = [for (final x in ids) if (x != '$id') x, '$id'];
    return out.length > keepLast ? out.sublist(out.length - keepLast) : out;
  }

  static Future<bool> has(int id) async {
    try {
      final p = await SharedPreferences.getInstance();
      return (p.getStringList(prefKey) ?? const []).contains('$id');
    } catch (_) {
      return true; // no storage: never nag
    }
  }

  static Future<void> mark(int id) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(prefKey, add(p.getStringList(prefKey) ?? const [], id));
    } catch (_) {}
  }
}

/// "ما شاء الله، أنت بطل اليوم" and its kin.
String winnerHeadline(HomeChampion w) {
  if (w.rank == 1) {
    return w.weekly ? t('ما شاء الله، أنت بطل الأسبوع', 'Masha\'Allah, you are this week\'s champion') : t('ما شاء الله، أنت بطل اليوم', 'Masha\'Allah, you are today\'s champion');
  }
  return w.weekly
      ? t('ما شاء الله، أنت في المركز ${appNumber(w.rank)} هذا الأسبوع', 'Masha\'Allah, you came number ${w.rank} this week')
      : t('ما شاء الله، أنت في المركز ${appNumber(w.rank)} اليوم', 'Masha\'Allah, you came number ${w.rank} today');
}

/// "Everyone · 22 Nov 2026" (the period's first day; a week names its first day too).
String winnerScopeLine(HomeChampion w) {
  final day = w.periodStart == null ? '' : ' · ${AppTime.date(w.periodStart!)}';
  return '${w.scope.name}$day';
}

/// Opens the sheet for [win]. [onUse] = "Use it" (My rewards on the coupon); [onHall] = the Hall on that board.
Future<void> showWinnerSheet(BuildContext context, HomeChampion win, {VoidCallback? onUse, VoidCallback? onHall, RewardsApi? api}) {
  WinnerSeen.mark(win.championId);
  return showAppSheet<void>(context, (ctx) => _WinnerSheet(win: win, api: api ?? RewardsApi(), onUse: onUse, onHall: onHall));
}

class _WinnerSheet extends StatefulWidget {
  const _WinnerSheet({required this.win, required this.api, this.onUse, this.onHall});

  final HomeChampion win;
  final RewardsApi api;
  final VoidCallback? onUse, onHall;

  @override
  State<_WinnerSheet> createState() => _WinnerSheetState();
}

class _WinnerSheetState extends State<_WinnerSheet> {
  Coupon? _coupon;
  String? _link;

  @override
  void initState() {
    super.initState();
    final id = widget.win.couponId;
    if (id != null && widget.win.rewardStatus == 'issued' && !couponsOff()) {
      widget.api.mine().then((r) {
        if (!mounted) return;
        final c = r.coupons.where((c) => c.id == id).firstOrNull;
        final link = r.referralOn && !referralOff() ? r.referral?.link : null;
        if (c != null) {
          setState(() {
            _coupon = c;
            _link = link;
          });
        }
      }).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    VoidCallback? leave(VoidCallback? go) => go == null
        ? null
        : () {
            Navigator.of(context).pop();
            go();
          };
    final use = leave(widget.onUse), hall = leave(widget.onHall);
    return AppSheetContent(
      title: t('جائزة البطل', 'The champion\'s prize'),
      footer: WinnerSheetActions.any(widget.win, use, hall)
          ? WinnerSheetActions(win: widget.win, coupon: _coupon, onUse: use, onHall: hall)
          : null,
      children: [WinnerSheetBody(win: widget.win, coupon: _coupon, inviteLink: _link)],
    );
  }
}

/// The sheet's pinned buttons (`.k-df`): the orange "Invite friends" (a locked coupon) or "Use it", and the hall.
class WinnerSheetActions extends StatelessWidget {
  const WinnerSheetActions({super.key, required this.win, this.coupon, this.onUse, this.onHall});

  final HomeChampion win;
  final Coupon? coupon;
  final VoidCallback? onUse, onHall;

  static bool _issued(HomeChampion w) => w.rewardStatus == 'issued' && !couponsOff();
  static bool any(HomeChampion w, VoidCallback? use, VoidCallback? hall) => hall != null || (use != null && _issued(w));

  @override
  Widget build(BuildContext context) {
    final locked = coupon?.status == 'locked';
    final use = _issued(win) && onUse != null
        ? AppButton.hot(
            key: const ValueKey('champions.winner.use'),
            label: locked ? t('ادعُ أصدقاءك', 'Invite friends') : t('استخدمها', 'Use it'),
            glyph: locked ? 'share' : 'gift',
            expand: true,
            onPressed: onUse,
          )
        : null;
    final hall = onHall == null
        ? null
        : AppButton.ghost(
            key: const ValueKey('champions.winner.hall'),
            label: t('لوحة الأبطال', 'Hall of Champions'),
            expand: use == null,
            onPressed: onHall,
          );
    if (use == null || hall == null) return use ?? hall ?? const SizedBox.shrink();
    return Row(children: [Expanded(child: use), const SizedBox(width: AppSpace.sm), Flexible(child: hall)]);
  }
}

/// Stu2Games `sheet-win`: the crowned owl, the headline, the coupon ticket, then what opens it and my invite link.
class WinnerSheetBody extends StatelessWidget {
  const WinnerSheetBody({super.key, required this.win, this.coupon, this.inviteLink, this.burst = true});

  final HomeChampion win;
  final Coupon? coupon;

  /// My invite link, shown while the coupon waits for friends.
  final String? inviteLink;
  final bool burst;

  static const double _owl = 120;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final issued = win.rewardStatus == 'issued' && !couponsOff();
    final pending = win.rewardStatus == 'pending';
    final k = coupon;
    final waits = issued && k != null && k.hasUnlock && k.status == 'locked';
    final need = k?.unlockNeed ?? 0;
    final have = (k?.unlockHave ?? 0).clamp(0, need);
    return Column(key: const ValueKey('champions.winner'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Center(
        child: SizedBox(
          width: _owl * 1.8,
          height: _owl * 1.15,
          child: Stack(alignment: Alignment.center, children: [
            if (burst) const Positioned.fill(child: WinnerBurst()),
            const AppPopIn(child: GamesOwl(equipped: {'hat': 'crown', 'outfit': 'scarf'}, width: _owl, accent: AppAccent.pink)),
          ]),
        ),
      ),
      AppSpace.gapMd,
      Semantics(
        header: true,
        liveRegion: true,
        child: Text(winnerHeadline(win),
            textAlign: TextAlign.center, style: StuHomeType.cardTitle(context).copyWith(fontSize: 22, color: c.textDark)),
      ),
      AppSpace.gapXs,
      Text(winnerScopeLine(win), textAlign: TextAlign.center, style: AppType.meta(context)),
      if (issued) ...[AppSpace.gapMd, _PrizeTicket(key: const ValueKey('champions.winner.coupon'), coupon: k)],
      if (waits) ...[
        AppSpace.gapMd,
        Text(
          t('ادعُ ${countText(need, ar1: 'صديقًا واحدًا', ar2: 'صديقين', arFew: '{n} أصدقاء', arMany: '{n} صديقًا', en1: '', en: '')} لتفتحها',
              'Invite $need friends to unlock it'),
          style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700),
        ),
        AppSpace.gapSm,
        AppProgressBar(value: need <= 0 ? 1 : have / need),
        AppSpace.gapSm,
        Text(unlockProgressText(have, need), style: AppType.meta(context)),
        if (inviteLink != null) ...[AppSpace.gapMd, GmCodeBox(text: inviteLink!, small: true)],
      ] else if (pending) ...[
        AppSpace.gapMd,
        Text(t('مكافأتك قيد المراجعة، وتصلك عند اعتمادها.', 'Your reward is being checked; it reaches you once approved.'),
            textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
      ],
    ]);
  }
}

/// `.gm-coupon`: the dashed sun ticket, the value on the stub at the start, then what it is for and its state.
class _PrizeTicket extends StatelessWidget {
  const _PrizeTicket({super.key, this.coupon});

  final Coupon? coupon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    final k = coupon;
    final locked = k?.status == 'locked';
    final end = k == null ? null : (locked ? k.unlockDeadline : k.expiresAt);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: CustomPaint(
        foregroundPainter: GmDashed(color: sun.color, radius: AppRadius.tile, width: AppBorder.focus),
        child: ColoredBox(
          color: Color.lerp(c.cardBg, sun.tint, .5)!,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                constraints: const BoxConstraints(minWidth: 110),
                padding: const EdgeInsets.all(AppSpace.md),
                decoration: BoxDecoration(gradient: gmGradient(context, sun)),
                child: k == null
                    ? Center(child: KitLineIcon('gift', size: AppIconSize.xl, color: sun.ink))
                    : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(appDigits(k.stubValue), maxLines: 1, style: AppType.figureLarge(context).copyWith(fontSize: 30, fontWeight: FontWeight.w700, color: sun.ink)),
                        Text(k.stubWord, style: AppType.meta(context).copyWith(color: sun.ink)),
                      ]),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(k == null || (k.courseIds ?? const []).isNotEmpty ? t('قسيمة خصم في مكافآتي', 'A discount coupon in My rewards') : t('قسيمة على أي دورة', 'A coupon for any course'),
                        style: AppType.row(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                    if (end != null) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Text(t('صالحة حتى ${AppTime.date(end)}', 'Valid until ${AppTime.date(end)}'), style: AppType.meta(context)),
                    ],
                    if (locked) ...[
                      const SizedBox(height: AppSpace.xxs),
                      GmTag(text: t('مقفلة', 'Locked'), glyph: 'lock', tone: sun),
                    ],
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One burst of gold, sage and primary particles (at most 24), once; nothing under Reduce motion.
class WinnerBurst extends StatelessWidget {
  const WinnerBurst({super.key});

  @override
  Widget build(BuildContext context) {
    if (appMotionOff(context)) return const SizedBox.shrink();
    final c = context.colors;
    final colors = [appToneColor(context, AppTone.gold), c.success, c.primary];
    return RepaintBoundary(
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: AppMotion.of(context).slow * 3,
          builder: (context, v, _) => v >= 1 ? const SizedBox.shrink() : CustomPaint(painter: WinnerBurstPainter(t: v, colors: colors)),
        ),
      ),
    );
  }
}

class WinnerBurstPainter extends CustomPainter {
  WinnerBurstPainter({required this.t, required this.colors});

  static const int particles = 24;

  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final reach = size.shortestSide / 2;
    final ease = Curves.easeOutCubic.transform(t);
    final paint = Paint();
    for (var i = 0; i < particles; i++) {
      final a = (i / particles) * 2 * math.pi + (i.isEven ? 0.12 : -0.12);
      final d = reach * (0.45 + 0.55 * ease) * (i % 3 == 0 ? 1 : 0.8);
      final r = (1 - t) * (i % 2 == 0 ? 4.0 : 3.0);
      paint.color = colors[i % colors.length].withValues(alpha: (1 - t).clamp(0.0, 1.0));
      canvas.drawCircle(centre + Offset(math.cos(a) * d, math.sin(a) * d), r, paint);
    }
  }

  @override
  bool shouldRepaint(WinnerBurstPainter old) => old.t != t || old.colors != colors;
}

/// The student home's champion line (my newest win, from GET /me/home): trophy · "Champion of the day" · the board
/// and the day · chevron → [onOpen]. The first time a win is drawn on this device it opens the winner sheet
/// ([autoShow]; off in the layout tests).
class HomeChampionLine extends StatefulWidget {
  const HomeChampionLine({super.key, required this.win, this.onOpen, this.onUse, this.autoShow = true});

  final HomeChampion win;
  final VoidCallback? onOpen, onUse;
  final bool autoShow;

  @override
  State<HomeChampionLine> createState() => _HomeChampionLineState();
}

class _HomeChampionLineState extends State<HomeChampionLine> {
  @override
  void initState() {
    super.initState();
    if (widget.autoShow) _maybeShow();
  }

  @override
  void didUpdateWidget(HomeChampionLine old) {
    super.didUpdateWidget(old);
    if (widget.autoShow && old.win.championId != widget.win.championId) _maybeShow();
  }

  Future<void> _maybeShow() async {
    final id = widget.win.championId;
    if (await WinnerSeen.has(id)) return;
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      // the trophy first (once per win), then the sheet with the reward
      final w = widget.win;
      WinnerSeen.mark(w.championId);
      showWinTrophy(
        context,
        theme: AgeTheme.of(context, band: w.scope.scope == 'age' ? w.scope.key : null),
        headline: winnerHeadline(w),
        line: winnerScopeLine(w),
        onContinue: () {
          final ctx = navigatorKey.currentContext;
          if (ctx != null && ctx.mounted) showWinnerSheet(ctx, w, onUse: widget.onUse, onHall: widget.onOpen);
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.win;
    final c = context.colors;
    final gold = AppBlockColors.of(context, AppBlockTone.gold);
    return Semantics(
      button: true,
      label: '${winnerHeadline(w)}, ${winnerScopeLine(w)}',
      excludeSemantics: true,
      child: AppCard(
        key: const ValueKey('home.champion'),
        onTap: widget.onOpen,
        child: Row(children: [
          Container(
            width: AppTouch.min,
            height: AppTouch.min,
            decoration: BoxDecoration(color: gold.surface, shape: BoxShape.circle),
            child: Icon(Icons.emoji_events_rounded, color: appToneColor(context, AppTone.gold)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(championTitle(w), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
              Text(winnerScopeLine(w), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          Icon(Icons.chevron_right_rounded, color: c.textLight),
        ]),
      ),
    );
  }
}
