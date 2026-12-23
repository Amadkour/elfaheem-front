// lib/features/home/student/home_sections.dart — the student home's cards (StuHome?screen=home, v7).
//
//   ("Needs your attention" and "Today" moved into the hero as glass panels: home_hero_panels.dart, v11 P5)
//   StudentShelfCard   "My library": the books I own as spines in a two-shelf bookcase (studentShelfPlan: 1-3 on the
//                      top shelf, else split, "+N" when full; each row closed by a bookend), by the design's
//                      rhythm, each opening the book; "Store" at the head.
//                      The head switches upright spines / lying face-out covers (ShelfLayout, shelf_layout.dart).
//   StudentLabelledCase  a bookcase of named shelves, a plaque on each (the parent home: one shelf per child),
//                      labelled_shelves.dart
//   studentTodoRows()  /me/home attention items → rows (plain values, tested)
//
// Plain values in, callbacks out: no provider and no request here (the home stays ONE call).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show passesContrast;
import 'package:flutter_education_app/design/app_dashed.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_fit_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectIcon, courseSubjectKeyOf, courseToneKeyOf;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import 'shelf_layout.dart';

part 'labelled_shelves.dart';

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
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context).copyWith(color: context.colors.textDark)),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpace.xs), Flexible(child: trailing!)],
      ]);
}
/// title's 25 px line; the target keeps its 48 px but leaves the rhythm). Review 1 item 14 / 20.
/// A card whose head may carry a link: with one, the card's top padding and the gap under the head give back the
/// link's [StuHome.headSlack] so the head reads at the design's height.
Widget _headCard(BuildContext context, {required bool link, required Widget head, required List<Widget> body}) {
  final pad = MediaQuery.sizeOf(context).width < Breakpoints.mobile ? StuHome.cardPadPhone : StuHome.cardPadWide;
  final slack = link ? StuHome.headSlack : 0.0;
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

/// One book on the student home's shelf (plain values).
class StudentShelfBook {
  const StudentShelfBook({
    required this.title,
    required this.onOpen,
    this.percent = 0,
    this.course = false,
    this.suggested = false,
    this.saved = false,
    this.subject = false,
    this.foot,
    this.footIcon,
    this.footLabel,
    this.ribbon,
    this.kindAtFoot = false,
    this.kindLabel,
    this.imageUrl,
    this.statusTone = StudentShelfTone.warning,
    this.statusIcon,
    this.actions = const [],
  });

  final String title;

  /// The book's own menu (the teacher's My courses: edit · publish · weekly slots · copy link · delete), a round ⋮
  /// at the foot of a face-out cover ([StudentShelfWall.grand]); empty = no menu.
  final List<StudentShelfAction> actions;

  /// The fill of the status sticker ([ribbon]): the warning colour for "Draft" / "In review", a muted grey for "Hidden".
  final StudentShelfTone statusTone;

  /// The glyph beside the status word ([ribbon]); null = a pencil (a draft).
  final IconData? statusIcon;

  /// The teacher's shelf: an upright spine wears the kind on a strip down its physical left edge (no gilt lines, no
  /// figure); a cover hangs it as a ribbon. The student's shelf keeps the kind at the head, its foot holds the progress.
  final bool kindAtFoot;

  /// The word on the kind band in place of "Course" / "Subject" / "Book" (e.g. "Live course"); null = the default.
  final String? kindLabel;

  /// A cover picture, drawn only by the grand cabinet's face-out covers; null = the subject's colour.
  final String? imageUrl;

  /// A short figure at the spine's foot in place of the progress (the teacher's shelf: students, sales), with
  /// [footIcon] above it; [footLabel] is what a screen reader says for it (the figure in words). Null = progress.
  final String? foot;
  final IconData? footIcon;
  final String? footLabel;

  /// The slanted band across the spine's head with this word ("Draft"); null = none ([suggested] draws its own).
  final String? ribbon;

  /// Progress 0..100. A course always shows its bar and figure; a store book shows the bar only above 0.
  final int percent;

  /// A course I am enrolled in (top shelf) rather than a store book (bottom shelf).
  final bool course;

  /// Not mine yet: the "Suggested" ribbon across the top of the spine.
  final bool suggested;

  /// Saved to "My library" without owning or attending it (home v2): a bookmark hangs from the spine's head, and a
  /// saved course shows no progress (it has none).
  final bool saved;

  /// A study subject (a course with `program_kind = 'subject'`): the head band says "Subject".
  final bool subject;
  final VoidCallback onOpen;
}

/// The tone of a book's status sticker.
enum StudentShelfTone { warning, muted }

/// One entry of a book's ⋮ menu (plain values); [danger] draws it red, ruled off from the rest.
class StudentShelfAction {
  const StudentShelfAction({required this.icon, required this.label, required this.onSelected, this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback onSelected;
  final bool danger;
}

/// Whether book [index] of a shelf of [count] leans (teacher round 2, A3): about one in five, never the first or the
/// last, never two side by side. [seed] tells the shelves apart. Pure.
bool studentShelfLeans(int index, int count, {int seed = 0}) {
  if (index <= 0 || index >= count - 1 || _hash(index + seed, 7) >= StuHome.leanShare) return false;
  return !studentShelfLeans(index - 1, count, seed: seed);
}

/// Which way a leaning book [index] leans: 1 or -1. Pure.
double studentShelfLeanSide(int index, {int seed = 0}) => _hash(index + seed, 11) < .5 ? 1 : -1;

/// The word on a spine's head band: "Course" or "Book".
String studentShelfKind(StudentShelfBook b) => b.kindLabel ?? (b.course ? (b.subject ? 'hv2_kind_subject' : 'hv2_kind_course') : 'hv2_kind_book').tr;

/// How many shelves a case of [count] books needs when [fit] stand on one: never fewer than [min], as many as it
/// takes above that. Pure.
int studentShelfRows(int count, int fit, {int min = 2}) {
  final need = count <= 0 ? 0 : ((count - 1) ~/ (fit < 1 ? 1 : fit)) + 1;
  return need < min ? min : need;
}

/// How many spines stand on a shelf [width] wide (the inside of the case) once the slots at its end took their
/// place: [slots] places as wide as a spine (the "add" slot, the game). Pure; at least one.
int studentShelfFit(double width, {required double spine, required double gap, int slots = 0}) {
  final left = width - slots * (spine + gap);
  return ((left + gap) / (spine + gap)).floor().clamp(1, 99);
}

/// How high the wave lifts book [index] at [t] (0..1 of one period): 0..1, each book [StuHome.waveLag] of a period
/// behind the one before it. Pure.
double studentShelfWave(double t, int index) {
  final x = (t - index * StuHome.waveLag) * 6.283185307179586;
  return .5 - .5 * _sine(x + 1.5707963267948966);
}

/// "My library" (see the file header): a whole bookcase, never a shelf alone. The top shelf holds my courses (the
/// name and the progress on the spine), the bottom shelf my store books; each shelf ends with a game, the top one
/// has an empty dashed place after its last course ("Add a course" → the suggested courses). What does not fit is
/// behind "Show all" on the base board. On a phone the spines rise and fall one after the other like a slow wave
/// until the first tap; with a pointer a spine lifts under it. Reduce motion: neither.
class StudentShelfCard extends StatefulWidget {
  const StudentShelfCard({
    super.key,
    required this.books,
    this.courses = const [],
    this.total,
    this.onStore,
    this.onAll,
    this.onAdd,
    this.onAddBook,
    this.onGame,
    this.storeLabel,
    this.addLabel,
    this.addHint,
    this.addBookLabel,
    this.addBookHint,
    this.legend,
    this.emptyLine,
    this.large = false,
    this.horizontal,
    this.layoutToggle = true,
  });

  /// The books lie face-out (the covers to the reader, as on My courses) instead of standing as spines; null =
  /// the person's choice ([ShelfLayout.instance], switched from the head).
  final bool? horizontal;

  /// The head's switch between upright and lying books.
  final bool layoutToggle;

  /// The teacher's bookcase (teacher round 2, A3): wider, taller spines with bigger titles, and about one book in
  /// five leaning on its neighbour (it straightens under a pointer).
  final bool large;

  /// The words of the head's link, the add slot, the legend under the case and the empty case; null = the
  /// student's (the teacher's shelf names its own).
  final String? storeLabel, addLabel, addHint, addBookLabel, addBookHint, emptyLine;
  final List<String>? legend;

  /// The store books (bottom shelf) and the courses (top shelf).
  final List<StudentShelfBook> books, courses;

  /// How many things the library holds in all (the figure on "Show all"); the two lists' length when not given.
  final int? total;
  final VoidCallback? onStore;

  /// "Show all" (the whole library, both kinds).
  final VoidCallback? onAll;

  /// The empty place after the last course: the courses suggested to add.
  final VoidCallback? onAdd;

  /// The labelled place that ends the books' shelf (a new book, X12); it is a book's size and replaces the store link.
  final VoidCallback? onAddBook;

  /// The game at the end of each shelf.
  final VoidCallback? onGame;

  @override
  State<StudentShelfCard> createState() => _StudentShelfCardState();
}

class _StudentShelfCardState extends State<StudentShelfCard> with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(vsync: this, duration: StuHome.wavePeriod);
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    AppFonts.ensureSpine().then((_) {
      if (mounted) setState(() {});
    });
    ShelfLayout.instance.addListener(_relayout);
    if (widget.horizontal == null) ShelfLayout.instance.ensureLoaded();
  }

  void _relayout() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ShelfLayout.instance.removeListener(_relayout);
    _wave.dispose();
    super.dispose();
  }

  void _stop() {
    if (_stopped) return;
    setState(() => _stopped = true);
  }

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    final books = widget.books, courses = widget.courses;
    final empty = books.isEmpty && courses.isEmpty;
    final lying = widget.horizontal ?? ShelfLayout.instance.value;
    final toggle = widget.layoutToggle && !empty
        ? AppIconButton(
            key: const ValueKey('home.library.layout'),
            icon: lying ? Icons.view_week_rounded : Icons.view_module_rounded,
            tooltip: (lying ? 'shelf_layout_vertical' : 'shelf_layout_horizontal').tr,
            onPressed: () => ShelfLayout.instance.set(!lying),
          )
        : null;
    final link = widget.onStore == null ? null : _Link(label: widget.storeLabel ?? 'sa_home_store'.tr, onTap: widget.onStore!);
    return _headCard(
      context,
      link: link != null || toggle != null,
      head: _Head(
        title: 'sd_h_library'.tr,
        trailing: link == null && toggle == null
            ? null
            : Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  ?toggle,
                  if (link != null) Flexible(child: link),
                ]),
              ),
      ),
      body: [
        LayoutBuilder(builder: (context, box) {
          final phone = box.maxWidth < StudentContinueGrid.min;
          // the wave is the phone's upright spines'; it rests under Reduce motion, behind another page and after the first tap
          syncMotionLoop(context, _wave, rest: 0, granted: phone && !_stopped && !empty && !lying);
          final large = widget.large && !lying;
          // lying books: the slots at a shelf's end keep a spine's width, the covers share the rest at one size
          final slotW = phone ? StuHome.spineWPhone : StuHome.spineW;
          // the game keeps a spine's width; an add place is a book's size, so it takes a cover's room in the fit below
          final slots = widget.onGame != null ? 1 : 0;
          final coverRoom =
              box.maxWidth - 2 * _CaseGeom.grandSide(phone) - 2 * _CaseGeom.grandInnerPad(phone) - slots * (slotW + _CaseGeom.grandGap(phone));
          final coverGap = _CaseGeom.grandGap(phone);
          var cover = lying
              ? studentGrandFit(coverRoom,
                  min: phone ? StuHome.grandCoverMinPhone : StuHome.grandCoverMin,
                  max: phone ? StuHome.grandCoverMaxPhone : StuHome.grandCoverMax,
                  gap: coverGap)
              : null;
          // a shelf's first place is the add slot (a cover's size): when only one cover would fit, the book vanished
          // behind it. Two covers always stand, a little narrower than the usual minimum.
          if (cover != null && cover.fit < 2) cover = (fit: 2, width: (coverRoom - coverGap) / 2);
          final g = cover != null ? _CaseGeom.grand(phone: phone, cover: cover.width) : _CaseGeom(phone: phone, large: large);
          final inner = box.maxWidth - 2 * g.side - 2 * g.innerPad;
          // a leaning book needs room for its head: every book keeps it, so the fit never depends on which ones lean
          final room = large ? (phone ? StuHome.leanRoomPhone : StuHome.leanRoom) : 0.0;
          // the large case keeps half the height spread, so its shortest spine still holds the ribbon, a two-line title and the figure
          double spineH(int k) {
            final share = StuHome.spineHeights[k % StuHome.spineHeights.length] / _tallest;
            return (large ? 1 - (1 - share) * StuHome.largeSpread : share) * (g.rowH - g.headroom);
          }
          final total = widget.total ?? (books.length + courses.length);
          Widget shelfRow(int r) {
            final list = r == 0 ? courses : books;
            final add = r == 0 && widget.onAdd != null;
            final game = widget.onGame != null;
            final addBook = r == 1 && widget.onAddBook != null;
            final browse = !add && !addBook && list.isEmpty && r == 1 && widget.onStore != null;
            final place = add || addBook || browse ? 1 : 0;
            final fit = cover != null
                ? cover.fit - place
                : studentShelfFit(inner - room * (place + (game ? 1 : 0)), spine: g.spine + room, gap: g.gap, slots: place + (game ? 1 : 0));
            final n = list.length < fit ? list.length : (fit < 0 ? 0 : fit);
            double lean(int i) => large && studentShelfLeans(i, n, seed: r * 31) ? studentShelfLeanSide(i, seed: r * 31) * StuHome.leanTurn : 0;
            // the add place is exactly a book's size: the cover's, lying; a spine's width and the shelf's median height, upright
            final slotWidth = g.spine;
            final slotHeight = lying
                ? g.rowH - g.headroom
                : () {
                    // one height for both shelves' places: the median of the spine heights that cycle through the case
                    final hs = [for (var i = 0; i < StuHome.spineHeights.length; i++) spineH(i)]..sort();
                    return hs[hs.length ~/ 2];
                  }();
            return SizedBox(
              height: g.rowH + g.plank,
              child: Padding(
                padding: EdgeInsetsDirectional.only(bottom: g.plank, start: g.innerPad - g.gap, end: g.innerPad),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < n; i++)
                    if (lying)
                      _Cover(
                        book: list[i],
                        gap: g.gap,
                        width: g.spine,
                        height: g.rowH - g.headroom,
                        small: phone,
                        lean: studentShelfLeans(i, n, seed: r * 31) ? studentShelfLeanSide(i, seed: r * 31) * StuHome.grandLeanTurn : 0,
                      )
                    else
                    _Spine(
                      book: list[i],
                      gap: g.gap,
                      width: g.spine,
                      height: spineH(r * 3 + i),
                      small: phone,
                      large: large,
                      lean: lean(i),
                      leanRoom: room,
                      wave: _wave,
                      index: r * 2 + i,
                      onTouch: _stop,
                    ),
                  if (add)
                    _AddSlot(
                        gap: g.gap,
                        width: slotWidth,
                        height: slotHeight,
                        horizontal: lying,
                        onTap: widget.onAdd!,
                        label: widget.addLabel ?? 'hv2_add_course'.tr,
                        hint: widget.addHint ?? 'hv2_add_course_hint'.tr)
                  else if (addBook)
                    _AddSlot(
                        gap: g.gap,
                        width: slotWidth,
                        height: slotHeight,
                        horizontal: lying,
                        slotKey: const ValueKey('home.library.add_book'),
                        onTap: widget.onAddBook!,
                        label: widget.addBookLabel ?? 'th_c1_add_book'.tr,
                        hint: widget.addBookHint ?? 'th_c1_add_book_hint'.tr)
                  else if (browse)
                    _AddSlot(gap: g.gap, width: slotWidth, height: slotHeight, horizontal: lying, onTap: widget.onStore!, hint: 'sa_home_shelf_browse'.tr),
                  const Spacer(),
                  if (game) _GameSlot(width: lying ? slotW : g.spine, onTap: widget.onGame!),
                ]),
              ),
            );
          }

          return CustomPaint(
            painter: _BookcasePainter(g: g, wood: wood),
            child: Padding(
              padding: EdgeInsets.fromLTRB(g.side, g.top, g.side, g.leg + g.ground),
              // nothing yet: the empty case says so and leads to the store (the home always shows the whole case)
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (empty)
                  SizedBox(
                    height: 2 * (g.rowH + g.plank),
                    child: Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpace.sm,
                        runSpacing: AppSpace.xs,
                        children: [
                          Text(widget.emptyLine ?? 'sa_home_shelf_empty'.tr,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body(context).copyWith(color: wood.dark)),
                          if (widget.onAddBook != null)
                            AppButton.secondary(
                              key: const ValueKey('home.library.add_book_empty'),
                              label: widget.addBookLabel ?? 'th_c1_add_book'.tr,
                              icon: Icons.add_rounded,
                              size: AppButtonSize.sm,
                              onPressed: widget.onAddBook,
                            )
                          else if (widget.onStore != null)
                            AppButton.secondary(
                              key: const ValueKey('home.library.browse'),
                              label: 'sa_home_shelf_browse'.tr,
                              icon: Icons.storefront_rounded,
                              size: AppButtonSize.sm,
                              onPressed: widget.onStore,
                            ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  shelfRow(0),
                  shelfRow(1),
                ],
                SizedBox(
                  height: g.base,
                  child: widget.onAll == null || empty
                      ? null
                      : Center(child: _ShowAll(count: total, wood: wood, onTap: widget.onAll!)),
                ),
              ]),
            ),
          );
        }),
        if (!empty) ...[
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.hair, children: [
            for (final line in widget.legend ?? ['hv2_shelf_courses'.tr, 'hv2_shelf_books'.tr])
              Text(line, style: StuHomeType.meta(context).copyWith(color: context.colors.textMedium)),
          ]),
        ],
      ],
    );
  }
}

