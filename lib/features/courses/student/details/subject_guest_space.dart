// lib/features/courses/student/details/subject_guest_space.dart
//
// The subject page before the student subscribes (SubjectProfile rows 1-2, SubjMGuest / SubjWGuest; BK). Plain
// values, no provider: the course screen (`course_detail_screen.dart`) fills it for a visitor and a student who is
// not enrolled.
//
//   hero    the learn area's band: the spiral book in the subject's colour with "اضغط على الكتاب" (tap → the
//           spread with the facts and the first lessons, in place: tap again or "أغلق الكتاب" closes it; the closed
//           book is half the page wide, at most AppHeroMetrics.bookMaxWide), the grade and the kind pills,
//           the title, "المعلم" + the name, the lessons and rating chips
//   body    the price card ("١٩٩ ريال في الشهر", "احجز المادة", "شوف مقدمة المادة"), the extra cards (a booking
//           of this subject, the payment status, a live class), "وش بتاخذ في المادة", the teacher, "تشمل",
//           "المزيد" (the course's other pages: عن الدورة, the exams, the reviews, the path …)
//   phone   one column, the forward button pinned at the bottom; from 1000 px two columns
//
// Never a student count (privacy). Wording: "دورة", "حصة" / "درس", never "جلسة" or "كورس".
// Motion (subject page): M12 on the book, M1 on the cards, M9 on taps.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:flutter_education_app/config/app_config.dart' show Trans;

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart'
    show CourseSpaceAction, CourseSpaceTopAction;
import 'package:flutter_education_app/features/courses/course_space/subject_space.dart';

class SubjectGuestSpace extends StatefulWidget {
  const SubjectGuestSpace({
    super.key,
    required this.title,
    required this.teacher,
    this.subject,
    this.grade,
    this.kindLabel,
    this.teacherImageUrl,
    this.teacherYears,
    this.teacherBio,
    this.onTeacher,
    this.lessonsCount = 0,
    this.rating,
    this.facts = const [],
    this.bookNote,
    this.steps = const [],
    this.price,
    this.priceNote,
    this.priceBlock,
    this.primaryLabel,
    this.onPrimary,
    this.notes = const [],
    this.status,
    this.onPreview,
    this.includes = const [],
    this.extras = const [],
    this.more = const [],
    this.menu = const [],
    this.onBack,
    this.onRefresh,
    this.bookHover = false,
  });

  /// A resting mouse opens the book and leaving it closes it (CP1: a visitor, a supervisor, an admin); the
  /// student who has not subscribed keeps the tap only.
  final bool bookHover;

  final String title;
  final String? subject, grade;

  /// "حصص مباشرة ودروس مسجّلة" — what the course is made of.
  final String? kindLabel;
  final String teacher;
  final String? teacherImageUrl;
  final int? teacherYears;
  final String? teacherBio;
  final VoidCallback? onTeacher;
  final int lessonsCount;
  final String? rating;
  final List<SubjectFact> facts;

  /// The open book's line under the facts ("مع كل درس دفتر وتمارين").
  final String? bookNote;

  /// "وش بتاخذ في المادة": the first steps of the path (the card shows [kSubjectPathSteps]).
  final List<SubjectStep> steps;

  /// "١٩٩ ريال" + "في الشهر"; or [priceBlock] (the course's own price block with its discount).
  final String? price, priceNote;
  final Widget? priceBlock;

  /// "احجز المادة"; null (or [onPrimary] null) → no button (a note in [notes] says why).
  final String? primaryLabel;
  final VoidCallback? onPrimary;

  /// Above the buttons: a refusal, a plan that ended, «أضف لمكتبتي».
  final List<Widget> notes;

  /// The payment status (a transfer under review): it draws nothing most of the time, so it never counts as content.
  final Widget? status;

  /// "شوف مقدمة المادة"; null hides it.
  final VoidCallback? onPreview;

  /// "تشمل": what the subject includes, a few words each.
  final List<String> includes;

  /// Cards under the price card (a booking of this subject, the archive, a live class …).
  final List<Widget> extras;
  final List<CourseSpaceAction> more;
  final List<CourseSpaceTopAction> menu;
  final VoidCallback? onBack;
  final Future<void> Function()? onRefresh;

