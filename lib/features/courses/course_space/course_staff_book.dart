// lib/features/courses/course_space/course_staff_book.dart
//
// The course's book on the staff's header (CP1): the teacher, a supervisor or an admin who opens the course page
// sees the course as the same book the student sees (SubjectBook + SubjectBookStage, D-1929), and the book opens on
// the course's figures: the inside page holds up to six tiles (students, earnings, classes, hours, price, rating),
// the cover's back the picture page with the classes done as a ring. Plain values only, no provider and no request
// of its own: the screen hands over the numbers its header already shows.
//
//   wide     the book stands at the start of the header; a resting mouse opens it (it closes when the mouse leaves
//            the spread), a tap holds it open or closes it, Enter / Space toggle it. The open spread fills the stage
//            toward the end, over the text beside it.
//   compact  the small book beside the title (as on the enrolled phone): a tap, Enter or Space opens the spread in
//            a sheet.
//
// Motion: the stage's own cover turn (twice the slow step), nothing under Reduce motion.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart';

/// One figure on the book's inside page.
class CourseBookStat {
  const CourseBookStat({required this.icon, required this.value, required this.label, this.accent = AppAccent.sun});

  final IconData icon;
  final String value, label;
  final AppAccent accent;
}

/// Everything the staff's book shows.
class CourseStaffBookData {
  const CourseStaffBookData({
    required this.title,
    this.subject,
    this.grade,
    this.teacher,
    this.imageUrl = '',
    this.stats = const [],
    this.progress,
    this.progressLabel,
  });

  final String title;

  /// The server's subject (slug or name): the cover's colour.
  final String? subject, grade, teacher;
  final String imageUrl;

  /// Up to six: the inside page draws them in two columns.
  final List<CourseBookStat> stats;

  /// The classes done (0..1) on the picture page, and its line.
  final double? progress;
  final String? progressLabel;

  /// What a screen reader says before the tap hint: the title and every figure.
  String get spoken => appDigits([
        title,
        if (stats.isNotEmpty) '${'cp1_book_figures'.tr}: ${[for (final s in stats) '${s.value} ${s.label}'].join('، ')}',
        if (progressLabel != null && progressLabel!.isNotEmpty) progressLabel!,
      ].join('. '));
}

/// The closed book's size for a width.
Size courseStaffBookSize(double width) => subjectBookSize(width);

class CourseStaffBook extends StatefulWidget {
  const CourseStaffBook({
    super.key,
    required this.data,
    required this.width,
    this.compact = false,
    this.startOpen = false,
    this.onOpenChanged,
  });

  /// The wide book starts to open or to close (the hero widens the book's room with it).
  final ValueChanged<bool>? onOpenChanged;

  final CourseStaffBookData data;

  /// The closed book's width; a wide book's stage is twice that.
  final double width;
  final bool compact;

  /// Open from the first frame (renders, tests).
  final bool startOpen;

  @override
  State<CourseStaffBook> createState() => _CourseStaffBookState();
}

class _CourseStaffBookState extends State<CourseStaffBook> {
  late bool _open = widget.startOpen && !widget.compact;
  bool _focused = false;

  CourseStaffBookData get d => widget.data;

  Widget _book(SubjectBookFace face, Size size) => SubjectBook(
        title: d.title,
        subject: d.subject,
        grade: d.grade,
        teacher: d.teacher,
        facts: [
          for (final s in d.stats.take(6))
            SubjectFact(icon: s.icon, value: s.value, label: appDigits(s.label), accent: s.accent),
        ],
        maxFacts: 6,
        progress: d.progress,
        progressLabel: d.progressLabel == null ? null : appDigits(d.progressLabel!),
        imageUrl: d.imageUrl,
        face: face,
        size: size,
        showOpenChip: !widget.compact && size.width >= kSubjectBookWide.width,
      );

  void _toggle() {
    if (widget.compact) {
      _openSheet();
    } else {
      setState(() => _open = !_open);
    }
  }

  void _openSheet() => showAppSheet<void>(
        context,
        (sheet) => AppAreaScope(
          area: AppArea.learn,
          child: SubjectBookSheet(book: _book, onClose: () => Navigator.of(sheet).maybePop()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = courseStaffBookSize(widget.width);
    final stage = SubjectBookStage(
      open: _open,
      onToggle: _toggle,
      closed: size,
      hint: false,
      opensToEnd: !widget.compact,
      auto: !widget.compact,
      followScroll: false,
      semanticsLabel: d.spoken,
      onShownChanged: widget.onOpenChanged,
      book: _book,
    );
    return FocusableActionDetector(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          _toggle();
          return null;
        }),
      },
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      mouseCursor: SystemMouseCursors.click,
      child: Stack(clipBehavior: Clip.none, children: [
        stage,
        // the keyboard's ring around the closed book
        if (_focused)
          PositionedDirectional(
            start: -AppSpace.xxs,
            top: -AppSpace.xxs,
            width: size.width + AppSpace.xxs * 2,
            height: size.height + AppSpace.xxs * 2,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: c.onHero, width: AppBorder.focus),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