/// "Show all" on the case's base board: a small round brass knob with a keyhole, the count beside it; the target
/// around it is a full 48. It opens the cabinet (the whole library).
class _ShowAll extends StatelessWidget {
  const _ShowAll({required this.count, required this.wood, required this.onTap});

  final int count;
  final _Wood wood;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // the count in brackets: a middle dot next to Arabic-Indic digits reads as a zero
    final label = '${'hv2_show_all'.tr} (${appDigits('$count')})';
    const d = StuHome.caseKnob;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          key: const ValueKey('home.library.all'),
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
            child: ExcludeSemantics(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(width: AppSpace.xs),
                Container(
                  width: d,
                  height: d,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    // brass lit from the top start: a bright spot, the metal, a dark rim
                    gradient: RadialGradient(
                      center: const Alignment(-.35, -.45),
                      radius: .95,
                      colors: [wood.a, wood.light, Color.lerp(wood.light, wood.dark, .55)!],
                      stops: const [0, .45, 1],
                    ),
                    border: Border.all(color: wood.dark.withValues(alpha: .65)),
                    boxShadow: [
                      BoxShadow(color: wood.dark.withValues(alpha: .55), offset: const Offset(0, 2), blurRadius: 3),
                    ],
                  ),
                  child: Icon(Icons.key_rounded, size: AppIconSize.sm, color: wood.dark),
                ),
                const SizedBox(width: AppSpace.xxs),
                Text(appDigits('$count'), maxLines: 1, style: StuHomeType.slotLabel(context).copyWith(color: wood.a)),
                const SizedBox(width: AppSpace.xs),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The game at the end of a shelf: an ornament standing on the plank, a game pad on a small turned stand (drawn,
/// shaded from the top, with its shadow on the wood). The target is a full 48 wide.
class _GameSlot extends StatelessWidget {
  const _GameSlot({required this.width, required this.onTap});

  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wood = c.kit.wood;
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: 'hv2_game_hint'.tr,
        child: Tooltip(
          message: 'hv2_game_hint'.tr,
          excludeFromSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const ValueKey('home.library.game'),
              borderRadius: BorderRadius.circular(StuHome.gameSlotRadius),
              onTap: onTap,
              child: SizedBox(
                width: width < StuHome.gameOrnamentW ? StuHome.gameOrnamentW : width,
                height: StuHome.gameOrnamentH,
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _GameOrnamentPainter(
                      body: c.kit.hot,
                      deep: Color.alphaBlend(c.textDark.withValues(alpha: .34), c.kit.hot),
                      light: Color.alphaBlend(c.cardBg.withValues(alpha: .40), c.kit.hot),
                      ink: c.kit.hotFg,
                      stand: Color.lerp(wood.dark, wood.edge, .3)!,
                      standLight: wood.light,
                      shadow: wood.dark.withValues(alpha: .40),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameOrnamentPainter extends CustomPainter {
  _GameOrnamentPainter({
    required this.body,
    required this.deep,
    required this.light,
    required this.ink,
    required this.stand,
    required this.standLight,
    required this.shadow,
  });

  final Color body, deep, light, ink, stand, standLight, shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, cx = w / 2;
    final fill = Paint()..isAntiAlias = true;
    // the shadow on the plank
    canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, h - 1.5), width: w * .62, height: 5),
        Paint()
          ..color = shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    // the stand: a foot, a turned stem, a small cup under the pad
    final wood = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(colors: [standLight, stand, stand]).createShader(Rect.fromLTWH(cx - w * .24, 0, w * .48, h));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(cx - w * .24, h - 7, cx + w * .24, h - 1.5), const Radius.circular(2.5)), wood);
    canvas.drawPath(
        Path()
          ..moveTo(cx - w * .13, h - 7)
          ..quadraticBezierTo(cx - w * .03, h - 13, cx - w * .055, h - 21)
          ..lineTo(cx + w * .055, h - 21)
          ..quadraticBezierTo(cx + w * .03, h - 13, cx + w * .13, h - 7)
          ..close(),
        wood);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(cx - w * .15, h - 24, cx + w * .15, h - 20), const Radius.circular(2)), wood);
    // the pad: a rounded body with two grips, tilted a little as an ornament is
    canvas.save();
    canvas.translate(cx, h - 37);
    canvas.rotate(-.10);
    final pw = w * .96, ph = h * .40;
    final pad = Path()
      ..moveTo(-pw * .30, -ph * .50)
      ..lineTo(pw * .30, -ph * .50)
      ..cubicTo(pw * .50, -ph * .50, pw * .56, ph * .20, pw * .48, ph * .52)
      ..cubicTo(pw * .42, ph * .70, pw * .30, ph * .56, pw * .20, ph * .22)
      ..lineTo(-pw * .20, ph * .22)
      ..cubicTo(-pw * .30, ph * .56, -pw * .42, ph * .70, -pw * .48, ph * .52)
      ..cubicTo(-pw * .56, ph * .20, -pw * .50, -ph * .50, -pw * .30, -ph * .50)
      ..close();
    canvas.drawPath(pad.shift(const Offset(0, 2)), fill..color = deep);
    canvas.drawPath(
        pad,
        Paint()
          ..isAntiAlias = true
          ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, body, deep], stops: const [0, .5, 1])
              .createShader(Rect.fromLTWH(-pw / 2, -ph / 2, pw, ph * 1.2)));
    // the cross on one side, two buttons on the other
    final k = ph * .13;
    final cross = Offset(-pw * .25, -ph * .10);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: cross, width: k * 3.2, height: k * 1.1), Radius.circular(k * .3)), fill..color = ink);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: cross, width: k * 1.1, height: k * 3.2), Radius.circular(k * .3)), fill..color = ink);
    canvas.drawCircle(Offset(pw * .20, -ph * .02), k * .8, fill..color = ink);
    canvas.drawCircle(Offset(pw * .32, -ph * .22), k * .8, fill..color = ink);
    // the light along the top edge
    canvas.drawLine(
        Offset(-pw * .26, -ph * .40),
        Offset(pw * .10, -ph * .40),
        Paint()
          ..isAntiAlias = true
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.6
          ..color = light.withValues(alpha: .9));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GameOrnamentPainter old) => old.body != body || old.stand != stand || old.ink != ink || old.shadow != shadow;
}

