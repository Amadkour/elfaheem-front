// lib/features/sessions/video/vod_lesson_page.dart
//
// The student's lesson player as a page (Stu1Learn player, mode=end, mode=audio): plain values only, so the layout
// harness and the goldens pump it without a video controller. VideoPlayerScreen draws it around its own player
// stack when a student plays a lesson of an enrolled course and the player is not full screen.
//
//   VodLessonHeader    the deep bar: back, "٨. الدوال اللوغاريتمية", "الرياضيات، أ. ماجد الشهري", a pill at the end
//   VodLessonActions   "نزّله وشوفه بدون نت" and "ملخص الدرس" (each left out when it cannot be offered)
//   VodLessonList      "دروس المادة" with "٨ من ٢٤": the lesson's video image (D-1960; the coloured box until it loads
//                      or when there is none) with its length / "مباشر" badge, the
//                      title, a state line (شاهدته ✓ · حصة مباشرة الحين · تشتغل الحين ٪ · يفتح بعد الاختبار 🔒)
//   VodLessonLayout    phone: header, player, actions, list · wide: header across, the player and the actions on the
//                      start side, the list on the end side
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/sessions/material/video_thumbnail.dart' show VideoThumbImage;

/// The list's video image (.l1-th): 72 px wide at 16:10.
const double kVodLessonThumbWidth = 72;

/// Where a lesson of the list stands.
enum VodLessonState { done, live, current, locked, open }

class VodLessonEntry {
  const VodLessonEntry({
    required this.number,
    required this.title,
    required this.state,
    this.caption,
    this.badge,
    this.onTap,
    this.thumbnailUrl,
  });

  final int number;
  final String title;
  final VodLessonState state;

  /// The line under the title; null: from [state].
  final String? caption;

  /// On the thumbnail: the length ("٣٨:١٠"), "مباشر", "٢٠ سؤال".
  final String? badge;
  final VoidCallback? onTap;

  /// The lesson's video image; null: the tone box.
  final String? thumbnailUrl;
}

class VodLessonHeader extends StatelessWidget {
  const VodLessonHeader({super.key, required this.title, this.subtitle, this.onBack, this.trailing});

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.md, MediaQuery.paddingOf(context).top + AppSpace.sm, AppSpace.md, AppSpace.sm),
      child: Row(
        children: [
          if (onBack != null) ...[AppBackButton(onPressed: onBack, onHero: true), AppSpace.gapSm],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
              ],
            ),
          ),
          if (trailing != null) ...[AppSpace.gapSm, trailing!],
        ],
      ),
    );
  }
}

/// A glass pill on the deep page ("باقي لك ٧ مشاهدات هالشهر", the actions under the player).
class VodPagePill extends StatelessWidget {
  const VodPagePill({super.key, required this.label, this.icon, this.onTap, this.progress});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  /// 0..1 drawn as a small ring in place of the icon (a download running).
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lead = progress != null
        ? SizedBox.square(
            dimension: AppIconSize.sm,
            child: CircularProgressIndicator(value: progress, strokeWidth: AppBorder.focus, color: c.onHero, backgroundColor: c.heroGlass),
          )
        : icon == null
            ? null
            : Icon(icon, size: AppIconSize.md, color: c.onHero);
    final pill = Material(
      color: c.heroGlass,
      shape: StadiumBorder(side: BorderSide(color: c.heroGlassBorder, width: AppBorder.strong)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (lead != null) ...[lead, AppSpace.gapXs],
              Flexible(
                child: Text(label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ),
      ),
    );
    return onTap == null ? pill : AppJelly(child: Semantics(button: true, child: pill));
  }
}

class VodLessonActions extends StatelessWidget {
  const VodLessonActions({
    super.key,
    this.onDownload,
    this.downloaded = false,
    this.downloading,
    this.onSummary,
    this.onNotes,
    this.notesOpen = false,
  });

  /// Null: no download here (web, or the lesson cannot be kept).
  final VoidCallback? onDownload;
  final bool downloaded;
  final double? downloading;
  final VoidCallback? onSummary;

