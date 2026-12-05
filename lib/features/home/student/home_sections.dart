// lib/features/home/student/home_sections.dart — the student home's side cards (StuHome?screen=home, v7).
//
//   StudentNeedsCard   "Needs your attention": the count in a peach tag, then ONE row per thing that waits for me
//                      (/me/home attention items of the Home tab): a tinted glyph by kind (an exam, a task, a
//                      message), the title, when it is due, and ONE outlined verb (Start · Hand in · Read · Open);
//                      dashed rules between rows. Nothing waiting: the caught-up line.
//   StudentTodayCard   "Today": one row per event — the start time over its length, a bar in the subject's colour,
//                      the title over "with … , remote", and a tag (Done · Live · Exam); a free day is one line.
//   StudentShelfCard   "My library": the books I own as spines on a shelf, tallest to shortest by the design's
//                      rhythm, each opening the book; "Store" at the head.
//   studentTodoRows()  /me/home attention items → rows (plain values, tested)
//
// Plain values in, callbacks out: no provider and no request here (the home stays ONE call).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf, courseToneKeyOf;

/// One row of "Needs your attention" (plain values).
class StudentTodo {
  const StudentTodo({required this.kind, required this.title, this.subtitle, this.raw = const {}});

  /// exam · task · chat · other — picks the glyph, its tint and the verb.
  final String kind;
  final String title;
  final String? subtitle;

  /// The attention item as the server sent it (opened with openAttentionItem).
  final Map<String, dynamic> raw;
}

/// The attention items of the Home tab as rows: an exam / a quiz → exam, a message → chat, a form / an assignment /
/// anything to hand in → task, the rest → other. Pure.
List<StudentTodo> studentTodoRows(MeHome home) {
  final ar = AppConfig.lang == 'ar';
  final out = <StudentTodo>[];
  for (final m in home.attentionItems) {
    if ('${m['tab'] ?? ''}' != AttentionTabs.home) continue;
    final title = '${(ar ? m['title'] : (m['title_en'] ?? m['title'])) ?? ''}'.trim();
    if (title.isEmpty) continue;
    final kind = '${m['kind'] ?? ''} ${(m['action'] is Map ? (m['action'] as Map)['type'] : '') ?? ''}'.toLowerCase();
    final k = kind.contains('exam') || kind.contains('quiz')
        ? 'exam'
        : kind.contains('chat') || kind.contains('message') || kind.contains('announcement')
            ? 'chat'
            : kind.contains('form') || kind.contains('assignment') || kind.contains('homework') || kind.contains('task')
                ? 'task'
                : 'other';
    final sub = '${m['subtitle'] ?? ''}'.trim();
    out.add(StudentTodo(kind: k, title: title, subtitle: sub.isEmpty ? null : sub, raw: m));
  }
  return out;
}

/// The count tag's tilt (-3 deg, at rest).
const double _tilt = -0.05235987755982989;

/// The card's head: the title, then a link or a count at the end.
class _Head extends StatelessWidget {
  const _Head({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context).copyWith(color: context.colors.textDark)),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpace.xs), Flexible(child: trailing!)],
      ]);
}

/// The head's link ("My schedule", "Store") in the area's ink.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = AppAreaScope.of(context).ink;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), foregroundColor: ink),
      child: Text(label,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.link(context).copyWith(color: ink)),
    );
  }
}