/// The tallest spine of the design's rhythm (the scale of the bookcase rows).
const double _tallest = 124;

/// The design's spine shadow (0 3 6, brown 18 %) and the contact shadow on the plank (0 2 3, brown 25 %).
const Color _bookShadow = Color(0x2E28190A);
const Color _bookContact = Color(0x4028190A);

/// The bookcase's measures: the frame, the shelves, the legs, the bookends and the books on them (logical px).
class _CaseGeom {
  /// [label]: room for a name plaque at the top of every row ([StudentLabelledCase]); the books keep their height.
  _CaseGeom({required this.phone, bool large = false, double label = 0})
      : side = phone ? 11 : 16,
        top = phone ? 11 : 16,
        plank = phone ? 9 : 13,
        leg = phone ? 16 : 24,
        ground = phone ? 6 : 8,
        rowH = label +
            (large
                ? (phone ? StuHome.shelfHLargePhone : StuHome.shelfHLarge)
                : (phone ? StuHome.caseRowPhone : StuHome.caseRowWide)),
        headroom = label + (phone ? StuHome.caseHeadroomPhone : StuHome.caseHeadroomWide) + (large ? StuHome.stickerHeadroom : 0),
        base = phone ? StuHome.caseBasePhone : StuHome.caseBaseWide,
        innerPad = phone ? 8 : 12,
        endW = phone ? 9 : 13,
        endH = phone ? 38 : 52,
        spine = large ? (phone ? StuHome.spineWLargePhone : StuHome.spineWLarge) : (phone ? StuHome.spineWPhone : StuHome.spineW),
        gap = phone ? StuHome.shelfGapPhone : StuHome.shelfGapWide;

