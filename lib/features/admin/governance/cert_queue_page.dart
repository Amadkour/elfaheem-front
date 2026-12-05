// lib/features/admin/governance/cert_queue_page.dart
//
// The admins' certificate queue (the reference's AdmApprovals `screen=certs`, D-2010): certificate requests students
// sent to their teachers that still wait for an answer, oldest first. A request past the server's LATE_DAYS shows
// "The teacher hasn't answered for 4 days" in red; the others "Waiting for the teacher". Each card: the student, the
// course and the teacher, the completion, when it was asked and the last reminder, and three actions — Issue it now
// (the teacher's own issue path), Remind the teacher (once a day) and Reject (with a reason the student and the
// teacher get). The hero carries the figures (late, waiting on the teacher, issued this month, average time to the
// certificate). Tabs: Waiting, Issued, Rejected. Reloads on the `certificate_queue` live event.
// v9: each card shows the final grade (the student's average over the course's exams, "—" without one) and the
// certificate drawn by the server exactly as it would be issued (CertQueuePreviewImage; the names-only
// CertificatePreview while it loads or when it can't be drawn).
//
//   GET  /api/v1/admin/certificates/queue?status&page&size · POST /{request_id}/issue · /remind · /reject {reason}
//   GET  /api/v1/admin/certificates/queue/{request_id}/preview?lang&width   {png_b64}
//
// Kill switch `admin.certificate_queue`. CertQueueCard is the plain-values card (layout harness + goldens).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/certificates/certificate_requests_screen.dart' show CertificatePreview;
import 'package:flutter_education_app/utils/live_events.dart';

import '../adm_kit.dart' show admRole;
import '../approvals/admin_approvals_inbox.dart' show admAgeText;
import '../cfg_common.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_k.dart' show SupFact, showSupReason, supFactGrid;
import 'gov_api.dart';

/// "The teacher hasn't answered for 4 days" (late) / "Waiting for the teacher".
String certQueueBadgeText(CertQueueItem it) => it.late
    ? countText(it.waitingDays,
        ar1: 'المعلم ما ردّش من يوم',
        ar2: 'المعلم ما ردّش من يومين',
        arFew: 'المعلم ما ردّش من {n} أيام',
        arMany: 'المعلم ما ردّش من {n} يوم',
        en1: 'No answer from the teacher for a day',
        en: 'No answer from the teacher for {n} days')
    : 'v8c_waiting_teacher'.tr;