  /// "دفتري": the notebook beside the video (null: switched off). [notesOpen] turns it into "سكّر الدفتر".
  final VoidCallback? onNotes;
  final bool notesOpen;

  @override
  Widget build(BuildContext context) {
    final items = [
      if (onNotes != null)
        VodPagePill(
          key: const ValueKey('vod.lesson.notes'),
          icon: notesOpen ? Icons.close_rounded : Icons.edit_note_rounded,
          label: (notesOpen ? 'nb_ws_close' : 'nb_ws_open').tr,
          onTap: onNotes,
        ),
      if (onDownload != null)
        VodPagePill(
          key: const ValueKey('vod.lesson.download'),
          icon: downloaded ? Icons.download_done_rounded : Icons.download_rounded,
          progress: downloading,
          label: downloaded ? 'sb_learn_player_downloaded'.tr : 'sb_learn_player_download'.tr,
          onTap: onDownload,
        ),
      if (onSummary != null)
        VodPagePill(
          key: const ValueKey('vod.lesson.summary'),
          icon: Icons.description_outlined,
          label: 'sb_learn_player_summary'.tr,
          onTap: onSummary,
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: items);
  }
}

KitTone vodLessonTone(BuildContext context, VodLessonState s) {
  final kit = context.colors.kit;
  return switch (s) {
    VodLessonState.done => kit.ok,
    VodLessonState.live => kit.live,
    VodLessonState.current => AppAreaScope.of(context).tone,
    VodLessonState.locked || VodLessonState.open => kit.primaryTone,
  };
}

class VodLessonList extends StatelessWidget {
  const VodLessonList({super.key, required this.entries, this.position, this.total});

  final List<VodLessonEntry> entries;

  /// "٨ من ٢٤".
  final int? position;
  final int? total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        // .l1-lp: one step lighter than the page, a faint 1 px edge, radius 20
        color: Color.lerp(c.kit.deep, c.onHero, 0.035),
        borderRadius: BorderRadius.circular(AppRadius.block - AppSpace.xxs),
        border: Border.all(color: c.onHero.withValues(alpha: 0.08), width: AppBorder.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text('sb_learn_player_lessons'.tr,
                  style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            ),
            if (position != null && total != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppWidth.chip),
                child: Text(
                  'sb_learn_player_of'.tr.replaceAll('{n}', appDigits('$position')).replaceAll('{total}', appDigits('$total')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: c.onHeroMuted),
                ),
              ),
          ]),
          AppSpace.gapSm,
          for (final (i, e) in entries.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.xs),
            AppFlipIn(index: i, group: 'vod.lessons', child: _row(context, e)),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, VodLessonEntry e) {
    final c = context.colors;
    final kit = c.kit;
    final tone = vodLessonTone(context, e.state);
    final current = e.state == VodLessonState.current;
    final locked = e.state == VodLessonState.locked;
    final caption = e.caption ??
        switch (e.state) {
          VodLessonState.done => 'sb_learn_player_watched'.tr,
          VodLessonState.live => 'sb_learn_player_live'.tr,
          VodLessonState.current => 'sb_learn_player_now'.tr,
          VodLessonState.locked => 'sb_learn_player_locked'.tr,
          VodLessonState.open => '',
        };
    // .l1-th: 72 px at 16:10, radius 10, the badge in its bottom corner
    final thumb = SizedBox(
      width: kVodLessonThumbWidth,
      height: kVodLessonThumbWidth * 10 / 16,
      child: VideoThumbImage(
        url: e.thumbnailUrl,
        fallback: locked ? c.heroGlass : tone.color,
        scrim: locked ? kit.deep.withValues(alpha: 0.5) : null,
        child: e.badge == null
            ? null
            : Padding(
                padding: const EdgeInsets.all(AppSpace.xxs),
                child: Align(
                  alignment: AlignmentDirectional.bottomEnd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                    decoration: BoxDecoration(color: kit.deep.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(AppSpace.xxs + AppSpace.hair)),
                    child: Text(appDigits(e.badge!),
                        maxLines: 1,
                        textDirection: TextDirection.ltr,
                        style: AppType.overline(context).copyWith(color: c.onHero, fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                ),
              ),
      ),
    );
    // .l1-li.cur: the area colour washing out toward the end, a 1 px edge in its light stop
    final row = Container(
      padding: const EdgeInsets.all(AppSpace.xs + AppBorder.focus),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.chip + AppBorder.focus),
        gradient: current
            ? LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [tone.color.withValues(alpha: 0.28), c.kit.live.color.withValues(alpha: 0.1)],
              )
            : null,
        border: current ? Border.all(color: tone.color.withValues(alpha: 0.5), width: AppBorder.hairline) : null,
      ),
      child: Row(children: [
        thumb,
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${appDigits('${e.number}')}. ${e.title}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            if (caption.isNotEmpty) ...[
              const SizedBox(height: AppBorder.focus),
              Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            ],
          ]),
        ),
        AppSpace.gapSm,
        SizedBox(
          width: AppIconSize.lg,
          child: e.state == VodLessonState.done
              ? Icon(Icons.check_rounded, color: kit.ok.color, size: AppIconSize.sm, semanticLabel: 'completed'.tr)
              : locked
                  ? Icon(Icons.lock_outline_rounded, color: c.onHeroMuted, size: AppIconSize.xs)
                  : null,
        ),
      ]),
    );
    return Semantics(
      button: e.onTap != null,
      selected: current,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          onTap: e.onTap,
          child: row,
        ),
      ),
    );
  }
}

