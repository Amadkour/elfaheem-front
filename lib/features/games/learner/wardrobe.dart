// lib/features/games/learner/wardrobe.dart — coins and the wardrobe (Games v4 T73, kill switch `games.cosmetics`).
//
//   CoinsPill       the learner's coins as a gold pill (reusable: the games home, a result sheet); the number counts
//                   down when coins are spent and a "-N" floats up (parked under Reduce motion).
//   WardrobePage    the stateful screen: GET /games/cosmetics, buy (coins only, with a confirm), equip / unequip
//                   (PUT /me/games/profile {equipped}); `showWardrobe(context, api:, ageBand:)` pushes it.
//   WardrobeView    plain values (test/ui/wardrobe_test.dart, the goldens): the character previewed live with the
//                   idle motion, tabs by slot (hat / outfit / vehicle / trail), item cards: owned, price in coins, or
//                   locked with its unlock rule. A tap on a card tries the item on the character; the one button of a
//                   card buys or equips. The character always wears the TRY-ON first, then what is equipped.
//
//   WardrobeShowroom  the `vehicle` tab (v5 G2): a car showroom instead of a grid. One large car on a turntable under
//                   two spotlights, the same rear view the road shows (bases/runner_art.dart), with the learner at the
//                   wheel; swipe, the two arrows, the arrow keys or the thumbnails browse; under it the name, the state
//                   (driving it / in the garage / price / locked with its rule) and ONE kit button (drive, buy). The
//                   first car is the free city car: driving it means no vehicle is equipped.
//
// What is equipped is handed to RunnerGarage, so Car Race and Space Rocket draw it in the next round.
//
// Never real money: a price is coins earned by playing. Calm / sacred rounds ignore the wardrobe on purpose
// (GameCharacter draws the default look there); this screen is not a sacred round.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/features/games/bases/runner_art.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show appMotionOff;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/games/learner/games_kit.dart';
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_character.dart';
import 'package:flutter_education_app/features/games/games_api.dart' show gamesErrorText;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// The fixed width of the wardrobe's stage column on a wide screen.
const double _kStageW = 320;

const kGamesCosmeticsKey = 'games.cosmetics';
bool gamesCosmeticsOff() => AppConfig.disableList.contains(kGamesCosmeticsKey);

const kWardrobeSlots = ['hat', 'outfit', 'vehicle', 'trail'];

String slotName(String slot) => switch (slot) {
      'hat' => t('قبعات', 'Hats'),
      'outfit' => t('ملابس', 'Outfits'),
      'vehicle' => t('مركبات', 'Rides'),
      'trail' => t('أثر', 'Trails'),
      _ => slot,
    };

IconData slotIcon(String slot) => switch (slot) {
      'hat' => Icons.emoji_events_rounded,
      'outfit' => Icons.checkroom_rounded,
      'vehicle' => Icons.rocket_launch_rounded,
      'trail' => Icons.auto_awesome_rounded,
      _ => Icons.star_rounded,
    };

/// The tab's line glyph (the design's hat, shirt, rocket and sparkle).
String slotGlyph(String slot) => switch (slot) { 'hat' => 'learn', 'outfit' => 'shirt', 'vehicle' => 'rocket', _ => 'sparkle' };

/// An item's own glyph and accent, from its key: a crown is a crown, a helmet the rocket, else the slot's.
(String, KitTone) cosmeticGlyph(BuildContext context, V4CosmeticItem i) {
  final kit = context.colors.kit;
  final k = i.key.toLowerCase();
  final glyph = k.contains('crown')
      ? 'crown'
      : k.contains('helmet') || k.contains('racer') || k.contains('rocket') || k.contains('astro')
          ? 'rocket'
          : k.contains('star')
              ? 'star'
              : k.contains('comet') || k.contains('bolt')
                  ? 'bolt'
                  : slotGlyph(i.slot);
  final tone = switch (glyph) {
    'crown' || 'star' => kit.accent(AppAccent.sun),
    'rocket' => kit.accent(AppAccent.pink),
    'shirt' => kit.accent(AppAccent.sky),
    'bolt' => kit.accent(AppAccent.mint),
    _ => kit.accent(AppAccent.grape),
  };
  return (glyph, tone);
}

String cosmeticName(V4CosmeticItem i) => t(i.nameAr.isEmpty ? i.nameEn : i.nameAr, i.nameEn.isEmpty ? i.nameAr : i.nameEn);

/// The unlock rule in words (no plural nouns: the figures stand beside a label).
String unlockText(Map<String, dynamic> lock) {
  final have = lock['have'] is num ? (lock['have'] as num).toInt() : 0;
  final count = lock['count'] is num ? (lock['count'] as num).toInt() : 0;
  return switch ('${lock['type']}') {
    'stars' => t('النجوم: ${appNumber(have)} / ${appNumber(count)}', 'Stars: $have / $count'),
    'levels' => t('مستويات بنجمة: ${appNumber(have)} / ${appNumber(count)}', 'Levels with a star: $have / $count'),
    'champion' => t('يفتح بالفوز ببطولة', 'Win a championship once'),
    _ => t('مقفل', 'Locked'),
  };
}

// ---------------------------------------------------------------------------------------------------------------------
// coins pill

/// The gold coins pill. [coins] changing downwards counts down and floats "-N"; upwards it counts up.
class CoinsPill extends StatefulWidget {
  const CoinsPill({super.key, required this.coins, this.theme});
  final int coins;

  /// Null = the surrounding [AgeThemeScope].
  final AgeTheme? theme;

  @override
  State<CoinsPill> createState() => _CoinsPillState();
}

