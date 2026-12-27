// lib/features/teachers/course_packages/my_courses_section.dart — «دوراتي» in the teacher's profile (PLAN §2.1): each
// course with its packages under it, every quick change saved at once with an undo, one request for the whole section
// (GET /me/courses-packages). The presentational pieces take plain values; the section owns the calls.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiClient;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredCourseForm;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_api.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart' show pkdNewRequestsText;
import 'package:flutter_education_app/features/home/teacher/queue_work_items.dart' show openTeacherCourseSessions;
import 'package:flutter_education_app/features/courses/teacher/wizard/package_flow.dart' show PackageMiniRow;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show RecurrenceSlotBuilder, isPackageClash, openPackageForm, resolvePackageClash;
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

String packagesCountText(int total, int open) {
  final all = countText(total, ar1: 'باقة وحدة', ar2: 'باقتين', arFew: '$total باقات', arMany: '$total باقة', en1: '1 package', en: '$total packages', ar0: 'ما فيه باقات', en0: 'No packages');
  if (total == 0) return all;
  final o = open == 0
      ? _t('ما فيه مفتوحة', 'none open')
      : countText(open, ar1: 'وحدة مفتوحة', ar2: 'ثنتين مفتوحة', arFew: '$open مفتوحة', arMany: '$open مفتوحة', en1: '1 open', en: '$open open');
  return '$all · $o';
}

/// The section «دوراتي»: loads once, then edits its list in place.
class MyCoursesSection extends StatefulWidget {
  const MyCoursesSection({super.key, this.api, this.deskApi, this.recurrenceSlot, this.onLoaded});

  final TeachersApi? api;

  /// The waiting package requests of each course (D-2960); tests pass their own.
  final PackagesDeskApi? deskApi;
  final RecurrenceSlotBuilder? recurrenceSlot;

  /// Told after every load and change (the hub's numbers).
  final ValueChanged<List<CourseWithPackages>>? onLoaded;

  @override
  State<MyCoursesSection> createState() => MyCoursesSectionState();
}

