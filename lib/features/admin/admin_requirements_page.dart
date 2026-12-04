// lib/features/admin/admin_requirements_page.dart
//
// AdminRequirementsPage: the platform asks its users to agree to or read something (new terms, a privacy policy);
// each one shows in the person's "Needs your action" until they handle it (GET|POST|PUT|DELETE
// /api/v1/admin/requirements). Changing the wording raises the version, so everyone is asked again.
//
// Redesign A1 (AdmPeople notices, reference row 031): the hero with the figures (active, handled, off), the current
// requirements as cards (a glyph, the title with its version, the kind and state chips, who sees it, how many
// handled the current version) under "New requirement"; on a wide window the chosen one is edited in a side panel
// beside the list, on a phone the editor opens as a sheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:intl/intl.dart' show NumberFormat;

import 'admin_common.dart' show asMapList;
import 'adm_kit.dart' show AdmPage, admRole;
import 'sup/sup_kit.dart' show SupPage;
import 'sup/sup_parts_e.dart' show SupCardHead, SupGlyph;

const _url = '/api/v1/admin/requirements';

/// The audiences a requirement can target (none = everyone).
const _roles = ['student', 'teacher', 'parent', 'org_admin', 'org_staff'];

String _roleLabel(String r) => 'a2k_req_role_$r'.tr;

/// "Students and parents" / "Everyone".
String _audience(Map<String, dynamic> it) {
  final roles = [for (final r in (it['roles'] as List?) ?? const []) '$r'];
  if (roles.isEmpty) return 'a2k_req_everyone'.tr;
  return roles.map(_roleLabel).join('، ');
}

bool _active(Map<String, dynamic> it) => it['is_active'] != false;

/// 21402 → "21,402".
String _n(int v) => NumberFormat('#,##0', 'en').format(v);

class AdminRequirementsPage extends StatefulWidget {
  const AdminRequirementsPage({super.key});

  @override
  State<AdminRequirementsPage> createState() => _AdminRequirementsPageState();
}

class _AdminRequirementsPageState extends State<AdminRequirementsPage> {
  final _api = ApiClient();
  List<Map<String, dynamic>>? _items;
  Object? _error;
  bool _loading = true;
  DateTime? _loadedAt;

  /// The requirement in the side panel: null = the first one, 0 = a new one.
  int? _selected;

  /// Bumped after a save, so the side panel's form starts again from the saved values.
  int _formRound = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.get(_url);
      if (!mounted) return;
      setState(() {
        _items = asMapList(r is Map ? r['items'] : null);
        _loadedAt = DateTime.now();
        _loading = false;
        _formRound++;
      });
    } catch (e) {
      if (!mounted) return;
      // a failed refresh keeps the rows that are on screen
      setState(() {
        _loading = false;
        if (_items == null) {
          _error = e;
        } else {
          showAppNotice(appErrorMessage(e), error: true);
        }
      });
    }
  }

  Future<void> _delete(Map<String, dynamic> it) async {
    if (!await appConfirm(context, message: 'a2k_req_delete_q'.tr.replaceAll('{title}', '${it['title']}'), danger: true)) return;
    try {
      await _api.delete('$_url/${it['id']}');
      showAppNotice('a2k_req_deleted'.tr);
      if (mounted && _selected == (it['id'] as num?)?.toInt()) setState(() => _selected = null);
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
    if (mounted) _load();
  }

  /// The editor as a sheet (a phone, or New on a window without the side panel).
  Future<void> _editInSheet([Map<String, dynamic>? it]) async {
    await showAppSheet<void>(
      context,
      (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: RequirementEditor(
          item: it,
          onSaved: () {
            if (ctx.mounted) Navigator.pop(ctx);
          },
        ),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <Map<String, dynamic>>[];
    final side = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    final active = items.where(_active).length;
    final handled = items.fold<int>(0, (n, it) => n + ((it['acks'] as num?)?.toInt() ?? 0));
    Map<String, dynamic>? sel;
    if (side && _items != null) {
      sel = _selected == 0 ? null : items.where((it) => (it['id'] as num?)?.toInt() == _selected).firstOrNull ?? items.firstOrNull;
    }
    final newOpen = side && (_selected == 0 || (_items != null && items.isEmpty));
    final selId = (sel?['id'] as num?)?.toInt();

    void open(Map<String, dynamic>? it) {
      if (side) {
        setState(() => _selected = it == null ? 0 : (it['id'] as num?)?.toInt());
      } else {
        _editInSheet(it);
      }
    }

    final addButton = AppButton.primary(
      key: const ValueKey('req.new'),
      label: 'a2k_req_new'.tr,
      icon: Icons.add_rounded,
      onPressed: _items == null ? null : () => open(null),
    );

    Widget list;
    if (_loading && _items == null) {
      list = const AppListSkeleton(items: 3);
    } else if (_error != null && _items == null) {
      list = AppErrorState(message: appErrorMessage(_error), onRetry: _load);
    } else if (items.isEmpty) {
      list = AppEmpty(icon: Icons.fact_check_rounded, title: 'a2k_req_empty_title'.tr, message: 'a2k_req_empty_body'.tr);
    } else {
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) AppSpace.gapSm,
          _RequirementCard(
            item: items[i],
            selected: side && !newOpen && (items[i]['id'] as num?)?.toInt() == selId,
            onTap: () => open(items[i]),
            onDelete: () => _delete(items[i]),
          ),
        ],
      ]);
    }
    final main = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SupCardHead('a2k_req_current'.tr, trailing: Align(alignment: AlignmentDirectional.centerEnd, child: addButton)),
        Text('a2k_req_current_line'.tr, style: AppType.meta(context)),
        AppSpace.gapMd,
        list,
      ]),
    );
    final panel = !side || _items == null || (sel == null && !newOpen)
        ? null
        : AppCard(
            child: RequirementEditor(
              key: ValueKey('req-${newOpen ? 'new' : selId}-$_formRound'),
              item: newOpen ? null : sel,
              onSaved: _load,
              onDelete: newOpen || sel == null ? null : () => _delete(sel!),
            ),
          );

    return AdmPage(
      kicker: 'a2k_req_kicker'.tr,
      width: AppWidth.wide,
      title: 'a2k_req_title'.tr,
      headline: 'a2k_req_headline'.tr,
      subtitle: 'a2k_req_line'.tr,
      icon: Icons.fact_check_rounded,
      onRefresh: _loading ? null : _load,
      updatedAt: _loadedAt,
      // the server counts who handled each requirement's current version; it has no audience size, so no rate
      stats: _items == null
          ? const []
          : [
              AppHeroStat(value: '$active', label: 'a2k_req_stat_active'.tr),
              AppHeroStat(value: _n(handled), label: 'a2k_req_stat_handled'.tr),
              AppHeroStat(value: '${items.length - active}', label: 'a2k_req_stat_off'.tr),
            ],
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        if (panel == null)
          main
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: main),
            AppSpace.gapMd,
            Expanded(flex: 2, child: panel),
          ]),
      ]),
    );
  }
}