/// The average time to the certificate: "a day", "2 days"; a dash before the first one.
String certAvgText(double? days) {
  if (days == null) return '–';
  final n = days < 1 ? 1 : days.round();
  return countText(n, ar1: 'يوم', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يوم', en1: '1 day', en: '{n} days');
}

/// The final grade: "94%", or a dash before the first graded exam.
String certGradeText(double? grade) => grade == null ? '—' : '${grade.round()}%';

/// The certificate as the server draws it for the request (its real design), the names-only [fallback] while it
/// loads or when it can't be drawn. One fetch per request and language for the app's life.
class CertQueuePreviewImage extends StatefulWidget {
  const CertQueuePreviewImage({super.key, required this.requestId, required this.fallback, this.api});

  final int requestId;
  final Widget fallback;
  final GovApi? api;

  static final Map<String, Future<Uint8List?>> _cache = {};

  @override
  State<CertQueuePreviewImage> createState() => _CertQueuePreviewImageState();
}

class _CertQueuePreviewImageState extends State<CertQueuePreviewImage> {
  late Future<Uint8List?> _png;

  @override
  void initState() {
    super.initState();
    final lang = AppConfig.lang == 'en' ? 'en' : 'ar';
    _png = CertQueuePreviewImage._cache.putIfAbsent('${widget.requestId}|$lang', () async {
      try {
        return await (widget.api ?? GovApi()).certPreview(widget.requestId, lang: lang);
      } catch (_) {
        return null;
      }
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
        future: _png,
        builder: (context, snap) {
          final png = snap.data;
          if (png == null || png.isEmpty) return widget.fallback;
          return Semantics(
            label: 'v9_cert_preview'.tr,
            image: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              child: Image.memory(png, fit: BoxFit.contain, gaplessPlayback: true),
            ),
          );
        },
      );
}

/// One request of the queue from plain values. [preview] replaces the names-only certificate (the page passes the
/// server-drawn one).
class CertQueueCard extends StatelessWidget {
  const CertQueueCard({
    super.key,
    required this.item,
    required this.now,
    this.onIssue,
    this.onRemind,
    this.onReject,
    this.busy = false,
    this.preview,
  });

  final CertQueueItem item;
  final DateTime now;
  final VoidCallback? onIssue, onRemind, onReject;
  final bool busy;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pending = item.status == 'pending';
    final badge = AppStatusBadge(
      label: pending ? certQueueBadgeText(item) : 'v8c_status_${item.status}'.tr,
      tone: pending ? (item.late ? AppTone.danger : AppTone.warning) : (item.status == 'approved' ? AppTone.success : AppTone.danger),
      dense: true,
    );
    final sub = [item.courseName, if (item.teacherName.isNotEmpty) item.teacherName].where((x) => x.isNotEmpty).join('، ');
    final reason = (item.rejectionReason ?? '').trim();
    final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < AppWidth.strip;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppAvatar(name: item.studentName, url: item.studentImageUrl, size: AppDashSize.avatarSm),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(item.studentName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (narrow) ...[const SizedBox(height: AppSpace.xxs), badge],
            ]),
          ),
          if (!narrow) ...[AppSpace.gapXs, badge],
        ]);
      }),
      AppSpace.gapMd,
      supFactGrid([
        SupFact(label: 'a2k_cert_progress'.tr, value: '${item.progress.round()}%', ltr: true),
        SupFact(label: 'v9_cert_grade'.tr, value: certGradeText(item.finalGrade), ltr: true),
        SupFact(label: 'a2k_cert_asked'.tr, value: admAgeText(item.requestedAt, now)),
        if (pending)
          SupFact(label: 'v8c_reminded'.tr, value: item.remindedAt == null ? 'v8c_not_reminded'.tr : admAgeText(item.remindedAt, now))
        else
          SupFact(label: 'v8c_decided'.tr, value: admAgeText(item.reviewedAt, now)),
      ], perRow: 4),
      if ((item.note ?? '').trim().isNotEmpty) ...[
        AppSpace.gapSm,
        Text('“${item.note!.trim()}”', maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
      ],
      if (!pending && reason.isNotEmpty) ...[
        AppSpace.gapSm,
        Text('${'ow_pq_reason_label'.tr}: $reason', maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ],
      if (pending && (onIssue != null || onRemind != null || onReject != null)) ...[
        AppSpace.gapMd,
        LayoutBuilder(builder: (context, box) {
          final stack = box.maxWidth < AppWidth.strip;
          final buttons = [
            if (onIssue != null)
              AppButton.primary(
                key: ValueKey('cert_queue.issue.${item.requestId}'),
                label: 'v8c_issue'.tr,
                icon: Icons.workspace_premium_rounded,
                busy: busy,
                expand: stack,
                onPressed: busy ? null : onIssue,
              ),
            if (onRemind != null)
              AppButton.secondary(
                key: ValueKey('cert_queue.remind.${item.requestId}'),
                label: item.canRemind ? 'v8c_remind'.tr : 'v8c_reminded_today'.tr,
                icon: Icons.send_rounded,
                expand: stack,
                onPressed: busy || !item.canRemind ? null : onRemind,
              ),
            if (onReject != null)
              AppButton.danger(
                key: ValueKey('cert_queue.reject.${item.requestId}'),
                dangerOutline: true,
                label: 'reject'.tr,
                expand: stack,
                onPressed: busy ? null : onReject,
              ),
          ];
          if (stack) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < buttons.length; i++) ...[if (i > 0) AppSpace.gapXs, buttons[i]],
            ]);
          }
          return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: buttons);
        }),
      ],
    ]);
    final cert = preview ?? CertificatePreview(student: item.studentName, course: item.courseName, title: item.certificateTitle);
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < AppWidth.control * 1.6) {
          if (!pending) return main;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            main,
            AppSpace.gapMd,
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppWidth.control),
                child: cert,
              ),
            ),
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: main),
          AppSpace.gapMd,
          SizedBox(
            width: AppWidth.chip * 1.6,
            child: cert,
          ),
        ]);
      }),
    );
  }
}

class AdminCertificateQueuePage extends StatefulWidget {
  const AdminCertificateQueuePage({super.key});

  @override
  State<AdminCertificateQueuePage> createState() => _AdminCertificateQueuePageState();
}

