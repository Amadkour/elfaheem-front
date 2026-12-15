// lib/features/admin/admin_payments_page.dart
// One premium screen for everything about payments, split into two clear tabs:
//
//  Hero (always visible): active methods · default gateway · platform fee
//
//  Tab 1 · Methods  → default card gateway (tap to switch, saves instantly)
//                   → card / bank transfer / InstaPay, each expands into its full editor
//  Tab 2 · Fees     → platform fee, student VAT, teacher VAT and the gateway fee of every
//                     method (AdminFeeRatesSection — percent, fixed amount, or both)
//
// The platform fee % is edited ONLY on the Fees page (AdminFeesPage; one place = no stale overwrites).
// Devices live in admin_devices_page.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import 'admin_common.dart';
import 'admin_fee_rates.dart';
import 'admin_fees_page.dart';
import 'admin_subscriptions_page.dart';
import 'sup/sup_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'sup/sup_parts_d.dart' show SupConsequence, SupGlyph, SupGrid, SupOptionCard, SupPanel, showSupConfirm;
import 'sup/sup_parts_fin.dart' show FinPair, finPct;
import 'admin_providers.dart';
import 'package:flutter_education_app/design/app_kit.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Small helpers
// ─────────────────────────────────────────────────────────────────────────────

/// Inline AR / EN text for strings that have no translation key yet.
String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// Arabic-Indic digits → ASCII so "٥٠٫٥" parses as 50.5.
String _digits(String s) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.trim().split('')) {
    final i = arabic.indexOf(ch);
    b.write(i >= 0 ? '$i' : (ch == '٫' ? '.' : ch));
  }
  return b.toString();
}

double? _num(String? s) {
  final t = _digits(s ?? '');
  return t.isEmpty ? null : double.tryParse(t);
}

int? _int(String? s) {
  final t = _digits(s ?? '');
  return t.isEmpty ? null : int.tryParse(t);
}

IconData _methodIcon(String m) => switch (m) {
  'card' => Icons.credit_card_rounded,
  'bank_transfer' => Icons.account_balance_rounded,
  'apple_pay' => Icons.apple,
  'google_pay' => Icons.account_balance_wallet_rounded,
  _ => Icons.qr_code_2_rounded,
};

// ─────────────────────────────────────────────────────────────────────────────
//  Page
// ─────────────────────────────────────────────────────────────────────────────

class AdminPaymentsPage extends StatelessWidget {
  const AdminPaymentsPage({super.key, this.initialTab = 0});

  /// 0 payment methods · 1 subscriptions
  final int initialTab;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AdminSettingsProvider()..load()),
      ChangeNotifierProvider(create: (_) => AdminPaymentMethodsProvider()..load()),
      ChangeNotifierProvider(create: (_) => AdminFeeRatesProvider()..load()),
      ChangeNotifierProvider(create: (_) => AdminSubscriptionsProvider()..loadPlans()..loadCounts()),
    ],
    child: _View(initialTab: initialTab),
  );
}

class _View extends StatefulWidget {
  const _View({this.initialTab = 0});
  final int initialTab;

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  late int _tab = widget.initialTab.clamp(0, 1);

  // Gateway choice saves once confirmed; this shows the new value while the request runs.
  bool _gwBusy = false;
  bool _hasPending = false;
  String? _pending;

  String _gatewayName(String? g) =>
      g == null ? 'admin_server_default'.tr : (g == 'moyasar' ? 'Moyasar' : 'Paymob');

  Future<void> _pickGateway(AdminSettingsProvider s, String? value) async {
    if (_gwBusy || value == s.defaultProvider) return;
    // the default gateway decides where every later card payment goes
    final ok = await showSupConfirm(
      context,
      title: 'a2i_gw_title'.tr.replaceAll('{g}', _gatewayName(value)),
      icon: Icons.credit_card_rounded,
      confirmLabel: 'a2i_gw_ok'.tr,
      message: _t(
        'ستُوجَّه كل مدفوعات البطاقة القادمة عبر «${_gatewayName(value)}» بدلًا من «${_gatewayName(s.defaultProvider)}» (إلا الدورات التي لها بوابة خاصة). متابعة؟',
        'Every new card payment will go through "${_gatewayName(value)}" instead of "${_gatewayName(s.defaultProvider)}" (except courses with their own gateway). Continue?',
      ),
      consequences: [SupConsequence('a2i_past_kept'.tr)],
    );
    if (!ok || !mounted) return;
    setState(() {
      _pending = value;
      _hasPending = true;
      _gwBusy = true;
    });
    await s.save({'default_payment_provider': value});
    if (mounted) {
      setState(() {
        _hasPending = false;
        _gwBusy = false;
      });
    }
  }