/// One requirement: the glyph, the title with its version, the kind and state, who sees it, how many handled it.
class _RequirementCard extends StatelessWidget {
  const _RequirementCard({required this.item, required this.selected, required this.onTap, required this.onDelete});

  final Map<String, dynamic> item;
  final bool selected;
  final VoidCallback onTap, onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = c.kit.role(admRole(context));
    final ack = item['kind'] == 'ack';
    final on = _active(item);
    final acks = (item['acks'] as num?)?.toInt() ?? 0;
    return Material(
      color: selected ? role.tint : c.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: selected ? role.ink : c.divider, width: selected ? AppBorder.focus : AppBorder.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SupGlyph(ack ? Icons.description_outlined : Icons.campaign_outlined,
                tone: !on ? AppTone.neutral : (ack ? AppTone.info : AppTone.warning)),
            AppSpace.gapSm,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Flexible(
                    child: Text('${item['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                  ),
                  AppSpace.gapXs,
                  _Version('v${item['version'] ?? 1}'),
                ]),
                AppSpace.gapXs,
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  AppStatusBadge(
                    label: ack ? 'a2k_req_kind_ack'.tr : 'a2k_req_kind_info'.tr,
                    tone: ack ? AppTone.warning : AppTone.info,
                    dense: true,
                  ),
                  AppStatusBadge(
                    label: on ? 'a2k_req_on'.tr : 'a2k_req_off'.tr,
                    tone: on ? AppTone.success : AppTone.neutral,
                    dense: true,
                  ),
                  Text(_audience(item), style: AppType.meta(context)),
                ]),
                AppSpace.gapXs,
                Row(children: [
                  Icon(Icons.how_to_reg_outlined, size: AppIconSize.sm, color: c.textMedium),
                  const SizedBox(width: AppSpace.xxs),
                  Flexible(
                    child: Text(
                      countText(acks,
                          ar0: 'لسه محدش اتعامل معاه',
                          ar1: 'واحد اتعامل معاه',
                          ar2: 'اتنين اتعاملوا معاه',
                          arFew: '{n} اتعاملوا معاه',
                          arMany: '{n} اتعاملوا معاه',
                          en0: 'Nobody has handled it yet',
                          en1: '1 person handled it',
                          en: '{n} people handled it').replaceAll('$acks', _n(acks)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context),
                    ),
                  ),
                ]),
              ]),
            ),
            PopupMenuButton<int>(
              tooltip: 'a2k_more'.tr,
              icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: c.textMedium),
              onSelected: (v) => v == 0 ? onTap() : onDelete(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 0, child: Text('a2k_edit'.tr)),
                PopupMenuItem(value: 1, child: Text('a2k_delete'.tr, style: AppType.label(context).copyWith(color: c.danger))),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

class _Version extends StatelessWidget {
  const _Version(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs / 2),
      decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(text, textDirection: TextDirection.ltr, style: AppType.meta(context)),
    );
  }
}

