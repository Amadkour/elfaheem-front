// features/certificates/certificate_requests_screen.dart
//
// Teacher inbox: approve → the student gets the certificate automatically
// (email + in-app notification); reject → the student is notified.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/certificates/certificate_requests_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredCertificateDesigns;
import 'package:flutter_education_app/features/analytics/analytics_summary.dart' show anStudentsWord;
import 'package:flutter_education_app/features/analytics/analytics_ui.dart' show anFmt;
import 'package:flutter_education_app/features/certificates/issue/cert_issue_history.dart' show CertIssueHistoryPage;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_k.dart' show SupFact, showSupReason, supFactGrid;

class CertificateRequestsScreen extends StatelessWidget {
  const CertificateRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => CertificateRequestsProvider()..load(),
        child: const _View(),
      );
}

/// A request names a student of my course and that course: both open their connected detail in the shared panel
/// (D-290), the approve / reject buttons stay on the card.
class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  final _panel = EntityPanelController(rowKind: EntityKind.student);

  @override
  void dispose() {
    _panel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CertificateRequestsProvider>();
    _panel.siblings = [
      for (final i in p.items) EntityRef(EntityKind.student, i.studentId, label: i.studentName, imageUrl: i.studentImageUrl),
    ];

    return Scaffold(
      appBar: AppHeader(title: 'certificate_requests'.tr),
      body: SafeArea(
        child: MasterDetailScaffold(
          controller: _panel,
          rootLabel: 'certificate_requests'.tr,
          list: T2Scope(
            child: CertificateRequestsBody(
              loading: p.loading,
              error: p.hasError ? (p.errorMessage ?? 'pl_requests_load_failed'.tr) : null,
              count: p.items.length,
              onRefresh: p.load,
              onDesigns: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => deferredCertificateDesigns())),
              onHistory: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CertIssueHistoryPage())),
              // the list's one orchestrated entrance: the first cards rise in once
              itemBuilder: (_, i) => AppReveal(index: i, group: 'cert.requests', child: _RequestCard(item: p.items[i])),
            ),
          ),
        ),
      ),
    );
  }
}

/// The page body from plain values (loading · error · empty · list), so the layout harness can pump it: the
/// certificates hero ("3 students are waiting for their certificate", the count, the designs and the history), then
/// the requests riding up over it and one line on what approving does.
class CertificateRequestsBody extends StatelessWidget {
  const CertificateRequestsBody({
    super.key,
    required this.loading,
    required this.error,
    required this.count,
    required this.onRefresh,
    required this.itemBuilder,
    this.onDesigns,
    this.onHistory,
  });

  final bool loading;
  final String? error;
  final int count;
  final Future<void> Function() onRefresh;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback? onDesigns, onHistory;

  @override
  Widget build(BuildContext context) {
    final List<Widget> body;
    if (loading && count == 0) {
      body = [const AppListSkeleton()];
    } else if (error != null && count == 0) {
      // A failed first load used to show "no requests" — say it failed and offer a retry instead.
      body = [AppCard(child: ErrorRetry(message: error!, onRetry: () => onRefresh()))];
    } else if (count == 0) {
      body = [AppCard(child: AppEmpty(icon: Icons.mark_email_read_outlined, title: 'no_certificate_requests'.tr))];
    } else {
      body = [
        for (var i = 0; i < count; i++) Builder(builder: (context) => itemBuilder(context, i)),
        const _ApproveNote(),
      ];
    }
    final hero = AppHero(
      kicker: 't2_cert_kicker'.tr,
      title: count > 0 ? anFmt('t2_cert_waiting', {'students': anStudentsWord(count)}) : 'certificate_requests'.tr,
      subtitle: 't2_cert_sub'.tr,
      stats: count > 0 ? [AppHeroStat(value: '$count', label: 't2_cert_stat_waiting'.tr)] : const [],
      actions: [
        if (onDesigns != null)
          ParentComponent(
            featureKey: 'profile.certificate_designs',
            child: AppButton.secondary(label: 't2_cert_designs'.tr, icon: Icons.image_outlined, onPressed: onDesigns),
          ),
        if (onHistory != null)
          AppButton.secondary(label: 't2_cert_history'.tr, icon: Icons.history_rounded, onPressed: onHistory),
      ],
    );
    return AppRefresh(
      onRefresh: onRefresh,
      child: T2HeroScroll(width: AppWidth.reading, hero: hero, children: body),
    );
  }
}

/// "When you approve, the certificate reaches the student by email and in the app, and joins the log."
class _ApproveNote extends StatelessWidget {
  const _ApproveNote();

