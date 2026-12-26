// lib/features/teachers/teacher_review_admin.dart — ADMIN / SUPER ADMIN: the teacher review queue (CONTRACT.md §1;
// D-1623, D-1624).
//
//   GET  /api/v1/admin/teachers?status&subject&page            the queue (status tabs, subject filter, "Load more")
//   GET  /api/v1/admin/teachers/{uid}/documents/{id}/url       a 60 s signed link (audited), read into memory and
//                                                              shown in the in-app viewer (admin_doc_viewer.dart, V5)
//   POST /api/v1/admin/teachers/{uid}/approve {specialties}    V5: the specialties to verify, ticked in a sheet
//   POST /api/v1/admin/teachers/{uid}/reject {reason}          a required reason (≤ 500), shown to the teacher
//   GET  /api/v1/admin/teachers/{uid}/history                  V5: the review timeline on the opened profile
//   GET  /api/v1/admin/packages/refunds-due                    the last tab: paid package money with no seat (D-1640)
//   POST /api/v1/admin/packages/refunds-due/{id}/done          asks first; 409 `not_due` drops the row too
//
//   TeacherReviewPage    the queue
//   TeacherReviewCard    one profile in the queue (plain values)
//   TeacherReviewDetail  the opened profile with its documents, badges, what is owed, the timeline and the two
//                        decisions (plain values)
//   TeacherApproveForm   which applied specialties to verify (each gets its badge); TeacherHistoryTimeline
//   PackageRefundsList   the refunds-due tab's body; PackageRefundCard one payment (plain values)
//
// Entry: the admin services hub, beside the older Quran teachers page (kill switch `teacher_onboarding`). A super
// admin also gets Package review and Specialties on this page's hero (package_review_admin.dart,
// teacher_specialties_admin.dart).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart' as plural;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t, isSuperNow;
import 'package:flutter_education_app/features/teachers/admin_doc_viewer.dart' show openTeacherDocViewer;
import 'package:flutter_education_app/features/teachers/package_review_admin.dart' show PackageReviewQueuePage;
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' show TeacherDocRow, TeacherMissingDocsBanner, teacherDocTitle;
import 'package:flutter_education_app/features/teachers/teacher_specialties_admin.dart' show TeacherSpecialtiesPage;
import 'package:provider/provider.dart' show ProviderNotFoundException;
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_education_app/features/admin/adm_kit.dart' show admRole;
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_g.dart' show AdmAvatar;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo, mdText;

const List<String> kTeacherReviewStatuses = ['pending', 'approved', 'rejected', 'draft'];

/// The reason's longest length (the server's rule).
const int kTeacherRejectMax = 500;

/// The reject sheet's check (null = fine).
String? teacherRejectReasonError(String reason) {
  final r = reason.trim();
  if (r.length < 5) return t('اكتب السبب ليعرف المعلم ما يعدّله (5 أحرف على الأقل)', 'Write the reason so the teacher knows what to change (at least 5 characters)');
  if (r.length > kTeacherRejectMax) return t('السبب أطول من 500 حرف', 'The reason is longer than 500 characters');
  return null;
}

class TeacherReviewPage extends StatefulWidget {
  const TeacherReviewPage({super.key, this.api});

  final TeachersApi? api;

  @override
  State<TeacherReviewPage> createState() => _TeacherReviewPageState();
}

