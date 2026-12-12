// lib/features/auth/account_approval_page.dart
//
// Registration modes (D-1121): a new account whose role the super admin set to "admin approval" (or "pay, then
// approval") waits for a platform admin before using the app. The server answers 403 `account_pending_approval`
// (or `account_rejected`, with the reason) on every route but sign-in / sign-out, /auth/me, the account-fee routes and
// the live event stream; ApiClient opens this page in place of everything. It can only wait, look for contact
// details, or sign out.
//
//   GET /api/v1/auth/me   → account_approval {state: none | pending | rejected, reason?}, account_fee {due}
//
// It reloads when the `account_approval` live event arrives (SSE + silent push, the admin's decision), when the app
// comes back to the front, and on "Check now" — never on a timer. An approved account (or a role switched to a mode
// without approval) goes to its home; an account that still owes the fee goes to the pay page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorText;
import 'package:flutter_education_app/core/live/live_events_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import '../admin/admin_common.dart' show asMap, t;
import '../org/org_v3.dart' show orgCall, orgErrorText, orgParseUtc;
import '../profile/about/about_and_terms_screen.dart' show AboutScreen;
import 'account_fee_page.dart' show AccountFeePage;
import 'auth_provider.dart';
import 'auth_shell.dart';
import 'auth_widgets.dart' show AuthAlert, AuthButton, AuthLink, AuthLinks, IconTextField;

class AccountApprovalPage extends StatefulWidget {
  const AccountApprovalPage({super.key});

  static const route = '/account_approval';

  /// On screen now (a burst of 403s never stacks a second copy).
  static bool isOpen = false;

  @override
  State<AccountApprovalPage> createState() => _AccountApprovalPageState();
}

class _AccountApprovalPageState extends State<AccountApprovalPage> with WidgetsBindingObserver {
  Map<String, dynamic>? _s;
  String? _error;
  bool _checking = false;
  bool _left = false;
  StreamSubscription<LiveEvent>? _sub;

  /// When the account was made and when it was turned down; null while the server does not say.
  DateTime? _signedAt, _decidedAt;
  final _name = TextEditingController(), _phone = TextEditingController();

  @override
  void initState() {
    super.initState();
    AccountApprovalPage.isOpen = true;
    WidgetsBinding.instance.addObserver(this);
    LiveEventsClient.instance.bind();
    _sub = LiveEvents.instance.listen({LiveEvents.accountApproval}, (_) => _load());
    _load();
  }

  @override
  void dispose() {
    AccountApprovalPage.isOpen = false;
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    LiveEventsClient.instance.release();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    if (_left) return;
    setState(() => _checking = true);
    final r = await orgCall(() => ApiClient().get('/api/v1/auth/me'), quiet: true);
    if (!mounted) return;
    setState(() => _checking = false);
    if (!r.ok) return setState(() => _error = orgErrorText(r.error!));
    final me = r.map;
    if (asMap(me['account_fee'])['due'] == true) return _goFee();
    final a = asMap(me['account_approval']);
    final state = '${a['state'] ?? 'none'}';
    if (state != 'pending' && state != 'rejected') return _goHome();
    setState(() {
      _s = a;
      _signedAt = orgParseUtc(a['signed_at'] ?? me['created_at']); // UTC without a suffix
      _decidedAt = orgParseUtc(a['decided_at']);
      _name.text = '${me['name'] ?? ''}';
      _phone.text = '${me['phone'] ?? ''}';
      _error = null;
    });
  }

  void _goHome() {
    if (_left || !mounted) return;
    _left = true;
    final auth = context.read<MyAuthProvider>();
    showAppNotice(t('تمت الموافقة على حسابك — أهلاً بك', 'Your account is approved — welcome'));
    Navigator.of(context).pushNamedAndRemoveUntil(auth.homeRoute, (_) => false);
  }

