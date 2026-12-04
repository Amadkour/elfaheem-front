// lib/features/admin/governance/admin_roles_page.dart
//
// The super admin's roles and permissions editor (docs/redesign/api/governance.md §3). Two tabs:
//   Roles   the built-in Super admin and Admin (locked: never edited or deleted) and the custom roles; a role opens
//           its editor (both names, then its permissions as grouped AppSwitch rows); "New role" opens an empty one.
//   Admins  every admin with their role (a dropdown; a super admin always has everything).
// Kill switch `admin.roles`. Only the super admin opens it (the server answers 403 super_admin_only otherwise).
//
// RolePermissionsEditor is the plain-values part (tested by the layout harness).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';

import '../adm_kit.dart' show admRole;
import '../cfg_common.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_d.dart' show SupPanel;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'gov_api.dart';

String _permCount(int n) =>
    countText(n, ar1: 'صلاحية واحدة', ar2: 'صلاحيتان', arFew: '{n} صلاحيات', arMany: '{n} صلاحية', en1: 'One permission', en: '{n} permissions');

String _adminCount(int n) =>
    countText(n, ar1: 'مدير واحد', ar2: 'مديران', arFew: '{n} مديرين', arMany: '{n} مديرًا', en1: 'One admin', en: '{n} admins');

/// The permission groups of a role as switch rows; [onChanged] null = read only (a built-in role).
class RolePermissionsEditor extends StatelessWidget {
  const RolePermissionsEditor({super.key, required this.catalog, required this.selected, this.onChanged});

  final List<PermGroup> catalog;
  final Set<String> selected;
  final void Function(String key, bool on)? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var g = 0; g < catalog.length; g++) ...[
        if (g > 0) AppSpace.gapMd,
        SupCard(
          title: catalog[g].title,
          subtitle: '${catalog[g].items.where((i) => selected.contains(i.key)).length} / ${catalog[g].items.length}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            for (final it in catalog[g].items)
              AppSwitchTile(
                key: ValueKey('roles.perm.${it.key}'),
                title: it.title,
                value: selected.contains(it.key),
                onChanged: onChanged == null ? null : (v) => onChanged!(it.key, v),
              ),
          ]),
        ),
      ],
    ]);
  }
}

class AdminRolesPage extends StatefulWidget {
  const AdminRolesPage({super.key});

  @override
  State<AdminRolesPage> createState() => _AdminRolesPageState();
}

class _AdminRolesPageState extends State<AdminRolesPage> {
  final _api = GovApi();
  RolesOverview? _data;
  Object? _error;
  int _tab = 0;
  int? _assigning;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _api.roles();
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_data == null) {
        setState(() => _error = e);
      } else {
        showAppNotice(cfgErrorMessage(e), error: true);
      }
    }
  }

  Future<void> _open(AdminRoleModel? role) async {
    final d = _data;
    if (d == null) return;
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => AdminRoleEditorPage(role: role, catalog: d.catalog, api: _api)));
    if (changed == true) _load();
  }

  Future<void> _assign(AdminPerson p, int? roleId) async {
    setState(() => _assigning = p.id);
    try {
      await _api.assign(p.id, roleId);
      showAppNotice('ow_ro_assigned'.tr);
      await _load();
    } catch (e) {
      showAppNotice(cfgErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _assigning = null);
    }
  }

  List<Widget> _roles(RolesOverview d) => [
        RolesMatrix(roles: d.roles, catalog: d.catalog, onOpen: _open),
        AppSpace.gapMd,
        SupPanel(title: 'ow_ro_tab_roles'.tr, children: [
          for (final r in d.roles)
            AppTile(
              key: ValueKey('roles.role.${r.key}'),
              icon: r.builtin ? Icons.lock_rounded : Icons.badge_rounded,
              title: r.name,
              subtitle: [_permCount(r.permissions.length), _adminCount(r.adminsCount)].join(' · '),
              trailing: r.builtin ? AppStatusBadge(label: 'ow_ro_builtin'.tr, dense: true) : null,
              onTap: () => _open(r),
            ),
        ]),
      ];

  List<Widget> _admins(RolesOverview d) {
    final choices = [for (final r in d.roles) if (r.key != 'super_admin') r];
    return [
      if (d.admins.isEmpty) AppEmpty(icon: Icons.group_off_rounded, title: 'ow_ro_no_admins'.tr),
      for (var i = 0; i < d.admins.length; i++) ...[
        if (i > 0) AppSpace.gapSm,
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(d.admins[i].name, style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            AppSpace.gapXs,
            if (d.admins[i].isSuper)
              Text('ow_ro_super_fixed'.tr, style: AppType.meta(context))
            else
              AppDropdown<int>(
                key: ValueKey('roles.assign.${d.admins[i].id}'),
                value: d.admins[i].roleId,
                enabled: _assigning == null,
                decoration: InputDecoration(labelText: 'ow_ro_role'.tr),
                items: [for (final r in choices) DropdownMenuItem(value: r.id, child: Text(r.name))],
                onChanged: (v) {
                  if (v == null || v == d.admins[i].roleId) return;
                  final role = choices.firstWhere((r) => r.id == v);
                  _assign(d.admins[i], role.builtin ? null : v);
                },
              ),
          ]),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final custom = d?.roles.where((r) => !r.builtin).length ?? 0;
    return SupPage(
      pageKey: const ValueKey(kAdminRolesKey),
      role: admRole(context),
      title: 'ow_ro_title'.tr,
      kicker: 'ow_gov_kicker'.tr,
      headline: 'ow_ro_head'.tr,
      line: 'ow_ro_line'.tr,
      actions: [
        if (d != null)
          AppButton.hot(key: const ValueKey('roles.new'), label: 'ow_ro_new'.tr, icon: Icons.add_rounded, onPressed: () => _open(null)),
      ],
      stats: [
        if (d != null) AppHeroStat(value: '${d.roles.length}', label: 'ow_ro_tab_roles'.tr),
        if (d != null) AppHeroStat(value: '${d.roles.length - custom}', label: 'ow_ro_builtin'.tr),
        if (d != null) AppHeroStat(value: '$custom', label: 'ow_ro_custom'.tr),
        if (d != null) AppHeroStat(value: '${d.catalog.length}', label: 'a2i_ro_areas'.tr),
      ],
      tabs: [AppTabItem('ow_ro_tab_roles'.tr), AppTabItem('ow_ro_tab_admins'.tr)],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      onRefresh: _load,
      helpPageId: 'admin.users',
      width: AppWidth.content,
      body: _error != null && d == null
          ? cfgErrorState(_error, onRetry: _load)
          : d == null
              ? const AppListSkeleton(withAvatar: false)
              : ListView(padding: SupPage.bodyPadding(context), children: _tab == 0 ? _roles(d) : _admins(d)),
    );
  }
}

