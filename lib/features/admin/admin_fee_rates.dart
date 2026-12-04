// lib/features/admin/admin_fee_rates.dart  (NEW FILE)
//
// Admin control of EVERY fee, each as a percent, a fixed amount, or both:
//   • gateway fee of each payment method:
//       mada · visa · mastercard · apple_pay · creditcard (hosted checkout) · instapay · bank_transfer
//   • platform fee (percent = system default, fixed = per course)
//   • VAT charged to STUDENTS on the platform fee (percent, has a default)
//   • VAT deducted from TEACHERS on the platform fee (percent, has a default)
//   GET /api/v1/admin/fees              list (items + platform + vat)
//   PUT /api/v1/admin/fees/{method}     {percent?, fixed?} or {reset: true}
//   PUT /api/v1/admin/fees/platform     {percent?, fixed?} or {reset: true}
//   PUT /api/v1/admin/fees/vat          {percent} or {reset: true}      (students)
//   PUT /api/v1/admin/fees/teacher-vat  {percent} or {reset: true}      (teachers)
//
// The Fees page (admin_fees_page.dart) draws FeeRateCards, FeeGatewayTable and FeeExampleCard under a
// ChangeNotifierProvider<AdminFeeRatesProvider>; showFeeRateSheet edits one rate (the reference's SupPricing 024/025).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../core/api_client.dart';
import '../../core/base_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show asJsonMap;
import 'admin_common.dart';
import 'admin_money_p8.dart' show parseAmountLoose;
import 'package:flutter_education_app/design/app_kit.dart';
import 'sup/sup_parts_d.dart' show SupConsequence, SupGrid, SupPanel, showSupConfirm, supRoleTone;
import 'sup/sup_parts_f.dart' show SupCol, SupListRow, SupTable;
import 'sup/sup_parts_i.dart';

class AdminFeeRatesProvider extends BaseProvider {
  AdminFeeRatesProvider({ApiClient? api}) : api = api ?? ApiClient();
  final ApiClient api;

  List<Map<String, dynamic>> items = [];
  Map<String, dynamic> platform = {};
  Map<String, dynamic> vat = {};
  Map<String, dynamic> teacherVat = {};

  /// Who bears the fee and where VAT applies (`policy` of the same answer): the worked example follows it.
  Map<String, dynamic> policy = {};
  double vatPercent = 0;
  bool loaded = false;

  /// Why the last save failed (the server's own message), or null. A save that fails must never read as
  /// "could not load".
  String? saveError;

  /// One PUT through [run]. A rejected save is a failure ([saveError]), never an exception for the caller.
  Future<Map<String, dynamic>?> _put(String path, Map<String, dynamic> body) async {
    try {
      return asJsonMap(await run(() async => api.put(path, body: body)));
    } on ApiException catch (e) {
      setError(e.message);
      return null;
    }
  }

  Future<void> load() async {
    final json = asJsonMap(await run(() async => api.get('/api/v1/admin/fees')));
    if (json == null) {
      notifyListeners();
      return;
    }
    items = [
      for (final raw in (json['items'] as List? ?? const []))
        Map<String, dynamic>.from(raw as Map),
    ];
    platform = json['platform'] is Map ? Map<String, dynamic>.from(json['platform'] as Map) : {};
    vat = json['vat'] is Map ? Map<String, dynamic>.from(json['vat'] as Map) : {};
    teacherVat = json['teacher_vat'] is Map ? Map<String, dynamic>.from(json['teacher_vat'] as Map) : {};
    policy = json['policy'] is Map ? Map<String, dynamic>.from(json['policy'] as Map) : {};
    vatPercent = ((vat['percent'] ?? json['vat_percent']) as num?)?.toDouble() ?? 0;
    loaded = true;
    notifyListeners();
  }

  /// Saves one method. Pass [reset] to go back to the built-in default.
  Future<bool> save(String method, {double? percent, double? fixed, bool reset = false}) async {
    final json = await _put('/api/v1/admin/fees/$method', {
        'percent': ?percent,
        'fixed': ?fixed,
        if (reset) 'reset': true,
      });
    if (json == null) {
      saveError = hasError ? errorMessage : null;
      notifyListeners();
      return false;
    }
    saveError = null;
    final i = items.indexWhere((e) => e['method'] == method);
    if (i >= 0) items[i] = json;
    notifyListeners();
    return true;
  }

