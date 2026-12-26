// lib/features/auth/account_fee_page.dart
//
// The account fee (D-1120): a teacher or parent whose role's fee the super admin switched on pays it once before
// using the app. The server answers 402 `account_fee_required` on every route but sign-in / sign-out, /auth/me and
// the fee routes; ApiClient opens this page in place of everything (no way back into the app until it is paid —
// it can only sign out).
//
//   GET  /api/v1/account-fee            {due, required, amount, currency, role, methods, payment, transfer_details}
//   POST /api/v1/account-fee/checkout   {method: moyasar|paymob} → {checkout_url, token}
//   POST /api/v1/account-fee/transfer   multipart (bank_transfer | instapay + receipt) → review by the platform
//   PUT  /api/v1/account-fee/transfer/receipt   another picture of the receipt while it waits (`can_change_receipt`)
//
// The card checkout opens in the browser; coming back to the app re-reads the status (and "Check now" does too).
// A paid or waived account (or a fee the super admin switched off) goes to its home.
library;

import 'package:flutter_education_app/core/money_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly, AppSlap;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../admin/admin_common.dart' show asMap, asMapList, t;
import '../../core/app_time.dart';
import '../org/org_creation_fee.dart' show showFeeTransferSheet;
import '../org/org_v3.dart' show OrgCall, orgCall, orgErrorText, orgParseUtc;
import 'auth_provider.dart';
import 'auth_gate.dart';
import 'auth_shell.dart';
import 'auth_widgets.dart' show AuthAlert, AuthGhostButton, AuthLink, AuthLinks;

num _num(Object? v) => v is num ? v : num.tryParse('$v') ?? 0;

const accountFeePath = '/api/v1/account-fee';

class AccountFeePage extends StatefulWidget {
  const AccountFeePage({super.key});

  static const route = '/account_fee';

  /// On screen now (a burst of 402s never stacks a second copy).
  static bool isOpen = false;

  @override
  State<AccountFeePage> createState() => _AccountFeePageState();
}

