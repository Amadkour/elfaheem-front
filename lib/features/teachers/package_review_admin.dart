// lib/features/teachers/package_review_admin.dart — the package review queue, for a super admin or an admin whose role
// holds `packages.review` (approvals/packages_right.dart; the approvals inbox has the same queue as a tab) (V5 T5; plan decisions
// 11 – 13: packages are reviewed by super admins only, an approved package's edit waits while the approved copy stays
// live).
//
//   GET  /api/v1/admin/packages/review?status=pending|approved|rejected&page=   {items, total, page, size, has_more,
//                                                                               review_on}
//   POST /api/v1/admin/packages/{id}/approve {review_submitted_at?}   409 not_pending · 409 package_locked {fields}
//                                                     · 409 changed_since_review (the teacher edited it since the
//                                                     queue was read: the opened package reloads)
//   POST /api/v1/admin/packages/{id}/reject {reason, review_submitted_at?}  3 – 500 characters (400 reason_required)
//   GET  /api/v1/packages/{id}                        one package (a notification for a package past page 1, and
//                                                     the reload after changed_since_review)
//
//   PackageReviewPage    the queue: three status tabs, "Load more", a banner while the review is switched off
//   PackageReviewCard    one package in the queue (plain values): new or changes, its teacher, when it was sent
//   PackageReviewDetail  the opened package (plain values): a new one in full; a change as live vs proposed, side by
//                        side on a wide window and stacked on a phone; Approve / Reject with a reason
//   PackageReviewItem    one queue row (the package's view + kind + live)
//
// Entries: the admin services hub (super admin) and the teacher review page's hero.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorDetail;
import 'package:flutter_education_app/core/plural.dart' as plural;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/adm_kit.dart' show admRole;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/approvals/packages_right.dart';
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

export 'package:flutter_education_app/features/teachers/teachers_models.dart' show PackageOutlineItem, packageOutlineFromJson;

const List<String> kPackageReviewStatuses = ['pending', 'approved', 'rejected'];

/// The reason's limits (the server's rule).
const int kPackageRejectMin = 3, kPackageRejectMax = 500;

String? packageRejectReasonError(String reason) {
  final r = reason.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).join(' ');
  if (r.length < kPackageRejectMin) return t('اكتب السبب (3 أحرف على الأقل) ليعرف المعلم ما يعدّله', 'Write the reason (3 characters at least) so the teacher knows what to change');
  if (r.length > kPackageRejectMax) return t('السبب أطول من 500 حرف', 'The reason is longer than 500 characters');
  return null;
}

String packageReviewStatusLabel(String s) => switch (s) {
      'approved' => t('معتمدة', 'Approved'),
      'rejected' => t('مرفوضة', 'Rejected'),
      _ => t('بانتظار المراجعة', 'Waiting'),
    };

// ── model ────────────────────────────────────────────────────────────────────
// PackageOutlineItem / packageOutlineFromJson live in teachers_models.dart (the teacher's wizard reads them too).

/// One row of the review queue: the package's view, `kind` (new | changes | null), the live value of every waiting
/// field, and the review fields.
class PackageReviewItem {
  const PackageReviewItem({
    required this.package,
    this.kind,
    this.reviewStatus,
    this.reviewReason,
    this.submittedAt,
    this.submittedAtRaw,
    this.decidedAt,
    this.coverUrl,
    this.durationWeeks,
    this.outline = const [],
    this.pending = const {},
    this.live = const {},
  });

