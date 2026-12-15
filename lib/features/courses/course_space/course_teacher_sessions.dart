// lib/features/courses/course_space/course_teacher_sessions.dart
//
// The teacher's Classes tab (Tea1Course "sessions"), from plain values (the layout harness pumps every piece):
//
//   CtSessionsCard     the ONE card: title + count · Repeating meeting · New class, then All / Lectures / Sections and
//                      "drag to reorder", then the rows
//   CtSessionRow       one class: grip (web) · number · title + section tag · date and materials · kind and state ·
//                      ⋮ · chevron; open = the role's edge and a soft ring, with the materials inside
//   CtMaterialGrid     three materials a row (a phone: two)
//   CtMaterialCard     the gradient thumbnail with its type glyph and a small tag, the name, one line and its icons
//
// The student's timeline (course_sessions.dart) is not touched by any of this.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/sessions/material/components/material_tile_parts.dart' show MaterialIndexBadge;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart' show ClTag, ClCountChip;
import 'package:flutter_education_app/features/courses/course_space/course_sessions.dart'
    show CourseSessionKind, CourseSessionState, CourseSessionView;
import 'package:flutter_education_app/utils/helpers.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// From this card width the head, the grip and the tags have the web's room.
const double kCtWide = 600;

class CtSessionsCard extends StatelessWidget {
  const CtSessionsCard({
    super.key,
    required this.count,
    required this.child,
    this.onAdd,
    this.onRepeating,
    this.onMeetNow,
    this.onMerge,
    this.onShared,
    this.starting = false,
    this.filter,
    this.lectures = 0,
    this.sections = 0,
    this.onFilter,
    this.reorder = false,
  });

  final int count;
  final Widget child;
  final VoidCallback? onAdd;

  /// The course's online meetings (D-1725): null hides one (its kill switch).
  final VoidCallback? onRepeating, onMeetNow;

  /// "Merge videos": pick two or more of the course's videos and join them in the Studio (course_merge_page.dart);
  /// null hides it (its kill switch `materials.merge`, or a course without two classes' worth of videos to pick).
  final VoidCallback? onMerge;

  /// «فيديوهات مُشاركة» (D-2332): the course's guest share links, beside Merge; null hides it (kill switch
  /// `materials.shared_videos`). No request until it is opened.
  final VoidCallback? onShared;

  /// "Meet now" is creating its meeting.
  final bool starting;

  /// all · lecture · section; null = the course has no sections, no tabs.
  final String? filter;
  final int lectures, sections;
  final ValueChanged<String>? onFilter;

  /// The rows can be dragged: the hint says so on the web.
  final bool reorder;