class _TeacherReviewPageState extends State<TeacherReviewPage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  int _tab = 0;
  String? _subject;
  final List<TeacherProfile> _items = [];
  int _page = 1, _total = 0;
  bool _loading = true, _more = false;
  String? _error;
  // the refunds-due tab (D-1640)
  List<PackageRefundDue>? _refunds;
  String? _refundsError;
  int? _refunding;
  // the subject filter's choices: the catalogue (an admin-added specialty too), the built-in four until it loads
  List<TeacherSpecialty> _specs = teacherDefaultSpecialties();

  bool get _onRefunds => _tab == kTeacherReviewStatuses.length;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_api.specialties().then((r) {
      if (mounted && r.isNotEmpty) setState(() => _specs = r);
    }).catchError((_) {}));
  }

  Future<void> _loadRefunds() async {
    setState(() {
      _refunds = null;
      _refundsError = null;
    });
    try {
      final r = await _api.refundsDue();
      if (mounted) setState(() => _refunds = r);
    } catch (e) {
      if (mounted) setState(() => _refundsError = teachersErrorText(e));
    }
  }

  Future<void> _markRefunded(PackageRefundDue r) async {
    final amount = packagePriceLabel(r.amount, r.currency);
    final ok = await appConfirm(context,
        message: t('رجّعت $amount لـ ${r.studentName} عند مزوّد الدفع؟ بنشيل الدفعة من القائمة ونسجّل إنها رجعت.',
            'Did you refund $amount to ${r.studentName} at the payment provider? The payment leaves the list and this is logged.'),
        confirmLabel: t('رجع المبلغ', 'Mark refunded'));
    if (!ok || !mounted) return;
    setState(() => _refunding = r.paymentId);
    try {
      await _api.refundDone(r.paymentId);
      if (!mounted) return;
      setState(() {
        _refunds?.removeWhere((x) => x.paymentId == r.paymentId);
        _refunding = null;
      });
      showAppNotice(t('سجّلنا إن المبلغ رجع', 'The refund is recorded'));
    } catch (e) {
      if (!mounted) return;
      final gone = teachersErrorCode(e) == 'not_due'; // another admin did it already
      setState(() {
        if (gone) _refunds?.removeWhere((x) => x.paymentId == r.paymentId);
        _refunding = null;
      });
      showAppNotice(teachersErrorText(e), error: !gone);
    }
  }

  Future<void> _load({bool next = false}) async {
    if (_onRefunds) return _loadRefunds();
    final status = kTeacherReviewStatuses[_tab], subject = _subject;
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
      final r = await _api.reviewQueue(status: status, subject: subject, page: page);
      if (!mounted || _onRefunds || status != kTeacherReviewStatuses[_tab] || subject != _subject) return;
      setState(() {
        if (!next) _items.clear();
        _items.addAll(r.items);
        _page = page;
        _total = r.total;
        _loading = false;
        _more = false;
      });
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

  Future<void> _open(TeacherProfile p) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      settings: RouteSettings(name: '/admin/teachers/${p.userId}'),
      builder: (_) => _ReviewDetailPage(profile: p, api: _api),
    ));
    if (changed == true && mounted) unawaited(_load());
  }

  /// The average wait of the loaded waiting profiles, in whole days; null off the waiting tab or without dates.
  int? _waitDays() {
    if (_tab != 0) return null;
    final now = DateTime.now().toUtc();
    final waits = [for (final p in _items) if (p.submittedAt != null) now.difference(p.submittedAt!.toUtc()).inHours];
    if (waits.isEmpty) return null;
    return (waits.reduce((a, b) => a + b) / waits.length / Duration.hoursPerDay).round();
  }

  @override
  Widget build(BuildContext context) {
    final filters = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppTabs(
        key: const ValueKey('teacher.review.tabs'),
        items: [
          for (final s in kTeacherReviewStatuses) AppTabItem(teacherStatusLabel(s)),
          AppTabItem(t('مبالغ لازم ترجع', 'Refunds due')),
        ],
        index: _tab,
        onChanged: (i) {
          setState(() => _tab = i);
          unawaited(_load());
        },
      ),
      const SizedBox(height: AppSpace.sm),
      if (!_onRefunds) AppDropdown<String>(
        key: const ValueKey('teacher.review.subject'),
        decoration: InputDecoration(labelText: t('المادة', 'Subject')),
        value: _subject ?? '',
        items: [
          DropdownMenuItem(value: '', child: Text(t('كل المواد', 'Every subject'), overflow: TextOverflow.ellipsis)),
          for (final s in teacherReviewSubjectChoices(_specs, selected: _subject))
            DropdownMenuItem(value: s, child: Text(teacherSubjectLabel(s), overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) {
          setState(() => _subject = (v ?? '').isEmpty ? null : v);
          unawaited(_load());
        },
      ),
      const SizedBox(height: AppSpace.md),
    ]);
    final Widget list;
    if (_onRefunds) {
      list = _refundsError != null
          ? AppErrorState(message: _refundsError, onRetry: _loadRefunds)
          : PackageRefundsList(items: _refunds, busyId: _refunding, onDone: _markRefunded);
    } else if (_loading && _items.isEmpty) {
      list = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (_error != null) {
      list = AppErrorState(message: _error, onRetry: _load);
    } else if (_items.isEmpty) {
      list = AppEmpty(
        icon: Icons.fact_check_outlined,
        title: t('لا ملفات هنا', 'No profiles here'),
        message: t('جرّب حالة أو مادة أخرى.', 'Try another status or subject.'),
        actionLabel: t('كل المواد', 'Every subject'),
        onAction: () {
          setState(() => _subject = null);
          unawaited(_load());
        },
      );
    } else {
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, p) in _items.indexed) ...[
          TeacherReviewCard(
            profile: p,
            queue: _tab == 0,
            oldest: _tab == 0 && i == 0 && _items.length > 1,
            onTap: () => _open(p),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        if (_items.length < _total)
          AppButton.secondary(
            key: const ValueKey('teacher.review.more'),
            label: t('المزيد', 'Load more'),
            busy: _more,
            onPressed: _more ? null : () => _load(next: true),
          ),
      ]);
    }
    // redesign A1 (AdmTeachers review): the role's hero with how many profiles wait, the status tabs on it
    final pending = _tab == 0 && !_loading && _error == null ? _total : null;
    var superAdmin = false;
    try {
      superAdmin = isSuperNow(context);
    } on ProviderNotFoundException {
      superAdmin = false;
    }
    return SupPage(
      role: admRole(context),
      // packages are reviewed by super admins only, and only they edit the specialties (plan decision 13)
      actions: [
        if (superAdmin && !packagesOff())
          SupHeroButton(
            key: const ValueKey('teacher.review.packages'),
            label: t('مراجعة الباقات', 'Package review'),
            icon: Icons.inventory_2_outlined,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/admin/packages/review'),
              builder: (_) => const PackageReviewQueuePage(),
            )),
          ),
        if (superAdmin)
          SupHeroButton(
            key: const ValueKey('teacher.review.specialties'),
            label: t('التخصصات والمستندات', 'Specialties and documents'),
            icon: Icons.category_outlined,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/admin/teachers/specialties'),
              builder: (_) => const TeacherSpecialtiesPage(),
            )),
          ),
      ],
      title: t('مراجعة المعلمين', 'Teacher review'),
      kicker: t('مراجعة المعلمين', 'Teacher review'),
      headline: pending == null
          ? t('ملفات المعلمين قبل ما تظهر للطلاب', 'Teacher profiles before students see them')
          : plural.countText(pending,
              ar0: 'لا توجد ملفات تنتظر المراجعة',
              ar1: 'ملف واحد ينتظر المراجعة',
              ar2: 'ملفين تنتظر المراجعة',
              arFew: '{n} ملفات تنتظر المراجعة',
              arMany: '{n} ملف ينتظر المراجعة',
              en0: 'No profile waits for review',
              en1: 'One profile waits for review',
              en: '{n} profiles wait for review'),
      line: t('اقرأ الملف، افتح المستندات، واعتمد أو ارفض مع سبب واضح يوصل للمعلم.',
          'Read the profile, open the documents, and approve or reject with a clear reason the teacher receives.'),
      width: AppWidth.content,
      onRefresh: _load,
      helpPageId: 'admin.teacher_documents',
      stats: [
        if (pending != null) AppHeroStat(value: '$pending', label: t('بانتظار المراجعة', 'Waiting for review')),
        if (pending != null && _waitDays() != null)
          AppHeroStat(value: plural.daysText(_waitDays()!), label: 'a2g_avg_wait'.tr),
        if (_refunds != null) AppHeroStat(value: '${_refunds!.length}', label: t('مبالغ لازم ترجع', 'Refunds due')),
      ],
      body: ListView(padding: SupPage.bodyPadding(context), children: [filters, list]),
    );
  }
}