  /// Platform fee: [percent] is the system default %, [fixed] a fixed amount added per course.
  Future<bool> savePlatform({double? percent, double? fixed, bool reset = false}) async {
    final json = await _put('/api/v1/admin/fees/platform', {
        'percent': ?percent,
        'fixed': ?fixed,
        if (reset) 'reset': true,
      });
    if (json == null) {
      saveError = hasError ? errorMessage : null;
      notifyListeners();
      return false;
    }
    saveError = null;
    platform = json;
    notifyListeners();
    return true;
  }

  /// VAT charged on the platform fee.
  Future<bool> saveVat({double? percent, bool reset = false}) async {
    final json = await _put('/api/v1/admin/fees/vat', {
        'percent': ?percent,
        if (reset) 'reset': true,
      });
    if (json == null) {
      saveError = hasError ? errorMessage : null;
      notifyListeners();
      return false;
    }
    saveError = null;
    vat = json;
    vatPercent = (json['percent'] as num?)?.toDouble() ?? vatPercent;
    notifyListeners();
    return true;
  }
  /// VAT deducted from the teacher's earning (on the platform fee).
  Future<bool> saveTeacherVat({double? percent, bool reset = false}) async {
    final json = await _put('/api/v1/admin/fees/teacher-vat', {
        'percent': ?percent,
        if (reset) 'reset': true,
      });
    if (json == null) {
      saveError = hasError ? errorMessage : null;
      notifyListeners();
      return false;
    }
    saveError = null;
    teacherVat = json;
    notifyListeners();
    return true;
  }
}


typedef FeeRateSave = Future<bool> Function({double? percent, double? fixed, bool reset});

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

String _num(Object? v) {
  final d = (v as num?)?.toDouble() ?? 0;
  return d.truncateToDouble() == d ? d.toStringAsFixed(0) : d.toString();
}

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

/// The example payment every preview is worked on.
const double feeExamplePrice = 240;

/// The rate of a gateway method as "2.4%", "+ 1" for a fixed part.
String feeRateText(Map<String, dynamic> m) => '${supRate(_d(m['percent']))}%';

/// The three platform rates (platform fee, student VAT, teacher VAT), side by side on a wide body (the reference's
/// first row), each with its edit button.
class FeeRateCards extends StatelessWidget {
  const FeeRateCards({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFeeRatesProvider>();
    final c = context.colors;
    final custom = AppStatusBadge(label: 'admin_fee_custom'.tr, tone: AppTone.warning, dense: true);
    final cards = <Widget>[
      if (p.platform.isNotEmpty)
        SupRateCard(
          icon: Icons.percent_rounded,
          tone: supRoleTone(context),
          title: 'a2i_platform_fee'.tr,
          value: _rateWithFixed(p.platform),
          badge: p.platform['is_default'] == true ? null : custom,
          line: 'a2i_platform_fee_line'.tr,
          onEdit: () => showFeeRateSheet(context, p, kind: FeeRateKind.platform),
        ),
      if (p.vat.isNotEmpty)
        SupRateCard(
          icon: Icons.receipt_long_rounded,
          tone: c.kit.accent(AppAccent.sky),
          title: 'a2i_student_vat'.tr,
          value: '${supRate(_d(p.vat['percent']))}%',
          badge: p.vat['is_default'] == true ? null : custom,
          line: 'a2i_student_vat_line'.tr,
          onEdit: () => showFeeRateSheet(context, p, kind: FeeRateKind.vat),
        ),
      if (p.teacherVat.isNotEmpty)
        SupRateCard(
          icon: Icons.person_outline_rounded,
          tone: c.kit.ok,
          title: 'a2i_teacher_vat'.tr,
          value: '${supRate(_d(p.teacherVat['percent']))}%',
          badge: p.teacherVat['is_default'] == true ? null : custom,
          line: _d(p.teacherVat['percent']) == 0 ? 'a2i_teacher_vat_none'.tr : 'a2i_teacher_vat_line'.tr,
          onEdit: () => showFeeRateSheet(context, p, kind: FeeRateKind.teacherVat),
        ),
    ];
    return SupGrid(columns: 3, min: AppWidth.strip * 1.6, children: cards);
  }
}

String _rateWithFixed(Map<String, dynamic> m) {
  final f = _d(m['fixed']);
  return f == 0 ? '${supRate(_d(m['percent']))}%' : '${supRate(_d(m['percent']))}% + ${supRate(f)}';
}

/// The gateway fees (the reference's table): method, percent, fixed amount, state, edit.
class FeeGatewayTable extends StatelessWidget {
  const FeeGatewayTable({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFeeRatesProvider>();
    final c = context.colors;
    final items = p.items;
    String name(Map<String, dynamic> m) => asStr(AppConfig.lang == 'ar' ? m['label_ar'] : m['label_en']);
    Widget edit(Map<String, dynamic> m) => AppIconButton(
          icon: Icons.edit_outlined,
          tooltip: '${'a2i_edit'.tr} ${name(m)}',
          onPressed: () => showFeeRateSheet(context, p, kind: FeeRateKind.gateway, method: m),
        );
    String state(Map<String, dynamic> m) => m['is_default'] == true ? 'a2i_state_default'.tr : 'admin_fee_custom'.tr;
    final table = SupTable(
      columns: [
        SupCol('a2i_col_method'.tr, flex: 14, primary: true),
        SupCol('a2i_col_percent'.tr, flex: 8),
        SupCol('a2i_col_fixed'.tr, flex: 8),
        SupCol('a2i_col_state'.tr, flex: 10),
        const SupCol('', flex: 5),
      ],
      rows: items.length,
      cell: (context, r, col) {
        final m = items[r];
        return switch (col) {
          0 => Text(name(m)),
          1 => Text('${supRate(_d(m['percent']))}%', textDirection: TextDirection.ltr),
          2 => Text(_d(m['fixed']) == 0 ? '—' : supRate(_d(m['fixed'])), textDirection: TextDirection.ltr),
          3 => Text(
              state(m),
              style: AppType.meta(context).copyWith(color: m['is_default'] == true ? c.textLight : c.kit.warn.ink),
            ),
          _ => Align(alignment: AlignmentDirectional.centerEnd, child: edit(m)),
        };
      },
    );
    return SupPanel(
      title: 'a2i_gateway_fees'.tr,
      children: [
        // a phone: one line per method (its rate and state under the name, the edit button at the end)
        LayoutBuilder(
          builder: (context, box) => box.maxWidth >= AppWidth.strip * 1.4
              ? table
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < items.length; i++)
                    SupListRow(
                      title: name(items[i]),
                      meta: '${_rateWithFixed(items[i])} · ${state(items[i])}',
                      end: edit(items[i]),
                      divider: i < items.length - 1,
                    ),
                ]),
        ),
        if (items.any((m) => m['group'] == 'manual')) Text('admin_fee_manual_note'.tr, style: AppType.meta(context)),
      ],
    );
  }
}