class _AdminCertificateQueuePageState extends State<AdminCertificateQueuePage> {
  static const _statuses = ['pending', 'approved', 'rejected'];
  final _api = GovApi();
  int _tab = 0;
  CertQueuePage? _page;
  Object? _error;
  int? _busyId;
  StreamSubscription<LiveEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = LiveEvents.instance.listen({kCertQueueEvent}, (_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await _api.certQueue(status: _statuses[_tab], size: 100);
      if (!mounted) return;
      setState(() {
        _page = p;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_page == null) {
        setState(() => _error = e);
      } else {
        showAppNotice(cfgErrorMessage(e), error: true);
      }
    }
  }

  Future<void> _act(CertQueueItem it, String action) async {
    String? reason;
    if (action == 'reject') {
      reason = await showSupReason(
        context,
        title: 'v8c_reject_title'.tr,
        line: 'v8c_reject_line'.tr,
        confirmLabel: 'reject'.tr,
        reasons: ['v8c_reason_incomplete'.tr, 'v8c_reason_not_enrolled'.tr, 'v8c_reason_duplicate'.tr],
        hint: 'v8c_reject_hint'.tr,
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _busyId = it.requestId);
    try {
      switch (action) {
        case 'issue':
          await _api.certIssue(it.requestId);
        case 'remind':
          await _api.certRemind(it.requestId);
        default:
          await _api.certReject(it.requestId, reason!);
      }
      showAppNotice('v8c_done_$action'.tr);
      unawaited(AttentionService.instance.refresh());
      await _load();
    } catch (e) {
      showAppNotice(e is ApiException ? ApiException.from(e).message : cfgErrorMessage(e), error: true);
      await _load();
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _page;
    final st = p?.stats;
    final now = DateTime.now().toUtc();
    final children = <Widget>[
      if (p == null)
        const AppListSkeleton()
      else if (p.items.isEmpty)
        AppEmpty(icon: Icons.workspace_premium_outlined, title: 'v8c_empty'.tr, message: 'v8c_empty_d'.tr)
      else
        for (var i = 0; i < p.items.length; i++) ...[
          if (i > 0) AppSpace.gapMd,
          CertQueueCard(
            key: ValueKey('cert_queue.card.${p.items[i].requestId}'),
            item: p.items[i],
            now: now,
            busy: _busyId == p.items[i].requestId,
            onIssue: () => _act(p.items[i], 'issue'),
            onRemind: () => _act(p.items[i], 'remind'),
            onReject: () => _act(p.items[i], 'reject'),
            preview: CertQueuePreviewImage(
              key: ValueKey('cert_queue.preview.${p.items[i].requestId}'),
              requestId: p.items[i].requestId,
              api: _api,
              fallback: CertificatePreview(student: p.items[i].studentName, course: p.items[i].courseName, title: p.items[i].certificateTitle),
            ),
          ),
        ],
    ];
    final late = st?.late ?? 0;
    return SupPage(
      pageKey: const ValueKey(kCertQueueKey),
      role: admRole(context),
      title: 'v8c_title'.tr,
      kicker: 'v8c_title'.tr,
      headline: st == null
          ? 'v8c_title'.tr
          : late > 0
              ? countText(late,
                  ar1: 'شهادة واحدة متأخرة عند المعلم',
                  ar2: 'شهادتين متأخرين عند المعلمين',
                  arFew: '{n} شهادات متأخرة عند المعلمين',
                  arMany: '{n} شهادة متأخرة عند المعلمين',
                  en1: 'One certificate is late with its teacher',
                  en: '{n} certificates are late with their teachers')
              : st.pending > 0
                  ? countText(st.pending,
                      ar1: 'طلب واحد مستني المعلم',
                      ar2: 'طلبين مستنيين المعلمين',
                      arFew: '{n} طلبات مستنية المعلمين',
                      arMany: '{n} طلب مستني المعلمين',
                      en1: 'One request waits for its teacher',
                      en: '{n} requests wait for their teachers')
                  : 'v8c_head_clear'.tr,
      line: 'v8c_line'.tr,
      stats: st == null
          ? const []
          : [
              AppHeroStat(value: '${st.late}', label: 'v8c_st_late'.tr),
              AppHeroStat(value: '${st.waitingTeacher}', label: 'v8c_waiting_teacher'.tr),
              AppHeroStat(value: '${st.issuedMonth}', label: 'v8c_st_month'.tr),
              AppHeroStat(value: certAvgText(st.avgIssueDays), label: 'v8c_st_avg'.tr),
            ],
      tabs: [
        AppTabItem('v8c_tab_waiting'.tr, count: st?.pending),
        AppTabItem('v8c_tab_issued'.tr),
        AppTabItem('v8c_tab_rejected'.tr),
      ],
      tab: _tab,
      onTab: (i) {
        if (i == _tab) return;
        setState(() {
          _tab = i;
          _page = null;
        });
        _load();
      },
      onRefresh: _load,
      helpPageId: 'admin.users',
      width: AppWidth.content,
      body: _error != null && p == null
          ? cfgErrorState(_error, onRetry: _load)
          : ListView(padding: SupPage.bodyPadding(context), children: children),
    );
  }
}
