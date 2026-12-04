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
import '../../utils/widget/primary_button.dart';
import 'admin_common.dart';
import 'admin_fee_rates.dart';
import 'admin_fees_page.dart';
import 'admin_subscriptions_page.dart';
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart' show SupConsequence, SupGlyph, SupGrid, SupOptionCard, SupPanel, showSupConfirm;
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

/// 10.0 → "10", 1.9 → "1.9"
String _pct(Object? v) {
  final d = (v as num?)?.toDouble();
  if (d == null) return '—';
  return d.truncateToDouble() == d ? d.toStringAsFixed(0) : d.toString();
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
      ChangeNotifierProvider(create: (_) => AdminSubscriptionsProvider()..loadAll()),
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
        'ستُوجَّه كل مدفوعات البطاقة القادمة عبر «${_gatewayName(value)}» بدلًا من «${_gatewayName(s.defaultProvider)}» (إلا الكورسات التي لها بوابة خاصة). متابعة؟',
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
    await Future.wait([s.load(), pm.load(), fr.load(), sub.loadAll()]);
  }

  void _openFees() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFeesPage())).then((_) {
        // back from the Fees page: the platform-fee figure on this page shows the new rate at once
        if (mounted) context.read<AdminFeeRatesProvider>().load();
      });

  void _openRequests() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminSubscriptionsPage())).then((_) {
        if (mounted) context.read<AdminSubscriptionsProvider>().loadAll();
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
        AppHeroStat(value: '$enabledCount', label: 'a2i_stat_methods_on'.tr),
        AppHeroStat(value: _gatewayName(gateway), label: 'a2i_stat_gateway'.tr),
        AppHeroStat(
            value: platformPct == null ? 'admin_server_default'.tr : '${_pct(platformPct)}%',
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
      title: 'apm_title'.tr,
      kicker: 'a2_methods_kicker'.tr,
      headline: 'a2_methods_head'.tr,
      line: 'a2_methods_line'.tr,
      onRefresh: _reload,
      actions: [
        // the fees used to be a tab here; they live on the Fees page now
        SupHeroButton(label: 'a2i_fees_moved'.tr, icon: Icons.percent_rounded, onTap: _openFees),
      ],
      stats: stats,
      tabs: [supTab('admin_payment_methods'.tr), supTab('a2_subscriptions'.tr, count: sub.total)],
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
        SupGrid(columns: 3, min: AppWidth.strip * 1.4, children: [
          for (final g in <(String?, String, String)>[
            ('moyasar', 'Moyasar', 'a2i_gw_moyasar'.tr),
            ('paymob', 'Paymob', 'a2i_gw_paymob'.tr),
            (null, 'admin_server_default'.tr, 'a2i_gw_server'.tr),
          ])
            SupOptionCard(
              title: g.$2,
              subtitle: busy && gateway == g.$1 ? 'a2i_saving'.tr : g.$3,
              selected: gateway == g.$1,
              onTap: busy ? null : () => onPick(g.$1),
            ),
        ]),
        Text(_t('تغيير البوابة يطلب تأكيدك، وينطبق على الدفعات الجديدة بس. كل دورة تقدر يكون لها بوابتها.',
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
            _t('إنستاباي يظهر للطلاب بالجنيه المصري بس. Apple Pay وGoogle Pay بيظهروا على الموبايل بس، ولما بوابة الدفع تدعمهم. رسومهم في صفحة الرسوم.',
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

class _MethodCard extends StatefulWidget {
  const _MethodCard(this.m);
  final Map<String, dynamic> m;

  @override
  State<_MethodCard> createState() => _MethodCardState();
}

class _MethodCardState extends State<_MethodCard> {
  bool _open = false;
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

  /// One-line, human summary + whether required details are missing.
  ({String text, bool incomplete}) _summary(Map<String, dynamic> m, String method) {
    String tail(String v) => v.length <= 4 ? v : '•••• ${v.substring(v.length - 4)}';
    switch (method) {
      case 'bank_transfer':
        final iban = asStr(m['iban']).trim();
        if (iban.isEmpty) return (text: 'admin_method_details_required'.tr, incomplete: true);
        final bank = asStr(m['bank_name']).trim();
        return (text: [if (bank.isNotEmpty) bank, tail(iban)].join('  ·  '), incomplete: false);
      case 'instapay':
        final id = asStr(m['instapay_id']).trim();
        if (id.isEmpty) return (text: 'admin_method_details_required'.tr, incomplete: true);
        return (text: id, incomplete: false);
      case 'apple_pay' || 'google_pay':
        return (
        text: _t('محفظة رقمية — تظهر فقط إذا كانت البوابة تدعمها', 'Digital wallet — shown only when the gateway supports it'),
        incomplete: false,
        );
      default:
        return (text: _t('عبر البوابة الافتراضية', 'Via the default gateway'), incomplete: false);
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
        border: Border.all(color: c.divider, width: AppBorder.strong),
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
                SupGlyph(_methodIcon(method), enabled ? c.kit.accent(AppAccent.sky) : KitTone(c.textLight, c.kit.well, c.textLight)),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(asStr(m['label']), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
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
                              maxLines: 1,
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
                ? Column(children: [
              Divider(height: 1, color: c.divider),
              Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: _MethodForm(key: ValueKey('form_$method'), method: method, item: m),
              ),
            ])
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

  Widget _field(
      TextEditingController ctrl,
      String labelKey, {
        int maxLines = 1,
        TextInputType? keyboard,
        String? Function(String?)? validator,
        String? helperKey,
        bool ltr = false,
        IconData? icon,
      }) =>
      TextFormField(
        controller: ctrl,
        maxLines: maxLines,
        minLines: maxLines > 1 ? 3 : 1,
        keyboardType: keyboard,
        validator: validator,
        textDirection: ltr ? TextDirection.ltr : null,
        decoration: InputDecoration(
          labelText: labelKey.tr,
          helperText: helperKey?.tr,
          helperMaxLines: 2,
          prefixIcon: icon == null ? null : Icon(icon, size: 20),
          alignLabelWithHint: maxLines > 1,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
        ),
      );

  Widget _numberField(TextEditingController ctrl, String labelKey, {int decimals = 0, num? max, String? Function(String?)? validator, String? helperKey}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppNumberField(controller: ctrl, label: labelKey.tr, min: 0, max: max, decimals: decimals, validator: validator),
        if (helperKey != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(helperKey.tr, style: AppType.meta(context)),
          ),
      ]);

  Widget _switchTile(String labelKey, bool value, ValueChanged<bool> onChanged) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c.divider),
      ),
      child: AppSwitchTile(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
        value: value,
        activeColor: c.primary,
        onChanged: onChanged,
        title: labelKey.tr,
        dense: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Form(
      key: _formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Group(
          icon: Icons.edit_note_rounded,
          title: 'apm_section_display'.tr,
          children: [
            _Pair(
              _field(_labelAr, 'apm_label_ar'),
              _field(_labelEn, 'apm_label_en', ltr: true),
            ),
            if (!_isWallet)
              _Pair(
                _field(_insAr, 'apm_instructions_ar', maxLines: 5),
                _field(_insEn, 'apm_instructions_en', maxLines: 5, ltr: true),
              ),
          ],
        ),
        if (_isBank) ...[
          const SizedBox(height: AppSpace.md),
          _Group(
            icon: Icons.account_balance_rounded,
            title: 'apm_section_receiving'.tr,
            children: [
              _Pair(
                _field(_bankName, 'apm_bank_name'),
                _field(_accountName, 'apm_account_name'),
              ),
              _Pair(
                _field(_iban, 'apm_iban', ltr: true),
                _field(_swift, 'apm_swift', ltr: true),
              ),
            ],
          ),
        ],
        if (_isInstapay) ...[
          const SizedBox(height: AppSpace.md),
          _Group(
            icon: Icons.qr_code_2_rounded,
            title: 'apm_section_receiving'.tr,
            children: [
              _field(_instapayId, 'apm_instapay_id', ltr: true),
              Text('apm_instapay_egp_note'.tr,
                  style: AppType.meta(context).copyWith(color: c.textLight)),
            ],
          ),
        ],
        if (_isManual) ...[
          const SizedBox(height: AppSpace.md),
          _Group(
            icon: Icons.rule_rounded,
            title: 'apm_section_requirements'.tr,
            children: [
              _Pair(
                _switchTile('apm_require_phone', _reqPhone, (v) => setState(() => _reqPhone = v)),
                _switchTile('apm_require_reference', _reqRef, (v) => setState(() => _reqRef = v)),
              ),
              _Pair(
                _numberField(_min, 'apm_min_amount', decimals: 2, validator: _optionalAmount, helperKey: 'apm_amount_hint'),
                _numberField(_max, 'apm_max_amount', decimals: 2, validator: _maxAmount, helperKey: 'apm_amount_hint'),
              ),
              _numberField(_window, 'apm_window', max: 1440, validator: _windowMinutes, helperKey: 'apm_window_hint'),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.md),
        PrimaryButton(label: 'apm_save'.tr, isLoading: _busy, onPressed: _save),
      ]),
    );
  }
}

/// A soft, titled block that groups related fields (children are spaced 12px apart).
class _Group extends StatelessWidget {
  const _Group({required this.icon, required this.title, required this.children});
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.primaryWash,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.divider),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: c.primaryFill.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Icon(icon, size: 17, color: c.primary),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(title,
                style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
          ),
        ]),
        for (final w in children) ...[const SizedBox(height: AppSpace.sm), w],
      ]),
    );
  }
}

/// Two widgets side by side on wide screens, stacked on phones.
class _Pair extends StatelessWidget {
  const _Pair(this.a, this.b);
  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
    if (box.maxWidth < 560) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: AppSpace.sm), b]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: a),
      const SizedBox(width: AppSpace.sm),
      Expanded(child: b),
    ]);
  });
}