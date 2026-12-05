// lib/features/home/student/home_sections.dart — the student home's side cards (StuHome?screen=home, v7).
//
//   StudentNeedsCard   "Needs your attention": the count in a peach tag, then ONE row per thing that waits for me
//                      (/me/home attention items of the Home tab): a tinted glyph by kind (an exam, a task, a
//                      message), the title, when it is due, and ONE outlined verb (Start · Hand in · Read · Open);
//                      dashed rules between rows. Nothing waiting: the caught-up line.
//   StudentTodayCard   "Today": one row per event — the start time over its length, a bar in the subject's colour,
//                      the title over "with … , remote", and a tag (Done · Live · Exam); a free day is one line.
//   StudentShelfCard   "My library": the books I own as spines in a two-shelf bookcase (studentShelfPlan: 1-3 on the
//                      top shelf, else split, "+N" when full; each row closed by a bookend), by the design's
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
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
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

/// How far a head's 48 px link target reaches past the title's line, above and below (StuHome: the head is the
/// title's 25 px line; the target keeps its 48 px but leaves the rhythm). Review 1 item 14 / 20.
// TODO(v11-home): use StuHome.headSlack once batch B lands it.
const double _headSlack = 11.5;

/// A card whose head may carry a link: with one, the card's top padding and the gap under the head give back the
/// link's [_headSlack] so the head reads at the design's height.
Widget _headCard(BuildContext context, {required bool link, required Widget head, required List<Widget> body}) {
  final pad = MediaQuery.sizeOf(context).width < Breakpoints.mobile ? StuHome.cardPadPhone : StuHome.cardPadWide;
  final slack = link ? _headSlack : 0.0;
  return AppCard(
    padding: EdgeInsets.fromLTRB(pad, pad - slack, pad, pad),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      head,
      SizedBox(height: StuHome.cardInnerGap - slack),
      ...body,
    ]),
  );
}

