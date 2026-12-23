// lib/features/home/student/labelled_shelves.dart — a bookcase of NAMED shelves (part of home_sections.dart, so it
// shares the case's wood, spines and covers): the parent home's «مكتبة أبنائي», one shelf per child.
//
// Each shelf wears a small brass plaque under the board above it (the name, an avatar when given) and holds that
// shelf's books, upright spines or lying covers as the person chose (ShelfLayout, the head's switch). On the home a
// shelf shows what fits on one row and the case at most [StudentLabelledCase.max] shelves; the knob on the base board
// ("Show all") opens the rest. [StudentLabelledCase.wrap] (the full page) lets a shelf take as many rows as its books
// need. A shelf with no book says so in one calm line. No wave: the spines lift under a pointer only.
part of 'home_sections.dart';

/// One named shelf of [StudentLabelledCase] (plain values).
class StudentLabelledShelf {
  const StudentLabelledShelf({required this.id, required this.label, required this.books, this.leading, this.total, this.emptyLine});

  /// Tells the shelves apart (keys: `shelf.<id>`).
  final int id;

  /// The name on the plaque.
  final String label;

  /// The plaque's picture (a small avatar); null = the name alone.
  final Widget? leading;
  final List<StudentShelfBook> books;

  /// Every book the shelf holds (the server may send fewer); [books]' length when null.
  final int? total;

  /// The line of an empty shelf; null = the case's.
  final String? emptyLine;
}

/// A whole bookcase of named shelves (see the file header).
class StudentLabelledCase extends StatefulWidget {
  const StudentLabelledCase({
    super.key,
    required this.title,
    required this.shelves,
    required this.emptyLine,
    this.max,
    this.wrap = false,
    this.onAll,
    this.horizontal,
    this.layoutToggle = true,
  });

  final String title;
  final List<StudentLabelledShelf> shelves;

  /// The line on a shelf with no book.
  final String emptyLine;

  /// At most this many shelves; null = every one.
  final int? max;

  /// A shelf takes as many rows as its books need (the full page) instead of one row.
  final bool wrap;

  /// The knob on the base board, drawn when the case does not show everything (more shelves than [max], or a
  /// shelf with more books than its row holds); null = none.
  final VoidCallback? onAll;

  /// Lying covers instead of upright spines; null = the person's choice ([ShelfLayout.instance]).
  final bool? horizontal;

  /// The head's switch between upright and lying books.
  final bool layoutToggle;

  @override
  State<StudentLabelledCase> createState() => _StudentLabelledCaseState();
}

