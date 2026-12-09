// lib/features/home/student/home_sections.dart — the student home's cards (StuHome?screen=home, v7).
//
//   ("Needs your attention" and "Today" moved into the hero as glass panels: home_hero_panels.dart, v11 P5)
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
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show passesContrast;
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_fit_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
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
  const StudentShelfBook({required this.title, required this.onOpen, this.percent = 0, this.course = false, this.suggested = false});

  final String title;

  /// Progress 0..100. A course always shows its bar and figure; a store book shows the bar only above 0.
  final int percent;

  /// A course I am enrolled in (top shelf) rather than a store book (bottom shelf).
  final bool course;

  /// Not mine yet: the "Suggested" ribbon across the top of the spine.
  final bool suggested;
  final VoidCallback onOpen;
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
  const StudentShelfCard({super.key, required this.books, this.courses = const [], this.total, this.onStore, this.onAll, this.onAdd, this.onGame});

  /// The store books (bottom shelf) and the courses (top shelf).
  final List<StudentShelfBook> books, courses;

  /// How many things the library holds in all (the figure on "Show all"); the two lists' length when not given.
  final int? total;
  final VoidCallback? onStore;

  /// "Show all" (the whole library, both kinds).
  final VoidCallback? onAll;

  /// The empty place after the last course: the courses suggested to add.
  final VoidCallback? onAdd;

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
  }

  @override
  void dispose() {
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
    return _headCard(
      context,
      link: widget.onStore != null,
      head: _Head(
        title: 'sd_h_library'.tr,
        trailing: widget.onStore == null
            ? null
            : Align(alignment: AlignmentDirectional.centerEnd, child: _Link(label: 'sa_home_store'.tr, onTap: widget.onStore!)),
      ),
      body: [
        LayoutBuilder(builder: (context, box) {
          final phone = box.maxWidth < StudentContinueGrid.min;
          // the wave is the phone's; it rests under Reduce motion, behind another page and after the first tap
          syncMotionLoop(context, _wave, rest: 0, granted: phone && !_stopped && !empty);
          final g = _CaseGeom(phone: phone);
          final inner = box.maxWidth - 2 * g.side - 2 * g.innerPad;
          double spineH(int k) => (StuHome.spineHeights[k % StuHome.spineHeights.length] / _tallest) * (g.rowH - g.headroom);
          Widget shelfRow(int r) {
            final list = r == 0 ? courses : books;
            final add = r == 0 && widget.onAdd != null;
            final game = widget.onGame != null;
            final fit = studentShelfFit(inner, spine: g.spine, gap: g.gap, slots: (add ? 1 : 0) + (game ? 1 : 0));
            final n = list.length < fit ? list.length : fit;
            return SizedBox(
              height: g.rowH + g.plank,
              child: Padding(
                padding: EdgeInsetsDirectional.only(bottom: g.plank, start: g.innerPad - g.gap, end: g.innerPad),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < n; i++)
                    _Spine(
                      book: list[i],
                      gap: g.gap,
                      width: g.spine,
                      height: spineH(r * 3 + i),
                      small: phone,
                      wave: _wave,
                      index: r * 2 + i,
                      onTouch: _stop,
                    ),
                  if (add)
                    _AddSlot(
                        gap: g.gap,
                        width: g.spine,
                        height: spineH(7),
                        onTap: widget.onAdd!,
                        label: 'hv2_add_course'.tr,
                        hint: 'hv2_add_course_hint'.tr)
                  else if (n == 0 && r == 1 && widget.onStore != null)
                    _AddSlot(gap: g.gap, width: g.spine, height: spineH(4), onTap: widget.onStore!, hint: 'sa_home_shelf_browse'.tr),
                  const Spacer(),
                  if (game) _GameSlot(width: g.spine, onTap: widget.onGame!),
                ]),
              ),
            );
          }

          final total = widget.total ?? (books.length + courses.length);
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
                          Text('sa_home_shelf_empty'.tr,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body(context).copyWith(color: wood.dark)),
                          if (widget.onStore != null)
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
            Text('hv2_shelf_courses'.tr, style: StuHomeType.meta(context).copyWith(color: context.colors.textMedium)),
            Text('hv2_shelf_books'.tr, style: StuHomeType.meta(context).copyWith(color: context.colors.textMedium)),
          ]),
        ],
      ],
    );
  }
}