/// The head's link ("My schedule", "Store") in the area's ink: a 48 px target, its text flush with the card's end.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = AppAreaScope.of(context).ink;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(AppTouch.min, AppTouch.min),
        padding: EdgeInsets.zero,
        alignment: AlignmentDirectional.centerEnd,
        foregroundColor: ink,
      ),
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
                  child: Transform.rotate(angle: _tilt, child: _Tag(label: appDigits('$count'), tone: context.colors.kit.warmTone)),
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
                title: shown.isEmpty ? 'home_todo'.tr : 'sa_home_todo_more'.tr.replaceAll('{n}', appDigits('$rest')),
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
    final (String glyph, KitTone tone, String key) = switch (item.kind) {
      'exam' => ('exam', kit.accent(AppAccent.grape), 'sa_home_todo_start'),
      'task' => ('task', kit.warmTone, 'sa_home_todo_hand_in'),
      'chat' => ('chat', kit.accent(AppAccent.pink), 'sa_home_todo_read'),
      _ => ('exam', kit.accent(AppAccent.sky), 'sa_home_todo_open'),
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
            child: KitLineIcon(glyph, size: StuHome.todoGlyphIcon, color: tone.ink),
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
    return _headCard(
      context,
      link: onSchedule != null,
      head: _Head(
        title: 'home_today'.tr,
        trailing: onSchedule == null
            ? null
            : Align(alignment: AlignmentDirectional.centerEnd, child: _Link(label: 'my_schedule'.tr, onTap: onSchedule!)),
      ),
      body: [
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
      ],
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

  /// Progress 0..100 (0 when unknown): the bar on the spine, drawn only above 0.
  final int percent;
  final VoidCallback onOpen;
}

/// How [count] books stand on the two shelves of a case that holds [perShelf] a shelf (pure, the rule of the shelf):
///   * 1 - 3 books stand together on the top shelf (a few books split in two read as a half-empty case); the bottom
///     shelf then holds the "add a book" slot that leads to the store;
///   * up to two full shelves: the top shelf takes the odd one, both rows start at the start edge;
///   * more than fit: both shelves full, the last place of the bottom shelf is a "+N" spine for the rest.
/// Every row with books is closed by a wooden bookend with its last book leaning on it.
({int top, int bottom, int more}) studentShelfPlan(int count, int perShelf) {
  final cap = perShelf < 1 ? 1 : perShelf;
  if (count <= 0) return (top: 0, bottom: 0, more: 0);
  if (count <= 3 && count <= cap) return (top: count, bottom: 0, more: 0);
  if (count <= 2 * cap) {
    final top = (count + 1) ~/ 2;
    return (top: top, bottom: count - top, more: 0);
  }
  return (top: cap, bottom: cap - 1, more: count - (2 * cap - 1));
}

/// "My library" (see the file header): the books as spines in a two-shelf bookcase; [onStore] opens the store.
class StudentShelfCard extends StatelessWidget {
  const StudentShelfCard({super.key, required this.books, this.onStore, this.onAll});

  final List<StudentShelfBook> books;
  final VoidCallback? onStore;

  /// "All my library" (the "+N" spine; the store when not given).
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    return _headCard(
      context,
      link: onStore != null,
      head: _Head(
        title: 'sd_h_library'.tr,
        trailing: onStore == null
            ? null
            : Align(alignment: AlignmentDirectional.centerEnd, child: _Link(label: 'sa_home_store'.tr, onTap: onStore!)),
      ),
      body: [
        LayoutBuilder(builder: (context, box) {
          final phone = box.maxWidth < StudentContinueGrid.min;
          final g = _CaseGeom(phone: phone);
          final lean = g.endH * _leanTan;
          // the case spans the card; a shelf holds what fits before its bookend
          final usable = box.maxWidth - 2 * g.side - 2 * g.innerPad - g.endW - lean;
          final perShelf = ((usable + g.gap) / (g.spine + g.gap)).floor().clamp(1, 99);
          final plan = studentShelfPlan(books.length, perShelf);
          final more = onAll ?? onStore;
          double spineH(int k) => (StuHome.spineHeights[k % StuHome.spineHeights.length] / _tallest) * (g.rowH - g.headroom);
          Widget shelfRow(int r) {
            final from = r == 0 ? 0 : plan.top;
            final n = r == 0 ? plan.top : plan.bottom;
            final items = <Widget>[
              for (var i = 0; i < n; i++)
                _Spine(book: books[from + i], width: g.spine, height: spineH(from + i), small: phone),
              if (r == 1 && plan.more > 0)
                _MoreSpine(count: plan.more, width: g.spine, height: spineH(from + n), small: phone, onTap: more),
            ];
            return SizedBox(
              height: g.rowH + g.plank,
              child: Padding(
                padding: EdgeInsets.only(bottom: g.plank, left: g.innerPad, right: g.innerPad),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (items.isEmpty) ...[
                    if (r == 1 && onStore != null) _AddSlot(width: g.spine, height: spineH(4), onTap: onStore!),
                  ] else ...[
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) SizedBox(width: g.gap),
                      if (i == items.length - 1) _Leaning(child: items[i]) else items[i],
                    ],
                    SizedBox(width: lean),
                    _Bookend(width: g.endW, height: g.endH, wood: wood),
                  ],
                ]),
              ),
            );
          }

          return CustomPaint(
            painter: _BookcasePainter(g: g, wood: wood),
            child: Padding(
              padding: EdgeInsets.fromLTRB(g.side, g.top, g.side, g.leg + g.ground),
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
          );
        }),
      ],
    );
  }
}

/// The tallest spine of the design's rhythm (the scale of the bookcase rows).
const double _tallest = 124;

/// The last book of a row leans 7 degrees on its bookend (tan 7 deg: the gap that lets its top touch the bookend).
const double _leanAngle = 0.12217304763960307;
const double _leanTan = 0.1227845609029046;

/// The design's spine shadow (0 3 6, brown 18 %) and the contact shadow on the plank (0 2 3, brown 25 %).
const Color _bookShadow = Color(0x2E28190A);
const Color _bookContact = Color(0x4028190A);

/// The bookcase's measures: the frame, the shelves, the legs, the bookends and the books on them (logical px).
class _CaseGeom {
  _CaseGeom({required this.phone})
      : side = phone ? 11 : 16,
        top = phone ? 11 : 16,
        plank = phone ? 9 : 13,
        leg = phone ? 16 : 24,
        ground = phone ? 6 : 8,
        rowH = phone ? 88 : 110,
        headroom = phone ? 6 : 8,
        innerPad = phone ? 6 : 12,
        endW = phone ? 9 : 13,
        endH = phone ? 38 : 52,
        spine = phone ? StuHome.spineWPhone : StuHome.spineW,
        gap = phone ? StuHome.shelfGapPhone : StuHome.shelfGapWide;