class _AccountFeePageState extends State<AccountFeePage> with WidgetsBindingObserver {
  Map<String, dynamic>? _s;
  String? _error;
  String? _method;
  bool _busy = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    AccountFeePage.isOpen = true;
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    AccountFeePage.isOpen = false;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(); // back from the card checkout in the browser
  }

  Future<void> _load() async {
    final r = await orgCall(() => ApiClient().get(accountFeePath), quiet: true);
    if (!mounted) return;
    if (!r.ok) {
      if (r.endpointMissing) return _goHome(); // an older server has no account fee
      return setState(() => _error = orgErrorText(r.error!));
    }
    final s = r.map;
    if (s['due'] != true) return _goHome();
    final methods = asMapList(s['methods']);
    setState(() {
      _s = s;
      _error = null;
      if (_method == null || !methods.any((m) => m['id'] == _method)) {
        _method = methods.isEmpty ? null : '${methods.first['id']}';
      }
    });
  }

  void _goHome() {
    if (_left || !mounted) return;
    _left = true;
    final auth = context.read<MyAuthProvider>();
    showAppNotice(t('حسابك جاهز — أهلاً بك', 'Your account is ready — welcome'));
    Navigator.of(context).pushNamedAndRemoveUntil(auth.homeRoute, (_) => false);
  }

  Future<void> _payCard() async {
    setState(() => _busy = true);
    final r = await orgCall(() => ApiClient().post('$accountFeePath/checkout', body: {'method': _method}), quiet: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return _refused(r);
    final url = '${r.map['checkout_url'] ?? ''}';
    if (url.isNotEmpty) await openExternalLink(url);
    if (mounted) _load();
  }

  Future<void> _payTransfer() async {
    final s = _s!;
    final ok = await showFeeTransferSheet(context,
        path: accountFeePath,
        method: _method!,
        details: asMap(s['transfer_details']),
        amount: moneyLabel(_num(s['amount']), '${s['currency'] ?? ''}'));
    if (ok == true && mounted) _load();
  }

  Future<void> _changeReceipt() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 2000);
    if (x == null || !mounted) return;
    setState(() => _busy = true);
    final bytes = await x.readAsBytes();
    final r = await orgCall(
        () => ApiClient().putMultipart('$accountFeePath/transfer/receipt', fileField: 'proof_image', fileName: x.name, fileBytes: bytes),
        ok: t('تم تغيير الإيصال', 'The receipt was changed'),
        quiet: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) _refused(r);
    _load();
  }

  void _refused(OrgCall r) {
    if (r.code == 'account_fee_not_due') return _goHome();
    showAppNotice(r.error == null ? '' : orgErrorText(r.error!), error: true);
    if (r.code == 'fee_under_review') _load();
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

  @override
  Widget build(BuildContext context) {
    final gate = _s == null ? context.read<MyAuthProvider>().isParent : '${_s!['role']}' == 'parent';
    if (gate) {
      return PopScope(
        canPop: false,
        child: BasePage(
          child: AuthGateLayout(
            showBack: false,
            barTitle: 'su_pfee_bar'.tr,
            barLine: 'su_pfee_line'.tr,
            kicker: 'su_pfee_kicker'.tr,
            title: 'sa_fee_title'.tr,
            subtitle: 'su_pfee_hero_sub'.tr,
            actions: const AuthSwitches(onHero: false),
            body: (context, wide) => _content(gate: true),
          ),
        ),
      );
    }
    return PopScope(
      canPop: false,
      child: BasePage(
        child: AuthLayout(
          showBack: false,
          kicker: 'sa_fee_kicker'.tr,
          heroTitle: 'sa_fee_hero'.tr,
          squiggle: 'sa_fee_squiggle'.tr,
          heroSubtitle: 'su_fee_hero_sub'.tr,
          title: 'sa_fee_title'.tr,
          subtitle: 'sa_fee_sub'.tr,
          actions: (onHero) => AuthSwitches(onHero: onHero),
          body: (context, wide) => _content(),
        ),
      ),
    );
  }

  Widget _content({bool gate = false}) => _s == null
      ? (_error != null
          ? AppErrorState(
              title: t('تعذّر تحميل رسوم الحساب', 'Could not load the account fee'), message: _error, onRetry: _load, compact: true)
          : const AppListSkeleton(items: 2))
      : AccountFeeView(
          gate: gate,
          status: _s!,
          method: _method,
          busy: _busy,
          onMethod: (m) => setState(() => _method = m),
          onPayCard: _payCard,
          onPayTransfer: _payTransfer,
          onChangeReceipt: _changeReceipt,
          onCheck: _load,
          onSignOut: _signOut,
        );
}

/// The page's content from plain values (what the layout harness tests): the price on the area's dark card with
/// its "one time" tag, the payment methods as tiles, ONE forward button and two quiet links. It sits in the auth card.
class AccountFeeView extends StatelessWidget {
  final Map<String, dynamic> status;
  final String? method;
  final bool busy;
  final ValueChanged<String> onMethod;
  final VoidCallback onPayCard, onPayTransfer, onCheck, onSignOut;

  /// Another picture of the receipt under review; drawn when the server says `payment.can_change_receipt`.
  final VoidCallback? onChangeReceipt;

  /// The parent's page (Pa2Gate `screen=fee` / `feepending`): the price with what it opens, the ways as glyph tiles.
  final bool gate;

  const AccountFeeView({
    super.key,
    this.gate = false,
    required this.status,
    required this.method,
    required this.busy,
    required this.onMethod,
    required this.onPayCard,
    required this.onPayTransfer,
    required this.onCheck,
    required this.onSignOut,
    this.onChangeReceipt,
  });

  bool get _canChange => onChangeReceipt != null && asMap(status['payment'])['can_change_receipt'] == true;