class _StudentLabelledCaseState extends State<StudentLabelledCase> {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wood = context.colors.kit.wood;
    final lying = widget.horizontal ?? ShelfLayout.instance.value;
    final all = widget.shelves;
    final shown = widget.max == null || all.length <= widget.max! ? all : all.sublist(0, widget.max!);
    final anyBook = all.any((s) => s.books.isNotEmpty);
    final toggle = widget.layoutToggle && anyBook
        ? AppIconButton(
            key: const ValueKey('home.library.layout'),
            icon: lying ? Icons.view_week_rounded : Icons.view_module_rounded,
            tooltip: (lying ? 'shelf_layout_vertical' : 'shelf_layout_horizontal').tr,
            onPressed: () => ShelfLayout.instance.set(!lying),
          )
        : null;
    // the plaque grows with the reader's text size, so a large text never spills out of it
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(StuHome.plaqueText) * _plaqueLine;
    final plaqueH = (line > StuHome.plaqueAvatar ? line : StuHome.plaqueAvatar) + StuHome.plaquePad;
    final label = plaqueH + StuHome.plaquePad;
    return _headCard(
      context,
      link: toggle != null,
      head: _Head(
        title: widget.title,
        trailing: toggle == null ? null : Align(alignment: AlignmentDirectional.centerEnd, child: toggle),
      ),
      body: [
        LayoutBuilder(builder: (context, box) {
          final phone = box.maxWidth < StudentContinueGrid.min;
          final ({int fit, double width})? cover = lying
              ? studentGrandFit(box.maxWidth - 2 * _CaseGeom.grandSide(phone) - 2 * _CaseGeom.grandInnerPad(phone),
                  min: phone ? StuHome.grandCoverMinPhone : StuHome.grandCoverMin,
                  max: phone ? StuHome.grandCoverMaxPhone : StuHome.grandCoverMax,
                  gap: _CaseGeom.grandGap(phone))
              : null;
          final g = cover != null ? _CaseGeom.grand(phone: phone, cover: cover.width, label: label) : _CaseGeom(phone: phone, label: label);
          final inner = box.maxWidth - 2 * g.side - 2 * g.innerPad;
          final fit = cover?.fit ?? studentShelfFit(inner, spine: g.spine, gap: g.gap);
          double spineH(int k) => (StuHome.spineHeights[k % StuHome.spineHeights.length] / _tallest) * (g.rowH - g.headroom);

          // the rows: one per shelf, or as many as its books need ([wrap]); the plaque on a shelf's first row
          final rows = <({StudentLabelledShelf shelf, int from, int n, int seed})>[];
          var clipped = shown.length < all.length;
          for (var i = 0; i < shown.length; i++) {
            final s = shown[i];
            final len = s.books.length;
            if ((s.total ?? len) > len) clipped = true;
            if (len == 0 || !widget.wrap) {
              if (len > fit) clipped = true;
              rows.add((shelf: s, from: 0, n: len < fit ? len : fit, seed: i));
            } else {
              for (var from = 0; from < len; from += fit) {
                rows.add((shelf: s, from: from, n: len - from < fit ? len - from : fit, seed: i));
              }
            }
          }
          final knob = widget.onAll != null && clipped;

          Widget row(int r) {
            final x = rows[r];
            final books = x.shelf.books;
            return SizedBox(
              height: g.rowH + g.plank,
              child: Stack(fit: StackFit.expand, children: [
                Padding(
                  padding: EdgeInsetsDirectional.only(bottom: g.plank, start: g.innerPad - g.gap, end: g.innerPad),
                  child: x.n == 0
                      ? Padding(
                          padding: EdgeInsetsDirectional.only(top: g.headroom, start: g.gap),
                          child: Center(
                            child: Text(x.shelf.emptyLine ?? widget.emptyLine,
                                key: ValueKey('shelf.${x.shelf.id}.empty'),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.body(context).copyWith(color: wood.dark)),
                          ),
                        )
                      : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          for (var i = 0; i < x.n; i++)
                            if (lying)
                              _Cover(
                                book: books[x.from + i],
                                gap: g.gap,
                                width: g.spine,
                                height: g.rowH - g.headroom,
                                small: phone,
                                lean: studentShelfLeans(i, x.n, seed: x.seed * 31 + r) ? studentShelfLeanSide(i, seed: x.seed * 31 + r) * StuHome.grandLeanTurn : 0,
                              )
                            else
                              _Spine(
                                book: books[x.from + i],
                                gap: g.gap,
                                width: g.spine,
                                height: spineH(x.seed * 3 + x.from + i),
                                small: phone,
                                wave: const AlwaysStoppedAnimation(0),
                                index: i,
                                onTouch: () {},
                              ),
                        ]),
                ),
                if (x.from == 0)
                  PositionedDirectional(
                    top: 0,
                    start: g.innerPad,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: inner * StuHome.plaqueShare),
                      child: _Plaque(
                        key: ValueKey('shelf.${x.shelf.id}.plaque'),
                        label: x.shelf.label,
                        count: x.shelf.total ?? books.length,
                        leading: x.shelf.leading,
                        height: plaqueH,
                        wood: wood,
                      ),
                    ),
                  ),
              ]),
            );
          }

          return CustomPaint(
            painter: _BookcasePainter(g: g, wood: wood, rows: rows.length),
            child: Padding(
              padding: EdgeInsets.fromLTRB(g.side, g.top, g.side, g.leg + g.ground),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var r = 0; r < rows.length; r++) row(r),
                SizedBox(
                  height: g.base,
                  child: knob ? Center(child: _ShowAll(count: all.length, wood: wood, onTap: widget.onAll!)) : null,
                ),
              ]),
            ),
          );
        }),
      ],
    );
  }
}

/// The line height of the plaque's words over their size.
const double _plaqueLine = 1.25;

/// The brass name plaque under the board above a shelf: the avatar, the name; a screen reader hears the name and
/// how many books the shelf holds, as the shelf's heading.
class _Plaque extends StatelessWidget {
  const _Plaque({super.key, required this.label, required this.count, required this.height, required this.wood, this.leading});

  final String label;
  final int count;
  final double height;
  final _Wood wood;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final n = countText(count,
        ar0: 'لا دورات', ar1: 'دورة واحدة', ar2: 'دورتان', arFew: '{n} دورات', arMany: '{n} دورة',
        en0: 'no courses', en1: '1 course', en: '{n} courses');
    return Semantics(
      header: true,
      label: '$label${AppConfig.lang == 'ar' ? '،' : ','} $n',
      excludeSemantics: true,
      child: Container(
        height: height,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: StuHome.plaquePad + StuHome.plaquePad),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(StuHome.plaqueRadius)),
          // brass lit from the top, the same metal as the knob
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [wood.a, wood.light],
          ),
          border: Border.all(color: wood.dark.withValues(alpha: .55)),
          boxShadow: [BoxShadow(color: wood.dark.withValues(alpha: .35), offset: const Offset(0, 1), blurRadius: 2)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (leading != null) ...[
            SizedBox.square(dimension: StuHome.plaqueAvatar, child: leading),
            const SizedBox(width: StuHome.plaquePad),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StuHomeType.tag(context).copyWith(fontSize: StuHome.plaqueText, height: _plaqueLine, color: wood.dark),
            ),
          ),
        ]),
      ),
    );
  }
}