/// "Show all · 30" on the case's base board: a light pill on the wood, a full touch target around it.
class _ShowAll extends StatelessWidget {
  const _ShowAll({required this.count, required this.wood, required this.onTap});

  final int count;
  final _Wood wood;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // the count in brackets: a middle dot next to Arabic-Indic digits reads as a zero
    final label = '${'hv2_show_all'.tr} (${appDigits('$count')})';
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        key: const ValueKey('home.library.all'),
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
          child: Center(
            widthFactor: 1,
            child: Container(
              height: StuHome.caseButtonH,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: wood.a,
                shape: const StadiumBorder(),
                shadows: [BoxShadow(color: wood.dark.withValues(alpha: .45), offset: const Offset(0, 2))],
              ),
              child: ExcludeSemantics(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.link(context).copyWith(color: wood.dark))),
                  const SizedBox(width: AppSpace.xxs),
                  Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: wood.dark),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The game at the end of a shelf: a dashed place with the pad and "Game".
class _GameSlot extends StatelessWidget {
  const _GameSlot({required this.width, required this.onTap});

  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: 'hv2_game_hint'.tr,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('home.library.game'),
            borderRadius: BorderRadius.circular(StuHome.gameSlotRadius),
            onTap: onTap,
            child: CustomPaint(
              painter: _DashedSlotPainter(wood.dark, radius: StuHome.gameSlotRadius, fill: wood.a.withValues(alpha: .55)),
              child: SizedBox(
                width: width < AppTouch.min ? AppTouch.min : width,
                height: StuHome.gameSlotH,
                child: ExcludeSemantics(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.sports_esports_outlined, size: AppIconSize.md, color: wood.dark),
                    const SizedBox(height: AppSpace.hair),
                    Text('hv2_game'.tr, maxLines: 1, style: StuHomeType.slotLabel(context).copyWith(color: wood.dark)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tallest spine of the design's rhythm (the scale of the bookcase rows).
const double _tallest = 124;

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
        rowH = phone ? StuHome.caseRowPhone : StuHome.caseRowWide,
        headroom = phone ? StuHome.caseHeadroomPhone : StuHome.caseHeadroomWide,
        base = phone ? StuHome.caseBasePhone : StuHome.caseBaseWide,
        innerPad = phone ? 8 : 12,
        endW = phone ? 9 : 13,
        endH = phone ? 38 : 52,
        spine = phone ? StuHome.spineWPhone : StuHome.spineW,
        gap = phone ? StuHome.shelfGapPhone : StuHome.shelfGapWide;

  final bool phone;
  final double side, top, plank, leg, ground, rowH, headroom, base, innerPad, endW, endH, spine, gap;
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
    for (var r = 0; r < 2; r++) {
      final y = g.top + (r + 1) * (g.rowH + g.plank) - g.plank;
      _fade(c, Rect.fromLTWH(g.side, y - 9, innerW, 9), Alignment.bottomCenter, Alignment.topCenter, .2);
      _board(c, Rect.fromLTWH(g.side, y, innerW, g.plank), 11 + r * 7, plankBase);
      if (r == 0) _fade(c, Rect.fromLTWH(g.side, y + g.plank, innerW, 8), Alignment.topCenter, Alignment.bottomCenter, .3);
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
  bool shouldRepaint(_BookcasePainter old) => old.g.phone != g.phone || old.wood != wood;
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

/// One spine (home v2): the subject's colour with a bound book's side shading, two gilt lines at the head, the
/// title in the display face turned along the spine (fitted: one line, two for a long name, never cut), and at the
/// foot the progress, a horizontal bar under its figure. It rides the shelf's wave ([wave], phone) and lifts under a
/// pointer; a tap stops the wave ([onTouch]) and opens the book.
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
  });

  final StudentShelfBook book;
  final double gap, width, height;
  final bool small;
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
    final s = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(book.title), seed: book.title));
    final fill = s.tone.color;
    // the design's ink where it reads on the colour (AA), the best reading one where it does not (white on mint)
    final ink = passesContrast(s.fg, [fill]) ? s.fg : appInkOnFill(context, fill);
    final gilt = Color.lerp(c.kit.wood.light, ink, .25)!;
    final radius = StuHome.spineRadius;
    final motion = AppMotion.of(context);
    final bar = book.course || book.percent > 0;
    void tap() {
      widget.onTouch();
      book.onOpen();
    }