class _CoinsPillState extends State<CoinsPill> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late int _from = widget.coins;
  int _delta = 0;

  @override
  void didUpdateWidget(CoinsPill old) {
    super.didUpdateWidget(old);
    if (old.coins != widget.coins) {
      _from = old.coins;
      _delta = widget.coins - old.coins;
      if (appMotionOff(context)) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final age = widget.theme ?? AgeThemeScope.of(context);
    final gold = age.palette.gold;
    return Semantics(
      label: t('${appNumber(widget.coins)} عملة', '${widget.coins} coins'),
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final k = Curves.easeOutCubic.transform(_c.value);
          final shown = (_delta == 0 || _c.value >= 1) ? widget.coins : (_from + (_delta * k)).round();
          final float = _delta < 0 && _c.value > 0 && _c.value < 1;
          return Stack(clipBehavior: Clip.none, alignment: AlignmentDirectional.center, children: [
            Container(
              key: const ValueKey('games.coins'),
              constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              decoration: BoxDecoration(
                color: Color.alphaBlend(gold.withValues(alpha: 0.22), c.cardBg),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: gold, width: age.age == GameAge.kids ? AppBorder.strong : AppBorder.hairline),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Transform.scale(
                  scale: float ? 1 + 0.25 * (1 - (2 * _c.value - 1).abs()) : 1,
                  child: Icon(Icons.monetization_on_rounded, color: gold, size: AppIconSize.md),
                ),
                const SizedBox(width: AppSpace.xs),
                Text(appNumber(shown), style: AppType.figure(context)),
              ]),
            ),
            if (float)
              PositionedDirectional(
                top: -AppSpace.md - AppSpace.sm * _c.value,
                end: AppSpace.xs,
                child: Opacity(
                  opacity: (1 - _c.value).clamp(0.0, 1.0),
                  child: Text(appDigits('$_delta'), style: AppType.bodyStrong(context).copyWith(color: age.palette.accent), textDirection: TextDirection.ltr),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// the screen

Future<void> showWardrobe(BuildContext context, {GamesV4Api? api, String? ageBand}) => Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/games/wardrobe'),
      builder: (_) => WardrobePage(api: api, ageBand: ageBand),
    ));

class WardrobePage extends StatefulWidget {
  const WardrobePage({super.key, this.api, this.ageBand});
  final GamesV4Api? api;
  final String? ageBand;

  @override
  State<WardrobePage> createState() => _WardrobePageState();
}

class _WardrobePageState extends State<WardrobePage> {
  late final GamesV4Api _api = widget.api ?? GamesV4Api();
  V4Cosmetics? _data;
  Map<String, String?> _equipped = {};
  String? _ageBand;
  String? _error;
  bool _busy = false;
  int _tab = 0;
  final Map<String, String> _tryOn = {};

  @override
  void initState() {
    super.initState();
    _ageBand = widget.ageBand;
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _api.cosmetics();
      V4Profile? p;
      if (_ageBand == null || _data == null) {
        try {
          p = await _api.profile();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
        _ageBand ??= p?.ageBand;
        _equipped = {for (final i in d.items) if (i.equipped) i.slot: i.key};
      });
      RunnerGarage.instance.remember(_equipped);
    } catch (e) {
      if (mounted) setState(() => _error = gamesErrorText(e));
    }
  }

  Future<void> _buy(V4CosmeticItem i) async {
    if (_busy) return;
    final ok = await appConfirm(context,
        message: t('تشتري «${cosmeticName(i)}» مقابل ${appNumber(i.priceCoins)} عملة؟', 'Buy “${cosmeticName(i)}” for ${i.priceCoins} coins?'),
        confirmLabel: t('اشترِ', 'Buy'));
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await _api.buy(i.key);
      if (!mounted) return;
      await _equip(i, bought: r.coins);
      if (mounted) showAppNotice(t('أصبح لك «${cosmeticName(i)}»', 'You got “${cosmeticName(i)}”'));
    } catch (e) {
      if (!mounted) return;
      showAppNotice(_buyError(e), error: true);
      _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _buyError(Object e) {
    final code = _code(e);
    return switch (code) {
      'not_enough_coins' => t('عملاتك لا تكفي بعد', 'Not enough coins yet'),
      'cosmetic_locked' => t('هذا العنصر ما زال مقفلًا', 'This item is still locked'),
      'cosmetic_owned' => t('تملكه بالفعل', 'You already own it'),
      _ => gamesErrorText(e),
    };
  }

  String _code(Object e) {
    try {
      return '${(e as dynamic).code ?? ''}';
    } catch (_) {
      return '';
    }
  }

  /// Takes everything off (the stage's "Take all off").
  Future<void> _takeOffAll() async {
    final d = _data;
    if (d == null || _busy) return;
    setState(() {
      _busy = true;
      _data = V4Cosmetics(coins: d.coins, items: [for (final x in d.items) V4CosmeticItem({...x.raw, 'equipped': false})]);
      _equipped = {};
      _tryOn.clear();
    });
    RunnerGarage.instance.remember(const {});
    try {
      await _api.saveProfile(equipped: {for (final s in kWardrobeSlots) s: null});
    } catch (e) {
      if (mounted) {
        showAppNotice(gamesErrorText(e), error: true);
        _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Wear [i] (or take it off when it is already worn).
  Future<void> _equip(V4CosmeticItem i, {int? bought}) async {
    final d = _data;
    if (d == null) return;
    final wearing = _equipped[i.slot] == i.key && bought == null;
    final next = {..._equipped};
    if (wearing) {
      next.remove(i.slot);
    } else {
      next[i.slot] = i.key;
    }
    setState(() {
      _busy = true;
      _data = V4Cosmetics(coins: bought ?? d.coins, items: [
        for (final x in d.items)
          V4CosmeticItem({
            ...x.raw,
            if (x.key == i.key && bought != null) 'owned': true,
            'equipped': next[x.slot] == x.key,
          }),
      ]);
      _equipped = next;
      _tryOn.remove(i.slot);
    });
    // the road draws it from the next round on
    RunnerGarage.instance.remember(next);
    try {
      await _api.saveProfile(equipped: {for (final s in kWardrobeSlots) s: next[s]});
    } catch (e) {
      if (mounted) {
        showAppNotice(gamesErrorText(e), error: true);
        _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final theme = AgeTheme.of(context, band: _ageBand);
    final Widget body;
    if (d == null) {
      body = _error == null
          ? const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 4, padding: EdgeInsets.zero))
          : AppErrorState(message: _error, onRetry: _load);
    } else {
      body = AgeThemeScope(
        theme: theme,
        child: WardrobeView(
          coins: d.coins,
          items: d.items,
          equipped: _equipped,
          tab: _tab,
          tryOn: _tryOn,
          busy: _busy,
          theme: theme,
          onTab: (v) => setState(() => _tab = v),
          onTry: (i) => setState(() => _tryOn[i.slot] = i.key),
          onBuy: _buy,
          onEquip: _equip,
          onTakeOffAll: _takeOffAll,
        ),
      );
    }
    return SdArea(area: AppArea.games, child: BasePage(
      key: const ValueKey(kGamesCosmeticsKey),
      width: AppWidth.wide,
      appBar: ScreenAppBar(title: t('خزانتي', 'My wardrobe'), helpPageId: 'games.wardrobe'),
      child: SafeArea(top: false, child: body),
    ));
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// plain values

/// The wardrobe with plain values (Stu2Games "خزانتي"): the hero with the coins; then `.gm-wg`, the stage card (the
/// owl wearing the try-on, then what is worn) in a 320 column and the items card (slot tabs, the item tiles) beside it
/// (a phone stacks them). The `vehicle` tab is the car showroom inside the items card.
class WardrobeView extends StatelessWidget {
  const WardrobeView({
    super.key,
    required this.coins,
    required this.items,
    required this.equipped,
    required this.theme,
    this.tab = 0,
    this.tryOn = const {},
    this.busy = false,
    this.onTab,
    this.onTry,
    this.onBuy,
    this.onEquip,
    this.onTakeOffAll,
  });

  final int coins;
  final List<V4CosmeticItem> items;

  /// slot → the worn key.
  final Map<String, String?> equipped;
  final AgeTheme theme;
  final int tab;

  /// slot → a key tried on (shown on the character, not saved).
  final Map<String, String> tryOn;
  final bool busy;
  final ValueChanged<int>? onTab;
  final ValueChanged<V4CosmeticItem>? onTry, onBuy, onEquip;

  /// "Take everything off" on the stage (null: hidden).
  final VoidCallback? onTakeOffAll;

  @override
  Widget build(BuildContext context) {
    final slot = kWardrobeSlots[tab.clamp(0, kWardrobeSlots.length - 1)];
    final shown = [for (final i in items) if (i.slot == slot) i];
    final worn = {...equipped, ...tryOn};
    final kit = context.colors.kit;
    final pill = GmHeroPill(
      key: const ValueKey('games.wardrobe.coins'),
      glyph: 'coin',
      tone: kit.accent(AppAccent.sun),
      tall: true,
      text: countText(coins, ar1: 'عملة واحدة', ar2: 'عملتان', arFew: '{n} عملات', arMany: '{n} عملة', en1: '1 coin', en: '{n} coins'),
    );
    // the coins at the hero's end; under the text on a phone (`.gm-hrow` wraps)
    final narrow = gmPhone(context);
    final hero = AppHero(
      title: t('خزانتي', 'My wardrobe'),
      subtitle: t('زيّن شخصيتك بعملاتك.', 'Dress up your character with your coins.'),
      wipe: false,
      headAction: narrow ? null : pill,
      belowTitle: narrow
          ? Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Align(alignment: AlignmentDirectional.centerStart, child: pill),
            )
          : null,
    );
    final tabs = AppTabs(
      items: [for (final s in kWardrobeSlots) AppTabItem(slotName(s), glyph: slotGlyph(s))],
      index: tab,
      expand: narrow,
      hug: !narrow,
      onChanged: (v) => onTab?.call(v),
    );
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 900;
      final phone = gmPhone(context);
      final gap = phone ? StuHome.gapPhone : StuHome.gapWide;
      if (slot == 'vehicle') {
        return SdHeroList(hero: hero, width: AppWidth.wide, children: [
          GmCard(
            child: WardrobeShowroom(
              items: shown,
              equipped: equipped,
              coins: coins,
              busy: busy,
              theme: theme,
              wide: wide,
              gutter: 0,
              embedded: true,
              tabs: tabs,
              onBuy: onBuy,
              onEquip: onEquip,
            ),
          ),
        ]);
      }
      // the tile that carries the action: the one tried on in this slot, else the one worn
      final focus = tryOn[slot] ?? equipped[slot];
      Widget grid(double width) {
        if (shown.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: AppSpace.lg),
            child: AppEmpty(icon: slotIcon(slot), title: t('لا شيء هنا بعد', 'Nothing here yet')),
          );
        }
        // `.gm-wgrid`: 4 columns 12 apart; a phone 3 columns 8 apart (2 on the narrowest)
        final cols = width >= 520 ? 4 : (width >= 300 ? 3 : 2);
        final g = phone ? AppSpace.xs : AppSpace.sm;
        final w = (width - g * (cols - 1)) / cols;
        final pick = shown.where((i) => i.key == focus).firstOrNull;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (var r = 0; r < shown.length; r += cols) ...[
            if (r > 0) SizedBox(height: g),
            // the tiles of a row are as tall as the tallest
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (k, i) in shown.skip(r).take(cols).indexed) ...[
                  if (k > 0) SizedBox(width: g),
                  SizedBox(
                    width: w,
                    child: _ItemCard(
                      item: i,
                      worn: equipped[i.slot] == i.key, other: tryOn[i.slot] != null && tryOn[i.slot] != i.key,
                      tried: tryOn[i.slot] == i.key,
                      coins: coins,
                      onTry: () => onTry?.call(i),
                    ),
                  ),
                ],
              ]),
            ),
          ],
          if (pick != null)
            _PickRow(
              item: pick,
              worn: equipped[slot] == pick.key,
              coins: coins,
              busy: busy,
              onBuy: () => onBuy?.call(pick),
              onEquip: () => onEquip?.call(pick),
            ),
        ]);
      }

      final stage = _Stage(items: items, worn: worn, equipped: equipped, onTakeOffAll: onTakeOffAll);
      final itemsCard = GmCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          tabs,
          const SizedBox(height: AppSpace.md),
          LayoutBuilder(builder: (context, b) => grid(b.maxWidth)),
        ]),
      );
      return SdHeroList(hero: hero, width: AppWidth.wide, children: [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: _kStageW, child: stage),
            SizedBox(width: gap),
            Expanded(child: itemsCard),
          ])
        else ...[stage, SizedBox(height: gap), itemsCard],
      ]);
    });
  }
}

