// lib/features/admin/approvals/admin_approvals_inbox.dart
//
// The requests inbox (the design's AdmApprovals inbox, reference 032): every queue that waits for an admin's decision in
// ONE list, oldest first, filtered by kind, searched by name or number. The chosen request stands beside the list (on a
// phone on a page of its own) with its facts and the decision: approve here, or reject with a reason. "Open the full
// review" goes to the queue's own page. On the shell's tab the queues' own pages stand under the inbox.
//
// Sources (each one on its own; a queue that fails, is refused or is switched off is left out, never the whole page):
//   GET /api/v1/admin/accounts/pending?status=pending              new accounts
//   TeacherTransfersProvider (GET /api/v1/payments/transfers/pending)   bank transfers and InstaPay receipts
//   GET /api/v1/admin/subscriptions?status=pending                 platform subscriptions paid by transfer
//   GET /api/v1/admin/points/topups?status=pending                 points top-ups (kill switch admin.points)
//   TeacherDeviceRequestsProvider (GET /api/v1/devices/teacher/switch-requests)   device changes (all, for admins)
//   GET /api/v1/admin/certificates/queue?status=pending            certificates (D-2010, admin.certificate_queue)
//   GET /api/v1/admin/publish-queue?status=pending_review          courses to publish (admin.publish_queue)
//   GET /api/v1/admin/packages/review?status=pending               teacher packages, new and edited (kill switch
//                                                                  packages; only who holds packages.review)
//   GET /api/v1/admin/teachers/center-links?status=pending         teachers asking to join a centre (teachers.centers)
//   GET /api/v1/admin/parent-link/requests?status=pending          parent ⇄ student links
//   GET /api/v1/admin/hub/approvals                                the week's decisions and the answer time (optional)
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show PlanKeys, currencySymbolFor;
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_screen.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart' show PointsApi, kAdminPointsFeatureKey;
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_education_app/features/teachers/centers/center_links_admin.dart' show CenterLinksAdminPage, centerRequestedAt;
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart' show CentersApi;
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart' show kTeachCentersFeature;
import 'package:flutter_education_app/features/teachers/centers/centers_parts.dart' show centerHoursLines;
import 'package:flutter_education_app/features/teachers/package_review_admin.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kPackagesFeature, teachersErrorCode, teachersErrorText;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packageHowLabel, packageSubjectParts;
import 'package:provider/provider.dart';

import '../adm_hub.dart';
import '../adm_kit.dart';
import '../admin_common.dart' show isSuperNow;
import '../admin_account_approval.dart' show AdminPendingAccountsPage;
import '../admin_parent_requests_page.dart' show AdminParentRequestsPage;
import '../admin_points_page.dart' show AdminPointsPage;
import '../admin_services_hub.dart' show AdminService;
import '../admin_subscriptions_page.dart' show AdminSubscriptionsPage;
import '../governance/admin_perms.dart';
import '../governance/cert_queue_page.dart' show AdminCertificateQueuePage;
import '../governance/gov_api.dart' show GovApi, kCertQueueKey, kPublishQueueKey;
import '../governance/publish_queue_page.dart' show AdminPublishQueuePage;
import '../sup/sup_kit.dart';
import '../sup/sup_parts_k.dart' show showSupReason;
import 'admin_device_requests_page.dart';
import 'admin_request.dart';
import 'packages_right.dart';

export 'admin_request.dart';

String _money(num? v, String? currency) =>
    v == null ? '' : appMoney(v, currencySymbolFor(currency), decimals: v == v.roundToDouble() ? 0 : 2);

String _method(String? m) => switch (m) {
      'bank_transfer' => 'transfer_bank_title'.tr,
      'instapay' => 'transfer_instapay_title'.tr,
      null => '',
      _ => m,
    };

class AdminApprovalsInboxPage extends StatefulWidget {
  const AdminApprovalsInboxPage({super.key, this.tab = false, this.services = const [], this.onRefresh});

  /// The shell's approvals tab: no way back.
  final bool tab;

  /// The queues' own pages, under the inbox.
  final List<AdminService> services;

  /// Also called by a refresh (the shell's badges).
  final Future<void> Function()? onRefresh;

