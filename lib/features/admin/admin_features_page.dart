// lib/features/admin/admin_features_page.dart
//
// Feature catalog (super admin / admins): every switchable part of the app in ONE grouped list.
//   • search (name / key / description), filters: group · on/off · "organization admins may manage"
//   • the switch = shown / hidden on every platform; the detail sheet has per-platform control, the admin grant,
//     the organization grant, the description, and delete (features added from here only)
//   • "Add feature": key + Arabic / English names + group (existing or new) + description + grants
// A feature switched OFF here disappears for everyone — organization admins can never switch it back on.
// The super admin sees the AI controls first (admin_ai_controls.dart, D-780): the same keys, switched on every platform.
// The app bar opens the app features guide (admin_feature_guide.dart): user-level features built on these switches,
// with what the app assistant explains about each.
// Drawn as the reference's SupPlatform `tab=feats`: one card with the search, the filters and "New feature", a table
// (feature · group · where it shows · state · switch; a card per row on a phone), and the feature sheet (`sheet=feat`).
// `embedded: true` is the Modules page's Features tab.
//
// GET/POST /api/v1/admin/features/catalog · PUT …/catalog/{key}/org-manageable · PUT …/catalog/{key}/description ·
// DELETE …/catalog/{key} · PUT /api/v1/admin/features/{key} {hidden, platforms} · PUT /api/v1/admin/features/{key}/access
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';

import '../org/org_v3.dart';
import 'admin_ai_controls.dart' show AiControlsSection;
import 'admin_common.dart' show asMap, asMapList, t;
import 'admin_feature_guide.dart' show AdminFeatureGuidePage;
import 'admin_labels.dart' show disposeAfterRoute;
import 'feature_user_access_sheet.dart' show showFeatureUserAccess;
import 'cfg_common.dart';
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart';

const _catalog = '/api/v1/admin/features/catalog';
const _features = '/api/v1/admin/features';
Map<String, String> get _platformNames => {'android': t('أندرويد', 'Android'), 'ios': t('آيفون', 'iPhone'), 'web': t('الويب', 'Web')};

class AdminFeaturesPage extends StatefulWidget {
  const AdminFeaturesPage({super.key, this.embedded = false, this.onChanged});

  /// The list only (the Features tab of the Modules page): no frame, no AI controls (they have their own tab).
  final bool embedded;

  /// After a load or a change (the host's figures).
  final ValueChanged<Map<String, dynamic>>? onChanged;

  @override
  State<AdminFeaturesPage> createState() => _AdminFeaturesPageState();
}

enum _State { all, on, off }

class _AdminFeaturesPageState extends State<AdminFeaturesPage> {
  Map<String, dynamic>? _data;
  ApiException? _error;
  String _q = '';
  String? _group;
  _State _state = _State.all;
  bool _orgOnly = false;
  final Set<String> _busy = {};