  /// The grand cabinet's measures: [spine] is the cover's width (see [studentGrandFit]), the row is the cover's
  /// height over the headroom.
  _CaseGeom.grand({required this.phone, required double cover, double label = 0})
      : side = phone ? StuHome.grandSidePhone : StuHome.grandSide,
        top = phone ? StuHome.grandSidePhone : StuHome.grandSide,
        plank = phone ? StuHome.grandPlankPhone : StuHome.grandPlank,
        leg = phone ? 16 : 24,
        ground = phone ? 6 : 8,
        headroom = label + (phone ? StuHome.grandHeadroomPhone : StuHome.grandHeadroom) + StuHome.stickerHeadroom,
        rowH = label + cover / StuHome.grandCoverAspect + (phone ? StuHome.grandHeadroomPhone : StuHome.grandHeadroom) + StuHome.stickerHeadroom,
        base = phone ? StuHome.caseBasePhone : StuHome.caseBaseWide,
        innerPad = grandInnerPad(phone),
        endW = phone ? 9 : 13,
        endH = phone ? 38 : 52,
        spine = cover,
        gap = grandGap(phone);

  static double grandSide(bool phone) => phone ? StuHome.grandSidePhone : StuHome.grandSide;
  static double grandInnerPad(bool phone) => phone ? StuHome.grandInnerPadPhone : StuHome.grandInnerPad;
  static double grandGap(bool phone) => phone ? StuHome.grandGapPhone : StuHome.grandGap;

  final bool phone;
  final double side, top, plank, leg, ground, rowH, headroom, base, innerPad, endW, endH, spine, gap;
}

/// The grand cabinet's shelf: as many covers as stand at [min] wide on a shelf [inner] wide, stretched so the
/// shelf never ends in a ragged gap, never past [max]. Pure.
({int fit, double width}) studentGrandFit(double inner, {required double min, required double max, required double gap}) {
  final fit = studentShelfFit(inner, spine: min, gap: gap);
  final w = (inner - (fit - 1) * gap) / fit;
  return (fit: fit, width: w > max ? max : w);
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
  _BookcasePainter({required this.g, required this.wood, this.rows = 2});

  final _CaseGeom g;
  final _Wood wood;

  /// How many shelves the case holds (the home's is two; the cabinet's grows with the library).
  final int rows;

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
    final back = Rect.fromLTRB(g.side, g.top, w - g.side, body - g.base);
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
    for (var r = 0; r < rows; r++) {
      final y = g.top + (r + 1) * (g.rowH + g.plank) - g.plank;
      _fade(c, Rect.fromLTWH(g.side, y - 9, innerW, 9), Alignment.bottomCenter, Alignment.topCenter, .2);
      _board(c, Rect.fromLTWH(g.side, y, innerW, g.plank), 11 + r * 7, plankBase);
      if (r < rows - 1) _fade(c, Rect.fromLTWH(g.side, y + g.plank, innerW, 8), Alignment.topCenter, Alignment.bottomCenter, .3);
    }

    // the frame: top, bottom, both sides (the sides run over the ends of the boards)
    _board(c, Rect.fromLTWH(0, 0, w, g.top), 1, frame);
    // the base board carries "Show all": the bottom plank and the board under it are one piece of the frame
    _board(c, Rect.fromLTWH(0, body - g.base - g.plank, w, g.base + g.plank), 2, frame);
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
  bool shouldRepaint(_BookcasePainter old) => old.g.phone != g.phone || old.wood != wood || old.rows != rows;
}

/// The width under which the home's cards take their phone shapes (rows, short shelf).
abstract final class StudentContinueGrid {
  static const double min = 560;
}

/// One place on a shelf: the [gap] before a spine belongs to it, so the touch target is wider than the spine. The
/// ink stays on the spine; both read as one button.
class _ShelfSlot extends StatelessWidget {
  const _ShelfSlot({required this.gap, required this.onTap, required this.child});

  final double gap;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Padding(padding: EdgeInsetsDirectional.only(start: gap), child: child),
      );
}

/// What a screen reader says for a book on a shelf (a spine or a face-out cover: the same words).
String _shelfBookLabel(StudentShelfBook book) => [
      book.title,
      studentShelfKind(book),
      if (book.suggested) 'hv2_suggested'.tr,
      ?book.ribbon,
      if (book.saved) 'hv2_saved'.tr,
      if (book.foot != null)
        book.footLabel ?? book.foot!
      else if (book.course && !book.saved)
        '${appDigits('${book.percent}')}% ${'hv2_done_percent'.tr}',
    ].join(', ');

/// One spine (home v2): the subject's colour with a bound book's side shading, two gilt lines at the head, the
/// title in the display face turned along the spine (fitted: one line, two for a long name, never cut), and at the
/// foot the progress, a horizontal bar under its figure. It rides the shelf's wave ([wave], phone) and lifts under a
/// pointer; a tap stops the wave ([onTouch]) and opens the book. A teacher's spine ([StudentShelfBook.kindAtFoot])
/// wears its kind on a strip down its physical left edge ([_FlagStrip], a status at the strip's head) and the title along the
/// rest of its height, with no figure. A [lean] (radians) tilts it on its foot; it straightens under a pointer.
class _Spine extends StatefulWidget {
  const _Spine({
    required this.book,
    required this.gap,
    required this.width,
    required this.height,
    required this.small,
    required this.wave,
    required this.index,
    required this.onTouch,
    this.large = false,
    this.lean = 0,
    this.leanRoom = 0,
  });

  final StudentShelfBook book;
  final double gap, width, height, lean, leanRoom;
  final bool small, large;
  final Animation<double> wave;
  final int index;
  final VoidCallback onTouch;

  @override
  State<_Spine> createState() => _SpineState();
}