  final bool phone;
  final double side, top, plank, leg, ground, rowH, headroom, innerPad, endW, endH, spine, gap;
}

typedef _Wood = ({Color a, Color b, Color edge, Color light, Color dark});

double _hash(int a, int b) => (((a * 73856093) ^ (b * 19349663)) & 0xffff) / 0xffff;

/// A small, exact-enough sine (the painters stay free of dart:math state).
double _sine(double x) {
  final t = x % 6.283185307179586;
  final y = t > 3.141592653589793 ? t - 6.283185307179586 : t;
  final a = 1.2732395447351628 * y - 0.4052847345693511 * y * y.abs();
  return .225 * (a * a.abs() - a) + a;
}

/// Grain on [r]: lines along the board's length (vertical boards run top to bottom), curved and varied per board,
/// fixed by [seed] (nothing random, nothing per frame). Clipped to [r], so a board's outer edge stays straight.
void _woodGrain(Canvas c, Rect r, int seed, _Wood wood, {bool vertical = false}) {
  if (r.width <= 0 || r.height <= 0) return;
  c.save();
  c.clipRect(r);
  final len = vertical ? r.height : r.width;
  final across = vertical ? r.width : r.height;
  final n = (across / 2.4).round().clamp(3, 14);
  for (var k = 0; k < n; k++) {
    final v0 = (k + .3 + _hash(seed, k) * .5) / n * across;
    final amp = across * (.04 + .08 * _hash(seed + 1, k));
    final phase = _hash(seed + 2, k) * 6.28;
    final freq = 1.1 + _hash(seed + 3, k) * 1.4;
    final path = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final u = len * i / steps;
      final v = v0 + amp * _sine(u / len * 6.2832 * freq + phase);
      final o = vertical ? Offset(r.left + v, r.top + u) : Offset(r.left + u, r.top + v);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7 + .8 * _hash(seed + 4, k)
        ..color = (k.isEven
            ? wood.dark.withValues(alpha: .22 + .22 * _hash(seed + 5, k))
            : wood.light.withValues(alpha: .16 + .14 * _hash(seed + 6, k))),
    );
  }
  c.restore();
}

/// The bookcase, painted: a soft ground shadow, tapered legs, a warm beige back with shaded side walls, two planks
/// with the books' shadow on them, and a burnt-brown frame with straight, crisp edges and the same wood grain inside
/// every board.
class _BookcasePainter extends CustomPainter {
  _BookcasePainter({required this.g, required this.wood});

  final _CaseGeom g;
  final _Wood wood;

