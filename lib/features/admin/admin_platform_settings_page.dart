// lib/features/admin/admin_platform_settings_page.dart
//
// Super admin → "General settings" (the reference's SupPlatform `screen=settings`): one page, five tabs, every tab
// saved through the sticky "unsaved changes" bar:
//   1. Opening accounts (D-1120, D-1121) — per role (teachers, parents, students): free / paid / approval / paid +
//      approval, the fee's amount and currency, the accepted payment methods and the account-fee receipts; Save asks
//      first and lists what happens next. The Organizations block (the master switch, sharing, the creation fee and
//      its receipts) is kept under it.
//   2. Time & region — the default timezone (Egypt → KSA → UAE → Arab world → others), 12h / 24h, the clock now;
//      the address map (D-2230): its switch, the web Maps key and the default centre
//   3. Devices — devices per student, days between switches, monthly views, re-subscribing (admin_devices_page.dart)
//   4. Parent linking — the linking mode and its settings (admin_parent_link_settings_page.dart)
//   5. Study profile — the sign-up step, the home card, the required fields (admin_study_profile_settings_page.dart)
// The feature list and the grader-learning settings open from the hero's "More"; the change log from its button.
//
// GET/PUT /api/v1/admin/platform-settings (PUT = full object, super admin only; admins read)
// GET /org-fee/payments?status=&purpose= · POST /org-fee/payments/{id}/approve|reject?purpose=
library;

import 'package:flutter_education_app/core/app_market.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:provider/provider.dart';
import 'package:timezone/timezone.dart' as tz;

import '../org/org_v3.dart';
import 'admin_common.dart' show asMap, asMapList, t;
import 'admin_labels.dart' show disposeAfterRoute;
import 'admin_page.dart';
import 'admin_parent_link_settings_page.dart' show ParentLinkSettingsForm;
import 'admin_providers.dart' show AdminSettingsProvider;
import 'admin_devices_page.dart' show DevicesSettingsForm;
import 'admin_study_profile_settings_page.dart' show StudySettingsForm;
import 'cfg_common.dart';
import 'admin_features_page.dart';
import 'admin_feedback_settings.dart' show AdminFeedbackSettingsPage;
import 'admin_account_fee_widgets.dart';
import 'governance/audit_log_page.dart' show AdminAuditLogPage;
import 'sup/sup_home_body.dart' show supMoney;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart';
import '../parent/parent_link_providers.dart' show AdminParentLinkProvider;

const _path = '/api/v1/admin/platform-settings';

class AdminPlatformSettingsPage extends StatefulWidget {
  const AdminPlatformSettingsPage({super.key, this.initialTab = 0});

  /// 0 accounts · 1 time & region · 2 devices · 3 parent linking · 4 study profile.
  final int initialTab;

  @override
  State<AdminPlatformSettingsPage> createState() => _AdminPlatformSettingsPageState();
}

class _AdminPlatformSettingsPageState extends State<AdminPlatformSettingsPage> {
  Map<String, dynamic>? _s; // last saved
  ApiException? _error;
  bool _saving = false;
  late int _tab = widget.initialTab.clamp(0, 4);
  late final Set<int> _seen = {_tab};
  final _devices = AdminSettingsProvider();
  final _parentLink = AdminParentLinkProvider();

  // draft
  bool _orgs = true;
  bool _sharing = true;            // cross-organization data sharing (brief §4)
  final _amount = TextEditingController();
  String _currency = AppMarket.currencyCode;
  Set<String> _methods = {};
  String _zone = AppTime.fallbackZone;
  String _fmt = '12h';
  // the address map (D-2230); a server without it sends no `maps_enabled` and the card is not drawn
  bool _maps = true;
  final _mapsKey = TextEditingController(), _mapCenter = TextEditingController();
  // account fee (D-1120), per role
  final _acc = {for (final r in accountFeeRoles) r: AccountFeeDraft()};
  Set<String> _accMethods = {};

  bool get _canEdit => _s?['can_edit'] == true;

  @override
  void initState() {
    super.initState();
    _load();
    _devices.load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _mapsKey.dispose();
    _mapCenter.dispose();
    for (final d in _acc.values) {
      d.amount.dispose();
    }
    _devices.dispose();
    _parentLink.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await orgCall(() => ApiClient().get(_path), quiet: true);
    if (!mounted) return;
    if (!r.ok) {
      // a failed refresh keeps the form that is on screen (and the unsaved edits in it)
      if (_s != null) {
        showAppNotice(orgErrorText(r.error!), error: true);
        return;
      }
      return setState(() => _error = r.error);
    }
    _take(r.map);
  }

  void _take(Map<String, dynamic> s) {
    final fee = asMap(s['org_creation_fee']);
    setState(() {
      _s = s;
      _error = null;
      _orgs = s['orgs_enabled'] != false;
      _sharing = s['sharing_enabled'] != false;
      final a = (fee['amount'] as num?) ?? 0;
      _amount.text = a == 0 ? '' : (a == a.roundToDouble() ? '${a.toInt()}' : a.toStringAsFixed(2));
      _currency = '${fee['currency'] ?? AppMarket.currencyCode}';
      _methods = {for (final m in (fee['methods'] as List? ?? const [])) '$m'};
      _zone = '${s['timezone'] ?? AppTime.fallbackZone}';
      _fmt = '${s['time_format'] ?? '12h'}';
      _maps = s['maps_enabled'] != false;
      _mapsKey.text = '${s['maps_web_key'] ?? ''}';
      _mapCenter.text = '${s['map_center'] ?? ''}';
      final acc = asMap(s['account_fee']);
      for (final r in accountFeeRoles) {
        _acc[r]!.take(asMap(acc[r]));
      }
      _accMethods = {for (final m in (acc['methods'] as List? ?? const [])) '$m'};
    });
  }