class _SpineState extends State<_Spine> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final book = widget.book;
    final small = widget.small;
    final s = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(book.title), seed: book.title));
    final fill = s.tone.color;
    // the design's ink where it reads on the colour (AA), the best reading one where it does not (white on mint)
    final ink = passesContrast(s.fg, [fill]) ? s.fg : appInkOnFill(context, fill);
    final gilt = Color.lerp(c.kit.wood.light, ink, .25)!;
    final radius = StuHome.spineRadius;
    final motion = AppMotion.of(context);
    final foot = book.foot;
    final bar = foot == null && ((book.course && !book.saved) || book.percent > 0);
    final stripW = small ? StuHome.flagStripWPhone : (widget.large ? StuHome.flagStripWLarge : StuHome.flagStripW);
    final flagRoom = stripW + StuHome.flagInset;
    final flagLen = widget.large
        ? (small ? StuHome.kindRibbonLLargePhone : StuHome.kindRibbonLLarge)
        : (small ? StuHome.kindRibbonLPhone : StuHome.kindRibbonL);
    final flagNotch = small ? StuHome.kindRibbonNotchPhone : StuHome.kindRibbonNotch;
    void tap() {
      widget.onTouch();
      book.onOpen();
    }

    Widget band() => Container(
          key: const ValueKey('home.shelf.gilt'),
          height: StuHome.spineBand,
          decoration: BoxDecoration(
            border: Border.symmetric(horizontal: BorderSide(color: gilt.withValues(alpha: .85), width: StuHome.spineBandLine)),
          ),
        );
    // the kind across the head, the spine's whole width: "Course" on the accent, "Book" on paper
    final kindFill = book.course ? c.accent2 : c.kit.wood.a;
    final kindInk = book.course ? appInkOnFill(context, c.accent2) : c.kit.wood.dark;
    Widget kind() => Container(
          height: StuHome.spineTypeBand,
          width: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.hair),
          decoration: BoxDecoration(
            color: kindFill,
            boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .28), offset: const Offset(0, 1), blurRadius: 1.5)],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(studentShelfKind(book), maxLines: 1, style: StuHomeType.ribbon(context).copyWith(color: kindInk)),
          ),
        );
    // a status (draft · in review · hidden) is a sticker over the head, never a band (the "Suggested" ribbon is the
    // slanted accent band of a store book)
    final status = book.suggested ? null : book.ribbon;
    final title = AppFitText(
      book.title,
      style: StuHomeType.spineTitle(context).copyWith(color: ink),
      min: widget.large ? StuHome.spineTitleMinLarge : StuHome.spineTitleMin,
      max: widget.large
          ? (small ? StuHome.spineTitleMaxLargePhone : StuHome.spineTitleMaxLarge)
          : (small ? StuHome.spineTitleMaxPhone : StuHome.spineTitleMax),
      maxLines: 2,
    );
    final body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: _bookShadow, offset: Offset(0, _hover ? 10 : 3), blurRadius: _hover ? 14 : 6),
          const BoxShadow(color: _bookContact, offset: Offset(0, 2), blurRadius: 3),
        ],
      ),
      child: Material(
        color: fill,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: Stack(children: [
              // a bound book's side: dark at both edges, a soft light a quarter in
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(stops: const [0, .22, .45, 1], colors: [
                      c.textDark.withValues(alpha: .30),
                      c.onHero.withValues(alpha: .16),
                      c.onHero.withValues(alpha: 0),
                      c.textDark.withValues(alpha: .20),
                    ]),
                  ),
                ),
              ),
              // not on sale yet: faint pencil hatching over the cloth
              if (book.kindAtFoot && status != null)
                Positioned.fill(child: CustomPaint(painter: _DraftHatch(ink.withValues(alpha: StuHome.draftHatchAlpha)))),
              // the teacher's spine: the kind flag hangs at the physical left, a status flag at the physical right, the
              // title runs the whole height between them
              if (book.kindAtFoot)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        flagRoom, StuHome.spinePad.top, status == null ? 0 : flagRoom, StuHome.spinePad.bottom),
                      child: Padding(
                        padding: const EdgeInsets.all(StuHome.spineTitlePad),
                        child: RotatedBox(quarterTurns: 1, child: title),
                      ),
                    ),
                  ),
                )
              else
              Positioned.fill(
                child: Padding(
                  padding: StuHome.spinePad,
                  child: ExcludeSemantics(
                    child: Column(children: [
                      kind(),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(StuHome.spineTitlePad),
                          child: RotatedBox(quarterTurns: 1, child: title),
                        ),
                      ),
                      if (foot != null) ...[
                        if (book.footIcon != null) Icon(book.footIcon, size: AppIconSize.xs, color: ink),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(foot, maxLines: 1, style: StuHomeType.spinePercent(context).copyWith(color: ink)),
                        ),
                        const SizedBox(height: StuHome.spineFootGap),
                        band(),
                      ] else if (bar) ...[
                        if (book.course && !book.saved)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('${appDigits('${book.percent}')}%',
                                maxLines: 1, style: StuHomeType.spinePercent(context).copyWith(color: ink)),
                          ),
                        const SizedBox(height: StuHome.spineFootGap),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: StuHome.spineBarSide),
                          child: _SpineBar(percent: book.percent, track: c.textDark.withValues(alpha: .38), color: gilt),
                        ),
                      ] else
                        band(),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    final label = _shelfBookLabel(book);
    final lean = widget.lean;
    final straight = lean == 0 || _hover || motion.off;
    final book3d = Stack(clipBehavior: Clip.none, children: [
      body,
      // saved, not owned: a bookmark hanging from the head (the "Suggested" ribbon is a slanted band)
      // the same bookmark flag the lying book wears, hung at the spine's physical left; a status gets its twin at the right
      if (book.kindAtFoot)
        Positioned(
          top: 0,
          left: StuHome.flagInset,
          child: ExcludeSemantics(child: _KindRibbon(book: book, width: stripW, length: flagLen, notch: flagNotch)),
        ),
      if (book.kindAtFoot && status != null)
        Positioned(
          top: 0,
          right: StuHome.flagInset,
          child: ExcludeSemantics(child: _StatusRibbon(book: book, text: status, width: stripW, length: flagLen, notch: flagNotch)),
        ),
      if (book.saved && !book.suggested)
        PositionedDirectional(
          top: book.kindAtFoot ? 0 : StuHome.spineTypeBand,
          end: StuHome.savedMarkEnd,
          child: const ExcludeSemantics(child: StudentSavedMark()),
        ),
      if (book.suggested)
        PositionedDirectional(
          top: StuHome.ribbonTop,
          start: StuHome.ribbonStart,
          width: StuHome.ribbonW,
          child: ExcludeSemantics(
            child: Transform.rotate(
              angle: StuHome.ribbonTurn,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.hair),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.accent2,
                  borderRadius: BorderRadius.circular(AppSpace.xxs),
                  boxShadow: [BoxShadow(color: c.accent2.withValues(alpha: .5), offset: const Offset(0, 2), blurRadius: 6)],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('hv2_suggested'.tr,
                      maxLines: 1, style: StuHomeType.ribbon(context).copyWith(color: appInkOnFill(context, c.accent2))),
                ),
              ),
            ),
          ),
        ),
      if (status != null && !book.kindAtFoot)
        Positioned(
          top: -(small ? StuHome.stickerHPhone : StuHome.stickerH) / 2,
          left: -StuHome.stickerOverhang / 2,
          width: widget.width + StuHome.stickerOverhang,
          child: ExcludeSemantics(
            child: _StatusSticker(text: status, tone: book.statusTone, height: small ? StuHome.stickerHPhone : StuHome.stickerH),
          ),
        ),
    ]);
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: label,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: _ShelfSlot(
            gap: widget.gap,
            onTap: tap,
            child: Padding(
              // the leaning head takes the room on its side
              padding: EdgeInsets.only(left: lean < 0 ? widget.leanRoom : 0, right: lean > 0 ? widget.leanRoom : 0),
              child: AnimatedBuilder(
                animation: widget.wave,
                builder: (context, child) {
                  final w = widget.wave;
                  final rise = w is AnimationController && w.isAnimating ? StuHome.waveRise * studentShelfWave(w.value, widget.index) : 0.0;
                  return Transform.translate(offset: Offset(0, -rise), child: child);
                },
                child: AnimatedSlide(
                  duration: motion.fast,
                  curve: AppMotion.curve,
                  offset: Offset(0, _hover && !motion.off ? -StuHome.hoverRise / widget.height : 0),
                  child: lean == 0
                      ? book3d
                      : AnimatedRotation(
                          key: const ValueKey('home.shelf.lean'),
                          turns: straight ? 0 : lean / (2 * math.pi),
                          alignment: Alignment.bottomCenter,
                          duration: motion.fast,
                          curve: AppMotion.curve,
                          child: book3d,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A book's status (draft · in review · hidden) as a sticker stuck over its head: a small rounded label in the
/// warning colour (hidden: a muted grey) with a paper edge and a soft shadow, tilted ([StuHome.stickerTurn]) the
/// reading way, half outside the book. It sits in the book's outer stack, so the book's clip never cuts it.
class _StatusSticker extends StatelessWidget {
  const _StatusSticker({required this.text, required this.tone, required this.height, this.cover = false});

  final String text;
  final StudentShelfTone tone;
  final double height;

  /// On a face-out cover the sticker is as wide as its word; on a spine it spans the spine.
  final bool cover;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = tone == StudentShelfTone.muted ? c.textMedium : c.warning;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Transform.rotate(
      angle: rtl ? StuHome.stickerTurn : -StuHome.stickerTurn,
      child: Container(
        key: const ValueKey('home.shelf.status'),
        height: height,
        padding: EdgeInsets.symmetric(horizontal: cover ? AppSpace.sm : AppSpace.xxs),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(AppSpace.xxs),
          border: Border.all(color: c.cardBg, width: StuHome.stickerBorder),
          boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .25), offset: const Offset(0, 2), blurRadius: 4)],
        ),
        child: Align(
          widthFactor: cover ? 1 : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text,
                maxLines: 1,
                style: (cover ? StuHomeType.grandBand(context) : StuHomeType.sticker(context)).copyWith(color: appInkOnFill(context, fill))),
          ),
        ),
      ),
    );
  }
}

