// lib/features/courses/course_space/course_teacher_hero.dart
//
// The teacher's header of the one course page (Tea1Course, redesign T1): the teacher role's hero band, the crumb
// "My courses > title", the book cover on the end side, the badges, the title, the teacher line, the figures as
// glass pills, the ONE call to action (New session) with Edit course · Share · More under it, and one quiet notice
// (a draft says why nobody sees it). Plain values only, no provider (the layout harness pumps it): the teacher's
// screen maps its course into [CourseTeacherHeroData] and hands the widget to `CourseSpace.heroOverride`; the
// student's and the visitor's header (CourseSpaceHero) is untouched.
//
//   phone    top bar (back · title · share · more) → crumb → [badges · title · teacher · pills | cover]
//            → New session (full width) → Edit · Share · More
//   desktop  crumb → [actions column | badges · title · line · teacher | cover] → the pills row
//
// Motion: the restrained teacher set only (M9 presses through the kit buttons); nothing loops.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart'
    show CourseSpaceBadge, CourseSpaceButton, CourseSpaceTabBar, CourseSpaceTopAction, CourseCover;
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart'
    show kSubjectBookPhone, kSubjectBookSheet, kSubjectBookWide;

/// One figure of the pills row ("8 students", "24 sessions").
class CourseTeacherPill {
  const CourseTeacherPill({required this.icon, required this.value, required this.label, this.onTap});

  final IconData icon;
  final String value, label;
  final VoidCallback? onTap;
}

/// Everything the teacher's header shows.
class CourseTeacherHeroData {
  const CourseTeacherHeroData({
    required this.title,
    required this.crumbRoot,
    this.subtitle,
    this.badges = const [],
    this.teacherName,
    this.teacherLine,
    this.teacherImageUrl,
    this.pills = const [],
    this.imageUrl = '',
    this.coverIcon = Icons.menu_book_rounded,
    this.primary,
    this.secondary,
    this.icons = const [],
    this.menu = const [],
    this.ghosts = const [],
    this.previewLabel,
    this.onPreview,
    this.notice,
    this.onBack,
    this.onCrumb,
    this.book,
  });

  /// Set: the course's book (CP1) stands where the cover was and opens on the course's figures.
  final CourseStaffBookData? book;

  final String title;

  /// "My courses" (the crumb's first part; tapping it goes back).
  final String crumbRoot;
  final String? subtitle;
  final List<CourseSpaceBadge> badges;
  final String? teacherName;

  /// The teacher's second line after the name ("Grade 12 secondary").
  final String? teacherLine;
  final String? teacherImageUrl;
  final List<CourseTeacherPill> pills;
  final String imageUrl;
  final IconData coverIcon;
  final CourseSpaceButton? primary, secondary;

  /// Icon-only actions after Edit (Share).
  final List<CourseSpaceTopAction> icons;

  /// The ⋮ menu (refresh, ask the documents, Data Lab, the attendance switch …).
  final List<CourseSpaceTopAction> menu;

  /// Desktop: two dashed ghost buttons under Edit course (Data Lab, Ask the course documents). They stay in the ⋮ menu
  /// on a phone, where the design has no room for them.
  final List<CourseSpaceTopAction> ghosts;

  /// The cover's "Preview" pill (a course with an intro reel).
  final String? previewLabel;
  final VoidCallback? onPreview;
  final String? notice;
  final VoidCallback? onBack, onCrumb;
}

/// The cover of the hero: a book in the role's colours, or the course picture when it has one.
class CourseTeacherCover extends StatelessWidget {
  const CourseTeacherCover({super.key, required this.icon, this.imageUrl = '', this.previewLabel, this.onPreview});

  final IconData icon;
  final String imageUrl;

