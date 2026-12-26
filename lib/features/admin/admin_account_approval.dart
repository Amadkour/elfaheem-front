// lib/features/admin/admin_account_approval.dart
//
// Registration modes (D-1121) in the admin screens: new accounts waiting for a platform admin's approval.
//   • AdminPendingAccountsPage — the queue (waiting / turned down), filter by role, approve / reject with a reason
//   • PendingAccountCard — one account from plain values (what the layout harness tests)
//   • PendingAccountsBanner — "3 accounts waiting for approval" on the users page, from the `admin.users` attention
//     count; hidden at 0
//   • approvalStatus / decideAccount — the user detail sheet's badge and buttons
//
//   GET  /api/v1/admin/accounts/pending?status=pending|rejected&role=   {items, total, ready}
//   POST /api/v1/admin/users/{id}/approve · /reject {reason?}
//
// An account of a "pay, then approval" role that has not paid yet is listed with "Has not paid the fee yet" and
// is not counted in the badge; the page reloads on the `attention_changed` event of its tab (a new sign-up, another
// admin's decision), never on a timer.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;
import 'package:flutter_education_app/utils/live_events.dart';

import '../org/org_v3.dart' show orgCall, orgParseUtc;
import 'admin_common.dart' show asMapList, t;
import 'admin_labels.dart' show disposeAfterRoute;
import 'admin_users_page.dart' show showAdminUserDetail;
import 'adm_hub.dart';
import 'adm_kit.dart';
import 'approvals/admin_request.dart' show admAgeText;
import 'cfg_common.dart' show cfgErrorState;

String _fee(dynamic amount, String currency) {
  final v = amount is num ? amount : num.tryParse('$amount') ?? 0;
  return appMoney(v, currencySymbolFor(currency), decimals: v == v.roundToDouble() ? 0 : 2);
}

const _pendingPath = '/api/v1/admin/accounts/pending';

String _roleLabel(String role) => switch (role) {
      'parent' => t('ولي أمر', 'Parent'),
      'student' => t('طالب', 'Student'),
      _ => t('معلم', 'Teacher'),
    };

/// `pending` · `rejected` · null (approved, or never asked) for a user row of the admin users list.
String? approvalStatus(Map<String, dynamic> user) {
  if (user['approval_required'] != true || user['approved_at'] != null) return null;
  return user['rejected_at'] != null ? 'rejected' : 'pending';
}

/// Approve, or reject after asking for an optional reason the account sees. True when the server took it.
Future<bool> decideAccount(BuildContext context, int userId, String name, bool approve) async {
  String reason = '';
  if (!approve) {
    final note = TextEditingController();
    final ok = await showAppSheet<bool>(
        context,
        (ctx) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.lg),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppSheetHeader(t('رفض حساب $name', 'Reject $name')),
                AppField(
                    key: const ValueKey('pending_accounts.reason'),
                    controller: note,
                    label: t('السبب (اختياري) — يراه صاحب الحساب', 'Reason (optional) — the account sees it'),
                    maxLines: 3),
                AppSpace.gapSm,
                AppButton.danger(
                    label: t('رفض الحساب', 'Reject the account'),
                    icon: Icons.person_off_rounded,
                    onPressed: () => Navigator.pop(ctx, true)),
              ]),
            ));
    reason = note.text.trim();
    disposeAfterRoute([note]);
    if (ok != true) return false;
  }
  final r = await orgCall(
      () => ApiClient().post('/api/v1/admin/users/$userId/${approve ? 'approve' : 'reject'}',
          body: approve ? const {} : {'reason': reason}),
      ok: approve ? t('تمت الموافقة على الحساب', 'Account approved') : t('تم رفض الحساب', 'Account rejected'));
  if (r.ok) unawaited(AttentionService.instance.refresh());
  return r.ok;
}

// ═════════════════════════════════════════════════════════════════════════════
//  The queue
// ═════════════════════════════════════════════════════════════════════════════

class AdminPendingAccountsPage extends StatefulWidget {
  const AdminPendingAccountsPage({super.key});

  @override
  State<AdminPendingAccountsPage> createState() => _AdminPendingAccountsPageState();
}

class _AdminPendingAccountsPageState extends State<AdminPendingAccountsPage> {
  String _status = 'pending';
  String _role = '';
  List<Map<String, dynamic>>? _items;
  int _total = 0;

  /// The whole queue by role, counted by the server (null on an older server: the loaded page is counted instead).
  Map<String, int>? _byRole;
  String? _error;