/// The requirement's form (the side panel and the sheet): the kind, the title, the text, an optional link, who sees
/// it, on / off, Save (and Delete for one that exists). [item] null = a new requirement.
class RequirementEditor extends StatefulWidget {
  const RequirementEditor({super.key, this.item, required this.onSaved, this.onDelete});

  final Map<String, dynamic>? item;
  final VoidCallback onSaved;
  final VoidCallback? onDelete;

  @override
  State<RequirementEditor> createState() => _RequirementEditorState();
}

class _RequirementEditorState extends State<RequirementEditor> {
  final _api = ApiClient();
  late final _title = TextEditingController(text: '${widget.item?['title'] ?? ''}');
  late final _body = TextEditingController(text: '${widget.item?['body'] ?? ''}');
  late final _link = TextEditingController(text: '${widget.item?['link_url'] ?? ''}');
  late String _kind = '${widget.item?['kind'] ?? 'ack'}';
  late final Set<String> _who = {...((widget.item?['roles'] as List?) ?? const []).map((e) => '$e')};
  late bool _on = widget.item == null || _active(widget.item!);
  bool _busy = false, _tried = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _tried = true);
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) return;
    final it = widget.item;
    final b = {
      'kind': _kind,
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'roles': _who.toList(),
      'is_active': _on,
      'link_url': _link.text.trim().isEmpty ? null : _link.text.trim(),
    };
    setState(() => _busy = true);
    try {
      if (it == null) {
        await _api.post(_url, body: b);
      } else {
        await _api.put('$_url/${it['id']}', body: b);
      }
      showAppNotice(it == null ? 'a2k_req_published'.tr : 'a2k_saved'.tr);
      if (mounted) setState(() => _busy = false);
      widget.onSaved();
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final it = widget.item;
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Text(text, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        );
    Widget req(String text) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Text(text, style: AppType.meta(context).copyWith(color: c.danger)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      SupCardHead(
        it == null ? 'a2k_req_new'.tr : 'a2k_req_edit'.tr,
        trailing: it == null
            ? null
            : Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AppStatusBadge(
                  label: _active(it) ? 'a2k_req_on'.tr : 'a2k_req_off'.tr,
                  tone: _active(it) ? AppTone.success : AppTone.neutral,
                  dense: true,
                ),
              ),
      ),
      label('a2k_req_kind'.tr),
      AppTabs(
        items: [AppTabItem('a2k_req_kind_ack'.tr), AppTabItem('a2k_req_kind_info'.tr)],
        index: _kind == 'ack' ? 0 : 1,
        onChanged: (i) => setState(() => _kind = i == 0 ? 'ack' : 'info'),
        expand: true,
      ),
      AppSpace.gapMd,
      AppField(controller: _title, label: 'a2k_req_f_title'.tr, required: true, onChanged: (_) => setState(() {})),
      if (_tried && _title.text.trim().isEmpty) req('a2k_req_title_needed'.tr),
      AppSpace.gapSm,
      AppField(controller: _body, label: 'a2k_req_f_text'.tr, required: true, maxLines: 5, onChanged: (_) => setState(() {})),
      if (_tried && _body.text.trim().isEmpty) req('a2k_req_text_needed'.tr),
      AppSpace.gapSm,
      AppField(controller: _link, label: 'a2k_req_f_link'.tr, ltr: true),
      AppSpace.gapMd,
      label('a2k_req_shown_to'.tr),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final r in _roles)
          AppChoiceChip(
            label: _roleLabel(r),
            selected: _who.contains(r),
            onTap: () => setState(() => _who.contains(r) ? _who.remove(r) : _who.add(r)),
          ),
      ]),
      AppSpace.gapXs,
      Text(_who.isEmpty ? 'a2k_req_none_everyone'.tr : _audience({'roles': _who.toList()}), style: AppType.meta(context)),
      AppSpace.gapSm,
      AppSwitchTile(title: 'a2k_req_on'.tr, value: _on, onChanged: (v) => setState(() => _on = v)),
      Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(color: c.kit.warn.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: AppIconSize.sm, color: c.kit.warn.ink),
          AppSpace.gapXs,
          Expanded(child: Text('a2k_req_reask'.tr, style: AppType.meta(context).copyWith(color: c.textDark))),
        ]),
      ),
      AppSpace.gapMd,
      Row(children: [
        if (widget.onDelete != null) ...[
          Expanded(
            child: AppButton.danger(label: 'a2k_delete'.tr, dangerOutline: true, expand: true, onPressed: _busy ? null : widget.onDelete),
          ),
          AppSpace.gapSm,
        ],
        Expanded(
          flex: 2,
          child: AppButton.primary(
            key: const ValueKey('req.save'),
            label: it == null ? 'a2k_req_publish'.tr : 'a2k_save'.tr,
            busy: _busy,
            expand: true,
            onPressed: _busy ? null : _save,
          ),
        ),
      ]),
    ]);
  }
}