  @override
  State<AdminApprovalsInboxPage> createState() => _AdminApprovalsInboxPageState();
}

class _AdminApprovalsInboxPageState extends State<AdminApprovalsInboxPage> {
  final _lists = <AdmRequestKind, List<AdmRequest>>{};
  AdmHubData? _hub;
  bool _loading = true;
  AdmRequestKind? _kind;
  String _q = '';
  bool _oldestFirst = true;

  /// The open request's [AdmRequest.key]; null: the first of the list, '': closed.
  String? _sel;

  @override
  void initState() {
    super.initState();
    // the shared queues notify while they load: never during this page's first build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  static List<Map<String, dynamic>> _maps(dynamic v) {
    final list = v is Map ? v['items'] : v;
    if (list is! List) return const [];
    return [for (final e in list) if (e is Map) Map<String, dynamic>.from(e)];
  }

  /// The server stores naive UTC.
  static DateTime? _date(dynamic v) {
    final d = v == null ? null : DateTime.tryParse('$v');
    return d == null || d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
  }

  static int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

  static String _join(Iterable<String?> parts) => [for (final p in parts) if (p != null && p.trim().isNotEmpty) p.trim()].join('، ');

  static String _points(int n) =>
      countText(n, ar1: 'نقطة واحدة', ar2: 'نقطتين', arFew: '{n} نقاط', arMany: '{n} نقطة', en1: '1 point', en: '{n} points');

  static String _lessons(int n) =>
      countText(n, ar1: 'درس واحد', ar2: 'درسان', arFew: '{n} دروس', arMany: '{n} درسًا', en1: '1 lesson', en: '{n} lessons');

  /// Reads one queue; refused, switched off or an older server: it is left out.
  Future<void> _into(AdmRequestKind k, Future<List<AdmRequest>> Function() read, {String? featureKey}) async {
    var got = const <AdmRequest>[];
    if (featureKey == null || !AppConfig.disableList.contains(featureKey)) {
      try {
        got = await read();
      } catch (_) {}
    }
    if (mounted) setState(() => _lists[k] = got);
  }

  Future<void> _quietly(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }

  Future<void> _load() async {
    final api = ApiClient.instance;
    final gov = GovApi(api);
    final transfers = context.read<TeacherTransfersProvider>();
    final devices = context.read<TeacherDeviceRequestsProvider>();
    await Future.wait([
      _into(AdmRequestKind.account, () async {
        final r = await api.get('/api/v1/admin/accounts/pending', queryParams: {'status': 'pending', 'size': 100});
        return [for (final u in _maps(r)) _account(api, u)];
      }),
      _into(AdmRequestKind.subscription, () async {
        final r = await api.get('/api/v1/admin/subscriptions', queryParams: {'status': 'pending', 'sort': 'oldest', 'page': 1, 'size': 50});
        return [for (final s in _maps(r)) _subscription(api, s)];
      }),
      _into(AdmRequestKind.points, featureKey: kAdminPointsFeatureKey, _topups),
      _into(AdmRequestKind.certificate, featureKey: kCertQueueKey, () => _certificates(gov)),
      _into(AdmRequestKind.course, featureKey: kPublishQueueKey, () => _courses(gov)),
      _into(AdmRequestKind.package, featureKey: kPackagesFeature, _packages),
      _into(AdmRequestKind.center, featureKey: kTeachCentersFeature, _centers),
      _into(AdmRequestKind.parentLink, () async {
        final r = await api.get('/api/v1/admin/parent-link/requests', queryParams: {'status': 'pending', 'page': 1, 'size': 50});
        return [for (final x in _maps(r)) _link(api, x)];
      }),
      if (!AppConfig.disableList.contains('profile.enrollment_request')) _quietly(transfers.load),
      _quietly(devices.load),
      AdmHubData.fetch('approvals').then((d) {
        if (mounted && d != null) setState(() => _hub = d);
      }),
    ]);
    if (mounted) setState(() => _loading = false);
  }

