// lib/features/teachers/offer/package_course_strip.dart — the package form's first question (plan W32, A1): the
// teacher's courses side by side in one row. A finger or the mouse drags it, the wheel moves it while it has room (then
// the page scrolls on), and the two arrows beside the title page it on a wide window. The chosen card wears the ring and
// the check and stays in view, so another course is one tap away. Plain values.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_dashed.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show teaGlow;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/course_packages/my_courses_section.dart' show packagesCountText;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

const double _newWidth = 124, _band = 76, _disc = 24;

/// The arrows are drawn from this window width (a phone scrolls with the finger).
const double _arrowsFrom = 700;

/// A phone's cards are a little narrower: two of 168 filled a 390 px row to its edge, and the third course was not seen.
double _cardWidth(BuildContext context) => MediaQuery.sizeOf(context).width >= _arrowsFrom ? 168 : 148;

class PackageCourseStrip extends StatefulWidget {
  const PackageCourseStrip({
    super.key,
    required this.courses,
    required this.onPick,
    this.selectedId,
    this.packageCounts = const {},
    this.onNewCourse,
    this.loading = false,
    this.error,
    this.inset = 0,
  });

  final List<CourseBrief> courses;
  final int? selectedId;
  final ValueChanged<CourseBrief> onPick;

  /// Course id → (packages, the open ones); a course left out shows no count.
  final Map<int, (int, int)> packageCounts;
  final VoidCallback? onNewCourse;
  final bool loading;
  final String? error;

  /// The card's side padding, kept by the title and the first card while the row runs to the card's edges.
  final double inset;

  @override
  State<PackageCourseStrip> createState() => _PackageCourseStripState();
}

class _PackageCourseStripState extends State<PackageCourseStrip> {
  final _scroll = ScrollController();