  Future<void> _reload() async {
    final s = context.read<AdminSettingsProvider>();
    final pm = context.read<AdminPaymentMethodsProvider>();
    final fr = context.read<AdminFeeRatesProvider>();
    final sub = context.read<AdminSubscriptionsProvider>();
    await Future.wait([s.load(), pm.load(), fr.load(), sub.loadPlans(), sub.loadCounts()]);
  }

  void _openFees() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFeesPage())).then((_) {
        // back from the Fees page: the platform-fee figure on this page shows the new rate at once
        if (mounted) context.read<AdminFeeRatesProvider>().load();
      });

  void _openRequests() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminSubscriptionsPage())).then((_) {
        if (mounted) {
          context.read<AdminSubscriptionsProvider>()
            ..loadPlans()
            ..loadCounts();
        }
      });

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminSettingsProvider>();
    final pm = context.watch<AdminPaymentMethodsProvider>();
    final fr = context.watch<AdminFeeRatesProvider>();
    final sub = context.watch<AdminSubscriptionsProvider>();

    Widget body;
    final stats = <AppHeroStat>[];
    if (s.values.isEmpty && s.isLoading) {
      body = ListView(padding: SupPage.bodyPadding(context), children: const [AppLoadingState(shape: AppLoadingShape.cards)]);
    } else if (s.values.isEmpty) {
      body = ListView(padding: SupPage.bodyPadding(context), children: [
        AppErrorState(message: s.error ?? 'admin_could_not_load_data'.tr, onRetry: s.load),
      ]);
    } else {
      final gateway = _hasPending ? _pending : s.defaultProvider;
      final enabledCount = pm.items.where((m) => asBool(m['enabled'])).length;
      final platformPct = fr.platform.isNotEmpty ? fr.platform['percent'] : s.platformFee;
      stats.addAll([
        AppHeroStat(value: appNumber(enabledCount), label: 'a2i_stat_methods_on'.tr),
        AppHeroStat(value: _gatewayName(gateway), label: 'a2i_stat_gateway'.tr),
        AppHeroStat(
            value: platformPct == null ? 'admin_server_default'.tr : finPct(asDouble(platformPct)),
            label: _t('رسوم المنصة', 'Platform fee')),
        if (sub.settingsLoaded)
          AppHeroStat(value: sub.required ? 'a2i_required'.tr : 'a2i_optional'.tr, label: 'a2i_stat_subs'.tr),
      ]);
      body = ListView(padding: SupPage.bodyPadding(context), children: [
        _tab == 0
            ? _MethodsTab(gateway: gateway, busy: _gwBusy, onPick: (v) => _pickGateway(s, v))
            : AdminSubscriptionsSettings(onOpenRequests: _openRequests),
      ]);
    }

    return SupPage(
      title: 'a2_methods_kicker'.tr,
      kicker: 'a2_methods_kicker'.tr,
      headline: 'a2_methods_head'.tr,
      line: 'a2_methods_line'.tr,
      onRefresh: _reload,
      actions: [
        // the fees used to be a tab here; they live on the Fees page now
        SupHeroButton(label: 'a2i_fees_moved'.tr, icon: Icons.percent_rounded, onTap: _openFees),
      ],
      stats: stats,
      tabs: [supTab('admin_payment_methods'.tr), supTab('a2_subscriptions'.tr, count: sub.pending)],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      body: body,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Tab 1 · Methods
// ─────────────────────────────────────────────────────────────────────────────

class _MethodsTab extends StatelessWidget {
  const _MethodsTab({required this.gateway, required this.busy, required this.onPick});
  final String? gateway;
  final bool busy;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) {
    final pm = context.watch<AdminPaymentMethodsProvider>();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SupPanel(title: 'admin_default_card_gateway'.tr, children: [
        SupGrid(columns: 3, min: AppWidth.strip * 1.6, children: [
          for (final g in <(String?, String, String)>[
            ('moyasar', 'Moyasar', 'a2i_gw_moyasar'.tr),
            ('paymob', 'Paymob', 'a2i_gw_paymob'.tr),
            (null, 'admin_server_default'.tr, 'a2i_gw_server'.tr),
          ])
            SupOptionCard(
              title: g.$2,
              subtitle: busy && gateway == g.$1 ? 'a2i_saving'.tr : g.$3,
              selected: gateway == g.$1,
              leading: _GatewayMark(g.$1),
              onTap: busy ? null : () => onPick(g.$1),
            ),
        ]),
        Text(_t('تغيير البوابة يطلب تأكيدك، وينطبق على الدفعات الجديدة فقط. ويمكن لكل دورة أن تكون لها بوابتها.',
            'Switching asks you first and applies to new payments only. Each course can have its own gateway.'),
            style: AppType.meta(context)),
      ]),
      AppSpace.gapMd,
      SupPanel(
        title: 'admin_payment_methods'.tr,
        children: [
          if (pm.items.isEmpty && pm.isLoading)
            const AppLoadingState(shape: AppLoadingShape.cards, items: 3)
          else if (pm.items.isEmpty)
            AppErrorState(message: pm.error ?? 'admin_could_not_load'.tr, onRetry: pm.load)
          else
            Column(children: [for (final m in pm.items) _MethodCard(m)]),
          Text(
            _t('إنستاباي يظهر لمن يدفع بالجنيه المصري فقط. وتظهر Apple Pay وGoogle Pay على الجوال فقط، حين تدعمهما بوابة الدفع. ورسومهما في صفحة الرسوم.',
                'InstaPay is only shown to students paying in EGP. Apple Pay / Google Pay show on mobile only, and only when the gateway supports them. Set their fees on the Fees page.'),
            style: AppType.meta(context),
          ),
        ],
      ),
    ]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Method card: header (icon, summary, status, switch) that expands into the editor
// ─────────────────────────────────────────────────────────────────────────────

/// A gateway's mark: its initial on a coloured tile (a server for "as set on the server").
class _GatewayMark extends StatelessWidget {
  const _GatewayMark(this.gateway);
  final String? gateway;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = switch (gateway) { 'moyasar' => c.kit.accent(AppAccent.sky), 'paymob' => c.kit.accent(AppAccent.grape), _ => KitTone(c.textMedium, c.kit.well, c.textMedium) };
    return Container(
      width: AppDashSize.glyph,
      height: AppDashSize.glyph,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: gateway == null ? tone.tint : tone.ink,
        borderRadius: BorderRadius.circular(AppRadius.glyph),
      ),
      child: gateway == null
          ? Icon(Icons.dns_outlined, size: AppIconSize.md, color: tone.ink)
          : Text(gateway == 'moyasar' ? 'M' : 'P', style: AppType.bodyStrong(context).copyWith(color: c.cardBg)),
    );
  }
}