  factory PackageReviewItem.fromJson(Object? raw) {
    final j = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    Map<String, dynamic> map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
    String? str(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
    return PackageReviewItem(
      package: TeacherPackage.fromJson(j),
      kind: str(j['kind']),
      reviewStatus: str(j['review_status']),
      reviewReason: str(j['review_reason']),
      submittedAt: teachersParseUtc(j['review_submitted_at']),
      submittedAtRaw: str(j['review_submitted_at']),
      decidedAt: teachersParseUtc(j['review_decided_at']),
      coverUrl: str(j['cover_url']),
      durationWeeks: j['duration_weeks'] is num ? (j['duration_weeks'] as num).toInt() : int.tryParse('${j['duration_weeks'] ?? ''}'),
      outline: packageOutlineFromJson(j['outline']),
      pending: map(j['pending_changes']),
      live: map(j['live']),
    );
  }

  final TeacherPackage package;

  /// new | changes | null (already decided).
  final String? kind;
  final String? reviewStatus, reviewReason;
  final DateTime? submittedAt, decidedAt;

  /// `review_submitted_at` exactly as the server sent it: echoed with a decision so the server can tell the admin
  /// decided on what the teacher sent (409 `changed_since_review` otherwise).
  final String? submittedAtRaw;
  final String? coverUrl;
  final int? durationWeeks;
  final List<PackageOutlineItem> outline;

  /// {field: proposed value} of an approved package's waiting edit, and {field: live value}.
  final Map<String, dynamic> pending, live;

  bool get isChanges => kind == 'changes';
  bool get waiting => kind != null;
}

class PackageReviewPage {
  const PackageReviewPage({required this.items, this.total = 0, this.page = 1, this.hasMore = false, this.reviewOn = true});

  factory PackageReviewPage.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    return PackageReviewPage(
      items: [if (j['items'] is List) for (final e in j['items'] as List) PackageReviewItem.fromJson(e)],
      total: j['total'] is num ? (j['total'] as num).toInt() : 0,
      page: j['page'] is num ? (j['page'] as num).toInt() : 1,
      hasMore: j['has_more'] == true,
      reviewOn: j['review_on'] != false,
    );
  }

  final List<PackageReviewItem> items;
  final int total, page;
  final bool hasMore, reviewOn;
}

class PackageReviewApi {
  PackageReviewApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<PackageReviewPage> queue({String status = 'pending', int page = 1}) async =>
      PackageReviewPage.fromJson(await _api.get('/api/v1/admin/packages/review', queryParams: {'status': status, 'page': page}));

  Future<PackageReviewItem> approve(int id, {String? submittedAt}) async => PackageReviewItem.fromJson(await _api.post(
      '/api/v1/admin/packages/$id/approve',
      body: {'review_submitted_at': ?submittedAt}));

  Future<PackageReviewItem> reject(int id, String reason, {String? submittedAt}) async => PackageReviewItem.fromJson(await _api.post(
      '/api/v1/admin/packages/$id/reject',
      body: {'reason': reason.trim(), 'review_submitted_at': ?submittedAt}));

  /// One package as a review row (the super admin's view of GET /packages/{id} carries the review fields).
  Future<PackageReviewItem> item(int id) async => PackageReviewItem.fromJson(await _api.get('/api/v1/packages/$id'));
}

// ── the field labels and values of a change ──────────────────────────────────

String packageFieldLabel(String f) => switch (f) {
      'subject' => t('التخصص', 'Specialty'),
      'title' => t('العنوان', 'Title'),
      'description' => t('الوصف', 'Description'),
      'goal' => t('الهدف', 'Goal'),
      'level' => t('المستوى', 'Level'),
      'delivery' => t('طريقة الحضور', 'Delivery'),
      'location' => t('المكان', 'Place'),
      'sessions_count' => t('عدد الحصص', 'Classes'),
      'session_minutes' => t('مدة الحصة', 'Class length'),
      'schedule' => t('الجدول', 'Schedule'),
      'start_date' => t('تاريخ البداية', 'Start date'),
      'max_students' => t('عدد المقاعد', 'Seats'),
      'overbook' => t('عند الاكتمال', 'When full'),
      'overbook_limit' => t('حد الزيادة', 'Extra seats'),
      'price' => t('السعر', 'Price'),
      'currency' => t('العملة', 'Currency'),
      'discount_percent' => t('الخصم', 'Discount'),
      'duration_weeks' => t('المدة بالأسابيع', 'Length in weeks'),
      'outline' => t('المنهج', 'Outline'),
      'cover_url' => t('الغلاف', 'Cover'),
      'area_id' => t('المنطقة', 'Area'),
      'arrange_with_student' => t('الموعد بالاتفاق مع الطالب', 'Time agreed with the student'),
      'show_phone' => t('إظهار رقم الهاتف', 'Show the phone number'),
      _ => f,
    };

String weeksText(int n) =>
    plural.countText(n, ar1: 'أسبوع واحد', ar2: 'أسبوعان', arFew: '{n} أسابيع', arMany: '{n} أسبوعاً', en1: '1 week', en: '{n} weeks');