/// `.gm-stage`: the owl on a soft sky-tinted round light with a floor shadow, then "Your character", what it wears and
/// "Take all off".
class _Stage extends StatelessWidget {
  const _Stage({required this.items, required this.worn, required this.equipped, this.onTakeOffAll});
  final List<V4CosmeticItem> items;
  final Map<String, String?> worn, equipped;
  final VoidCallback? onTakeOffAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sky = c.kit.accent(AppAccent.sky);
    const owlW = 190.0;
    const h = owlW * 132 / 120 + 2 * AppSpace.md;
    final names = [
      for (final s in kWardrobeSlots)
        for (final i in items)
          if (worn[s] == i.key && i.slot == s) cosmeticName(i),
    ];
    final anyWorn = equipped.values.any((v) => v != null);
    return GmCard(
      key: const ValueKey('games.wardrobe.stage'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          label: t('معاينة الشخصية', 'Character preview'),
          child: Container(
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.cardWide),
              gradient: RadialGradient(
                  center: const Alignment(0, .4), radius: .9, stops: const [0, .6, 1], colors: [c.cardBg, Color.lerp(c.cardBg, sky.tint, .6)!, sky.tint]),
            ),
            child: Stack(alignment: Alignment.center, children: [
              // the floor
              Positioned(
                bottom: AppSpace.lg - AppSpace.hair,
                child: Container(
                  width: 160,
                  height: 18,
                  decoration: ShapeDecoration(shape: const OvalBorder(), color: c.kit.deep.withValues(alpha: .1)),
                ),
              ),
              GamesOwl(equipped: worn, width: owlW),
            ]),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(t('شخصيتك', 'Your character'),
            textAlign: TextAlign.center, style: StuHomeType.tileTitle(context).copyWith(color: c.textDark)),
        const SizedBox(height: AppSpace.hair),
        Text(
          names.isEmpty ? t('لا تلبس شيئاً الآن', 'Wearing nothing now') : t(names.join('، '), names.join(', ')),
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context),
        ),
        if (anyWorn && onTakeOffAll != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(
              key: const ValueKey('games.wardrobe.takeOffAll'),
              label: t('انزع الكل', 'Take all off'),
              onPressed: onTakeOffAll,
            ),
          ),
      ]),
    );
  }
}