/// The paper and the ink of a book's status (draft · in review · hidden): a soft tint of the status colour on the
/// card's paper, the glyph in the status colour, the word in the ink that reads on that paper.
({Color paper, Color glyph, Color ink}) _statusColors(BuildContext context, StudentShelfTone tone) {
  final c = context.colors;
  final tint = tone == StudentShelfTone.muted ? c.textMedium : c.warning;
  final paper = Color.lerp(c.cardBg, tint, StuHome.draftPaperTint)!;
  return (paper: paper, glyph: Color.lerp(tint, c.textDark, .35)!, ink: appInkOnFill(context, paper));
}

/// A book's status (draft · in review · hidden) on a teacher's upright spine: the twin of the kind's bookmark flag
/// ([_KindRibbon]), hung at the other side, cut the same V at its tail, on the soft status paper with its glyph and
/// the word turned along it.
class _StatusRibbon extends StatelessWidget {
  const _StatusRibbon({required this.book, required this.text, required this.width, required this.length, required this.notch});

  final StudentShelfBook book;
  final String text;
  final double width, length, notch;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sc = _statusColors(context, book.statusTone);
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .30), offset: const Offset(0, 2), blurRadius: 3, spreadRadius: -1)],
      ),
      child: ClipPath(
        clipper: _BookmarkClipper(notch: notch),
        child: Container(
          key: const ValueKey('home.shelf.status'),
          width: width,
          height: length,
          color: sc.paper,
          child: Stack(children: [
            PositionedDirectional(
              end: 0,
              top: 0,
              bottom: 0,
              width: StuHome.kindRibbonFold,
              child: ColoredBox(color: sc.glyph.withValues(alpha: .45)),
            ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(top: AppSpace.xxs, bottom: notch),
                child: Column(children: [
                  Icon(book.statusIcon ?? Icons.edit_rounded, size: width - 2 * AppSpace.hair, color: sc.glyph),
                  const SizedBox(height: AppSpace.hair),
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: 1,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(text, maxLines: 1, style: StuHomeType.kindRibbon(context).copyWith(color: sc.ink)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A book's status on a face-out cover: a flat paper tab at the head, its glyph in the status colour and the word
/// beside it (no tilt, no overhang), as wide as its word.
class _StatusTab extends StatelessWidget {
  const _StatusTab({required this.book, required this.text, required this.height});

  final StudentShelfBook book;
  final String text;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sc = _statusColors(context, book.statusTone);
    return Container(
      key: const ValueKey('home.shelf.status'),
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      decoration: BoxDecoration(
        color: sc.paper,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: sc.glyph.withValues(alpha: .45), width: StuHome.kindRibbonFold),
        boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .18), offset: const Offset(0, 1), blurRadius: 3)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(book.statusIcon ?? Icons.edit_rounded, size: AppIconSize.xs, color: sc.glyph),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, maxLines: 1, style: StuHomeType.sticker(context).copyWith(color: sc.ink)),
          ),
        ),
      ]),
    );
  }
}

/// Faint diagonal pencil lines over a book that is not on sale yet (a sketch, not a printed cloth).
class _DraftHatch extends CustomPainter {
  const _DraftHatch(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var x = -size.height; x < size.width; x += StuHome.draftHatchGap) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DraftHatch old) => old.color != color;
}

/// The kind of a teacher's book as a bookmark ribbon hanging from its head: course on the accent, subject on the
/// primary, book on paper; a fold line along its start edge, its tail cut in a V ([notch] deep), the word turned
/// along it and fitted.
class _KindRibbon extends StatelessWidget {
  const _KindRibbon({required this.book, required this.width, required this.length, required this.notch, this.style});

  final StudentShelfBook book;
  final double width, length, notch;

