// lib/features/live/room/widgets/live_room_frame.dart
//
// The host's room as Tea1Live draws it, in plain values (no Room, no track), so the goldens and the layout harness
// pump the whole screen (test/visual/redesign/t1/t1_live_golden_test.dart, test/ui/live_room_frame_layout_test.dart):
//
//   LiveRoomFrame     the page: the top row over everything, the stage with the people strip under it, the side card
//                     beside them on a wide window, the bar at the bottom. [LiveRoomFrame.contentOnly] (full view, a
//                     meeting's overlay) leaves the stage alone, edge to edge.
//   LiveStripTile     a tile under the stage.
//   LiveBoardPager    "صفحة ٢ من ٥" over the board.
//   LiveSelfCard      my own tile while my camera is off and I present ("أنت، تشارك السبورة").
//
// The side card (tabs, participants, their buttons and ⋮) is live_side_card.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/room/widgets/live_avatar.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart';

/// The side card's width, and the window from which it is beside the stage (a sheet below it).
const double kLiveSideWidth = 340;
const double kLiveSideBreakpoint = Breakpoints.desktop;

/// A host's course room opens with the participants beside the stage from this width on.
const double kLiveSideOpenWidth = 1200;

/// The design's own sizes: the strip's tiles and the pager.
const double _kTileWide = 150;
const double _kTilePhone = 112;
const double _kTileRatio = 16 / 10;
const double _kPager = 36;
const double _kPagerArrow = 26;
const double _kHandBadge = 26;

/// The height of the strip in a window this wide.
double liveStripHeight(double width) => (width < Breakpoints.mobile ? _kTilePhone : _kTileWide) / _kTileRatio;

/// Glass on the room's petrol: the side card, a tile, a capsule of the bar.
BoxDecoration liveGlass(double radius) => BoxDecoration(
      color: LivePalette.ink(.06),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: LivePalette.ink(.1), width: AppBorder.hairline),
    );

/// The room's petrol night, lit from the top start corner.
class LiveRoomBackdrop extends StatelessWidget {
  const LiveRoomBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    LivePalette.sync(context);
    final k = context.colors.kit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(rtl ? .5 : -.5, -1),
          radius: 1.1,
          colors: [Color.alphaBlend(k.deep.withValues(alpha: .35), k.field.first), LivePalette.surface, LivePalette.bg],
          stops: const [0, .5, 1],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// A whole page on the room's night (the teacher's pre-join and "the class is over").
class LiveNightPage extends StatelessWidget {
  const LiveNightPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Stack(fit: StackFit.expand, children: [const LiveRoomBackdrop(), child]),
      );
}

class LiveRoomFrame extends StatelessWidget {
  const LiveRoomFrame({super.key, required this.stage, this.top, this.strip, this.side, this.bar, this.contentOnly = false});

  final Widget stage;
  final Widget? top;

  /// The people under the stage (null: nobody, or not now).
  final Widget? strip;

  /// Beside the stage, on a wide window.
  final Widget? side;
  final Widget? bar;

  /// Only the stage, edge to edge (and the side card while it is open).
  final bool contentOnly;

  static const _none = SizedBox(width: double.infinity, height: 0);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final phone = box.maxWidth < Breakpoints.mobile;
        final motion = AppMotion.of(context);
        final edge = contentOnly ? 0.0 : (phone ? AppSpace.sm : AppSpace.ml);
        // The tree keeps one shape in every state: the stage (a renderer, the board's page) is never re-created.
        return Column(
          children: [
            AnimatedSize(
              duration: motion.base,
              curve: AppMotion.curve,
              alignment: Alignment.topCenter,
              child: contentOnly || top == null
                  ? _none
                  : Padding(
                      padding: EdgeInsets.fromLTRB(edge, phone ? AppSpace.xxs : AppSpace.xs, edge, AppSpace.xxs),
                      child: top,
                    ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: edge),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: stage),
                          if (strip != null && !contentOnly) ...[
                            const SizedBox(height: AppSpace.sm),
                            SizedBox(height: liveStripHeight(box.maxWidth), child: strip),
                          ],
                        ],
                      ),
                    ),
                    if (side != null) ...[
                      SizedBox(width: contentOnly ? 0 : AppSpace.md),
                      SizedBox(key: const ValueKey('live_room.side_panel'), width: kLiveSideWidth, child: side),
                    ],
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: motion.base,
              curve: AppMotion.curve,
              alignment: Alignment.topCenter,
              child: contentOnly || bar == null ? _none : bar,
            ),
          ],
        );
      });
}

// ── Under the stage ──────────────────────────────────────────────────────────

/// White words over a camera stay readable.
final List<Shadow> _lift = [Shadow(color: LivePalette.shade(.6), blurRadius: AppSpace.xxs)];

class LiveStripTile extends StatelessWidget {
  const LiveStripTile({
    super.key,
    required this.name,
    this.imageUrl,
    this.video,
    this.micOn = false,
    this.speaking = false,
    this.handUp = false,
    this.sharing = false,
  });

  final String name;
  final String? imageUrl;

  /// Null: the avatar.
  final Widget? video;
  final bool micOn;
  final bool speaking;
  final bool handUp;

