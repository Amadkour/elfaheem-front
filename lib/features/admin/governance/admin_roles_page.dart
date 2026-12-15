// lib/features/admin/governance/admin_roles_page.dart
//
// The super admin's roles and permissions page (docs/redesign/api/governance.md §3):
//   the table     a row per permission area, a column per role, a mark per cell; a role's name picks it
//   the side card the picked role: what it is for, who has it, Edit and Copy (a built-in role can only be copied)
//   the admins    every admin with their role (a dropdown; a super admin always has everything)
// A role is edited in a side sheet: its names, then per area none / part / all, with the area's own switches under
// "part". Kill switch `admin.roles`. Only the super admin opens it (the server answers 403 super_admin_only otherwise).
//
// RolesMatrix, RoleCard and RolePermissionsEditor are the plain-values parts (tested by the layout harness).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

import '../adm_kit.dart' show admRole;
import '../admin_common.dart' show t;
import '../admin_list.dart' show AdminAvatar;
import '../cfg_common.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_e.dart' show SupNote;
import '../sup/sup_parts_fin.dart';
import 'gov_api.dart';
import 'role_reach.dart';

String _permCount(int n) =>
    countText(n, ar1: 'صلاحية واحدة', ar2: 'صلاحيتان', arFew: '{n} صلاحيات', arMany: '{n} صلاحية', en1: 'One permission', en: '{n} permissions');

String _tagRole(AdminRoleModel r) => r.builtin ? r.key : 'custom';

/// The permission areas of a role: per area none / part / all, and its own switches while it is neither; [onChanged]
/// null = read only (a built-in role).
class RolePermissionsEditor extends StatefulWidget {
  const RolePermissionsEditor({super.key, required this.catalog, required this.selected, this.onChanged});

  final List<PermGroup> catalog;
  final Set<String> selected;
  final void Function(String key, bool on)? onChanged;

  @override
  State<RolePermissionsEditor> createState() => _RolePermissionsEditorState();
}

class _RolePermissionsEditorState extends State<RolePermissionsEditor> {
  /// Areas opened with "part" whose switches are all on or all off at the moment.
  final _open = <String>{};