  /// What the amount says about tax, as the server words it; null = nothing to say.
  Widget? _taxNote(BuildContext context) {
    final note = '${status[AppConfig.lang == 'ar' ? 'tax_note_ar' : 'tax_note_en'] ?? ''}'.trim();
    return note.isEmpty ? null : Text(note, key: const ValueKey('account_fee.tax'), style: AppType.meta(context).copyWith(height: 1.6));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final price = moneyLabel(_num(status['amount']), '${status['currency'] ?? ''}');
    final p = asMap(status['payment']);
    final st = '${p['status'] ?? ''}';
    final methods = asMapList(status['methods']);
    final isCard = methods.any((m) => m['id'] == method && m['kind'] == 'card');
    final gap = SizedBox(height: authGap(context));
    if (gate) return _gateView(context, price, p, st, methods, isCard);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // the price on the area's dark card, the "one time" tag slapped on it
      _PriceCard(amount: status['amount'], currency: currencySymbolFor('${status['currency'] ?? ''}')),
      if (_taxNote(context) case final note?) ...[const SizedBox(height: AppSpace.xs), note],
      gap,
      if (st == 'review') ...[
        AuthAlert(
            icon: Icons.schedule_rounded,
            tone: c.kit.warn,
            text: t('استلمنا إيصال التحويل وهو قيد المراجعة. سيفتح حسابك فور اعتماده.',
                'We received your receipt and it is being reviewed. Your account opens once it is approved.')),
        if (_canChange) ...[
          gap,
          AuthGhostButton(
              key: const ValueKey('account_fee.change_receipt'),
              label: t('تغيير الإيصال', 'Change the receipt'),
              onPressed: busy ? null : onChangeReceipt),
        ],
      ] else ...[
        if (st == 'rejected' || st == 'failed')
          Padding(
            padding: EdgeInsets.only(bottom: authGap(context)),
            child: AuthAlert(
                text: st == 'rejected'
                    ? t('لم يُقبل الإيصال السابق${p['review_note'] != null ? ': ${p['review_note']}' : ''} — جرّب مرة أخرى.',
                        'The previous receipt was not accepted${p['review_note'] != null ? ': ${p['review_note']}' : ''} — please try again.')
                    : t('لم تكتمل عملية الدفع السابقة — جرّب مرة أخرى.', 'The previous payment did not go through — please try again.')),
          ),
        if (methods.isEmpty)
          AuthAlert(
              icon: Icons.info_outline_rounded,
              tone: c.kit.primaryTone,
              text: t('لا توجد طريقة دفع متاحة الآن — تواصل مع إدارة المنصة.',
                  'No payment method is available right now — please contact the platform team.'))
        else ...[
          _FeeMethods(methods: methods, method: method, onMethod: onMethod),
          gap,
          SizedBox(
            height: AppTouch.min + AppSpace.xxs,
            child: AppButton.hot(
              key: const ValueKey('account_fee.pay'),
              expand: true,
              label: isCard ? 'sa_fee_pay'.tr.replaceAll('{price}', price) : t('أرسل إيصال التحويل', 'Send the transfer receipt'),
              busy: busy,
              onPressed: busy || method == null ? null : (isCard ? onPayCard : onPayTransfer),
            ),
          ),
        ],
      ],
      const SizedBox(height: AppSpace.xxs),
      AuthLinks(links: [
        AuthLink(key: const ValueKey('account_fee.check'), label: 'sa_fee_check'.tr, onTap: onCheck),
        AuthLink(
            key: const ValueKey('account_fee.sign_out'), label: 'sa_appr_sign_out'.tr, onTap: onSignOut, color: c.kit.error.ink),
      ]),
    ]);
  }
}

