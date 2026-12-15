// features/certificates/cert_hub.dart
//
// The certificates hub of the teacher's pages (redesign Tea2Certs): ONE hero for the four pages (Students waiting,
// Designs, Issue, History) with the same four figures and a row of pills that switches between them. Each page keeps
// its own screen; the pill replaces the page in the navigator, so Back still leaves the area.
//
//   CertHubHero(tab: CertHubTab.designs, title: '…', subtitle: '…', orgId: orgId)
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredCertificateDesigns, deferredCertificateRequests;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_issue_api.dart';
import 'package:flutter_education_app/features/certificates/studio/cert_engine_studio.dart' show openCertificateStudio;
import 'package:flutter_education_app/features/certificates/issue/cert_issue_flow.dart' show CertIssueFlowPage;
import 'package:flutter_education_app/features/certificates/issue/cert_issue_history.dart' show CertIssueHistoryPage;
import 'package:flutter_education_app/features/profile/teacher/t2b_parts.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

enum CertHubTab { students, designs, issue, history }

/// The hub's figures; a null one is not known (its request failed) and its tile is left out.
class CertHubCounts {
  const CertHubCounts({this.waiting, this.designs, this.issued, this.month, this.designId, this.designName});

  final int? waiting, designs, issued, month;

  /// The design the Issue pill opens (the default one, else the first).
  final int? designId;
  final String? designName;
}

/// Loads the figures with the calls the pages make anyway (requests, designs, the issued batches). `issued` and
/// `month` add up the first 100 batches' finished certificates: older batches are not counted.
Future<CertHubCounts> loadCertHubCounts({int? orgId, bool withRequests = true, CertIssueApi? api, ApiClient? client}) async {
  final http = client ?? ApiClient();
  final issue = api ?? CertIssueApi();
  int? waiting, designs, issued, month, designId;
  String? designName;
  await Future.wait([
    () async {
      if (!withRequests) return;
      try {
        final r = await http.get('/api/v1/teacher/certificate-requests');
        if (r is List) waiting = r.length;
      } catch (_) {}
    }(),
    () async {
      try {
        final r = await http.get('/api/v1/certificate-designs', queryParams: {'org_id': ?orgId});
        if (r is List) {
          designs = r.length;
          final maps = r.whereType<Map>().toList();
          final def = maps.where((d) => d['apply_all'] == true).firstOrNull ?? maps.firstOrNull;
          if (def != null) {
            designId = (def['id'] as num?)?.toInt();
            designName = def['name'] as String?;
          }
        }
      } catch (_) {}
    }(),
    () async {
      try {
        final r = await issue.batches(orgId: orgId, limit: 100);
        final now = DateTime.now();
        issued = r.items.fold<int>(0, (n, b) => n + b.done);
        month = r.items
            .where((b) => b.createdAt != null && b.createdAt!.toLocal().year == now.year && b.createdAt!.toLocal().month == now.month)
            .fold<int>(0, (n, b) => n + b.done);
      } catch (_) {}
    }(),
  ]);
  return CertHubCounts(waiting: waiting, designs: designs, issued: issued, month: month, designId: designId, designName: designName);
}

/// The hero with the figures, the two actions and the page pills.
class CertHubHero extends StatefulWidget {
  const CertHubHero({
    super.key,
    required this.tab,
    required this.title,
    this.subtitle,
    this.orgId,
    this.counts,
    this.bottom,
    this.compact = false,
    this.onNewDesign,
    this.onIssue,
  });

  final CertHubTab tab;
  final String title;
  final String? subtitle;
  final int? orgId;

  /// The figures when the page has them already (a test); null = loaded here.
  final CertHubCounts? counts;

  /// Under the pills (the issue page's steps).
  final Widget? bottom;

  /// Only the title and [bottom]: no figures, actions or pills (the issue page on a short window, where the step below
  /// needs the room).
  final bool compact;

  /// What "New design" and "Issue certificates" do; null = the hub's own (open the studio / the issue flow).
  final VoidCallback? onNewDesign, onIssue;

  @override
  State<CertHubHero> createState() => _CertHubHeroState();
}

class _CertHubHeroState extends State<CertHubHero> {
  CertHubCounts? _counts;

