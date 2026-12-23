// lib/features/courses/course_space/course_packages_section.dart — the student's «الباقات» on the course page (PLAN §2):
// GET /courses/{id}/packages, one card per package (how it is taught, sessions, price, seats left) and a «احجز» button
// that opens the package's own page, the EXISTING booking flow (join, seat hold, payment). No payment code here.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredPackagePage;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;
import 'package:flutter_education_app/utils/widget/base_page.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// What the booking says when the course cannot be booked right now: null = it can.
String? courseBookingNote(CourseModel c) {
  final closed = c.bookingClosed || c.bookingState == 'closed';
  if (closed) return _t('الحجز مغلق', 'Booking is closed');
  if (c.sellsByPackage && c.bookingState != 'open') return _t('مو متاحة للحجز الحين', 'Not available for booking right now');
  return null;
}

/// Opens the package list of [course] on its own page (the enrol button of a course sold by package leads here).
Future<void> openCoursePackages(BuildContext context, CourseModel course, {String? title}) => Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/course/packages'),
      builder: (_) => CoursePackagesPage(courseId: int.tryParse(course.id) ?? 0, title: title ?? ''),
    ));

class CoursePackagesPage extends StatelessWidget {
  const CoursePackagesPage({super.key, required this.courseId, this.title = '', this.api});

  final int courseId;
  final String title;
  final TeachersApi? api;

  @override
  Widget build(BuildContext context) => BasePage(
        enableFooterWidget: false,
        appBar: AppHeader(title: _t('الباقات', 'Packages')),
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.md),
          children: [
            if (title.isNotEmpty) ...[UserText(title, style: AppType.section(context)), AppSpace.gapMd],
            CoursePackagesSection(courseId: courseId, api: api, heading: false),
          ],
        ),
      );
}

/// The section: loads the course's packages once; draws nothing when there are none (and the course is not sold by
/// package) or while the kill switch is off.
class CoursePackagesSection extends StatefulWidget {
  const CoursePackagesSection({super.key, required this.courseId, this.api, this.heading = true, this.showNote = true, this.onBook});

  /// false: the page already says why booking is shut (its call to action carries the note).
  final bool showNote;

  final int courseId;
  final TeachersApi? api;
  final bool heading;

  /// Default: the package's own page (the existing booking flow).
  final ValueChanged<TeacherPackage>? onBook;

  @override
  State<CoursePackagesSection> createState() => _CoursePackagesSectionState();
}

class _CoursePackagesSectionState extends State<CoursePackagesSection> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  CoursePackagesList? _list;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!packagesOff()) unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.coursePackages(widget.courseId);
      if (!mounted) return;
      setState(() {
        _list = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = teachersErrorText(e);
      });
    }
  }

  Future<void> _book(TeacherPackage p) async {
    if (widget.onBook != null) return widget.onBook!(p);
    await Navigator.of(context).push(MaterialPageRoute<void>(settings: RouteSettings(name: '/packages/${p.id}'), builder: (_) => deferredPackagePage(p.id)));
    if (mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    if (packagesOff()) return const SizedBox.shrink();
    final l = _list;
    if (l == null) {
      if (_loading) return const AppListSkeleton(items: 2, withAvatar: false);
      return AppCard(child: AppErrorState(message: _error, onRetry: _load));
    }
    if (l.items.isEmpty && !l.sellsByPackage) return const SizedBox.shrink();
    return CoursePackagesView(list: l, heading: widget.heading, showNote: widget.showNote, onBook: _book);
  }
}

/// Plain values: the list and what a tap does (the layout test's subject).
class CoursePackagesView extends StatelessWidget {
  const CoursePackagesView({super.key, required this.list, this.heading = true, this.showNote = true, this.onBook});

  final bool showNote;

  final CoursePackagesList list;
  final bool heading;
  final ValueChanged<TeacherPackage>? onBook;