  /// The "Preview" pill at the foot of the cover (a course with an intro reel); null = none.
  final String? previewLabel;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.card);
    final Widget face = imageUrl.isNotEmpty
        ? CourseCover(imageUrl: imageUrl)
        // the reference's book: the role's gradient warming at one corner, a soft disc, the spine at the reading start
        : Stack(fit: StackFit.expand, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topEnd,
                  end: AlignmentDirectional.bottomStart,
                  stops: const [0, .62, 1],
                  colors: [set.btnB, set.btnA, c.kit.accent(AppAccent.sun).color],
                ),
              ),
            ),
            PositionedDirectional(
              top: -AppSpace.xl,
              end: -AppSpace.lg,
              child: Container(
                width: AppDashSize.ring + AppSpace.xl,
                height: AppDashSize.ring + AppSpace.xl,
                decoration: BoxDecoration(shape: BoxShape.circle, color: c.heroGlass),
              ),
            ),
            PositionedDirectional(
              top: 0,
              bottom: 0,
              start: 0,
              width: AppSpace.ml,
              child: ColoredBox(color: c.textDark.withValues(alpha: .16)),
            ),
            Center(child: Icon(icon, size: AppIconSize.hero, color: c.onHero)),
          ]);
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 0.78,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
            boxShadow: AppShadow.card(context),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(fit: StackFit.expand, children: [
              face,
              if (previewLabel != null && onPreview != null)
                PositionedDirectional(
                  start: AppSpace.xs,
                  end: AppSpace.xs,
                  bottom: AppSpace.xs,
                  child: _PreviewPill(label: previewLabel!, onTap: onPreview!),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class CourseTeacherHero extends StatelessWidget {
  const CourseTeacherHero({super.key, required this.data, this.wideAt = 720});

  final CourseTeacherHeroData data;

  /// From this width the actions move beside the title.
  final double wideAt;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.sizeOf(context).width;
        final wide = w >= wideAt;
        final top = wide ? 0.0 : MediaQuery.paddingOf(context).top;
        final hero = AppHeroSurface(
          child: Padding(
            // the hero runs on under the floating tab bar (CourseSpace)
            padding: EdgeInsets.fromLTRB(AppSpace.md, top + (wide ? AppSpace.lg : AppSpace.xs), AppSpace.md,
                AppSpace.lg + CourseSpaceTabBar.pillTail(context) + (wide ? 0 : AppCarvedHead.roomOf(context, wide: false))),
            child: wide ? _wide(context, w - AppSpace.md * 2) : _narrow(context, w - AppSpace.md * 2),
          ),
        );
        // D-1900: the phone band gets the carved S bottom
        return wide ? hero : AppCarvedHead(wide: false, child: hero);
      });

  // ── pieces ────────────────────────────────────────────────────────────────

  Widget _topBar(BuildContext context) {
    final c = context.colors;
    final share = data.icons;
    return Row(children: [
      if (data.onBack != null) AppBackButton(onHero: true, onPressed: data.onBack),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
          child: Text(data.title,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
        ),
      ),
      for (final a in share) AppIconButton(icon: a.icon, tooltip: a.tooltip, onPressed: a.onTap, onHero: true),
      if (data.menu.isNotEmpty) _MoreMenu(actions: data.menu, onHero: true),
    ]);
  }

  Widget _crumb(BuildContext context) {
    final c = context.colors;
    final style = AppType.meta(context).copyWith(color: c.onHeroMuted);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      InkWell(
        onTap: data.onCrumb ?? data.onBack,
        child: Text(data.crumbRoot, style: style),
      ),
      const SizedBox(width: AppSpace.xxs),
      Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: c.onHeroMuted),
      const SizedBox(width: AppSpace.xxs),
      Flexible(child: Text(data.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
    ]);
  }

  Widget _badges() => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final b in data.badges) _Badge(badge: b),
      ]);

  Widget _teacher(BuildContext context) {
    final c = context.colors;
    final name = data.teacherName;
    if (name == null || name.isEmpty) return const SizedBox.shrink();
    final line = [name, if (data.teacherLine != null && data.teacherLine!.isNotEmpty) data.teacherLine!].join('، ');
    return Row(children: [
      _Avatar(name: name, imageUrl: data.teacherImageUrl),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
      ),
    ]);
  }

  Widget _pills() => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final p in data.pills) _Pill(pill: p),
      ]);

  Widget _title(BuildContext context, {required bool wide}) {
    final c = context.colors;
    final style = (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.onHero);
    return Semantics(header: true, child: Text(data.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: style));
  }

  Widget _notice(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        child: Row(children: [
          Icon(Icons.visibility_outlined, size: AppIconSize.sm, color: c.kit.warmOnDark),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(data.notice!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: c.kit.warmOnDark)),
          ),
        ]),
      ),
    );
  }

  Widget _primary() {
    final p = data.primary;
    if (p == null) return const SizedBox.shrink();
    return AppButton.primary(label: p.label, icon: p.icon, onPressed: p.onTap, size: AppButtonSize.lg, expand: true);
  }

  Widget _ghosts() => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final g in data.ghosts) _GhostButton(action: g),
      ]);

  Widget _secondaryRow({required bool withMenu, bool wide = false}) {
    final s = data.secondary;
    // on desktop the ghost buttons carry Data Lab and Ask the documents: the ⋮ menu keeps the rest
    final menu = wide ? [for (final m in data.menu) if (!data.ghosts.contains(m)) m] : data.menu;
    return Row(children: [
      if (withMenu && menu.isNotEmpty) ...[_MoreMenu(actions: menu, onHero: true, round: true), const SizedBox(width: AppSpace.xs)],
      for (final a in data.icons) ...[
        AppIconButton(icon: a.icon, tooltip: a.tooltip, onPressed: a.onTap, onHero: true),
        const SizedBox(width: AppSpace.xs),
      ],
      if (s != null) Expanded(child: _GlassButton(label: s.label, icon: s.icon, onTap: s.onTap)),
    ]);
  }

  // ── layouts ───────────────────────────────────────────────────────────────

  Widget _narrow(BuildContext context, double w) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _topBar(context),
      const SizedBox(height: AppSpace.md),
      Align(alignment: AlignmentDirectional.centerStart, child: _crumb(context)),
      const SizedBox(height: AppSpace.sm),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        data.book != null
            ? _bookColumn(math.min(kSubjectBookPhone.width, w * 0.3), compact: true)
            : SizedBox(width: w * 0.26, child: CourseTeacherCover(
                icon: data.coverIcon, imageUrl: data.imageUrl, previewLabel: data.previewLabel, onPreview: data.onPreview)),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _badges(),
            const SizedBox(height: AppSpace.sm),
            _title(context, wide: false),
            const SizedBox(height: AppSpace.sm),
            _teacher(context),
          ]),
        ),
      ]),
      if (data.pills.isNotEmpty) ...[const SizedBox(height: AppSpace.md), _pills()],
      const SizedBox(height: AppSpace.md),
      _primary(),
      const SizedBox(height: AppSpace.xs),
      _secondaryRow(withMenu: true),
      if (data.notice != null && data.notice!.isNotEmpty) ...[const SizedBox(height: AppSpace.sm), _notice(context)],
    ]);
  }

  /// The book and, under it, the reel's Preview pill. [room] only keeps the book's place: the wide book is drawn
  /// over the row afterwards, so its open spread lies above the text beside it.
  Widget _bookColumn(double bookW, {bool compact = false, bool room = false}) {
    final size = courseStaffBookSize(bookW);
    return SizedBox(
      width: bookW,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        room
            ? SizedBox.fromSize(size: size)
            : SizedBox.fromSize(size: size, child: CourseStaffBook(data: data.book!, width: bookW, compact: compact)),
        if (data.previewLabel != null && data.onPreview != null) ...[
          const SizedBox(height: AppSpace.sm),
          _PreviewPill(label: data.previewLabel!, onTap: data.onPreview!),
        ],
      ]),
    );
  }

  /// The wide book's width: the cover's share of the row, never under the sheet's book nor over 3/4 of the
  /// reference one.
  static double _wideBookW(double w) => (w * 0.14).clamp(kSubjectBookSheet.width, kSubjectBookWide.width * .75);

  Widget _wide(BuildContext context, double w) {
    final sub = data.subtitle;
    final book = data.book;
    Widget row(Widget lead) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        lead,
        const SizedBox(width: AppSpace.lg),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _badges(),
            const SizedBox(height: AppSpace.sm),
            _title(context, wide: true),
            if (sub != null && sub.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: context.colors.onHeroMuted)),
            ],
            const SizedBox(height: AppSpace.sm),
            _teacher(context),
            if (data.pills.isNotEmpty) ...[const SizedBox(height: AppSpace.md), _pills()],
            if (data.notice != null && data.notice!.isNotEmpty) ...[const SizedBox(height: AppSpace.sm), IntrinsicWidth(child: _notice(context))],
          ]),
        ),
        const SizedBox(width: AppSpace.lg),
        // the action column keeps its 22 % share, but grows (up to a third of the row) when a label such as
        // «تعديل الدورة» needs more room, so a mid-width window never cuts the primary button's text
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: w * 0.22, maxWidth: w * 0.33),
          child: IntrinsicWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _primary(),
              const SizedBox(height: AppSpace.xs),
              _secondaryRow(withMenu: true, wide: true),
              if (data.ghosts.isNotEmpty) ...[const SizedBox(height: AppSpace.xs), _ghosts()],
            ]),
          ),
        ),
      ]);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(alignment: AlignmentDirectional.centerStart, child: _crumb(context)),
      const SizedBox(height: AppSpace.sm),
      book == null
          ? row(SizedBox(width: w * 0.14, child: CourseTeacherCover(
              icon: data.coverIcon, imageUrl: data.imageUrl, previewLabel: data.previewLabel, onPreview: data.onPreview)))
          : _WideBookRow(
              book: book,
              bookW: _wideBookW(w),
              row: row,
              foot: data.previewLabel != null && data.onPreview != null
                  ? _PreviewPill(label: data.previewLabel!, onTap: data.onPreview!)
                  : null,
            ),
    ]);
  }
}

