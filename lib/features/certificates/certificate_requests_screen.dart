// features/certificates/certificate_requests_screen.dart
//
// Teacher inbox: approve → the student gets the certificate automatically
// (email + in-app notification); reject → the student is notified.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/features/certificates/certificate_requests_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/analytics/analytics_summary.dart' show anStudentsWord;
import 'package:flutter_education_app/features/analytics/analytics_ui.dart' show anFmt;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/certificates/cert_hub.dart';
import 'package:flutter_education_app/features/certificates/cert_request_parts.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/features/certificates/cert_auto_card.dart';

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
      appBar: AppHeader(onRefresh: p.load, title: 'certificate_requests'.tr),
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
              loadHub: true,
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
/// certificates hub hero ("3 students are waiting for their certificate", the four figures, the page pills), then the
/// requests riding up over it beside the "Verify a certificate" card, and one line on what approving does.
class CertificateRequestsBody extends StatelessWidget {
  const CertificateRequestsBody({
    super.key,
    required this.loading,
    required this.error,
    required this.count,
    required this.onRefresh,
    required this.itemBuilder,
    this.loadHub = false,
  });

  final bool loading;
  final String? error;
  final int count;
  final Future<void> Function() onRefresh;
  final IndexedWidgetBuilder itemBuilder;

  /// The hub's figures are loaded by the hero itself (the page); a layout test leaves it off.
  final bool loadHub;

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
    final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < body.length; i++) ...[if (i > 0) AppSpace.gapMd, body[i]],
    ]);
    final hero = CertHubHero(
      tab: CertHubTab.students,
      title: count > 0 ? appDigits(anFmt('t2_cert_waiting', {'students': anStudentsWord(count)})) : 'certificate_requests'.tr,
      subtitle: 't2_cert_sub'.tr,
      counts: loadHub ? null : CertHubCounts(waiting: count),
    );
    return AppRefresh(
      onRefresh: onRefresh,
      child: T2HeroScroll(
        width: AppWidth.wide,
        hero: hero,
        children: [
          LayoutBuilder(builder: (context, box) {
            // the side card sits beside the list on a wide page and under it on a phone
            final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              const CertVerifyCard(),
              if (loadHub) const CertAutoCard(),
            ]);
            if (box.maxWidth < AppWidth.reading.max) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [list, AppSpace.gapMd, side]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: list),
              AppSpace.gapMd,
              SizedBox(width: AppWidth.control, child: side),
            ]);
          }),
        ],
      ),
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
    final ar = AppConfig.lang == 'ar';
    final p = context.read<CertificateRequestsProvider>();
    final busy = context.watch<CertificateRequestsProvider>().busyIds.contains(item.requestId);

    // the notice's tone follows the result (it always showed as an error before)
    void toast(String m, {bool error = false}) => showAppNotice(m, error: error);

    Future<void> reject(String reason) async {
      final ok = await p.reject(item.requestId, reason: reason.isEmpty ? null : reason);
      toast(ok ? 'certificate_request_rejected'.tr : 'certificate_action_failed'.tr, error: !ok);
    }

    Future<void> approve() async {
      final ok = await p.approve(item.requestId);
      toast(ok ? 'certificate_request_approved'.tr : 'certificate_action_failed'.tr, error: !ok);
    }

    return CertificateRequestCard(
      studentName: item.studentName,
      courseName: item.courseName(ar),
      progress: item.progress,
      createdAt: item.createdAt,
      note: item.note,
      busy: busy,
      onApprove: approve,
      onReject: reject,
      studentRef: EntityRef(EntityKind.student, item.studentId, label: item.studentName, imageUrl: item.studentImageUrl),
      courseRef: EntityRef(EntityKind.course, item.courseId, label: item.courseName(ar)),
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