class TeacherReviewCard extends StatelessWidget {
  const TeacherReviewCard({super.key, required this.profile, this.onTap, this.oldest = false, this.queue = false});

  final TeacherProfile profile;
  final VoidCallback? onTap;

  /// The first of the waiting queue (oldest first): the reference's "Oldest" badge.
  final bool oldest;

  /// On the waiting tab: the end badge says whether the documents are complete instead of the status.
  final bool queue;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = profile;
    final missing = p.documentsMissing.length;
    // redesign A2 (AdmTeachers review queue): the accent initial, the name, "subject, submitted 5 days ago", and at the
    // end Oldest / Complete / N missing on the waiting tab, the status on the others
    final Widget badge = !queue
        ? AppStatusBadge(label: teacherStatusLabel(p.status), tone: teacherStatusTone(p.status), dense: true)
        : oldest
            ? AppStatusBadge(label: 'a2g_oldest'.tr, tone: AppTone.danger, dense: true)
            : missing > 0
                ? AppStatusBadge(label: mdText('a2g_missing', {'n': '$missing'}), tone: AppTone.warning, dense: true)
                : AppStatusBadge(label: 'a2g_complete'.tr, tone: AppTone.success, dense: true);
    final submitted = p.submittedAt;
    return AppCard(
      key: ValueKey('teacher.review.${p.userId}'),
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdmAvatar(name: p.name, url: p.avatarUrl, seed: p.userId),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            // the name and, at the line's trailing edge, the badge (inside the column, so the badges below keep the
            // column's whole width on a phone)
            TitleWithStatus(
              title: UserText(block: false, p.name.isEmpty ? '—' : p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
              status: badge,
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(
              [
                if (p.subjects.isNotEmpty) teacherSubjectLabel(p.subjects.first),
                if (submitted != null) mdText('a2g_submitted', {'d': mdAgo(submitted.toUtc())}),
                if (p.documents.isNotEmpty) countText(p.documents.length),
              ].join(t('، ', ', ')),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.textMedium),
            ),
            if (p.subjects.length > 1) ...[
              const SizedBox(height: AppSpace.xs),
              TeacherSubjectBadges(subjects: p.subjects),
            ],
            if (p.verified.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              TeacherVerifiedBadges(badges: p.verified),
            ],
          ]),
        ),
      ]),
    );
  }

  static String countText(int n) => plural.countText(n,
      ar1: 'مستند واحد', ar2: 'مستندان', arFew: '{n} مستندات', arMany: '{n} مستنداً', en1: '1 document', en: '{n} documents');
}