/// One field's value in the reader's words ("—" when empty); a price is printed in [currency].
String packageFieldValue(String f, Object? v, {int sessions = 0, String currency = ''}) {
  if (v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty)) return '—';
  int? n() => v is num ? v.toInt() : int.tryParse('$v');
  switch (f) {
    case 'subject':
      return teacherSubjectLabel('$v');
    case 'level':
      return packageLevelLabel('$v');
    case 'delivery':
      return packageDeliveryLabel('$v');
    case 'overbook':
      return packageOverbookLabel('$v');
    case 'sessions_count':
      return n() == null ? '$v' : sessionsText(n()!);
    case 'session_minutes':
      return n() == null ? '$v' : minutesText(n()!);
    case 'max_students':
      return n() == null ? '$v' : studentsText(n()!);
    case 'duration_weeks':
      return n() == null ? '$v' : weeksText(n()!);
    case 'price':
      final price = v is num ? v.toDouble() : double.tryParse('$v');
      return price == null ? '$v' : packagePriceLabel(price, currency);
    case 'discount_percent':
      final pct = v is num ? v : num.tryParse('$v');
      if (pct == null) return '$v';
      return '${pct == pct.roundToDouble() ? pct.toInt() : pct}%';
    case 'start_date':
      final d = parseYmd(v);
      return d == null ? '$v' : packageDayLabel(d);
    case 'schedule':
      return v is Map ? (packageScheduleText(Map<String, dynamic>.from(v), sessions) ?? t('بالاتفاق مع المعلم', 'Agreed with the teacher')) : '$v';
    case 'outline':
      final items = packageOutlineFromJson(v);
      return [
        for (final (i, o) in items.indexed) '${i + 1}. ${o.title}${o.points.isEmpty ? '' : '\n   ${o.points.join(t('، ', ', '))}'}',
      ].join('\n');
    case 'cover_url':
      return t('صورة غلاف', 'A cover image');
    default:
      return v is bool ? (v ? t('نعم', 'Yes') : t('لا', 'No')) : '$v';
  }
}

// ── the page ─────────────────────────────────────────────────────────────────

class PackageReviewQueuePage extends StatefulWidget {
  const PackageReviewQueuePage({super.key, this.api, this.openId});

  final PackageReviewApi? api;

  /// A package to open as soon as it is in the list (a notification tap).
  final int? openId;

  @override
  State<PackageReviewQueuePage> createState() => _PackageReviewQueuePageState();
}

