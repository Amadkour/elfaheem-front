// lib/features/teachers/centers/center_links_admin.dart — ADMIN: the teachers who ask to join a centre that exists
// (/admin/teachers/center-links; right `teachers.manage`, kill switch `teachers.centers`).
//
//   CenterLinksAdminPage   the queue, oldest first: approve, or reject with an optional reason the teacher gets.
//                          409 `already_decided` (another admin was faster) drops the row too
//   CenterLinkCard         one request (plain values)
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/adm_kit.dart' show admRole;
import 'package:flutter_education_app/features/admin/approvals/admin_request.dart' show admAgeText;
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_k.dart' show showSupReason;
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_parts.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorCode, teachersErrorText;

/// When the request was sent (the server's naive UTC).
DateTime? centerRequestedAt(CenterLinkRequest r) {
  final d = DateTime.tryParse(r.requestedAt ?? '');
  return d == null || d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
}

class CenterLinksAdminPage extends StatefulWidget {
  const CenterLinksAdminPage({super.key, this.api});

  final CentersApi? api;

  @override
  State<CenterLinksAdminPage> createState() => _CenterLinksAdminPageState();
}

class _CenterLinksAdminPageState extends State<CenterLinksAdminPage> {
  late final CentersApi _api = widget.api ?? CentersApi();
  List<CenterLinkRequest>? _items;
  String? _error;
  int _page = 1;

  /// The last page read was not empty: there may be another one (the answer has no total).
  bool _mayHaveMore = false, _more = false;
  int? _busy;

  @override
  void initState() {
    super.initState();
    if (!teachCentersOff()) unawaited(_load());
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final r = await _api.linkRequests();
      if (!mounted) return;
      setState(() {
        _items = r;
        _page = 1;
        _mayHaveMore = r.length >= 20;
      });
    } catch (e) {
      if (!mounted) return;
      if (_items != null) {
        showAppNotice(teachersErrorText(e), error: true);
        return;
      }
      setState(() => _error = teachersErrorText(e));
    }
  }

  Future<void> _next() async {
    setState(() => _more = true);
    try {
      final r = await _api.linkRequests(page: _page + 1);
      if (!mounted) return;
      setState(() {
        final have = {for (final x in _items!) x.id};
        _items = [..._items!, for (final x in r) if (!have.contains(x.id)) x];
        _page++;
        _mayHaveMore = r.isNotEmpty;
      });
    } catch (e) {
      if (mounted) showAppNotice(teachersErrorText(e), error: true);
    }
    if (mounted) setState(() => _more = false);
  }

  Future<void> _decide(CenterLinkRequest r, bool approve) async {
    if (_busy != null) return;
    String? reason;
    if (!approve) {
      reason = await showSupReason(
        context,
        title: 'ad6_reject_request'.tr,
        line: '${r.teacherName} · ${r.center.name}',
        confirmLabel: 'ctr_reject'.tr,
        fieldLabel: 'ctr_reject_reason'.tr,
        optional: true,
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = r.id);
    var gone = true;
    try {
      approve ? await _api.approve(r.id) : await _api.reject(r.id, reason: reason);
      showAppNotice((approve ? 'request_approved' : 'request_rejected').tr);
    } catch (e) {
      gone = teachersErrorCode(e) == 'already_decided';
      showAppNotice(teachersErrorText(e), error: true);
    }
    if (gone) unawaited(AttentionService.instance.refresh());
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (gone) _items = [for (final x in _items!) if (x.id != r.id) x];
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final now = DateTime.now().toUtc();
    final List<Widget> body;
    if (items == null) {
      body = [_error == null ? const AppListSkeleton(items: 4, padding: EdgeInsets.zero) : AppErrorState(message: _error, onRetry: _load)];
    } else if (items.isEmpty && !_mayHaveMore) {
      body = [AppCard(child: AppEmpty(icon: Icons.check_rounded, title: 'ctr_admin_empty'.tr))];
    } else {
      body = [
        for (final r in items) ...[
          CenterLinkCard(
            key: ValueKey('center.link.${r.id}'),
            request: r,
            now: now,
            busy: _busy == r.id,
            onApprove: _busy != null ? null : () => _decide(r, true),
            onReject: _busy != null ? null : () => _decide(r, false),
          ),
          AppSpace.gapSm,
        ],
        if (_mayHaveMore)
          AppButton.secondary(key: const ValueKey('center.link.more'), label: 'more'.tr, busy: _more, onPressed: _more ? null : _next),
      ];
    }
    return SupPage(
      pageKey: const ValueKey(kTeachCentersFeature),
      role: admRole(context),
      title: 'ctr_admin_title'.tr,
      headline: 'ctr_admin_title'.tr,
      width: AppWidth.content,
      onRefresh: _load,
      body: ListView(padding: SupPage.bodyPadding(context), children: body),
    );
  }
}

class CenterLinkCard extends StatelessWidget {
  const CenterLinkCard({super.key, required this.request, required this.now, this.busy = false, this.onApprove, this.onReject});

  final CenterLinkRequest request;
  final DateTime now;
  final bool busy;
  final VoidCallback? onApprove, onReject;

  @override
  Widget build(BuildContext context) {
    final r = request, c = request.center;
    final age = admAgeText(centerRequestedAt(r), now);
    final place = [?c.address, if (c.area != null && !(c.address ?? '').contains(c.area!)) c.area!].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final facts = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        UserText(r.teacherName, block: false, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        if (age.isNotEmpty) AppStatusBadge(label: age, dense: true),
      ]),
      CenterLine(
        icon: Icons.storefront_outlined,
        child: UserText(c.name, block: false, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
      ),
      if (place.isNotEmpty)
        CenterLine(
          icon: Icons.place_outlined,
          child: UserText(place, block: false, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
        ),
      CenterHoursView(hours: c.hours),
    ]);
    final buttons = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      AppButton.success(
          key: ValueKey('center.link.approve.${r.id}'), label: 'ctr_approve'.tr, icon: Icons.check_rounded, busy: busy, onPressed: onApprove),
      AppButton.danger(
          key: ValueKey('center.link.reject.${r.id}'), label: 'ctr_reject'.tr, icon: Icons.close_rounded, dangerOutline: true, onPressed: onReject),
    ]);
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < AppWidth.phoneMax) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [facts, AppSpace.gapMd, buttons]);
        }
        return Row(children: [Expanded(child: facts), AppSpace.gapMd, buttons]);
      }),
    );
  }
}