/// A dashed rule between rows (StuHome: 1 px dashed, the kit line).
class _DashedRule extends StatelessWidget {
  const _DashedRule();

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(double.infinity, AppBorder.hairline),
        painter: _DashPainter(context.colors.kit.line),
      );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    for (var x = 0.0; x < size.width; x += AppSpace.xs) {
      canvas.drawLine(Offset(x, 0), Offset(x + AppSpace.xxs, 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// "Needs your attention" (see the file header). [count] is the badge number (every waiting thing, also those
/// without a row); [onOpen] opens one row; [onOpenAll] opens the whole list (a count without rows).
class StudentNeedsCard extends StatelessWidget {
  const StudentNeedsCard({
    super.key,
    required this.items,
    required this.count,
    this.onOpen,
    this.onOpenAll,
    this.empty,
    this.max = 3,
  });

  final List<StudentTodo> items;
  final int count;
  final ValueChanged<StudentTodo>? onOpen;
  final VoidCallback? onOpenAll;

  /// Drawn when nothing waits (the caught-up line).
  final Widget? empty;
  final int max;

  @override
  Widget build(BuildContext context) {
    final shown = items.take(max).toList();
    final rest = count - shown.length;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _Head(
          title: 'home_needs_you'.tr,
          trailing: count <= 0
              ? null
              : Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Transform.rotate(angle: _tilt, child: _Tag(label: '$count', tone: context.colors.kit.warmTone)),
                ),
        ),
        const SizedBox(height: StuHome.cardInnerGap),
        if (count <= 0 && shown.isEmpty)
          ?empty
        else ...[
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const _DashedRule(),
            _TodoRow(item: shown[i], onTap: onOpen == null ? null : () => onOpen!(shown[i])),
          ],
          // what has no row of its own (counted on the server, listed in the attention sheet)
          if (rest > 0 && onOpenAll != null) ...[
            if (shown.isNotEmpty) const _DashedRule(),
            _TodoRow(
              item: StudentTodo(
                kind: 'other',
                title: shown.isEmpty ? 'home_todo'.tr : 'sa_home_todo_more'.tr.replaceAll('{n}', '$rest'),
              ),
              verb: 'sa_home_todo_open'.tr,
              onTap: onOpenAll,
            ),
          ],
        ],
      ]),
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({required this.item, this.onTap, this.verb});

  final StudentTodo item;
  final VoidCallback? onTap;
  final String? verb;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final (IconData icon, KitTone tone, String key) = switch (item.kind) {
      'exam' => (Icons.check_box_outlined, kit.accent(AppAccent.grape), 'sa_home_todo_start'),
      'task' => (Icons.format_list_bulleted_rounded, kit.warmTone, 'sa_home_todo_hand_in'),
      'chat' => (Icons.chat_bubble_outline_rounded, kit.accent(AppAccent.pink), 'sa_home_todo_read'),
      _ => (Icons.task_alt_rounded, kit.accent(AppAccent.sky), 'sa_home_todo_open'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: StuHome.rowPadV),
      child: Row(children: [
        ExcludeSemantics(
          child: Container(
            width: StuHome.todoGlyph,
            height: StuHome.todoGlyph,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(StuHome.todoGlyphRadius)),
            child: Icon(icon, size: StuHome.todoGlyphIcon, color: tone.ink),
          ),
        ),
        const SizedBox(width: StuHome.rowGap),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: StuHomeType.todoTitle(context).copyWith(color: context.colors.textDark)),
            if (item.subtitle != null)
              Text(item.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.meta(context).copyWith(color: context.colors.textMedium)),
          ]),
        ),
        if (onTap != null) ...[
          const SizedBox(width: AppSpace.xs),
          _VerbButton(label: verb ?? key.tr, onTap: onTap!),
        ],
      ]),
    );
  }
}

