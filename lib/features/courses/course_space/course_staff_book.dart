// lib/features/courses/course_space/course_staff_book.dart
//
// The course's book on the staff's header (CP1, the course desk C2): the teacher, a supervisor or an admin who opens
// the course page sees the course as the same book the student sees (SubjectBook + SubjectBookStage, D-1929), and
// the book opens on the course's figures. The staff book draws its OWN inside page («أرقام الدورة»): up to six
// tiles (students, earnings, classes, hours, price, rating), each with its footer, its mini bars or its tap; the
// cover's back is the student book's picture page with the classes done as a ring. A draft wears «مسودة» as a
// ribbon across the cover's head. Plain values only, no provider and no request of its own: the screen hands over
// the numbers its header already holds.
//
//   wide      the book stands at the start of the header; a resting mouse opens it (it closes when the mouse leaves
//             the spread), a tap holds it open or closes it, Enter / Space toggle it. The open spread fills the stage
//             toward the end, over the text beside it.
//   compact   the small book beside the title: a tap, Enter or Space opens the spread in a sheet.
//   inPlace   the phone's book box (option A): the closed cover stands centred at [CourseStaffBook.width] with
//             «افتح الكتاب» under it; a tap, Enter or Space folds the cover to a slim strip (title · ✕) and one
//             paper page unfolds at its natural height: the figures in two columns, then the classes done.
//
// Motion: the stage's own cover turn (twice the slow step), the in-place page's size change (the slow step);
// nothing under Reduce motion.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;
import 'package:flutter_education_app/design/motion/motion.dart' show AppPop, AppWobble;
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart';

/// A figure tile's tint: the brand's petrol, its orange, or the plain paper (never purple or pink).
enum CourseBookTone { petrol, orange, neutral }

/// One figure on the book's inside page (it mirrors `CourseSpaceStat`).
class CourseBookStat {
  const CourseBookStat({
    required this.icon,
    required this.value,
    required this.label,
    this.tone = CourseBookTone.neutral,
    this.footer,
    this.bars,
    this.barsCaption,
    this.onTap,
    this.warn = false,
  });

  final IconData icon;
  final String value, label;
  final CourseBookTone tone;

  /// The hint under the figure («8 محاضرة · 4 سكشن»).
  final String? footer;

  /// Recent values, oldest first (the earnings' last 8 weeks), and their caption («آخر 8 أسابيع»).
  final List<num>? bars;
  final String? barsCaption;

  /// The tile opens something (the students tile → الطلاب); it wears a chevron and is a full touch target.
  final VoidCallback? onTap;

  /// Something here is late: the figure turns to the danger ink.
  final bool warn;

  /// What a screen reader hears for this figure.
  String get spoken => [value, label, if (footer != null && footer!.isNotEmpty) footer!].join(' ');
}

/// Everything the staff's book shows.
class CourseStaffBookData {
  const CourseStaffBookData({
    required this.title,
    this.subject,
    this.grade,
    this.teacher,
    this.imageUrl = '',
    this.stats = const [],
    this.progress,
    this.progressLabel,
    this.draft = false,
  });

  final String title;

  /// The server's subject (slug or name): the cover's colour.
  final String? subject, grade, teacher;
  final String imageUrl;

  /// Up to six: the inside page draws them in two columns.
  final List<CourseBookStat> stats;

  /// The classes done (0..1) on the picture page, and its line.
  final double? progress;
  final String? progressLabel;

  /// Not published yet: «مسودة» lies across the cover's head.
  final bool draft;

  /// What a screen reader says before the tap hint: the title and every figure (where the figures are heard once).
  String get spoken => appDigits([
        title,
        if (draft) 'a2_bk_st_draft'.tr,
        if (stats.isNotEmpty) '${'cp1_book_figures'.tr}: ${[for (final s in stats) s.spoken].join('، ')}',
        if (progressLabel != null && progressLabel!.isNotEmpty) progressLabel!,
      ].join('. '));
}

/// The closed book's size for a width.
Size courseStaffBookSize(double width) => subjectBookSize(width);

class CourseStaffBook extends StatefulWidget {
  const CourseStaffBook({
    super.key,
    required this.data,
    required this.width,
    this.compact = false,
    this.inPlace = false,
    this.startOpen = false,
    this.onOpenChanged,
  });