extension on AccountFeeView {
  Widget _gateView(BuildContext context, String price, Map<String, dynamic> p, String st, List<Map<String, dynamic>> methods, bool isCard) {
    final c = context.colors;
    const gap = SizedBox(height: AppSpace.md);
    final review = st == 'review';
    final sentBy = '${p['method'] ?? ''}';
    final shown = review && methods.any((m) => m['id'] == sentBy) ? sentBy : method;
    final details = asMap(status['transfer_details']);
    final transfer = methods.any((m) => m['id'] == shown && m['kind'] != 'card');
    final sentAt = orgParseUtc(p['created_at']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _GatePrice(amount: status['amount'], currency: currencySymbolFor('${status['currency'] ?? ''}'), note: _taxNote(context)),
      gap,
      if (review) ...[
        AuthAlert(icon: Icons.schedule_rounded, tone: c.kit.warn, edge: true, title: 'su_pfee_review'.tr, text: 'su_pfee_review_sub'.tr),
        gap,
      ],
      if (st == 'rejected' || st == 'failed') ...[
        AuthAlert(
            text: st == 'rejected'
                ? t('لم يُقبل الإيصال السابق${p['review_note'] != null ? ': ${p['review_note']}' : ''}. جرّب مرة أخرى.',
                    'The previous receipt was not accepted${p['review_note'] != null ? ': ${p['review_note']}' : ''}. Please try again.')
                : t('لم تكتمل عملية الدفع السابقة. جرّب مرة أخرى.', 'The previous payment did not go through. Please try again.')),
        gap,
      ],
      if (methods.isEmpty)
        AuthAlert(
            icon: Icons.info_outline_rounded,
            tone: c.kit.primaryTone,
            text: t('لا توجد طريقة دفع متاحة الآن. تواصل مع إدارة المنصة.',
                'No payment method is available right now. Please contact the platform team.'))
      else ...[
        Semantics(header: true, child: Text('su_pfee_pick'.tr, style: gateSection(context))),
        gap,
        GateTiles(columns: methods.length.clamp(1, 3), children: [
          for (final m in methods)
            GateTile(
              key: ValueKey('account_fee.method.${m['id']}'),
              compact: true,
              icon: switch ('${m['id']}') {
                'bank_transfer' => Icons.receipt_long_outlined,
                'instapay' => Icons.phone_iphone_rounded,
                _ => Icons.credit_card_rounded,
              },
              tone: switch ('${m['id']}') {
                'bank_transfer' => c.kit.accent(AppAccent.sun),
                'instapay' => c.kit.partnerTone,
                _ => c.kit.primaryTone,
              },
              title: t('${m['label_ar']}', '${m['label_en']}'),
              selected: shown == m['id'],
              onTap: review ? () {} : () => onMethod('${m['id']}'),
            ),
        ]),
        if (transfer && details.isNotEmpty) ...[gap, _TransferTo(details: details, bank: shown != 'instapay')],
        if (review) ...[
          gap,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm),
            decoration: BoxDecoration(
              color: AppAreaScope.of(context).tint.withValues(alpha: .35),
              borderRadius: BorderRadius.circular(AppRadius.nav),
              border: Border.all(color: AppAreaScope.of(context).tint, width: AppBorder.strong),
            ),
            child: Row(children: [
              Icon(Icons.check_rounded, size: AppIconSize.md, color: c.kit.ok.ink),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                    sentAt == null
                        ? 'su_pfee_receipt'.tr
                        : 'su_pfee_receipt_on'.tr.replaceAll('{date}', AppTime.date(sentAt, pattern: 'd MMMM')),
                    style: AppType.row(context)),
              ),
              if (_canChange)
                AuthLink(
                    key: const ValueKey('account_fee.change_receipt'),
                    label: t('تغيير', 'Change'),
                    onTap: busy ? () {} : onChangeReceipt!),
            ]),
          ),
        ],
      ],
      gap,
      GateActions(children: [
        if (!review && methods.isNotEmpty)
          AppButton.primary(
            key: const ValueKey('account_fee.pay'),
            expand: true,
            label: isCard ? 'sa_fee_pay'.tr.replaceAll('{price}', price) : t('أرسل إيصال التحويل', 'Send the transfer receipt'),
            busy: busy,
            onPressed: busy || method == null ? null : (isCard ? onPayCard : onPayTransfer),
          ),
        AuthGhostButton(key: const ValueKey('account_fee.check'), accent: true, label: 'sa_fee_check'.tr, onPressed: onCheck),
      ]),
      const SizedBox(height: AppSpace.xs),
      Center(child: AuthLink(key: const ValueKey('account_fee.sign_out'), label: 'sa_appr_sign_out'.tr, onTap: onSignOut, color: c.textDark)),
    ]);
  }
}