class _PackageReviewQueuePageState extends State<PackageReviewQueuePage> {
  late final PackageReviewApi _api = widget.api ?? PackageReviewApi();
  int _tab = 0;
  final List<PackageReviewItem> _items = [];
  int _page = 1, _total = 0;
  bool _loading = true, _more = false, _hasMore = false, _reviewOn = true;
  String? _error;
  late int? _openId = widget.openId;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load({bool next = false}) async {
    final status = kPackageReviewStatuses[_tab];
    final page = next ? _page + 1 : 1;
    setState(() {
      if (next) {
        _more = true;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      final r = await _api.queue(status: status, page: page);
      if (!mounted || status != kPackageReviewStatuses[_tab]) return;
      setState(() {
        if (!next) _items.clear();
        _items.addAll(r.items);
        _page = page;
        _total = r.total;
        _hasMore = r.hasMore;
        _reviewOn = r.reviewOn;
        _loading = false;
        _more = false;
      });
      final want = _openId;
      if (want != null) {
        _openId = null;
        final hit = _items.where((x) => x.package.id == want).firstOrNull;
        if (hit != null) {
          unawaited(_open(hit));
        } else {
          // past page 1 (or another tab): the package itself is read
          unawaited(_api.item(want).then((it) {
            if (mounted && it.package.id == want) unawaited(_open(it));
          }).catchError((Object e) {
            showAppNotice(teachersErrorText(e), error: true);
          }));
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _more = false;
        if (next) {
          showAppNotice(teachersErrorText(e), error: true);
        } else {
          _error = teachersErrorText(e);
        }
      });
    }
  }

  Future<void> _open(PackageReviewItem it) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      settings: RouteSettings(name: '/admin/packages/review/${it.package.id}'),
      builder: (_) => _PackageReviewDetailPage(item: it, api: _api),
    ));
    if (changed == true && mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final Widget list;
    if (_loading && _items.isEmpty) {
      list = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (_error != null) {
      list = AppErrorState(message: _error, onRetry: _load);
    } else if (_items.isEmpty) {
      list = AppEmpty(
        icon: Icons.inventory_2_outlined,
        title: _tab == 0 ? t('لا باقات تنتظر المراجعة', 'No package waits for review') : t('لا باقات هنا', 'No packages here'),
        message: _tab == 0
            ? t('تظهر هنا كل باقة جديدة يرسلها معلم، وكل تعديل على باقة معتمدة.', 'Every new package a teacher sends, and every edit of an approved one, shows here.')
            : t('جرّب حالة أخرى.', 'Try another status.'),
      );
    } else {
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final it in _items) ...[
          PackageReviewCard(item: it, onTap: () => _open(it)),
          const SizedBox(height: AppSpace.sm),
        ],
        if (_hasMore)
          AppButton.secondary(
            key: const ValueKey('package.review.more'),
            label: t('المزيد', 'Load more'),
            busy: _more,
            onPressed: _more ? null : () => _load(next: true),
          ),
      ]);
    }
    final pending = _tab == 0 && !_loading && _error == null ? _total : null;
    return SupPage(
      role: admRole(context),
      title: t('مراجعة الباقات', 'Package review'),
      kicker: t('مراجعة الباقات', 'Package review'),
      headline: pending == null
          ? t('باقات المعلمين قبل ما يراها الطلاب', 'Teacher packages before students see them')
          : plural.countText(pending,
              ar0: 'لا توجد باقات تنتظر المراجعة',
              ar1: 'باقة واحدة تنتظر المراجعة',
              ar2: 'باقتان تنتظران المراجعة',
              arFew: '{n} باقات تنتظر المراجعة',
              arMany: '{n} باقة تنتظر المراجعة',
              en0: 'No package waits for review',
              en1: 'One package waits for review',
              en: '{n} packages wait for review'),
      line: t('الباقة الجديدة تُنشر عند اعتمادها، وتعديل الباقة المعتمدة ينتظر هنا وتبقى النسخة المعتمدة ظاهرة.',
          'A new package is published when approved; an approved package\'s edit waits here while the approved copy stays live.'),
      width: AppWidth.content,
      onRefresh: _load,
      helpPageId: 'admin.teacher_documents',
      stats: [if (pending != null) AppHeroStat(value: '$pending', label: t('بانتظار المراجعة', 'Waiting for review'))],
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        AppTabs(
          key: const ValueKey('package.review.tabs'),
          items: [for (final s in kPackageReviewStatuses) AppTabItem(packageReviewStatusLabel(s))],
          index: _tab,
          onChanged: (i) {
            setState(() => _tab = i);
            unawaited(_load());
          },
        ),
        const SizedBox(height: AppSpace.sm),
        if (!_reviewOn) ...[
          AppBanner(
            key: const ValueKey('package.review.off'),
            icon: Icons.info_outline_rounded,
            color: context.colors.warning,
            text: t('مراجعة الباقات متوقفة الآن: تُنشر الباقات دون مراجعة.', 'Package review is switched off: packages are published without a review.'),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        list,
      ]),
    );
  }
}

class PackageReviewCard extends StatelessWidget {
  const PackageReviewCard({super.key, required this.item, this.onTap});