/// One role's editor: both names and the permission switches; Save, and Delete for a custom role. Pops true when
/// something changed.
class AdminRoleEditorPage extends StatefulWidget {
  const AdminRoleEditorPage({super.key, required this.role, required this.catalog, required this.api});

  final AdminRoleModel? role;
  final List<PermGroup> catalog;
  final GovApi api;

  @override
  State<AdminRoleEditorPage> createState() => _AdminRoleEditorPageState();
}

class _AdminRoleEditorPageState extends State<AdminRoleEditorPage> {
  late final _ar = TextEditingController(text: widget.role?.nameAr ?? '');
  late final _en = TextEditingController(text: widget.role?.nameEn ?? '');
  late Set<String> _perms = {...?widget.role?.permissions};
  bool _busy = false;

  bool get _locked => widget.role?.builtin ?? false;

  bool get _dirty {
    final r = widget.role;
    if (_locked) return false;
    if (r == null) return _ar.text.trim().isNotEmpty || _en.text.trim().isNotEmpty || _perms.isNotEmpty;
    return _ar.text.trim() != r.nameAr || _en.text.trim() != r.nameEn || !_sameSet(_perms, r.permissions.toSet());
  }

  static bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  List<String> get _ordered => [for (final g in widget.catalog) for (final i in g.items) if (_perms.contains(i.key)) i.key];

  Future<void> _save() async {
    final ar = _ar.text.trim(), en = _en.text.trim().isEmpty ? _ar.text.trim() : _en.text.trim();
    if (ar.length < 2) {
      showAppNotice('ow_ro_name_short'.tr, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = widget.role;
      if (r == null) {
        await widget.api.createRole(ar, en, _ordered);
      } else {
        await widget.api.updateRole(r.id, ar, en, _ordered);
      }
      showAppNotice('ow_ro_saved'.tr);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      showAppNotice(cfgErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final r = widget.role;
    if (r == null) return;
    final yes = await appConfirm(context, message: 'ow_ro_delete_q'.tr, danger: true, confirmLabel: 'ow_ro_delete'.tr);
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteRole(r.id);
      showAppNotice('ow_ro_deleted'.tr);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      showAppNotice(cfgErrorMessage(e), error: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.role;
    return SupPage(
      role: admRole(context),
      title: r == null ? 'ow_ro_new'.tr : r.name,
      kicker: 'ow_ro_title'.tr,
      headline: r == null ? 'ow_ro_new_head'.tr : r.name,
      line: _locked ? 'ow_ro_locked'.tr : _permCount(_perms.length),
      dirty: _dirty,
      width: AppWidth.form,
      actions: [
        if (!_locked) cfgSaveButton(dirty: _dirty, busy: _busy, onSave: _save),
        if (r != null && !_locked) SupHeroButton(label: 'ow_ro_delete'.tr, icon: Icons.delete_outline_rounded, onTap: _busy ? null : _delete),
      ],
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        SupCard(
          title: 'ow_ro_names'.tr,
          icon: Icons.badge_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            AppField(
                key: const ValueKey('roles.name_ar'),
                controller: _ar,
                label: 'ow_ro_name_ar'.tr,
                required: true,
                readOnly: _locked,
                maxLength: 120,
                onChanged: (_) => setState(() {})),
            AppSpace.gapSm,
            AppField(
                key: const ValueKey('roles.name_en'),
                controller: _en,
                label: 'ow_ro_name_en'.tr,
                readOnly: _locked,
                ltr: true,
                maxLength: 120,
                onChanged: (_) => setState(() {})),
          ]),
        ),
        AppSpace.gapMd,
        RolePermissionsEditor(
          catalog: widget.catalog,
          selected: _perms,
          onChanged: _locked ? null : (k, on) => setState(() => _perms = on ? ({..._perms, k}) : ({..._perms}..remove(k))),
        ),
      ]),
    );
  }
}

