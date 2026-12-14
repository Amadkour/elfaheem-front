// lib/features/courses/course_space/subject_lessons_page.dart
//
// "دروس المادة" (Stu1Learn screen=sessions, S-B): every step of the subject's path on one page. Plain values: the
// student's course screen pushes it and rebuilds it from its provider. The learn area's hero (kicker, title, one
// line), then one card: "مسارك في المادة" with its ring, the finished start folded into one row ("٥ دروس
// خلّصتها · اعرضها"), the live step with its "ادخل الحصة", the current step "كمّل", locked steps dashed.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';

/// How close to the end of the scroll the next page of lessons is asked for.
const double _kNearEnd = 400;

/// How many finished steps at the start fold into one row (the last of them stays visible).
int subjectFoldCount(List<SubjectStep> steps) {
  var n = 0;
  while (n < steps.length && steps[n].state == SubjectStepState.done) {
    n++;
  }
  return n >= 3 ? n - 1 : 0;
}

class SubjectLessonsPage extends StatefulWidget {
  const SubjectLessonsPage({
    super.key,
    required this.steps,
    required this.teacher,
    this.kicker,
    this.done = 0,
    this.total = 0,
    this.loading = false,
    this.loadingMore = false,
    this.onNearEnd,
    this.onBack,
    this.onRefresh,
    this.attendance,
    this.courseExam,
    this.tools = const [],
  });

  /// The whole-course exams (A6, `ExamLinksCourseCards`): the side column's first card.
  final Widget? courseExam;

  /// The open attendance (it draws nothing while closed): the side column's first card, under the path on a phone.
  final Widget? attendance;

  /// The side column's rows: the recordings, the subject's exams, the teacher.
  final List<SubjectTool> tools;

  final List<SubjectStep> steps;
  final String teacher;

  /// "الرياضيات، ثاني ثانوي".
  final String? kicker;
  final int done, total;
  final bool loading, loadingMore;
  final VoidCallback? onNearEnd;
  final VoidCallback? onBack;
  final Future<void> Function()? onRefresh;

  @override
  State<SubjectLessonsPage> createState() => _SubjectLessonsPageState();
}

class _SubjectLessonsPageState extends State<SubjectLessonsPage> {
  bool _unfolded = false;

  bool _onScroll(ScrollNotification n) {
    if (widget.onNearEnd != null && n.metrics.axis == Axis.vertical && n.metrics.pixels >= n.metrics.maxScrollExtent - _kNearEnd) {
      widget.onNearEnd!();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => AppAreaScope(
        area: AppArea.learn,
        child: Builder(builder: (context) {
          final width = MediaQuery.sizeOf(context).width;
          final gutter = AppSpace.gutter(width);
          final w = widget;
          Widget view = CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(
                child: AppHeroOverlap(
                  hero: _hero(context),
                  body: Padding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    child: _body(context, width),
                  ),
                ),
              ),
              if (w.loadingMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpace.md),
                    child: Center(child: AppLoadingIndicator()),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
            ],
          );
          view = NotificationListener<ScrollNotification>(onNotification: _onScroll, child: view);
          if (w.onRefresh != null) view = AppRefresh(onRefresh: w.onRefresh!, child: view);
          return Scaffold(
            backgroundColor: context.colors.background,
            body: Column(children: [
              ScreenAppBar(title: 'sb_lessons_title'.tr, showBack: w.onBack != null),
              Expanded(child: view),
            ]),
          );
        }),
      );

  /// `.k-side2`: the path and a 340 px side column; one column on a phone or with nothing at the side.
  Widget _body(BuildContext context, double width) {
    final w = widget;
    final path = w.loading && w.steps.isEmpty ? const AppCard(child: AppListSkeleton(items: 5)) : _card(context);
    final side = <Widget>[
      ?w.courseExam,
      ?w.attendance,
      if (w.tools.any((t) => t.featureKey == null || !AppConfig.disableList.contains(t.featureKey)))
        SubjectToolsCard(tools: w.tools),
    ];
    final wide = width >= Breakpoints.desktop;
    if (side.isEmpty || !wide) {
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            path,
            for (final s in side) ...[AppSpace.gapMd, s],
          ]),
        ),
      );
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: path),
      const SizedBox(width: AppSpace.md + AppSpace.hair),
      SizedBox(
        width: _kSideW,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, s) in side.indexed) ...[if (i > 0) AppSpace.gapMd, s],
        ]),
      ),
    ]);
  }

  Widget _hero(BuildContext context) {
    final w = widget;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final progress = w.total > 0 ? (w.done / w.total).clamp(0, 1).toDouble() : null;
    return AppHero(
      kicker: w.kicker,
      title: 'sb_lessons_title'.tr,
      subtitle: w.total > 0
          ? sbFill('sb_lessons_sub', {'teacher': w.teacher, 'done': sbDigits(w.done), 'total': sbDigits(w.total)})
          : w.teacher,
      // `.l1-hring`: the share done, on a wide hero only
      leading: !wide || progress == null ? null : _HeroRing(value: progress),
      leadingWide: _HeroRing.size,
      headAction: !wide || w.onBack == null
          ? null
          : _HeroButton(label: 'sb_lessons_subject_page'.tr, onTap: w.onBack!),
      wipe: false,
    );
  }

  Widget _card(BuildContext context) {
    final w = widget;
    final c = context.colors;
    if (w.steps.isEmpty) {
      return AppCard(
        child: AppEmpty(
          icon: Icons.video_library_outlined,
          title: 'sb_lessons_empty_t'.tr,
          message: 'sb_lessons_empty'.tr,
        ),
      );
    }
    final fold = _unfolded ? 0 : subjectFoldCount(w.steps);
    final progress = w.total > 0 ? (w.done / w.total).clamp(0, 1).toDouble() : null;
    final rows = <Widget>[
      if (subjectFoldCount(w.steps) > 0) _FoldRow(count: subjectFoldCount(w.steps), open: _unfolded, onTap: () => setState(() => _unfolded = !_unfolded)),
      for (final s in w.steps.skip(fold)) SubjectStepRow(key: ValueKey('lessons_step_${s.id}'), step: s, showJoin: true),
    ];
    return AppCard(
      title: 'sb_subj_path'.tr,
      action: progress == null
          ? null
          : _CountAction(children: [
              AppProgressRing(value: progress, showPercent: false, size: kSubjectCountRing),
              const SizedBox(width: AppSpace.xs),
              Flexible(
                child: Text(sbFill('sb_subj_path_count', {'done': sbDigits(w.done), 'total': sbDigits(w.total)}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: c.kit.warmTone.ink, fontWeight: FontWeight.w700)),
              ),
            ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.sm),
            AppFlipIn(index: i, group: 'subject_lessons', child: r),
          ],
        ],
      ),
    );
  }
}