/// The worked example (the reference's dark "Live example" card): a course of [feeExamplePrice] under the current
/// rates and [policy] (the policy tab passes its unsaved draft, so the example follows every choice).
class FeeExampleCard extends StatelessWidget {
  const FeeExampleCard({super.key, this.bearer, this.studentShare, this.vatOn});

  final String? bearer;
  final double? studentShare;
  final String? vatOn;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFeeRatesProvider>();
    final c = context.colors;
    final gw = p.items.where((m) => m['group'] == 'card').firstOrNull ?? p.items.firstOrNull ?? const <String, dynamic>{};
    final gwName = asStr(AppConfig.lang == 'ar' ? gw['label_ar'] : gw['label_en']);
    final pol = p.policy;
    final x = FeeExample.of(
      price: feeExamplePrice,
      platformPercent: _d(p.platform['percent']),
      platformFixed: _d(p.platform['fixed']),
      vatPercent: _d(p.vat['percent']),
      teacherVatPercent: _d(p.teacherVat['percent']),
      bearer: bearer ?? asStr(pol['fee_bearer'], 'both'),
      studentShare: studentShare ?? ((pol['student_share'] as num?)?.toDouble() ?? .5),
      vatOn: vatOn ?? asStr(pol['vat_on'], 'fee'),
      gatewayPercent: _d(gw['percent']),
      gatewayFixed: _d(gw['fixed']),
    );
    final rows = <(String, double)>[
      ('a2i_ex_price'.tr, x.price),
      if (x.studentFee > 0) ('${'a2i_ex_platform'.tr} ${supRate(_d(p.platform['percent']))}%', x.studentFee),
      if (x.vat > 0) ('${'a2i_ex_vat'.tr} ${supRate(_d(p.vat['percent']))}%', x.vat),
      if (gwName.isNotEmpty) ('${'a2i_ex_gateway'.tr.replaceAll('{m}', gwName)} ${supRate(_d(gw['percent']))}%', x.gateway),
      if (x.teacherFee > 0) ('a2i_ex_teacher_part'.tr, x.teacherFee),
      if (x.teacherVat > 0) ('a2i_ex_teacher_vat'.tr, x.teacherVat),
    ];
    return SupInkCard(
      title: 'a2i_ex_title'.tr.replaceAll('{p}', supRate(feeExamplePrice)),
      children: [
        for (final (label, v) in rows) SupCalcRow(label: label, value: supAmount(v)),
        SupCalcRow(label: 'a2i_ex_student_pays'.tr, value: supAmount(x.studentPays), total: true, tone: c.kit.warmOnDark),
        SupCalcRow(label: 'a2i_ex_teacher_gets'.tr, value: supAmount(x.teacherGets), total: true, tone: c.kit.ok.color, last: true),
        AppSpace.gapSm,
        Text('a2i_ex_note'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
      ],
    );
  }
}

