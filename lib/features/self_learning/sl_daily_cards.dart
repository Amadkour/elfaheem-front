// lib/features/self_learning/sl_daily_cards.dart — the daily lessons as the Quran and Nahw tabs draw them
// (Stu2Quran `screen=quran` "دروسك اليومية", Stu2Nahw `screen=nahw` "درس اليوم في النحو"). The lesson itself, the
// review round and the settings stay on the daily page (SelfLearningPage, /learn/daily); these cards open it.
//
//   SlStoreBuilder      loads SlStore once (as SelfLearningSection does) and rebuilds on its changes; the builder gets
//                       null while it is off, for a guest, or not loaded yet
//   SlDailyLessonsCard  the Quran tab's card: the streak pill, one ring tile per subject, "Start today's lesson"
//   SlNahwTodayCard     the Nahw tab's dark card: the ring, "Today's grammar lesson", learned / to review, Start
//   slStreakText        "5 days in a row"
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppInkRing;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/guest/guest_state.dart';

import 'sl_api.dart';
import 'sl_models.dart';
import 'sl_store.dart';

/// "5 days in a row".
String slStreakText(int n) => countText(n,
    ar1: 'يوم واحد',
    ar2: 'يومان متتاليان',
    arFew: '${appNumber(n)} أيام متتالية',
    arMany: '${appNumber(n)} يومًا متتاليًا',
    en1: '1 day in a row',
    en: '$n days in a row');

/// "5 days" (a hero figure; its label says "in a row").
String slDaysText(int n) =>
    countText(n, ar1: 'يوم', ar2: 'يومين', arFew: '$n أيام', arMany: '$n يوم', en1: '1 day', en: '$n days');

/// A subject's accent on the daily cards (the design's green Quran, purple tajweed, amber fiqh, lime grammar).
AppAccent slSubjectAccent(String s) => switch (s) {
      'quran' => AppAccent.mint,
      'tajweed' => AppAccent.grape,
      'fiqh' => AppAccent.sun,
      'nahw' => AppAccent.lime,
      _ => AppAccent.sky,
    };

/// "Learned 12 of 40" (or "Learned 12" while the total is unknown).
String slLearnedText(SlSubjectProgress p) => p.total > 0
    ? 's7q_learned_of'.tr.replaceAll('{n}', appDigits('${p.learned}')).replaceAll('{t}', appDigits('${p.total}'))
    : 's7q_learned'.tr.replaceAll('{n}', appDigits('${p.learned}'));

String slDueText(int n) => 's7q_due'.tr.replaceAll('{n}', appDigits('$n'));

String _percent(double f) => appDigits('${(f * 100).round()}%');

class SlStoreBuilder extends StatefulWidget {
  const SlStoreBuilder({super.key, required this.builder, this.store});

  final Widget Function(BuildContext context, SlState? state) builder;
  final SlStore? store;

  @override
  State<SlStoreBuilder> createState() => _SlStoreBuilderState();
}

class _SlStoreBuilderState extends State<SlStoreBuilder> {
  late final SlStore _store = widget.store ?? SlStore.instance;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
    if (!slOff() && !GuestState.active) _store.load();
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, slOff() || GuestState.active ? null : _store.state);
}

/// The invitation while the student has the daily lessons off (null when there is nothing to draw).
Widget? slInviteCard(SlState s, VoidCallback? onOpen) {
  if (!s.available || s.enabled) return null;
  if (!s.canToggle) return null;
  return AppActionCard(
    key: const ValueKey('sl.invite'),
    icon: Icons.auto_stories_rounded,
    title: t('الدروس اليومية', 'Daily lessons'),
    subtitle: t('درس قصير أو سؤال مراجعة بضع مرات في اليوم. شغّلها من هنا.',
        'A short lesson or a review question a few times a day. Switch them on here.'),
    onTap: onOpen,
  );
}