  AdmRequest _account(ApiClient api, Map<String, dynamic> u) {
    final id = _int(u['id']);
    final role = switch ('${u['role'] ?? ''}') {
      'parent' => 'a1_role_parent'.tr,
      'student' => 'a1_role_student'.tr,
      _ => 'a1_role_teacher'.tr,
    };
    final fee = u['fee_due'] == true ? 'ad6_fee_due'.tr : (u['account_fee_paid_at'] != null ? 'ad6_fee_paid'.tr : '');
    return AdmRequest(
      kind: AdmRequestKind.account,
      id: id,
      title: '${u['name'] ?? '#$id'}',
      subtitle: _join([role, u['subject'] as String?, fee]),
      at: _date(u['created_at']),
      facts: [
        ('ad6_role'.tr, role),
        ('ad6_subject'.tr, '${u['subject'] ?? ''}'),
        ('ad6_fee'.tr, fee),
        ('ad6_email'.tr, '${u['gmail'] ?? ''}'),
        ('ad6_phone'.tr, phoneText('${u['phone'] ?? ''}')),
      ],
      approveLabel: 'ad6_approve_account'.tr,
      approve: () => api.post('/api/v1/admin/users/$id/approve', body: const {}),
      reject: (r) => api.post('/api/v1/admin/users/$id/reject', body: {'reason': r}),
    );
  }

  AdmRequest _subscription(ApiClient api, Map<String, dynamic> s) {
    final id = _int(s['id']);
    final plan = PlanKeys.titleKey('${s['plan_code'] ?? ''}').tr;
    final money = _money(s['amount'] as num?, s['currency'] as String?);
    final method = _method(s['payment_method'] as String?);
    return AdmRequest(
      kind: AdmRequestKind.subscription,
      id: id,
      title: '${s['student_name'] ?? '#$id'}',
      subtitle: _join(['ad6_sub_line'.tr.replaceAll('{plan}', plan), method]),
      at: _date(s['created_at']),
      amount: money,
      facts: [
        ('plan_label'.tr, plan),
        ('ad6_amount'.tr, money),
        ('payment_method_title'.tr, method),
        ('reference_number'.tr, '${s['transfer_reference'] ?? ''}'),
      ],
      receipt: s['proof_image_url'] as String?,
      approveLabel: 'ad6_activate_sub'.tr,
      approve: () => api.post('/api/v1/admin/subscriptions/$id/approve'),
      reject: (r) => api.post('/api/v1/admin/subscriptions/$id/reject', body: {'reason': r}),
    );
  }

  Future<List<AdmRequest>> _topups() async {
    const points = PointsApi();
    return [
      for (final t in await points.topups(status: 'pending'))
        AdmRequest(
          kind: AdmRequestKind.points,
          id: t.id,
          title: t.user?.name ?? '#${t.id}',
          subtitle: _join(['ad6_topup_line'.tr.replaceAll('{x}', _points(t.points)), _method(t.method)]),
          at: t.createdAt,
          amount: _money(t.amount, t.currency),
          facts: [
            ('ad6_points'.tr, appNumber(t.points)),
            ('ad6_amount'.tr, _money(t.amount, t.currency)),
            ('payment_method_title'.tr, _method(t.method)),
            ('ad6_request_no'.tr, '${t.id}'),
          ],
          approveLabel: 'ad6_add_points'.tr.replaceAll('{x}', _points(t.points)),
          approve: () => points.approve(t.id),
          reject: (r) => points.reject(t.id, note: r),
        ),
    ];
  }

  Future<List<AdmRequest>> _certificates(GovApi gov) async => [
        for (final r in (await gov.certQueue(size: 50)).items)
          AdmRequest(
            kind: AdmRequestKind.certificate,
            id: r.requestId,
            title: _join([r.studentName, r.courseName]),
            subtitle: 'ad6_cert_line'.tr.replaceAll('{p}', appPercent(r.progress)),
            at: r.requestedAt,
            facts: [
              ('ad6_progress'.tr, appPercent(r.progress)),
              ('ad6_grade'.tr, r.finalGrade == null ? '' : appPercent(r.finalGrade!)),
              ('ad6_teacher'.tr, r.teacherName),
              ('ad6_asked'.tr, admAgeText(r.requestedAt, DateTime.now().toUtc())),
            ],
            approveLabel: 'ad6_issue_cert'.tr,
            approve: () => gov.certIssue(r.requestId),
            reject: (x) => gov.certReject(r.requestId, x),
          ),
      ];