  Map<String, dynamic> get _accBody => {
        for (final r in accountFeeRoles) r: _acc[r]!.body,
        'methods': _accMethods.toList(),
      };

  bool get _accOn => _acc.values.any((d) => d.on);

  String? get _accError {
    for (final d in _acc.values) {
      if (d.on && (d.value == null || d.value! <= 0)) {
        return t('اكتب مبلغ رسوم الحساب (أكبر من صفر) أو أوقفها.', 'Enter the account fee (above 0) or switch it off.');
      }
    }
    if (_accOn && _accMethods.isEmpty) {
      return t('اختر طريقة دفع واحدة على الأقل لرسوم الحسابات.', 'Pick at least one payment method for account fees.');
    }
    return null;
  }

  bool get _accMethodsDirty {
    final acc = asMap(_s?['account_fee']);
    final saved = {for (final m in (acc['methods'] as List? ?? const [])) '$m'};
    return saved.length != _accMethods.length || !saved.containsAll(_accMethods);
  }

  bool get _accDirty {
    final acc = asMap(_s?['account_fee']);
    return _acc.entries.any((e) => e.value.differs(asMap(acc[e.key]))) || _accMethodsDirty;
  }

  /// An empty field is 0 (free); text that is not a non-negative number is an error, never a silent 0.
  double get _amountValue => cfgParseNumber(_amount.text) ?? 0;

  String? get _amountError {
    final txt = _amount.text.trim();
    if (txt.isEmpty) return null;
    final v = cfgParseNumber(txt);
    if (v == null || v < 0) {
      return t('أدخل مبلغاً صحيحاً (أرقام فقط، 0 = مجاني).', 'Enter a valid amount (numbers only, 0 = free).');
    }
    return null;
  }

  Map<String, dynamic> get _body => {
        'orgs_enabled': _orgs,
        'sharing_enabled': _sharing,
        'org_creation_fee': {'amount': _amountValue, 'currency': _currency, 'methods': _methods.toList()},
        'account_fee': _accBody,
        'timezone': _zone,
        'time_format': _fmt,
        if (_hasMaps) ...{
          'maps_enabled': _maps,
          'maps_web_key': _mapsKey.text.trim(),
          'map_center': _mapCenter.text.trim(),
        },
      };

  bool get _hasMaps => _s?.containsKey('maps_enabled') ?? false;

  bool get _mapsDirty {
    final s = _s;
    return s != null &&
        _hasMaps &&
        (_maps != (s['maps_enabled'] != false) ||
            _mapsKey.text.trim() != '${s['maps_web_key'] ?? ''}' ||
            _mapCenter.text.trim() != '${s['map_center'] ?? ''}');
  }

  bool get _orgFeeDirty {
    final fee = asMap(_s?['org_creation_fee']);
    return _amountValue != ((fee['amount'] as num?) ?? 0).toDouble() ||
        _currency != fee['currency'] ||
        _methods.length != (fee['methods'] as List? ?? const []).length ||
        !_methods.containsAll([for (final m in (fee['methods'] as List? ?? const [])) '$m']);
  }

  /// How many separate settings differ from the saved ones (the save bar's count).
  int get _changes {
    final s = _s;
    if (s == null) return 0;
    final acc = asMap(s['account_fee']);
    return [
      _orgs != (s['orgs_enabled'] != false),
      _sharing != (s['sharing_enabled'] != false),
      _orgFeeDirty,
      _zone != s['timezone'],
      _fmt != s['time_format'],
      _mapsDirty,
      _accMethodsDirty,
      for (final r in accountFeeRoles) _acc[r]!.differs(asMap(acc[r])),
    ].where((x) => x).length;
  }

  bool get _dirty => _changes > 0;

  void _undo() {
    final s = _s;
    if (s != null) _take(s);
  }