/// The hero's ring: the share of the subject done, "٣٨٪ أنهيت".
class _HeroRing extends StatelessWidget {
  const _HeroRing({required this.value});

  final double value;

  static const double size = 92;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warm = AppAreaScope.of(context).btnA;
    return Stack(alignment: Alignment.center, children: [
      AppProgressRing(
        value: value,
        size: size,
        stroke: 7,
        showPercent: false,
        tone: KitTone(warm, c.onHero.withValues(alpha: .16), warm),
        semanticLabel: '${'sb_lessons_ring'.tr} ${appPercent((value * 100).round())}',
      ),
      ExcludeSemantics(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(appPercent((value * 100).round()),
              style: AppType.figure(context).copyWith(fontSize: 20, height: 1.1, fontWeight: FontWeight.w700, color: c.onHero)),
          Text('sb_lessons_ring'.tr,
              style: AppType.overline(context).copyWith(letterSpacing: 0, color: c.onHero.withValues(alpha: .75))),
        ]),
      ),
    ]);
  }
}

/// `.l1-hb`: a ghost button on the hero's glass.
class _HeroButton extends StatelessWidget {
  const _HeroButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.heroGlass,
      shape: StadiumBorder(side: BorderSide(color: c.heroGlassBorder, width: AppBorder.strong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: Center(
              widthFactor: 1,
              child: Text(label, style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.l1-fold`'s height and the side column's width (`.k-side2`).
const double _kFoldH = 50, _kSideW = 340;

/// "٥ دروس خلّصتها · اعرضها": the finished start in one dashed mint row.
class _FoldRow extends StatelessWidget {
  const _FoldRow({required this.count, required this.open, required this.onTap});

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ok = context.colors.kit.ok;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.nav),
        child: CustomPaint(
          foregroundPainter: SubjectDashedEdge(ok.color.withValues(alpha: .4), AppRadius.nav),
          child: Container(
          constraints: const BoxConstraints(minHeight: _kFoldH),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(
            color: ok.tint.withValues(alpha: .4),
            borderRadius: BorderRadius.circular(AppRadius.nav),
          ),
          child: Row(children: [
            Container(
              width: AppIconSize.xl,
              height: AppIconSize.xl,
              decoration: BoxDecoration(color: ok.color, shape: BoxShape.circle),
              child: Icon(Icons.check_rounded, color: context.colors.onHero, size: AppIconSize.sm),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                sbFill('sb_lessons_folded', {'n': sbLessons(count)}),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(fontSize: 13.5, color: ok.ink, fontWeight: FontWeight.w700),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing),
              child: Text((open ? 'sb_lessons_hide' : 'sb_lessons_show').tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(fontSize: 13.5, color: ok.ink, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: AppSpace.xxs),
            Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: ok.ink, size: AppIconSize.md),
          ]),
        ),
        ),
      ),
    );
  }
}

/// A card head's count (ring + "1 من 24 درس"): at most 45 % of the card, so a long count never pushes the title out.
class _CountAction extends StatelessWidget {
  const _CountAction({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .45),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      );
}