/// How much of a permission group a role holds: all of it, part of it, or none.
enum RoleReach { full, part, none }

RoleReach roleReach(AdminRoleModel role, PermGroup g) {
  final n = g.items.where((i) => role.permissions.contains(i.key)).length;
  return n == 0 ? RoleReach.none : (n == g.items.length ? RoleReach.full : RoleReach.part);
}

/// The permissions at a glance: a row per permission group, a column per role, a mark per cell. A role's name opens
/// its editor. Wider than the screen, it scrolls sideways.
class RolesMatrix extends StatelessWidget {
  const RolesMatrix({super.key, required this.roles, required this.catalog, required this.onOpen});

  final List<AdminRoleModel> roles;
  final List<PermGroup> catalog;
  final ValueChanged<AdminRoleModel> onOpen;

  static const double _areaWidth = AppWidth.chip;
  static const double _roleWidth = AppWidth.chip * .6;

  Widget _mark(BuildContext context, RoleReach r) {
    final c = context.colors;
    final (tone, icon, label) = switch (r) {
      RoleReach.full => (c.kit.ok, Icons.check_rounded, 'a2i_ro_full'.tr),
      RoleReach.part => (c.kit.accent(AppAccent.sky), Icons.visibility_outlined, 'a2i_ro_part'.tr),
      RoleReach.none => (KitTone(c.kit.line, c.kit.well, c.textLight), Icons.close_rounded, 'a2i_ro_none'.tr),
    };
    final solid = r == RoleReach.full;
    return Semantics(
      label: label,
      child: Container(
        width: AppDashSize.glyph * .8,
        height: AppDashSize.glyph * .8,
        decoration: BoxDecoration(
          color: solid ? tone.color : tone.tint,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Icon(icon, size: AppIconSize.sm, color: solid ? c.onHero : tone.ink),
      ),
    );
  }

  Widget _legend(BuildContext context) => Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
        for (final r in RoleReach.values)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Transform.scale(scale: .8, child: _mark(context, r)),
            const SizedBox(width: AppSpace.xxs),
            Text(switch (r) { RoleReach.full => 'a2i_ro_full'.tr, RoleReach.part => 'a2i_ro_part'.tr, RoleReach.none => 'a2i_ro_none'.tr },
                style: AppType.meta(context)),
          ]),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = BorderSide(color: c.kit.line);
    Widget table(double width) => SizedBox(
          width: width,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Row(children: [
                Expanded(child: Text('a2i_ro_area'.tr, style: AppType.meta(context))),
                for (final r in roles)
                  SizedBox(
                    width: _roleWidth,
                    child: Center(
                      child: InkWell(
                        key: ValueKey('roles.col.${r.key}'),
                        borderRadius: BorderRadius.circular(AppRadius.control),
                        onTap: () => onOpen(r),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xxs),
                          child: AppStatusBadge(
                            label: r.name,
                            tone: r.key == 'super_admin' ? AppTone.brand : (r.builtin ? AppTone.info : AppTone.neutral),
                            dense: true,
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
            for (final g in catalog)
              Container(
                decoration: BoxDecoration(border: Border(top: line)),
                padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(g.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                      Text(g.items.map((i) => i.title).join(AppConfig.lang == 'ar' ? '، ' : ', '),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ]),
                  ),
                  for (final r in roles) SizedBox(width: _roleWidth, child: Center(child: _mark(context, roleReach(r, g)))),
                ]),
              ),
          ]),
        );
    return SupPanel(title: 'a2i_ro_matrix'.tr, children: [
      _legend(context),
      LayoutBuilder(builder: (context, box) {
        final need = _areaWidth + roles.length * _roleWidth;
        if (box.maxWidth >= need) return table(box.maxWidth);
        return AppHScroll(child: table(need));
      }),
    ]);
  }
}