  /// "A new teacher pays 200 EGP, then waits for approval": what one role's new mode means.
  String _modeLine(String role) {
    final d = _acc[role]!;
    final v = d.value ?? 0;
    final fee = supMoney(v, d.currency);
    return 'a2d_new_${d.mode}'.tr.replaceAll('{who}', 'a2d_who_$role'.tr).replaceAll('{fee}', fee);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_amountError != null) {
      showAppNotice(_amountError!, error: true);
      return;
    }
    if (_accError != null) {
      showAppNotice(_accError!, error: true);
      return;
    }
    final wasOn = _s?['orgs_enabled'] != false;
    if (wasOn && !_orgs) {
      final ok = await appConfirm(context,
          danger: true,
          confirmLabel: t('إيقاف المؤسسات', 'Switch off'),
          message: t(
              'سيختفي كل ما يخص المؤسسات من التطبيق: لوحات المؤسسات، الانضمام، وطلبات الإنشاء. لن تُحذف أي بيانات وتعود كما هي عند إعادة التفعيل. متابعة؟',
              'Everything about organizations disappears from the app: dashboards, joining and creation requests. No data is deleted and it all comes back when you switch it on again. Continue?'));
      if (!ok) return;
    }
    if (_accDirty && mounted) {
      final acc = asMap(_s?['account_fee']);
      final changed = [for (final r in accountFeeRoles) if (_acc[r]!.differs(asMap(acc[r]))) r];
      final ok = await showSupConfirm(
        context,
        title: 'a2d_save_acc_title'.tr,
        message: 'a2d_save_acc_msg'.tr,
        confirmLabel: 'a2d_save'.tr,
        consequences: [
          for (final r in changed) SupConsequence(_modeLine(r)),
          SupConsequence('a2d_existing_kept'.tr),
          for (final r in changed)
            if (_acc[r]!.on && !modeCharges(AccountFeeDraft.modeOf(asMap(acc[r]))))
              SupConsequence('a2d_mid_signup_pay'.tr.replaceAll('{who}', 'a2d_whos_$r'.tr), warn: true)
            else if (!modeNeedsApproval(_acc[r]!.mode) && modeNeedsApproval(AccountFeeDraft.modeOf(asMap(acc[r]))))
              SupConsequence('a2d_waiting_let_in'.tr.replaceAll('{who}', 'a2d_whos_$r'.tr), warn: true),
        ],
      );
      if (!ok) return;
    }
    if (!mounted) return;
    setState(() => _saving = true);
    final r = await orgCall(() => ApiClient().put(_path, body: _body), ok: t('تم حفظ الإعدادات', 'Settings saved'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (r.ok) {
      _take(r.map);
      // apply to this device right away (other devices get a silent push)
      if (mounted) context.read<ThemeConfigProvider>().refresh();
    }
  }

  void _openFeatures() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFeaturesPage()));

  void _openFeedback() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFeedbackSettingsPage()));

  Future<void> _openReceipts(String purpose) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdminOrgFeePaymentsPage(purpose: purpose)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final accAwaiting = (s?['awaiting_account_fee_review'] as num?)?.toInt() ?? 0;
    final loaded = s != null;
    return ChangeNotifierProvider<AdminSettingsProvider>.value(
      value: _devices,
      child: Consumer<AdminSettingsProvider>(
        builder: (context, dev, _) => SupPage(
          kicker: 'a2_platform_kicker'.tr,
          headline: 'a2_settings_head'.tr,
          line: 'a2_settings_line'.tr,
          width: AppWidth.content,
          title: 'a2d_settings_title'.tr,
          onRefresh: _load,
          dirty: _canEdit && _dirty,
          actions: [
            SupHeroButton(
              label: 'a2d_change_log'.tr,
              icon: Icons.history_rounded,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAuditLogPage())),
            ),
            SupMoreButton(items: [
              SupMenuItem(label: t('قائمة الميزات', 'Feature list'), icon: Icons.toggle_on_rounded, onTap: _openFeatures),
              SupMenuItem(
                  label: t('بيانات تعلم المصحح الآلي', 'Grader learning data'), icon: Icons.tune_rounded, onTap: _openFeedback),
            ]),
          ],
          stats: [
            AppHeroStat(value: appNumber(accountFeeRoles.length), label: 'a2d_stat_roles'.tr),
            AppHeroStat(value: loaded ? appNumber(accAwaiting) : '—', label: 'a2d_stat_receipts'.tr),
            AppHeroStat(value: _zoneStat(_zone), label: 'a2d_stat_zone'.tr),
            AppHeroStat(value: dev.values.isEmpty ? '—' : appNumber(dev.maxDevices), label: 'a2d_stat_devices'.tr),
          ],
          tabs: [
            supTab('a2d_tab_acc'.tr),
            supTab('a2d_tab_region'.tr),
            supTab('a2d_tab_dev'.tr),
            supTab('a2d_tab_parents'.tr),
            supTab('a2d_tab_study'.tr),
          ],
          tab: _tab,
          onTab: (i) => setState(() {
            _tab = i;
            _seen.add(i);
          }),
          body: SupTabStack(index: _tab, children: [
            _platformTab(context, _accountsTab),
            _platformTab(context, _regionTab),
            _seen.contains(2) ? const DevicesSettingsForm(embedded: true) : const SizedBox.shrink(),
            _seen.contains(3)
                ? ChangeNotifierProvider<AdminParentLinkProvider>.value(
                    value: _parentLink,
                    child: const ParentLinkSettingsForm(embedded: true),
                  )
                : const SizedBox.shrink(),
            _seen.contains(4) ? const StudySettingsForm(embedded: true) : const SizedBox.shrink(),
          ]),
        ),
      ),
    );
  }

  /// A tab of this page's own settings: the error / loading states, else [content] over the save bar.
  Widget _platformTab(BuildContext context, List<Widget> Function(BuildContext) content) {
    if (_error != null) return cfgErrorState(_error, onRetry: _load);
    if (_s == null) return const AppListSkeleton(items: 5);
    return SupSaveDock(
      bar: _canEdit && _dirty
          ? SupSaveBar(
              count: _changes,
              busy: _saving,
              onUndo: _undo,
              onSave: _amountError == null ? _save : null,
            )
          : null,
      child: ListView(padding: SupPage.bodyPadding(context, fab: true, edge: true), children: [
        if (!_canEdit) ...[
          AppBanner(
              icon: Icons.visibility_rounded,
              text: t('عرض فقط — التعديل لمدير المنصة الأعلى.', 'Read only — only the super admin can change these.')),
          AppSpace.gapMd,
        ],
        ...content(context),
      ]),
    );
  }

  // ── 1. Opening accounts ─────────────────────────────────────────────────────

  List<Widget> _accountsTab(BuildContext context) {
    final methods = asMapList(_s!['available_methods']);
    final currencies = [for (final x in (_s!['currencies'] as List? ?? [AppMarket.currencyCode])) '$x'];
    final accAwaiting = (_s!['awaiting_account_fee_review'] as num?)?.toInt() ?? 0;
    final charging = [for (final r in accountFeeRoles) if (_acc[r]!.on) r];
    return [
      SupGrid(
        key: const ValueKey('platform.account_fee'),
        columns: 3,
        min: AppWidth.reading.max,
        children: [for (final r in accountFeeRoles) _roleCard(context, r)],
      ),
      AppSpace.gapMd,
      SupGrid(children: [
        if (charging.isEmpty)
          SupPanel(title: 'a2d_fee_title'.tr, children: [Text('a2d_fee_none'.tr, style: AppType.meta(context))])
        else
          for (final r in charging) _feeCard(context, r, currencies, methods),
        _receiptsCard(context, accAwaiting),
      ]),
      if (_accError != null && _accDirty) ...[AppSpace.gapXs, CfgFieldError(_accError!)],
      AppSpace.gapMd,
      _orgsCard(context, methods, currencies),
    ];
  }

  Widget _roleCard(BuildContext context, String role) {
    final c = context.colors;
    final d = _acc[role]!;
    final v = d.value;
    final enabled = _canEdit && !_saving;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg - AppSpace.xxs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SupGlyph(
              switch (role) {
                'parent' => Icons.people_outline_rounded,
                'student' => Icons.backpack_outlined,
                _ => Icons.person_outline_rounded,
              },
              supRoleTone(context)),
          AppSpace.gapSm,
          Expanded(
            child: Text(accountFeeRoleTitle(role),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
          ),
          if (d.on && v != null && v > 0) ...[
            AppSpace.gapXs,
            Flexible(child: SupTag('a2d_fee_tag'.tr.replaceAll('{fee}', supMoney(v, d.currency)), tone: c.kit.warn)),
          ],
        ]),
        AppSpace.gapXs,
        // a chip's touch box already keeps two lines apart
        Wrap(spacing: AppSpace.xs, children: [
          for (final m in registrationModes)
            AppChoiceChip(
              key: ValueKey('account_fee.$role.$m'),
              label: m == 'free' ? 'a2d_mode_free'.tr : registrationModeLabel(m),
              selected: d.mode == m,
              onTap: () {
                if (!enabled || d.mode == m) return;
                setState(() => d.mode = m);
              },
            ),
        ]),
        AppSpace.gapXs,
        Text(registrationModeHint(d.mode),
            key: ValueKey('account_fee.$role.hint'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
    );
  }

  Widget _feeCard(BuildContext context, String role, List<String> currencies, List<Map<String, dynamic>> methods) {
    final d = _acc[role]!;
    final enabled = _canEdit && !_saving;
    final names = [
      for (final m in methods)
        if (_accMethods.contains('${m['id']}')) t('${m['label_ar']}', '${m['label_en']}'),
    ];
    return SupPanel(title: 'a2d_fee_title_$role'.tr, children: [
      SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: [
        AbsorbPointer(
          absorbing: !enabled,
          child: AppNumberField.plain(
            key: ValueKey('account_fee.$role.amount'),
            controller: d.amount,
            label: 'a2d_amount'.tr,
            min: 0,
            decimals: 2,
            onChanged: (_) => setState(() {}),
          ),
        ),
        AbsorbPointer(
          absorbing: !enabled,
          child: AppPicker<String>(
            label: t('العملة', 'Currency'),
            value: d.currency,
            options: {for (final x in currencies) x: supCurrencyName(x)},
            onChanged: (x) => setState(() => d.currency = x ?? d.currency),
          ),
        ),
      ]),
      SupField(
        label: t('طرق الدفع المقبولة', 'Accepted payment methods'),
        child: SupBox(
          key: ValueKey('account_fee.$role.methods'),
          text: names.isEmpty ? 'a2d_pick_methods'.tr : names.join('، '),
          placeholder: names.isEmpty,
          onTap: enabled
              ? () => _pickMethods(
                  context, methods, _accMethods, {for (final x in _acc.values) if (x.on) x.currency})
              : null,
        ),
      ),
    ]);
  }

  /// The accepted payment methods of a fee as switches in a sheet ([selected] is that fee's set).
  Future<void> _pickMethods(BuildContext context, List<Map<String, dynamic>> methods, Set<String> selected,
      Set<String> currencies) async {
    await showAppSheet<void>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => AppSheetContent(
          title: t('طرق الدفع المقبولة', 'Accepted payment methods'),
          icon: Icons.payments_outlined,
          children: [
            for (final m in methods)
              _methodTile(ctx, m, selected: selected, currencies: currencies, onChanged: () {
                setSheet(() {});
                setState(() {});
              }),
            if (selected.isEmpty)
              AppBanner(
                  icon: Icons.warning_amber_rounded,
                  color: ctx.colors.warning,
                  text: t('اختر طريقة دفع واحدة على الأقل.', 'Pick at least one payment method.')),
          ],
        ),
      ),
    );
  }

  Widget _receiptsCard(BuildContext context, int awaiting) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    final title = awaiting > 0
        ? countText(awaiting,
            ar1: 'إيصال واحد ينتظر المراجعة',
            ar2: 'إيصالان ينتظران المراجعة',
            arFew: '{n} إيصالات تنتظر المراجعة',
            arMany: '{n} إيصالًا ينتظر المراجعة',
            en1: '1 receipt waiting for review',
            en: '{n} receipts waiting for review')
        : 'a2d_receipts_none'.tr;
    return SupPanel(title: t('إيصالات رسوم الحسابات', 'Account fee receipts'), children: [
      Semantics(
        button: true,
        label: title,
        excludeSemantics: true,
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.strong)),
          child: InkWell(
            key: const ValueKey('platform.account_receipts'),
            borderRadius: radius,
            onTap: () => _openReceipts('account'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm),
              child: Row(children: [
                SupGlyph(Icons.receipt_long_outlined, awaiting > 0 ? supRoleTone(context) : c.kit.ok),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, style: AppType.bodyStrong(context)),
                    Text(t('كل المدفوعات والتحويلات', 'Every payment and transfer'), style: AppType.meta(context)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
              ]),
            ),
          ),
        ),
      ),
      Text('a2d_receipts_note'.tr, style: AppType.meta(context)),
    ]);
  }

  /// Organizations (not in the reference, kept): the master switch, data sharing, the creation fee and its receipts.
  Widget _orgsCard(BuildContext context, List<Map<String, dynamic>> methods, List<String> currencies) {
    final c = context.colors;
    final awaiting = (_s!['awaiting_fee_review'] as num?)?.toInt() ?? 0;
    final free = _amountValue <= 0;
    final amountError = _amountError;
    final enabled = _canEdit && !_saving;
    return SupPanel(
      title: t('المؤسسات', 'Organizations'),
      gap: 0,
      children: [
        Text(t('الجامعات والكليات والمعاهد على المنصة.', 'Universities, faculties and institutes on the platform.'),
            style: AppType.meta(context)),
        SupSwitchRow(
          title: t('تفعيل المؤسسات على المنصة', 'Organizations on this platform'),
          subtitle: _orgs
              ? t('تظهر لوحات المؤسسات والانضمام وطلبات الإنشاء.', 'Org dashboards, joining and creation requests are available.')
              : t('مخفية بالكامل لكل المستخدمين — البيانات محفوظة.', 'Hidden for everyone — all data is kept.'),
          value: _orgs,
          last: !_orgs,
          onChanged: enabled ? (v) => setState(() => _orgs = v) : null,
        ),
        if (_orgs)
          SupSwitchRow(
            key: const ValueKey('platform.sharing'),
            title: t('مشاركة البيانات بين المؤسسات', 'Data sharing between organizations'),
            subtitle: _sharing
                ? t('يقرر مدير كل مؤسسة ما يشاركه؛ يمكن إيقافها لمؤسسة بعينها من صفحة المؤسسة.', 'Each organization admin decides what to share; it can be switched off per organization from its page.')
                : t('لا تُشارك أي بيانات بين المؤسسات ولا يعمل التحقق من الخريجين.', 'Nothing is shared between organizations and graduate verification is off.'),
            value: _sharing,
            onChanged: enabled ? (v) => setState(() => _sharing = v) : null,
          ),
        if (_orgs)
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AppSpace.gapMd,
                  Text(t('رسوم طلب إنشاء مؤسسة', 'Organization creation fee'), style: AppType.bodyStrong(context)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                      t('تُدفع قبل إرسال الطلب. صفر = مجاني. دفعة واحدة تغطي طلباً واحداً، وإن رُفض الطلب تبقى صالحة لإعادة إرساله.',
                          'Paid before sending the request. 0 = free. One payment covers one request; if it is turned down, the payment stays valid for re-submitting it.'),
                      style: AppType.meta(context)),
                  AppSpace.gapSm,
                  SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: [
                    AbsorbPointer(
                      absorbing: !_canEdit,
                      child: AppNumberField.plain(
                          key: const ValueKey('platform.org_fee'),
                          controller: _amount,
                          label: t('المبلغ', 'Amount'),
                          min: 0,
                          decimals: 2,
                          onChanged: (_) => setState(() {})),
                    ),
                    AbsorbPointer(
                      absorbing: !_canEdit,
                      child: AppPicker<String>(
                        label: t('العملة', 'Currency'),
                        value: _currency,
                        options: {for (final x in currencies) x: supCurrencyName(x)},
                        onChanged: (v) => setState(() => _currency = v ?? _currency),
                      ),
                    ),
                  ]),
                  if (amountError != null) CfgFieldError(amountError),
                  if (!free) ...[
                    AppSpace.gapSm,
                    Text(t('طرق الدفع المقبولة', 'Accepted payment methods'), style: AppType.label(context)),
                    const SizedBox(height: AppSpace.xxs),
                    for (final m in methods)
                      _methodTile(context, m, selected: _methods, currencies: {_currency}, onChanged: () => setState(() {})),
                    if (_methods.isEmpty)
                      AppBanner(icon: Icons.warning_amber_rounded, color: c.warning, text: t('اختر طريقة دفع واحدة على الأقل.', 'Pick at least one payment method.')),
                  ],
                  AppSpace.gapSm,
                  AppActionCard(
                    icon: Icons.receipt_long_rounded,
                    title: t('إيصالات الرسوم', 'Fee receipts'),
                    subtitle: awaiting > 0
                        ? t('${appNumber(awaiting)} بانتظار المراجعة', '$awaiting waiting for review')
                        : t('كل المدفوعات والتحويلات', 'Every payment and transfer'),
                    color: awaiting > 0 ? c.warning : c.primary,
                    onTap: () => _openReceipts('org'),
                  ),
                ]),
      ],
    );
  }

  // ── 2. Time & region ────────────────────────────────────────────────────────

  List<Widget> _regionTab(BuildContext context) {
    final c = context.colors;
    final options = <String, String>{for (final z in AppTime.zones) z.id: '${z.label} (${_gmt(z.id)})'};
    if (!options.containsKey(_zone)) options[_zone] = _zone;
    final hero = c.kit.role(AppAreaScope.roleOf(context) ?? AppRoleAccent.superAdmin);
    final now = DateTime.now().toUtc();
    return [
      SupGrid(children: [
        SupPanel(title: 'a2d_tab_region'.tr, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AbsorbPointer(
              absorbing: !_canEdit,
              child: AppPicker<String>(
                key: const ValueKey('platform.zone'),
                label: t('المنطقة الزمنية', 'Timezone'),
                value: _zone,
                options: options,
                onChanged: (v) => setState(() => _zone = v ?? _zone),
              ),
            ),
            Text('a2d_zone_help'.tr, style: AppType.meta(context)),
          ]),
          AppSpace.gapXs,
          Text('a2d_clock_shape'.tr,
              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          SupSegment<String>(
            options: {
              '12h': 'a2d_clock_12'.tr.replaceAll('{t}', AppTime.clockMinutes(17 * 60 + 30, h24: false)),
              '24h': 'a2d_clock_24'.tr.replaceAll('{t}', AppTime.clockMinutes(17 * 60 + 30, h24: true)),
            },
            value: _fmt == '24h' ? '24h' : '12h',
            onChanged: _canEdit ? (v) => setState(() => _fmt = v) : null,
          ),
        ]),
        SupDarkPanel(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('a2d_now_on_platform'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            AppSpace.gapXs,
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_clockIn(now, _zone, _fmt == '24h'),
                  key: const ValueKey('platform.clock'),
                  style: AppType.display(context).copyWith(color: hero.b, fontSize: _clockSize, height: 1.15, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(_dateIn(now, _zone),
                textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
          ]),
        ),
      ]),
      if (_hasMaps) ...[AppSpace.gapMd, _mapsPanel(context)],
    ];
  }

  Widget _mapsPanel(BuildContext context) => SupPanel(title: t('خريطة العنوان', 'Address map'), children: [
        AppSwitchTile(
          key: const ValueKey('platform.maps'),
          icon: Icons.map_outlined,
          title: t('اختيار العنوان من الخريطة', 'Choose the address on a map'),
          subtitle: t('يظهر الزر فقط في التطبيق الذي له مفتاح خرائط.', 'The button appears only in an app that has a Maps key.'),
          value: _maps,
          onChanged: _canEdit ? (v) => setState(() => _maps = v) : null,
        ),
        AppField(
          key: const ValueKey('platform.maps_key'),
          controller: _mapsKey,
          label: t('مفتاح خرائط Google لتطبيق الويب', 'Google Maps key of the web app'),
          helper: t('مفتاح Maps JavaScript API مقيَّد بعنوان الموقع. فارغ = لا خريطة على الويب.',
              'A Maps JavaScript API key restricted to the site address. Empty = no map on the web.'),
          ltr: true,
          enabled: _canEdit,
          onChanged: (_) => setState(() {}),
        ),
        AppField(
          key: const ValueKey('platform.map_center'),
          controller: _mapCenter,
          label: t('مركز الخريطة الافتراضي (اختياري)', 'Default map centre (optional)'),
          hint: '24.7136,46.6753,11',
          helper: t('خط العرض، خط الطول، التقريب. فارغ = عاصمة الدولة الافتراضية.',
              'Latitude, longitude, zoom. Empty = the capital of the default country.'),
          ltr: true,
          enabled: _canEdit,
          onChanged: (_) => setState(() {}),
        ),
      ]);

  /// The platform clock's figures (the reference's 52 px).
  static const double _clockSize = 52;

  /// "Cairo +2": the zone's city and its offset, short enough for a hero figure.
  static String _zoneStat(String zone) {
    final label = AppTime.zoneInfo(zone).label;
    final city = RegExp(r'\(([^)]+)\)').firstMatch(label)?.group(1) ?? label;
    return appDigits('$city ${_gmt(zone).replaceFirst('GMT', '')}').trim();
  }

  /// "GMT+3" of [zone] right now.
  static String _gmt(String zone) {
    AppTime.toZone(DateTime.now().toUtc()); // makes sure the timezone database is loaded
    try {
      final o = tz.getLocation(zone).currentTimeZone.offset.inMinutes;
      final h = o ~/ 60, m = (o % 60).abs();
      return 'GMT${o < 0 ? '-' : '+'}${h.abs()}${m == 0 ? '' : ':${m.toString().padLeft(2, '0')}'}';
    } catch (_) {
      return 'GMT';
    }
  }

  static tz.TZDateTime? _wall(DateTime utc, String zone) {
    AppTime.toZone(utc);
    try {
      return tz.TZDateTime.from(utc, tz.getLocation(zone));
    } catch (_) {
      return null;
    }
  }

  /// The clock in [zone] (a preview: the app's own zone is not touched).
  static String _clockIn(DateTime utc, String zone, bool h24) {
    final w = _wall(utc, zone) ?? utc.toLocal();
    return AppTime.clockMinutes(w.hour * 60 + w.minute, h24: h24);
  }

  static String _dateIn(DateTime utc, String zone) {
    final w = _wall(utc, zone);
    return AppTime.wall(w == null ? utc : DateTime(w.year, w.month, w.day), pattern: 'EEEE d MMMM y');
  }

  /// One payment method of a fee: [selected] is that fee's set, [currencies] the currencies it charges in.
  Widget _methodTile(BuildContext context, Map<String, dynamic> m,
      {required Set<String> selected, required Set<String> currencies, required VoidCallback onChanged}) {
    final c = context.colors;
    final id = '${m['id']}';
    final needs = m['currency'] as String?;
    final wrongCurrency = needs != null && currencies.any((x) => x != needs);
    final ready = m['ready'] == true;
    final note = wrongCurrency
        ? t('تتعامل بعملة $needs فقط', 'Charges in $needs only')
        : !ready
            ? (m['reason'] == 'disabled'
                ? t('متوقفة من إعدادات طرق الدفع', 'Switched off in payment methods')
                : t('غير مهيأة على الخادم', 'Not configured on the server'))
            : (m['kind'] == 'card' ? t('دفع فوري بالبطاقة', 'Instant card payment') : t('يراجع فريق المنصة الإيصال', 'The platform team reviews the receipt'));
    final selectable = _canEdit && !wrongCurrency;
    return AppSwitchTile(
      key: ValueKey('platform.method.$id'),
      dense: true,
      icon: m['kind'] == 'card' ? Icons.credit_card_rounded : Icons.account_balance_rounded,
      title: t('${m['label_ar']}', '${m['label_en']}'),
      subtitleWidget: Text(note,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context).copyWith(color: (wrongCurrency || !ready) ? c.warning : c.textLight)),
      value: selected.contains(id) && !wrongCurrency,
      onChanged: selectable
          ? (v) {
              v ? selected.add(id) : selected.remove(id);
              onChanged();
            }
          : null,
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Fee receipts / payments
// ═════════════════════════════════════════════════════════════════════════════

class AdminOrgFeePaymentsPage extends StatefulWidget {
  /// `org` (organization-creation fees) or `account` (teacher / parent account fees, D-1120).
  final String purpose;

  const AdminOrgFeePaymentsPage({super.key, this.purpose = 'org'});

  @override
  State<AdminOrgFeePaymentsPage> createState() => _AdminOrgFeePaymentsPageState();
}

class _AdminOrgFeePaymentsPageState extends State<AdminOrgFeePaymentsPage> {
  String _status = 'review';
  List<Map<String, dynamic>>? _items;
  ApiException? _error;
  bool _deciding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [keep]: a refresh (pull, after a decision) leaves the rows on screen — the skeleton is only for the first load
  /// and for a changed filter.
  Future<void> _load({bool keep = false}) async {
    if (!keep) {
      setState(() {
        _items = null;
        _error = null;
      });
    }
    final r = await orgCall(() => ApiClient().get('$_path/org-fee/payments',
        queryParams: {if (_status.isNotEmpty) 'status': _status, 'size': 100, 'purpose': widget.purpose}), quiet: true);
    if (!mounted) return;
    if (!r.ok && _items != null && keep) {
      showAppNotice(orgErrorText(r.error!), error: true);
      return;
    }
    setState(() {
      _items = r.ok ? asMapList(r.map['items']) : null;
      _error = r.ok ? null : r.error;
    });
  }

  Future<void> _decide(Map<String, dynamic> p, bool approve) async {
    if (_deciding) return;
    final note = TextEditingController();
    final ok = await showAppSheet<bool>(context, (ctx) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.lg),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppSheetHeader(approve ? t('اعتماد الدفعة', 'Approve payment') : t('رفض الإيصال', 'Reject receipt')),
            AppField(controller: note, label: approve ? t('ملاحظة (اختياري)', 'Note (optional)') : t('السبب — يراه المتقدم', 'Reason — the applicant sees it'), maxLines: 2),
            AppSpace.gapSm,
            AppButton.primary(
                label: approve ? t('اعتماد', 'Approve') : t('رفض', 'Reject'),
                icon: approve ? Icons.check_rounded : Icons.close_rounded,
                onPressed: () => Navigator.pop(ctx, true)),
          ]),
        ));
    final text = note.text.trim();
    disposeAfterRoute([note]);
    if (ok != true || !mounted) return;
    setState(() => _deciding = true);
    final r = await orgCall(
        () => ApiClient().post(
            '$_path/org-fee/payments/${p['id']}/${approve ? 'approve' : 'reject'}',
            body: {'note': text}, queryParams: {'purpose': widget.purpose}),
        ok: approve ? t('تم الاعتماد', 'Approved') : t('تم الرفض', 'Rejected'));
    if (!mounted) return;
    setState(() => _deciding = false);
    if (r.ok) _load(keep: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final filters = {
      'review': t('بانتظار المراجعة', 'Waiting review'),
      'paid': t('مدفوعة', 'Paid'),
      'pending': t('دفع إلكتروني لم يكتمل', 'Online, unfinished'),
      'rejected': t('مرفوضة', 'Rejected'),
      '': t('الكل', 'All'),
    };
    return SupPage(
        kicker: 'a2_platform_kicker'.tr, headline: 'a2_fee_receipts_head'.tr,
        title: widget.purpose == 'account'
          ? t('إيصالات رسوم الحسابات', 'Account fee receipts')
          : t('إيصالات رسوم المؤسسات', 'Organization fee receipts'),
        onRefresh: () => _load(keep: _items != null),
        body: Column(children: [
        // no fixed height: the chips grow with the text size
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.fromLTRB(AppSpace.gutter(MediaQuery.sizeOf(context).width), AppSpace.sm, AppSpace.md, AppSpace.xs),
          child: Row(children: [
            for (final f in filters.entries)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                child: AppChoiceChip(label: f.value, selected: _status == f.key, onTap: () {
                  _status = f.key;
                  _load();
                }),
              ),
          ]),
        ),
        Expanded(
          child: _items == null
              ? (_error != null ? cfgErrorState(_error, onRetry: _load) : const AppListSkeleton())
              : _items!.isEmpty
                  ? AppEmpty(icon: Icons.inbox_rounded, title: t('لا شيء هنا', 'Nothing here'))
                  : AppRefresh(
                      onRefresh: () => _load(keep: true),
                      child: ListView.separated(
                        padding: AdminPage.bodyPadding(context),
                        itemCount: _items!.length,
                        separatorBuilder: (_, _) => AppSpace.gapSm,
                        itemBuilder: (_, i) {
                          final p = _items![i];
                          final st = '${p['status']}';
                          final tone = switch (st) {
                            'paid' => AppTone.success,
                            'review' => AppTone.warning,
                            'rejected' || 'failed' => AppTone.danger,
                            _ => AppTone.neutral,
                          };
                          return AppCard(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${p['sender_name'] ?? p['user_name'] ?? p['email'] ?? '#${p['id']}'}',
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
                              const SizedBox(height: AppSpace.xxs),
                              Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: filters[st] ?? st, tone: tone)),
                              const SizedBox(height: AppSpace.xs),
                              Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, children: [
                                Text(supMoney(p['amount'], '${p['currency']}'), style: AppType.label(context).copyWith(color: c.primary)),
                                Text('${p['method']}', style: AppType.meta(context)),
                                if (p['email'] != null) Text('${p['email']}', style: AppType.meta(context)),
                                if (p['transfer_reference'] != null) Text('#${p['transfer_reference']}', style: AppType.meta(context)),
                                if (p['created_at'] != null)
                                  Text(AppTime.dateTime(orgParseUtc(p['created_at'])!), style: AppType.meta(context)),
                                if (p['org_id'] != null) Text(t('استُخدمت لطلب #${p['org_id']}', 'Used by request #${p['org_id']}'), style: AppType.meta(context)),
                              ]),
                              if (p['proof_image_url'] != null) ...[
                                AppSpace.gapSm,
                                ClipRRect(
                                  borderRadius: AppRadius.cardAll,
                                  child: Image.network('${p['proof_image_url']}', height: 160, width: double.infinity, fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const SizedBox.shrink()),
                                ),
                              ],
                              if (st == 'review' || st == 'pending') ...[
                                AppSpace.gapSm,
                                LayoutBuilder(builder: (context, box) {
                                  final approveBtn = AppButton.primary(expand: true, label: t('اعتماد', 'Approve'), icon: Icons.check_rounded, onPressed: _deciding ? null : () => _decide(p, true));
                                  final rejectBtn = AppButton.secondary(expand: true, label: t('رفض', 'Reject'), icon: Icons.close_rounded, onPressed: _deciding ? null : () => _decide(p, false));
                                  // side by side only when both fit; stacked on a phone
                                  if (box.maxWidth < 360) return Column(children: [approveBtn, AppSpace.gapXs, rejectBtn]);
                                  return Row(children: [Expanded(child: approveBtn), AppSpace.gapXs, Expanded(child: rejectBtn)]);
                                }),
                              ],
                            ]),
                          );
                        },
                      ),
                    ),
        ),
      ]),
      );
  }
}