  final PackageReviewItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = item.package;
    final teacher = p.teacher?.name ?? '';
    final (String label, AppTone tone) = switch (item.kind) {
      'new' => (t('باقة جديدة', 'New package'), AppTone.info),
      'changes' => (t('تعديل', 'Changes'), AppTone.warning),
      _ => (packageReviewStatusLabel(item.reviewStatus ?? 'approved'), item.reviewStatus == 'rejected' ? AppTone.danger : AppTone.success),
    };
    final when = item.waiting ? item.submittedAt : item.decidedAt;
    return AppCard(
      key: ValueKey('package.review.${p.id}'),
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppIconBox(icon: teacherSubjectIcon(p.subject)),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            TitleWithStatus(
              title: UserText(block: false, p.title.isEmpty ? '—' : p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
              status: AppStatusBadge(label: label, tone: tone, dense: true),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(
              [
                if (teacher.isNotEmpty) teacher,
                if (p.isLinked && (p.course?.name ?? '').isNotEmpty) p.course!.name,
                ...packageSubjectParts(p, level: false),
                if (when != null) AppTime.date(when).replaceAll(' ', ' '),
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.textMedium),
            ),
            if (item.isChanges && item.pending.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(
                '${t('تغيّر', 'Changed')}: ${teachersJoin(item.pending.keys.map(packageFieldLabel))}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.textMedium),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _PackageReviewDetailPage extends StatefulWidget {
  const _PackageReviewDetailPage({required this.item, required this.api});

  final PackageReviewItem item;
  final PackageReviewApi api;

  @override
  State<_PackageReviewDetailPage> createState() => _PackageReviewDetailPageState();
}

class _PackageReviewDetailPageState extends State<_PackageReviewDetailPage> {
  late PackageReviewItem _item = widget.item;
  bool _busy = false;
  String? _error;

  /// Reads the package again (after `changed_since_review`): the admin then decides on what the teacher sent.
  Future<void> _reload() async {
    try {
      final r = await widget.api.item(_item.package.id);
      if (mounted && r.package.id == _item.package.id) setState(() => _item = r);
    } catch (e) {
      if (mounted) showAppNotice(teachersErrorText(e), error: true);
    }
  }

  Future<void> _approve() async {
    final it = _item;
    final ok = await appConfirm(context,
        message: it.isChanges
            ? t('اعتماد التعديلات؟ تظهر للطلاب فوراً ويصل المعلمَ إشعار.', 'Approve the changes? Students see them at once and the teacher is notified.')
            : t('اعتماد «${it.package.title}»؟ تُنشر للطلاب ويصل المعلمَ إشعار.', 'Approve "${it.package.title}"? It is published to students and the teacher is notified.'),
        confirmLabel: t('اعتمد', 'Approve'));
    if (!ok || !mounted) return;
    await _decide(() => widget.api.approve(it.package.id, submittedAt: it.submittedAtRaw), t('اعتُمدت', 'Approved'));
  }

  Future<void> _reject() async {
    final reason = await showAppSheet<String>(
      context,
      (ctx) => AppSheetContent(
        title: _item.isChanges ? t('رفض التعديلات', 'Reject the changes') : t('رفض الباقة', 'Reject the package'),
        icon: DirIcons.undo,
        tone: AppTone.danger,
        children: const [PackageRejectForm()],
      ),
    );
    if (reason == null || !mounted) return;
    final it = _item;
    await _decide(() => widget.api.reject(it.package.id, reason, submittedAt: it.submittedAtRaw), t('أُعيدت للمعلم مع السبب', 'Sent back to the teacher with the reason'));
  }

  Future<void> _decide(Future<Object?> Function() fn, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await fn();
      if (!mounted) return;
      showAppNotice(done);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final code = teachersErrorCode(e);
      var text = teachersErrorText(e);
      if (code == 'package_locked' && e is ApiException) {
        final f = apiErrorDetail(e)['fields'];
        if (f is List && f.isNotEmpty) text = '$text (${teachersJoin(f.map((x) => packageFieldLabel('$x')))})';
      }
      setState(() {
        _busy = false;
        _error = text;
      });
      if (code == 'not_pending') Navigator.of(context).pop(true); // another super admin decided it
      showAppNotice(text, error: true);
      if (code == 'changed_since_review') unawaited(_reload());
    }
  }

  @override
  Widget build(BuildContext context) {
    final it = _item;
    final can = canReviewPackages(context);
    return SupPage(
      role: admRole(context),
      width: AppWidth.content,
      title: it.package.title.isEmpty ? t('باقة', 'Package') : it.package.title,
      kicker: t('مراجعة الباقات', 'Package review'),
      headline: it.package.title.isEmpty ? t('باقة', 'Package') : it.package.title,
      line: it.isChanges ? t('تعديل على باقة معتمدة', 'An edit of an approved package') : packageReviewStatusLabel(it.reviewStatus ?? 'pending'),
      body: SafeArea(
        child: PackageReviewDetail(
          item: it,
          busy: _busy,
          error: _error,
          onApprove: it.waiting && can ? _approve : null,
          onReject: it.waiting && can ? _reject : null,
        ),
      ),
    );
  }
}

/// The opened package from plain values: a new package in full, or a change as live vs proposed; the decisions.
class PackageReviewDetail extends StatelessWidget {
  const PackageReviewDetail({super.key, required this.item, this.onApprove, this.onReject, this.busy = false, this.error});

  final PackageReviewItem item;
  final VoidCallback? onApprove, onReject;
  final bool busy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final it = item;
    final p = it.package;
    return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
      AppCard(
        highlight: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if ((it.coverUrl ?? '').isNotEmpty) ...[
            ClipRRect(
              borderRadius: AppRadius.cardAll,
              child: AspectRatio(aspectRatio: 16 / 9, child: AppNetworkImage(url: it.coverUrl!, fit: BoxFit.cover)),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          TitleWithStatus(
            title: UserText(block: false, p.title.isEmpty ? '—' : p.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
            status: AppStatusBadge(
              label: it.isChanges ? t('تعديل', 'Changes') : packageReviewStatusLabel(it.reviewStatus ?? 'pending'),
              tone: it.isChanges ? AppTone.warning : (it.reviewStatus == 'rejected' ? AppTone.danger : AppTone.info),
              dense: true,
            ),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text([if ((p.teacher?.name ?? '').isNotEmpty) p.teacher!.name, if (p.isLinked && (p.course?.name ?? '').isNotEmpty) p.course!.name, ...packageSubjectParts(p, level: false)].join(' · '),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          if ((it.reviewReason ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            AppBanner(icon: Icons.feedback_outlined, color: c.danger, text: '${t('سبب الرفض', 'The reason given')}: ${it.reviewReason}'),
          ],
        ]),
      ),
      if (it.isChanges && it.pending.isNotEmpty)
        AppSection(
          title: t('الحالي والمقترح', 'Live and proposed'),
          subtitle: t('تبقى النسخة الحالية ظاهرة للطلاب حتى تعتمد التعديل.', 'The live copy stays on show until you approve the edit.'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final f in it.pending.keys) ...[
              PackageChangeRow(
                key: ValueKey('package.review.change.$f'),
                field: f,
                live: it.live[f],
                proposed: it.pending[f],
                sessions: p.sessionsCount,
                currency: p.currency,
                proposedCurrency: '${it.pending['currency'] ?? p.currency}',
                liveCurrency: '${it.live['currency'] ?? p.currency}',
              ),
              const SizedBox(height: AppSpace.xs),
            ],
          ]),
        )
      else ...[
        AppSection(
          title: t('عن الباقة', 'About the package'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppInfoRow(Icons.event_repeat_rounded, '${sessionsText(p.sessionsCount)} · ${minutesText(p.sessionMinutes)}'),
            if (it.durationWeeks != null) AppInfoRow(Icons.date_range_rounded, weeksText(it.durationWeeks!)),
            if (!p.isLinked) AppInfoRow(Icons.signal_cellular_alt_rounded, packageLevelLabel(p.level)),
            AppInfoRow(Icons.place_outlined, [packageHowLabel(p), if ((p.location ?? '').isNotEmpty) p.location!].join(' · ')),
            if (p.startDate != null) AppInfoRow(Icons.event_rounded, packageStartsText(p.startDate!)),
            if (packageScheduleText(p.schedule, p.sessionsCount) != null) AppInfoRow(Icons.schedule_rounded, packageScheduleText(p.schedule, p.sessionsCount)!),
            AppInfoRow(Icons.event_seat_outlined, studentsText(p.maxStudents)),
            AppInfoRow(Icons.payments_outlined, p.isFree ? t('مجانية', 'Free') : packagePriceLabel(p.finalPrice, p.currency)),
            if (p.description.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              UserText(p.description.trim(), style: AppType.body(context).copyWith(color: c.textDark)),
            ],
            if (p.goal.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              UserText('${t('الهدف', 'Goal')}: ${p.goal.trim()}', style: AppType.body(context).copyWith(color: c.textMedium)),
            ],
          ]),
        ),
        if (it.outline.isNotEmpty)
          AppSection(
            title: t('المنهج', 'Outline'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, o) in it.outline.indexed) ...[
                UserText('${i + 1}. ${o.title}', style: AppType.row(context).copyWith(color: c.textDark)),
                for (final pt in o.points)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: AppSpace.md, top: AppSpace.xxs),
                    child: UserText('• $pt', style: AppType.body(context).copyWith(color: c.textMedium)),
                  ),
                const SizedBox(height: AppSpace.xs),
              ],
            ]),
          ),
      ],
      if (error != null) ...[
        const SizedBox(height: AppSpace.sm),
        AppBanner(key: const ValueKey('package.review.error'), icon: Icons.error_outline_rounded, color: c.danger, text: error!),
      ],
      const SizedBox(height: AppSpace.md),
      if (onApprove != null || onReject != null)
        AppButtonRow(
          primary: AppButton.primary(
            key: const ValueKey('package.review.approve'),
            label: it.isChanges ? t('اعتمد التعديل', 'Approve the edit') : t('اعتمد وانشر', 'Approve and publish'),
            icon: Icons.verified_rounded,
            busy: busy,
            onPressed: busy ? null : onApprove,
          ),
          secondary: [
            AppButton.danger(
              key: const ValueKey('package.review.reject'),
              label: t('ارفض مع السبب', 'Reject with a reason'),
              icon: DirIcons.undo,
              onPressed: busy ? null : onReject,
            ),
          ],
        ),
      const SizedBox(height: AppSpace.lg),
    ]);
  }
}