  void _goFee() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
            builder: (_) => const AccountFeePage(), settings: const RouteSettings(name: AccountFeePage.route)),
        (_) => false);
  }

  Future<void> _signOut() async {
    final auth = context.read<MyAuthProvider>();
    final nav = Navigator.of(context);
    _left = true;
    if (!await auth.logout()) {
      _left = false;                               // kept signed in: unsent offline work the person kept
      return;
    }
    nav.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  /// A server that takes corrected details again says so (`can_resubmit`): the name and the phone, then back to waiting.
  Future<void> _edit() async {
    final sent = await showAppSheet<bool>(
      context,
      (ctx) => ApprovalEditSheet(
        name: _name,
        phone: _phone,
        onSend: () async {
          final r = await orgCall(
              () => ApiClient().post('/api/v1/auth/me/resubmit', body: {
                    'name': _name.text.trim(),
                    if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(), // left out = unchanged
                  }),
              quiet: true);
          if (!r.ok) return apiErrorText(r.error!);
          if (ctx.mounted) Navigator.of(ctx).pop(true);
          return null;
        },
      ),
    );
    if (sent == true && mounted) _load();
  }

  void _contact() =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AboutScreen(canAsk: false)));

  @override
  Widget build(BuildContext context) {
    final rejected = _s?['state'] == 'rejected';
    return PopScope(
      canPop: false,
      child: BasePage(
        child: AuthLayout(
          showBack: false,
          kicker: rejected ? 'sa_appr_kicker_rejected'.tr : 'sa_appr_kicker'.tr,
          heroTitle: rejected ? 'sa_appr_hero_rejected'.tr : 'sa_appr_hero'.tr,
          squiggle: rejected ? 'sa_appr_squiggle_rejected'.tr : 'sa_appr_squiggle'.tr,
          heroSubtitle: 'su_appr_hero_sub'.tr,
          glyph: rejected ? Icons.edit_outlined : Icons.hourglass_empty_rounded,
          glyphTone: rejected ? context.colors.kit.live : null,
          glyphTo: rejected ? Color.lerp(context.colors.kit.live.color, context.colors.kit.live.ink, .35) : null,
          title: rejected ? 'sa_appr_title_rejected'.tr : 'sa_appr_title'.tr,
          subtitle: rejected ? (_s?['can_resubmit'] == true ? 'su_appr_sub_edit' : 'sa_appr_sub_rejected').tr : 'sa_appr_sub'.tr,
          actions: (onHero) => AuthSwitches(onHero: onHero),
          body: (context, wide) => _s == null
              ? (_error != null
                  ? AppErrorState(
                      title: t('تعذّر تحميل حالة حسابك', 'Could not load your account status'),
                      message: _error,
                      onRetry: _load,
                      compact: true)
                  : const AppListSkeleton(items: 2))
              : AccountApprovalView(
                  rejected: rejected,
                  reason: _s!['reason'] as String?,
                  paidFirst: _s!['mode'] == 'paid_approval',
                  checking: _checking,
                  signedAt: _signedAt,
                  decidedAt: _decidedAt,
                  onEdit: rejected && _s!['can_resubmit'] == true ? _edit : null,
                  onCheck: _load,
                  onContact: _contact,
                  onSignOut: _signOut,
                  // the public catalogue route (guest explore) while the account waits
                  onBrowse: () => Navigator.of(context).pushNamed('/explore'),
                ),
        ),
      ),
    );
  }
}

/// The waiting page's content from plain values (what the layout harness tests): the steps as one path (done ·
/// now · soon), ONE button (check now) and two quiet links (contact · sign out). It sits in the auth card.
class AccountApprovalView extends StatelessWidget {
  /// An admin turned the account down ([reason] may say why); otherwise it is waiting.
  final bool rejected;
  final String? reason;

  /// The role's mode is "pay, then approval": the fee is already paid, say so.
  final bool paidFirst;
  final bool checking;
  final VoidCallback onCheck, onContact, onSignOut;

  /// Browse the courses while waiting; null = no link.
  final VoidCallback? onBrowse;

  /// Correct the details and send them again (turned down); null = the server takes no second try, so "contact us" leads.
  final VoidCallback? onEdit;

  /// When the account was made / turned down, under its step; null = no date line.
  final DateTime? signedAt, decidedAt;

  const AccountApprovalView({
    super.key,
    required this.rejected,
    this.reason,
    this.paidFirst = false,
    this.checking = false,
    required this.onCheck,
    required this.onContact,
    required this.onSignOut,
    this.onBrowse,
    this.onEdit,
    this.signedAt,
    this.decidedAt,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final why = (reason ?? '').trim();
    final gap = SizedBox(height: authGap(context));
    String? day(DateTime? d) => d == null ? null : AppTime.date(d, pattern: 'EEEE d MMMM');
    final (key, label, act) = rejected
        ? (onEdit != null
            ? ('account_approval.edit', 'su_appr_edit'.tr, onEdit)
            : ('account_approval.contact', 'sa_appr_contact'.tr, onContact))
        : (onBrowse != null
            ? ('account_approval.browse', 'sa_appr_browse'.tr, onBrowse)
            : ('account_approval.check', 'sa_appr_check'.tr, onCheck));
    return Column(
      key: const ValueKey('account_approval.card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (rejected && why.isNotEmpty) ...[
          AuthAlert(key: const ValueKey('account_approval.reason'), text: why),
          gap,
        ],
        // the steps as one quiet path (Stu1Auth approval): done in green, now in gold with a halo, soon in grey
        Column(mainAxisSize: MainAxisSize.min, children: [
          if (paidFirst) ApprovalStep(title: 'sa_appr_step_paid'.tr, state: ApprovalStepState.done),
          ApprovalStep(title: 'sa_appr_step_signed'.tr, subtitle: day(signedAt), state: ApprovalStepState.done),
          ApprovalStep(
            title: rejected ? 'su_appr_step_reviewed'.tr : 'sa_appr_step_review'.tr,
            subtitle: rejected ? day(decidedAt) : 'sa_appr_now'.tr,
            state: rejected ? ApprovalStepState.warn : ApprovalStepState.now,
          ),
          ApprovalStep(title: 'sa_appr_step_open'.tr, subtitle: rejected ? 'su_appr_after_fix'.tr : 'sa_appr_soon'.tr, last: true),
        ]),
        gap,
        KeyedSubtree(
          key: ValueKey(key),
          child: AuthButton(label: label, loading: key == 'account_approval.check' && checking, onPressed: act),
        ),
        const SizedBox(height: AppSpace.xxs),
        AuthLinks(links: [
          if (key != 'account_approval.check')
            AuthLink(
                key: const ValueKey('account_approval.check'),
                label: checking ? 'sa_appr_checking'.tr : 'sa_appr_check'.tr,
                onTap: checking ? null : onCheck),
          if (key != 'account_approval.contact')
            AuthLink(key: const ValueKey('account_approval.contact'), label: 'sa_appr_contact'.tr, onTap: onContact),
          AuthLink(
              key: const ValueKey('account_approval.sign_out'),
              label: 'sa_appr_sign_out'.tr,
              onTap: onSignOut,
              color: c.kit.error.ink),
        ]),
      ],
    );
  }
}