/// The refunds-due tab's body: a skeleton while [items] is null, the calm empty state, or one card per payment.
class PackageRefundsList extends StatelessWidget {
  const PackageRefundsList({super.key, required this.items, this.busyId, this.onDone});

  final List<PackageRefundDue>? items;
  final int? busyId;
  final ValueChanged<PackageRefundDue>? onDone;

  @override
  Widget build(BuildContext context) {
    final l = items;
    if (l == null) return const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
    if (l.isEmpty) {
      return AppEmpty(
        icon: Icons.verified_outlined,
        title: t('ما فيه مبالغ تنتظر ترجع', 'No refunds are waiting'),
        message: t('تطلع هنا كل دفعة باقة وصلت وما لها مقعد.', 'A package payment that arrives with no seat to give shows here.'),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in l) ...[
        PackageRefundCard(item: r, busy: busyId == r.paymentId, onDone: onDone == null || busyId != null ? null : () => onDone!(r)),
        const SizedBox(height: AppSpace.sm),
      ],
    ]);
  }
}

class PackageRefundCard extends StatelessWidget {
  const PackageRefundCard({super.key, required this.item, this.busy = false, this.onDone});

  final PackageRefundDue item;
  final bool busy;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = item;
    return AppCard(
      key: ValueKey('package.refund.${r.paymentId}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppAvatar(name: r.studentName.isEmpty ? '?' : r.studentName, size: AppTouch.min),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(r.studentName.isEmpty ? '—' : r.studentName,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
              const SizedBox(height: AppSpace.xxs),
              Text(r.packageTitle.isEmpty ? '—' : r.packageTitle,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text(packagePriceLabel(r.amount, r.currency),
                maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppType.row(context).copyWith(color: c.textDark)),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Text(packageRefundReasonText(r.reason), style: AppType.body(context).copyWith(color: c.textDark)),
        if (r.paidAt != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text('${t('اندفعت', 'Paid')} ${AppTime.dateTime(r.paidAt!)}',
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppButton.tonal(
            key: ValueKey('package.refund.done.${r.paymentId}'),
            label: t('رجع المبلغ', 'Mark refunded'),
            icon: DirIcons.undo,
            size: AppButtonSize.sm,
            busy: busy,
            onPressed: onDone,
          ),
        ),
      ]),
    );
  }
}