/// Which rate a [showFeeRateSheet] edits.
enum FeeRateKind { gateway, platform, vat, teacherVat }

/// The edit sheet of one rate (the reference's side drawer): both fields side by side, the fee on the example payment
/// now and after the edit, "back to the default", and what the change does. Saving applies to later payments only.
Future<void> showFeeRateSheet(BuildContext context, AdminFeeRatesProvider p,
    {required FeeRateKind kind, Map<String, dynamic>? method}) {
  final m = switch (kind) {
    FeeRateKind.gateway => method ?? const <String, dynamic>{},
    FeeRateKind.platform => p.platform,
    FeeRateKind.vat => p.vat,
    FeeRateKind.teacherVat => p.teacherVat,
  };
  final name = switch (kind) {
    FeeRateKind.gateway => asStr(AppConfig.lang == 'ar' ? m['label_ar'] : m['label_en']),
    FeeRateKind.platform => 'a2i_platform_fee'.tr,
    FeeRateKind.vat => 'a2i_student_vat'.tr,
    FeeRateKind.teacherVat => 'a2i_teacher_vat'.tr,
  };
  final FeeRateSave onSave = switch (kind) {
    FeeRateKind.gateway => ({double? percent, double? fixed, bool reset = false}) =>
        p.save(asStr(m['method']), percent: percent, fixed: fixed, reset: reset),
    FeeRateKind.platform => p.savePlatform,
    FeeRateKind.vat => ({double? percent, double? fixed, bool reset = false}) => p.saveVat(percent: percent, reset: reset),
    FeeRateKind.teacherVat => ({double? percent, double? fixed, bool reset = false}) =>
        p.saveTeacherVat(percent: percent, reset: reset),
  };
  // the VATs are worked on the platform fee of the example, the others on its price
  final base = kind == FeeRateKind.gateway || kind == FeeRateKind.platform
      ? feeExamplePrice
      : feeExamplePrice * _d(p.platform['percent']) / 100 + _d(p.platform['fixed']);
  return showAdminSheet(
    context,
    (_) => FeeRateSheet(
      provider: p,
      m: m,
      name: name,
      kind: kind,
      base: base,
      onSave: onSave,
    ),
    mode: AppSheetMode.side,
  );
}

/// The edit sheet's body (the layout tests pump it). It owns its text controllers and disposes them in
/// State.dispose, i.e. only once the sheet has fully left the screen (disposing them when the route future completes
/// crashes: the sheet still rebuilds during its closing animation, e.g. when the keyboard hides).
class FeeRateSheet extends StatefulWidget {
  const FeeRateSheet({
    super.key,
    required this.provider,
    required this.m,
    required this.name,
    required this.kind,
    required this.base,
    required this.onSave,
  });

  final AdminFeeRatesProvider provider;
  final Map<String, dynamic> m;
  final String name;
  final FeeRateKind kind;
  final double base;
  final FeeRateSave onSave;

  @override
  State<FeeRateSheet> createState() => _FeeRateSheetState();
}

class _FeeRateSheetState extends State<FeeRateSheet> {
  late final TextEditingController _percent = TextEditingController(text: _num(widget.m['percent']));
  late final TextEditingController _fixed = TextEditingController(text: _num(widget.m['fixed']));
  bool _busy = false;

  bool get _hasFixed => widget.kind == FeeRateKind.gateway || widget.kind == FeeRateKind.platform;

