// lib/features/teachers/teacher_dashboard.dart — the teacher's packages dashboard (V5 T4; plan decisions 11 – 14).
//
//   GET /api/v1/me/teacher/dashboard   {packages: [{id, title, subject, status, cover_url, review_status,
//                                      review_reason, approved, has_pending_changes, price, final_price, currency,
//                                      start_date, max_students, seats_taken, students, waitlist_count,
//                                      earnings: {total, pending, paid_seats}}], students,
//                                      earnings: {total, pending, packages_total, by_package: [...]}}
//                                      403 `teacher_only`
//
//   TeacherDashboardPage  loads the dashboard (and my profile, for the verified specialties the editor offers); a
//                         package opens in the editor (its review banners, "Edit and resubmit"), Students opens its
//                         roster. [openId] (the owner's `package_review` notification) opens that package's editor
//                         once the page has loaded.
//   TeacherDashboardBody  plain values: the KPI row (students, earned, not paid out yet, packages), the earnings by
//                         package chart (only when every earning package uses one currency), the packages list;
//                         skeleton, empty, error + retry (test/ui/teachers_dashboard_test.dart)
//   TeacherDashboardCard  one package: cover, status + review chips, the review banner, seats, students, earnings
//
// Kill switch `packages` (the hub hides the way in). Money is the course formatter (packageMoneyText), so the
// amounts read like every price in the app.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart' show openPackageBookingsLink;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';

class TeacherDashboardPage extends StatefulWidget {
  const TeacherDashboardPage({super.key, this.api, this.openId});

  final TeachersApi? api;

