// lib/features/courses/shared_videos/shared_videos_parts.dart — the plain-values parts of «فيديوهات مُشاركة»
// (D-2332, D-2333): the hero, the filters, the link card, the card's actions, the expiry body and the access-code
// body. No API, no provider: shared_videos_page.dart holds the state and the calls. Laid out by
// test/ui/shared_videos_test.dart (expectNoLayoutErrors) and rendered by test/visual/shared_videos_golden_test.dart.
//
//   SharedVideosHero(courseName:, items:, now:)            the petrol hero with its three figures
//   SharedVideosFilters(filter:, counts:, onFilter:)        All · Share only · From classes · Expired
//   SharedVideoCard(video:, now:, onCopy:, onShare:, onMore:, onRenew:)
//   SharedVideoActionsBody(video:, codeOn:, onAction:)      the ⋮ list
//   SharedVideoExpiryBody(video:, days:, now:, onDays:)     four choices, counted from now
//   SharedVideoCodeBody(video:, stage:, code:, …)           set · shown once · coded (change / remove)
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_api.dart';
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart'
    show materialGuestExpiries, materialGuestExpiryLabel;

/// The list's filters.
enum SharedVideoFilter {
  all,
  shareOnly,
  classes,
  expired;

  String get label => switch (this) {
        all => 'sv_filter_all'.tr,
        shareOnly => 'sv_filter_share_only'.tr,
        classes => 'sv_filter_classes'.tr,
        expired => 'sv_filter_expired'.tr,
      };

  bool keeps(SharedVideo v) => switch (this) {
        all => true,
        shareOnly => v.shareOnly,
        classes => !v.shareOnly,
        expired => v.expired,
      };
}

/// What the card's ⋮ offers.
enum SharedVideoAction { expiry, code, addToClass, revoke, deleteVideo }

/// The access-code sheet's three faces: set a code, the code just set (shown once), a coded link.
enum SharedCodeStage { set, shown, coded }

String _days(int n) =>
    countText(n, ar1: 'يوم', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');

String _hours(int n) =>
    countText(n, ar1: 'ساعة', ar2: 'ساعتين', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');

/// "Ends in 3 days" · "Never expires" · "Expired".
String sharedVideoExpiryText(SharedVideo v, DateTime now) {
  final e = v.expiresAt;
  if (v.expired || (e != null && !e.isAfter(now))) return 'sv_expired'.tr;
  if (e == null) return 'sv_never'.tr;
  final left = e.difference(now);
  final span = left.inHours < 24 ? _hours(left.inHours < 1 ? 1 : left.inHours) : _days(left.inDays);
  return 'sv_ends_in'.tr.replaceAll('{x}', span);
}

/// "12 views" · "Not opened yet".
String sharedVideoViewsText(SharedVideo v) => v.views <= 0
    ? 'sv_no_views'.tr
    : countText(v.views,
        ar1: 'مشاهدة واحدة', ar2: 'مشاهدتان', arFew: '{n} مشاهدات', arMany: '{n} مشاهدة', en1: '1 view', en: '{n} views');

/// "Last opened 12 Dec 2026 · 9:30 PM" · null when never opened.
String? sharedVideoOpenedText(SharedVideo v) {
  final o = v.lastOpenedAt;
  return o == null ? null : 'sv_last_opened'.tr.replaceAll('{x}', AppTime.dateTime(o));
}

String _clock(int seconds) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  return appDigits(h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}');
}

/// The page's hero: the title, one line, three compact figures in one row (live links · total views · ending
/// within 3 days). The course name is the app bar's line (the page), so the hero does not repeat it.
class SharedVideosHero extends StatelessWidget {
  const SharedVideosHero({super.key, required this.courseName, required this.items, required this.now});

  final String courseName;
  final List<SharedVideo> items;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final live = items.where((v) => !v.expired).length;
    final views = items.fold<int>(0, (s, v) => s + v.views);
    final soon = items.where((v) => v.endsSoon(now)).length;
    return AppHero(
      key: const ValueKey('sv.hero'),
      title: 'sv_title'.tr,
      subtitle: 'sv_hero_line'.tr,
      icon: Icons.ios_share_rounded,
      // one row of three compact figures at every width (AppHero's own stats sit 2 + 1 on a phone)
      bottom: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _HeroFigure(icon: Icons.link_rounded, value: live, label: 'sv_stat_live'.tr)),
        AppSpace.gapXs,
        Expanded(child: _HeroFigure(icon: Icons.visibility_outlined, value: views, label: 'sv_stat_views'.tr)),
        AppSpace.gapXs,
        Expanded(
          child: _HeroFigure(icon: Icons.timer_outlined, value: soon, label: 'sv_stat_soon'.tr.replaceAll('{n}', appNumber(3))),
        ),
      ]),
    );
  }
}