/// One changed field: the live value and the proposed one, side by side when there is room, else stacked.
class PackageChangeRow extends StatelessWidget {
  const PackageChangeRow({
    super.key,
    required this.field,
    this.live,
    this.proposed,
    this.sessions = 0,
    this.currency = '',
    this.liveCurrency,
    this.proposedCurrency,
  });

  final String field;
  final Object? live, proposed;
  final int sessions;

  /// The package's currency; a change of currency itself prints each side's price in that side's currency.
  final String currency;
  final String? liveCurrency, proposedCurrency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget side(String label, Object? v, bool isNew) {
      final cur = (isNew ? proposedCurrency : liveCurrency) ?? currency;
      final cover = field == 'cover_url' && v is String && v.isNotEmpty;
      return Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: isNew ? c.kit.ok.tint : c.inputBg,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: isNew ? c.kit.ok.color : c.divider, width: AppBorder.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: AppType.label(context).copyWith(color: isNew ? c.kit.ok.ink : c.textMedium, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpace.xxs),
          if (cover)
            ClipRRect(
              borderRadius: AppRadius.cardAll,
              child: AspectRatio(aspectRatio: 16 / 9, child: AppNetworkImage(url: v, fit: BoxFit.cover)),
            )
          else
            UserText(packageFieldValue(field, v, sessions: sessions, currency: cur), style: AppType.body(context).copyWith(color: c.textDark)),
        ]),
      );
    }

    final now = side(t('الحالي', 'Live'), live, false);
    final next = side(t('المقترح', 'Proposed'), proposed, true);
    return Semantics(
      container: true,
      label: packageFieldLabel(field),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(packageFieldLabel(field), style: AppType.row(context).copyWith(color: c.textDark)),
          const SizedBox(height: AppSpace.xs),
          LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 480
                ? IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: now),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(child: next),
                    ]),
                  )
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [now, const SizedBox(height: AppSpace.xs), next]),
          ),
        ]),
      ),
    );
  }
}

class PackageRejectForm extends StatefulWidget {
  const PackageRejectForm({super.key});

  @override
  State<PackageRejectForm> createState() => _PackageRejectFormState();
}

class _PackageRejectFormState extends State<PackageRejectForm> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _send() {
    final e = packageRejectReasonError(_reason.text);
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    Navigator.of(context).pop(_reason.text.trim());
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppField(
          key: const ValueKey('package.reject.reason'),
          controller: _reason,
          label: t('السبب (يراه المعلم)', 'The reason (the teacher sees it)'),
          hint: t('مثال: وصف الباقة لا يذكر المستوى المطلوب', 'e.g. The description does not say which level it is for'),
          maxLines: 4,
          maxLength: kPackageRejectMax,
          required: true,
          errorText: _error,
        ),
        const SizedBox(height: AppSpace.md),
        AppButtonRow(
          primary: AppButton.danger(key: const ValueKey('package.reject.send'), label: t('ارفض', 'Reject'), onPressed: _send),
          secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())],
        ),
        const SizedBox(height: AppSpace.md),
      ]);
}