  /// The book starts to open or to close (the hero widens the book's room with it).
  final ValueChanged<bool>? onOpenChanged;

  final CourseStaffBookData data;

  /// The closed book's width; a wide book's stage is twice that. In place: the closed cover's width (the box picks
  /// it, about 55 % of its width).
  final double width;

  /// The small book beside the title: it opens in a sheet.
  final bool compact;

  /// The phone's book box: it opens in place into one page at its natural height (wins over [compact]).
  final bool inPlace;

  /// Open from the first frame (renders, tests).
  final bool startOpen;

  @override
  State<CourseStaffBook> createState() => _CourseStaffBookState();
}

class _CourseStaffBookState extends State<CourseStaffBook> {
  late bool _open = widget.startOpen && (widget.inPlace || !widget.compact);
  bool _focused = false;

  CourseStaffBookData get d => widget.data;

  bool get _sheet => widget.compact && !widget.inPlace;

  Widget _book(SubjectBookFace face, Size size) {
    if (face == SubjectBookFace.inside) return CourseFiguresPage(data: d, size: size);
    final book = SubjectBook(
      title: d.title,
      subject: d.subject,
      grade: d.grade,
      teacher: d.teacher,
      progress: d.progress,
      progressLabel: d.progressLabel == null ? null : appDigits(d.progressLabel!),
      imageUrl: d.imageUrl,
      face: face,
      size: size,
      showOpenChip: !widget.compact && !widget.inPlace && size.width >= kSubjectBookWide.width,
    );
    if (face != SubjectBookFace.cover || !d.draft) return book;
    return Stack(clipBehavior: Clip.none, children: [book, _DraftRibbon(size: size)]);
  }

  void _toggle() {
    if (_sheet) {
      _openSheet();
      return;
    }
    setState(() => _open = !_open);
    // the stage tells its own turns; in place the page swaps at once
    if (widget.inPlace) widget.onOpenChanged?.call(_open);
  }

  void _openSheet() => showAppSheet<void>(
        context,
        (sheet) => AppAreaScope(
          area: AppArea.learn,
          child: SubjectBookSheet(book: _book, onClose: () => Navigator.of(sheet).maybePop()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = courseStaffBookSize(widget.width);
    final Widget body;
    if (widget.inPlace) {
      body = _InPlaceBook(data: d, open: _open, size: size, onToggle: _toggle, cover: (s) => _book(SubjectBookFace.cover, s));
    } else {
      final stage = SubjectBookStage(
        open: _open,
        onToggle: _toggle,
        closed: size,
        hint: false,
        opensToEnd: !widget.compact,
        auto: !widget.compact,
        followScroll: false,
        semanticsLabel: d.spoken,
        onShownChanged: widget.onOpenChanged,
        book: _book,
      );
      body = Stack(clipBehavior: Clip.none, children: [
        stage,
        // the keyboard's ring around the closed book
        if (_focused)
          PositionedDirectional(
            start: -AppSpace.xxs,
            top: -AppSpace.xxs,
            width: size.width + AppSpace.xxs * 2,
            height: size.height + AppSpace.xxs * 2,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: c.onHero, width: AppBorder.focus),
                ),
              ),
            ),
          ),
      ]);
    }
    return FocusableActionDetector(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          _toggle();
          return null;
        }),
      },
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      mouseCursor: SystemMouseCursors.click,
      child: widget.inPlace && _focused
          ? DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: c.primary, width: AppBorder.focus),
              ),
              child: body,
            )
          : body,
    );
  }
}

/// «مسودة» across the cover's head, under the gold bookmark ribbon.
class _DraftRibbon extends StatelessWidget {
  const _DraftRibbon({required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(AppAccent.sun);
    final small = size.width < kSubjectBookSheet.width;
    return PositionedDirectional(
      start: small ? AppSpace.xs : AppSpace.lg,
      end: 0,
      top: size.height * (small ? .12 : .2),
      child: IgnorePointer(
        child: Container(
          padding: EdgeInsets.symmetric(vertical: small ? AppSpace.hair : AppSpace.xxs, horizontal: AppSpace.sm),
          decoration: BoxDecoration(
            color: tone.tint,
            boxShadow: AppShadow.card(context),
            borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(AppSpace.xxs)),
          ),
          child: Text(
            'a2_bk_st_draft'.tr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: (small ? AppType.overline(context) : AppType.label(context))
                .copyWith(color: tone.ink, fontWeight: FontWeight.w700, letterSpacing: 0),
          ),
        ),
      ),
    );
  }
}