/// The wide header's row with the book (CP1): the book's room is one book wide while it is closed and widens to
/// the open spread with the cover's turn, so the title column steps aside and the spread never lies over the text.
/// The book is drawn over the row, at the start of that room.
class _WideBookRow extends StatefulWidget {
  const _WideBookRow({required this.book, required this.bookW, required this.row, this.foot});

  final CourseStaffBookData book;
  final double bookW;
  final Widget Function(Widget lead) row;

  /// Under the book (the reel's Preview pill).
  final Widget? foot;

  @override
  State<_WideBookRow> createState() => _WideBookRowState();
}

class _WideBookRowState extends State<_WideBookRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final size = courseStaffBookSize(widget.bookW);
    final foot = widget.foot;
    final lead = TweenAnimationBuilder<double>(
      tween: Tween(end: _open ? 2 : 1),
      // the cover's own turn: twice the slow step, nothing under Reduce motion
      duration: AppMotion.of(context).slow * 2,
      curve: Curves.easeInOutCubic,
      builder: (context, k, _) => SizedBox(
        width: widget.bookW * k,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: size.height),
          if (foot != null) ...[
            const SizedBox(height: AppSpace.sm),
            SizedBox(width: widget.bookW, child: foot),
          ],
        ]),
      ),
    );
    return Stack(clipBehavior: Clip.none, children: [
      widget.row(lead),
      PositionedDirectional(
        start: 0,
        top: 0,
        width: widget.bookW * 2,
        height: size.height,
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: CourseStaffBook(
            data: widget.book,
            width: widget.bookW,
            onOpenChanged: (v) {
              if (mounted && v != _open) setState(() => _open = v);
            },
          ),
        ),
      ),
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Small parts
// ═════════════════════════════════════════════════════════════════════════════

class _Badge extends StatelessWidget {
  const _Badge({required this.badge});

  final CourseSpaceBadge badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = badge.color;
    final fill = tone == null ? c.cardBg : appTintOn(context, tone, surface: c.cardBg);
    final ink = tone == null ? c.textDark : appInkOn(context, tone, fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (badge.icon != null) ...[Icon(badge.icon, size: AppIconSize.xs, color: ink), const SizedBox(width: AppSpace.xxs)],
        Flexible(
          child: Text(badge.label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.pill});

  final CourseTeacherPill pill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.control);
    final body = Container(
      constraints: const BoxConstraints(minHeight: AppIconSize.hero),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: radius,
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(pill.icon, size: AppIconSize.sm, color: c.onHeroMuted),
        const SizedBox(width: AppSpace.xs),
        Text(appDigits(pill.value), style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(pill.label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        ),
      ]),
    );
    if (pill.onTap == null) return Semantics(container: true, child: body);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(borderRadius: radius, onTap: pill.onTap, child: body),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.imageUrl});

  final String name;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final letter = name.trim().isEmpty ? '' : name.withoutTitle.characters.first;
    final url = imageUrl;
    return Container(
      width: AppIconSize.hero,
      height: AppIconSize.hero,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: url == null || url.isEmpty ? AppAreaScope.of(context).button : null,
        image: url == null || url.isEmpty ? null : DecorationImage(image: NetworkImage(url), fit: BoxFit.cover),
      ),
      child: url == null || url.isEmpty
          ? Text(letter, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))
          : null,
    );
  }
}