/// One compact glass figure on the hero: the icon and the number on a line, a short label under them.
class _HeroFigure extends StatelessWidget {
  const _HeroFigure({required this.icon, required this.value, required this.label});

  final IconData icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: '$label: ${appNumber(value)}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
        decoration: BoxDecoration(
          color: c.heroGlass,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(icon, size: AppIconSize.sm, color: c.onHeroMuted),
            const SizedBox(width: AppSpace.xxs),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(appNumber(value), style: AppType.figure(context).copyWith(color: c.onHero)),
              ),
            ),
          ]),
          const SizedBox(height: AppSpace.xxs),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        ]),
      ),
    );
  }
}

/// The four filters as chips, each with its count.
class SharedVideosFilters extends StatelessWidget {
  const SharedVideosFilters({super.key, required this.filter, required this.counts, required this.onFilter});

  final SharedVideoFilter filter;
  final Map<SharedVideoFilter, int> counts;
  final ValueChanged<SharedVideoFilter> onFilter;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final f in SharedVideoFilter.values)
          AppChoiceChip(
            key: ValueKey('sv.filter.${f.name}'),
            label: f.label,
            count: counts[f] ?? 0,
            selected: f == filter,
            onTap: () => onFilter(f),
          ),
      ]);
}

/// One small fact of a card: an icon and a short line.
class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = c.textMedium;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: AppIconSize.sm, color: ink),
      const SizedBox(width: AppSpace.xxs),
      Flexible(
        child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink)),
      ),
    ]);
  }
}

/// One guest link: what it plays, its class, its tags (share only, code, expired), views, last opened and expiry,
/// then Copy (Renew when it has expired), Share and ⋮.
class SharedVideoCard extends StatelessWidget {
  const SharedVideoCard({
    super.key,
    required this.video,
    required this.now,
    this.busy = false,
    this.onCopy,
    this.onShare,
    this.onMore,
    this.onRenew,
  });

  final SharedVideo video;
  final DateTime now;
  final bool busy;
  final VoidCallback? onCopy, onShare, onMore, onRenew;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final v = video;
    final expired = v.expired || (v.expiresAt != null && !v.expiresAt!.isAfter(now));
    final title = v.title.isEmpty ? 'sv_untitled'.tr : v.title;
    final opened = sharedVideoOpenedText(v);
    VoidCallback? on(VoidCallback? f) => busy ? null : f;
    final main = expired
        ? AppButton.tonal(
            key: ValueKey('sv.renew.${v.id}'),
            label: 'sv_renew'.tr,
            icon: Icons.update_rounded,
            size: AppButtonSize.sm,
            expand: true,
            onPressed: on(onRenew),
          )
        : AppButton.secondary(
            key: ValueKey('sv.copy.${v.id}'),
            label: 'sv_copy'.tr,
            icon: Icons.copy_rounded,
            size: AppButtonSize.sm,
            expand: true,
            onPressed: on(onCopy),
          );
    return AppCard(
      key: ValueKey('sv.card.${v.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClLead(
            icon: v.audio ? Icons.graphic_eq_rounded : Icons.smart_display_rounded,
            tone: v.shareOnly ? kit.hotTone : null,
          ),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              const SizedBox(height: AppSpace.xxs),
              Text(
                [
                  v.sessionName.isEmpty ? 'sv_no_class'.tr : v.sessionName,
                  if (v.durationSeconds > 0) _clock(v.durationSeconds),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.textMedium),
              ),
            ]),
          ),
        ]),
        if (v.shareOnly || v.hasCode || expired) ...[
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (v.shareOnly) ClTag('sv_share_only'.tr, kit.hotTone, key: ValueKey('sv.tag.share_only.${v.id}')),
            if (v.hasCode) ClTag('sv_code_on'.tr, kit.primaryTone, icon: Icons.lock_rounded, key: ValueKey('sv.tag.code.${v.id}')),
            if (expired) ClTag('sv_expired'.tr, kit.error, key: ValueKey('sv.tag.expired.${v.id}')),
          ]),
        ],
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xxs, children: [
          _Fact(Icons.visibility_outlined, sharedVideoViewsText(v)),
          if (opened != null) _Fact(Icons.schedule_rounded, opened),
          if (!expired) _Fact(Icons.timer_outlined, sharedVideoExpiryText(v, now)),
        ]),
        AppSpace.gapSm,
        Row(children: [
          Expanded(child: main),
          if (onShare != null && !expired)
            ClBoxButton(key: ValueKey('sv.share.${v.id}'), icon: Icons.share_outlined, tooltip: 'sv_share'.tr, onTap: on(onShare)),
          ClBoxButton(key: ValueKey('sv.more.${v.id}'), icon: Icons.more_vert_rounded, tooltip: 'sv_more'.tr, onTap: on(onMore)),
        ]),
      ]),
    );
  }
}