  void _pick(PermGroup g, int i) {
    setState(() => i == 1 ? _open.add(g.id) : _open.remove(g.id));
    if (i == 1) return;
    for (final it in g.items) {
      final on = i == 2;
      if (widget.selected.contains(it.key) != on) widget.onChanged?.call(it.key, on);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final g in widget.catalog)
        Builder(builder: (context) {
          final reach = reachOf(widget.selected, g);
          final part = reach == RoleReach.part || _open.contains(g.id);
          final head = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(g.title, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            Text(g.items.map((i) => i.title).join(t('، ', ', ')), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]);
          final pick = IgnorePointer(
            ignoring: widget.onChanged == null,
            child: AppTabs(
              key: ValueKey('roles.area.${g.id}'),
              hug: !phone,
              expand: phone,
              items: [AppTabItem(t('لا', 'None')), AppTabItem(t('جزئي', 'Part')), AppTabItem(t('كامل', 'Full'))],
              index: part ? 1 : (reach == RoleReach.full ? 2 : 0),
              onChanged: (i) => _pick(g, i),
            ),
          );
          return Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (phone) ...[head, AppSpace.gapXs, pick] else Row(children: [Expanded(child: head), AppSpace.gapSm, pick]),
              if (part)
                Container(
                  margin: const EdgeInsets.only(top: AppSpace.xs),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                  decoration: BoxDecoration(color: c.kit.well, borderRadius: AppRadius.controlAll),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    for (final it in g.items)
                      AppSwitchTile(
                        key: ValueKey('roles.perm.${it.key}'),
                        title: it.title,
                        value: widget.selected.contains(it.key),
                        onChanged: widget.onChanged == null
                            ? null
                            : (v) {
                                setState(() => _open.add(g.id)); // stays open when the last one goes on or off
                                widget.onChanged!(it.key, v);
                              },
                      ),
                  ]),
                ),
            ]),
          );
        }),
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
  int? _picked;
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

  /// The role the side card shows: the picked one, else the first custom role, else the first.
  AdminRoleModel? get _shown {
    final roles = _data?.roles ?? const <AdminRoleModel>[];
    return roles.where((r) => r.id == _picked).firstOrNull ?? roles.where((r) => !r.builtin).firstOrNull ?? roles.firstOrNull;
  }

  Future<void> _edit(AdminRoleModel? role, {AdminRoleModel? from}) async {
    final d = _data;
    if (d == null) return;
    final changed = await showFinSheet<bool>(
        context, (_) => AdminRoleSheet(role: role, from: from, catalog: d.catalog, api: _api, descriptions: d.descriptions));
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

  Widget _admins(RolesOverview d) {
    final choices = [for (final r in d.roles) if (r.key != 'super_admin') r];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(t('المشرفون وأدوارهم', 'Admins and their roles'), style: AppType.section(context)),
        AppSpace.gapSm,
        if (d.admins.isEmpty) AppEmpty(icon: Icons.group_off_rounded, title: 'ow_ro_no_admins'.tr),
        for (var i = 0; i < d.admins.length; i++) ...[
          if (i > 0) const FinDashLine(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: () {
              final a = d.admins[i];
              final who = FinPerson(name: a.name, line: a.isSuper ? 'ow_ro_super_fixed'.tr : null);
              final pick = a.isSuper
                  ? null
                  : AppDropdown<int>(
                      key: ValueKey('roles.assign.${a.id}'),
                      value: a.roleId,
                      enabled: _assigning == null,
                      hint: Text('ow_ro_role'.tr),
                      items: [for (final r in choices) DropdownMenuItem(value: r.id, child: Text(r.name))],
                      onChanged: (v) {
                        if (v == null || v == a.roleId) return;
                        final role = choices.firstWhere((r) => r.id == v);
                        _assign(a, role.builtin ? null : v);
                      },
                    );
              return Row(children: [
                Expanded(flex: 3, child: who),
                AppSpace.gapSm,
                Expanded(
                    flex: 2,
                    child: pick ??
                        Align(alignment: AlignmentDirectional.centerEnd, child: FinRoleTag(role: 'super_admin', label: 'admin_role_super_admin'.tr))),
              ]);
            }(),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final custom = d?.roles.where((r) => !r.builtin).length ?? 0;
    final role = _shown;
    return SupPage(
      pageKey: const ValueKey(kAdminRolesKey),
      role: admRole(context),
      title: 'ow_ro_title'.tr,
      kicker: 'ow_ro_title'.tr,
      headline: t('من يستطيع فعل ماذا، في نظرة واحدة', 'Who can do what, at a glance'),
      line: t('المشرف العام وحده يعدّل الأدوار، والخادم يتحقق من كل صلاحية.', 'Only the super admin edits roles; the server checks every permission.'),
      actions: [
        if (d != null)
          AppButton.hot(key: const ValueKey('roles.new'), label: 'ow_ro_new'.tr, icon: Icons.add_rounded, onPressed: () => _edit(null)),
      ],
      stats: [
        if (d != null) AppHeroStat(value: appNumber(d.roles.length), label: t('أدوار', 'Roles')),
        if (d != null) AppHeroStat(value: appNumber(d.roles.length - custom), label: t('أساسية', 'Built-in')),
        if (d != null) AppHeroStat(value: appNumber(custom), label: t('مخصصة', 'Custom')),
        if (d != null) AppHeroStat(value: appNumber(d.catalog.length), label: 'a2i_ro_areas'.tr),
      ],
      onRefresh: _load,
      helpPageId: 'admin.users',
      body: _error != null && d == null
          ? cfgErrorState(_error, onRetry: _load)
          : d == null
              ? const AppListSkeleton(withAvatar: false)
              : ListView(padding: SupPage.bodyPadding(context), children: [
                  LayoutBuilder(builder: (context, box) {
                    final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                      if (role != null) ...[
                        RoleCard(
                          role: role,
                          members: [for (final a in d.admins) if (a.roleId == role.id || (role.key == 'super_admin' && a.isSuper)) a.name],
                          onEdit: role.builtin ? null : () => _edit(role),
                          onCopy: () => _edit(null, from: role),
                        ),
                        AppSpace.gapMd,
                      ],
                      SupNote(
                        tone: AppTone.info,
                        icon: Icons.help_outline_rounded,
                        dense: true,
                        text: t('الأدوار الأساسية ثابتة. انسخ أحدها ثم عدّل النسخة.', 'Built-in roles are fixed. Copy one, then edit the copy.'),
                      ),
                    ]);
                    final table = RolesMatrix(roles: d.roles, catalog: d.catalog, picked: role?.id, onOpen: (r) => setState(() => _picked = r.id));
                    if (box.maxWidth < AppWidth.strip * 1.9) {
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [table, AppSpace.gapMd, side]);
                    }
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: table),
                      AppSpace.gapMd,
                      SizedBox(width: AppWidth.control, child: side),
                    ]);
                  }),
                  AppSpace.gapMd,
                  _admins(d),
                ]),
    );
  }
}