  @override
  Widget build(BuildContext context) {
    final t = context.colors.kit.primaryTone;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: t.ink),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text('t2_cert_note'.tr, style: AppType.label(context).copyWith(color: t.ink))),
      ]),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final CertificateRequestItem item;

  const _RequestCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final p = context.read<CertificateRequestsProvider>();
    final busy = context.watch<CertificateRequestsProvider>().busyIds.contains(item.requestId);

    // the notice's tone follows the result (it always showed as an error before)
    void toast(String m, {bool error = false}) => showAppNotice(m, error: error);

    Future<void> reject() async {
      final reason = await showSupReason(
        context,
        title: 'reject_certificate_request'.tr,
        line: 'a2k_cert_reject_line'.tr,
        confirmLabel: 'reject'.tr,
        hint: 'rejection_reason_optional'.tr,
        optional: true,
      );
      if (reason == null) return;
      final ok = await p.reject(item.requestId, reason: reason);
      toast(ok ? 'certificate_request_rejected'.tr : 'certificate_action_failed'.tr, error: !ok);
    }

    Future<void> approve() async {
      final ok = await p.approve(item.requestId);
      toast(ok ? 'certificate_request_approved'.tr : 'certificate_action_failed'.tr, error: !ok);
    }

    return CertificateRequestCard(
      studentName: item.studentName,
      studentImageUrl: item.studentImageUrl,
      courseName: item.courseName(ar),
      certificateTitle: item.certificateTitle,
      progress: item.progress,
      createdAt: item.createdAt,
      note: item.note,
      busy: busy,
      onApprove: approve,
      onReject: reject,
      chips: [
        EntityChip(
            key: ValueKey('md.cert_request.student.${item.requestId}'),
            EntityRef(EntityKind.student, item.studentId, label: item.studentName, imageUrl: item.studentImageUrl)),
        EntityChip(EntityRef(EntityKind.course, item.courseId, label: item.courseName(ar))),
      ],
    );
  }
}

/// One certificate request from plain values (the reference's AdmApprovals `screen=certs` card): the student and the
/// course, how long it has waited, the completion and the date, the student's note, Issue / Reject, and a small
/// preview of the certificate beside it on a wide card.
class CertificateRequestCard extends StatelessWidget {
  const CertificateRequestCard({
    super.key,
    required this.studentName,
    required this.courseName,
    required this.certificateTitle,
    required this.progress,
    required this.onApprove,
    required this.onReject,
    this.studentImageUrl,
    this.createdAt,
    this.note,
    this.busy = false,
    this.chips = const [],
  });

  final String studentName, courseName, certificateTitle;
  final String? studentImageUrl, note;
  final double progress;
  final DateTime? createdAt;
  final bool busy;
  final VoidCallback onApprove, onReject;

  /// The student and course chips (they open the shared detail panel).
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final days = createdAt == null ? 0 : DateTime.now().difference(createdAt!).inDays;
    final badge = AppStatusBadge(
      label: days >= 1
          ? countText(days,
              ar1: 'مستني من يوم', ar2: 'مستني من يومين', arFew: 'مستني من {n} أيام', arMany: 'مستني من {n} يوم',
              en1: 'Waiting for a day', en: 'Waiting for {n} days')
          : 'a2k_cert_waiting'.tr,
      tone: days >= 3 ? AppTone.danger : AppTone.warning,
      dense: true,
    );
    final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < AppWidth.strip;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppAvatar(name: studentName, url: studentImageUrl, size: AppDashSize.ringSm),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(studentName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              Text(courseName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (narrow) ...[AppSpace.gapXs, badge],
            ]),
          ),
          if (!narrow) ...[AppSpace.gapXs, badge],
        ]);
      }),
      AppSpace.gapMd,
      supFactGrid([
        SupFact(label: 'a2k_cert_progress'.tr, value: '${progress.round()}%', ltr: true),
        SupFact(label: 'a2k_cert_asked'.tr, value: createdAt == null ? '' : AppTime.date(createdAt!)),
      ]),
      if ((note ?? '').isNotEmpty) ...[
        AppSpace.gapSm,
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(
            color: c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.kit.line, width: AppBorder.strong),
          ),
          child: Text('“$note”', style: AppType.body(context).copyWith(color: c.textDark)),
        ),
      ],
      if (chips.isNotEmpty) ...[
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: chips),
      ],
      AppSpace.gapMd,
      // a phone stacks the two actions (approve first) so neither label is cut; a wider card puts them side by side
      LayoutBuilder(builder: (context, box) {
        final approve = AppButton.primary(
          key: const ValueKey('cert_request.approve'),
          busy: busy,
          icon: Icons.workspace_premium_rounded,
          label: 'approve_and_send'.tr,
          expand: box.maxWidth < AppWidth.strip,
          onPressed: busy ? null : onApprove,
        );
        final reject = AppButton.danger(
          key: const ValueKey('cert_request.reject'),
          dangerOutline: true,
          icon: Icons.close_rounded,
          label: 'reject'.tr,
          expand: box.maxWidth < AppWidth.strip,
          onPressed: busy ? null : onReject,
        );
        if (box.maxWidth < AppWidth.strip) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [approve, AppSpace.gapXs, reject]);
        }
        return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [approve, reject]);
      }),
    ]);
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < AppWidth.control * 1.6) return main;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: main),
          AppSpace.gapMd,
          SizedBox(
            width: AppWidth.chip * 1.6,
            child: CertificatePreview(student: studentName, course: courseName, title: certificateTitle),
          ),
        ]);
      }),
    );
  }
}

/// A small, framed preview of the certificate the student will get (names only, not the real design); the admins'
/// certificate queue shows it too.
class CertificatePreview extends StatelessWidget {
  const CertificatePreview({super.key, required this.student, required this.course, required this.title});

  final String student, course, title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = appKitTone(context, AppTone.warning);
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpace.xs),
        decoration: BoxDecoration(
          color: k.tint,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: k.color, width: AppBorder.strong),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.md),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(color: k.color.withValues(alpha: .5), width: AppBorder.hairline),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('a2k_cert_kicker'.tr, style: AppType.meta(context)),
            AppSpace.gapXs,
            Text(student, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppType.headline(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            Text('a2k_cert_completed'.tr, style: AppType.meta(context)),
            Text(course, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ),
    );
  }
}