/// The row's one outlined verb (StuHome .k-verb): h 38, white, 1.5 line border, the area ink.
class _VerbButton extends StatelessWidget {
  const _VerbButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(StuHome.verbRadius),
      side: BorderSide(color: c.kit.line, width: StuHome.ccBorder),
    );
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.cardBg,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: StuHome.verbH, minWidth: StuHome.verbMinW),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: StuHome.verbPadH),
              child: Center(
                widthFactor: 1,
                child: ExcludeSemantics(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StuHomeType.verb(context).copyWith(color: AppAreaScope.of(context).ink)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Today" (see the file header). [courseName] names an event's course (my courses), so a row reads "Mathematics"
/// rather than a lesson's title; [now] is UTC.
class StudentTodayCard extends StatelessWidget {
  const StudentTodayCard({
    super.key,
    required this.events,
    required this.now,
    this.courseName,
    this.freeLine,
    this.onOpen,
    this.onSchedule,
  });

  final List<CalEvent> events;
  final DateTime now;
  final String? Function(int courseId)? courseName;

  /// A free day's one line ("No classes today · Next: …").
  final String? freeLine;
  final ValueChanged<CalEvent>? onOpen;
  final VoidCallback? onSchedule;

  @override
  Widget build(BuildContext context) {
    final day = events.where((e) => !e.declined).toList()..sort((a, b) => a.start.compareTo(b.start));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _Head(
          title: 'home_today'.tr,
          trailing: onSchedule == null
              ? null
              : Align(alignment: AlignmentDirectional.centerEnd, child: _Link(label: 'my_schedule'.tr, onTap: onSchedule!)),
        ),
        const SizedBox(height: StuHome.cardInnerGap),
        if (day.isEmpty)
          Text(freeLine ?? 'home_no_classes_today'.tr, style: AppType.meta(context))
        else
          for (var i = 0; i < day.length; i++) ...[
            if (i > 0) const _DashedRule(),
            _AgendaRow(
              event: day[i],
              now: now,
              course: day[i].courseId == null ? null : courseName?.call(day[i].courseId!),
              onTap: onOpen == null ? null : () => onOpen!(day[i]),
            ),
          ],
      ]),
    );
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({required this.event, required this.now, this.course, this.onTap});

  final CalEvent event;
  final DateTime now;
  final String? course;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = event;
    final exam = e.source == 'exam';
    final running = !e.start.isAfter(now) && e.end.isAfter(now);
    final over = !e.end.isAfter(now);
    final title = exam || course == null || course!.trim().isEmpty ? e.title : course!;
    // the line under the title: who teaches (a timetable slot) or the lesson, then where (remote / in person)
    final who = [e.title, e.subtitle ?? '']
        .map((x) => x.trim())
        .firstWhere((x) => x.isNotEmpty && x != title, orElse: () => '');
    final sep = AppConfig.lang == 'ar' ? '، ' : ', ';
    final where = switch (e.mode) {
      'online' => 'sa_home_mode_online'.tr,
      'offline' || 'in_person' => 'sa_home_mode_in_person'.tr,
      _ => '',
    };
    final line = [
      if (who.isNotEmpty) e.source == 'timetable' ? 'home_live_with'.tr.replaceAll('{name}', who) : who,
      if (where.isNotEmpty) where,
    ].join(sep);
    final minutes = e.end.difference(e.start).inMinutes;
    final second = !exam && minutes > 0
        ? 'sa_home_minutes'.tr.replaceAll('{n}', appDigits('$minutes'))
        : AppTime.toZone(e.start).hour >= 12
            ? 'time_part_pm'.tr
            : 'time_part_am'.tr;
    final subject = c.kit.subject(courseSubjectKeyOf(course ?? e.title)).tone;
    final Widget? tag = running && !exam
        ? _Tag(label: 'sa_home_tag_live'.tr, tone: c.kit.live)
        : exam
            ? _Tag(label: 'sa_home_tag_exam'.tr, tone: c.kit.accent(AppAccent.sun))
            : over
                ? _Tag(label: 'sa_home_tag_done'.tr, tone: c.kit.accent(AppAccent.sky))
                : null;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: StuHome.rowPadV),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // the time over its length (a class) or the day-part word (an exam closing)
          SizedBox(
            width: StuHome.agendaTimeW,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(AppTime.clockOf(e.start),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.agendaTime(context).copyWith(color: c.textDark)),
              if (second.isNotEmpty)
                Text(second,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StuHomeType.agendaLen(context).copyWith(color: c.textMedium)),
            ]),
          ),
          const SizedBox(width: StuHome.rowGap),
          Container(
            width: StuHome.agendaBarW,
            decoration: BoxDecoration(color: subject.color, borderRadius: BorderRadius.circular(StuHome.agendaBarRadius)),
          ),
          const SizedBox(width: StuHome.rowGap),
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.agendaTitle(context).copyWith(color: c.textDark)),
              if (line.isNotEmpty)
                Text(line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StuHomeType.agendaSub(context).copyWith(color: c.textMedium)),
            ]),
          ),
          if (tag != null) ...[const SizedBox(width: AppSpace.xs), Flexible(flex: 2, child: Center(child: tag))],
        ]),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: InkWell(borderRadius: BorderRadius.circular(AppRadius.control), onTap: onTap, child: row),
    );
  }
}

/// A row's small tag (StuHome .k-tag): the tone's tint and ink, the word only (it is never the colour alone).
class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.tone});

  final String label;
  final KitTone tone;

  @override
  Widget build(BuildContext context) => Container(
        height: StuHome.tagH,
        constraints: const BoxConstraints(minWidth: StuHome.tagH),
        padding: const EdgeInsets.symmetric(horizontal: StuHome.tagPadH),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(StuHome.tagRadius)),
        child: Center(
            widthFactor: 1,
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: tone.ink))),
      );
}

/// One book on the student home's shelf (plain values).
class StudentShelfBook {
  const StudentShelfBook({required this.title, required this.onOpen, this.percent = 0});