  /// A shared screen that is not on the stage.
  final bool sharing;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(AppRadius.nav);
    return Semantics(
      label: [name, if (handUp) t('رفع يده', 'Hand up'), if (speaking) t('يتحدث الآن', 'Speaking')].join(', '),
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: _kTileRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(decoration: liveGlass(AppRadius.nav)),
            if (video != null)
              ClipRRect(borderRadius: r, child: video)
            else
              Align(
                alignment: const Alignment(0, -.1),
                child: LiveAvatar(name: name, initials: liveAvatarLetter(name), imageUrl: imageUrl, size: AppDashSize.ringSm, ring: false, shadow: false),
              ),
            PositionedDirectional(
              start: AppSpace.xs,
              end: AppSpace.xs,
              bottom: AppSpace.xxs,
              child: Row(children: [
                Icon(
                  sharing ? Icons.screen_share_outlined : (micOn ? Icons.mic_none_rounded : Icons.mic_off_outlined),
                  size: AppIconSize.xs,
                  color: LivePalette.textHigh,
                  shadows: _lift,
                ),
                const SizedBox(width: AppSpace.xxs),
                Expanded(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context)
                          .copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w600, shadows: _lift)),
                ),
              ]),
            ),
            if (handUp) const PositionedDirectional(top: AppSpace.hair, end: AppSpace.xxs, child: LiveHandDot()),
            if (speaking)
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: r,
                  border: Border.all(color: LivePalette.success, width: AppBorder.line),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The raised hand: an amber disc.
class LiveHandDot extends StatelessWidget {
  const LiveHandDot({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: _kHandBadge,
        height: _kHandBadge,
        decoration: BoxDecoration(shape: BoxShape.circle, color: LivePalette.warning),
        child: Icon(Icons.back_hand_outlined, size: AppIconSize.xs, color: LivePalette.bg),
      );
}

/// The strip: a sideways row of [LiveStripTile]s, built as they come on screen.
class LiveStrip extends StatelessWidget {
  const LiveStrip({super.key, required this.count, required this.itemBuilder});

  final int count;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) => ListView.separated(
        key: const ValueKey('live_room.strip'),
        scrollDirection: Axis.horizontal,
        // D-090: no tile is built off screen (a built tile counts as watched and keeps its video coming)
        scrollCacheExtent: const ScrollCacheExtent.pixels(0),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.sm),
        itemBuilder: itemBuilder,
      );
}

// ── Over the stage ───────────────────────────────────────────────────────────

/// "صفحة ٢ من ٥" with its arrows; on the last page the next arrow adds one. A viewer ([controls] false) only reads it.
class LiveBoardPager extends StatelessWidget {
  const LiveBoardPager({
    super.key,
    required this.page,
    required this.pages,
    this.onPrevious,
    this.onNext,
    this.onAdd,
    this.controls = true,
  });

  /// From 1.
  final int page;
  final int pages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onAdd;
  final bool controls;

  Widget _arrow(String id, IconData icon, String label, VoidCallback? onTap) => Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: GestureDetector(
            key: ValueKey('board.$id'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: _kPagerArrow + AppSpace.sm,
              height: AppTouch.min,
              child: Center(
                child: Container(
                  width: _kPagerArrow,
                  height: _kPagerArrow,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: LivePalette.ink(.14)),
                  child: Icon(icon, size: AppIconSize.sm, color: onTap == null ? LivePalette.textLow : LivePalette.textHigh),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final words = t('صفحة ${appNumber(page)} من ${appNumber(pages)}', 'Page ${appNumber(page)} of ${appNumber(pages)}');
    const inset = (AppTouch.min - _kPager) / 2;
    return SizedBox(
      height: AppTouch.min,
      child: Stack(children: [
        Positioned.fill(
          top: inset,
          bottom: inset,
          child: DecoratedBox(
            decoration: BoxDecoration(color: context.colors.kit.deep, borderRadius: BorderRadius.circular(AppRadius.pill)),
          ),
        ),
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (controls)
            _arrow('page_prev', Icons.chevron_left_rounded, t('الصفحة السابقة', 'Previous page'), onPrevious)
          else
            const SizedBox(width: AppSpace.md),
          Flexible(
            child: Text(words,
                key: const ValueKey('board.page_label'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w700)),
          ),
          if (!controls)
            const SizedBox(width: AppSpace.md)
          else if (page >= pages && onAdd != null)
            _arrow('page_add', Icons.add_rounded, t('صفحة جديدة', 'New page'), onAdd)
          else
            _arrow('page_next', Icons.chevron_right_rounded, t('الصفحة التالية', 'Next page'), onNext),
        ]),
      ]),
    );
  }
}

/// My own tile while I present without a camera.
class LiveSelfCard extends StatelessWidget {
  const LiveSelfCard({super.key, required this.name, required this.note});

  final String name;
  final String note;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.primaryTone.color;
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(AppSpace.xs),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: LivePalette.success, width: AppBorder.line),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.alphaBlend(LivePalette.ink(.16), tone), tone],
        ),
        boxShadow: [BoxShadow(color: LivePalette.shade(.3), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.xs))],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: AppDashSize.avatarSm,
              height: AppDashSize.avatarSm,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: LivePalette.ink(.18)),
              child: Text(
                liveAvatarLetter(name),
                style: AppType.section(context).copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(note,
                maxLines: 1,
                style: AppType.meta(context).copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/// The one letter on an avatar: titles ("أ.", "د.", "Mr") are skipped.
String liveAvatarLetter(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  final first = words.length > 1 && (words.first.endsWith('.') || words.first.length < 3) ? words[1] : words.first;
  return first.characters.first.toUpperCase();
}