/// The picked role: what it is for, who has it, Edit and Copy.
class RoleCard extends StatelessWidget {
  const RoleCard({super.key, required this.role, required this.members, required this.onCopy, this.onEdit});

  final AdminRoleModel role;
  final List<String> members;
  final VoidCallback onCopy;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final about = role.description;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('${t('الدور', 'Role')}: ${role.name}', style: AppType.section(context)),
        AppSpace.gapSm,
        Text(
          about != null && about.isNotEmpty ? about : (role.builtin ? 'ow_ro_locked'.tr : '${t('دور مخصص', 'Custom role')}: ${_permCount(role.permissions.length)}'),
          style: AppType.body(context).copyWith(color: context.colors.textMedium),
        ),
        AppSpace.gapSm,
        if (members.isEmpty)
          Text(t('لا أحد يحمل هذا الدور بعد', 'Nobody has this role yet'), style: AppType.meta(context))
        else
          Row(children: [
            for (final m in members.take(3)) Padding(padding: const EdgeInsetsDirectional.only(end: AppSpace.xxs), child: AdminAvatar(name: finBareName(m), size: AppSpace.xl - AppSpace.hair)),
            AppSpace.gapXs,
            Expanded(
              child: Text(
                members.length == 1
                    ? members.first
                    : countText(members.length - 1,
                        ar1: '${members.first} وشخص آخر',
                        ar2: '${members.first} واثنان آخران',
                        arFew: '${members.first} و{n} آخرون',
                        arMany: '${members.first} و{n} آخرون',
                        en1: '${members.first} and one more',
                        en: '${members.first} and {n} more'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context),
              ),
            ),
          ]),
        AppSpace.gapMd,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (onEdit != null)
            AppButton.primary(key: const ValueKey('roles.edit'), label: t('تعديل الدور', 'Edit the role'), icon: Icons.edit_outlined, size: AppButtonSize.sm, onPressed: onEdit),
          AppButton.secondary(key: const ValueKey('roles.copy'), label: t('نسخ', 'Copy'), icon: Icons.copy_rounded, size: AppButtonSize.sm, onPressed: onCopy),
        ]),
      ]),
    );
  }
}

/// A role's side sheet: its names, its description (on a server that keeps one), its permissions; Save, and Delete for
/// a saved role. [from] starts a new role as a copy of another. Pops true when something changed.
class AdminRoleSheet extends StatefulWidget {
  const AdminRoleSheet({super.key, required this.role, required this.catalog, required this.api, this.from, this.descriptions = false});

  final AdminRoleModel? role, from;
  final List<PermGroup> catalog;
  final GovApi api;
  final bool descriptions;

  @override
  State<AdminRoleSheet> createState() => _AdminRoleSheetState();
}

