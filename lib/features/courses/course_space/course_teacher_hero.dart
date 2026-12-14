// lib/features/courses/course_space/course_teacher_hero.dart
//
// The teacher's header of the one course page (the course desk C5, COURSE_PROFILE_PLAN §1.2 / §1.3 / §1.6): a slim
// masthead (back · «My courses» · ⋮ with the whole menu) on the canvas, then the BOOK BOX, the page's first box: the
// course's book (CourseStaffBook, the six figures live inside it and nowhere else), the badges, one quiet line for a
// draft, the title once, the teacher line, the ONE call to action (New session) and Edit course · Share. Plain values
// only, no provider (the layout harness pumps it): the teacher's screen maps its course into [CourseTeacherHeroData]
// and hands the widget to `CourseSpace.heroOverride`; the student's and the visitor's header (CourseSpaceHero) is
// untouched.
//
// The masthead is also its own widget, [CourseTeacherMasthead], for `CourseSpace.masthead` (then the hero is built
// with `withMasthead: false` and draws the book box only).
//
//   phone    masthead → box [ the closed cover centred (AppBookBox.phoneCover), opening in place
//            → badges · draft line · title · teacher → New session (full width) → Edit · Share ]
//   wide     masthead → box [ book (kSubjectBookWide; the room widens to the open spread, the text steps aside)
//            | badges · draft line · title · teacher · New session · Edit · Share ]
//
// No book (the fallback): the plain cover stands where the book was and the figures are the pills row under the
// teacher line. The subtitle and the ghost buttons are no longer drawn (the «About» box holds the description, the
// ⋮ holds Data Lab and Ask the documents); their fields stay for the callers.
//
// Motion: the restrained teacher set only (presses through the kit buttons, the book's own turn); nothing loops.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart'
    show CourseSpaceBadge, CourseSpaceButton, CourseSpaceTopAction, CourseCover, kCourseGutter;
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart'
    show kSubjectBookInfoMin, kSubjectBookSheet, kSubjectBookWide;

/// One figure of the bookless fallback's pills row ("8 students", "24 sessions").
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

  /// Set: the course's book stands first in the book box and holds the course's figures; [pills] are not drawn.
  final CourseStaffBookData? book;

  final String title;

  /// "My courses" (the masthead's label; tapping it goes back).
  final String crumbRoot;

  /// Not drawn any more (the «About» box holds the description); kept for the callers.
  final String? subtitle;
  final List<CourseSpaceBadge> badges;
  final String? teacherName;

  /// The teacher's second line after the name ("Grade 12 secondary").
  final String? teacherLine;
  final String? teacherImageUrl;

  /// The figures when there is no [book] (the fallback); a book holds them instead.
  final List<CourseTeacherPill> pills;
  final String imageUrl;
  final IconData coverIcon;
  final CourseSpaceButton? primary, secondary;

  /// Icon-only actions after Edit (Share).
  final List<CourseSpaceTopAction> icons;

  /// The masthead's ⋮ menu (About this page, ask the documents, Data Lab, the attendance switch, refresh), on every
  /// width.
  final List<CourseSpaceTopAction> menu;

  /// Not drawn any more: they were copies of two [menu] entries; kept for the callers.
  final List<CourseSpaceTopAction> ghosts;

  /// The "Preview" pill under the cover (a course with an intro reel).
  final String? previewLabel;
  final VoidCallback? onPreview;

  /// One quiet line under the badges (a draft says why nobody sees it).
  final String? notice;
  final VoidCallback? onBack, onCrumb;
}

/// The cover of the bookless fallback: a book in the role's colours, or the course picture when it has one.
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

/// The slim masthead: back · «My courses» · ⋮ with the whole [CourseTeacherHeroData.menu] (the title is not
/// repeated: it is on the cover and in the book box). Its own widget so `CourseSpace.masthead` can draw it full
/// width above the rail and the column; [CourseTeacherHero] draws it itself while `withMasthead` is true.
class CourseTeacherMasthead extends StatelessWidget {
  const CourseTeacherMasthead({super.key, required this.data, this.padding});

  final CourseTeacherHeroData data;

  /// Null: the phone's gutter and the status bar on top (the page's first row); the hero passes zero.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final back = data.onCrumb ?? data.onBack;
    final row = Row(children: [
      if (data.onBack != null) AppBackButton(onPressed: data.onBack),
      Expanded(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: back,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1,
                  child: Text(data.crumbRoot,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
      ),
      if (data.menu.isNotEmpty) _MoreMenu(actions: data.menu),
    ]);
    return Padding(
      padding: padding ??
          EdgeInsets.fromLTRB(kCourseGutter, MediaQuery.paddingOf(context).top + AppSpace.xs, kCourseGutter, 0),
      child: row,
    );
  }
}

