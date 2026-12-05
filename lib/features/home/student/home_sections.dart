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
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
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
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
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
          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: ink)),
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
                  child: AppStatusBadge(label: '$count', accent: AppAccent.sun),
                ),
        ),
        const SizedBox(height: AppSpace.xs),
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
      'task' => (Icons.format_list_bulleted_rounded, kit.accent(AppAccent.sun), 'sa_home_todo_hand_in'),
      'chat' => (Icons.chat_bubble_outline_rounded, kit.accent(AppAccent.pink), 'sa_home_todo_read'),
      _ => (Icons.task_alt_rounded, kit.accent(AppAccent.sky), 'sa_home_todo_open'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(children: [
        ExcludeSemantics(
          child: Container(
            width: AppIconSize.hero,
            height: AppIconSize.hero,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
            child: Icon(icon, size: AppIconSize.md, color: tone.ink),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
            if (item.subtitle != null)
              Text(item.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
        if (onTap != null) ...[
          const SizedBox(width: AppSpace.xs),
          AppButton.secondary(label: verb ?? key.tr, size: AppButtonSize.sm, onPressed: onTap),
        ],
      ]),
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
        const SizedBox(height: AppSpace.xs),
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
    final subject = c.kit.subject(courseSubjectKeyOf(course ?? e.title)).tone;
    final Widget? tag = running && !exam
        ? _Tag(label: 'sa_home_tag_live'.tr, tone: c.kit.live)
        : exam
            ? _Tag(label: 'sa_home_tag_exam'.tr, tone: c.kit.accent(AppAccent.sun))
            : over
                ? _Tag(label: 'sa_home_tag_done'.tr, tone: c.kit.accent(AppAccent.sky))
                : null;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // the time over the length (a class) — an exam keeps the time alone
          // a loose share: the time keeps its natural width, never more than a third of the row (320 px, 1.3)
          Flexible(
            flex: 2,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: AppSpace.xxl),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(AppTime.time(e.start),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyStrong(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                if (!exam && minutes > 0)
                  Text('sa_home_minutes'.tr.replaceAll('{n}', '$minutes'),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Container(
            width: AppSpace.xxs,
            decoration: BoxDecoration(color: subject.color, borderRadius: BorderRadius.circular(AppRadius.chip)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
              if (line.isNotEmpty) Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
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
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppBorder.focus, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.overline(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700, letterSpacing: 0)),
      );
}

/// One book on the student home's shelf (plain values).
class StudentShelfBook {
  const StudentShelfBook({required this.title, required this.onOpen});

  final String title;
  final VoidCallback onOpen;
}

/// "My library" (see the file header): the books as spines; [onStore] opens the store.
class StudentShelfCard extends StatelessWidget {
  const StudentShelfCard({super.key, required this.books, this.onStore, this.onAll});

  final List<StudentShelfBook> books;
  final VoidCallback? onStore;

  /// "All my library" (kept for the keyboard and the screen reader: the store link is the design's head).
  final VoidCallback? onAll;

  /// The design's spine heights against the shelf, book after book.
  static const List<double> _rhythm = [.84, .74, .89, .7, .8, .86, .76, .67, .79];

  static const double _shelfWide = 140, _shelfPhone = 116;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warm = c.kit.warmTone;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _Head(
          title: 'sd_h_library'.tr,
          trailing: onStore == null
              ? null
              : Align(alignment: AlignmentDirectional.centerEnd, child: _Link(label: 'sa_home_store'.tr, onTap: onStore!)),
        ),
        const SizedBox(height: AppSpace.sm),
        LayoutBuilder(builder: (context, box) {
          final phone = box.maxWidth < StudentContinueGrid.min;
          final h = phone ? _shelfPhone : _shelfWide;
          final spine = phone ? AppSpace.xl - AppSpace.xxs : AppDashSize.ringSm;
          final gap = phone ? AppSpace.xxs : AppSpace.xs + AppSpace.xxs / 2;
          final fit = books.isEmpty ? 0 : ((box.maxWidth - AppSpace.md * 2 + gap) / (spine + gap)).floor().clamp(1, books.length);
          return Container(
            height: h + AppSpace.sm,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.control), bottom: Radius.circular(AppSpace.xxs)),
              gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.cardBg, warm.tint]),
              border: Border(bottom: BorderSide(color: warm.color, width: AppSpace.sm)),
            ),
            // no book yet: the empty shelf says so and leads to the store (StuHome always shows the shelf)
            child: books.isEmpty
                ? Center(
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
                            style: AppType.body(context).copyWith(color: c.textMedium)),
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
                  )
                : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < fit; i++) ...[
                if (i > 0) SizedBox(width: gap),
                _Spine(book: books[i], width: spine, height: h * _rhythm[i % _rhythm.length], small: phone),
              ],
            ]),
          );
        }),
      ]),
    );
  }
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
    final radius = const BorderRadius.vertical(top: Radius.circular(AppSpace.xxs), bottom: Radius.circular(AppBorder.focus));
    return Semantics(
      button: true,
      label: book.title,
      child: Material(
        color: s.tone.color,
        borderRadius: radius,
        elevation: AppBorder.focus,
        child: InkWell(
          borderRadius: radius,
          onTap: book.onOpen,
          child: SizedBox(
            width: width,
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: ExcludeSemantics(
                child: RotatedBox(
                  quarterTurns: 1,
                  child: Text(book.title,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: (small ? AppType.overline(context) : AppType.label(context))
                          .copyWith(color: s.fg, fontWeight: FontWeight.w700, letterSpacing: 0)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