/// The cards in one column on phones, two from [twoFrom] px.
class SharedVideosGrid extends StatelessWidget {
  const SharedVideosGrid({super.key, required this.children, this.twoFrom = 720});

  final List<Widget> children;
  final double twoFrom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final two = box.maxWidth >= twoFrom;
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += two ? 2 : 1) {
          if (rows.isNotEmpty) rows.add(AppSpace.gapMd);
          rows.add(two
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: children[i]),
                  AppSpace.gapMd,
                  Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
                ])
              : children[i]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows);
      });
}

/// The actions [video] offers in the ⋮ list: the expiry always; the code when codes may be set or one is set; Add to
/// the class and Delete the video for a share-only draft; Revoke always.
List<SharedVideoAction> sharedVideoActions(SharedVideo video, {required bool codeOn}) => [
      SharedVideoAction.expiry,
      if (codeOn || video.hasCode) SharedVideoAction.code,
      if (video.canAddToClass) SharedVideoAction.addToClass,
      SharedVideoAction.revoke,
      if (video.canAddToClass) SharedVideoAction.deleteVideo,
    ];

/// The ⋮ list of one link.
class SharedVideoActionsBody extends StatelessWidget {
  const SharedVideoActionsBody({super.key, required this.video, required this.codeOn, required this.onAction});

  final SharedVideo video;
  final bool codeOn;
  final ValueChanged<SharedVideoAction> onAction;

  @override
  Widget build(BuildContext context) {
    final expired = video.expired;
    (String, IconData, bool) look(SharedVideoAction a) => switch (a) {
          SharedVideoAction.expiry => (expired ? 'sv_renew'.tr : 'sv_act_expiry'.tr, Icons.timer_outlined, false),
          SharedVideoAction.code => ('sv_act_code'.tr, video.hasCode ? Icons.lock_rounded : Icons.lock_open_rounded, false),
          SharedVideoAction.addToClass => ('sv_act_add'.tr, Icons.playlist_add_rounded, false),
          SharedVideoAction.revoke => ('sv_act_revoke'.tr, Icons.link_off_rounded, true),
          SharedVideoAction.deleteVideo => ('sv_act_delete'.tr, Icons.delete_outline_rounded, true),
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final a in sharedVideoActions(video, codeOn: codeOn))
        _ActionRow(key: ValueKey('sv.action.${a.name}'), look: look(a), onTap: () => onAction(a)),
    ]);
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({super.key, required this.look, required this.onTap});

  final (String, IconData, bool) look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (label, icon, danger) = look;
    final ink = danger ? c.kit.error.ink : c.textDark;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: AppRadius.controlAll,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
            child: Row(children: [
              Icon(icon, size: AppIconSize.md, color: danger ? ink : c.textMedium),
              AppSpace.gapSm,
              Expanded(child: Text(label, style: AppType.row(context).copyWith(color: ink))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The expiry sheet's body: where the link stands now, the four choices counted from now.
class SharedVideoExpiryBody extends StatelessWidget {
  const SharedVideoExpiryBody({super.key, required this.video, required this.days, required this.now, this.busy = false, this.onDays});

  final SharedVideo video;
  final int? days;
  final DateTime now;
  final bool busy;
  final ValueChanged<int?>? onDays;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('sv_expiry_now'.tr.replaceAll('{x}', sharedVideoExpiryText(video, now)),
          style: AppType.bodyStrong(context).copyWith(color: video.expired ? c.kit.error.ink : c.textDark)),
      AppSpace.gapSm,
      ClLabel('sv_expiry_pick'.tr),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final d in materialGuestExpiries)
          AppChoiceChip(
            key: ValueKey('sv.expiry.${d ?? 'never'}'),
            label: materialGuestExpiryLabel(d),
            selected: d == days,
            onTap: busy ? null : () => onDays?.call(d),
          ),
      ]),
      AppSpace.gapSm,
      Text('sv_expiry_from_now'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
    ]);
  }
}

/// The access code in large digits, always left to right.
class SharedVideoCodeDigits extends StatelessWidget {
  const SharedVideoCodeDigits(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'sv_code_field'.tr,
      value: code,
      child: Container(
        key: const ValueKey('sv.code.digits'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.inputBg,
          borderRadius: AppRadius.controlAll,
          border: Border.all(color: c.kit.line, width: AppBorder.hairline),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            code,
            textDirection: TextDirection.ltr,
            style: AppType.figureLarge(context).copyWith(color: c.textDark, letterSpacing: AppSpace.xxs),
          ),
        ),
      ),
    );
  }
}