  static const _filters = ['all', 'lecture', 'section'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth / MediaQuery.textScalerOf(context).scale(1);
        final wide = w >= kCtWide;
        final tight = w < 240; // the button goes under the title
        final title = Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(_t('الحصص', 'Classes'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
          if (count > 0) ...[const SizedBox(width: AppSpace.xs), ClCountChip(appNumber(count))],
        ]);
        final repeat = onRepeating == null
            ? null
            : AppButton.secondary(
                key: const ValueKey('course_sessions.repeating_meeting'),
                label: _t('اجتماع متكرر', 'Repeating meeting'),
                icon: Icons.event_repeat_rounded,
                size: AppButtonSize.sm,
                onPressed: onRepeating,
              );
        final meet = onMeetNow == null
            ? null
            : AppButton.secondary(
                key: const ValueKey('course_sessions.meet_now'),
                label: 'course_meet_now'.tr,
                icon: Icons.video_call_outlined,
                size: AppButtonSize.sm,
                busy: starting,
                onPressed: onMeetNow,
              );
        final merge = onMerge == null
            ? null
            : AppButton.secondary(
                key: const ValueKey('course_sessions.merge_videos'),
                label: 'vmerge_entry'.tr,
                icon: Icons.merge_type_rounded,
                size: AppButtonSize.sm,
                onPressed: onMerge,
              );
        final shared = onShared == null
            ? null
            : AppButton.secondary(
                key: const ValueKey('course_sessions.shared_videos'),
                label: 'sessions.shared_videos'.tr,
                icon: Icons.link_rounded,
                size: AppButtonSize.sm,
                onPressed: onShared,
              );
        final add = onAdd == null
            ? null
            : AppButton.primary(label: _t('حصة جديدة', 'New class'), icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: onAdd);
        // wide: the buttons wrap at the end instead of overflowing (five of them with large text at 1400)
        final head = wide
            ? Row(children: [
                ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4), child: title),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xxs,
                    children: [?meet, ?repeat, ?merge, ?shared, ?add],
                  ),
                ),
              ])
            : Row(children: [
                Expanded(child: title),
                if (add != null && !tight) ...[const SizedBox(width: AppSpace.xs), add],
              ]);
        final tabs = filter == null
            ? null
            : AppTabs(
                expand: true,
                index: _filters.indexOf(filter!).clamp(0, 2),
                onChanged: (i) => onFilter?.call(_filters[i]),
                items: [
                  AppTabItem(_t('الكل ${appNumber(lectures + sections)}', 'All ${appNumber(lectures + sections)}')),
                  AppTabItem(_t('المحاضرات ${appNumber(lectures)}', 'Lectures ${appNumber(lectures)}')),
                  AppTabItem(_t('السكاشن ${appNumber(sections)}', 'Sections ${appNumber(sections)}')),
                ],
              );
        final hint = wide && reorder
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.drag_indicator_rounded, size: AppIconSize.sm, color: c.textLight),
                const SizedBox(width: AppSpace.xxs),
                Flexible(child: Text(_t('اسحب الحصة لإعادة الترتيب', 'Drag a class to reorder'), maxLines: 2, style: AppType.meta(context).copyWith(color: c.textLight))),
              ])
            : null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head,
          if (!wide && (meet != null || repeat != null || merge != null || shared != null || (tight && add != null))) ...[
            const SizedBox(height: AppSpace.sm),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [if (tight) ?add, ?meet, ?repeat, ?merge, ?shared]),
          ],
          if (tabs != null || hint != null) ...[
            const SizedBox(height: AppSpace.sm),
            if (wide)
              Row(children: [
                if (tabs != null) SizedBox(width: AppWidth.strip, child: tabs),
                if (hint != null) ...[AppSpace.gapSm, Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: hint))] else const Spacer(),
              ])
            else
              ?tabs,
          ],
          const SizedBox(height: AppSpace.sm),
          child,
        ]);
      }),
    );
  }
}

/// A round-cornered 36 px outline button (⋮ and the chevron) with the 48 px hit area.
class CtIconButton extends StatelessWidget {
  const CtIconButton({super.key, required this.tooltip, required this.child, this.onTap});

  final String tooltip;
  final Widget child;
  final VoidCallback? onTap;