class MyCoursesSectionState extends State<MyCoursesSection> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  List<CourseWithPackages>? _items;
  bool _loading = true;
  String? _error;
  final Set<int> _open = {};
  final Set<int> _busy = {};
  final Set<int> _busyCourse = {};

  /// Course id → package booking requests waiting for me (only courses with packages are asked; quiet on failure).
  Map<int, int> _requests = const {};

  Future<void> _loadRequests(List<CourseWithPackages> items) async {
    final api = widget.deskApi ?? PackagesDeskApi();
    final ids = [for (final c in items) if (c.packages.isNotEmpty) c.course.id];
    if (ids.isEmpty) return;
    final found = <int, int>{};
    await Future.wait([
      for (final id in ids)
        api.desk(id).then((d) => found[id] = d.totals.counts.requested).catchError((_) => 0),
    ]);
    if (mounted) setState(() => _requests = found);
  }

  @override
  void initState() {
    super.initState();
    unawaited(reload());
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      _loading = _items == null;
      _error = null;
    });
    try {
      final r = await _api.coursesPackages();
      if (!mounted) return;
      setState(() {
        _items = r;
        _loading = false;
      });
      widget.onLoaded?.call(r);
      unawaited(_loadRequests(r));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = teachersErrorText(e);
      });
    }
  }

  void _set(List<CourseWithPackages> next) {
    setState(() => _items = next);
    widget.onLoaded?.call(next);
  }

  void _replace(CourseWithPackages c) => _set([for (final x in _items!) x.course.id == c.course.id ? c : x]);

  CourseWithPackages? _find(int courseId) => _items?.where((c) => c.course.id == courseId).firstOrNull;

  /// One quick change; [undo] = false for the undo itself. A failure leaves the old value on screen and says why.
  Future<void> _quick(CourseWithPackages c, TeacherPackage p, {double? price, int? seats, bool? open, bool undo = false}) async {
    if (_busy.contains(p.id)) return;
    setState(() => _busy.add(p.id));
    final before = (price: p.price, seats: p.seats, open: p.isOpenNow);
    try {
      final saved = await _api.quickPackage(p.id, price: price, maxStudents: seats, open: open);
      if (!mounted) return;
      final cur = _find(c.course.id);
      if (cur != null) _replace(cur.withPackage(saved));
      if (!undo) {
        showAppNotice(
          price != null
              ? _t('انحفظ السعر', 'Price saved')
              : seats != null
                  ? _t('انحفظ عدد المقاعد', 'Seats saved')
                  : (open ?? true)
                      ? _t('انفتح الحجز في الباقة', 'The package is open')
                      : _t('انقفل الحجز في الباقة', 'The package is closed'),
          actionLabel: _t('تراجع', 'Undo'),
          onAction: () {
            final fresh = _find(c.course.id);
            final now = fresh?.packages.where((x) => x.id == p.id).firstOrNull;
            if (fresh == null || now == null) return;
            unawaited(_quick(fresh, now,
                price: price != null ? before.price : null,
                seats: seats != null ? before.seats : null,
                open: open != null ? before.open : null,
                undo: true));
          },
        );
      }
    } catch (e) {
      if (!mounted) return;
      if (open == true && isPackageClash(e)) {
        final saved = await resolvePackageClash(context, api: _api, packageId: p.id, error: e);
        final cur = saved == null || !mounted ? null : _find(c.course.id);
        if (cur != null) _replace(cur.withPackage(saved!));
      } else {
        showAppNotice(teachersErrorText(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy.remove(p.id));
    }
  }

  Future<void> _toggleCourse(CourseWithPackages c, bool open) async {
    if (_busyCourse.contains(c.course.id)) return;
    if (!open && !await appConfirm(context, message: _t('إغلاق الحجز في هذي الدورة؟ ما يقدر أي طالب جديد يحجز في أي باقة منها لين تفتحها.', 'Close booking for this course? No new student can book any of its packages until you open it again.'), confirmLabel: _t('أغلق الحجز', 'Close booking'))) {
      return;
    }
    if (!mounted) return;
    setState(() => _busyCourse.add(c.course.id));
    try {
      final r = await _api.setCourseBooking(c.course.id, open: open);
      if (!mounted) return;
      final cur = _find(c.course.id);
      if (cur != null) _replace(cur.copyWith(course: cur.course.withBooking(r.bookingClosed, state: r.state)));
      showAppNotice(
        r.bookingClosed ? _t('انقفل الحجز في الدورة', 'Booking is closed for the course') : _t('انفتح الحجز في الدورة', 'Booking is open for the course'),
        actionLabel: _t('تراجع', 'Undo'),
        onAction: () {
          final fresh = _find(c.course.id);
          if (fresh != null) unawaited(_toggleCourse(fresh, r.bookingClosed));
        },
      );
    } catch (e) {
      if (mounted) showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busyCourse.remove(c.course.id));
    }
  }

  Future<void> _addPackage([CourseWithPackages? c]) async {
    final saved = await openPackageForm(context, api: _api, course: c, recurrenceSlot: widget.recurrenceSlot);
    if (saved == null || !mounted) return;
    // a package made from the general button may belong to any course: one reload settles every count
    if (c == null) return reload();
    final cur = _find(c.course.id);
    if (cur != null) _replace(cur.withPackage(saved));
    setState(() => _open.add(c.course.id));
  }

  Future<void> _editPackage(CourseWithPackages c, TeacherPackage p) async {
    final saved = await openPackageForm(context, api: _api, package: p, recurrenceSlot: widget.recurrenceSlot);
    if (saved == null || !mounted) return;
    final cur = _find(c.course.id);
    if (cur != null) _replace(cur.withPackage(saved));
  }

  Future<void> _delete(CourseWithPackages c, TeacherPackage p) async {
    if (!await appConfirm(context, message: _t('تحذف الباقة «${p.title}» نهائيًا؟', 'Delete the package «${p.title}» for good?'), danger: true, confirmLabel: _t('احذف', 'Delete')) || !mounted) return;
    setState(() => _busy.add(p.id));
    try {
      await _api.deletePackage(p.id);
      if (!mounted) return;
      final cur = _find(c.course.id);
      if (cur != null) _replace(cur.withoutPackage(p.id));
      showAppNotice(_t('انحذفت الباقة', 'Package deleted'));
    } catch (e) {
      if (mounted) showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(p.id));
    }
  }

  Future<void> _newCourse() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => deferredCourseForm()));
    if (mounted) unawaited(reload());
  }

  Future<void> _editCourse(CourseWithPackages c) async {
    try {
      final r = await ApiClient().get('/api/v1/courses/${c.course.id}');
      if (!mounted || r is! Map<String, dynamic>) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => deferredCourseForm(course: TeacherCourse.fromJson(r))));
      if (mounted) unawaited(reload());
    } catch (e) {
      if (mounted) showAppNotice(teachersErrorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final Widget body;
    if (items == null) {
      body = _loading ? const AppListSkeleton(items: 3) : AppErrorState(message: _error, onRetry: reload);
    } else if (items.isEmpty) {
      body = AppEmpty(
        key: const ValueKey('mycourses.empty'),
        icon: Icons.menu_book_outlined,
        title: _t('ما فيه دورات للحين', 'No courses yet'),
        message: _t('أنشئ دورتك الأولى، وبعدين أضف لها باقات يحجزها الطلاب.', 'Create your first course, then add packages students can book.'),
        actionLabel: _t('أنشئ دورتك الأولى', 'Create your first course'),
        actionIcon: Icons.add_rounded,
        hot: true,
        onAction: _newCourse,
      );
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final c in items) ...[
          CourseWithPackagesCard(
            key: ValueKey('mycourses.course.${c.course.id}'),
            data: c,
            expanded: _open.contains(c.course.id),
            busyCourse: _busyCourse.contains(c.course.id),
            busyPackages: _busy,
            newRequests: _requests[c.course.id] ?? 0,
            onRequests: () => openTeacherCourseSessions(context, c.course.id),
            onToggle: () => setState(() => _open.contains(c.course.id) ? _open.remove(c.course.id) : _open.add(c.course.id)),
            onBooking: (v) => _toggleCourse(c, v),
            onEditCourse: () => _editCourse(c),
            onAdd: () => _addPackage(c),
            onEdit: (p) => _editPackage(c, p),
            onDelete: (p) => _delete(c, p),
            onPrice: (p, v) => _quick(c, p, price: v),
            onSeats: (p, v) => _quick(c, p, seats: v),
            onOpen: (p, v) => _quick(c, p, open: v),
          ),
          AppSpace.gapSm,
        ],
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(_t('دوراتي', 'My courses'), style: AppType.section(context)),
      AppSpace.gapSm,
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        AppButton.primary(key: const ValueKey('mycourses.new_course'), label: _t('إنشاء دورة', 'Create a course'), icon: Icons.add_rounded, onPressed: _newCourse),
        if (items != null && items.isNotEmpty)
          AppButton.secondary(key: const ValueKey('mycourses.new_package'), label: _t('إنشاء باقة', 'Create a package'), icon: Icons.add_box_outlined, onPressed: () => _addPackage()),
      ]),
      AppSpace.gapMd,
      body,
    ]);
  }
}