  bool get _super => _data?['is_super_admin'] == true;
  List<Map<String, dynamic>> get _items => asMapList(_data?['items']);
  List<Map<String, dynamic>> get _tabs => asMapList(_data?['tabs']);
  List<String> get _platforms => [for (final p in (_data?['platforms'] as List? ?? const ['android', 'ios', 'web'])) '$p'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The AI controls section reloads with the list (D-802): pull-to-refresh, or a key switched in the list below.
  int _aiGeneration = 0;

  Future<void> _refresh() {
    setState(() => _aiGeneration++);
    return _load();
  }

  Future<void> _load() async {
    final r = await orgCall(() => ApiClient().get(_catalog), quiet: true);
    if (!mounted) return;
    // a failed refresh keeps the loaded list: a notice, never an empty page
    if (!r.ok && _data != null) {
      showAppNotice(orgErrorText(r.error!), error: true);
      return;
    }
    setState(() {
      if (r.ok) {
        _data = r.map;
        _error = null;
      } else {
        _error = r.error;
      }
    });
    if (r.ok) widget.onChanged?.call(r.map);
  }

  void _take(OrgCall r) {
    if (r.ok && r.map['items'] is List) {
      setState(() => _data = r.map);
      widget.onChanged?.call(r.map);
    }
  }

  String _title(Map<String, dynamic> f) {
    final s = t('${f['title_ar'] ?? ''}', '${f['title_en'] ?? ''}').trim();
    return s.isEmpty ? '${f['key']}' : s;
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _q.trim().toLowerCase();
    return _items.where((f) {
      if (_group != null && f['tab'] != _group) return false;
      final hidden = f['hidden'] == true;
      if (_state == _State.on && hidden) return false;
      if (_state == _State.off && !hidden) return false;
      if (_orgOnly && f['org_manageable'] != true) return false;
      if (q.isEmpty) return true;
      return '${f['key']} ${f['title_ar']} ${f['title_en']} ${f['description_ar'] ?? ''} ${f['description_en'] ?? ''}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  // ── actions ───────────────────────────────────────────────────────────────

  Future<void> _setVisible(Map<String, dynamic> f, bool visible, {List<String>? platforms}) async {
    final key = '${f['key']}';
    if (_busy.contains(key)) return;
    if (!visible) {
      // switching a feature OFF hides it in every app immediately: say which one, and for whom
      final hiddenNow = {for (final p in (f['platforms'] as List? ?? const [])) '$p'};
      final everywhere = (platforms ?? _platforms).toSet().union(hiddenNow).containsAll(_platforms);
      if (everywhere) {
        final ok = await appConfirm(context,
            danger: true,
            confirmLabel: t('إخفاء', 'Hide'),
            message: t('إخفاء «${_title(f)}» عن كل المستخدمين؟ سيختفي من كل التطبيقات فوراً، ولا يستطيع مديرو المؤسسات إعادته.',
                'Hide "${_title(f)}" for everyone? It disappears from every app immediately and organization admins cannot bring it back.'));
        if (!ok || !mounted) return;
      }
    }
    setState(() => _busy.add(key));
    final r = await orgCall(() => ApiClient().put('$_features/${Uri.encodeComponent(key)}',
        body: {'hidden': !visible, 'platforms': platforms}));
    if (!mounted) return;
    setState(() => _busy.remove(key));
    if (r.ok) {
      _aiGeneration++;
      setState(() {
        final cur = {for (final p in (f['platforms'] as List? ?? const [])) '$p'};
        final targets = platforms ?? _platforms;
        visible ? cur.removeAll(targets) : cur.addAll(targets);
        f['platforms'] = cur.toList()..sort();
        f['hidden'] = cur.isNotEmpty;
        f['hidden_everywhere'] = cur.length >= _platforms.length;
      });
      final d = _data;
      if (d != null) widget.onChanged?.call(d);
    }
  }

  Future<void> _setAccess(Map<String, dynamic> f, bool allow) async {
    final id = 'access:${f['key']}';
    if (!_busy.add(id)) return;
    final r = await orgCall(() => ApiClient().put('$_features/${Uri.encodeComponent('${f['key']}')}/access', body: {'allow_to_admin': allow}));
    _busy.remove(id);
    if (r.ok && mounted) setState(() => f['allow_to_admin'] = allow);
  }

  Future<void> _setOrg(Map<String, dynamic> f, bool on) async {
    final id = 'org:${f['key']}';
    if (!_busy.add(id)) return;
    final r = await orgCall(() => ApiClient().put('$_catalog/${Uri.encodeComponent('${f['key']}')}/org-manageable', body: {'org_manageable': on}),
        ok: on ? t('يمكن لمديري المؤسسات التحكم بها الآن', 'Organization admins can control it now') : t('أصبحت بيد المنصة فقط', 'Now controlled by the platform only'));
    _busy.remove(id);
    _take(r);
    if (r.ok) f['org_manageable'] = on;
  }

  Future<void> _delete(Map<String, dynamic> f) async {
    final ok = await appConfirm(context,
        danger: true,
        confirmLabel: t('حذف', 'Delete'),
        message: t('حذف «${_title(f)}» نهائياً؟ سيُزال من القائمة ومن إعدادات كل المؤسسات.',
            'Delete "${_title(f)}" for good? It is removed from the list and from every organization\'s settings.'));
    if (!ok) return;
    _take(await orgCall(() => ApiClient().delete('$_catalog/${Uri.encodeComponent('${f['key']}')}'), ok: t('تم الحذف', 'Deleted')));
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final body = _error != null
        ? cfgErrorState(_error, onRetry: _load)
        : _data == null
            ? const AppListSkeleton(items: 8)
            : _list(context);
    if (widget.embedded) return body;
    return SupPage(
      kicker: 'a2_modules_kicker'.tr,
      headline: 'a2_features_head'.tr,
      helpPageId: 'admin.features',
      width: AppWidth.wide,
      title: t('الميزات', 'Features'),
      onRefresh: _refresh,
      body: body,
      actions: [
        AppIconButton(
            onHero: true,
            tooltip: t('دليل ميزات التطبيق (للمساعد)', 'App features guide (assistant)'),
            icon: Icons.menu_book_rounded,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFeatureGuidePage()))),
      ],
    );
  }

  Map<String, String> get _groupNames => {for (final tb in _tabs) '${tb['id']}': t('${tb['title_ar']}', '${tb['title_en']}')};

  String _groupOf(Map<String, dynamic> f) =>
      _groupNames['${f['tab']}'] ?? t('${f['tab_ar'] ?? f['tab'] ?? ''}', '${f['tab_en'] ?? f['tab'] ?? ''}');

  /// "All platforms", "Android, iOS", or "—" (hidden everywhere).
  String _placesOf(Map<String, dynamic> f) {
    final off = {for (final p in (f['platforms'] as List? ?? const [])) '$p'};
    final on = [for (final p in _platforms) if (!off.contains(p)) p];
    if (on.isEmpty) return '—';
    if (on.length == _platforms.length) return 'a2d_all_platforms'.tr;
    return on.map((p) => _platformNames[p] ?? p).join('، ');
  }

  (String, AppTone) _statusOf(Map<String, dynamic> f) {
    final plats = f['platforms'] as List? ?? const [];
    if (f['hidden_everywhere'] == true || (f['hidden'] == true && plats.length >= _platforms.length)) {
      return ('a2d_st_hidden'.tr, AppTone.danger);
    }
    if (plats.isNotEmpty) return ('a2d_st_partial'.tr, AppTone.warning);
    return ('a2d_st_shown'.tr, AppTone.success);
  }

  Widget _list(BuildContext context) {
    final c = context.colors;
    final shown = _filtered;
    final counts = asMap(_data!['counts']);
    final hiddenCount = (counts['hidden'] as num?)?.toInt() ?? _items.where((f) => f['hidden'] == true).length;
    final gutter = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.reading.max;
    const pad = SupPanel.pad;
    final edge = BorderSide(color: c.divider, width: AppBorder.hairline);
    final radius = Radius.circular(AppRadius.card);

    final filters = (_group == null ? 0 : 1) + (_orgOnly ? 1 : 0);
    final search = AppSearchField(
      hint: t('الاسم أو المفتاح أو الوصف', 'Name, key or description'),
      dense: true,
      onChanged: (v) => setState(() => _q = v),
    );
    final buttons = <Widget>[
      AppChoiceChip(label: t('الكل', 'All'), selected: _state == _State.all, onTap: () => setState(() => _state = _State.all)),
      AppChoiceChip(label: t('ظاهرة', 'Shown'), selected: _state == _State.on, onTap: () => setState(() => _state = _State.on)),
      AppChoiceChip(
          label: t('مخفية', 'Hidden'),
          count: hiddenCount == 0 ? null : hiddenCount,
          selected: _state == _State.off,
          onTap: () => setState(() => _state = _State.off)),
      AppChoiceChip(
          key: const ValueKey('features.filter'),
          label: t('تصفية', 'Filter'),
          icon: Icons.tune_rounded,
          count: filters == 0 ? null : filters,
          selected: filters > 0,
          onTap: _openFilter),
      if (_super)
        AppButton.secondary(
            key: const ValueKey('features.new'),
            label: t('ميزة جديدة', 'New feature'),
            icon: Icons.add_rounded,
            size: AppButtonSize.sm,
            onPressed: _openCreate),
    ];
    final tools = wide
        ? Row(children: [
            Expanded(child: search),
            for (final b in buttons) ...[AppSpace.gapXs, b],
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            search,
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: buttons),
          ]);

    Widget head = Container(
      padding: const EdgeInsets.fromLTRB(pad, pad, pad, AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.vertical(top: radius),
        border: Border(top: edge, left: edge, right: edge),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_super && !widget.embedded) ...[AiControlsSection(onChanged: _load, generation: _aiGeneration), AppSpace.gapMd],
        tools,
        if (wide && shown.isNotEmpty) ...[
          AppSpace.gapSm,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.strong))),
            child: DefaultTextStyle.merge(
              style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700),
              child: Row(children: [
                Expanded(flex: 20, child: Text('a2d_col_feature'.tr)),
                Expanded(flex: 10, child: Text('a2d_col_group'.tr)),
                Expanded(flex: 13, child: Text('a2d_col_places'.tr)),
                Expanded(flex: 8, child: Text('a2d_col_status'.tr)),
                const SizedBox(width: AppTouch.primary),
              ]),
            ),
          ),
        ],
      ]),
    );

    return AppRefresh(
      onRefresh: _refresh,
      child: CustomScrollView(primary: true, slivers: [
        SliverPadding(padding: EdgeInsets.fromLTRB(gutter, widget.embedded ? 0 : AppSpace.md, gutter, 0), sliver: SliverToBoxAdapter(child: head)),
        if (shown.isEmpty)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverToBoxAdapter(
              child: Container(
                decoration: BoxDecoration(color: c.cardBg, border: Border(left: edge, right: edge)),
                child: AppEmpty(
                    icon: Icons.search_off_rounded,
                    title: t('لا توجد ميزات مطابقة', 'No matching features'),
                    actionLabel: t('امسح التصفية', 'Clear filters'),
                    onAction: () => setState(() {
                          _q = '';
                          _group = null;
                          _state = _State.all;
                          _orgOnly = false;
                        })),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) => Container(
                padding: const EdgeInsets.symmetric(horizontal: pad - AppSpace.sm),
                decoration: BoxDecoration(color: c.cardBg, border: Border(left: edge, right: edge)),
                child: wide ? _row(context, shown[i]) : _rowCard(context, shown[i]),
              ),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, AppSpace.xxl),
          sliver: SliverToBoxAdapter(
            child: Container(
              height: pad,
              decoration: BoxDecoration(
                color: c.cardBg,
                borderRadius: BorderRadius.vertical(bottom: radius),
                border: Border(bottom: edge, left: edge, right: edge),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// The two rarer filters: the group and what organization admins may control.
  Future<void> _openFilter() => showAppSheet<void>(
        context,
        (ctx) => StatefulBuilder(builder: (ctx, set) {
          void change(VoidCallback fn) {
            setState(fn);
            set(() {});
          }

          return SupSheet(
            title: t('تصفية الميزات', 'Filter features'),
            footer: [
              AppButton.primary(label: t('تم', 'Done'), icon: Icons.check_rounded, onPressed: () => Navigator.pop(ctx)),
              AppButton.secondary(
                  label: t('مسح', 'Clear'),
                  onPressed: () => change(() {
                        _group = null;
                        _orgOnly = false;
                      })),
            ],
            children: [
              AppPicker<String>(
                label: t('المجموعة', 'Group'),
                value: _group,
                allowNone: true,
                noneLabel: t('كل المجموعات', 'All groups'),
                options: {
                  for (final tb in _tabs)
                    '${tb['id']}': [_groupNames['${tb['id']}'], if (tb['count'] is num) '(${appNumber(tb['count'] as num)})'].join(' '),
                },
                onChanged: (v) => change(() => _group = v),
              ),
              SupSwitchRow(
                title: t('التي تتحكم بها المؤسسات فقط', 'Only those organizations control'),
                value: _orgOnly,
                last: true,
                onChanged: (v) => change(() => _orgOnly = v),
              ),
            ],
          );
        }),
      );

  Widget _toggle(Map<String, dynamic> f) => AppSwitch(
        value: f['hidden'] != true,
        semanticLabel: _title(f),
        onChanged: _busy.contains('${f['key']}') ? null : (v) => _setVisible(f, v),
      );

  Widget _nameCell(BuildContext context, Map<String, dynamic> f) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(_title(f), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        Text('${f['key']}', maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(context)),
      ]);

  /// One table row (a wide body): the feature, its group, where it shows, its state and the switch.
  Widget _row(BuildContext context, Map<String, dynamic> f) {
    final c = context.colors;
    final (st, tone) = _statusOf(f);
    return InkWell(
      key: ValueKey('features.row.${f['key']}'),
      onTap: () => _openDetail(f),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - AppSpace.hair),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
        child: Row(children: [
          Expanded(flex: 20, child: _nameCell(context, f)),
          Expanded(flex: 10, child: Text(_groupOf(f), style: AppType.row(context))),
          Expanded(flex: 13, child: Text(_placesOf(f), style: AppType.row(context))),
          Expanded(
              flex: 8,
              child: Align(
                  alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: st, tone: tone, dense: true))),
          SizedBox(width: AppTouch.primary, child: Align(alignment: AlignmentDirectional.centerEnd, child: _toggle(f))),
        ]),
      ),
    );
  }

  /// One row on a phone: a bordered card, the name and the switch on top, then labelled lines.
  Widget _rowCard(BuildContext context, Map<String, dynamic> f) {
    final c = context.colors;
    final (st, tone) = _statusOf(f);
    final radius = BorderRadius.circular(AppRadius.card);
    Widget line(String label, Widget value) => Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          constraints: const BoxConstraints(minHeight: AppSpace.xl),
          child: Column(children: [
            const SupDashedLine(),
            const SizedBox(height: AppSpace.xxs),
            Row(children: [
              Text(label, style: AppType.meta(context)),
              AppSpace.gapSm,
              Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: value)),
            ]),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
        child: InkWell(
          key: ValueKey('features.row.${f['key']}'),
          borderRadius: radius,
          onTap: () => _openDetail(f),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md - AppSpace.hair, AppSpace.sm, AppSpace.md - AppSpace.hair, AppSpace.xxs),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _nameCell(context, f)),
                AppSpace.gapXs,
                _toggle(f),
              ]),
              AppSpace.gapXs,
              line('a2d_col_group'.tr, Text(_groupOf(f), style: AppType.label(context), textAlign: TextAlign.end)),
              line('a2d_col_places'.tr, Text(_placesOf(f), style: AppType.label(context), textAlign: TextAlign.end)),
              line('a2d_col_status'.tr, AppStatusBadge(label: st, tone: tone, dense: true)),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _openDetail(Map<String, dynamic> f) async {
    final descAr = TextEditingController(text: '${f['description_ar'] ?? ''}');
    final descEn = TextEditingController(text: '${f['description_en'] ?? ''}');
    await showAppSheet<void>(
        context,
        mode: AppSheetMode.side,
        (ctx) => StatefulBuilder(builder: (ctx, set) {
              Future<void> run(Future<void> Function() fn) async {
                await fn();
                if (ctx.mounted) set(() {});
              }

              return FeatureDetailView(
                title: _title(f),
                featureKey: '${f['key']}',
                platforms: [
                  for (final p in _platforms)
                    (p, _platformNames[p] ?? p, !{for (final x in (f['platforms'] as List? ?? const [])) '$x'}.contains(p)),
                ],
                busy: _busy.contains('${f['key']}'),
                isSuper: _super,
                allAdmins: f['allow_to_admin'] == true,
                orgManaged: f['org_manageable'] == true,
                deletable: f['deletable'] == true,
                descAr: descAr,
                descEn: descEn,
                onPlatform: (p, v) => run(() => _setVisible(f, v, platforms: [p])),
                onAllAdmins: (v) => run(() => _setAccess(f, v)),
                onOrg: (v) => run(() => _setOrg(f, v)),
                onWhoCanUse: _super ? () => showFeatureUserAccess(ctx, featureKey: '${f['key']}', title: _title(f)) : null,
                onGuide: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const AdminFeatureGuidePage())),
                onDelete: () async {
                  Navigator.pop(ctx);
                  await _delete(f);
                },
                onCancel: () => Navigator.pop(ctx),
                onSave: () => run(() async {
                  final r = await orgCall(
                      () => ApiClient().put('$_catalog/${Uri.encodeComponent('${f['key']}')}/description',
                          body: {'description_ar': descAr.text.trim(), 'description_en': descEn.text.trim()}),
                      ok: t('تم الحفظ', 'Saved'));
                  if (r.ok) {
                    f['description_ar'] = descAr.text.trim();
                    f['description_en'] = descEn.text.trim();
                    _take(r);
                    if (ctx.mounted) Navigator.pop(ctx);
                  }
                }),
              );
            }));
    disposeAfterRoute([descAr, descEn]);
    if (mounted) setState(() {});
  }

  Future<void> _openCreate() async {
    final key = TextEditingController(), ar = TextEditingController(), en = TextEditingController();
    final dAr = TextEditingController(), dEn = TextEditingController();
    final gAr = TextEditingController(), gEn = TextEditingController();
    String? group = _group ?? (_tabs.isEmpty ? null : '${_tabs.first['id']}');
    bool newGroup = false, admins = false, orgs = false, hidden = false, busy = false;
    final names = {for (final tb in _tabs) '${tb['id']}': t('${tb['title_ar']}', '${tb['title_en']}')};
    await showAppSheet<void>(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppSheetHeader(t('ميزة جديدة', 'New feature')),
              AppBanner(
                  icon: Icons.info_outline_rounded,
                  text: t('المفتاح يجب أن يطابق ما يستخدمه التطبيق (ParentComponent / ValueKey).',
                      'The key must match what the app uses (ParentComponent / ValueKey).')),
              const SizedBox(height: AppSpace.sm),
              AppField(controller: key, label: t('المفتاح (مثل profile.chat)', 'Key (e.g. profile.chat)'), ltr: true),
              AppField(controller: ar, label: t('الاسم بالعربية', 'Arabic name')),
              AppField(controller: en, label: t('الاسم بالإنجليزية', 'English name'), ltr: true),
              Row(children: [
                Expanded(child: Text(t('المجموعة', 'Group'), style: AppType.label(ctx))),
                AppChoiceChip(label: t('مجموعة جديدة', 'New group'), icon: Icons.add_rounded, selected: newGroup, onTap: () => set(() => newGroup = !newGroup)),
              ]),
              const SizedBox(height: AppSpace.xs),
              if (newGroup) ...[
                AppField(controller: gAr, label: t('اسم المجموعة بالعربية', 'Group name (Arabic)')),
                AppField(controller: gEn, label: t('اسم المجموعة بالإنجليزية', 'Group name (English)'), ltr: true),
              ] else
                AppPicker<String>(label: t('المجموعة', 'Group'), value: group, options: names, onChanged: (v) => set(() => group = v)),
              AppField(controller: dAr, label: t('الوصف بالعربية (اختياري)', 'Arabic description (optional)'), maxLines: 2),
              AppField(controller: dEn, label: t('الوصف بالإنجليزية (اختياري)', 'English description (optional)'), maxLines: 2, ltr: true),
              AppSwitchTile(
                  title: t('يتحكم بها مديرو المنصة', 'Platform admins may control it'),
                  value: admins,
                  onChanged: (v) => set(() => admins = v)),
              AppSwitchTile(
                  title: t('يتحكم بها مديرو المؤسسات', 'Organization admins may control it'),
                  value: orgs,
                  onChanged: (v) => set(() => orgs = v)),
              AppSwitchTile(title: t('ابدأ وهي مخفية', 'Start hidden'), value: hidden, onChanged: (v) => set(() => hidden = v)),
              AppSpace.gapSm,
              AppButton.primary(
                label: t('إضافة', 'Add'),
                icon: Icons.add_rounded,
                busy: busy,
                onPressed: busy
                    ? null
                    : () async {
                        if (key.text.trim().isEmpty || ar.text.trim().isEmpty || en.text.trim().isEmpty) {
                          return appToast(t('المفتاح والاسمان مطلوبة', 'Key and both names are required'), error: true);
                        }
                        if (newGroup && (gAr.text.trim().isEmpty || gEn.text.trim().isEmpty)) {
                          return appToast(t('اكتب اسمي المجموعة', 'Enter both group names'), error: true);
                        }
                        set(() => busy = true);
                        final r = await orgCall(
                            () => ApiClient().post(_catalog, body: {
                                  'key': key.text.trim(),
                                  'title_ar': ar.text.trim(),
                                  'title_en': en.text.trim(),
                                  if (newGroup) ...{'tab_ar': gAr.text.trim(), 'tab_en': gEn.text.trim()} else 'tab_id': group,
                                  'description_ar': dAr.text.trim(),
                                  'description_en': dEn.text.trim(),
                                  'allow_to_admin': admins,
                                  'org_manageable': orgs,
                                  'hidden': hidden,
                                }),
                            ok: t('تمت إضافة الميزة', 'Feature added'));
                        if (!ctx.mounted) return;
                        set(() => busy = false);
                        if (r.ok) {
                          _take(r);
                          Navigator.pop(ctx);
                        }
                      },
              ),
            ]),
          );
        }));
    disposeAfterRoute([key, ar, en, dAr, dEn, gAr, gEn]);
  }
}