  final String title;

  /// Progress 0..100 (0 when unknown): the bar on the spine.
  final int percent;
  final VoidCallback onOpen;
}

/// "My library" (see the file header): the books as spines; [onStore] opens the store.
class StudentShelfCard extends StatelessWidget {
  const StudentShelfCard({super.key, required this.books, this.onStore, this.onAll});

  final List<StudentShelfBook> books;
  final VoidCallback? onStore;

  /// "All my library" (kept for the keyboard and the screen reader: the store link is the design's head).
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wood = c.kit.wood;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _Head(
          title: 'sd_h_library'.tr,
          trailing: onStore == null
              ? null
              : Align(alignment: AlignmentDirectional.centerEnd, child: _Link(label: 'sa_home_store'.tr, onTap: onStore!)),
        ),
        const SizedBox(height: StuHome.cardInnerGap),
        LayoutBuilder(builder: (context, box) {
          final phone = box.maxWidth < StudentContinueGrid.min;
          final g = _CaseGeom(phone: phone);
          final maxFit = ((box.maxWidth - 2 * g.side - 2 * g.innerPad + g.gap) / (g.spine + g.gap)).floor().clamp(1, 99);
          // a wide card keeps the case at most 8 books wide (centred), so a few books never sit lost on a long shelf
          final fit = maxFit.clamp(1, 8);
          final caseW = box.maxWidth.isFinite && fit < maxFit ? 2 * g.side + 2 * g.innerPad + fit * g.spine + (fit - 1) * g.gap : box.maxWidth;
          // the books split across the two shelves (the top one takes the odd one); what does not fit stays in the store
          final shown = books.take(fit * 2).toList();
          final top = (shown.length + 1) ~/ 2;
          final rows = [shown.take(top).toList(), shown.skip(top).toList()];
          Widget shelfRow(int r) => SizedBox(
                height: g.rowH + g.plank,
                child: Padding(
                  padding: EdgeInsets.only(bottom: g.plank, left: g.innerPad, right: g.innerPad),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (var i = 0; i < rows[r].length; i++) ...[
                      if (i > 0) SizedBox(width: g.gap),
                      _Spine(
                        book: rows[r][i],
                        width: g.spine,
                        height: (StuHome.spineHeights[(i + r * top) % StuHome.spineHeights.length] / _tallest) * (g.rowH - g.headroom),
                        small: phone,
                      ),
                    ],
                  ]),
                ),
              );
          return Align(
              child: SizedBox(
            width: caseW,
            child: CustomPaint(
            painter: _BookcasePainter(g: g, wood: wood),
            child: Padding(
              padding: EdgeInsets.fromLTRB(g.side, g.top, g.side, g.leg),
              // no book yet: the empty case says so and leads to the store (StuHome always shows the shelf)
              child: books.isEmpty
                  ? SizedBox(
                      height: 2 * (g.rowH + g.plank),
                      child: Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpace.sm,
                          runSpacing: AppSpace.xs,
                          children: [
                            Text('sa_home_shelf_empty'.tr,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.body(context).copyWith(color: wood.dark)),
                            if (onStore != null)
                              AppButton.secondary(
                                key: const ValueKey('home.library.browse'),
                                label: 'sa_home_shelf_browse'.tr,
                                icon: Icons.storefront_rounded,
                                size: AppButtonSize.sm,
                                onPressed: onStore,
                              ),
                          ],
                        ),
                      ),
                    )
                  : Column(mainAxisSize: MainAxisSize.min, children: [shelfRow(0), shelfRow(1)]),
            ),
          )));
        }),
      ]),
    );
  }
}

/// The tallest spine of the design's rhythm (the scale of the bookcase rows).
const double _tallest = 124;

/// The bookcase's measures: the frame, the shelves, the legs and the books on them (logical px).
class _CaseGeom {
  _CaseGeom({required this.phone})
      : side = phone ? 11 : 16,
        top = phone ? 11 : 16,
        plank = phone ? 9 : 13,
        leg = phone ? 16 : 24,
        rowH = phone ? 88 : 110,
        headroom = phone ? 6 : 8,
        innerPad = phone ? 6 : 12,
        spine = phone ? StuHome.spineWPhone : StuHome.spineW,
        gap = phone ? StuHome.shelfGapPhone : StuHome.shelfGapWide;

  final bool phone;
  final double side, top, plank, leg, rowH, headroom, innerPad, spine, gap;
}