class _AdminRoleSheetState extends State<AdminRoleSheet> {
  late final _ar = TextEditingController(text: widget.role?.nameAr ?? (widget.from == null ? '' : 'نسخة من ${widget.from!.nameAr}'));
  late final _en = TextEditingController(text: widget.role?.nameEn ?? (widget.from == null ? '' : 'Copy of ${widget.from!.nameEn}'));
  late final _about = TextEditingController(text: (widget.role ?? widget.from)?.description ?? '');
  late Set<String> _perms = {...?(widget.role ?? widget.from)?.permissions};
  bool _busy = false;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    _about.dispose();
    super.dispose();
  }

  List<String> get _ordered => [for (final g in widget.catalog) for (final i in g.items) if (_perms.contains(i.key)) i.key];

  Future<void> _save() async {
    final ar = _ar.text.trim(), en = _en.text.trim().isEmpty ? _ar.text.trim() : _en.text.trim();
    if (ar.length < 2) {
      showAppNotice('ow_ro_name_short'.tr, error: true);
      return;
    }
    final about = widget.descriptions ? _about.text.trim() : null;
    setState(() => _busy = true);
    try {
      final r = widget.role;
      if (r == null) {
        await widget.api.createRole(ar, en, _ordered, description: about);
      } else {
        await widget.api.updateRole(r.id, ar, en, _ordered, description: about);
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
    return FinSheet(
      title: r == null ? 'ow_ro_new'.tr : '${t('تعديل الدور', 'Edit the role')}: ${r.name}',
      actions: [
        AppButton.primary(
            key: const ValueKey('roles.save'), label: t('حفظ الدور', 'Save the role'), icon: Icons.check_rounded, busy: _busy, onPressed: _busy ? null : _save),
        AppButton.secondary(label: 'cancel'.tr, onPressed: _busy ? null : () => Navigator.of(context).maybePop()),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppField(key: const ValueKey('roles.name_ar'), controller: _ar, label: t('اسم الدور', 'Role name (Arabic)'), required: true),
        AppSpace.gapMd,
        if (widget.descriptions) ...[
          AppField(key: const ValueKey('roles.about'), controller: _about, label: t('الوصف', 'Description'), maxLines: 2),
          AppSpace.gapMd,
        ],
        AppFieldLabel(t('الصلاحيات', 'Permissions')),
        RolePermissionsEditor(
          catalog: widget.catalog,
          selected: _perms,
          onChanged: (k, on) => setState(() => _perms = on ? ({..._perms, k}) : ({..._perms}..remove(k))),
        ),
        AppSpace.gapMd,
        AppField(key: const ValueKey('roles.name_en'), controller: _en, label: 'ow_ro_name_en'.tr, ltr: true),
        if (r != null) ...[
          AppSpace.gapMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.danger(
                key: const ValueKey('roles.delete'), label: 'ow_ro_delete'.tr, icon: Icons.delete_outline_rounded, size: AppButtonSize.sm, onPressed: _busy ? null : _delete),
          ),
        ],
      ]),
    );
  }
}

/// The permissions at a glance: a row per permission area, a column per role, a mark per cell. A role's name picks it.
/// Wider than the screen, it scrolls sideways.
class RolesMatrix extends StatelessWidget {
  const RolesMatrix({super.key, required this.roles, required this.catalog, required this.onOpen, this.picked});

  final List<AdminRoleModel> roles;
  final List<PermGroup> catalog;
  final ValueChanged<AdminRoleModel> onOpen;
  final int? picked;

  static const double _areaWidth = AppWidth.chip;
  static const double _roleWidth = AppWidth.chip * .56;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = BorderSide(color: c.kit.line, width: AppBorder.hairline);
    Widget table(double width) => SizedBox(
          width: width,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
              decoration: BoxDecoration(border: Border(bottom: line)),
              child: Row(children: [
                Expanded(child: Text('a2i_ro_area'.tr, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600))),
                for (final r in roles)
                  SizedBox(
                    width: _roleWidth,
                    child: Center(
                      child: Semantics(
                        button: true,
                        selected: r.id == picked,
                        child: InkWell(
                          key: ValueKey('roles.col.${r.key}'),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          onTap: () => onOpen(r),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
                            child: Center(
                              widthFactor: 1,
                              heightFactor: 1,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: AppSpace.hair),
                                child: FinRoleTag(role: _tagRole(r), label: r.name),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
            for (final g in catalog)
              Container(
                decoration: BoxDecoration(border: Border(bottom: line)),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - AppSpace.hair),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(g.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                      Text(g.items.map((i) => i.title).join(t('، ', ', ')), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ]),
                  ),
                  for (final r in roles) SizedBox(width: _roleWidth, child: Center(child: RoleReachMark(reachOf(r.permissions, g)))),
                ]),
              ),
          ]),
        );
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('a2i_ro_matrix'.tr, style: AppType.section(context)),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
          for (final r in RoleReach.values)
            Row(mainAxisSize: MainAxisSize.min, children: [
              RoleReachMark(r, small: true),
              const SizedBox(width: AppSpace.xxs + AppSpace.hair),
              Text(reachText(r), style: AppType.meta(context)),
            ]),
        ]),
        AppSpace.gapXs,
        LayoutBuilder(builder: (context, box) {
          // on a phone two roles show whole beside the areas, the rest scroll
          final need = (box.maxWidth - 2 * _roleWidth).clamp(_areaWidth * .8, _areaWidth) + roles.length * _roleWidth;
          if (box.maxWidth >= need) return table(box.maxWidth);
          return AppHScroll(child: table(need));
        }),
      ]),
    );
  }
}