class CourseTeacherHero extends StatelessWidget {
  const CourseTeacherHero({super.key, required this.data, this.wideAt = 720, this.withMasthead = true});

  final CourseTeacherHeroData data;

  /// False: the hero is the book box only ([CourseTeacherMasthead] is drawn elsewhere, e.g. `CourseSpace.masthead`).
  final bool withMasthead;

  /// From this width the book stands beside the text.
  final double wideAt;

  /// The wide book's width in a box whose inside is [inner] wide: the reference book (290) when the open spread
  /// still leaves the text its minimum beside it, smaller (never under the sheet's book) when it would not.
  static double wideBookW(double inner) =>
      ((inner - AppSpace.lg - kSubjectBookInfoMin) / 2).clamp(kSubjectBookSheet.width, kSubjectBookWide.width).toDouble();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.sizeOf(context).width;
        final wide = w >= wideAt;
        final top = wide || !withMasthead ? 0.0 : MediaQuery.paddingOf(context).top;
        // a phone's header runs edge to edge (its own gutter); the desk's column already sits in its gutter
        final gutter = wide ? 0.0 : kCourseGutter;
        final pad = wide ? AppSpace.cardWide : AppSpace.card;
        final inner = w - gutter * 2 - pad.horizontal;
        return Padding(
          padding: EdgeInsets.fromLTRB(gutter, withMasthead ? top + AppSpace.xs : 0, gutter, 0),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (withMasthead) ...[
              CourseTeacherMasthead(data: data, padding: EdgeInsets.zero),
              const SizedBox(height: AppSpace.sm),
            ],
            AppCard(
              key: const ValueKey('course_hero.book_box'),
              padding: pad,
              child: wide ? _wide(context, inner) : _narrow(context, inner),
            ),
          ]),
        );
      });

  // ── pieces ────────────────────────────────────────────────────────────────

  Widget _badges() => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final b in data.badges) _Badge(badge: b),
      ]);

  bool get _hasNotice => data.notice != null && data.notice!.isNotEmpty;

  /// The draft's one quiet line under the badges.
  Widget _notice(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      Icon(Icons.visibility_off_outlined, size: AppIconSize.sm, color: c.textMedium),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Text(data.notice!,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ),
    ]);
  }

  Widget _title(BuildContext context, {required bool wide}) {
    final c = context.colors;
    final style = (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.textDark);
    return Semantics(
      header: true,
      child: Text(data.title,
          key: const ValueKey('course_hero.title'), maxLines: 3, overflow: TextOverflow.ellipsis, style: style),
    );
  }

  Widget _teacher(BuildContext context) {
    final c = context.colors;
    final name = data.teacherName;
    if (name == null || name.isEmpty) return const SizedBox.shrink();
    final line = [name, if (data.teacherLine != null && data.teacherLine!.isNotEmpty) data.teacherLine!].join('، ');
    return Row(children: [
      _Avatar(name: name, imageUrl: data.teacherImageUrl),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textMedium)),
      ),
    ]);
  }

  /// The bookless fallback's figures.
  Widget _pills() => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final p in data.pills) _Pill(pill: p),
      ]);

  bool get _showPills => data.book == null && data.pills.isNotEmpty;

  Widget? _preview() => data.previewLabel != null && data.onPreview != null
      ? _PreviewPill(label: data.previewLabel!, onTap: data.onPreview!, onCard: true)
      : null;

  Widget _primary({required bool expand}) {
    final p = data.primary;
    if (p == null) return const SizedBox.shrink();
    return AppButton.primary(label: p.label, icon: p.icon, onPressed: p.onTap, size: AppButtonSize.lg, expand: expand);
  }

  Widget? _secondary({required bool expand}) {
    final s = data.secondary;
    if (s == null) return null;
    return AppButton.secondary(label: s.label, icon: s.icon, onPressed: s.onTap, size: AppButtonSize.lg, expand: expand);
  }

  List<Widget> _shareIcons() => [
        for (final a in data.icons) AppIconButton(icon: a.icon, tooltip: a.tooltip, onPressed: a.onTap),
      ];

  /// The text side of the box: badges · the draft line · the title · the teacher (· the fallback's pills).
  List<Widget> _identity(BuildContext context, {required bool wide}) => [
        if (data.badges.isNotEmpty) ...[_badges(), const SizedBox(height: AppSpace.sm)],
        if (_hasNotice) ...[_notice(context), const SizedBox(height: AppSpace.sm)],
        _title(context, wide: wide),
        const SizedBox(height: AppSpace.sm),
        _teacher(context),
        if (_showPills) ...[const SizedBox(height: AppSpace.md), _pills()],
      ];

  // ── layouts ───────────────────────────────────────────────────────────────

  Widget _narrow(BuildContext context, double inner) {
    final coverW = AppBookBox.phoneCover(inner);
    final preview = _preview();
    final secondary = _secondary(expand: true);
    final share = _shareIcons();
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      data.book != null
          // the closed cover centred with «Open the book» under it; a tap opens one page in place
          ? CourseStaffBook(data: data.book!, width: coverW, inPlace: true)
          : Center(
              child: SizedBox(
                width: coverW * .8,
                child: CourseTeacherCover(icon: data.coverIcon, imageUrl: data.imageUrl),
              ),
            ),
      if (preview != null) ...[const SizedBox(height: AppSpace.xs), Center(child: preview)],
      const SizedBox(height: AppSpace.md),
      ..._identity(context, wide: false),
      if (data.primary != null) ...[const SizedBox(height: AppSpace.md), _primary(expand: true)],
      if (secondary != null || share.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Row(children: [
          if (secondary != null) Expanded(child: secondary) else const Spacer(),
          for (final s in share) ...[const SizedBox(width: AppSpace.xs), s],
        ]),
      ],
    ]);
  }

  Widget _wide(BuildContext context, double inner) {
    final book = data.book;
    final bookW = wideBookW(inner);
    final preview = _preview();
    final secondary = _secondary(expand: false);
    Widget text() => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          ..._identity(context, wide: true),
          const SizedBox(height: AppSpace.lg),
          // a Wrap: «تعديل الدورة» moves to the next line rather than being cut on a narrow window
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (data.primary != null) _primary(expand: false),
            ?secondary,
            ..._shareIcons(),
          ]),
        ]);
    // the text stands centred against the book's height, so the box reads full rather than top-heavy
    Widget row(Widget lead) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          lead,
          const SizedBox(width: AppSpace.xl),
          Expanded(child: text()),
        ]);
    if (book == null) {
      final coverW = math.min(bookW, kSubjectBookSheet.width);
      return row(SizedBox(
        width: coverW,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CourseTeacherCover(icon: data.coverIcon, imageUrl: data.imageUrl),
          if (preview != null) ...[const SizedBox(height: AppSpace.sm), preview],
        ]),
      ));
    }
    return _WideBookRow(book: book, bookW: bookW, row: row, foot: preview);
  }
}