/// The staff book's inside page «أرقام الدورة»: the figures in two columns, the rows sharing the page's height (the
/// stage draws it at the reference size and scales it). Public so a render can show the page alone.
class CourseFiguresPage extends StatelessWidget {
  const CourseFiguresPage({super.key, required this.data, required this.size});

  final CourseStaffBookData data;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = data.stats.take(6).toList();
    final rows = (shown.length + 1) ~/ 2;
    final pad = size.width < kSubjectBookWide.width ? AppSpace.sm : AppSpace.lg;
    const gap = AppSpace.xs;
    return SizedBox.fromSize(
      size: size,
      child: Container(
        padding: EdgeInsets.all(pad),
        decoration: BoxDecoration(
          color: c.kit.warmTone.tint,
          borderRadius: const BorderRadiusDirectional.horizontal(
            start: Radius.circular(AppSpace.xxs),
            end: Radius.circular(AppRadius.tile),
          ),
          boxShadow: AppShadow.card(context),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('cp1_book_figures'.tr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          const SizedBox(height: gap),
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: gap),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var k = 0; k < 2; k++) ...[
                  if (k > 0) const SizedBox(width: gap),
                  Expanded(
                    child: r * 2 + k < shown.length
                        ? AppPop(
                            delay: Duration(milliseconds: 100 * (r * 2 + k)),
                            child: CourseFigureTile(stat: shown[r * 2 + k], index: r * 2 + k, fixed: true),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ]),
            ),
          ],
          if (rows == 0) const Spacer(),
        ]),
      ),
    );
  }
}

/// One figure: the icon (and a chevron when it opens something), the value, the label, then its footer or its mini
/// bars. [fixed]: a tile of a fixed-shape page, whose content scales down instead of spilling out; otherwise the tile
/// takes its natural height (at least a touch target).
class CourseFigureTile extends StatelessWidget {
  const CourseFigureTile({super.key, required this.stat, required this.index, this.fixed = false});

  final CourseBookStat stat;
  final int index;
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final orange = appTintOn(context, c.accent2Base, surface: c.cardBg);
    final (fill, ink) = switch (stat.tone) {
      CourseBookTone.petrol => (Color.alphaBlend(c.primaryTint, c.cardBg), c.primary),
      CourseBookTone.orange => (orange, appInkOn(context, c.accent2Base, orange)),
      CourseBookTone.neutral => (c.cardBg, c.textDark),
    };
    final radius = BorderRadius.circular(AppRadius.tile);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(stat.icon, size: AppIconSize.sm, color: ink),
          const Spacer(),
          if (stat.onTap != null) Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: ink),
        ]),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(appDigits(stat.value),
              maxLines: 1,
              style: (fixed ? AppType.figureLarge(context) : AppType.figure(context))
                  .copyWith(color: stat.warn ? c.danger : ink)),
        ),
        Text(appDigits(stat.label),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
        if (stat.footer != null && stat.footer!.isNotEmpty)
          Text(appDigits(stat.footer!),
              maxLines: fixed ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.textLight)),
        if (stat.bars != null && stat.bars!.length > 1) ...[
          const SizedBox(height: AppSpace.xxs),
          AppMiniBars(
            values: stat.bars!,
            color: ink,
            caption: stat.barsCaption == null ? null : appDigits(stat.barsCaption!),
          ),
        ],
      ],
    );
    // a fixed-shape tile: large text scales the content down instead of spilling out
    final Widget inner = fixed
        ? LayoutBuilder(
            builder: (context, box) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(width: box.maxWidth, child: content),
            ),
          )
        : content;
    final tile = Container(
      key: ValueKey('course_book.stat.$index'),
      constraints: BoxConstraints(minHeight: AppTouch.min / SubjectBookScale.of(context)),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        border: stat.tone == CourseBookTone.neutral ? Border.all(color: c.kit.line, width: AppBorder.hairline) : null,
      ),
      child: inner,
    );
    if (stat.onTap == null) return tile;
    return Semantics(
      button: true,
      container: true,
      label: appDigits(stat.spoken),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: radius, onTap: stat.onTap, child: tile),
      ),
    );
  }
}