  void _board(Canvas c, Rect r, int seed, Color base, {bool vertical = false}) {
    final shade = Color.lerp(base, wood.dark, .1 * _hash(seed, 77))!;
    final grad = vertical
        ? LinearGradient(colors: [Color.lerp(shade, wood.light, .12)!, shade, Color.lerp(shade, wood.dark, .25)!])
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(shade, wood.light, .3)!, shade, Color.lerp(shade, wood.dark, .3)!]);
    c.drawRect(r, Paint()..shader = grad.createShader(r));
    // the grain stays 1.5 px inside the board: its edges are clean straight lines
    _woodGrain(c, r.deflate(1.5), seed, wood, vertical: vertical);
    // a bright arris on the lit edge
    c.drawRect(
        vertical ? Rect.fromLTWH(r.left, r.top, 1, r.height) : Rect.fromLTWH(r.left, r.top, r.width, 1),
        Paint()..color = wood.light.withValues(alpha: .35));
  }

  void _fade(Canvas c, Rect r, Alignment begin, Alignment end, double alpha) => c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(begin: begin, end: end, colors: [wood.dark.withValues(alpha: alpha), wood.dark.withValues(alpha: 0)])
            .createShader(r));

  @override
  void paint(Canvas c, Size size) {
    final w = size.width;
    final body = size.height - g.leg - g.ground;
    final foot = body + g.leg;
    final frame = Color.lerp(wood.dark, wood.edge, .22)!;
    final plankBase = Color.lerp(wood.dark, wood.edge, .5)!;
    final innerW = w - 2 * g.side;

    // the ground shadow: a soft ellipse under the case, darkest under the legs
    c.drawOval(
        Rect.fromCenter(center: Offset(w / 2, foot), width: w * .94, height: g.ground * 1.5),
        Paint()
          ..color = wood.dark.withValues(alpha: .2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));

    // legs (tapered, a little in from the corners), behind the case, each with its own contact shadow
    final lw = g.phone ? 10.0 : 14.0;
    for (final left in [true, false]) {
      final x = left ? g.side * .6 : w - g.side * .6 - lw;
      c.drawOval(
          Rect.fromCenter(center: Offset(x + lw / 2, foot), width: lw * 1.6, height: 4),
          Paint()
            ..color = wood.dark.withValues(alpha: .35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
      final leg = Path()
        ..moveTo(x, body - 2)
        ..lineTo(x + lw, body - 2)
        ..lineTo(x + lw * .78, foot)
        ..lineTo(x + lw * .22, foot)
        ..close();
      c.drawPath(leg, Paint()..color = Color.lerp(frame, wood.dark, .35)!);
      c.save();
      c.clipPath(leg);
      _woodGrain(c, Rect.fromLTWH(x, body - 2, lw, g.leg + 2), left ? 31 : 32, wood, vertical: true);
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
    // the inside of the side walls and the shadow under the top board
    _fade(c, Rect.fromLTWH(back.left, back.top, 8, back.height), Alignment.centerLeft, Alignment.centerRight, .24);
    _fade(c, Rect.fromLTWH(back.right - 8, back.top, 8, back.height), Alignment.centerRight, Alignment.centerLeft, .24);
    _fade(c, Rect.fromLTWH(back.left, back.top, back.width, 16), Alignment.topCenter, Alignment.bottomCenter, .28);

    // the planks: the books' soft shadow on the back just above each, the plank, and its drop shadow below
    for (var r = 0; r < 2; r++) {
      final y = g.top + (r + 1) * (g.rowH + g.plank) - g.plank;
      _fade(c, Rect.fromLTWH(g.side, y - 9, innerW, 9), Alignment.bottomCenter, Alignment.topCenter, .2);
      _board(c, Rect.fromLTWH(g.side, y, innerW, g.plank), 11 + r * 7, plankBase);
      if (r == 0) _fade(c, Rect.fromLTWH(g.side, y + g.plank, innerW, 8), Alignment.topCenter, Alignment.bottomCenter, .3);
    }

    // the frame: top, bottom, both sides (the sides run over the ends of the boards)
    _board(c, Rect.fromLTWH(0, 0, w, g.top), 1, frame);
    _board(c, Rect.fromLTWH(0, body - g.plank, w, g.plank + 2), 2, frame);
    _board(c, Rect.fromLTWH(0, 0, g.side, body), 3, frame, vertical: true);
    _board(c, Rect.fromLTWH(w - g.side, 0, g.side, body), 4, frame, vertical: true);
    // one crisp outline on pixel centres
    c.drawRect(
        Rect.fromLTWH(.5, .5, w - 1, body - 1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = wood.dark.withValues(alpha: .5));
  }

  @override
  bool shouldRepaint(_BookcasePainter old) => old.g.phone != g.phone || old.wood != wood;
}

/// The width under which the home's cards take their phone shapes (rows, short shelf).
abstract final class StudentContinueGrid {
  static const double min = 560;
}

/// The last book of a row: tilted 7 degrees toward the end, on its bottom end corner, resting on the bookend.
class _Leaning extends StatelessWidget {
  const _Leaning({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Transform.rotate(
      angle: rtl ? -_leanAngle : _leanAngle,
      alignment: AlignmentDirectional.bottomEnd,
      child: child,
    );
  }
}

/// A wooden bookend closing a row: a grained block with a lit top, standing in its own contact shadow.
class _Bookend extends StatelessWidget {
  const _Bookend({required this.width, required this.height, required this.wood});

  final double width, height;
  final _Wood wood;

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: Size(width, height), painter: _BookendPainter(wood, Directionality.of(context))));
}

class _BookendPainter extends CustomPainter {
  _BookendPainter(this.wood, this.dir);

  final _Wood wood;
  final TextDirection dir;

  @override
  void paint(Canvas c, Size size) {
    final r = Offset.zero & size;
    // a bookend's quarter-round top, the curve on the side away from the books
    final rtl = TextDirection.rtl == dir;
    final round = Radius.circular(size.width * .8);
    final shape = RRect.fromRectAndCorners(r,
        topLeft: rtl ? round : const Radius.circular(2), topRight: rtl ? const Radius.circular(2) : round);
    c.drawRRect(
        shape.shift(const Offset(0, 2)),
        Paint()
          ..color = _bookContact
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
    final base = Color.lerp(wood.dark, wood.edge, .4)!;
    c.drawRRect(
        shape,
        Paint()
          ..shader = LinearGradient(colors: [Color.lerp(base, wood.light, .2)!, base, Color.lerp(base, wood.dark, .3)!])
              .createShader(r));
    c.save();
    c.clipRRect(shape);
    _woodGrain(c, r.deflate(1), 41, wood, vertical: true);
    c.drawRect(Rect.fromLTWH(0, 0, size.width, 2), Paint()..color = wood.light.withValues(alpha: .45));
    c.restore();
  }

  @override
  bool shouldRepaint(_BookendPainter old) => old.wood != wood || old.dir != dir;
}

/// The spine's shared dress: the design's shadow plus the contact shadow on the plank, the 3 px strip on the
/// physical right (CSS inset -3px 0, the same in both directions) and a 2 px lighter cap.
class _SpineShell extends StatelessWidget {
  const _SpineShell({required this.fill, required this.width, required this.height, required this.onTap, required this.child});

  final Color fill;
  final double width, height;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = StuHome.spineRadius;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(color: _bookShadow, offset: Offset(0, 3), blurRadius: 6),
          BoxShadow(color: _bookContact, offset: Offset(0, 2), blurRadius: 3),
        ],
      ),
      child: Material(
        color: fill,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(children: [
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: StuHome.spineStrip,
                child: const ColoredBox(color: Color(0x1F000000)),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 2,
                child: ColoredBox(color: Color.lerp(fill, context.colors.onHero, .3)!),
              ),
              child,
            ]),
          ),
        ),
      ),
    );
  }
}