class _ReviewDetailPage extends StatefulWidget {
  const _ReviewDetailPage({required this.profile, required this.api});

  final TeacherProfile profile;
  final TeachersApi api;

  @override
  State<_ReviewDetailPage> createState() => _ReviewDetailPageState();
}

class _ReviewDetailPageState extends State<_ReviewDetailPage> {
  late TeacherProfile _p = widget.profile;
  bool _busy = false;
  int? _opening;
  List<TeacherCardEvent>? _history;
  bool _historyFailed = false;
  List<TeacherSpecialty> _specs = const [];

  @override
  void initState() {
    super.initState();
    // the queue row carries the documents (the private view): the profile route only refreshes the rest
    unawaited(widget.api.teacher(_p.userId).then((r) {
      if (mounted && r.userId == _p.userId) {
        setState(() => _p = r.documents.isEmpty && _p.documents.isNotEmpty ? _merge(r) : r);
      }
    }).catchError((_) {}));
    unawaited(_loadHistory());
    unawaited(widget.api.specialties().then((r) {
      if (mounted) setState(() => _specs = r);
    }).catchError((_) {}));
  }

  /// The public route's answer with the queue row's private parts (documents, what is owed).
  TeacherProfile _merge(TeacherProfile r) => TeacherProfile(
        userId: r.userId,
        name: r.name,
        avatarUrl: r.avatarUrl,
        gender: r.gender,
        subjects: r.subjects,
        bio: r.bio,
        qualifications: r.qualifications,
        languages: r.languages,
        yearsExperience: r.yearsExperience,
        goals: r.goals,
        sessionTypes: r.sessionTypes,
        delivery: r.delivery,
        status: r.status,
        rejectionReason: r.rejectionReason,
        submittedAt: r.submittedAt,
        reviewedAt: r.reviewedAt,
        documents: _p.documents,
        rating: r.rating,
        reviewsCount: r.reviewsCount,
        packagesCount: r.packagesCount,
        packages: r.packages,
        reviews: r.reviews,
        verified: r.verified,
        documentsMissing: _p.documentsMissing,
      );

  Future<void> _loadHistory() async {
    setState(() => _historyFailed = false);
    try {
      final h = await widget.api.history(_p.userId);
      if (mounted) setState(() => _history = h);
    } catch (_) {
      if (mounted) setState(() => _historyFailed = true);
    }
  }

  Future<void> _openDoc(TeacherDoc d) async {
    // in the app: the signed link is read into memory and shown (image with zoom, PDF through pdfrx)
    await openTeacherDocViewer(context, api: widget.api, teacherId: _p.userId, docId: d.id, fileName: d.fileName, isPdf: d.isPdf);
  }

  Future<void> _approve() async {
    // the form names each specialty from the catalogue: read it first when it has not come yet (an admin-added
    // specialty then shows its own name and badge); a failed read still opens the form, with the raw keys
    if (_specs.isEmpty) {
      setState(() => _busy = true);
      try {
        final r = await widget.api.specialties();
        if (mounted) _specs = r;
      } catch (_) {}
      if (!mounted) return;
      setState(() => _busy = false);
    }
    final chosen = await showAppSheet<List<String>>(
      context,
      (ctx) => AppSheetContent(
        title: t('اعتماد ${_p.name}', 'Approve ${_p.name}'),
        icon: Icons.verified_rounded,
        tone: AppTone.success,
        children: [TeacherApproveForm(subjects: _p.subjects, specialties: _specs, gender: _p.gender)],
      ),
    );
    if (chosen == null || chosen.isEmpty || !mounted) return;
    await _decide(() => widget.api.approve(_p.userId, specialties: chosen), t('اعتُمد المعلم', 'The teacher is approved'));
  }

  Future<void> _reject() async {
    final reason = await showTeacherRejectSheet(context, name: _p.name);
    if (reason == null || !mounted) return;
    await _decide(() => widget.api.reject(_p.userId, reason), t('أُعيد الملف للمعلم مع السبب', 'The profile went back to the teacher with the reason'));
  }