  /// Turned down this month (optional, see adm_hub.dart).
  int? _rejected;
  final _busy = <int>{};
  StreamSubscription<LiveEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = LiveEvents.instance.listen({LiveEvents.attentionChanged}, (e) {
      if (e.data['tab'] == AttentionTabs.adminUsers) _load(keep: true);
    });
    _load();
    AdmHubData.fetch('approvals').then((d) {
      if (mounted && d != null) setState(() => _rejected = d.figure('accounts_rejected_month')?.toInt());
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load({bool keep = false}) async {
    if (!keep) {
      setState(() {
        _items = null;
        _error = null;
      });
    }
    final r = await orgCall(
        () => ApiClient().get(_pendingPath,
            queryParams: {'status': _status, if (_role.isNotEmpty) 'role': _role, 'size': 100}),
        quiet: true);
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _items = asMapList(r.map['items']);
        _total = (r.map['total'] as num?)?.toInt() ?? _items!.length;
        final br = r.map['by_role'];
        _byRole = br is Map ? {for (final e in br.entries) '${e.key}': (e.value as num?)?.toInt() ?? 0} : null;
        _error = null;
      } else if (_items == null) {
        _error = r.error?.message;
      }
    });
  }

  Future<void> _decide(Map<String, dynamic> u, bool approve) async {
    final id = (u['id'] as num).toInt();
    setState(() => _busy.add(id));
    final ok = await decideAccount(context, id, '${u['name'] ?? ''}', approve);
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (ok) _load(keep: true);
  }

  @override
  Widget build(BuildContext context) {
    final statuses = {'pending': t('بانتظار الموافقة', 'Waiting'), 'rejected': t('مرفوضة', 'Rejected')};
    final roles = {'': t('كل الأدوار', 'All roles'), 'teacher': t('معلمون', 'Teachers'), 'parent': t('أولياء أمور', 'Parents'), 'student': t('طلاب', 'Students')};
    return AdmPage(
      kicker: t('حسابات تنتظر الموافقة', 'Accounts waiting for approval'),
      title: t('حسابات تنتظر الموافقة', 'Accounts waiting for approval'),
      icon: Icons.how_to_reg_rounded,
      // redesign A1 (AdmApprovals accounts): how many wait, as the hero's headline
      headline: _items == null
          ? t('حسابات تنتظر الموافقة', 'Accounts waiting for approval')
          : countText(_queueTotal,
              ar0: 'لا حسابات تنتظرك', ar1: 'حساب جديد واحد ينتظرك', ar2: 'حسابان جديدان ينتظرانك', arFew: '{n} حسابات جديدة تنتظرك', arMany: '{n} حسابًا جديدًا ينتظرك',
              en0: 'No account waits for you', en1: 'One new account waits for you', en: '{n} new accounts wait for you'),
      subtitle: t('معلمون وأولياء أمور سجّلوا وينتظرون موافقة الإدارة قبل أن يبدؤوا.',
          'Teachers and parents who signed up and wait for the admins before they start.'),
      onRefresh: () => _load(keep: _items != null),
      // the hero's figures: the server's counts of the whole queue (by_role), the loaded page on an older server
      stats: _items == null
          ? const []
          : [
              AppHeroStat(value: appNumber(_queueTotal), label: statuses[_status]!),
              AppHeroStat(value: appNumber(_count('teacher')), label: t('معلمون', 'Teachers')),
              AppHeroStat(value: appNumber(_count('parent')), label: t('أولياء أمور', 'Parents')),
              if (_rejected != null)
                AppHeroStat(value: appNumber(_rejected!), label: t('مرفوضة هذا الشهر', 'Rejected this month'))
              else
                AppHeroStat(value: appNumber(_count('student')), label: t('طلاب', 'Students')),
            ],
      width: AppWidth.full,
      ride: true,
      body: AdmSplit(
        children: (context, _) => [
          AdmListCard(children: [
            Wrap(
              spacing: AppSpace.md,
              runSpacing: AppSpace.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppTabs(
                  hug: true,
                  items: [
                    for (final f in statuses.entries)
                      AppTabItem(f.key == _status && _items != null && _queueTotal > 0 ? '${f.value} ${appNumber(_queueTotal)}' : f.value),
                  ],
                  index: statuses.keys.toList().indexOf(_status),
                  onChanged: (i) {
                    _status = statuses.keys.elementAt(i);
                    _load();
                  },
                ),
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  for (final f in roles.entries)
                    AppChoiceChip(
                        key: ValueKey('pending_accounts.role.${f.key}'),
                        label: f.value,
                        selected: _role == f.key,
                        onTap: () {
                          _role = f.key;
                          _load();
                        }),
                ]),
              ],
            ),
            if (_status == 'pending')
              AdmNoticeBanner(
                icon: Icons.help_outline_rounded,
                text: t('الحسابات التي نظامها «ادفع ثم انتظر الموافقة» ولم تدفع بعد تظهر هنا، لكنها لا تُحسب في العدّاد.',
                    'Accounts on "pay, then wait for approval" that have not paid yet are listed here but not counted in the badge.'),
              ),
            if (_items == null)
              (_error != null ? cfgErrorState(_error, onRetry: _load) : const AppListSkeleton())
            else if (_items!.isEmpty)
              AppEmpty(
                  icon: Icons.how_to_reg_rounded,
                  title: _status == 'pending' ? t('لا حسابات تنتظر الموافقة', 'No accounts waiting') : t('لا حسابات مرفوضة', 'No rejected accounts'),
                  message: t('تظهر هنا الحسابات الجديدة للأدوار التي تحتاج موافقة الإدارة.',
                      'New accounts of the roles that need an admin\'s approval show here.'))
            else
              LayoutBuilder(builder: (context, box) {
                // three cards a row on a wide page, two on a tablet, one on a phone
                final per = box.maxWidth >= AppWidth.reading.max ? 3 : (box.maxWidth >= AppWidth.form.max ? 2 : 1);
                const gap = AdmSplit.gap;
                return Column(children: [
                  for (var i = 0; i < _items!.length; i += per) ...[
                    if (i > 0) const SizedBox(height: gap),
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (var j = i; j < i + per; j++) ...[
                          if (j > i) const SizedBox(width: gap),
                          Expanded(child: j < _items!.length ? _card(_items![j]) : const SizedBox.shrink()),
                        ],
                      ]),
                    ),
                  ],
                ]);
              }),
          ]),
        ],
      ),
    );
  }

  int _count(String role) =>
      _byRole?[role] ?? (_items ?? const []).where((u) => '${u['role']}' == role).length;

  /// The queue's size for the hero: the server's count over every role, not the filtered list's.
  int get _queueTotal => _byRole == null ? _total : _byRole!.values.fold(0, (a, b) => a + b);

  Widget _card(Map<String, dynamic> u) {
    final id = (u['id'] as num).toInt();
    return PendingAccountCard(
      user: u,
      busy: _busy.contains(id),
      onApprove: () => _decide(u, true),
      onReject: u['rejected_at'] == null ? () => _decide(u, false) : null,
      onOpen: () => showAdminUserDetail(context, userId: id, role: '${u['role'] ?? 'student'}'),
      fill: true,
    );
  }
}