  @override
  State<SubjectGuestSpace> createState() => _SubjectGuestSpaceState();
}

class _SubjectGuestSpaceState extends State<SubjectGuestSpace> {
  bool _open = false;

  SubjectGuestSpace get w => widget;

  Widget _book({required SubjectBookFace face, required Size size, bool chip = true}) => SubjectBook(
        title: w.title,
        subject: w.subject,
        grade: w.grade,
        teacher: w.teacher,
        facts: w.facts,
        note: w.bookNote,
        toc: [for (final s in w.steps.take(4)) s.title],
        face: face,
        size: size,
        showOpenChip: chip,
      );

  void _tapBook() => setState(() => _open = !_open);

  @override
  Widget build(BuildContext context) => AppAreaScope(
        area: AppArea.learn,
        child: LayoutBuilder(builder: (context, box) {
          final width = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.sizeOf(context).width;
          final phone = width < Breakpoints.mobile;
          final twoCols = width >= Breakpoints.desktop;
          final gutter = AppSpace.gutter(width);
          final body = Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AppWidth.content.max),
                child: twoCols ? _twoColumns(phone: phone) : _stack([..._mainCards(phone: phone), ..._sideCards()]),
              ),
            ),
          );
          final view = SubjectPageFrame(
            bar: SubjectTopBar(title: w.title, state: 'sb_subj_browsing'.tr, onBack: w.onBack, menu: w.menu, phone: phone),
            hero: phone ? _phoneHero(context, width - 2 * gutter) : _wideHero(context),
            body: body,
            phone: phone,
            // `.pf-hero` 22 + `.pf-top` 22 - the stage's 10 (wide); 14 + 6 (phone)
            heroTop: phone ? AppSpace.ml : AppSpace.xl + AppSpace.hair,
            // `.pf-hero` padding-bottom 118 (wide) / 92 (phone) less the overlap, less the hint's touch room
            heroFoot: phone ? AppSpace.sm : AppSpace.md,
            onRefresh: w.onRefresh,
          );
          final buy = phone && w.primaryLabel != null && w.onPrimary != null;
          if (!buy) return view;
          return Column(children: [Expanded(child: view), _footer(context)]);
        }),
      );

  // ── hero ───────────────────────────────────────────────────────────────────

  /// From [Breakpoints.mobile]: the stage at the start with the book leaning back in it, the text beside it.
  Widget _wideHero(BuildContext context) => SubjectWideHero(
        stage: (closed) => Padding(
          // the book sits in the middle of the 470 high stage: 35 above it at the reference
          padding: EdgeInsets.only(top: (AppSpace.xl + AppSpace.hair + 1) * closed.width / kSubjectBookWide.width),
          child: SubjectBookStage(
            open: _open,
            onToggle: _tapBook,
            auto: w.bookHover,
            followScroll: false,
            closed: closed,
            book: (face, size) => _book(face: face, size: size),
          ),
        ),
        info: _info(context, phone: false),
      );

  /// A phone: the book (160 × 220, `.pf-book` at 760 px) centred over the text; it opens in place, its spread
  /// sharing the row.
  Widget _phoneHero(BuildContext context, double inner) {
    final closed = subjectBookSize(math.min(kSubjectBookSheet.width, inner / 2));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // `.pf-stage` 292 high with the 220 book in its middle
      SizedBox(height: (AppSpace.xl + AppSpace.xxs) * closed.width / kSubjectBookSheet.width),
      Center(
        child: SubjectBookStage(
          open: _open,
          onToggle: _tapBook,
          auto: w.bookHover,
          followScroll: false,
          closed: closed,
          book: (face, size) => _book(face: face, size: size),
        ),
      ),
      const SizedBox(height: AppSpace.sm),
      _info(context, phone: true),
    ]);
  }

  Widget _info(BuildContext context, {required bool phone}) {
    final c = context.colors;
    final gap = phone ? AppSpace.sm : AppSpace.sm + AppSpace.hair;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (w.grade != null && w.grade!.isNotEmpty) SubjectHeroPill(label: w.grade!),
          if (w.kindLabel != null) SubjectHeroPill(label: w.kindLabel!),
        ]),
        SizedBox(height: gap),
        Semantics(
          header: true,
          child: Text(
            w.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            // `.pf-h1` 40 (27 on a phone)
            style: (phone
                    ? AppType.heading(context, optical: 27, sans: 24, height: 1.4)
                    : AppType.heading(context, optical: 40, sans: 36, height: 1.4))
                .copyWith(color: c.onHero, fontWeight: FontWeight.w700),
          ),
        ),
        SizedBox(height: gap),
        InkWell(
          onTap: w.onTeacher,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SubjectAvatar(
              name: w.teacher,
              imageUrl: w.teacherImageUrl,
              ring: c.heroGlassBorder,
              gap: false,
              size: AppSpace.xxl - AppSpace.hair,
            ),
            const SizedBox(width: AppSpace.sm),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('bk_teacher_label'.tr,
                    style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .78), fontSize: 12.5)),
                Text(w.teacher, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppType.bodyStrong(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
        if (w.lessonsCount > 0 || w.rating != null) ...[
          SizedBox(height: gap),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (w.lessonsCount > 0)
              SubjectHeroPill(label: sbLessons(w.lessonsCount), icon: Icons.menu_book_outlined, chip: true),
            if (w.rating != null)
              SubjectHeroPill(
                label: sbFill('sb_subj_rating', {'n': appDigits(w.rating!)}),
                icon: Icons.star_rounded,
                chip: true,
              ),
          ]),
        ],
      ],
    );
  }

  // ── body ───────────────────────────────────────────────────────────────────

  Widget _priceCard({required bool phone}) {
    final c = context.colors;
    final price = w.priceBlock ??
        (w.price == null
            ? null
            : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(w.price!, style: AppType.figureLarge(context).copyWith(color: c.textDark)),
                if (w.priceNote != null) Text(w.priceNote!, style: AppType.body(context).copyWith(color: c.textMedium)),
              ]));
    final preview = w.onPreview == null
        ? null
        : AppButton.secondary(
            label: 'bk_preview'.tr,
            icon: Icons.play_arrow_rounded,
            size: AppButtonSize.lg,
            expand: phone,
            onPressed: w.onPreview,
          );
    final buy = !phone && w.primaryLabel != null && w.onPrimary != null
        ? AppButton.hot(label: w.primaryLabel!, trailingIcon: Icons.arrow_forward_rounded, size: AppButtonSize.lg, onPressed: w.onPrimary)
        : null;
    final notes = [?w.status, ...w.notes];
    if (price == null && preview == null && buy == null) {
      // only the transfer status, which draws nothing most of the time: never an empty white card
      if (w.notes.isEmpty) return w.status ?? const SizedBox.shrink();
      // only notes (nothing to book now, a refusal): still a card. This is the first block over the hero's foot, and
      // a tinted note drawn bare there could not be read
      return AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, n) in w.notes.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.sm), n],
          ?w.status,
        ]),
      );
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (phone) ...[
          ?price,
          for (final n in notes) ...[const SizedBox(height: AppSpace.sm), n],
          if (preview != null) ...[const SizedBox(height: AppSpace.md), preview],
        ] else ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.lg,
            runSpacing: AppSpace.md,
            children: [
              ?price,
              Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [?buy, ?preview]),
            ],
          ),
          for (final n in notes) ...[const SizedBox(height: AppSpace.sm), n],
        ],
      ]),
    );
  }

  Widget _pathCard() {
    final shown = w.steps.take(kSubjectPathSteps).toList();
    final c = context.colors;
    return AppCard(
      title: 'bk_path_guest'.tr,
      // the note hugs the card's end (the reference)
      action: Flexible(
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text('bk_path_guest_note'.tr, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.textMedium)),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, s) in shown.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          AppFlipIn(index: i, group: 'guest_path', child: SubjectStepRow(key: ValueKey('guest_step_${s.id}'), step: s)),
        ],
      ]),
    );
  }

  Widget _includesCard() {
    final c = context.colors;
    return AppCard(
      title: 'bk_includes'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, t) in w.includes.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.check_rounded, size: AppIconSize.md, color: c.kit.ok.ink),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(t, style: AppType.body(context))),
          ]),
        ],
      ]),
    );
  }

  List<Widget> _mainCards({required bool phone}) => [
        _priceCard(phone: phone),
        ...w.extras,
        if (w.steps.isNotEmpty) _pathCard(),
      ];

  List<Widget> _sideCards() => [
        if (w.teacher.isNotEmpty)
          SubjectTeacherCard(
            name: w.teacher,
            imageUrl: w.teacherImageUrl,
            years: w.teacherYears,
            bio: w.teacherBio,
            onOpen: w.onTeacher,
          ),
        if (w.includes.isNotEmpty) _includesCard(),
        if (w.more.isNotEmpty) SubjectMoreCard(items: w.more),
      ];

  Widget _stack(List<Widget> cards, {int from = 0}) => _CardStack(
        gap: AppSpace.md,
        children: [for (final (i, card) in cards.indexed) AppFlipIn(index: from + i, group: 'guest_cards', child: card)],
      );

  Widget _twoColumns({required bool phone}) {
    final main = _mainCards(phone: phone);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: _stack(main)),
      const SizedBox(width: AppSpace.lg),
      SizedBox(width: kSubjectAsideW, child: _stack(_sideCards(), from: main.length)),
    ]);
  }

  Widget _footer(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
          child: LayoutBuilder(builder: (context, box) {
            final button = AppButton.hot(
              key: const ValueKey('subject.guest.primary'),
              label: w.primaryLabel!,
              size: AppButtonSize.lg,
              expand: w.price == null,
              onPressed: w.onPrimary,
            );
            if (w.price == null) return button;
            // the reference: the price at the start, the button hugging its label at the end. The button keeps its
            // whole label (a spacer beside it used to take half the room, and a narrow phone read «اختر…»): the
            // price gives way first, scaled down
            return Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (w.priceNote != null) Text(w.priceNote!, style: AppType.meta(context)),
                    Text(w.price!, style: AppType.figure(context).copyWith(color: c.textDark)),
                  ]),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(box.maxWidth / 2, box.maxWidth - AppSpace.md - AppSpace.xxxl)),
                child: button,
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Full-width cards one under the other, [gap] apart. A card that draws nothing (the packages of a course that lists
/// none, a status with nothing to say) takes no gap: whether it is empty is only known once it is laid out.
class _CardStack extends MultiChildRenderObjectWidget {
  const _CardStack({required this.gap, required super.children});

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCardStack(gap);

  @override
  void updateRenderObject(BuildContext context, _RenderCardStack renderObject) => renderObject.gap = gap;
}

class _CardStackData extends ContainerBoxParentData<RenderBox> {}

class _RenderCardStack extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _CardStackData>, RenderBoxContainerDefaultsMixin<RenderBox, _CardStackData> {
  _RenderCardStack(this._gap);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CardStackData) child.parentData = _CardStackData();
  }

  double _stack(double Function(RenderBox child) heightOf, {bool place = false}) {
    var y = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final h = heightOf(child);
      final top = h > 0 && y > 0 ? y + _gap : y;
      if (place) (child.parentData! as _CardStackData).offset = Offset(0, top);
      if (h > 0) y = top + h;
    }
    return y;
  }

  @override
  void performLayout() {
    final each = BoxConstraints.tightFor(width: constraints.maxWidth);
    size = constraints.constrain(Size(constraints.maxWidth, _stack((c) {
      c.layout(each, parentUsesSize: true);
      return c.size.height;
    }, place: true)));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final each = BoxConstraints.tightFor(width: constraints.maxWidth);
    return constraints.constrain(Size(constraints.maxWidth, _stack((c) => c.getDryLayout(each).height)));
  }

  double _widest(double Function(RenderBox child) widthOf) {
    var w = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      w = math.max(w, widthOf(child));
    }
    return w;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _widest((c) => c.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) => _widest((c) => c.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) => _stack((c) => c.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) => _stack((c) => c.getMaxIntrinsicHeight(width));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