class _Spine extends StatelessWidget {
  const _Spine({required this.book, required this.width, required this.height, required this.small});

  final StudentShelfBook book;
  final double width, height;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(book.title), seed: book.title));
    return Semantics(
      button: true,
      label: book.title,
      child: _SpineShell(
        fill: s.tone.color,
        width: width,
        height: height,
        onTap: book.onOpen,
        child: Padding(
          padding: StuHome.spinePad,
          child: ExcludeSemantics(
            child: Column(children: [
              // the title in the subject's ink on its colour (the design's --sub-fg)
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
                  child: _SpineBar(percent: book.percent, color: c.onHero),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The last place of a full case: "+N" on a plain wood spine, opening the whole library.
class _MoreSpine extends StatelessWidget {
  const _MoreSpine({required this.count, required this.width, required this.height, required this.small, this.onTap});

  final int count;
  final double width, height;
  final bool small;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    final label = '+${appDigits('$count')}';
    return Semantics(
      button: onTap != null,
      label: '${'more'.tr} $label',
      child: _SpineShell(
        fill: Color.lerp(wood.edge, wood.dark, .25)!,
        width: width,
        height: height,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: (small ? StuHomeType.spinePhone(context) : StuHomeType.spine(context)).copyWith(color: wood.a)),
            ),
          ),
        ),
      ),
    );
  }
}

/// An empty bottom shelf's one place: a dashed outline with a "+", leading to the store.
class _AddSlot extends StatelessWidget {
  const _AddSlot({required this.width, required this.height, required this.onTap});

  final double width, height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    final radius = StuHome.spineRadius;
    return Semantics(
      button: true,
      label: 'sa_home_shelf_browse'.tr,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: CustomPaint(
            painter: _DashedSlotPainter(wood.edge),
            child: SizedBox(
              width: width,
              height: height,
              child: ExcludeSemantics(child: Icon(Icons.add_rounded, size: width * .5, color: wood.edge)),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedSlotPainter extends CustomPainter {
  _DashedSlotPainter(this.color);

  final Color color;

  @override
  void paint(Canvas c, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.75), const Radius.circular(4)));
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color.withValues(alpha: .7);
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        c.drawPath(m.extractPath(d, d + 4), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSlotPainter old) => old.color != color;
}

/// The spine's progress: a 4 px track in white at 40 %, filled to [percent] in white (the design's, on every colour).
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