  Future<void> _decide(Future<void> Function() fn, String done) async {
    setState(() => _busy = true);
    try {
      await fn();
      if (!mounted) return;
      showAppNotice(done);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => SupPage(
        role: admRole(context),
        width: AppWidth.reading,
        title: _p.name.isEmpty ? t('ملف معلم', 'Teacher profile') : _p.name,
        kicker: t('مراجعة المعلمين', 'Teacher review'),
        headline: _p.name.isEmpty ? t('ملف معلم', 'Teacher profile') : _p.name,
        line: teacherStatusLabel(_p.status),
        body: SafeArea(
          child: TeacherReviewDetail(
            profile: _p,
            busy: _busy,
            openingDoc: _opening,
            onOpenDoc: _openDoc,
            // only a profile waiting for review can be approved (a draft was never submitted; a rejected one is
            // re-submitted by the teacher first)
            onApprove: _p.pending ? _approve : null,
            onReject: _p.rejected || _p.status == 'draft' ? null : _reject,
            history: _history,
            historyFailed: _historyFailed,
            onRetryHistory: _loadHistory,
            specialties: _specs,
          ),
        ),
      );
}

class TeacherReviewDetail extends StatelessWidget {
  const TeacherReviewDetail({
    super.key,
    required this.profile,
    this.onOpenDoc,
    this.onApprove,
    this.onReject,
    this.busy = false,
    this.openingDoc,
    this.history,
    this.historyFailed = false,
    this.onRetryHistory,
    this.specialties = const [],
  });

  final TeacherProfile profile;
  final ValueChanged<TeacherDoc>? onOpenDoc;
  final VoidCallback? onApprove, onReject;
  final bool busy;
  final int? openingDoc;

  /// V5: the review timeline (null while it loads) and the catalogue that names each required document.
  final List<TeacherCardEvent>? history;
  final bool historyFailed;
  final VoidCallback? onRetryHistory;
  final List<TeacherSpecialty> specialties;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = profile;
    return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
      AppCard(
        highlight: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            AppAvatar(name: teacherInitialName(p.name), url: p.avatarUrl, size: AppTouch.primary),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                // the status at the name line's trailing edge (a Flexible beside the column split the row in half and
                // left the chip mid-card, D-1650)
                TitleWithStatus(
                  title: UserText(block: false, p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
                  status: AppStatusBadge(label: teacherStatusLabel(p.status), tone: teacherStatusTone(p.status), dense: true),
                ),
                Text(teacherGenderLabel(p.gender), style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.sm),
          TeacherSubjectBadges(subjects: p.subjects),
          if (p.verified.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            TeacherVerifiedBadges(badges: p.verified),
          ],
          if (p.rejected && (p.rejectionReason ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            AppBanner(icon: Icons.feedback_outlined, color: c.danger, text: p.rejectionReason!),
          ],
          if (p.pending && p.documentsMissing.isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            TeacherMissingDocsBanner(missing: p.documentsMissing),
          ],
        ]),
      ),
      AppSection(
        title: teacherG(p.gender, 'عن المعلم', 'عن المعلمة', 'About'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppInfoRow(Icons.workspace_premium_rounded, yearsText(p.yearsExperience)),
          if (p.languages.isNotEmpty) AppInfoRow(Icons.translate_rounded, teachersJoin(p.languages.map(teacherLanguageLabel))),
          if (p.sessionTypes.isNotEmpty || p.delivery.isNotEmpty)
            AppInfoRow(Icons.groups_rounded, [...p.sessionTypes.map(teacherSessionTypeLabel), ...p.delivery.map(packageDeliveryLabel)].join(' · ')),
          const SizedBox(height: AppSpace.xs),
          UserText(p.bio.isEmpty ? '—' : p.bio, style: AppType.body(context).copyWith(color: c.textDark)),
        ]),
      ),
      AppSection(
        title: t('المؤهلات', 'Qualifications'),
        child: UserText(p.qualifications.isEmpty ? '—' : p.qualifications, style: AppType.body(context).copyWith(color: c.textDark)),
      ),
      AppSection(
        title: t('المستندات', 'Documents'),
        subtitle: t('يُفتح كل مستند داخل التطبيق برابط مؤقت، ويُسجَّل فتحه، ولا يُحفظ على الجهاز.',
            'Each document opens inside the app through a short link; the opening is logged and nothing is kept on the device.'),
        child: p.documents.isEmpty
            ? AppEmpty(icon: Icons.description_outlined, title: t('لا مستندات', 'No documents'))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final d in p.documents) ...[
                  TeacherDocRow(
                    doc: d,
                    busy: openingDoc == d.id,
                    label: d.typeId == null ? null : teacherDocTitle(d, specialties),
                    onOpen: onOpenDoc == null ? null : () => onOpenDoc!(d),
                  ),
                  const SizedBox(height: AppSpace.xs),
                ],
              ]),
      ),
      AppSection(
        title: t('سجل المراجعة', 'Review history'),
        child: historyFailed
            ? AppErrorState(message: t('تعذّر تحميل السجل', 'The history could not load'), onRetry: onRetryHistory)
            : history == null
                ? const AppListSkeleton(items: 2, withAvatar: false, padding: EdgeInsets.zero)
                : TeacherHistoryTimeline(events: history!),
      ),
      const SizedBox(height: AppSpace.md),
      if (onApprove != null || onReject != null)
        AppButtonRow(
          primary: AppButton.primary(
            key: const ValueKey('teacher.review.approve'),
            label: t('اعتمد', 'Approve'),
            icon: Icons.verified_rounded,
            busy: busy,
            onPressed: busy ? null : onApprove,
          ),
          secondary: [
            AppButton.danger(
              key: const ValueKey('teacher.review.reject'),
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

/// Asks for the reason (required, ≤ 500). The trimmed reason, or null when cancelled.
Future<String?> showTeacherRejectSheet(BuildContext context, {required String name}) {
  return showAppSheet<String>(
    context,
    (ctx) => AppSheetContent(
      title: t('رفض ملف $name', 'Reject $name\'s profile'),
      icon: DirIcons.undo,
      tone: AppTone.danger,
      children: const [TeacherRejectForm()],
    ),
  );
}

class TeacherRejectForm extends StatefulWidget {
  const TeacherRejectForm({super.key});

  @override
  State<TeacherRejectForm> createState() => _TeacherRejectFormState();
}

class _TeacherRejectFormState extends State<TeacherRejectForm> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _send() {
    final e = teacherRejectReasonError(_reason.text);
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    Navigator.of(context).pop(_reason.text.trim());
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppField(
          key: const ValueKey('teacher.reject.reason'),
          controller: _reason,
          label: t('السبب (يراه المعلم)', 'The reason (the teacher sees it)'),
          hint: t('مثال: صورة الإجازة غير واضحة، أرفق نسخة أوضح', 'e.g. The ijazah photo is not readable; attach a clearer copy'),
          maxLines: 4,
          maxLength: kTeacherRejectMax,
          required: true,
          errorText: _error,
        ),
        const SizedBox(height: AppSpace.md),
        AppButtonRow(
          primary: AppButton.danger(key: const ValueKey('teacher.reject.send'), label: t('ارفض', 'Reject'), onPressed: _send),
          secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())],
        ),
        const SizedBox(height: AppSpace.md),
      ]);
}