/// One account of the queue: name, role, contact, when it signed up, the fee state, the reason it was turned down.
class PendingAccountCard extends StatelessWidget {
  final Map<String, dynamic> user;
  final bool busy;
  final VoidCallback onApprove;

  /// null: already rejected (it can still be approved).
  final VoidCallback? onReject;

  const PendingAccountCard({super.key, required this.user, required this.onApprove, this.onReject, this.busy = false, this.fill = false, this.onOpen});

  /// The account's profile; null: no eye button.
  final VoidCallback? onOpen;

  /// In a grid row of a bounded height: the buttons sit at the card's foot, level with the row's other cards.
  final bool fill;

  static int? _n(dynamic v) => v is num ? v.toInt() : null;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = '${user['role'] ?? ''}';
    final feeDue = user['fee_due'] == true;
    final paid = user['account_fee_paid_at'] != null;
    final rejected = user['rejected_at'] != null;
    final reason = '${user['rejection_reason'] ?? ''}'.trim();
    final created = orgParseUtc(user['created_at']);
    final contact = [user['gmail'], phoneText('${user['phone'] ?? ''}')].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
    final name = '${user['name'] ?? '#${user['id']}'}';
    final currency = '${user['fee_currency'] ?? ''}';
    final paidAmount = user['fee_paid_amount'] as num?;
    final docs = _n(user['documents_count']), need = _n(user['documents_required']), kids = _n(user['children_count']);
    final wait = created == null ? '' : admAgeText(created, DateTime.now().toUtc());
    return Container(
      key: ValueKey('pending_accounts.${user['id']}'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: AdmPersonCell(
              name: name,
              line: wait.isEmpty ? null : t('سجّل $wait', 'Signed up $wait'),
              url: user['image_url'] as String?,
              seed: _n(user['id']) ?? 0,
              size: AppDashSize.ringSm,
            ),
          ),
          AppSpace.gapXs,
          AppStatusBadge(label: _roleLabel(role), tone: role == 'teacher' ? AppTone.brand : AppTone.info, dense: true),
        ]),
        if (contact.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Text(appDigits(contact), maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(context)),
        ],
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (rejected) AppStatusBadge(label: t('مرفوض', 'Rejected'), tone: AppTone.danger, dense: true),
          if (feeDue)
            AppStatusBadge(
                key: const ValueKey('pending_accounts.fee_due'),
                label: t('لم يدفع الرسوم بعد، ${_fee(user['fee_amount'], currency)}', 'Has not paid the fee yet, ${_fee(user['fee_amount'], currency)}'),
                tone: AppTone.warning,
                dense: true)
          else if (paid)
            AppStatusBadge(
                label: paidAmount == null ? t('دفع الرسوم', 'Fee paid') : t('دفع ${_fee(paidAmount, currency)}', 'Paid ${_fee(paidAmount, currency)}'),
                tone: AppTone.success,
                dense: true)
          else if (user['fee_exempt'] == true)
            AppStatusBadge(label: t('معفى من الرسوم', 'No fee'), dense: true),
          if (docs != null)
            AppStatusBadge(
                label: need != null && docs < need
                    ? t('${appNumber(docs)} من ${appNumber(need)} مستندات', '$docs of $need documents')
                    : countText(docs,
                        ar0: 'بلا مستندات', ar1: 'مستند واحد', ar2: 'مستندان', arFew: '{n} مستندات', arMany: '{n} مستندًا', en0: 'No documents', en1: '1 document', en: '{n} documents'),
                dense: true),
          if (kids != null)
            AppStatusBadge(
                label: countText(kids, ar0: 'بلا أبناء', ar1: 'ابن واحد', ar2: 'ابنان', arFew: '{n} أبناء', arMany: '{n} ابنًا', en0: 'No children', en1: '1 child', en: '{n} children'),
                dense: true),
        ]),
        if (rejected && reason.isNotEmpty) ...[
          AppSpace.gapSm,
          AdmNoticeBanner(icon: Icons.info_outline_rounded, text: reason, tone: c.kit.error),
        ],
        if (fill) const Spacer(),
        AppSpace.gapSm,
        Row(children: [
          Expanded(
            child: AppButton.primary(
                key: const ValueKey('pending_accounts.approve'),
                expand: true,
                size: AppButtonSize.sm,
                label: rejected ? t('وافق الآن', 'Approve now') : t('موافقة', 'Approve'),
                icon: Icons.check_rounded,
                onPressed: busy ? null : onApprove),
          ),
          if (onReject != null) ...[
            AppSpace.gapXs,
            AppButton.danger(
                key: const ValueKey('pending_accounts.reject'),
                dangerOutline: true,
                size: AppButtonSize.sm,
                label: t('رفض', 'Reject'),
                onPressed: busy ? null : onReject),
          ],
          if (onOpen != null) AdmSquare(icon: Icons.visibility_outlined, label: t('ملف الحساب', 'The account'), onTap: onOpen),
        ]),
      ]),
    );
  }
}

/// "3 accounts waiting for approval · Review" above the users list; nothing at 0.
class PendingAccountsBanner extends StatelessWidget {
  const PendingAccountsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AttentionService.instance,
      builder: (context, _) {
        final n = AttentionService.instance.count(AttentionTabs.adminUsers);
        if (n <= 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: PendingAccountsBannerView(
            count: n,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const AdminPendingAccountsPage())),
          ),
        );
      },
    );
  }
}

class PendingAccountsBannerView extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const PendingAccountsBannerView({super.key, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppActionCard(
      key: const ValueKey('pending_accounts.banner'),
      icon: Icons.how_to_reg_rounded,
      title: countText(count,
          ar1: 'حساب جديد ينتظر موافقتك', ar2: 'حسابان جديدان ينتظران موافقتك', arFew: '{n} حسابات جديدة تنتظر موافقتك',
          arMany: '{n} حساباً جديداً ينتظر موافقتك', en1: '1 new account waiting for your approval',
          en: '{n} new accounts waiting for your approval'),
      subtitle: t('راجع وافق أو ارفض', 'Review: approve or reject'),
      color: c.warning,
      onTap: onTap,
    );
  }
}