/// One course and its packages (plain values + callbacks).
class CourseWithPackagesCard extends StatelessWidget {
  const CourseWithPackagesCard({
    super.key,
    required this.data,
    required this.expanded,
    this.busyCourse = false,
    this.busyPackages = const {},
    this.onToggle,
    this.onBooking,
    this.onEditCourse,
    this.onAdd,
    this.onEdit,
    this.onDelete,
    this.onPrice,
    this.onSeats,
    this.onOpen,
    this.newRequests = 0,
    this.onRequests,
  });

  /// Package booking requests waiting for me in this course (D-2960): «N طلب جديد», opening the course page.
  final int newRequests;
  final VoidCallback? onRequests;

  final CourseWithPackages data;
  final bool expanded, busyCourse;
  final Set<int> busyPackages;
  final VoidCallback? onToggle, onEditCourse, onAdd;
  final ValueChanged<bool>? onBooking;
  final ValueChanged<TeacherPackage>? onEdit, onDelete;
  final void Function(TeacherPackage, double)? onPrice;
  final void Function(TeacherPackage, int)? onSeats;
  final void Function(TeacherPackage, bool)? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final course = data.course;
    final sub = [
      if (course.subject.isNotEmpty) course.subject,
      if (course.grade.isNotEmpty) course.grade,
    ].join(' · ');
    final empty = data.packages.isEmpty;
    final draft = !course.isPublished && course.state == 'draft';
    return AnimatedContainer(
      duration: AppMotion.of(context).fast,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: expanded ? AppAreaScope.of(context).a.withValues(alpha: .45) : c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          key: ValueKey('mycourses.head.${course.id}'),
          onTap: onToggle,
          borderRadius: AppRadius.controlAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  UserText(block: false, course.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
                  if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  AppSpace.gapXs,
                  Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (!draft && course.isClosed) AppStatusBadge(key: ValueKey('mycourses.closed.${course.id}'), label: _t('الحجز مغلق', 'Booking closed'), tone: AppTone.neutral),
                    if (draft) AppStatusBadge(key: ValueKey('mycourses.draft.${course.id}'), label: _t('مسودة', 'Draft'), tone: AppTone.warning),
                    for (final m in course.modes) AppStatusBadge(label: packageModeLabel(m), tone: AppTone.info),
                    Text(packagesCountText(data.packagesTotal, data.packagesOpen), style: AppType.meta(context)),
                    if (newRequests > 0)
                      AppChoiceChip(
                        key: ValueKey('mycourses.requests.${course.id}'),
                        label: pkdNewRequestsText(newRequests),
                        icon: Icons.mark_email_unread_outlined,
                        selected: true,
                        onTap: onRequests,
                      ),
                  ]),
                ]),
              ),
              AppSpace.gapSm,
              Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.textMedium),
            ]),
          ),
        ),
        // folded, every course is the same one row; its booking switch, edit and packages open under it
        if (expanded) ...[
          AppSpace.gapSm,
          if (draft)
            Row(children: [
            Expanded(child: Text(_t('الدورة مسودة: ما تظهر للطلاب للحين.', 'The course is a draft: students do not see it yet.'), style: AppType.label(context))),
            AppSpace.gapSm,
            AppButton.hot(key: ValueKey('mycourses.continue.${course.id}'), label: _t('أكمل المسودة', 'Continue the draft'), icon: Icons.edit_note_rounded, size: AppButtonSize.sm, onPressed: onEditCourse == null ? null : () async => onEditCourse!()),
          ])
        else
          Row(children: [
            Expanded(
              child: Text(
                course.isClosed ? _t('الحجز مغلق في الدورة', 'Booking is closed') : _t('الحجز مفتوح في الدورة', 'Booking is open'),
                style: AppType.label(context),
              ),
            ),
            AppSwitch(
              key: ValueKey('mycourses.booking.${course.id}'),
              semanticLabel: _t('الحجز في الدورة', 'Course booking'),
              value: !course.isClosed,
              onChanged: busyCourse || onBooking == null ? null : onBooking,
            ),
            AppSpace.gapXs,
            AppIconButton(icon: Icons.edit_outlined, tooltip: _t('تعديل الدورة', 'Edit the course'), onPressed: onEditCourse),
          ]),
          AppSpace.gapSm,
          if (empty)
            _NoPackages(sellsByPackage: course.sellsByPackage, onAdd: onAdd)
          else ...[
            if (course.isClosed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Text(_t('الدورة مغلقة: افتح الحجز فيها عشان تشتغل مفاتيح الباقات.', 'The course is closed: open its booking to use the package switches.'), style: AppType.meta(context).copyWith(color: c.warning)),
              ),
            for (final p in data.packages) ...[
              CoursePackageRow(
                key: ValueKey('mycourses.package.${p.id}'),
                package: p,
                courseClosed: course.isClosed,
                busy: busyPackages.contains(p.id),
                onEdit: onEdit == null ? null : () => onEdit!(p),
                onDelete: onDelete == null || !p.deletable ? null : () => onDelete!(p),
                onPrice: onPrice == null ? null : (v) => onPrice!(p, v),
                onSeats: onSeats == null ? null : (v) => onSeats!(p, v),
                onOpen: onOpen == null ? null : (v) => onOpen!(p, v),
              ),
              AppSpace.gapSm,
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.ghost(key: ValueKey('mycourses.add.${course.id}'), label: _t('إضافة باقة', 'Add a package'), icon: Icons.add_rounded, onPressed: onAdd),
            ),
          ],
        ],
      ]),
    );
  }
}