/// `.gm-wi`: the item's glyph in a 64 box (50 on a phone), its name and its state (have it, wearing it, the price,
/// or what unlocks it). A tap tries it on; the action is the row under the grid ([_PickRow]).
class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.worn,
    required this.tried,
    this.other = false,
    required this.coins,
    this.onTry,
  });
  final V4CosmeticItem item;
  final bool worn, tried;

  /// Another piece of this slot is on the owl now: this one, worn or not, is not the picked tile.
  final bool other;
  final int coins;
  final VoidCallback? onTry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final grape = kit.accent(AppAccent.grape);
    final lock = item.locked;
    final locked = lock != null && !item.owned;
    final on = tried || (worn && !other);
    final phone = gmPhone(context);
    final box = phone ? 50.0 : 64.0;
    final (glyph, tone) = cosmeticGlyph(context, item);
    final radius = BorderRadius.circular(AppRadius.cardWide - AppSpace.xxs);
    return Semantics(
      label: '${cosmeticName(item)}. ${item.owned ? (worn ? t('ترتديه', 'Worn') : t('تملكه', 'Owned')) : locked ? unlockText(lock) : t('${appNumber(item.priceCoins)} عملة', '${item.priceCoins} coins')}',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: on ? [BoxShadow(color: grape.color.withValues(alpha: 0.14), spreadRadius: AppSpace.xxs)] : null,
        ),
        child: Material(
          color: on ? Color.lerp(c.cardBg, grape.tint, .25)! : (locked ? kit.well : c.cardBg),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: on ? grape.color : c.divider, width: AppBorder.focus),
          ),
          child: InkWell(
            key: ValueKey('games.wardrobe.item.${item.key}'),
            borderRadius: radius,
            onTap: locked ? null : onTry,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.sm + AppSpace.hair, AppSpace.xs, AppSpace.xs + AppSpace.hair),
              child: Column(crossAxisAlignment: CrossAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                GmGlyphBox(glyph: glyph, tone: tone, size: box, radius: phone ? AppRadius.nav : AppRadius.cardWide - AppSpace.xxs, off: locked),
                const SizedBox(height: AppSpace.xs),
                Text(cosmeticName(item),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: locked ? c.textMedium : c.textDark, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpace.hair),
                _Status(item: item, worn: worn, locked: locked, coins: coins),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The picked tile's one action (wear / take off / buy), under the grid.
class _PickRow extends StatelessWidget {
  const _PickRow({required this.item, required this.worn, required this.coins, required this.busy, this.onBuy, this.onEquip});
  final V4CosmeticItem item;
  final bool worn, busy;
  final int coins;
  final VoidCallback? onBuy, onEquip;

  @override
  Widget build(BuildContext context) {
    final Widget action;
    if (item.owned) {
      action = AppButton(
        key: ValueKey('games.wardrobe.equip.${item.key}'),
        label: worn ? t('إزالة', 'Take off') : t('ارتدِ', 'Wear'),
        variant: worn ? AppButtonVariant.link : AppButtonVariant.primary,
        size: AppButtonSize.sm,
        onPressed: busy ? null : onEquip,
      );
    } else if (item.locked == null) {
      action = AppButton(
        key: ValueKey('games.wardrobe.buy.${item.key}'),
        label: t('اشترِ', 'Buy'),
        glyph: 'coin',
        variant: AppButtonVariant.hot,
        size: AppButtonSize.sm,
        onPressed: busy || coins < item.priceCoins ? null : onBuy,
      );
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: Row(children: [
        Expanded(
          child: Text(cosmeticName(item),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: context.colors.textMedium)),
        ),
        const SizedBox(width: AppSpace.xs),
        action,
      ]),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.item, required this.worn, required this.locked, required this.coins});
  final V4CosmeticItem item;
  final bool worn, locked;
  final int coins;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    TextStyle tone(Color color) => AppType.meta(context).copyWith(color: color, fontWeight: FontWeight.w700);
    Text line(String s, Color color) => Text(s, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: tone(color));
    if (item.owned) {
      return worn ? line(t('تلبسه الآن', 'Wearing it'), kit.accent(AppAccent.grape).ink) : line(t('عندك', 'You have it'), kit.accent(AppAccent.mint).ink);
    }
    if (locked) return line(unlockText(item.locked!), kit.warmTone.ink);
    if (coins < item.priceCoins) {
      final need = item.priceCoins - coins;
      return line(t('تحتاج ${appNumber(need)} أخرى', 'Need $need more'), c.textMedium);
    }
    return line(
        countText(item.priceCoins, ar1: 'عملة واحدة', ar2: 'عملتان', arFew: '{n} عملات', arMany: '{n} عملة', en1: '1 coin', en: '{n} coins'),
        kit.accent(AppAccent.sun).ink);
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// the car showroom (the `vehicle` tab)

/// The vehicles as a showroom. Plain values; the page it sits on owns the buying and the equipping.
class WardrobeShowroom extends StatefulWidget {
  const WardrobeShowroom({
    super.key,
    required this.items,
    required this.equipped,
    required this.coins,
    required this.theme,
    required this.tabs,
    this.busy = false,
    this.wide = false,
    this.gutter = AppSpace.md,
    this.height = double.infinity,
    this.embedded = false,
    this.onBuy,
    this.onEquip,
  });

  /// The `vehicle` items, in the server's order. The free city car is added in front.
  final List<V4CosmeticItem> items;

  /// slot → the worn key (the driver wears the hat and the outfit).
  final Map<String, String?> equipped;
  final int coins;
  final AgeTheme theme;

  /// The slot tabs of the wardrobe (the showroom lays them out with its own parts).
  final Widget tabs;
  final bool busy, wide;
  final double gutter, height;

  /// Inside the wardrobe's items card (a scrolling page): no list of its own, the tabs on top.
  final bool embedded;

  /// [onEquip] with the worn vehicle takes it off (= back to the city car).
  final ValueChanged<V4CosmeticItem>? onBuy, onEquip;

  @override
  State<WardrobeShowroom> createState() => _WardrobeShowroomState();
}

class _WardrobeShowroomState extends State<WardrobeShowroom> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  late final PageController _pages = PageController(initialPage: _index);
  final Map<String, ui.Picture> _pictures = {};
  late int _index = _wornIndex();

  /// null = the city car.
  List<V4CosmeticItem?> get _cars => [null, ...widget.items];
  String? get _wornKey {
    final k = widget.equipped['vehicle'];
    return k == null || k.isEmpty ? null : k;
  }

  int _wornIndex() {
    final i = widget.items.indexWhere((e) => e.key == _wornKey);
    return i < 0 ? 0 : i + 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _spin, rest: 0);
  }

  @override
  void didUpdateWidget(WardrobeShowroom old) {
    super.didUpdateWidget(old);
    // another hat or outfit, another age: the driver and the paint change
    if (old.theme != widget.theme || old.equipped['hat'] != widget.equipped['hat'] || old.equipped['outfit'] != widget.equipped['outfit']) {
      _dropPictures();
    }
    if (_index >= _cars.length) _index = _cars.length - 1;
  }

  void _dropPictures() {
    for (final p in _pictures.values) {
      p.dispose();
    }
    _pictures.clear();
  }

  @override
  void dispose() {
    _spin.dispose();
    _pages.dispose();
    _dropPictures();
    super.dispose();
  }

  /// The rear view of [car] with the learner at the wheel, 100 x 80, drawn once.
  ui.Picture _picture(V4CosmeticItem? car) => _pictures.putIfAbsent(car?.key ?? '', () {
        final wear = {...widget.equipped}..remove('vehicle')..remove('trail');
        final dr = ui.PictureRecorder();
        CharacterPainter(widget.theme, wear, GameMood.idle, const AlwaysStoppedAnimation<double>(0)).paint(Canvas(dr), const Size(100, 100));
        final driver = dr.endRecording();
        final r = ui.PictureRecorder();
        paintRunnerCar(Canvas(r, const Rect.fromLTWH(0, 0, 100, 80)), widget.theme.palette, runnerVehicleOf(car?.key), outline: widget.theme.outline, driver: driver);
        driver.dispose();
        return r.endRecording();
      });

  void _go(int i) {
    final next = i.clamp(0, _cars.length - 1);
    if (next == _index || !_pages.hasClients) return;
    _pages.animateToPage(next, duration: AppMotion.of(context).slow, curve: AppMotion.emphasized);
  }

  String _name(V4CosmeticItem? car) => car == null ? 'v5_game_car_classic'.tr : cosmeticName(car);
  bool _worn(V4CosmeticItem? car) => car == null ? _wornKey == null : car.key == _wornKey;
  bool _locked(V4CosmeticItem? car) => car != null && car.locked != null && !car.owned;

  @override
  Widget build(BuildContext context) {
    final cars = _cars;
    final car = cars[_index.clamp(0, cars.length - 1)];
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final finite = widget.height.isFinite;
    final stageH = widget.wide
        ? (finite ? (widget.height - AppSpace.md * 2).clamp(300.0, 520.0) : 440.0)
        : (finite && widget.height < 700 ? 230.0 : 320.0);
    final stage = CallbackShortcuts(
      bindings: {
        // the arrow keys follow the screen: the pages run right to left in Arabic
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(_index + (rtl ? 1 : -1)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(_index + (rtl ? -1 : 1)),
      },
      child: _stage(context, cars, car, stageH),
    );
    final panel = _panel(context, cars, car);
    if (widget.embedded) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        widget.tabs,
        const SizedBox(height: AppSpace.md),
        if (widget.wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 6, child: stage),
            const SizedBox(width: AppSpace.lg),
            Expanded(flex: 5, child: panel),
          ])
        else ...[stage, const SizedBox(height: AppSpace.md), panel],
      ]);
    }
    if (widget.wide) {
      return Padding(
        padding: EdgeInsets.fromLTRB(widget.gutter, AppSpace.md, widget.gutter, AppSpace.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 6, child: stage),
          const SizedBox(width: AppSpace.lg),
          Expanded(
            flex: 5,
            child: ListView(children: [widget.tabs, const SizedBox(height: AppSpace.lg), panel]),
          ),
        ]),
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(widget.gutter, AppSpace.md, widget.gutter, AppSpace.xl),
      children: [stage, const SizedBox(height: AppSpace.md), widget.tabs, const SizedBox(height: AppSpace.md), panel],
    );
  }

  Widget _stage(BuildContext context, List<V4CosmeticItem?> cars, V4CosmeticItem? car, double h) {
    final theme = widget.theme;
    final p = theme.palette;
    final kids = theme.age == GameAge.kids;
    final ink = theme.onSky;
    final arrowStyle = IconButton.styleFrom(
      backgroundColor: p.paper.withValues(alpha: 0.92),
      foregroundColor: p.ink,
      disabledBackgroundColor: p.paper.withValues(alpha: 0.35),
      disabledForegroundColor: p.ink.withValues(alpha: 0.35),
      minimumSize: const Size.square(AppTouch.min),
    );
    return Semantics(
      container: true,
      label: 'v5_game_car_preview'.tr.replaceAll('{name}', _name(car)),
      value: 'v5_game_car_of'.tr.replaceAll('{n}', appNumber(_index + 1)).replaceAll('{total}', appNumber(cars.length)),
      child: Container(
        key: const ValueKey('games.wardrobe.showroom'),
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.hero),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.skyTop, p.skyMid, p.skyBottom]),
          border: Border.all(color: p.ink.withValues(alpha: kids ? 0.5 : 0.14), width: kids ? AppBorder.strong : AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _PodiumPainter(theme, _spin)))),
          Positioned.fill(
            child: ExcludeSemantics(
              child: PageView.builder(
                key: const ValueKey('games.wardrobe.cars'),
                controller: _pages,
                itemCount: cars.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => RepaintBoundary(
                  child: CustomPaint(
                    painter: _ShowCarPainter(
                      theme: theme,
                      picture: _picture(cars[i]),
                      floats: runnerVehicleOf(cars[i]?.key) == RunnerVehicle.pod,
                      locked: _locked(cars[i]),
                      spin: _spin,
                    ),
                  ),
                ),
              ),
            ),
          ),
          PositionedDirectional(top: AppSpace.sm, start: AppSpace.sm, child: CoinsPill(coins: widget.coins, theme: theme)),
          PositionedDirectional(
            top: AppSpace.sm,
            end: AppSpace.sm,
            child: ExcludeSemantics(
              child: Text(appDigits('${_index + 1} / ${cars.length}'), textDirection: TextDirection.ltr, style: AppType.label(context).copyWith(color: ink)),
            ),
          ),
          if (_locked(car))
            Align(
              alignment: const Alignment(0, 0.1),
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: p.paper.withValues(alpha: 0.94), border: Border.all(color: p.gold, width: AppBorder.line)),
                  child: Icon(Icons.lock_rounded, color: p.ink, size: AppIconSize.xl),
                ),
              ),
            ),
          PositionedDirectional(
            start: AppSpace.xs,
            top: 0,
            bottom: 0,
            child: Center(
              child: IconButton(
                key: const ValueKey('games.wardrobe.car.prev'),
                tooltip: 'v5_game_car_prev'.tr,
                style: arrowStyle,
                onPressed: _index > 0 ? () => _go(_index - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            ),
          ),
          PositionedDirectional(
            end: AppSpace.xs,
            top: 0,
            bottom: 0,
            child: Center(
              child: IconButton(
                key: const ValueKey('games.wardrobe.car.next'),
                tooltip: 'v5_game_car_next'.tr,
                style: arrowStyle,
                onPressed: _index < cars.length - 1 ? () => _go(_index + 1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: AppSpace.sm,
            child: ExcludeSemantics(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < cars.length; i++)
                  AnimatedContainer(
                    duration: AppMotion.of(context).fast,
                    margin: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                    width: i == _index ? AppSpace.lg : AppSpace.xs,
                    height: AppSpace.xs,
                    decoration: BoxDecoration(color: ink.withValues(alpha: i == _index ? 0.95 : 0.4), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _panel(BuildContext context, List<V4CosmeticItem?> cars, V4CosmeticItem? car) {
    final c = context.colors;
    final p = widget.theme.palette;
    final worn = _worn(car);
    final locked = _locked(car);
    final owned = car == null || car.owned;
    final short = car == null ? 0 : car.priceCoins - widget.coins;

    final (IconData icon, String text, Color tone) = worn
        ? (Icons.check_circle_rounded, 'v5_game_car_driving'.tr, c.success)
        : owned
            ? (Icons.garage_rounded, 'v5_game_car_owned'.tr, c.textMedium)
            : locked
                ? (Icons.lock_rounded, unlockText(car.locked!), c.textMedium)
                : (Icons.monetization_on_rounded, appNumber(car.priceCoins), p.gold);

    Widget? action;
    if (worn) {
      action = null;
    } else if (owned) {
      // the city car: take the worn vehicle off; a bought car: wear it
      final target = car ?? widget.items.where((e) => e.key == _wornKey).firstOrNull;
      action = AppButton(
        key: ValueKey('games.wardrobe.equip.${car?.key ?? 'classic'}'),
        label: 'v5_game_car_drive'.tr,
        icon: Icons.directions_car_rounded,
        expand: true,
        onPressed: widget.busy || target == null ? null : () => widget.onEquip?.call(target),
      );
    } else if (!locked) {
      final item = car;
      action = AppButton(
        key: ValueKey('games.wardrobe.buy.${item.key}'),
        label: short <= 0 ? 'v5_game_car_buy'.tr.replaceAll('{n}', appNumber(item.priceCoins)) : 'v5_game_car_need'.tr.replaceAll('{n}', appNumber(short)),
        icon: Icons.monetization_on_rounded,
        expand: true,
        onPressed: widget.busy || short > 0 ? null : () => widget.onBuy?.call(item),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('v5_game_car_showroom'.tr, style: AppType.overline(context)),
      const SizedBox(height: AppSpace.xxs),
      Text(_name(car), key: const ValueKey('games.wardrobe.car.name'), style: AppType.headline(context), maxLines: 2, overflow: TextOverflow.ellipsis),
      const SizedBox(height: AppSpace.xs),
      Row(children: [
        Icon(icon, size: AppIconSize.md, color: tone),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text(text,
              key: const ValueKey('games.wardrobe.car.state'),
              style: AppType.bodyStrong(context).copyWith(color: worn ? c.success : c.textDark),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ),
      ]),
      if (car == null) ...[
        const SizedBox(height: AppSpace.xs),
        Text('v5_game_car_classic_d'.tr, style: AppType.meta(context)),
      ],
      if (action != null) ...[const SizedBox(height: AppSpace.md), action],
      const SizedBox(height: AppSpace.lg),
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        for (var i = 0; i < cars.length; i++)
          _CarThumb(
            key: ValueKey('games.wardrobe.item.${cars[i]?.key ?? 'classic'}'),
            name: _name(cars[i]),
            picture: _picture(cars[i]),
            theme: widget.theme,
            selected: i == _index,
            worn: _worn(cars[i]),
            locked: _locked(cars[i]),
            price: cars[i] == null || cars[i]!.owned || _locked(cars[i]) ? null : cars[i]!.priceCoins,
            onTap: () => _go(i),
          ),
      ]),
    ]);
  }
}

/// One car of the strip under the showroom: a small rear view and what it is (driving it, locked, its price).
class _CarThumb extends StatelessWidget {
  const _CarThumb({
    super.key,
    required this.name,
    required this.picture,
    required this.theme,
    required this.selected,
    required this.worn,
    required this.locked,
    required this.onTap,
    this.price,
  });
  final String name;
  final ui.Picture picture;
  final AgeTheme theme;
  final bool selected, worn, locked;
  final int? price;
  final VoidCallback onTap;

  static const double size = AppTouch.primary + AppSpace.xl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = theme.palette;
    final state = worn
        ? 'v5_game_car_driving'.tr
        : locked
            ? 'v5_game_car_locked'.tr
            : price == null
                ? 'v5_game_car_owned'.tr
                : t('${appNumber(price!)} عملة', '$price coins');
    return Semantics(
      button: true,
      selected: selected,
      label: '$name. $state',
      excludeSemantics: true,
      child: Material(
        color: Color.alphaBlend(p.skyMid.withValues(alpha: 0.35), c.cardBg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: selected ? p.accent : c.cardEdge, width: selected ? AppBorder.focus : AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xs, AppSpace.xs, AppSpace.md),
                  child: CustomPaint(painter: _ThumbPainter(picture, locked ? p.ink : null)),
                ),
              ),
              PositionedDirectional(
                end: AppSpace.xxs,
                bottom: AppSpace.xxs,
                child: worn
                    ? Icon(Icons.check_circle_rounded, size: AppIconSize.md, color: c.success)
                    : locked
                        ? Icon(Icons.lock_rounded, size: AppIconSize.sm, color: c.textMedium)
                        : price == null
                            ? const SizedBox.shrink()
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.monetization_on_rounded, size: AppIconSize.xs, color: p.gold),
                                const SizedBox(width: AppSpace.xxs),
                                Text(appNumber(price!), textScaler: TextScaler.noScaling, style: AppType.meta(context).copyWith(color: c.textDark)),
                              ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.picture, this.veil);
  final ui.Picture picture;

  /// A locked car is drawn as its silhouette in this colour.
  final Color? veil;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / 100, size.height / 80);
    canvas.save();
    canvas.translate((size.width - 100 * k) / 2, (size.height - 80 * k) / 2);
    canvas.scale(k);
    if (veil != null) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 100, 80), Paint()..colorFilter = ColorFilter.mode(veil!.withValues(alpha: 0.72), BlendMode.srcATop));
      canvas.drawPicture(picture);
      canvas.restore();
    } else {
      canvas.drawPicture(picture);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.picture != picture || old.veil != veil;
}

/// The showroom floor: two spotlights, the turntable and its running lights. Only the lights move.
class _PodiumPainter extends CustomPainter {
  _PodiumPainter(this.theme, this.spin) : super(repaint: spin);
  final AgeTheme theme;
  final Animation<double> spin;
  final Paint _fill = Paint();
  final Paint _line = Paint()..style = PaintingStyle.stroke;
  final Path _path = Path();

  /// The centre of the turntable's top and its radii, for a stage of [size] (the car stands on it).
  static (Offset, double, double) table(Size size) {
    final rx = math.min(size.width * 0.4, size.height * 0.62);
    return (Offset(size.width / 2, size.height * 0.76), rx, rx * 0.24);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = theme.palette;
    final (c, rx, ry) = table(size);
    // the floor
    final floorTop = c.dy - ry * 0.9;
    _fill
      ..shader = ui.Gradient.linear(Offset(0, floorTop), Offset(0, size.height), [Color.lerp(p.mid, p.skyBottom, 0.35)!, p.near])
      ..color = p.near;
    canvas.drawRect(Rect.fromLTRB(0, floorTop, size.width, size.height), _fill);
    _fill.shader = null;
    // two spotlights from the top corners
    for (final s in const [-1.0, 1.0]) {
      final x0 = size.width / 2 + s * size.width * 0.36;
      _path
        ..reset()
        ..moveTo(x0 - 10, -4)
        ..lineTo(x0 + 10, -4)
        ..lineTo(c.dx + rx * 0.95, c.dy)
        ..lineTo(c.dx - rx * 0.95, c.dy)
        ..close();
      _fill.color = p.paper.withValues(alpha: theme.night ? 0.07 : 0.13);
      canvas.drawPath(_path, _fill);
    }
    // the turntable: a shadow, the drum, the top, a rim of light
    final drum = ry * 0.55;
    _fill.color = p.ink.withValues(alpha: 0.22);
    canvas.drawOval(Rect.fromCenter(center: c.translate(0, drum + ry * 0.3), width: rx * 2.25, height: ry * 2.3), _fill);
    _fill.color = Color.lerp(p.ink, p.accent, 0.3)!;
    canvas.drawOval(Rect.fromCenter(center: c.translate(0, drum), width: rx * 2, height: ry * 2), _fill);
    canvas.drawRect(Rect.fromLTRB(c.dx - rx, c.dy, c.dx + rx, c.dy + drum), _fill);
    _fill.color = Color.lerp(p.paper, p.accent, 0.16)!;
    canvas.drawOval(Rect.fromCenter(center: c, width: rx * 2, height: ry * 2), _fill);
    _fill.color = p.paper.withValues(alpha: 0.45);
    canvas.drawOval(Rect.fromCenter(center: c, width: rx * 1.3, height: ry * 1.3), _fill);
    _line
      ..strokeWidth = math.max(1.5, ry * 0.09)
      ..color = p.gold;
    canvas.drawOval(Rect.fromCenter(center: c, width: rx * 2, height: ry * 2), _line);
    _line
      ..strokeWidth = 1
      ..color = p.ink.withValues(alpha: 0.16);
    canvas.drawOval(Rect.fromCenter(center: c, width: rx * 1.6, height: ry * 1.6), _line);
    // the running lights on the drum: they go round with the table (only the front half is seen)
    const n = 14;
    final turn = spin.value * math.pi * 2;
    for (var i = 0; i < n; i++) {
      final a = turn + i * math.pi * 2 / n;
      final depth = math.sin(a);
      if (depth < 0.05) continue;
      _fill.color = (i.isEven ? p.gold : p.paper).withValues(alpha: 0.35 + 0.6 * depth);
      canvas.drawCircle(Offset(c.dx + math.cos(a) * rx * 0.985, c.dy + depth * ry + drum * 0.55), math.max(1.5, ry * 0.11) * (0.6 + 0.4 * depth), _fill);
    }
  }

  @override
  bool shouldRepaint(_PodiumPainter old) => old.theme != theme;
}

/// One car on the turntable: its shadow and the cached rear view; it idles gently (a hover pod floats). A locked
/// car is a silhouette.
class _ShowCarPainter extends CustomPainter {
  _ShowCarPainter({required this.theme, required this.picture, required this.floats, required this.locked, required this.spin})
      : super(repaint: spin);
  final AgeTheme theme;
  final ui.Picture picture;
  final bool floats, locked;
  final Animation<double> spin;
  final Paint _fill = Paint();
  late final Paint _veil = Paint()..colorFilter = ColorFilter.mode(theme.palette.ink.withValues(alpha: 0.72), BlendMode.srcATop);

  @override
  void paint(Canvas canvas, Size size) {
    final p = theme.palette;
    final (c, rx, ry) = _PodiumPainter.table(size);
    final cw = rx * 1.36;
    final k = cw / 100;
    final turn = spin.value * math.pi * 2;
    // three idle breaths per turn of the table
    final bob = math.sin(turn * 3) * (floats ? cw * 0.022 : cw * 0.006) * theme.bounce;
    final ground = c.dy + ry * 0.18;
    _fill.color = p.ink.withValues(alpha: 0.26);
    canvas.drawOval(Rect.fromCenter(center: Offset(c.dx, ground), width: cw * (floats ? 0.8 : 1.02), height: cw * 0.16), _fill);
    canvas.save();
    canvas.translate(c.dx - cw / 2, ground - 78 * k + bob - (floats ? cw * 0.03 : 0));
    canvas.scale(k);
    if (locked) {
      canvas.saveLayer(const Rect.fromLTWH(-4, -4, 108, 88), _veil);
      canvas.drawPicture(picture);
      canvas.restore();
    } else {
      canvas.drawPicture(picture);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShowCarPainter old) =>
      old.picture != picture || old.locked != locked || old.floats != floats || old.theme != theme;
}