  /// Room to move back / on (the arrows); no room either way = no arrows.
  bool _back = false, _on = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_measure);
    _afterLayout(jump: true);
  }

  @override
  void didUpdateWidget(covariant PackageCourseStrip old) {
    super.didUpdateWidget(old);
    if (old.selectedId != widget.selectedId || old.courses.length != widget.courses.length || old.loading != widget.loading) {
      _afterLayout(jump: old.loading);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _afterLayout({bool jump = false}) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _reveal(jump: jump);
        _measure();
      });

  void _measure() {
    if (!mounted || !_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final p = _scroll.position;
    final back = p.pixels > p.minScrollExtent + 1, on = p.pixels < p.maxScrollExtent - 1;
    if (back != _back || on != _on) {
      setState(() {
        _back = back;
        _on = on;
      });
    }
  }

  /// The chosen card in the middle of the row, when it is not whole on screen.
  void _reveal({required bool jump}) {
    final i = widget.courses.indexWhere((c) => c.id == widget.selectedId);
    if (i < 0 || !_scroll.hasClients) return;
    final p = _scroll.position;
    final start = widget.inset + i * (_cardWidth(context) + AppSpace.sm);
    if (start >= p.pixels && start + _cardWidth(context) <= p.pixels + p.viewportDimension) return;
    _go(start - (p.viewportDimension - _cardWidth(context)) / 2, jump: jump);
  }

  void _go(double to, {bool jump = false}) {
    final p = _scroll.position;
    final at = to.clamp(p.minScrollExtent, p.maxScrollExtent);
    final d = AppMotion.of(context).base;
    if (jump || d == Duration.zero) {
      _scroll.jumpTo(at);
    } else {
      _scroll.animateTo(at, duration: d, curve: AppMotion.curve);
    }
  }

  void _page(int way) {
    if (_scroll.hasClients) _go(_scroll.position.pixels + way * _scroll.position.viewportDimension * .8);
  }

  /// The plain wheel moves the row while it has room; sideways and shift + wheel are the scrollable's own.
  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || !_scroll.hasClients) return;
    final dy = e.scrollDelta.dy;
    if (dy == 0 || e.scrollDelta.dx != 0 || HardwareKeyboard.instance.isShiftPressed) return;
    final p = _scroll.position;
    final to = (p.pixels + dy).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (to == p.pixels) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      if (_scroll.hasClients) _scroll.jumpTo(to);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final arrows = MediaQuery.sizeOf(context).width >= _arrowsFrom && (_back || _on);
    final cards = <Widget>[
      if (widget.loading)
        for (var i = 0; i < 3; i++) const _SkeletonCard()
      else ...[
        for (final course in widget.courses)
          _CourseCard(
            key: ValueKey('package.course.${course.id}'),
            course: course,
            count: widget.packageCounts[course.id],
            selected: course.id == widget.selectedId,
            onTap: () => widget.onPick(course),
          ),
        if (widget.onNewCourse != null) _NewCourseCard(key: const ValueKey('package.course.new'), onTap: widget.onNewCourse!),
      ],
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: EdgeInsets.symmetric(horizontal: widget.inset),
        child: Row(children: [
          Expanded(child: Text('pkn_pick_course'.tr, style: AppType.section(context))),
          if (arrows) ...[
            AppIconButton(
              key: const ValueKey('package.course.prev'),
              icon: Icons.chevron_left_rounded,
              tooltip: 'previous_question'.tr,
              onPressed: _back ? () => _page(-1) : null,
            ),
            AppIconButton(
              key: const ValueKey('package.course.next'),
              icon: Icons.chevron_right_rounded,
              tooltip: 'next_question'.tr,
              onPressed: _on ? () => _page(1) : null,
            ),
          ],
        ]),
      ),
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
          return false;
        },
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(dragDevices: kAppDragDevices, scrollbars: false),
          child: Listener(
            onPointerSignal: _wheel,
            child: SingleChildScrollView(
              key: const ValueKey('package.course.strip'),
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              // the chosen card's ring and glow are not cut
              padding: EdgeInsets.fromLTRB(widget.inset, AppSpace.xxs, widget.inset, AppSpace.md),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, w) in cards.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), w],
                ]),
              ),
            ),
          ),
        ),
      ),
      if (widget.error != null)
        Padding(
          padding: EdgeInsets.fromLTRB(widget.inset, 0, widget.inset, AppSpace.sm),
          child: Text(widget.error!, key: const ValueKey('package.error.course'), style: AppType.meta(context).copyWith(color: c.danger)),
        ),
    ]);
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({super.key, required this.course, required this.selected, required this.onTap, this.count});

  final CourseBrief course;
  final (int, int)? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final tone = subjectColors(context, course.subjectAr.isNotEmpty ? course.subjectAr : course.subjectEn).tone;
    final sub = [course.subject, course.grade].where((x) => x.isNotEmpty).join(' · ');
    final radius = BorderRadius.circular(AppRadius.tile);
    final n = count;
    // the subject's own colour when the course has no picture
    final plain = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [tone.tint, Color.lerp(tone.tint, tone.color, .35)!]),
      ),
      child: Center(child: Icon(Icons.menu_book_rounded, size: AppIconSize.xl, color: tone.ink)),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: [course.name, sub, if (n != null) packagesCountText(n.$1, n.$2)].where((x) => x.isNotEmpty).join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: AppPressScale(
        child: Container(
          width: _cardWidth(context),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: radius,
            border: Border.all(color: selected ? set.a : c.kit.line, width: selected ? AppBorder.focus : AppBorder.strong),
            boxShadow: selected ? teaGlow(set.a) : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  height: _band,
                  child: Stack(fit: StackFit.expand, children: [
                    if (course.imageUrl case final url?) AppNetworkImage(url: url, fit: BoxFit.cover, fallback: plain) else plain,
                    if (selected)
                      PositionedDirectional(
                        top: AppSpace.xs,
                        end: AppSpace.xs,
                        child: Container(
                          width: _disc,
                          height: _disc,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: set.a, border: Border.all(color: c.cardBg, width: AppBorder.strong)),
                          child: Icon(Icons.check_rounded, size: AppIconSize.xs, color: c.onHero),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(course.name.isEmpty ? course.subject : course.name,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                    if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    if (n != null)
                      Text(packagesCountText(n.$1, n.$2), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: set.ink)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewCourseCard extends StatelessWidget {
  const _NewCourseCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    return SizedBox(
      width: _newWidth,
      child: AppDashedBox(
        color: set.a.withValues(alpha: .55),
        radius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const AppIconBox(icon: Icons.add_rounded),
                AppSpace.gapXs,
                Text('pkn_new_course'.tr, textAlign: TextAlign.center, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: set.ink)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: _cardWidth(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppSkeletonBox(width: _cardWidth(context), height: _band, radius: AppRadius.tile),
          const SizedBox(height: AppSpace.sm),
          AppSkeletonBox(width: _cardWidth(context) * .8, height: AppSpace.md),
          const SizedBox(height: AppSpace.xs),
          AppSkeletonBox(width: _cardWidth(context) * .5),
          const SizedBox(height: AppSpace.sm),
        ]),
      );
}