/// The wide box's row with the book: the book's room is one book wide while it is closed and widens to the open
/// spread with the cover's turn, so the text column steps aside and the spread never lies over the text. The book is
/// drawn over the row, at the start of that room.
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
            SizedBox(width: widget.bookW, child: Center(child: foot)),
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
    final fill = tone == null ? c.background : appTintOn(context, tone, surface: c.cardBg);
    final ink = tone == null ? c.textDark : appInkOn(context, tone, fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: tone == null ? Border.all(color: c.kit.line, width: AppBorder.hairline) : null,
      ),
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

/// A figure of the bookless fallback, on the card.
class _Pill extends StatelessWidget {
  const _Pill({required this.pill});

  final CourseTeacherPill pill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.control);
    final body = Container(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: radius,
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(pill.icon, size: AppIconSize.sm, color: c.textMedium),
        const SizedBox(width: AppSpace.xs),
        Text(appDigits(pill.value), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(pill.label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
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

/// The masthead's ⋮ menu: every entry on every width.
class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.actions});

  final List<CourseSpaceTopAction> actions;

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
              color: c.cardBg,
              border: Border.all(color: c.kit.line, width: AppBorder.hairline),
            ),
            child: Icon(Icons.more_horiz_rounded, size: AppIconSize.md, color: c.textDark),
          ),
        ),
      ),
    );
  }
}

/// "Preview": a pill with a play mark, glass over the fallback cover's foot, a primary tint under the book.
class _PreviewPill extends StatelessWidget {
  const _PreviewPill({required this.label, required this.onTap, this.onCard = false});

  final String label;
  final VoidCallback onTap;
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    final ink = onCard ? c.primary : c.onHero;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: onCard ? Color.alphaBlend(c.primaryTint, c.cardBg) : c.heroGlass,
        shape: RoundedRectangleBorder(
            borderRadius: radius, side: onCard ? BorderSide.none : BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: onCard ? AppTouch.min : 0),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: onCard ? AppSpace.md : AppSpace.xs, vertical: AppSpace.xxs),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.play_arrow_rounded, size: onCard ? AppIconSize.sm : AppIconSize.xs, color: ink),
                const SizedBox(width: AppSpace.xxs),
                Flexible(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