class VodLessonLayout extends StatelessWidget {
  const VodLessonLayout({
    super.key,
    required this.header,
    required this.player,
    required this.actions,
    required this.list,
    required this.wide,
    this.notes,
  });

  final Widget header;
  final Widget player;
  final Widget actions;
  final Widget list;
  final bool wide;

  /// The notebook, open beside the video (wide: in the list's place, wider; phone: under the player, filling the
  /// rest of the screen). Null: the lessons list.
  final Widget? notes;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    final notes = this.notes;
    final body = notes != null
        ? _withNotes(context, notes, g)
        : wide
        ? SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(g, AppSpace.sm, g, AppSpace.xl),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  player,
                  AppSpace.gapMd,
                  Align(alignment: AlignmentDirectional.centerStart, child: actions),
                ]),
              ),
              const SizedBox(width: AppSpace.ml),
              SizedBox(width: AppWidth.control, child: list),
            ]),
          )
        : ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + AppSpace.xl),
            children: [
              player,
              Padding(
                padding: EdgeInsets.fromLTRB(g, AppSpace.md, g, AppSpace.md),
                child: Align(alignment: AlignmentDirectional.centerStart, child: actions),
              ),
              Padding(padding: EdgeInsets.symmetric(horizontal: g), child: list),
            ],
          );
    return AppAreaScope(
      area: AppArea.learn,
      child: Material(
        color: c.kit.deep,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [header, Expanded(child: body)]),
      ),
    );
  }

  /// Writing while the lesson plays: the video (and its actions) beside or above the notebook, which keeps its own
  /// height so the page under the pen never scrolls away with the video.
  Widget _withNotes(BuildContext context, Widget notes, double g) {
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.cardWide),
      child: ColoredBox(color: context.colors.background, child: notes),
    );
    if (wide) {
      return Padding(
        padding: EdgeInsets.fromLTRB(g, AppSpace.sm, g, AppSpace.md + MediaQuery.paddingOf(context).bottom),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                player,
                AppSpace.gapMd,
                Align(alignment: AlignmentDirectional.centerStart, child: actions),
              ]),
            ),
          ),
          AppSpace.gapLg,
          Expanded(flex: 2, child: card),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      player,
      Padding(
        padding: EdgeInsets.fromLTRB(g, AppSpace.sm, g, AppSpace.sm),
        child: Align(alignment: AlignmentDirectional.centerStart, child: actions),
      ),
      Expanded(
        child: Padding(
          padding: EdgeInsets.fromLTRB(g, 0, g, AppSpace.sm + MediaQuery.paddingOf(context).bottom),
          child: card,
        ),
      ),
    ]);
  }
}