/// The bookcase, painted: a burnt-brown frame (sides, top, bottom), two planks, a warm beige back, legs, and the same
/// wood grain on every board (curved lines, a little different per board, fixed by the board's index: nothing
/// random, nothing per frame).
class _BookcasePainter extends CustomPainter {
  _BookcasePainter({required this.g, required this.wood});

  final _CaseGeom g;
  final ({Color a, Color b, Color edge, Color light, Color dark}) wood;

  static double _h(int a, int b) => (((a * 73856093) ^ (b * 19349663)) & 0xffff) / 0xffff;

  /// Grain on [r]: lines along the board's length (vertical boards run top to bottom), curved and varied per board.
  void _grain(Canvas c, Rect r, int seed, {bool vertical = false}) {
    c.save();
    c.clipRect(r);
    final len = vertical ? r.height : r.width;
    final across = vertical ? r.width : r.height;
    final n = (across / 2.4).round().clamp(3, 14);
    for (var k = 0; k < n; k++) {
      final v0 = (k + .3 + _h(seed, k) * .5) / n * across;
      final amp = across * (.05 + .1 * _h(seed + 1, k));
      final phase = _h(seed + 2, k) * 6.28;
      final freq = 1.1 + _h(seed + 3, k) * 1.4;
      final path = Path();
      const steps = 28;
      for (var i = 0; i <= steps; i++) {
        final u = len * i / steps;
        final v = v0 + amp * _sin(u / len * 6.2832 * freq + phase);
        final o = vertical ? Offset(r.left + v, r.top + u) : Offset(r.left + u, r.top + v);
        i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .7 + .8 * _h(seed + 4, k)
          ..color = (k.isEven ? wood.dark.withValues(alpha: .22 + .22 * _h(seed + 5, k)) : wood.light.withValues(alpha: .16 + .14 * _h(seed + 6, k))),
      );
    }
    c.restore();
  }

  static double _sin(double x) {
    // a small, exact-enough sine (the painter stays free of dart:math state)
    final t = x % 6.283185307179586;
    final y = t > 3.141592653589793 ? t - 6.283185307179586 : t;
    final a = 1.2732395447351628 * y - 0.4052847345693511 * y * y.abs();
    return .225 * (a * a.abs() - a) + a;
  }