class _NoPackages extends StatelessWidget {
  const _NoPackages({required this.sellsByPackage, this.onAdd});

  final bool sellsByPackage;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => AppEmpty(
        key: const ValueKey('mycourses.no_packages'),
        icon: Icons.inventory_2_outlined,
        title: sellsByPackage ? _t('ما فيه باقات في هذي الدورة', 'No packages in this course') : _t('ما فيه باقات لهذي الدورة', 'This course has no packages'),
        message: sellsByPackage
            ? _t('هذي الدورة ما تظهر للطلاب لين تضيف باقة.', 'Students will not see this course until you add a package.')
            : _t('الطلاب يشتركون في هذي الدورة مباشرة. أضف باقة عشان تعرضها كذلك.', 'Students join this course directly. Add a package to offer it that way too.'),
        actionLabel: sellsByPackage ? _t('إضافة باقة', 'Add a package') : _t('أضف باقة لهذي الدورة', 'Add a package to this course'),
        actionIcon: Icons.add_rounded,
        onAction: onAdd,
      );
}

/// A package's row: name + state, price (tap to edit), seats − / +, the open switch, edit and delete.
class CoursePackageRow extends StatefulWidget {
  const CoursePackageRow({
    super.key,
    required this.package,
    this.courseClosed = false,
    this.busy = false,
    this.onEdit,
    this.onDelete,
    this.onPrice,
    this.onSeats,
    this.onOpen,
  });