/// The phone's book: the closed cover centred with «افتح الكتاب» under it, or, open, the cover folded to a strip
/// over one paper page at its natural height.
class _InPlaceBook extends StatelessWidget {
  const _InPlaceBook({required this.data, required this.open, required this.size, required this.onToggle, required this.cover});

  final CourseStaffBookData data;
  final bool open;
  final Size size;
  final VoidCallback onToggle;
  final Widget Function(Size size) cover;

  /// A face drawn at the reference size and scaled to the book, as the stage does (the small cover has its own).
  Widget _cover() {
    if (size.width < kSubjectBookSheet.width) return cover(size);
    final ref = size.width < kSubjectBookWide.width ? kSubjectBookWide : size;
    return SizedBox.fromSize(
      size: size,
      child: FittedBox(child: SubjectBookScale(scale: size.width / ref.width, child: cover(ref))),
    );
  }

  Widget _closed(BuildContext context) {
    final c = context.colors;
    return Column(
      key: const ValueKey('course_book.closed'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: false,
          label: '${data.spoken}. ${'sb_subj_tap_book_hint'.tr}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: AppWobble(child: _cover()),
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        // the hint is part of the book's button above for a screen reader
        ExcludeSemantics(
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.auto_stories_rounded, size: AppIconSize.sm, color: c.primary),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(
                    child: Text('cd_book_open'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(color: c.primary, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _strip(BuildContext context) {
    final s = subjectColors(context, data.subject);
    final c = context.colors;
    return Semantics(
      button: true,
      expanded: true,
      label: '${appDigits(data.title)}. ${'sb_subj_close_book'.tr}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onToggle,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xxs),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [Color.lerp(s.tone.color, c.onHero, .28)!, s.tone.color],
            ),
            // the folded cover's spine: the gold edge at the start
            border: BorderDirectional(start: BorderSide(color: c.kit.accent(AppAccent.sun).color, width: AppSpace.xxs)),
          ),
          child: Row(children: [
            Expanded(
              child: Text(data.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyStrong(context).copyWith(color: s.fg)),
            ),
            if (data.draft) ...[
              const SizedBox(width: AppSpace.xs),
              Flexible(child: Text('a2_bk_st_draft'.tr,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: s.fg, fontWeight: FontWeight.w700))),
            ],
            SizedBox.square(
              dimension: AppTouch.min,
              child: Icon(Icons.close_rounded, size: AppIconSize.md, color: s.fg),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _open(BuildContext context) {
    final c = context.colors;
    final shown = data.stats.take(6).toList();
    const gap = AppSpace.xs;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Container(
      key: const ValueKey('course_book.open'),
      decoration: BoxDecoration(color: c.kit.warmTone.tint, borderRadius: radius, boxShadow: AppShadow.card(context)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _strip(context),
          Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('cp1_book_figures'.tr,
                    style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                const SizedBox(height: gap),
                for (var r = 0; r * 2 < shown.length; r++) ...[
                  if (r > 0) const SizedBox(height: gap),
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (var k = 0; k < 2; k++) ...[
                        if (k > 0) const SizedBox(width: gap),
                        Expanded(
                          child: r * 2 + k < shown.length
                              ? CourseFigureTile(stat: shown[r * 2 + k], index: r * 2 + k)
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ]),
                  ),
                ],
                if (data.progress != null) ...[
                  const SizedBox(height: AppSpace.md),
                  Row(children: [
                    AppProgressRing(value: data.progress!, size: AppDashSize.ringSm),
                    const SizedBox(width: AppSpace.sm),
                    if (data.progressLabel != null)
                      Expanded(
                        child: Text(appDigits(data.progressLabel!),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                      ),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final motion = AppMotion.of(context);
    return AnimatedSize(
      duration: motion.slow,
      curve: AppEase.out,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: motion.slow,
        switchInCurve: AppEase.out,
        switchOutCurve: AppEase.out,
        layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: child),
        ),
        child: open ? _open(context) : _closed(context),
      ),
    );
  }
}