// ── V5: approve by specialty, the timeline ───────────────────────────────────

/// Which of the specialties the teacher applied with to verify (all ticked to start; one at least). Each ticked one
/// shows its badge; the others stay on the card without one. Pops the chosen keys.
class TeacherApproveForm extends StatefulWidget {
  const TeacherApproveForm({super.key, required this.subjects, this.specialties = const [], this.gender});

  final List<String> subjects;
  final List<TeacherSpecialty> specialties;
  final String? gender;

  @override
  State<TeacherApproveForm> createState() => _TeacherApproveFormState();
}

class _TeacherApproveFormState extends State<TeacherApproveForm> {
  late final Set<String> _on = {...widget.subjects};

  String _badgeOf(String key) {
    final s = widget.specialties.where((x) => x.key == key).firstOrNull;
    return (s ?? TeacherSpecialty(key: key, nameAr: teacherSubjectLabel(key), nameEn: teacherSubjectLabel(key))).badge;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(
          teacherG(widget.gender, 'اختر التخصصات التي تحققت منها: يحصل كل منها على شارة «موثّق» ويصل المعلمَ إشعار.',
              'اختر التخصصات التي تحققت منها: يحصل كل منها على شارة «موثّق» ويصل المعلمةَ إشعار.',
              'Tick the specialties you checked: each gets a "Verified" badge and the teacher is notified.'),
          style: AppType.body(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.sm),
      for (final k in widget.subjects)
        CheckboxListTile(
          key: ValueKey('teacher.approve.$k'),
          value: _on.contains(k),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(teacherSubjectLabel(k), style: AppType.row(context).copyWith(color: c.textDark)),
          subtitle: Text(_badgeOf(k), style: AppType.meta(context).copyWith(color: c.textMedium)),
          onChanged: (v) => setState(() => v == true ? _on.add(k) : _on.remove(k)),
        ),
      if (_on.isEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text(t('اختر تخصصاً واحداً على الأقل، أو ارفض الملف مع السبب.', 'Tick one specialty at least, or reject the profile with a reason.'),
            style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      const SizedBox(height: AppSpace.md),
      AppButtonRow(
        primary: AppButton.primary(
          key: const ValueKey('teacher.approve.send'),
          label: t('اعتمد', 'Approve'),
          icon: Icons.verified_rounded,
          onPressed: _on.isEmpty && widget.subjects.isNotEmpty ? null : () => Navigator.of(context).pop([for (final k in widget.subjects) if (_on.contains(k)) k]),
        ),
        secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())],
      ),
      const SizedBox(height: AppSpace.md),
    ]);
  }
}