  /// The word's style; null = [StuHomeType.kindRibbon] (a spine's).
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = book.course ? (book.subject ? c.primary : c.accent2) : c.kit.wood.a;
    final ink = book.course ? appInkOnFill(context, fill) : c.kit.wood.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .30), offset: const Offset(0, 2), blurRadius: 3, spreadRadius: -1)],
      ),
      child: ClipPath(
        clipper: _BookmarkClipper(notch: notch),
        child: Container(
          key: const ValueKey('home.shelf.kind'),
          width: width,
          height: length,
          color: fill,
          child: Stack(children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: StuHome.kindRibbonFold,
              child: ColoredBox(color: c.textDark.withValues(alpha: .22)),
            ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(StuHome.kindRibbonFold, AppSpace.hair, 0, notch),
                child: RotatedBox(
                  quarterTurns: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(studentShelfKind(book), maxLines: 1, style: (style ?? StuHomeType.kindRibbon(context)).copyWith(color: ink)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// An empty place on a shelf: a dashed outline with a "+" (and, with [label], the words along the spine).
class _AddSlot extends StatelessWidget {
  const _AddSlot({required this.gap, required this.width, required this.height, required this.onTap, required this.hint, this.label, this.horizontal = false, this.slotKey});

  final double gap, width, height;
  final VoidCallback onTap;
  final String hint;
  final String? label;

  /// A cover-sized place (the books lie face-out): the label reads along the cover, not turned like a spine's.
  final bool horizontal;
  final Key? slotKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wood = c.kit.wood;
    final radius = StuHome.spineRadius;
    final ink = AppAreaScope.of(context).ink;
    return MergeSemantics(child: Semantics(
      button: true,
      label: label == null ? hint : '$label, $hint',
      child: _ShelfSlot(gap: gap, onTap: onTap, child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: slotKey ?? (label == null ? null : const ValueKey('home.library.add')),
          borderRadius: radius,
          onTap: onTap,
          child: AppDashedBox(
            color: wood.dark.withValues(alpha: .7),
            fill: wood.a.withValues(alpha: .45),
            radius: radius,
            child: SizedBox(
              width: width,
              height: height,
              child: ExcludeSemantics(
                child: Padding(
                  padding: StuHome.spinePad,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: StuHome.addDot,
                      height: StuHome.addDot,
                      decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                      child: Icon(Icons.add_rounded, size: AppIconSize.sm, color: appInkOnFill(context, ink)),
                    ),
                    if (label != null) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Flexible(
                        child: horizontal
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(label!, maxLines: 1, textAlign: TextAlign.center, style: StuHomeType.slotLabel(context).copyWith(color: wood.dark)),
                              )
                            : RotatedBox(
                                quarterTurns: 1,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(label!, maxLines: 1, style: StuHomeType.slotLabel(context).copyWith(color: wood.dark)),
                                ),
                              ),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
      )),
    ));
  }
}

/// The spine's progress: a 4 px track in the title's ink at 40 %, filled to [percent] (white where the design's white reads, D-2251).
class _SpineBar extends StatelessWidget {
  const _SpineBar({required this.percent, required this.color, required this.track});

  final int percent;
  final Color color, track;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(StuHome.spineBarRadius);
    return Container(
      height: StuHome.spineBarH,
      decoration: BoxDecoration(color: track, borderRadius: r),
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

/// Every book of [books] in ONE case (the cabinet behind the knob): at least two shelves, and as many more as the
/// books take, so the case grows with the library. The same wood and spines as [StudentShelfCard], no slots and no
/// wave. [grand] (the teacher's library page): the books stand face-out ([_Cover]), the title horizontal, in a
/// larger case, and each shelf's covers stretch to fill it ([studentGrandFit]).
class StudentShelfWall extends StatelessWidget {
  const StudentShelfWall({super.key, required this.books, this.grand = false});

  final List<StudentShelfBook> books;
  final bool grand;

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < StudentContinueGrid.min;
      final _CaseGeom g;
      final int fit;
      if (grand) {
        final inner = box.maxWidth - 2 * _CaseGeom.grandSide(phone) - 2 * _CaseGeom.grandInnerPad(phone);
        final f = studentGrandFit(inner,
            min: phone ? StuHome.grandCoverMinPhone : StuHome.grandCoverMin,
            max: phone ? StuHome.grandCoverMaxPhone : StuHome.grandCoverMax,
            gap: _CaseGeom.grandGap(phone));
        g = _CaseGeom.grand(phone: phone, cover: f.width);
        fit = f.fit;
      } else {
        g = _CaseGeom(phone: phone);
        fit = studentShelfFit(box.maxWidth - 2 * g.side - 2 * g.innerPad, spine: g.spine, gap: g.gap);
      }
      double spineH(int k) => (StuHome.spineHeights[k % StuHome.spineHeights.length] / _tallest) * (g.rowH - g.headroom);
      Widget row(int r) {
        final from = r * fit;
        final n = from >= books.length ? 0 : (books.length - from < fit ? books.length - from : fit);
        return SizedBox(
          height: g.rowH + g.plank,
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: g.plank, start: g.innerPad - g.gap, end: g.innerPad),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < n; i++)
                if (grand)
                  _Cover(
                    book: books[from + i],
                    gap: g.gap,
                    width: g.spine,
                    height: g.rowH - g.headroom,
                    small: phone,
                    lean: books[from + i].actions.isEmpty && studentShelfLeans(i, n, seed: r * 31)
                        ? studentShelfLeanSide(i, seed: r * 31) * StuHome.grandLeanTurn
                        : 0,
                  )
                else
                _Spine(
                  book: books[from + i],
                  gap: g.gap,
                  width: g.spine,
                  height: spineH(from + i),
                  small: phone,
                  wave: const AlwaysStoppedAnimation(0),
                  index: i,
                  onTouch: () {},
                ),
            ]),
          ),
        );
      }

      final rows = studentShelfRows(books.length, fit);
      // the cabinet's base board is a plain plinth (nothing stands on it)
      return CustomPaint(
        painter: _BookcasePainter(g: g, wood: wood, rows: rows),
        child: Padding(
          padding: EdgeInsets.fromLTRB(g.side, g.top, g.side, g.leg + g.ground),
          child: Column(mainAxisSize: MainAxisSize.min, children: [for (var r = 0; r < rows; r++) row(r), SizedBox(height: g.base)]),
        ),
      );
    });
  }
}

/// One book of the grand cabinet, face-out: the subject's colour (or [StudentShelfBook.imageUrl] under a dark
/// veil), a status band across the head (a published book has a clean head), the title horizontal (fitted, up to
/// three lines, never cut), the figure (students / sales) or the progress just above the foot, and the kind band
/// across the foot. One button with the spine's spoken label; it lifts under a pointer.
class _Cover extends StatefulWidget {
  const _Cover({required this.book, required this.gap, required this.width, required this.height, required this.small, this.lean = 0});

  final StudentShelfBook book;
  final double gap, width, height, lean;
  final bool small;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  bool _hover = false;