  @override
  void initState() {
    super.initState();
    _counts = widget.counts;
    if (_counts == null) _load();
  }

  Future<void> _load() async {
    final c = await loadCertHubCounts(orgId: widget.orgId, withRequests: widget.orgId == null);
    if (mounted) setState(() => _counts = c);
  }

  bool get _teacher => widget.orgId == null;

  void _go(CertHubTab tab) {
    if (tab == widget.tab) return;
    final Widget page;
    switch (tab) {
      case CertHubTab.students:
        page = deferredCertificateRequests();
      case CertHubTab.designs:
        page = deferredCertificateDesigns(orgId: widget.orgId);
      case CertHubTab.history:
        page = CertIssueHistoryPage(orgId: widget.orgId);
      case CertHubTab.issue:
        final id = _counts?.designId;
        if (id == null) {
          page = deferredCertificateDesigns(orgId: widget.orgId);
        } else {
          page = CertIssueFlowPage(designId: id, designName: _counts?.designName, orgId: widget.orgId);
        }
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _issue() {
    if (widget.onIssue != null) return widget.onIssue!();
    _go(CertHubTab.issue);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      return AppHero(
        title: widget.title,
        bottom: widget.bottom,
      );
    }
    final n = _counts;
    final tabs = [if (_teacher) CertHubTab.students, CertHubTab.designs, CertHubTab.issue, CertHubTab.history];
    String num(int v) => appNumber(v);
    // a phone keeps the title, the figures and the one filled button (the reference hides the rest there)
    final phone = MediaQuery.sizeOf(context).width < AppWidth.phoneMax;
    final issue = ParentComponent(
      featureKey: 'certificates.standalone',
      child: AppButton.hot(label: 't2_certd_issue'.tr, glyph: 'cert', onPressed: _issue),
    );
    // Tea2Certs on a phone: the button beside a short title, the figures small in one row
    final roomy = MediaQuery.sizeOf(context).width >= 380 && MediaQuery.textScalerOf(context).scale(10) <= 11;
    final stats = [
      if (n?.waiting != null && _teacher) AppHeroStat(value: num(n!.waiting!), label: 't2_cert_stat_waiting'.tr),
      if (n?.designs != null) AppHeroStat(value: num(n!.designs!), label: 't2_certd_stat'.tr),
      if (n?.issued != null) AppHeroStat(value: num(n!.issued!), label: 't7_stat_issued'.tr),
      if (n?.month != null) AppHeroStat(value: num(n!.month!), label: 't7_stat_month'.tr),
    ];
    return AppHero(
      kicker: phone ? null : 't2_cert_kicker'.tr,
      title: widget.title,
      subtitle: phone ? null : widget.subtitle,
      stats: phone ? const [] : stats,
      headAction: phone
          ? (roomy ? issue : null)
          : Row(mainAxisSize: MainAxisSize.min, children: [
              issue,
              const SizedBox(width: AppSpace.sm),
              AppButton.secondary(
                label: 'cert_new_design'.tr,
                glyph: 'addline',
                onPressed: widget.onNewDesign ?? () => openCertificateStudio(context, orgId: widget.orgId),
              ),
            ]),
      actions: [if (phone && !roomy) issue],
      bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (phone && stats.isNotEmpty) ...[T2bHeroFigures(stats: stats), const SizedBox(height: AppSpace.sm)],
        T2bHeroPills(
          index: tabs.indexOf(widget.tab),
          onChanged: (i) => _go(tabs[i]),
          items: [
            for (final t in tabs)
              switch (t) {
                CertHubTab.students => T2bPill('left_cert_requests'.tr,
                    icon: Icons.outlined_flag_rounded, count: n?.waiting, key: 'cert_hub.students'),
                CertHubTab.designs => T2bPill('t2_cert_designs'.tr, icon: Icons.image_outlined, key: 'cert_hub.designs'),
                CertHubTab.issue => T2bPill('t7_tab_issue'.tr, icon: Icons.send_outlined, key: 'cert_hub.issue'),
                CertHubTab.history => T2bPill('t2_cert_history'.tr, icon: Icons.history_rounded, key: 'cert_hub.history'),
              },
          ],
        ),
        if (widget.bottom != null) ...[const SizedBox(height: AppSpace.sm), widget.bottom!],
      ]),
    );
  }
}