/// The turned-down account's details to correct: the name and the phone. [onSend] answers an error text or null.
class ApprovalEditSheet extends StatefulWidget {
  const ApprovalEditSheet({super.key, required this.name, required this.phone, required this.onSend});

  final TextEditingController name, phone;
  final Future<String?> Function() onSend;

  @override
  State<ApprovalEditSheet> createState() => _ApprovalEditSheetState();
}

class _ApprovalEditSheetState extends State<ApprovalEditSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _send() async {
    setState(() => _busy = true);
    final e = await widget.onSend();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: authGap(context));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.xs, AppSpace.ml, AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppSheetHeader('su_appr_edit'.tr),
        IconTextField(controller: widget.name, label: 'full_name'.tr, icon: Icons.person_outline_rounded),
        gap,
        IconTextField(
            controller: widget.phone, label: 'phone'.tr, icon: Icons.phone_outlined, keyboard: TextInputType.phone),
        if (_error != null) ...[gap, AuthAlert(text: _error!)],
        gap,
        AuthButton(label: 'su_appr_resend'.tr, loading: _busy, onPressed: _send),
      ]),
    );
  }
}

enum ApprovalStepState { done, now, warn, soon }

/// One step of the waiting path: a round marker (a check when done, a dot with a soft halo now) joined to the next
/// by a line, then the step in bold and its time in the medium ink.
class ApprovalStep extends StatelessWidget {
  const ApprovalStep({super.key, required this.title, this.subtitle, this.state = ApprovalStepState.soon, this.last = false});

  final String title;
  final String? subtitle;
  final ApprovalStepState state;

  /// The last step draws no line under it.
  final bool last;

  static const double _marker = 30;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = switch (state) {
      ApprovalStepState.done => appKitTone(context, AppTone.success),
      ApprovalStepState.now => appKitTone(context, AppTone.warning),
      ApprovalStepState.warn => appKitTone(context, AppTone.danger),
      ApprovalStepState.soon => appKitTone(context, AppTone.neutral),
    };
    final lit = state != ApprovalStepState.soon;
    final dot = Container(
      width: _marker,
      height: _marker,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: lit ? k.color : c.kit.fieldEdge,
        shape: BoxShape.circle,
        border: state == ApprovalStepState.now
            ? Border.all(color: k.tint, width: AppSpace.xxs + AppBorder.hairline, strokeAlign: BorderSide.strokeAlignOutside)
            : null,
      ),
      child: switch (state) {
        ApprovalStepState.done => Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero),
        ApprovalStepState.warn => Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.onHero),
        _ => null,
      },
    );
    return Semantics(
      label: [title, ?subtitle].join('، '),
      child: ExcludeSemantics(
        child: ConstrainedBox(
          // a step is never shorter than its marker and a visible stretch of line
          constraints: BoxConstraints(minHeight: last ? 0 : AppTouch.primary + AppSpace.xxs),
          child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: _marker,
              child: Column(children: [
                dot,
                if (!last)
                  Expanded(
                    child: Container(
                      width: AppBorder.focus,
                      color: state == ApprovalStepState.done ? k.color : c.kit.fieldEdge,
                    ),
                  ),
              ]),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.xs),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700, height: 1.4)),
                  if (subtitle != null) ...[
                    Text(subtitle!, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  ],
                ]),
              ),
            ),
          ]),
        ),
        ),
      ),
    );
  }
}