  /// A package to open in the editor once loaded (the owner's review notification).
  final int? openId;

  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  TeacherDashboard? _data;
  TeacherProfile? _profile;
  String? _error;
  bool _loading = true;
  int? _opening;
  bool _openedTarget = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    // my profile only feeds the editor's subject list: its failure never fails the page
    final profile = _api.myProfile().then<TeacherProfile?>((p) => p, onError: (Object _) => null);
    try {
      final d = await _api.teacherDashboard();
      final p = await profile;
      if (!mounted) return;
      setState(() {
        _data = d;
        _profile = p ?? _profile;
        _loading = false;
      });
      final target = widget.openId;
      if (target != null && !_openedTarget) {
        _openedTarget = true;
        unawaited(_openId(target));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = teachersErrorText(e);
      });
    }
  }

  List<String> get _subjects => _profile == null ? const [] : teacherPackageSubjects(_profile!);

  Future<void> _openId(int id) async {
    if (_opening != null) return;
    setState(() => _opening = id);
    try {
      final p = await _api.package(id);
      if (!mounted) return;
      setState(() => _opening = null);
      final saved = await openPackageWizard(context, api: _api, package: p, subjects: _subjects);
      if (saved != null && mounted) unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      setState(() => _opening = null);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  Future<void> _new() async {
    final saved = await openPackageWizard(context, api: _api, subjects: _subjects);
    if (saved != null && mounted) unawaited(_load());
  }

  /// D-2943: a course package's students are the course desk's bookings page (the reason of a decline, the times,
  /// the filters); the roster sheet stays only for an older package that has no course.
  Future<void> _roster(TeacherPackage p) {
    if (p.isLinked) {
      return openPackageBookingsLink(Navigator.of(context), courseId: p.courseId, packageId: p.id, packageTitle: p.title);
    }
    return showAppSheet<void>(
      context,
      (_) => AppSheetContent(
        title: p.title,
        icon: Icons.groups_rounded,
        children: [
          PackageRosterList(
              load: () => _api.roster(p.id),
              onDecide: (r, accept, reason) => _api.decideRequest(p.id, r.enrollmentId, accept: accept, reason: reason)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return T2HeroPage(
      title: t('لوحة باقاتي', 'My packages dashboard'),
      onRefresh: _load,
      hero: TeaHero(
        kicker: t('لوحة باقاتي', 'My packages dashboard'),
        title: t('باقاتك وطلابك وأرباحك', 'Your packages, students and earnings'),
        subtitle: t('حالة مراجعة كل باقة ومقاعدها واللي ربحته منها في مكان واحد.',
            "Each package's review, seats and what it earned, in one place."),
      ),
      children: [
        TeacherDashboardBody(
          data: d,
          loading: _loading && d == null,
          error: d == null ? _error : null,
          busyId: _opening,
          onRetry: _load,
          onNew: packagesOff() ? null : _new,
          onOpen: (p) => _openId(p.id),
          onRoster: _roster,
        ),
      ],
    );
  }
}

/// The dashboard's content (plain values).
class TeacherDashboardBody extends StatelessWidget {
  const TeacherDashboardBody({
    super.key,
    this.data,
    this.loading = false,
    this.error,
    this.busyId,
    this.onRetry,
    this.onNew,
    this.onOpen,
    this.onRoster,
  });

  final TeacherDashboard? data;
  final bool loading;
  final String? error;

  /// The package being opened (its card shows a busy button).
  final int? busyId;
  final VoidCallback? onRetry, onNew;
  final ValueChanged<TeacherPackage>? onOpen, onRoster;

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) {
      if (loading) return const AppListSkeleton(key: ValueKey('teacher.dashboard.loading'), items: 4, padding: EdgeInsets.zero);
      return AppCard(
        key: const ValueKey('teacher.dashboard.error'),
        child: AppErrorState(message: error, onRetry: onRetry),
      );
    }
    if (d.packages.isEmpty) {
      return AppCard(
        key: const ValueKey('teacher.dashboard.empty'),
        child: AppEmpty(
          icon: Icons.inventory_2_outlined,
          title: t('ما فيه باقات للحين', 'No packages yet'),
          message: t('أنشئ باقتك الأولى وأرسلها للمراجعة، وتطلع لك هنا مع طلابها وأرباحها.',
              'Create your first package and send it for review: it shows here with its students and earnings.'),
          actionLabel: onNew == null ? null : t('باقة جديدة', 'New package'),
          onAction: onNew,
        ),
      );
    }
    final rows = d.earningsByCurrency;
    final multi = rows.length > 1;
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final row in rows) ...[
        AppKpiGrid(key: ValueKey(multi ? 'teacher.dashboard.kpis.${row.currency}' : 'teacher.dashboard.kpis'), children: [
          AppKpiCard(
            label: multi ? '${t('الأرباح', 'Earned')} · ${row.currency}' : t('الأرباح', 'Earned'),
            value: packageMoneyText(row.total, row.currency),
            icon: Icons.payments_outlined,
            highlight: true,
            footnote: row.packagesTotal > 0 && row.packagesTotal != row.total
                ? '${t('من الباقات', 'From packages')}: ${packageMoneyText(row.packagesTotal, row.currency)}'
                : null,
          ),
          AppKpiCard(
            label: multi ? '${t('ما انصرفت للحين', 'Not paid out yet')} · ${row.currency}' : t('ما انصرفت للحين', 'Not paid out yet'),
            value: packageMoneyText(row.pending, row.currency),
            icon: Icons.hourglass_bottom_rounded,
          ),
          if (!multi) ...[
            AppKpiCard(label: t('الطلاب', 'Students'), value: appDigits('${d.students}'), icon: Icons.groups_rounded),
            AppKpiCard(label: t('الباقات', 'Packages'), value: appDigits('${d.packages.length}'), icon: Icons.inventory_2_outlined),
          ],
        ]),
        if (multi) const SizedBox(height: AppSpace.sm),
      ],
      if (multi)
        AppKpiGrid(key: const ValueKey('teacher.dashboard.kpis'), children: [
          AppKpiCard(label: t('الطلاب', 'Students'), value: appDigits('${d.students}'), icon: Icons.groups_rounded),
          AppKpiCard(label: t('الباقات', 'Packages'), value: appDigits('${d.packages.length}'), icon: Icons.inventory_2_outlined),
        ]),
      if (d.chartable) ...[
        const SizedBox(height: AppSpace.md),
        AppCard(
          key: const ValueKey('teacher.dashboard.chart'),
          title: '${t('الأرباح حسب الباقة', 'Earnings by package')} (${d.byPackage.first.currency})',
          child: AppBarChart(
            title: t('الأرباح حسب الباقة', 'Earnings by package'),
            labels: [for (final r in d.byPackage) r.title],
            series: [
              AppChartSeries(t('الأرباح', 'Earned'), [for (final r in d.byPackage) r.total]),
              AppChartSeries(t('ما انصرفت للحين', 'Not paid out yet'), [for (final r in d.byPackage) r.pending]),
            ],
          ),
        ),
      ],
      const SizedBox(height: AppSpace.md),
      Row(children: [
        Expanded(
          child: Text(packagesText(d.packages.length),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
        ),
        if (onNew != null)
          AppButton.primary(
            key: const ValueKey('teacher.dashboard.new'),
            label: t('باقة جديدة', 'New package'),
            icon: Icons.add_rounded,
            size: AppButtonSize.sm,
            onPressed: onNew,
          ),
      ]),
      const SizedBox(height: AppSpace.sm),
      for (final p in d.packages) ...[
        TeacherDashboardCard(
          item: p,
          busy: busyId == p.package.id,
          reviewOn: !packagesReviewOff(),
          onOpen: onOpen == null ? null : () => onOpen!(p.package),
          onRoster: onRoster == null ? null : () => onRoster!(p.package),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
    ]);
  }
}

/// One package on the dashboard (plain values).
class TeacherDashboardCard extends StatelessWidget {
  const TeacherDashboardCard({super.key, required this.item, this.busy = false, this.reviewOn = true, this.onOpen, this.onRoster});

  final TeacherDashboardPackage item;
  final bool busy, reviewOn;
  final VoidCallback? onOpen, onRoster;

  /// The cover's width beside the text on a wide card (three touch targets: a calm 16:9 thumbnail).
  static const double _thumb = AppTouch.min * 3;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = item.package;
    final e = item.earnings;
    final title = UserText(
      block: false,
      p.title.isEmpty ? t('بدون عنوان', 'Untitled') : p.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppType.section(context).copyWith(color: c.textDark),
    );
    final meta = [
      ...packageSubjectParts(p, level: false),
      if (p.startDate case final s?) packageStartsText(s),
    ].join(' · ');
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      title,
      const SizedBox(height: AppSpace.xxs),
      Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
        AppStatusBadge(label: packageStatusLabel(p.status), tone: packageStatusTone(p.status), dense: true),
        if (reviewOn) PackageReviewChip(package: p),
      ]),
    ]);
    return Semantics(
      container: true,
      label: '${p.title} · ${packageStatusLabel(p.status)}',
      child: AppCard(
        key: ValueKey('teacher.dashboard.package.${p.id}'),
        onTap: busy ? null : onOpen,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (context, box) {
            final cover = PackageCoverImage(url: p.coverUrl, subject: p.subject);
            if (box.maxWidth < Breakpoints.mobile / 2 + _thumb) {
              // a phone: a cover only when there is one (an empty 16:9 block would push the facts down)
              if ((p.coverUrl ?? '').isEmpty) return head;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                cover,
                const SizedBox(height: AppSpace.sm),
                head,
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: _thumb, child: cover),
              const SizedBox(width: AppSpace.md),
              Expanded(child: head),
            ]);
          }),
          if (reviewOn && packageReviewState(p) != PackageReviewState.draft) ...[
            const SizedBox(height: AppSpace.sm),
            PackageReviewPanel(package: p, showLive: false, onEditResubmit: busy ? null : onOpen),
          ],
          const SizedBox(height: AppSpace.sm),
          AppInfoRow(
            Icons.event_seat_outlined,
            [
              seatsTakenText(p.seatsTaken, p.maxStudents),
              studentsText(item.students),
              if (p.waitlistCount > 0) waitingText(p.waitlistCount),
              p.isFree ? t('مجانية', 'Free') : packagePriceLabel(p.finalPrice, p.currency),
            ].join(' · '),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            [
              '${t('الأرباح', 'Earned')}: ${packageMoneyText(e.total, p.currency)}',
              if (e.pending > 0) '${t('ما انصرفت', 'Not paid out')}: ${packageMoneyText(e.pending, p.currency)}',
              paidSeatsText(e.paidSeats),
            ].join(' · '),
            key: ValueKey('teacher.dashboard.earnings.${p.id}'),
            style: AppType.meta(context).copyWith(color: c.textDark),
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (packageReviewState(p) != PackageReviewState.rejected)
              AppButton.tonal(
                key: ValueKey('teacher.dashboard.open.${p.id}'),
                label: p.status == 'closed' ? t('عرض', 'View') : t('تعديل', 'Edit'),
                icon: Icons.edit_rounded,
                size: AppButtonSize.sm,
                busy: busy,
                onPressed: busy ? null : onOpen,
              ),
            AppButton.ghost(
              key: ValueKey('teacher.dashboard.roster.${p.id}'),
              label: t('الطلاب', 'Students'),
              icon: Icons.groups_rounded,
              size: AppButtonSize.sm,
              onPressed: onRoster,
            ),
          ]),
        ]),
      ),
    );
  }
}