  static const double size = 36;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: AppTouch.min / 2,
          child: SizedBox(
            width: size + AppSpace.xs,
            height: AppTouch.min,
            child: Center(
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.cardBg,
                  borderRadius: BorderRadius.circular(AppRadius.glyph),
                  border: Border.all(color: c.kit.line, width: AppBorder.strong),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CtSessionRow extends StatelessWidget {
  const CtSessionRow({super.key, required this.data, this.open = false, this.onTap, this.menu, this.grip, this.below, this.panel});

  final CourseSessionView data;
  final bool open;
  final VoidCallback? onTap;

  /// The ⋮ button.
  final Widget? menu;

  /// The web's drag handle wrapper: gets the grip glyph; null = this row cannot be dragged by a handle.
  final Widget Function(Widget glyph)? grip;

  /// Under the row (the running class's buttons, an upload bar).
  final Widget? below;

  /// The materials, inside the card while open.
  final Widget? panel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final s = data.state;
    final live = s == CourseSessionState.live;
    final next = s == CourseSessionState.next;
    final warm = kit.accent(AppAccent.sun);
    final edge = open ? set.mark : live ? kit.live.color : next ? warm.color : kit.line;

    final kind = switch (data.kind) {
      CourseSessionKind.recorded => AppStatusBadge(label: _t('مسجّلة', 'Recorded'), accent: AppAccent.sky),
      _ => ClTag(_t('مباشر', 'Live'), kit.live),
    };
    final state = switch (s) {
      CourseSessionState.live => AppLiveTag(label: _t('مباشر الآن', 'Live now'), slap: false),
      CourseSessionState.next => AppStatusBadge(label: _t('التالية', 'Up next'), accent: AppAccent.sun),
      CourseSessionState.done => AppStatusBadge(label: _t('انتهت', 'Done'), tone: AppTone.success),
      _ => AppStatusBadge(label: _t('قادمة', 'Coming'), accent: AppAccent.grape),
    };
    final when = data.when;
    final meta = [
      if (when != null) '${AppTime.date(when, pattern: 'EEEE d MMMM')}${open || next || live ? _t('، ', ', ') + AppTime.time(when) : ''}',
      if (data.materials > 0)
        countText(data.materials, ar1: 'مادة واحدة', ar2: 'مادتان', arFew: '{n} مواد', arMany: '{n} مادة', en1: '1 material', en: '{n} materials'),
      if (data.hint != null && data.hint!.isNotEmpty) data.hint!,
    ].join(_t('، ', ', '));

    final done = s == CourseSessionState.done;
    final tone = live ? kit.live : done ? kit.ok : next ? warm : set.tone;
    final badge = Container(
      width: CtIconButton.size,
      height: CtIconButton.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(appNumber(data.number), style: AppType.bodyStrong(context).copyWith(color: tone.ink, height: 1.1)),
      ),
    );
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Directionality(
          textDirection: Helpers.textDirOf(data.title),
          child: Text(data.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
        ),
        if (data.kind == CourseSessionKind.section) AppStatusBadge(label: _t('سكشن', 'Section'), accent: AppAccent.sun, dense: true),
      ]),
      if (meta.isNotEmpty) Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
    ]);

    final row = LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= kCtWide;
      final tags = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [kind, state]);
      final chevron = CtIconButton(
        tooltip: open ? _t('إخفاء المواد', 'Hide the materials') : _t('عرض المواد', 'Show the materials'),
        onTap: onTap,
        child: AnimatedRotation(
          turns: open ? .5 : 0,
          duration: AppMotion.of(context).base,
          child: Icon(Icons.expand_more_rounded, size: AppIconSize.md, color: c.textDark),
        ),
      );
      final glyph = SizedBox(
        width: AppIconSize.lg,
        height: AppTouch.min,
        child: Icon(Icons.drag_indicator_rounded, size: AppIconSize.md, color: c.textLight),
      );
      final line = Row(children: [
        if (wide && grip != null) ...[grip!(glyph), const SizedBox(width: AppSpace.xs)],
        badge,
        const SizedBox(width: AppSpace.sm),
        Expanded(child: text),
        if (wide) ...[const SizedBox(width: AppSpace.sm), tags, const SizedBox(width: AppSpace.xxs)],
        ?menu,
        if (wide) chevron,
      ]);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - AppBorder.focus),
        child: wide && below == null
            ? line
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                line,
                if (!wide) ...[
                  const SizedBox(height: AppSpace.xs),
                  Row(children: [Expanded(child: tags), Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: AppIconSize.md, color: c.textLight)]),
                ],
                if (below != null) ...[const SizedBox(height: AppSpace.sm), below!],
              ]),
      );
    });

    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppBorder.focus),
        child: AnimatedContainer(
          duration: AppMotion.of(context).fast,
          decoration: BoxDecoration(
            color: c.cardBg,
            gradient: next && !open
                ? LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [warm.tint, c.cardBg], stops: const [0, .6])
                : null,
            borderRadius: radius,
            border: Border.all(color: edge, width: AppBorder.strong),
            boxShadow: open ? [BoxShadow(color: set.tint, spreadRadius: AppSpace.xxs)] : null,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Material(
              type: MaterialType.transparency,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                InkWell(onTap: onTap, child: row),
                ?panel,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The open row's panel: the grid, then "Add material" and what the host puts beside it (the rating).
class CtSessionPanel extends StatelessWidget {
  const CtSessionPanel({super.key, required this.child, this.action, this.footer});

  final Widget child;
  final Widget? action, footer;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xxs, AppSpace.sm, AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          child,
          if (action != null) ...[const SizedBox(height: AppSpace.sm), Align(alignment: AlignmentDirectional.centerStart, child: action)],
          if (footer != null) ...[const SizedBox(height: AppSpace.sm), footer!],
        ]),
      );
}

/// Three cards a row, two on a phone, one when the text is large and the row narrow; rows share their height.
class CtMaterialGrid extends StatelessWidget {
  const CtMaterialGrid({super.key, required this.children});

  final List<Widget> children;