  void _board(Canvas c, Rect r, int seed, Color base, {bool vertical = false}) {
    final shade = Color.lerp(base, wood.dark, .1 * _h(seed, 77))!;
    final grad = vertical
        ? LinearGradient(colors: [Color.lerp(shade, wood.light, .12)!, shade, Color.lerp(shade, wood.dark, .25)!])
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(shade, wood.light, .3)!, shade, Color.lerp(shade, wood.dark, .3)!]);
    c.drawRect(r, Paint()..shader = grad.createShader(r));
    _grain(c, r, seed, vertical: vertical);
    // a bright arris on the lit edge
    c.drawRect(
        vertical ? Rect.fromLTWH(r.left, r.top, 1, r.height) : Rect.fromLTWH(r.left, r.top, r.width, 1),
        Paint()..color = wood.light.withValues(alpha: .35));
  }

  @override
  void paint(Canvas c, Size size) {
    final w = size.width;
    final body = size.height - g.leg;
    final frame = Color.lerp(wood.dark, wood.edge, .22)!;
    final plankBase = Color.lerp(wood.dark, wood.edge, .5)!;
    final inner = Rect.fromLTRB(g.side, g.top, w - g.side, body - g.plank);

    // legs (tapered, a little in from the corners), behind the case
    for (final left in [true, false]) {
      final lw = g.phone ? 10.0 : 14.0;
      final x = left ? g.side * .6 : w - g.side * .6 - lw;
      final leg = Path()
        ..moveTo(x, body - 2)
        ..lineTo(x + lw, body - 2)
        ..lineTo(x + lw * .78, size.height)
        ..lineTo(x + lw * .22, size.height)
        ..close();
      c.drawPath(leg, Paint()..color = Color.lerp(frame, wood.dark, .35)!);
      c.save();
      c.clipPath(leg);
      _grain(c, Rect.fromLTWH(x, body - 2, lw, g.leg + 2), left ? 31 : 32, vertical: true);
      c.restore();
    }

    // the back: warm beige, faint vertical boards
    final back = Rect.fromLTRB(g.side, g.top, w - g.side, body);
    c.drawRect(
        back,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [wood.a, wood.b, wood.light])
              .createShader(back));
    final boards = (back.width / 46).round().clamp(2, 40);
    for (var i = 1; i < boards; i++) {
      final x = back.left + back.width * i / boards;
      c.drawLine(Offset(x, back.top), Offset(x, back.bottom), Paint()..color = wood.edge.withValues(alpha: .16));
    }
    // soft shadow under the top board
    c.drawRect(
        Rect.fromLTWH(back.left, back.top, back.width, 16),
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [wood.dark.withValues(alpha: .28), wood.dark.withValues(alpha: 0)])
              .createShader(Rect.fromLTWH(back.left, back.top, back.width, 16)));

    // the planks: each with the books' soft contact shadow just above it
    final rowTop = g.top;
    for (var r = 0; r < 2; r++) {
      final y = rowTop + (r + 1) * (g.rowH + g.plank) - g.plank;
      final plank = Rect.fromLTWH(g.side, y, inner.width, g.plank);
      final shadow = Rect.fromLTWH(g.side, y - 9, inner.width, 9);
      c.drawRect(
          shadow,
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [wood.dark.withValues(alpha: 0), wood.dark.withValues(alpha: .22)])
                .createShader(shadow));
      _board(c, plank, 11 + r * 7, plankBase);
      // the plank's drop shadow on the back below it
      if (r == 0) {
        final drop = Rect.fromLTWH(g.side, y + g.plank, inner.width, 8);
        c.drawRect(
            drop,
            Paint()
              ..shader = LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [wood.dark.withValues(alpha: .3), wood.dark.withValues(alpha: 0)])
                  .createShader(drop));
      }
    }

    // the frame: top, bottom, both sides (the sides run over the ends of the boards)
    _board(c, Rect.fromLTWH(0, 0, w, g.top), 1, frame);
    _board(c, Rect.fromLTWH(0, body - g.plank, w, g.plank + 2), 2, frame);
    _board(c, Rect.fromLTWH(0, 0, g.side, body), 3, frame, vertical: true);
    _board(c, Rect.fromLTWH(w - g.side, 0, g.side, body), 4, frame, vertical: true);
    // the case's rounded top corners
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = wood.dark.withValues(alpha: .5);
    c.drawRect(Rect.fromLTWH(.5, .5, w - 1, body - 1), edge);
  }

  @override
  bool shouldRepaint(_BookcasePainter old) => old.g.phone != g.phone || old.wood != wood;
}

/// The width under which the home's cards take their phone shapes (rows, short shelf).
abstract final class StudentContinueGrid {
  static const double min = 560;
}

class _Spine extends StatelessWidget {
  const _Spine({required this.book, required this.width, required this.height, required this.small});

  final StudentShelfBook book;
  final double width, height;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final s = context.colors.kit.subject(courseToneKeyOf(courseSubjectKeyOf(book.title), seed: book.title));
    final fill = s.tone.color;
    final radius = StuHome.spineRadius;
    return Semantics(
      button: true,
      label: book.title,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [BoxShadow(color: Color(0x2E28190A), offset: Offset(0, 3), blurRadius: 6)],
        ),
        child: Material(
          color: fill,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: book.onOpen,
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(children: [
                // the 3 px strip on the end edge
                PositionedDirectional(
                  top: 0,
                  bottom: 0,
                  end: 0,
                  width: StuHome.spineStrip,
                  child: const ColoredBox(color: Color(0x1F000000)),
                ),
                Padding(
                  padding: StuHome.spinePad,
                  child: ExcludeSemantics(
                    child: Column(children: [
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: Text(book.title,
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              style: (small ? StuHomeType.spinePhone(context) : StuHomeType.spine(context)).copyWith(color: s.fg)),
                        ),
                      ),
                      if (book.percent > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: StuHome.spineBarSide),
                          child: _SpineBar(percent: book.percent, color: s.fg),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The spine's progress: a 4 px track in the ink at 40 %, filled to [percent] in the ink.
class _SpineBar extends StatelessWidget {
  const _SpineBar({required this.percent, required this.color});

  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(StuHome.spineBarRadius);
    return Container(
      height: StuHome.spineBarH,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.4), borderRadius: r),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: percent.clamp(0, 100) / 100,
          child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: r), child: const SizedBox.expand()),
        ),
      ),
    );
  }
}