    Widget band() => Container(
          height: StuHome.spineBand,
          decoration: BoxDecoration(
            border: Border.symmetric(horizontal: BorderSide(color: gilt.withValues(alpha: .85), width: StuHome.spineBandLine)),
          ),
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
              Positioned.fill(
                child: Padding(
                  padding: StuHome.spinePad,
                  child: ExcludeSemantics(
                    child: Column(children: [
                      band(),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(StuHome.spineTitlePad),
                          child: RotatedBox(
                            quarterTurns: 1,
                            child: AppFitText(
                              book.title,
                              style: StuHomeType.spineTitle(context).copyWith(color: ink),
                              min: StuHome.spineTitleMin,
                              max: widget.small ? StuHome.spineTitleMaxPhone : StuHome.spineTitleMax,
                              maxLines: 2,
                            ),
                          ),
                        ),
                      ),
                      if (bar) ...[
                        if (book.course)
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
    final label = [
      book.title,
      if (book.suggested) 'hv2_suggested'.tr,
      if (book.course) '${appDigits('${book.percent}')}% ${'hv2_done_percent'.tr}',
    ].join(', ');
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
                child: Stack(clipBehavior: Clip.none, children: [
                  body,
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
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An empty place on a shelf: a dashed outline with a "+" (and, with [label], the words along the spine).
class _AddSlot extends StatelessWidget {
  const _AddSlot({required this.gap, required this.width, required this.height, required this.onTap, required this.hint, this.label});

  final double gap, width, height;
  final VoidCallback onTap;
  final String hint;
  final String? label;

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
          key: label == null ? null : const ValueKey('home.library.add'),
          borderRadius: radius,
          onTap: onTap,
          child: CustomPaint(
            painter: _DashedSlotPainter(wood.dark, fill: wood.a.withValues(alpha: .45)),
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
                        child: RotatedBox(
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

class _DashedSlotPainter extends CustomPainter {
  _DashedSlotPainter(this.color, {this.radius = 4, this.fill});

  final Color color;
  final double radius;
  final Color? fill;

  @override
  void paint(Canvas c, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.75), Radius.circular(radius)));
    if (fill != null) c.drawPath(path, Paint()..color = fill!);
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
  bool shouldRepaint(_DashedSlotPainter old) => old.color != color || old.fill != fill || old.radius != radius;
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

/// Every book of [books] on as many shelves as it takes, two shelves a case (the cabinet page behind "Show all"):
/// the same case, spines and wood as [StudentShelfCard], with no slots and no wave.
class StudentShelfWall extends StatelessWidget {
  const StudentShelfWall({super.key, required this.books});

  final List<StudentShelfBook> books;

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < StudentContinueGrid.min;
      final g = _CaseGeom(phone: phone);
      final inner = box.maxWidth - 2 * g.side - 2 * g.innerPad;
      final fit = studentShelfFit(inner, spine: g.spine, gap: g.gap);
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

      final rows = books.isEmpty ? 0 : ((books.length - 1) ~/ fit) + 1;
      final cases = (rows + 1) ~/ 2;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (var k = 0; k < cases; k++) ...[
          if (k > 0) const SizedBox(height: AppSpace.sm),
          CustomPaint(
            painter: _BookcasePainter(g: g, wood: wood),
            child: Padding(
              padding: EdgeInsets.fromLTRB(g.side, g.top, g.side, g.leg + g.ground),
              child: Column(mainAxisSize: MainAxisSize.min, children: [row(2 * k), row(2 * k + 1), SizedBox(height: g.base)]),
            ),
          ),
        ],
      ]);
    });
  }
}