  static int columnsFor(BuildContext context, double width) {
    final w = width / MediaQuery.textScalerOf(context).scale(1);
    return w >= kCtWide ? 3 : w >= 270 ? 2 : 1;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = columnsFor(context, box.maxWidth);
        const gap = SizedBox(width: AppSpace.sm, height: AppSpace.sm);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i += cols) ...[
            if (i > 0) gap,
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var k = 0; k < cols; k++) ...[
                  if (k > 0) gap,
                  Expanded(child: i + k < children.length ? children[i + k] : const SizedBox.shrink()),
                ],
              ]),
            ),
          ],
        ]);
      });
}

/// What the thumbnail's gradient says: a video the role's own, a document warm, a link sky, a picture mint.
enum CtMaterialLook { video, document, link, image, recording }

class CtMaterialCard extends StatelessWidget {
  const CtMaterialCard({
    super.key,
    required this.look,
    required this.icon,
    required this.title,
    required this.meta,
    this.tag,
    this.tagOk = true,
    this.image,
    this.actions = const [],
    this.onTap,
    this.footer,
    this.number,
  });

  /// The video's number in its module (null: not a video).
  final int? number;
  final CtMaterialLook look;
  final IconData icon;
  final String title, meta;

  /// The small tag on the thumbnail's foot ("ترجمة").
  final String? tag;
  final bool tagOk;

  /// The video's own picture over the gradient.
  final Widget? image;

  /// The 30 px icon buttons at the meta line's end.
  final List<Widget> actions;
  final VoidCallback? onTap;
  final Widget? footer;

  static const double thumb = 74;

  List<Color> _colors(BuildContext context) {
    final kit = context.colors.kit;
    final set = AppAreaScope.of(context);
    Color light(Color a) => Color.lerp(a, context.colors.cardBg, .28)!;
    return switch (look) {
      CtMaterialLook.video => [set.btnA, set.btnB],
      CtMaterialLook.document => [kit.liveFill, kit.accent(AppAccent.sun).color],
      CtMaterialLook.link => [kit.accent(AppAccent.sky).ink, kit.accent(AppAccent.sky).color],
      CtMaterialLook.image => [kit.accent(AppAccent.mint).ink, kit.accent(AppAccent.mint).color],
      CtMaterialLook.recording => [kit.liveFill, light(kit.liveFill)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.kit.well,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.nav), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.glyph),
              child: SizedBox(
                height: thumb,
                child: Stack(fit: StackFit.expand, children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: AlignmentDirectional.centerEnd, end: AlignmentDirectional.centerStart, colors: _colors(context)),
                    ),
                  ),
                  if (look == CtMaterialLook.recording) CustomPaint(painter: _Stripes(c.heroGlass)),
                  ?image,
                  Center(child: Icon(icon, size: AppIconSize.lg, color: c.onHero)),
                  if (number != null)
                    PositionedDirectional(top: AppSpace.xs, start: AppSpace.xs, child: MaterialIndexBadge(key: ValueKey('material.number.$number'), index: number!)),
                  if (tag != null)
                    PositionedDirectional(
                      end: AppSpace.xs,
                      bottom: AppSpace.xs - AppBorder.focus,
                      child: AppStatusBadge(label: tag!, tone: tagOk ? AppTone.success : AppTone.danger, dense: true),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Directionality(
              textDirection: Helpers.textDirOf(title),
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
            ),
            // the icons drop under the line on a phone's narrow card (a Wrap: the grid measures its rows)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                  child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
                ),
                if (actions.isNotEmpty) Row(mainAxisSize: MainAxisSize.min, children: actions),
              ],
            ),
            ?footer,
          ]),
        ),
      ),
    );
  }
}

/// A 30 px outline icon button on a material card; the hit area is as tall as the row allows (40).
class CtMaterialAction extends StatelessWidget {
  const CtMaterialAction({super.key, required this.icon, required this.tooltip, required this.onTap, this.color});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: AppSpace.lg,
          child: SizedBox(
            width: AppIconSize.xl,
            height: AppTouch.min,
            child: Center(
              child: Container(
                width: AppSpace.lg + AppSpace.xxs,
                height: AppSpace.lg + AppSpace.xxs,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.cardBg,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: Border.all(color: c.kit.line, width: AppBorder.hairline),
                ),
                child: Icon(icon, size: AppIconSize.sm, color: color ?? c.textMedium),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stripes extends CustomPainter {
  const _Stripes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppSpace.xs;
    for (var x = -size.height; x < size.width; x += AppSpace.ml) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.color != color;
}