  final TeacherPackage package;
  final bool courseClosed, busy;
  final VoidCallback? onEdit, onDelete;
  final ValueChanged<double>? onPrice;
  final ValueChanged<int>? onSeats;
  final ValueChanged<bool>? onOpen;

  @override
  State<CoursePackageRow> createState() => _CoursePackageRowState();
}

class _CoursePackageRowState extends State<CoursePackageRow> {
  bool _editing = false;
  String? _priceError;
  late final TextEditingController _price = TextEditingController();

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  void _startEdit() {
    final p = widget.package.price;
    _price.text = p.truncateToDouble() == p ? '${p.toInt()}' : '$p';
    setState(() {
      _editing = true;
      _priceError = null;
    });
  }

  void _confirm() {
    final v = double.tryParse(AppNumberFormatter.latin(_price.text.trim().replaceAll(',', '.')));
    if (v == null || v < 0 || v > 1000000) {
      setState(() => _priceError = _t('اكتب سعر صحيح', 'Enter a valid price'));
      return;
    }
    setState(() => _editing = false);
    if (v != widget.package.price) widget.onPrice?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = widget.package;
    final (stateLabel, tone) = PackageMiniRow.stateOf(p);
    final seats = p.seats;
    final off = widget.courseClosed || widget.busy;
    final reason = p.state == 'rejected' && (p.reviewReason ?? '').isNotEmpty ? p.reviewReason! : null;
    final modeText = [
      if (p.mode != null) packageModeLabel(p.mode!),
      if (p.mode == 'in_person' && p.place != null) packagePlaceLabel(p.place!),
    ].join(' · ');
    // a one-to-one package whose times take fewer students than its limit: the seats follow the times, no stepper
    final byTimes = seats != null && seats < p.maxStudents;
    final count = seats == null
        ? null
        : Text(
            '${appNumber(p.seatsTaken)} / ${appNumber(seats)}',
            textAlign: TextAlign.center,
            semanticsLabel: _t('محجوز ${p.seatsTaken} من $seats', '${p.seatsTaken} of $seats booked'),
            style: AppType.label(context).copyWith(fontWeight: FontWeight.w700),
          );
    final stepper = seats == null || byTimes
        ? count
        : Row(mainAxisSize: MainAxisSize.min, children: [
            AppIconButton(
              key: ValueKey('mycourses.seats_minus.${p.id}'),
              icon: Icons.remove_rounded,
              tooltip: _t('إنقاص المقاعد', 'Fewer seats'),
              onPressed: off || seats <= (p.seatsTaken < 1 ? 1 : p.seatsTaken) ? null : () => widget.onSeats?.call(PackageSeatRule.step(seats, -1, booked: p.seatsTaken)),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: AppTouch.min),
              child: count,
            ),
            AppIconButton(
              key: ValueKey('mycourses.seats_plus.${p.id}'),
              icon: Icons.add_rounded,
              tooltip: _t('زيادة المقاعد', 'More seats'),
              onPressed: off || seats >= 500 ? null : () => widget.onSeats?.call(PackageSeatRule.step(seats, 1, booked: p.seatsTaken)),
            ),
          ]);
    return Opacity(
      opacity: widget.courseClosed ? 0.6 : 1,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.line, width: AppBorder.strong),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                UserText(block: false, p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                if (modeText.isNotEmpty) Text(modeText, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
            AppSpace.gapXs,
            AppStatusBadge(label: stateLabel, tone: tone),
          ]),
          if (reason != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(reason, style: AppType.meta(context).copyWith(color: c.danger)),
            ),
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (_editing)
              SizedBox(
                width: double.infinity,
                child: Row(children: [
                  Expanded(
                    child: AppField(
                      key: ValueKey('mycourses.price_field.${p.id}'),
                      controller: _price,
                      label: _t('السعر', 'Price'),
                      keyboard: const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      errorText: _priceError,
                      onSubmitted: (_) => _confirm(),
                    ),
                  ),
                  AppIconButton(key: ValueKey('mycourses.price_ok.${p.id}'), icon: Icons.check_rounded, tooltip: _t('حفظ', 'Save'), onPressed: _confirm),
                  AppIconButton(icon: Icons.close_rounded, tooltip: _t('إلغاء', 'Cancel'), onPressed: () => setState(() => _editing = false)),
                ]),
              )
            else
              InkWell(
                key: ValueKey('mycourses.price.${p.id}'),
                onTap: off || widget.onPrice == null ? null : _startEdit,
                borderRadius: AppRadius.controlAll,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(packagePriceLabel(p.finalPrice, p.currency), style: AppType.figure(context)),
                    AppSpace.gapXs,
                    Icon(Icons.edit_outlined, size: AppIconSize.sm, color: c.textMedium),
                  ]),
                ),
              ),
            ?stepper,
            Row(mainAxisSize: MainAxisSize.min, children: [
              AppSwitch(
                key: ValueKey('mycourses.open.${p.id}'),
                semanticLabel: _t('الحجز في الباقة', 'Package booking'),
                value: p.isOpenNow && !widget.courseClosed,
                onChanged: off || widget.onOpen == null ? null : widget.onOpen,
              ),
              AppSpace.gapXs,
              Text(p.isOpenNow && !widget.courseClosed ? _t('مفتوحة', 'Open') : _t('مغلقة', 'Closed'), style: AppType.meta(context)),
            ]),
          ]),
          AppSpace.gapXs,
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (widget.onDelete != null)
              AppButton.danger(key: ValueKey('mycourses.delete.${p.id}'), label: _t('حذف', 'Delete'), icon: Icons.delete_outline_rounded, size: AppButtonSize.sm, onPressed: widget.busy ? null : widget.onDelete == null ? null : () async => widget.onDelete!()),
            AppSpace.gapXs,
            AppButton.tonal(key: ValueKey('mycourses.edit.${p.id}'), label: _t('تعديل', 'Edit'), icon: Icons.edit_outlined, size: AppButtonSize.sm, onPressed: widget.busy ? null : widget.onEdit == null ? null : () async => widget.onEdit!()),
          ]),
        ]),
      ),
    );
  }
}