  Future<List<AdmRequest>> _courses(GovApi gov) async => [
        for (final c in (await gov.queue(size: 50)).items)
          AdmRequest(
            kind: AdmRequestKind.course,
            id: c.courseId,
            title: c.name,
            subtitle: _join([c.teacherName, if (c.lessonsTotal > 0) _lessons(c.lessonsTotal)]),
            at: c.submittedAt,
            facts: [
              ('ad6_lessons'.tr, appNumber(c.lessonsTotal)),
              ('ad6_live_lessons'.tr, appNumber(c.lessonsLive)),
              for (final p in c.prices.take(2)) (PlanKeys.titleKey(p.plan).tr, _money(p.price, c.currency)),
            ],
            approveLabel: 'ad6_publish_course'.tr,
            approve: () => gov.approve(c.courseId),
            reject: (x) => gov.reject(c.courseId, x),
          ),
      ];

  /// Whoever may not decide on packages does not get the tab (the server refuses the list as well).
  Future<List<AdmRequest>> _packages() async {
    if (!isSuperNow(context)) await AdminPerms.instance.load();
    if (!mounted || !canReviewPackages(context)) return const [];
    final api = PackageReviewApi();
    final got = <PackageReviewItem>[];
    for (var page = 1; page <= 3; page++) {
      final p = await api.queue(page: page);
      got.addAll(p.items);
      if (!p.hasMore) break;
    }
    return [for (final x in got) if (x.waiting) _package(api, x)];
  }

  AdmRequest _package(PackageReviewApi api, PackageReviewItem x) {
    final p = x.package;
    String value(String f, Object? v, Map<String, dynamic> side) =>
        packageFieldValue(f, v, sessions: p.sessionsCount, currency: '${side['currency'] ?? p.currency}');
    return AdmRequest(
      kind: AdmRequestKind.package,
      id: p.id,
      title: p.title.isEmpty ? '#${p.id}' : p.title,
      subtitle: _join([p.teacher?.name, (x.isChanges ? 'cm_pkg_changes' : 'cm_pkg_new').tr]),
      at: x.submittedAt?.toUtc(),
      amount: p.isFree ? 'cm_pkg_free'.tr : packageFieldValue('price', p.finalPrice, currency: p.currency),
      facts: [
        ('ad6_teacher'.tr, p.teacher?.name ?? ''),
        (packageFieldLabel('subject'), [if (p.isLinked && (p.course?.name ?? '').isNotEmpty) p.course!.name, ...packageSubjectParts(p, level: false)].join(' · ')),
        (packageFieldLabel('sessions_count'), packageFieldValue('sessions_count', p.sessionsCount)),
        (packageFieldLabel('session_minutes'), packageFieldValue('session_minutes', p.sessionMinutes)),
        (packageFieldLabel('delivery'), p.isLinked ? packageHowLabel(p) : packageFieldValue('delivery', p.delivery)),
        (packageFieldLabel('max_students'), packageFieldValue('max_students', p.maxStudents)),
      ],
      changes: [
        if (x.isChanges)
          for (final f in x.pending.keys) (packageFieldLabel(f), value(f, x.live[f], x.live), value(f, x.pending[f], x.pending)),
      ],
      approveLabel: (x.isChanges ? 'cm_pkg_approve_changes' : 'cm_pkg_approve').tr,
      approve: () => _packageDecision(() => api.approve(p.id, submittedAt: x.submittedAtRaw)),
      reject: (r) {
        final bad = packageRejectReasonError(r);
        if (bad != null) throw ApiException(statusCode: 0, message: bad);
        return _packageDecision(() => api.reject(p.id, r, submittedAt: x.submittedAtRaw));
      },
    );
  }