/// The streak pill (the hot tone, a flame): drawn from one day on.
class SlStreakPill extends StatelessWidget {
  const SlStreakPill({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.hotTone;
    final ink = appInkOn(context, tone.ink, tone.tint);
    return Container(
      constraints: const BoxConstraints(minHeight: AppIconSize.xl),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.local_fire_department_rounded, size: AppIconSize.xs, color: ink),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(slStreakText(days),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// The Quran tab's "Your daily lessons" card over plain values.
class SlDailyLessonsCard extends StatelessWidget {
  const SlDailyLessonsCard({super.key, required this.state, required this.subjects, this.onOpen});

  final SlState state;

  /// The subjects in display order (the Quran tab: quran, tajweed, fiqh).
  final List<String> subjects;

  /// Opens the daily page (a tile and the button).
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final s = state;
    if (!s.on) return slInviteCard(s, onOpen) ?? const SizedBox.shrink();
    final shown = [
      for (final k in subjects)
        if (s.subjects.isEmpty || s.subjects.contains(k)) k,
    ];
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final tiles = [
      for (final k in shown)
        SlSubjectTile(
          key: ValueKey('sl.daily.$k'),
          subject: k,
          progress: s.progress.perSubject[k] ?? const SlSubjectProgress(),
          onTap: onOpen,
        ),
    ];
    final Widget grid = wide
        ? IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.sm),
                Expanded(child: tiles[i]),
              ],
            ]),
          )
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpace.xs),
              tiles[i],
            ],
          ]);
    final start = AppButton.hot(
      key: const ValueKey('sl.daily.start'),
      label: 's7q_daily_start'.tr,
      icon: Icons.play_arrow_rounded,
      expand: !wide,
      onPressed: onOpen,
    );
    return AppCard(
      key: const ValueKey('sl.daily'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('s7q_daily_title'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            ),
          ),
          if (s.progress.streakDays > 0) ...[
            const SizedBox(width: AppSpace.xs),
            Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: SlStreakPill(days: s.progress.streakDays))),
          ],
        ]),
        if (tiles.isNotEmpty) ...[const SizedBox(height: AppSpace.md), grid],
        const SizedBox(height: AppSpace.md),
        if (wide) Align(alignment: AlignmentDirectional.centerStart, child: start) else start,
      ]),
    );
  }
}

class SlSubjectTile extends StatelessWidget {
  const SlSubjectTile({super.key, required this.subject, required this.progress, this.onTap});

  final String subject;
  final SlSubjectProgress progress;
  final VoidCallback? onTap;

  static const double _ring = AppDashSize.avatarSm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(slSubjectAccent(subject));
    final f = progress.fraction;
    final radius = BorderRadius.circular(AppRadius.tile);
    final label = [slSubjectLabel(subject), _percent(f), slLearnedText(progress), if (progress.due > 0) slDueText(progress.due)];
    return Semantics(
      button: onTap != null,
      label: label.join('، '),
      excludeSemantics: true,
      child: Material(
        color: c.kit.well,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(children: [
              AppInkRing(
                value: f,
                color: tone.color,
                track: tone.tint,
                size: _ring,
                stroke: AppBorder.line * 2,
                center: Text(_percent(f),
                    maxLines: 1,
                    style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(slSubjectLabel(subject),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
                  Text(slLearnedText(progress),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  if (progress.due > 0)
                    Text(slDueText(progress.due),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(
                            color: appInkOn(context, c.kit.hotTone.ink, c.kit.well), fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The Nahw tab's "Today's grammar lesson" card (the area's dark card) over plain values.
class SlNahwTodayCard extends StatelessWidget {
  const SlNahwTodayCard({super.key, required this.state, this.onOpen});

  final SlState state;
  final VoidCallback? onOpen;

  static const double _ring = AppDashSize.disc;

  @override
  Widget build(BuildContext context) {
    final s = state;
    if (!s.on) return slInviteCard(s, onOpen) ?? const SizedBox.shrink();
    final c = context.colors;
    final p = s.progress.perSubject['nahw'] ?? const SlSubjectProgress();
    final f = p.fraction;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final sub = [slLearnedText(p), if (p.due > 0) slDueText(p.due)].join('، ');
    final KitTone sun = c.kit.accent(AppAccent.sun);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('s7q_nahw_today'.tr,
          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
      const SizedBox(height: AppSpace.xxs),
      Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
    ]);
    final head = Row(children: [
      AppInkRing(
        value: f,
        color: sun.color,
        track: c.heroGlass,
        size: _ring,
        stroke: AppBorder.line * 2,
        center: Text(_percent(f),
            maxLines: 1, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
      ),
      const SizedBox(width: AppSpace.sm),
      Expanded(child: text),
    ]);
    final go = AppButton.hot(
      key: const ValueKey('sl.nahw.start'),
      label: 's7q_start'.tr,
      icon: Icons.play_arrow_rounded,
      expand: !wide,
      onPressed: onOpen,
    );
    return AppCard(
      key: const ValueKey('sl.nahw.today'),
      variant: AppCardVariant.dark,
      child: wide
          ? Row(children: [Expanded(child: head), const SizedBox(width: AppSpace.md), go])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              head,
              const SizedBox(height: AppSpace.md),
              go,
            ]),
    );
  }
}

/// The subject tiles of the daily page's progress card: one ring tile per subject (three across when wide, stacked on
/// a phone), the same tiles as the Quran tab's daily card.
class SlSubjectGrid extends StatelessWidget {
  const SlSubjectGrid({super.key, required this.progress, required this.subjects});

  final SlProgress progress;
  final List<String> subjects;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final tiles = [
      for (final k in subjects) SlSubjectTile(subject: k, progress: progress.perSubject[k] ?? const SlSubjectProgress()),
    ];
    if (wide) {
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: tiles[i])],
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.xs), tiles[i]],
    ]);
  }
}