/// The access-code sheet's body (D-2333), by [stage]:
/// - set: make one automatically, or type one (4–32 characters);
/// - shown: the code just set, ONCE, with Copy link and code and the warning that it won't show again;
/// - coded: when it was set, Change (only while [codeOn]) and Remove (always).
class SharedVideoCodeBody extends StatelessWidget {
  const SharedVideoCodeBody({
    super.key,
    required this.video,
    required this.stage,
    required this.controller,
    this.code,
    this.codeOn = true,
    this.changing = false,
    this.busy = false,
    this.errorText,
    this.onGenerate,
    this.onSaveTyped,
    this.onCopyBoth,
    this.onChange,
    this.onRemove,
  });

  final SharedVideo video;
  final SharedCodeStage stage;
  final TextEditingController controller;

  /// The plain code, only in [SharedCodeStage.shown].
  final String? code;
  final bool codeOn;

  /// Replacing a code (set stage reached through Change).
  final bool changing;
  final bool busy;
  final String? errorText;
  final VoidCallback? onGenerate, onSaveTyped, onCopyBoth, onChange, onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    VoidCallback? on(VoidCallback? f) => busy ? null : f;
    final children = <Widget>[];
    switch (stage) {
      case SharedCodeStage.set:
        children.addAll([
          Text(changing ? 'sv_code_change_line'.tr : 'sv_code_line'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
          AppSpace.gapMd,
          AppButton.primary(
            key: const ValueKey('sv.code.generate'),
            label: 'sv_code_generate'.tr,
            icon: Icons.auto_awesome_rounded,
            expand: true,
            busy: busy,
            onPressed: on(onGenerate),
          ),
          AppSpace.gapMd,
          ClLabel('sv_code_or_type'.tr),
          AppField(
            key: const ValueKey('sv.code.field'),
            controller: controller,
            label: 'sv_code_field'.tr,
            hint: sharedVideoCodeRule('sv_code_field_hint'),
            icon: Icons.password_rounded,
            ltr: true,
            maxLength: kGuestCodeMax,
            autofillHints: const <String>[],
            errorText: errorText,
            enabled: !busy,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => on(onSaveTyped)?.call(),
          ),
          AppSpace.gapSm,
          AppButton.secondary(
            key: const ValueKey('sv.code.save'),
            label: 'sv_code_save'.tr,
            icon: Icons.check_rounded,
            expand: true,
            onPressed: on(onSaveTyped),
          ),
        ]);
      case SharedCodeStage.shown:
        children.addAll([
          Text('sv_code_ready'.tr, style: AppType.bodyStrong(context)),
          AppSpace.gapSm,
          SharedVideoCodeDigits(code ?? ''),
          AppSpace.gapMd,
          AppButton.primary(
            key: const ValueKey('sv.code.copy_both'),
            label: 'sv_code_copy_both'.tr,
            icon: Icons.copy_all_rounded,
            expand: true,
            onPressed: on(onCopyBoth),
          ),
          AppSpace.gapSm,
          ClCallout(icon: Icons.info_outline_rounded, text: 'sv_code_once'.tr),
        ]);
      case SharedCodeStage.coded:
        final at = video.codeSetAt;
        children.addAll([
          Row(children: [
            Icon(Icons.lock_rounded, size: AppIconSize.md, color: c.kit.primaryTone.ink),
            AppSpace.gapXs,
            Expanded(child: Text('sv_code_is_on'.tr, style: AppType.bodyStrong(context))),
          ]),
          if (at != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Text('sv_code_set_at'.tr.replaceAll('{x}', AppTime.dateTime(at)),
                style: AppType.meta(context).copyWith(color: c.textMedium)),
          ],
          AppSpace.gapSm,
          Text('sv_code_hidden'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
          AppSpace.gapMd,
          if (codeOn) ...[
            AppButton.secondary(
              key: const ValueKey('sv.code.change'),
              label: 'sv_code_change'.tr,
              icon: Icons.autorenew_rounded,
              expand: true,
              onPressed: on(onChange),
            ),
            AppSpace.gapSm,
          ],
          AppButton.danger(
            key: const ValueKey('sv.code.remove'),
            label: 'sv_code_remove'.tr,
            icon: Icons.lock_open_rounded,
            expand: true,
            busy: busy,
            onPressed: on(onRemove),
          ),
        ]);
    }
    if (errorText != null && stage != SharedCodeStage.set) {
      children.addAll([AppSpace.gapSm, AppBanner(icon: Icons.error_outline_rounded, text: errorText!, color: c.danger)]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
  }
}