  /// A package that changed, or was decided on, since it was read: the list is read again and the admin decides on that.
  Future<void> _packageDecision(Future<Object?> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (const {'changed_since_review', 'not_pending'}.contains(teachersErrorCode(e))) unawaited(_into(AdmRequestKind.package, _packages));
      throw ApiException(statusCode: 0, message: teachersErrorText(e));
    }
  }

  Future<List<AdmRequest>> _centers() async {
    final api = CentersApi();
    return [
      for (final x in await api.linkRequests())
        AdmRequest(
          kind: AdmRequestKind.center,
          id: x.id,
          title: x.teacherName.isEmpty ? '#${x.id}' : x.teacherName,
          subtitle: _join([x.center.name, x.center.area]),
          at: centerRequestedAt(x),
          facts: [
            ('ad6_teacher'.tr, x.teacherName),
            ('ctr_name'.tr, x.center.name),
            ('ctr_address'.tr, _join([x.center.address, x.center.area])),
            ('ctr_days'.tr, [for (final l in centerHoursLines(x.center.hours)) '${l.days} ${l.time}'].join('\n')),
          ],
          approveLabel: 'ctr_approve'.tr,
          approve: () => api.approve(x.id),
          reject: (r) => api.reject(x.id, reason: r),
        ),
    ];
  }

  AdmRequest _link(ApiClient api, Map<String, dynamic> r) {
    final id = _int(r['id']);
    return AdmRequest(
      kind: AdmRequestKind.parentLink,
      id: id,
      title: '${r['parent_name'] ?? '#$id'}',
      subtitle: 'a2k_links_wants'.tr.replaceAll('{name}', '${r['student_name'] ?? ''}'),
      at: _date(r['created_at']),
      facts: [
        ('ad6_student'.tr, '${r['student_name'] ?? ''}'),
        ('a2k_links_method'.tr, r['mode'] == null ? '' : 'pl_mode_${r['mode']}'.tr),
        ('pl_documents'.tr, appNumber(_int(r['documents_count']))),
      ],
      approveLabel: 'ad6_approve_link'.tr,
      approve: () => api.post('/api/v1/admin/parent-link/requests/$id/approve', body: {'note': ''}),
      reject: (x) => api.post('/api/v1/admin/parent-link/requests/$id/reject', body: {'note': x}),
    );
  }

  /// The shared providers answer false instead of throwing.
  static Future<void> _must(Future<bool> f, String? Function() why) async {
    if (!await f) throw ApiException(statusCode: 0, message: why() ?? 'ds_error_body'.tr);
  }

  List<AdmRequest> _all(BuildContext context) {
    final tp = context.watch<TeacherTransfersProvider>();
    final dp = context.watch<TeacherDeviceRequestsProvider>();
    return [
      ...?_lists[AdmRequestKind.account],
      if (!AppConfig.disableList.contains('profile.enrollment_request'))
        for (final t in tp.items)
          AdmRequest(
            kind: AdmRequestKind.transfer,
            id: t.paymentId,
            title: '${t.studentName}، ${t.courseName}',
            subtitle: _join([
              t.senderName.isEmpty ? _method(t.method) : 'ad6_from'.tr.replaceAll('{method}', _method(t.method)).replaceAll('{name}', t.senderName),
              t.transferReference,
            ]),
            at: t.submittedAt.toUtc(),
            amount: _money(t.amount, t.currency),
            facts: [
              ('a2k_tr_course'.tr, t.courseName),
              ('plan_label'.tr, t.plan == null ? '' : PlanKeys.titleKey(t.plan!).tr),
              ('payment_method_title'.tr, _method(t.method)),
              ('reference_number'.tr, t.transferReference ?? ''),
            ],
            receipt: t.proofImageUrl,
            amountMatches: t.fees != null && (t.fees!.total - t.amount).abs() < .01,
            approveLabel: 'a2k_tr_approve'.tr,
            approve: () async {
              await _must(tp.approve(t.paymentId), () => tp.errorMessage);
              tp.removeItem(t.paymentId);
            },
            reject: (r) async {
              await _must(tp.reject(t.paymentId, r), () => tp.errorMessage);
              tp.removeItem(t.paymentId);
            },
          ),
      ...?_lists[AdmRequestKind.subscription],
      ...?_lists[AdmRequestKind.points],
      for (final d in dp.items)
        AdmRequest(
          kind: AdmRequestKind.device,
          id: d.id,
          title: d.studentName,
          subtitle: _join(['ad6_wants_device'.tr.replaceAll('{x}', d.newDeviceName ?? '—'), d.courseName]),
          at: _date(d.createdAt),
          facts: [
            ('ad6_new_device'.tr, d.newDeviceName ?? ''),
            ('a2k_tr_course'.tr, d.courseName ?? ''),
            ('ad6_phone'.tr, phoneText(d.studentPhone ?? '')),
          ],
          approveLabel: 'ad6_approve_replace'.tr,
          approve: () async {
            await _must(dp.approve(d.id), () => dp.errorMessage);
            dp.removeItem(d.id);
          },
          reject: (r) async {
            await _must(dp.reject(d.id, r), () => dp.errorMessage);
            dp.removeItem(d.id);
          },
        ),
      ...?_lists[AdmRequestKind.certificate],
      ...?_lists[AdmRequestKind.course],
      ...?_lists[AdmRequestKind.package],
      ...?_lists[AdmRequestKind.center],
      ...?_lists[AdmRequestKind.parentLink],
    ];
  }

  Future<void> _full(BuildContext context, AdmRequestKind k) async {
    final Widget page = switch (k) {
      AdmRequestKind.account => const AdminPendingAccountsPage(),
      AdmRequestKind.transfer => const TeacherTransfersScreen(),
      AdmRequestKind.subscription => const AdminSubscriptionsPage(),
      AdmRequestKind.points => const AdminPointsPage(),
      AdmRequestKind.device => const AdminDeviceRequestsPage(),
      AdmRequestKind.certificate => const AdminCertificateQueuePage(),
      AdmRequestKind.parentLink => const AdminParentRequestsPage(),
      AdmRequestKind.course => const AdminPublishQueuePage(),
      AdmRequestKind.package => const PackageReviewQueuePage(),
      AdmRequestKind.center => const CenterLinksAdminPage(),
    };
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) unawaited(_load());
  }

  /// True when the server took the decision: the request leaves the list and the badges follow.
  Future<bool> _decide(BuildContext context, AdmRequest r, bool approve) async {
    var reason = '';
    if (!approve) {
      final got = await showSupReason(
        context,
        title: 'ad6_reject_request'.tr,
        line: 'ad6_reject_request_d'.tr,
        confirmLabel: 'a2k_tr_reject_send'.tr,
        reasons: r.isMoney
            ? ['transfer_reason_unclear_receipt'.tr, 'transfer_reason_amount_mismatch'.tr, 'transfer_reason_invalid_details'.tr]
            : const [],
        radio: r.isMoney,
        framed: true,
        hint: 'ad6_reason_hint'.tr,
      );
      if (got == null || got.trim().isEmpty) return false;
      reason = got.trim();
    }
    String? why;
    try {
      approve ? await r.approve!() : await r.reject!(reason);
    } catch (e) {
      why = ApiException.from(e).message;
    }
    final ok = why == null;
    if (ok) unawaited(AttentionService.instance.refresh());
    showAppNotice(ok ? (approve ? 'request_approved'.tr : 'request_rejected'.tr) : why, error: !ok);
    if (ok && mounted) {
      setState(() {
        _lists[r.kind] = [for (final x in _lists[r.kind] ?? const <AdmRequest>[]) if (x.id != r.id) x];
        if (_sel == r.key) _sel = null;
      });
    }
    return ok;
  }

  void _open(AdmRequest r, DateTime now, bool split) {
    if (split) {
      setState(() => _sel = r.key);
      return;
    }
    admPushPane<void>(
      context,
      title: admRequestKindLabel(r.kind),
      builder: (ctx) => AdmRequestPane(
        request: r,
        now: now,
        onFull: () => _full(ctx, r.kind),
        onDecide: (approve) async {
          if (await _decide(ctx, r, approve) && ctx.mounted) await Navigator.of(ctx).maybePop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    final all = _all(context);
    final counts = <AdmRequestKind, int>{for (final k in AdmRequestKind.values) k: all.where((r) => r.kind == k).length};
    final words = _q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final shown = [
      for (final r in all)
        if ((_kind == null || r.kind == _kind) && words.every('${r.title} ${r.subtitle} ${r.id}'.toLowerCase().contains)) r,
    ]..sort((a, b) {
        final x = a.at ?? now, y = b.at ?? now;
        return _oldestFirst ? x.compareTo(y) : y.compareTo(x);
      });
    final old = all.where((r) => r.isOld(now)).length;
    final week = _hub?.figure('decisions_week'), answer = _hub?.figure('answer_minutes');
    final sel = _sel == '' ? null : shown.where((r) => r.key == _sel).firstOrNull ?? shown.firstOrNull;

    void pick(AdmRequestKind? k) => setState(() {
          _kind = _kind == k ? null : k;
          _sel = null;
        });

    Widget list(bool split) => AdmListCard(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              AppChip(label: 'a1_all'.tr, count: all.length, icon: Icons.inbox_rounded, selected: _kind == null, onTap: () => pick(null)),
              for (final k in AdmRequestKind.values)
                if (counts[k]! > 0 || k == _kind) ...[
                  AppSpace.gapXs,
                  AppChip(label: admRequestKindLabel(k), count: counts[k], icon: admRequestKindIcon(k), selected: _kind == k, onTap: () => pick(k)),
                ],
            ]),
          ),
          AdmToolbar(
            search: AppSearchField(hint: 'a1_inbox_search'.tr, onChanged: (v) => setState(() => _q = v)),
            trailing: [
              AppChip(
                label: _oldestFirst ? 'a1_oldest_first'.tr : 'a1_newest_first'.tr,
                icon: Icons.swap_vert_rounded,
                onTap: () => setState(() => _oldestFirst = !_oldestFirst),
              ),
            ],
          ),
          if (_loading && all.isEmpty)
            const AppListSkeleton()
          else if (shown.isEmpty)
            AppEmpty(icon: Icons.check_rounded, title: 'a1_inbox_empty'.tr, message: 'a1_inbox_empty_d'.tr)
          else
            for (final r in shown)
              AdmRequestRow(
                key: ValueKey('inbox.${r.key}'),
                request: r,
                now: now,
                selected: split && r.key == sel?.key,
                onTap: () => _open(r, now, split),
              ),
        ]);

    final head = all.isEmpty && !_loading
        ? 'a1_home_clear'.tr
        : countText(all.length,
            ar1: 'طلب واحد ينتظر قرارك',
            ar2: 'طلبان ينتظران قرارك',
            arFew: '{n} طلبات تنتظر قرارك',
            arMany: '{n} طلبًا ينتظر قرارك',
            en1: 'One request waits for your decision',
            en: '{n} requests wait for your decision');
    return SupPage(
      role: admRole(context),
      showBack: !widget.tab,
      title: 'a1_group_approvals'.tr,
      kicker: 'a1_group_approvals'.tr,
      headline: old == 0 ? head : '$head${'ad6_old_tail'.tr.replaceAll('{n}', appNumber(old))}',
      line: 'a1_hub_approvals_line'.tr,
      onRefresh: () => Future.wait([_load(), ?widget.onRefresh?.call()]),
      helpPageId: 'admin.users',
      ride: true,
      stats: [
        AppHeroStat(value: appNumber(all.length), label: 'a1_waiting_decision'.tr),
        AppHeroStat(value: appNumber(old), label: 'a1_older_3d'.tr),
        if (week != null) AppHeroStat(value: appNumber(week), label: 'ad6_decisions_week'.tr),
        if (answer != null) AppHeroStat(value: admDuration(answer), label: 'ad6_answer_time'.tr),
      ],
      width: AppWidth.full,
      body: AdmSplit(
        children: (context, split) => [
          list(split),
          if (widget.services.isNotEmpty)
            AdmServiceGrid(
              title: 'ad6_queue_pages'.tr,
              services: widget.services,
              searchHint: 'ad6_search_in'.tr.replaceAll('{x}', 'a1_group_approvals'.tr),
            ),
        ],
        pane: sel == null
            ? null
            : AdmRequestPane(
                key: ValueKey('inbox.pane.${sel.key}'),
                request: sel,
                now: now,
                onClose: () => setState(() => _sel = ''),
                onFull: () => _full(context, sel.kind),
                onDecide: (approve) => _decide(context, sel, approve),
              ),
      ),
    );
  }
}
