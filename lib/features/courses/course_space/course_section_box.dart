// lib/features/courses/course_space/course_section_box.dart
//
// The teacher course desk's section pieces (C4), plain values only:
//   CourseSectionBox    a card with an icon tile, a title, an optional count and one action; closed it shows its
//                       `summary`, open it builds `builder` (never before: a closed box builds nothing). The
//                       state's `open()` / `close()` / `toggle()` serve deep links through a GlobalKey.
//   CourseSectionStack  one column of boxes with the section gap from the tokens
//   CourseSegment       two or three big 56 dp segments; only the open one's child is built
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_area.dart';
import 'package:flutter_education_app/design/app_dashboard_kit.dart' show AppSectionUnframed;
import 'package:flutter_education_app/design/app_tiles.dart' show AppIconBox;
import 'package:flutter_education_app/design/app_tokens.dart';

/// One collapsible section of the desk.
class CourseSectionBox extends StatefulWidget {
  const CourseSectionBox({
    super.key,
    required this.icon,
    required this.title,
    required this.builder,
    this.summary,
    this.count,
    this.actionLabel,
    this.onAction,
    this.initiallyOpen = false,
    this.onToggle,
  });

  final IconData icon;
  final String title;

  /// Built only while the box is open.
  final WidgetBuilder builder;

  /// The closed face: one calm line or a few chips.
  final Widget? summary;
  final int? count;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool initiallyOpen;
  final ValueChanged<bool>? onToggle;

  @override
  State<CourseSectionBox> createState() => CourseSectionBoxState();
}

class CourseSectionBoxState extends State<CourseSectionBox> {
  late bool _open = widget.initiallyOpen;

  bool get isOpen => _open;

  void _set(bool v) {
    if (v == _open) return;
    setState(() => _open = v);
    widget.onToggle?.call(v);
  }

  /// Opens the box (a deep link) and brings it into view.
  void open() {
    _set(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, duration: AppMotion.of(context).base, curve: AppMotion.curve);
    });
  }

  void close() => _set(false);
  void toggle() => _set(!_open);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final tone = AppAreaScope.of(context).tone;
    final pad = MediaQuery.sizeOf(context).width < 700 ? AppSpace.md : AppSpace.ml;
    final hasCount = widget.count != null;
    return Semantics(
      container: true,
      child: AnimatedContainer(
        duration: motion.fast,
        curve: AppMotion.curve,
        decoration: BoxDecoration(
          color: _open ? c.primaryWash : c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: _open ? tone.color.withValues(alpha: 0.4) : c.cardEdge, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            button: true,
            expanded: _open,
            label: widget.title,
            excludeSemantics: true,
            onTap: toggle,
            child: InkWell(
              onTap: toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.primary),
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(pad, AppSpace.sm, AppSpace.sm, AppSpace.sm),
                  child: Row(children: [
                    AppIconBox(icon: widget.icon, tone: tone),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(widget.title,
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
                    ),
                    if (hasCount) ...[
                      const SizedBox(width: AppSpace.xs),
                      Container(
                        constraints: const BoxConstraints(minWidth: AppSpace.lg),
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
                        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
                        child: Text('${widget.count}',
                            textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: tone.ink)),
                      ),
                    ],
                    if (widget.onAction != null && widget.actionLabel != null) ...[
                      const SizedBox(width: AppSpace.xs),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: AppTouch.min),
                        child: TextButton(
                          onPressed: widget.onAction,
                          child: Text(widget.actionLabel!, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: motion.fast,
                      curve: AppMotion.curve,
                      child: Icon(Icons.expand_more, size: AppIconSize.lg, color: c.textMedium),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          _Resize(
            duration: motion.base,
            child: _open
                ? Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(pad, 0, pad, pad),
                    child: AppSectionUnframed(child: Builder(builder: widget.builder)),
                  )
                : widget.summary == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(pad, 0, pad, AppSpace.sm),
                        child: Align(alignment: AlignmentDirectional.centerStart, child: widget.summary),
                      ),
          ),
        ]),
      ),
    );
  }
}

/// One column of section boxes.
class CourseSectionStack extends StatelessWidget {
  const CourseSectionStack({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final gap = MediaQuery.sizeOf(context).width < 700 ? AppSpace.sm : AppSpace.md;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) SizedBox(height: gap),
        children[i],
      ],
    ]);
  }
}

/// One segment of [CourseSegment].
class CourseSegmentItem {
  const CourseSegmentItem({required this.label, this.icon, this.count});

  final String label;
  final IconData? icon;
  final int? count;
}

/// Two or three big segments; only the open one's child is built.
class CourseSegment extends StatefulWidget {
  const CourseSegment({super.key, required this.items, required this.builder, this.initialIndex = 0, this.onChanged})
      : assert(items.length >= 2 && items.length <= 3);

  final List<CourseSegmentItem> items;

  /// Called with the open segment's index; the only child that exists.
  final Widget Function(BuildContext context, int index) builder;
  final int initialIndex;
  final ValueChanged<int>? onChanged;

  @override
  State<CourseSegment> createState() => CourseSegmentState();
}

class CourseSegmentState extends State<CourseSegment> {
  late int _index = widget.initialIndex.clamp(0, widget.items.length - 1);

  int get index => _index;

  void select(int i) {
    if (i == _index) return;
    setState(() => _index = i);
    widget.onChanged?.call(i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final tone = AppAreaScope.of(context).tone;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(AppSpace.xxs),
        decoration: BoxDecoration(
          color: c.primaryWash,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.cardEdge, width: AppBorder.hairline),
        ),
        child: Row(children: [
          for (var i = 0; i < widget.items.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == _index,
                label: widget.items[i].label,
                excludeSemantics: true,
                onTap: () => select(i),
                child: AnimatedContainer(
                  duration: motion.fast,
                  curve: AppMotion.curve,
                  decoration: BoxDecoration(
                    color: i == _index ? c.cardBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.nav),
                    border: Border.all(
                        color: i == _index ? tone.color.withValues(alpha: 0.45) : Colors.transparent,
                        width: AppBorder.hairline),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.nav),
                      onTap: () => select(i),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: AppTouch.primary),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            if (widget.items[i].icon != null) ...[
                              Icon(widget.items[i].icon,
                                  size: AppIconSize.md, color: i == _index ? tone.ink : c.textMedium),
                              const SizedBox(width: AppSpace.xxs),
                            ],
                            Flexible(
                              child: Text(
                                widget.items[i].count == null
                                    ? widget.items[i].label
                                    : '${widget.items[i].label} (${widget.items[i].count})',
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: (i == _index ? AppType.bodyStrong(context) : AppType.body(context))
                                    .copyWith(color: i == _index ? tone.ink : c.textMedium),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      KeyedSubtree(key: ValueKey<int>(_index), child: Builder(builder: (ctx) => widget.builder(ctx, _index))),
    ]);
  }
}

/// AnimatedSize, or nothing under Reduce motion: an AnimatedSize with a zero duration re-dirties itself in its own
/// layout (the framework asserts).
class _Resize extends StatelessWidget {
  const _Resize({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => duration == Duration.zero
      ? child
      : AnimatedSize(duration: duration, curve: AppMotion.curve, alignment: AlignmentDirectional.topStart, child: child);
}