/// A glass outline button on the band (Edit course).
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            height: AppTouch.min,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            decoration: BoxDecoration(
              color: c.heroGlass,
              borderRadius: radius,
              border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
              ),
              if (icon != null) ...[const SizedBox(width: AppSpace.xs), Icon(icon, size: AppIconSize.sm, color: c.onHero)],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The ⋮ menu of the band.
class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.actions, required this.onHero, this.round = false});

  final List<CourseSpaceTopAction> actions;
  final bool onHero;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = [
      for (final a in actions)
        if (a.featureKey == null || !AppConfig.disableList.contains(a.featureKey)) a,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<int>(
      tooltip: AppConfig.lang == 'ar' ? 'المزيد' : 'More',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
      onSelected: (i) => shown[i].onTap(),
      itemBuilder: (_) => [
        for (final (i, a) in shown.indexed)
          PopupMenuItem<int>(
            value: i,
            child: Row(children: [
              Icon(a.icon, size: AppIconSize.md, color: a.color ?? c.textMedium),
              const SizedBox(width: AppSpace.sm),
              Flexible(child: Text(a.tooltip, style: AppType.row(context))),
            ]),
          ),
      ],
      child: SizedBox(
        width: AppTouch.min,
        height: AppTouch.min,
        child: Center(
          child: Container(
            width: AppIconButton.heroSize,
            height: AppIconButton.heroSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.heroGlass,
              border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
            ),
            child: Icon(Icons.more_horiz_rounded, size: AppIconSize.md, color: c.onHero),
          ),
        ),
      ),
    );
  }
}

/// "Preview" over the foot of the cover: a glass pill with a play mark.
class _PreviewPill extends StatelessWidget {
  const _PreviewPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.heroGlass,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(
                child: Text(label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: AppSpace.xxs),
              Icon(Icons.play_arrow_rounded, size: AppIconSize.xs, color: c.onHero),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A dashed ghost button on the band (Data Lab, Ask the course documents).
class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.action});

  final CourseSpaceTopAction action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.control);
    return Semantics(
      button: true,
      label: action.tooltip,
      child: CustomPaint(
        foregroundPainter: _DashedRRect(color: c.heroGlassBorder, radius: AppRadius.control),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: action.onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(action.icon, size: AppIconSize.sm, color: c.onHeroMuted),
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(action.tooltip,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  const _DashedRRect({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.hairline;
    const dash = AppSpace.xs, gap = AppSpace.xxs + 1;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, (d + dash).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect o) => o.color != color || o.radius != radius;
}