/// The parent's price card: the amount with its green tag, and what the account opens beside it (under it on a phone).
class _GatePrice extends StatelessWidget {
  const _GatePrice({required this.amount, required this.currency, this.note});

  final dynamic amount;
  final String currency;

  /// The tax line under the amount.
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final wide = gateWide(context);
    final price = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('su_pfee_label'.tr, style: AppType.meta(context)),
      FeeAmount(amount: amount, currency: currency, color: c.textDark, size: 44),
      const SizedBox(height: AppSpace.xxs),
      AppStatusBadge(label: 'su_pfee_once'.tr, tone: AppTone.success),
      if (note != null) ...[const SizedBox(height: AppSpace.xs), note!],
    ]);
    final opens = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      for (final (i, k) in const ['su_pfee_b1', 'su_pfee_b2', 'su_pfee_b3', 'su_pfee_b4'].indexed) ...[
        if (i > 0) const SizedBox(height: AppSpace.xs),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.check_rounded, size: AppIconSize.md - AppSpace.hair, color: c.kit.ok.ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(k.tr, style: AppType.row(context).copyWith(fontSize: 14.5))),
        ]),
      ],
    ]);
    return Container(
      padding: const EdgeInsets.all(AppSpace.ml),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card + AppSpace.hair),
        border: Border.all(color: Color.lerp(set.tint, set.a, .25)!, width: AppBorder.strong),
        gradient: RadialGradient(
            center: AlignmentDirectional.topStart.resolve(Directionality.of(context)), radius: 1.4, colors: [set.tint, c.cardBg]),
      ),
      child: wide
          ? Row(children: [
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260), child: price),
              const SizedBox(width: AppSpace.xxl),
              Expanded(child: opens),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [price, const SizedBox(height: AppSpace.ml), opens]),
    );
  }
}

/// Where the transfer goes: the account's name and its number, exactly as the server sends them.
class _TransferTo extends StatelessWidget {
  const _TransferTo({required this.details, required this.bank});

  final Map<String, dynamic> details;
  final bool bank;

  @override
  Widget build(BuildContext context) {
    String v(String k) => '${details[k] ?? ''}'.trim();
    final who = [if (bank) ...[v('account_name'), v('bank_name')]].where((s) => s.isNotEmpty).join(t('، ', ', '));
    final number = bank ? v('iban') : v('instapay_id');
    final note = bank ? v('bank_instructions') : v('instapay_instructions');
    if (who.isEmpty && number.isEmpty && note.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(AppSpace.md - AppSpace.hair),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.nav),
        border: Border.all(color: context.colors.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('su_pfee_to'.tr, style: AppType.meta(context)),
        if (who.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(who, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
        ],
        if (number.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          SelectableText(number, textDirection: TextDirection.ltr, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
        ],
        if (note.isNotEmpty) ...[const SizedBox(height: AppSpace.xxs), Text(note, style: AppType.meta(context).copyWith(height: 1.6))],
      ]),
    );
  }
}

/// "49 ر.س" / "SAR 49" with the currency smaller than the number (`.a1-price b small`).
class FeeAmount extends StatelessWidget {
  const FeeAmount({super.key, required this.amount, required this.currency, required this.color, this.size = 34});