/// The feature sheet (the reference's SupPlatform `sheet=feat`) from plain values: the key, where it shows (one switch
/// per platform), who controls it, the description, the guide link, Save and Cancel.
class FeatureDetailView extends StatelessWidget {
  const FeatureDetailView({
    super.key,
    required this.title,
    required this.featureKey,
    required this.platforms,
    required this.descAr,
    required this.descEn,
    required this.onPlatform,
    required this.onAllAdmins,
    required this.onOrg,
    required this.onSave,
    required this.onCancel,
    this.onGuide,
    this.onWhoCanUse,
    this.onDelete,
    this.busy = false,
    this.isSuper = true,
    this.allAdmins = false,
    this.orgManaged = false,
    this.deletable = false,
  });

  final String title;
  final String featureKey;

  /// (id, name, shown).
  final List<(String, String, bool)> platforms;
  final TextEditingController descAr, descEn;
  final void Function(String platform, bool shown) onPlatform;
  final ValueChanged<bool> onAllAdmins, onOrg;
  final VoidCallback onSave, onCancel;
  final VoidCallback? onGuide, onDelete;

  /// Opens the per-user access sheet (everyone / only these people / everyone except); null hides the row.
  final VoidCallback? onWhoCanUse;
  final bool busy, isSuper, allAdmins, orgManaged, deletable;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget sec(String s) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xxs),
          child: Text(s, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
        );
    return SupSheet(
      fill: true,
      title: title,
      subtitle: 'a2d_feat_sheet_sub'.tr,
      footer: [
        if (isSuper) AppButton.primary(label: 'a2d_save'.tr, icon: Icons.check_rounded, onPressed: onSave),
        AppButton.secondary(label: 'a2d_cancel'.tr, onPressed: onCancel),
      ],
      children: [
        Text(featureKey, textDirection: TextDirection.ltr,
            textAlign: Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left,
            style: AppType.meta(context)),
        sec('a2d_col_places'.tr),
        for (var i = 0; i < platforms.length; i++)
          SupSwitchRow(
            key: ValueKey('features.platform.${platforms[i].$1}'),
            leading: SupGlyph(
                switch (platforms[i].$1) {
                  'web' => Icons.language_rounded,
                  'ios' => Icons.phone_iphone_rounded,
                  'android' => Icons.android_rounded,
                  _ => Icons.laptop_rounded,
                },
                c.kit.accent(AppAccent.sky),
                size: AppTouch.min - AppSpace.sm),
            title: platforms[i].$2,
            value: platforms[i].$3,
            last: i == platforms.length - 1,
            onChanged: busy ? null : (v) => onPlatform(platforms[i].$1, v),
          ),
        if (isSuper) ...[
          sec('a2d_feat_who'.tr),
          SupSegment<bool>(
            options: {false: 'a2d_feat_who_super'.tr, true: 'a2d_feat_who_all'.tr},
            value: allAdmins,
            onChanged: onAllAdmins,
          ),
          if (onWhoCanUse != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.secondary(key: const ValueKey('features.who_can_use'), label: t('من يستطيع استخدامها', 'Who can use it'), icon: Icons.groups_2_outlined, onPressed: onWhoCanUse),
            ),
          sec(t('الوصف', 'Description')),
          AppField(controller: descAr, label: t('بالعربية', 'Arabic'), maxLines: 3),
          AppField(controller: descEn, label: t('بالإنجليزية', 'English'), maxLines: 3, ltr: true),
        ],
        if (onGuide != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(label: 'a2d_feat_guide'.tr, size: AppButtonSize.sm, onPressed: onGuide),
          ),
        if (isSuper)
          SupSwitchRow(
            title: t('مديرو المؤسسات', 'Organization admins'),
            subtitle: t('يمكنهم إيقافها داخل مؤسستهم فقط. إيقافك هنا يغلب دائماً.',
                'They may switch it off inside their organization only. Your OFF here always wins.'),
            value: orgManaged,
            last: true,
            onChanged: onOrg,
          ),
        if (isSuper && deletable && onDelete != null)
          AppButton.danger(
              dangerOutline: true, icon: Icons.delete_outline_rounded, label: t('حذف الميزة', 'Delete feature'), onPressed: onDelete)
        else if (isSuper)
          Text(t('ميزة أساسية في التطبيق — يمكن إخفاؤها ولا يمكن حذفها.', 'A built-in feature — it can be hidden but not deleted.'),
              style: AppType.meta(context)),
      ],
    );
  }
}