  /// A leaning cover (about one in five) tilts on its foot and straightens under a pointer.
  Widget _leaning(Widget child, AppMotion motion) => widget.lean == 0
      ? child
      : AnimatedRotation(
          key: const ValueKey('home.shelf.lean'),
          turns: _hover || motion.off ? 0 : widget.lean / (2 * math.pi),
          alignment: Alignment.bottomCenter,
          duration: motion.fast,
          curve: AppMotion.curve,
          child: child,
        );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final book = widget.book;
    final small = widget.small;
    final s = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(book.title), seed: book.title));
    final image = book.imageUrl;
    final hasImage = image != null && image.isNotEmpty;
    final fill = hasImage ? c.textDark : s.tone.color;
    final ink = hasImage ? appInkOnFill(context, c.textDark) : (passesContrast(s.fg, [fill]) ? s.fg : appInkOnFill(context, fill));
    final motion = AppMotion.of(context);
    final status = book.suggested ? 'hv2_suggested'.tr : book.ribbon;
    final stickerH = small ? StuHome.stickerHPhone : StuHome.stickerHCover;
    // a status (not "Suggested") is a flat paper tab inside the head, and the cover wears pencil hatching
    final tab = !book.suggested && status != null;
    final tabH = small ? StuHome.statusTabHPhone : StuHome.statusTabH;
    final ribbonCoverW = small ? StuHome.kindRibbonCoverWPhone : StuHome.kindRibbonCoverW;
    final foot = book.foot;
    final bar = foot == null && ((book.course && !book.saved) || book.percent > 0);
    final pad = small ? StuHome.grandCoverPadPhone : StuHome.grandCoverPad;
    final kindFill = book.course ? c.accent2 : c.kit.wood.a;
    final kindInk = book.course ? appInkOnFill(context, c.accent2) : c.kit.wood.dark;
    final menu = book.actions.isNotEmpty;
    Widget strip(String text, double height, Color bg, Color fg, Key key) => Container(
          key: key,
          height: height,
          width: double.infinity,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: pad),
          color: bg,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, maxLines: 1, style: StuHomeType.grandBand(context).copyWith(color: fg)),
          ),
        );
    final body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: StuHome.spineRadius,
        boxShadow: [
          BoxShadow(color: _bookShadow, offset: Offset(0, _hover ? 10 : 3), blurRadius: _hover ? 14 : 6),
          const BoxShadow(color: _bookContact, offset: Offset(0, 2), blurRadius: 3),
        ],
      ),
      child: Material(
        color: fill,
        borderRadius: StuHome.spineRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: book.onOpen,
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: Stack(children: [
              if (hasImage) ...[
                Positioned.fill(child: AppNetworkImage(url: image, fit: BoxFit.cover, fallback: const SizedBox.shrink())),
                Positioned.fill(child: ColoredBox(color: c.textDark.withValues(alpha: .55))),
              ],
              if (tab) Positioned.fill(child: CustomPaint(painter: _DraftHatch(ink.withValues(alpha: StuHome.draftHatchAlpha)))),
              // the binding along the start edge and a soft light across the board
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      stops: const [0, .06, .3, 1],
                      colors: [
                        c.textDark.withValues(alpha: .30),
                        c.onHero.withValues(alpha: .12),
                        c.onHero.withValues(alpha: 0),
                        c.textDark.withValues(alpha: .12),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Column(children: [
                    // the kind ribbon hangs at the end side of the head: the title starts beside it, under the sticker
                    SizedBox(height: tab ? pad + tabH : (status != null ? stickerH / 2 : 0)),
                    Expanded(
                      child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
                        Icon(courseSubjectIcon(courseSubjectKeyOf(book.title)),
                            size: small ? StuHome.grandGlyphPhone : StuHome.grandGlyph, color: ink.withValues(alpha: StuHome.grandGlyphAlpha)),
                        Positioned.fill(
                      child: Padding(
                        // a teacher's cover: the title keeps clear of the kind ribbon at the end side of the head
                        padding: book.kindAtFoot
                            ? EdgeInsetsDirectional.fromSTEB(pad, pad, StuHome.kindRibbonCoverEnd + ribbonCoverW + AppSpace.xxs, pad)
                            : EdgeInsets.all(pad),
                        child: AppFitText(
                          book.title,
                          style: StuHomeType.spineTitle(context).copyWith(color: ink),
                          min: small ? StuHome.grandTitleMinPhone : StuHome.grandTitleMin,
                          max: small ? StuHome.grandTitleMaxPhone : StuHome.grandTitleMax,
                          maxLines: StuHome.grandTitleLines,
                        ),
                      ),
                        ),
                      ]),
                    ),
                    if (foot != null)
                      Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(menu ? StuHome.coverMenuReserve : pad, 0, pad, StuHome.grandFigureGap),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (book.footIcon != null) ...[
                              Icon(book.footIcon, size: AppIconSize.sm, color: ink),
                              const SizedBox(width: StuHome.grandFigureGap),
                            ],
                            Text(foot, maxLines: 1, style: StuHomeType.grandFigure(context).copyWith(color: ink)),
                          ]),
                        ),
                      )
                    else if (bar)
                      Padding(
                        padding: EdgeInsets.fromLTRB(pad, 0, pad, StuHome.grandFigureGap),
                        child: Row(children: [
                          Expanded(child: _SpineBar(percent: book.percent, track: c.textDark.withValues(alpha: .38), color: ink)),
                          if (book.course && !book.saved) ...[
                            const SizedBox(width: StuHome.grandFigureGap),
                            Text('${appDigits('${book.percent}')}%',
                                maxLines: 1, style: StuHomeType.grandFigure(context).copyWith(color: ink)),
                          ],
                        ]),
                      ),
                    if (!book.kindAtFoot)
                      strip(studentShelfKind(book), small ? StuHome.grandTypeBandPhone : StuHome.grandTypeBand, kindFill, kindInk,
                          const ValueKey('home.shelf.kind'))
                    else
                      SizedBox(height: pad - StuHome.grandFigureGap),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    final cover = MergeSemantics(
      child: Semantics(
        button: true,
        label: _shelfBookLabel(book),
        child: _leaning(Stack(clipBehavior: Clip.none, children: [
                body,
                if (book.kindAtFoot)
                  PositionedDirectional(
                    top: 0,
                    end: StuHome.kindRibbonCoverEnd,
                    child: ExcludeSemantics(
                      child: _KindRibbon(
                        book: book,
                        width: ribbonCoverW,
                        style: StuHomeType.grandBand(context),
                        length: small ? StuHome.kindRibbonCoverLPhone : StuHome.kindRibbonCoverL,
                        notch: small ? StuHome.kindRibbonNotchPhone : StuHome.kindRibbonNotch,
                      ),
                    ),
                  ),
                if (book.saved && !book.suggested)
                  PositionedDirectional(
                    top: 0,
                    end: StuHome.savedMarkEnd,
                    child: const ExcludeSemantics(child: StudentSavedMark()),
                  ),
                if (tab)
                  PositionedDirectional(
                    top: pad,
                    start: pad,
                    child: ExcludeSemantics(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                            maxWidth: widget.width - 2 * pad - (book.kindAtFoot ? StuHome.kindRibbonCoverEnd + ribbonCoverW : 0)),
                        child: _StatusTab(book: book, text: status, height: tabH),
                      ),
                    ),
                  )
                else if (status != null)
                  PositionedDirectional(
                    top: StuHome.stickerCoverTop,
                    start: StuHome.stickerCoverStart,
                    child: ExcludeSemantics(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: widget.width * .7),
                        child: _StatusSticker(
                          text: status,
                          tone: book.suggested ? StudentShelfTone.warning : book.statusTone,
                          height: stickerH,
                          cover: true,
                        ),
                      ),
                    ),
                  ),
              ]), motion),
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: _ShelfSlot(
        gap: widget.gap,
        onTap: book.onOpen,
        child: AnimatedSlide(
          duration: motion.fast,
          curve: AppMotion.curve,
          offset: Offset(0, _hover && !motion.off ? -StuHome.hoverRise / widget.height : 0),
          child: !menu
              ? cover
              : Stack(clipBehavior: Clip.none, children: [
                  cover,
                  PositionedDirectional(
                    start: StuHome.coverMenuInset,
                    bottom: StuHome.coverMenuInset,
                    child: _CoverMenu(book: book, ink: ink, small: small),
                  ),
                ]),
        ),
      ),
    );
  }
}

/// The round ⋮ at the foot of a face-out cover: a glass disc in the cover's ink, a full touch target around it, and
/// the book's [StudentShelfBook.actions] in the app's menu (Delete ruled off, in red).
class _CoverMenu extends StatelessWidget {
  const _CoverMenu({required this.book, required this.ink, required this.small});

  final StudentShelfBook book;
  final Color ink;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final actions = book.actions;
    final disc = small ? StuHome.coverMenuDiscPhone : StuHome.coverMenuDisc;
    return SizedBox.square(
      dimension: AppTouch.min,
      child: PopupMenuButton<int>(
        key: const ValueKey('home.shelf.menu'),
        tooltip: '${'course_list_more'.tr}: ${book.title}',
        padding: EdgeInsets.zero,
        position: PopupMenuPosition.under,
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
        icon: DecoratedBox(
          decoration: BoxDecoration(
            color: c.textDark.withValues(alpha: .32),
            shape: BoxShape.circle,
            border: Border.all(color: ink.withValues(alpha: .35), width: AppBorder.hairline),
          ),
          child: SizedBox.square(
            dimension: disc,
            child: Icon(Icons.more_vert_rounded, size: AppIconSize.sm, color: c.onHero),
          ),
        ),
        onSelected: (i) => actions[i].onSelected(),
        itemBuilder: (_) => [
          for (var i = 0; i < actions.length; i++) ...[
            if (actions[i].danger && i > 0) const PopupMenuDivider(),
            PopupMenuItem<int>(
              value: i,
              child: Row(children: [
                Icon(actions[i].icon, size: AppIconSize.sm, color: actions[i].danger ? c.danger : c.textMedium),
                AppSpace.gapSm,
                Flexible(
                  child: Text(
                    actions[i].label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.row(context).copyWith(color: actions[i].danger ? c.danger : c.textDark),
                  ),
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

/// The "Saved" mark of a spine (home v2): a small bookmark ribbon in the primary colour, its tail cut in a V, with a
/// soft shadow on the spine. Unlike the "Suggested" ribbon (a slanted accent band with a word) it carries no text.
class StudentSavedMark extends StatelessWidget {
  const StudentSavedMark({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .30), offset: const Offset(0, 2), blurRadius: 3, spreadRadius: -1)],
      ),
      child: ClipPath(
        clipper: const _BookmarkClipper(),
        child: Container(
          key: const ValueKey('home.shelf.saved'),
          width: StuHome.savedMarkW,
          height: StuHome.savedMarkH,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [c.primary, Color.alphaBlend(c.textDark.withValues(alpha: .22), c.primary)],
            ),
          ),
        ),
      ),
    );
  }
}

/// A bookmark: a rectangle whose foot is cut in a V a third of its width deep.
class _BookmarkClipper extends CustomClipper<Path> {
  const _BookmarkClipper({this.notch});

  /// How deep the V is cut; null = a third of the width.
  final double? notch;

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width / 2, size.height - (notch ?? size.width / 3))
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_BookmarkClipper oldClipper) => oldClipper.notch != notch;
}