  /// A package the student can still book (or queue for) now.
  static bool bookable(TeacherPackage p, bool courseClosed) => !courseClosed && (p.state == 'open' || p.state == 'full');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final closed = list.courseClosed || list.bookingState == 'closed';
    final any = list.items.any((p) => !closed && p.state == 'open');
    final note = closed
        ? _t('الحجز مغلق', 'Booking is closed')
        : (!any && list.bookingState != 'open') || (!any && list.sellsByPackage)
            ? _t('مو متاحة للحجز الحين', 'Not available for booking right now')
            : null;
    return Column(
      key: const ValueKey('course.packages'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading) ...[Text(_t('الباقات', 'Packages'), style: AppType.section(context)), AppSpace.gapSm],
        if (note != null && showNote) ...[
          Semantics(
            container: true,
            child: Container(
              key: const ValueKey('course.packages.note'),
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.10), borderRadius: AppRadius.cardAll),
              child: Row(children: [
                Icon(closed ? Icons.lock_outline_rounded : Icons.info_outline_rounded, size: AppIconSize.md, color: c.warning),
                AppSpace.gapSm,
                Expanded(child: Text(note, style: AppType.body(context).copyWith(color: c.textDark))),
              ]),
            ),
          ),
          if (list.items.isNotEmpty) AppSpace.gapSm,
        ],
        for (final p in list.items) ...[
          CoursePackageCard(package: p, canBook: bookable(p, closed), closed: closed, onBook: onBook == null ? null : () => onBook!(p)),
          AppSpace.gapSm,
        ],
      ],
    );
  }
}

/// One package for a student.
class CoursePackageCard extends StatelessWidget {
  const CoursePackageCard({super.key, required this.package, this.canBook = true, this.closed = false, this.onBook});

  /// The course is closed: no booking button (a package the student already holds still opens).
  final bool closed;

  final TeacherPackage package;
  final bool canBook;
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = package;
    final mine = p.myEnrollment?.status == 'active';
    final held = p.myEnrollment?.live ?? false;
    final full = p.state == 'full' || p.isFull;
    final left = p.seatsLeft;
    final facts = [
      if (p.mode != null) packageModeLabel(p.mode!),
      if (p.mode == 'in_person' && p.place != null) packagePlaceLabel(p.place!, forStudent: true),
      countText(p.sessionsCount, ar1: 'حصة واحدة', ar2: 'حصتان', arFew: '${appNumber(p.sessionsCount)} حصص', arMany: '${appNumber(p.sessionsCount)} حصة', en1: '1 session', en: '${p.sessionsCount} sessions'),
      _t('${appNumber(p.sessionMinutes)} دقيقة', '${p.sessionMinutes} min'),
      if (p.durationWeeks != null) countText(p.durationWeeks!, ar1: 'أسبوع واحد', ar2: 'أسبوعان', arFew: '${appNumber(p.durationWeeks!)} أسابيع', arMany: '${appNumber(p.durationWeeks!)} أسبوعاً', en1: '1 week', en: '${p.durationWeeks} weeks'),
    ].join(' · ');
    final seats = p.isRecorded
        ? null
        : full
            ? _t('مكتملة', 'Full')
            : left == null
                ? null
                : countText(left, ar1: 'متبقٍّ مقعد واحد', ar2: 'متبقٍّ مقعدان', arFew: 'متبقٍّ ${appNumber(left)} مقاعد', arMany: 'متبقٍّ ${appNumber(left)} مقعداً', en1: '1 seat left', en: '$left seats left');
    return AppCard(
      key: ValueKey('course.package.${p.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: UserText(block: false, p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
          if (mine) ...[AppSpace.gapXs, AppStatusBadge(label: _t('مشترك', 'Joined'), tone: AppTone.success)],
        ]),
        if (facts.isNotEmpty) Text(facts, style: AppType.meta(context)),
        AppSpace.gapSm,
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(packagePriceLabel(p.finalPrice, p.currency), style: AppType.figure(context)),
              ),
              if (seats != null) Text(seats, style: AppType.meta(context).copyWith(color: full ? c.warning : c.textMedium)),
            ]),
          ),
          AppSpace.gapSm,
          if (mine || held)
            AppButton.secondary(key: ValueKey('course.package.open.${p.id}'), label: mine ? _t('عرض', 'View') : _t('أكمل الحجز', 'Continue'), onPressed: onBook == null ? null : () async => onBook!())
          else if (!closed)
            AppButton.primary(
              key: ValueKey('course.package.book.${p.id}'),
              label: full && p.overbook == 'waitlist' ? _t('قائمة الانتظار', 'Waiting list') : full ? _t('عرض', 'View') : _t('احجز', 'Book'),
              onPressed: onBook == null || !canBook ? null : () async => onBook!(),
            ),
        ]),
      ]),
    );
  }
}