class _MethodCard extends StatefulWidget {
  const _MethodCard(this.m);
  final Map<String, dynamic> m;

  @override
  State<_MethodCard> createState() => _MethodCardState();
}

class _MethodCardState extends State<_MethodCard> {
  /// The bank transfer's account stands open while it is on (the reference); the others open with a tap.
  late bool _open = asStr(widget.m['method']) == 'bank_transfer' && asBool(widget.m['enabled']);
  bool _busy = false; // a save is in flight: the switch ignores taps (no double fire)

  Future<void> _toggle(AdminPaymentMethodsProvider p, String method, String label, bool v, bool incomplete) async {
    if (_busy) return;
    if (v && incomplete) {
      toast('admin_method_details_required'.tr, error: true);
      setState(() => _open = true);
      return;
    }
    if (!v) {
      // a live method disappears from checkout at once
      final ok = await showSupConfirm(
        context,
        danger: true,
        icon: _methodIcon(method),
        title: 'a2i_stop_title'.tr.replaceAll('{m}', label),
        message: 'a2i_stop_msg'.tr.replaceAll('{m}', label),
        confirmLabel: 'a2i_stop_ok'.tr.replaceAll('{m}', label),
        consequences: [
          SupConsequence('a2i_stop_gone'.tr.replaceAll('{m}', label), warn: true),
          SupConsequence('a2i_stop_kept'.tr),
          SupConsequence('a2i_stop_back'.tr),
        ],
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      await p.save(method, {'enabled': v});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _brandName(String b) => switch (b) {
        'mada' => _t('مدى', 'mada'),
        'visa' => _t('فيزا', 'Visa'),
        'mastercard' => _t('ماستركارد', 'Mastercard'),
        'apple_pay' => 'Apple Pay',
        'google_pay' => 'Google Pay',
        _ => b,
      };

  /// One-line, human summary + whether required details are missing.
  ({String text, bool incomplete}) _summary(Map<String, dynamic> m, String method) {
    if (m['supported'] == false) return (text: _t('البوابة الافتراضية لا تدعمها حاليًا', 'The default gateway does not support it now'), incomplete: false);
    String tail(String v) => v.length <= 4 ? v : '•••• ${v.substring(v.length - 4)}';
    switch (method) {
      case 'bank_transfer':
        final iban = asStr(m['iban']).trim();
        if (iban.isEmpty) return (text: 'admin_method_details_required'.tr, incomplete: true);
        final bank = asStr(m['bank_name']).trim();
        if (_open) return (text: _t('يحوّل الطالب ويرفع الإيصال، وأنتم تراجعونه', 'The student transfers and uploads the receipt, you review it'), incomplete: false);
        return (text: [if (bank.isNotEmpty) bank, tail(iban)].join('  ·  '), incomplete: false);
      case 'instapay':
        final id = asStr(m['instapay_id']).trim();
        if (id.isEmpty) return (text: 'admin_method_details_required'.tr, incomplete: true);
        return (text: id, incomplete: false);
      case 'apple_pay' || 'google_pay':
        return (
        text: method == 'apple_pay'
            ? _t('تظهر على آيفون حين تدعمها البوابة', 'Shown on iPhone when the gateway supports it')
            : _t('تظهر على أندرويد حين تدعمها البوابة', 'Shown on Android when the gateway supports it'),
        incomplete: false,
        );
      default:
        // what the default gateway really takes (`supported` on the card item), else the usual three
        final brands = m['supported'] is List ? [for (final b in m['supported'] as List) _brandName('$b')] : const <String>[];
        if (brands.isNotEmpty) {
          return (text: _t('${brands.join('، ')} عبر البوابة الافتراضية', '${brands.join(', ')} through the default gateway'), incomplete: false);
        }
        return (text: _t('مدى وفيزا وماستركارد عبر البوابة الافتراضية', 'mada, Visa and Mastercard through the default gateway'), incomplete: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.read<AdminPaymentMethodsProvider>();
    final m = widget.m;
    final method = asStr(m['method']);
    final enabled = asBool(m['enabled']);
    final summary = _summary(m, method);
    final warn = context.colors.warning;

    final radius = BorderRadius.circular(AppRadius.tile);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: radius,
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      // Transparent Material = ink surface for the InkWell inside the decorated box.
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.sm, AppSpace.sm),
              child: Row(children: [
                SupGlyph(_methodIcon(method), KitTone(c.textDark, c.kit.well, enabled ? c.textDark : c.textLight)),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(asStr(m['label']), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                      // the server says when the gateway cannot take it (optional `supported`)
                      if (m['supported'] == false) AppStatusBadge(label: _t('غير مدعوم', 'Not supported'), dense: true),
                    ]),
                    Row(children: [
                      if (summary.incomplete) ...[
                        Icon(Icons.warning_amber_rounded, size: AppIconSize.xs, color: warn),
                        const SizedBox(width: AppSpace.xxs),
                      ],
                      Expanded(
                        // an InstaPay address reads left to right, still at the line's start
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(summary.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection: method == 'instapay' && !summary.incomplete ? TextDirection.ltr : null,
                              style: AppType.meta(context).copyWith(color: summary.incomplete ? warn : c.textLight)),
                        ),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                AppSwitch(
                  value: enabled,
                  semanticLabel: '${enabled ? 'apm_enabled'.tr : 'apm_disabled'.tr} ${asStr(m['label'])}',
                  onChanged: _busy ? null : (v) => _toggle(p, method, asStr(m['label']), v, summary.incomplete),
                ),
                AnimatedRotation(
                  turns: _open ? .5 : 0,
                  duration: AppMotion.of(context).fast,
                  child: Icon(Icons.expand_more_rounded, color: c.textLight),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.md),
                    child: _MethodForm(key: ValueKey('form_$method'), method: method, item: m),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Full editor (grouped, AR/EN side by side on wide screens)
//  All     : name students see (AR + EN), "how to pay" instructions (AR + EN)
//  Bank    : bank name, account holder, IBAN, SWIFT
//  InstaPay: InstaPay address
//  Manual  : require sender phone / transfer reference, min + max amount,
//            time to send the proof (0 = no timer)
// ─────────────────────────────────────────────────────────────────────────────

class _MethodForm extends StatefulWidget {
  const _MethodForm({super.key, required this.method, required this.item});
  final String method;
  final Map<String, dynamic> item;

  @override
  State<_MethodForm> createState() => _MethodFormState();
}

class _MethodFormState extends State<_MethodForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _labelAr, _labelEn, _insAr, _insEn;
  late final TextEditingController _bankName, _accountName, _iban, _swift, _instapayId;
  late final TextEditingController _min, _max, _window;
  late bool _reqPhone, _reqRef;
  bool _busy = false;

  bool get _isBank => widget.method == 'bank_transfer';
  bool get _isInstapay => widget.method == 'instapay';
  bool get _isManual => _isBank || _isInstapay;
  bool get _isWallet => widget.method == 'apple_pay' || widget.method == 'google_pay';

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    final r = asMap(i['requirements']);
    String s(Object? v) => v == null ? '' : '$v';
    String n(Object? v) =>
        v is num ? (v == v.roundToDouble() ? v.toInt().toString() : v.toString()) : s(v);

    _labelAr = TextEditingController(text: s(i['label']));
    _labelEn = TextEditingController(text: s(i['label_en']));
    _insAr = TextEditingController(text: s(i['instructions_ar']));
    _insEn = TextEditingController(text: s(i['instructions_en']));
    _bankName = TextEditingController(text: s(i['bank_name']));
    _accountName = TextEditingController(text: s(i['account_name']));
    _iban = TextEditingController(text: s(i['iban']));
    _swift = TextEditingController(text: s(i['swift_code']));
    _instapayId = TextEditingController(text: s(i['instapay_id']));
    _min = TextEditingController(text: n(r['min_amount']));
    _max = TextEditingController(text: n(r['max_amount']));
    _window = TextEditingController(text: n(r['transfer_window_minutes']));
    _reqPhone = r['require_sender_phone'] == true;
    _reqRef = r['require_transfer_reference'] == true;
  }

  @override
  void dispose() {
    for (final x in [
      _labelAr, _labelEn, _insAr, _insEn, _bankName, _accountName,
      _iban, _swift, _instapayId, _min, _max, _window,
    ]) {
      x.dispose();
    }
    super.dispose();
  }

  // ── validation ──────────────────────────────────────────────────────────

  String? _optionalAmount(String? v) {
    if (_digits(v ?? '').isEmpty) return null;
    final x = _num(v);
    return (x == null || x < 0) ? 'apm_invalid_number'.tr : null;
  }

  String? _maxAmount(String? v) {
    final bad = _optionalAmount(v);
    if (bad != null) return bad;
    final mx = _num(v), mn = _num(_min.text);
    return (mx != null && mn != null && mn > mx) ? 'apm_min_gt_max'.tr : null;
  }

  String? _windowMinutes(String? v) {
    if (_digits(v ?? '').isEmpty) return null; // empty = server default
    final x = _int(v);
    return (x == null || x < 0 || x > 1440) ? 'apm_window_invalid'.tr : null;
  }

  // ── save ────────────────────────────────────────────────────────────────

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final body = <String, dynamic>{
      'label_ar': _labelAr.text.trim(),
      'label_en': _labelEn.text.trim(),
      'instructions_ar': _insAr.text.trim(),
      'instructions_en': _insEn.text.trim(),
    };
    if (_isBank) {
      body.addAll({
        'bank_name': _bankName.text.trim(),
        'account_name': _accountName.text.trim(),
        'iban': _iban.text.trim(),
        'swift_code': _swift.text.trim(),
      });
    }
    if (_isInstapay) body['instapay_id'] = _instapayId.text.trim();
    if (_isManual) {
      body['requirements'] = {
        'require_sender_phone': _reqPhone,
        'require_transfer_reference': _reqRef,
        'min_amount': _num(_min.text), // null = no limit
        'max_amount': _num(_max.text),
        'transfer_window_minutes': _int(_window.text), // null = default, 0 = no timer
      };
    }
    setState(() => _busy = true);
    await context.read<AdminPaymentMethodsProvider>().save(widget.method, body);
    if (mounted) setState(() => _busy = false);
  }

  // ── builders ────────────────────────────────────────────────────────────

  bool _more = false;

  Widget _field(TextEditingController ctrl, String labelKey, {int maxLines = 1, bool ltr = false}) =>
      AppField(controller: ctrl, label: labelKey.tr, maxLines: maxLines, ltr: ltr);

  Widget _number(TextEditingController ctrl, String labelKey, {int decimals = 0, num? max, String? Function(String?)? validator, String? helperKey}) =>
      AppNumberField(controller: ctrl, label: labelKey.tr, min: 0, max: max, decimals: decimals, validator: validator, helper: helperKey?.tr);

  /// What the student must send with the transfer, as one choice.
  Widget _required() {
    final v = (_reqPhone ? 1 : 0) + (_reqRef ? 2 : 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel(_t('المطلوب من الطالب', 'Asked of the student')),
      AppDropdown<int>(
        value: v,
        items: [
          for (final (i, label) in [
            (0, _t('صورة الإيصال', 'The receipt')),
            (1, _t('صورة الإيصال + رقم المُرسِل', 'The receipt + sender phone')),
            (2, _t('صورة الإيصال + رقم العملية', 'The receipt + transfer reference')),
            (3, _t('صورة الإيصال + الرقمان معًا', 'The receipt + both numbers')),
          ])
            DropdownMenuItem(value: i, child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (x) => setState(() {
          _reqPhone = (x ?? 0) & 1 == 1;
          _reqRef = (x ?? 0) & 2 == 2;
        }),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final names = FinPair(_field(_labelAr, 'apm_label_ar'), _field(_labelEn, 'apm_label_en', ltr: true));
    final rows = <Widget>[
      if (_isBank) ...[
        FinPair(_field(_accountName, 'apm_account_name'), _field(_iban, 'apm_iban', ltr: true)),
      ],
      if (_isInstapay) ...[
        _field(_instapayId, 'apm_instapay_id', ltr: true),
        Text('apm_instapay_egp_note'.tr, style: AppType.meta(context)),
      ],
      if (_isManual) ...[
        FinPair(_field(_insAr, 'apm_instructions_ar', maxLines: 2), _required()),
        FinPair(
          FinPair(
            _number(_min, 'apm_min_amount', decimals: 2, validator: _optionalAmount),
            _number(_max, 'apm_max_amount', decimals: 2, validator: _maxAmount),
          ),
          _number(_window, 'apm_window', max: 1440, validator: _windowMinutes, helperKey: 'apm_window_hint'),
        ),
        if (_more) ...[
          names,
          if (_isBank) FinPair(_field(_bankName, 'apm_bank_name'), _field(_swift, 'apm_swift', ltr: true)),
          _field(_insEn, 'apm_instructions_en', maxLines: 2, ltr: true),
        ],
      ] else ...[
        names,
        if (!_isWallet) FinPair(_field(_insAr, 'apm_instructions_ar', maxLines: 3), _field(_insEn, 'apm_instructions_en', maxLines: 3, ltr: true)),
      ],
    ];
    return Form(
      key: _formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final w in rows) ...[w, AppSpace.gapMd],
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
          AppButton.primary(label: 'apm_save'.tr, icon: Icons.check_rounded, size: AppButtonSize.sm, busy: _busy, onPressed: _busy ? null : _save),
          if (_isManual)
            AppButton.ghost(
              label: _more ? _t('إخفاء بقية الحقول', 'Hide the other fields') : _t('بقية الحقول: الاسم والبنك والإنجليزية', 'Other fields: names, bank, English'),
              size: AppButtonSize.sm,
              onPressed: () => setState(() => _more = !_more),
            ),
        ]),
      ]),
    );
  }
}