/// The review queue's subject filter: the catalogue's keys in its order (switched-off ones too, a card may still
/// hold one), plus the chosen one when the catalogue does not list it.
List<String> teacherReviewSubjectChoices(List<TeacherSpecialty> specs, {String? selected}) {
  final keys = <String>[
    for (final s in specs.isEmpty ? teacherDefaultSpecialties() : specs) if (s.key.isNotEmpty) s.key,
  ];
  final out = <String>[];
  for (final k in keys) {
    if (!out.contains(k)) out.add(k);
  }
  if (selected != null && selected.isNotEmpty && !out.contains(selected)) out.add(selected);
  return out;
}

String teacherEventText(TeacherCardEvent e) {
  final spec = e.specialty == null ? null : teacherSubjectLabel(e.specialty!);
  return switch (e.toStatus) {
    'pending' => t('أُرسل للمراجعة', 'Sent for review'),
    'approved' => spec == null ? t('اعتُمد الملف', 'Profile approved') : t('وُثّق تخصص $spec', '$spec verified'),
    'rejected' => spec == null ? t('رُفض الملف', 'Profile rejected') : t('لم يُوثَّق تخصص $spec', '$spec not verified'),
    'draft' => t('عاد مسودة', 'Back to draft'),
    _ => teacherStatusLabel(e.toStatus),
  };
}

/// The card's review events, oldest first: what happened, by whom, when, and the reason given.
class TeacherHistoryTimeline extends StatelessWidget {
  const TeacherHistoryTimeline({super.key, required this.events});

  final List<TeacherCardEvent> events;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (events.isEmpty) {
      return Text(t('لا أحداث بعد', 'Nothing has happened yet'), style: AppType.body(context).copyWith(color: c.textMedium));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, e) in events.indexed)
        Semantics(
          container: true,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: AppIconSize.lg,
                child: Column(children: [
                  Icon(
                    switch (e.toStatus) {
                      'approved' => Icons.verified_rounded,
                      'rejected' => Icons.cancel_outlined,
                      _ => Icons.send_rounded,
                    },
                    size: AppIconSize.md,
                    color: switch (e.toStatus) {
                      'approved' => c.success,
                      'rejected' => c.danger,
                      _ => c.primary,
                    },
                  ),
                  if (i < events.length - 1) Expanded(child: Container(width: AppBorder.strong, color: c.divider)),
                ]),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(teacherEventText(e), style: AppType.row(context).copyWith(color: c.textDark)),
                    Text(
                      [
                        if ((e.actorName ?? '').isNotEmpty) e.actorName!,
                        if (e.at != null) AppTime.dateTime(e.at!),
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context).copyWith(color: c.textMedium),
                    ),
                    if ((e.reason ?? '').isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xxs),
                      UserText(e.reason!, style: AppType.body(context).copyWith(color: c.textDark)),
                    ],
                  ]),
                ),
              ),
            ]),
          ),
        ),
    ]);
  }
}