  @override
  void initState() {
    super.initState();
    _percent.addListener(_changed);
    _fixed.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _percent.dispose();
    _fixed.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function() action) async {
    FocusScope.of(context).unfocus(); // hide the keyboard BEFORE closing, so nothing rebuilds mid-animation
    setState(() => _busy = true);
    final ok = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      // the server's own reason, never "could not load"
      toast(widget.provider.saveError ?? _t('تعذّر الحفظ، حاول مجددًا', 'Could not save, try again'), error: true);
    }
  }

  Future<void> _save() async {
    final pct = parseAmountLoose(_percent.text);
    final fx = _hasFixed ? parseAmountLoose(_fixed.text) : null;
    if (pct == null || pct < 0 || pct > 100) {
      toast('admin_fee_percent_invalid'.tr, error: true);
      return;
    }
    if (_hasFixed && (fx == null || fx < 0)) {
      toast('admin_fee_fixed_invalid'.tr, error: true);
      return;
    }
    // the sheet itself states the old and the new fee and that only later payments change
    await _run(() => widget.onSave(percent: pct, fixed: fx));
  }

  Future<void> _reset() async {
    final ok = await showSupConfirm(
      context,
      title: 'a2i_reset_title'.tr.replaceAll('{m}', widget.name),
      message: _defaultText(),
      confirmLabel: 'a2i_reset_confirm'.tr,
      icon: Icons.restart_alt_rounded,
      consequences: [SupConsequence('a2i_applies_next'.tr.replaceAll('{m}', widget.name), warn: true)],
    );
    if (!ok || !mounted) return;
    await _run(() => widget.onSave(reset: true));
  }

  String _defaultText() {
    final m = widget.m;
    final pct = '${supRate(_d(m['default_percent']))}%';
    if (!_hasFixed) return pct;
    final f = _d(m['default_fixed']);
    return f == 0 ? '$pct ${'a2i_no_fixed'.tr}' : '$pct + ${supRate(f)}';
  }

  double _fee(double pct, double fixed) => widget.base * pct / 100 + (_hasFixed ? fixed : 0);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = widget.m;
    final now = _fee(_d(m['percent']), _d(m['fixed']));
    final after = _fee(parseAmountLoose(_percent.text) ?? _d(m['percent']), parseAmountLoose(_fixed.text) ?? _d(m['fixed']));
    final subtitle = switch (widget.kind) {
      FeeRateKind.gateway => 'a2i_sheet_gateway_line'.tr,
      FeeRateKind.platform => 'a2i_platform_fee_line'.tr,
      FeeRateKind.vat => 'a2i_student_vat_line'.tr,
      FeeRateKind.teacherVat => 'a2i_teacher_vat_line'.tr,
    };
    final percent = AppNumberField(controller: _percent, label: '${'a2i_col_percent'.tr} %', min: 0, max: 100, decimals: 2);
    final fixed = AppNumberField(controller: _fixed, label: 'a2i_fixed_each'.tr, min: 0, decimals: 2);
    return SupSheetFrame(
      title: 'a2i_edit_rate'.tr.replaceAll('{m}', widget.name),
      subtitle: subtitle,
      actions: [
        AppButton.primary(
          key: const ValueKey('fee.sheet.save'),
          label: 'save'.tr,
          icon: Icons.check_rounded,
          busy: _busy,
          onPressed: _busy ? null : _save,
        ),
        AppButton.secondary(label: 'a2d_cancel'.tr, onPressed: _busy ? null : () => Navigator.of(context).maybePop()),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (_hasFixed) SupGrid(columns: 2, min: AppWidth.chip * 2, stretch: false, children: [percent, fixed]) else percent,
        AppSpace.gapMd,
        AppCard(
          padding: const EdgeInsets.all(AppSpace.md - AppSpace.xxs / 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text('a2i_on_payment'.tr.replaceAll('{p}', supRate(widget.base)), style: AppType.bodyStrong(context)),
            AppSpace.gapXs,
            _PreviewLine(label: 'a2i_now'.tr, value: supAmount(now)),
            _PreviewLine(label: 'a2i_after'.tr, value: supAmount(after), color: supRoleTone(context).ink),
          ]),
        ),
        if (m['is_default'] != true) ...[
          AppSpace.gapSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(
              label: '${'a2i_back_default'.tr} (${_defaultText()})',
              onPressed: _busy ? null : _reset,
            ),
          ),
        ],
        AppSpace.gapMd,
        SupOutcomeBox(lines: [
          ('a2i_applies_next'.tr.replaceAll('{m}', widget.name), true),
          ('a2i_past_kept'.tr, false),
        ]),
        if (widget.kind == FeeRateKind.gateway && m['group'] == 'manual') ...[
          AppSpace.gapSm,
          Text('admin_fee_manual_note'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
      ]),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xxs),
        child: Row(children: [
          Expanded(child: Text(label, style: AppType.meta(context))),
          Text(value,
              textDirection: TextDirection.ltr,
              style: AppType.bodyStrong(context).copyWith(color: color ?? context.colors.textDark)),
        ]),
      );
}