  final dynamic amount;
  final String currency;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = AppType.heading(context, optical: size, sans: size - 2).copyWith(color: color, height: 1.2);
    final n = moneyWithMark(_num(amount), '');
    final mark = style.copyWith(fontSize: size / 2);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text.rich(
        // the mark after the number in Arabic, before it in English (moneyLabel)
        TextSpan(style: style, children: AppConfig.lang == 'ar'
            ? [TextSpan(text: n), TextSpan(text: ' $currency', style: mark)]
            : [TextSpan(text: currency == r'$' ? currency : '$currency ', style: mark), TextSpan(text: n)]),
        key: const ValueKey('account_fee.price'),
      ),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.amount, required this.currency});

  final dynamic amount;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final sun = c.kit.accent(AppAccent.sun);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md + AppSpace.hair, vertical: AppSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card + AppSpace.hair),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [set.heroA, set.heroMid, set.heroEnd],
        ),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('sa_fee_label'.tr, style: AppType.label(context).copyWith(color: c.onHeroMuted)),
            FeeAmount(amount: amount, currency: currency, color: c.onHero),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        // the tag sits a little crooked, like a sticker
        AppSlap(
          child: Transform.rotate(
            angle: -.05,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
              decoration: BoxDecoration(color: sun.color, borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Text('sa_fee_once'.tr,
                  style: AppType.meta(context).copyWith(color: sun.ink, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Three tiles across; with more methods the rest open under "other ways" (the chosen one is always shown).
class _FeeMethods extends StatefulWidget {
  const _FeeMethods({required this.methods, required this.method, required this.onMethod});

  final List<Map<String, dynamic>> methods;
  final String? method;
  final ValueChanged<String> onMethod;

  @override
  State<_FeeMethods> createState() => _FeeMethodsState();
}

class _FeeMethodsState extends State<_FeeMethods> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final fold = widget.methods.length > 3 && !_all && !widget.methods.skip(3).any((m) => m['id'] == widget.method);
    final shown = fold ? widget.methods.take(3) : widget.methods;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      LayoutBuilder(builder: (context, box) {
        final cols = shown.length.clamp(1, box.maxWidth >= 270 ? 3 : 2);
        final w = (box.maxWidth - (AppSpace.xs + AppSpace.hair) * (cols - 1)) / cols;
        return Wrap(spacing: AppSpace.xs + AppSpace.hair, runSpacing: AppSpace.xs + AppSpace.hair, children: [
          for (final m in shown)
            SizedBox(
              width: w,
              child: _MethodTile(
                key: ValueKey('account_fee.method.${m['id']}'),
                label: t('${m['label_ar']}', '${m['label_en']}'),
                selected: widget.method == m['id'],
                onTap: () => widget.onMethod('${m['id']}'),
              ),
            ),
        ]);
      }),
      if (fold)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AuthLink(key: const ValueKey('account_fee.more'), label: 'su_fee_more'.tr, onTap: () => setState(() => _all = true)),
        ),
    ]);
  }
}

/// One payment method: a tile with a radio mark on top and the method's name; the chosen one is ticked on the
/// area's tint with its edge.
class _MethodTile extends StatelessWidget {
  const _MethodTile({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      selected: selected,
      button: true,
      child: AppJelly(
        wide: true,
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: selected ? set.a : c.kit.line, width: AppBorder.focus),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: selected
                  ? BoxDecoration(gradient: LinearGradient(colors: [c.cardBg, set.tint]))
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
              // a phone's tile has the mark over the name, a wide one beside it
              child: Flex(
                  direction: gateWide(context) ? Axis.horizontal : Axis.vertical,
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                ExcludeSemantics(
                  child: Container(
                    width: AppIconSize.md + AppSpace.hair,
                    height: AppIconSize.md + AppSpace.hair,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? set.a : null,
                      border: selected ? null : Border.all(color: c.kit.fieldEdge, width: AppBorder.strong),
                    ),
                    child: selected ? Icon(Icons.check_rounded, size: AppIconSize.xs, color: set.btnFg) : null,
                  ),
                ),
                const SizedBox(height: AppSpace.xs, width: AppSpace.xs),
                Flexible(
                  fit: FlexFit.loose,
                  child: Text(label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textDark)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
