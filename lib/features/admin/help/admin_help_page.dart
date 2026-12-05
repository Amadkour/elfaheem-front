// Help management (Super Admin, kill switch `admin.help`): the pages of the in-app Help by role with search, an editor
// per entry (both languages), the flows editor, and the export sheet (Word user guide / video script).
// Opened from the admin More page. Calls: lib/features/admin/help/admin_help_api.dart.
//
// Redesign A2x/l (reference row 044, AdmContent help): the role's hero with the counts the lists give (pages, flows,
// how many pages have both languages) and "Export the Word guide", Pages / Flows as its tabs, the role chips and the
// search over rows (a page's id and whether both languages are written). A wide window edits the tapped row beside
// the list (AdminHelpEditPane / AdminHelpFlowPane, with the editor's Arabic / English switch); a phone pushes the
// same pane as its own page. v9: a page nobody saved for the server's `stale_days` (default 180, set from the hero's
// More, 0 = off) wears "Needs an update", and the hero counts them.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/adm_kit.dart' show admRole;
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';

import '../../../config/app_config.dart';
import '../../../config/theme/theme_config_provider.dart';
import '../../../utils/widget/app_bar.dart';
import '../../../core/api_client.dart';
import '../../../core/plural.dart' show countText;
import '../../../design/app_kit.dart';
import '../../../utils/widget/base_page.dart';
import 'package:flutter_education_app/features/help/help_models.dart';
import 'package:flutter_education_app/features/help/help_service.dart';
import 'admin_help_api.dart';
import 'admin_help_editor.dart';
import 'admin_help_export.dart';
import 'admin_help_flows.dart';

const adminHelpFeatureKey = 'admin.help';

/// From this body width the page edits the tapped row beside the list.
const double kHelpAdminSplitWidth = AppWidth.strip + AppWidth.control + AppSpace.xl;

class AdminHelpPage extends StatefulWidget {
  const AdminHelpPage({super.key, this.api = const AdminHelpApi()});
  final AdminHelpApi api;

  @override
  State<AdminHelpPage> createState() => _AdminHelpPageState();
}

class _AdminHelpPageState extends State<AdminHelpPage> {
  bool _flowsTab = false;
  String? _role; // null = every role
  String _q = '';
  final _search = TextEditingController();
  List<HelpPageRow> _pages = const [];
  List<HelpFlow> _flows = const [];
  bool _loading = true;
  String? _error;

  /// The row open beside the list on a wide window: `<page id>|<role>` or `<role>|<flow key>`.
  String? _openPage, _openFlow;

  bool get _ar => AppConfig.lang == 'ar';
  String _t(String ar, String en) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([widget.api.pages(), widget.api.flows()]);
      if (!mounted) return;
      setState(() {
        _pages = r[0] as List<HelpPageRow>;
        _flows = r[1] as List<HelpFlow>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(e).message;
        _loading = false;
      });
    }
  }

  List<HelpPageRow> get _shownPages {
    final q = _q.trim().toLowerCase();
    return [
      for (final p in _pages)
        if ((_role == null || p.role == _role) &&
            (q.isEmpty || p.pageId.toLowerCase().contains(q) || p.title.ar.toLowerCase().contains(q) || p.title.en.toLowerCase().contains(q)))
          p,
    ];
  }

  List<HelpFlow> get _shownFlows {
    final q = _q.trim().toLowerCase();
    return [
      for (final f in _flows)
        if ((_role == null || f.role == _role) &&
            (q.isEmpty || f.key.toLowerCase().contains(q) || f.title.ar.toLowerCase().contains(q) || f.title.en.toLowerCase().contains(q)))
          f,
    ];
  }

  /// The hero's More: after how many days without a save a page "needs an update".
  Future<void> _pickStaleDays() async {
    int current;
    try {
      current = await widget.api.staleDays();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
      return;
    }
    if (!mounted) return;
    final options = <int, String>{
      for (final d in const [90, 180, 365, 730])
        d: countText(d, ar1: 'يوم', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يوم', en1: '1 day', en: '{n} days'),
      0: 'a2l_h_stale_off'.tr,
    };
    if (!options.containsKey(current)) {
      options[current] =
          countText(current, ar1: 'يوم', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يوم', en1: '1 day', en: '{n} days');
    }
    final picked = await showAppPickSheet<int>(context, title: 'a2l_h_stale_title'.tr, options: options, current: current);
    if (picked == null || picked == current || !mounted) return;
    try {
      await widget.api.setStaleDays(picked);
      showAppNotice('a2l_h_stale_saved'.tr);
      _load();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  /// A saved or deleted entry: the person's own cached help is stale, the list reloads.
  void _changed() {
    HelpService.instance.reset();
    _load();
  }

  Future<void> _openPageScreen(String pageId, String role, {bool isNew = false}) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => AdminHelpEditPage(api: widget.api, pageId: pageId, role: role, isNew: isNew)));
    if (changed == true) _changed();
  }

  Future<void> _openFlowScreen(HelpFlow f, {bool isNew = false}) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => AdminHelpFlowPage(api: widget.api, flow: f, isNew: isNew)));
    if (changed == true) _load();
  }

  Future<void> _addPage() async {
    final r = await showAppSheet<(String, String)>(context, (_) => _NewEntrySheet(api: widget.api, role: _role));
    if (r != null) _openPageScreen(r.$1, r.$2, isNew: true);
  }

  void _addFlow() {
    _openFlowScreen(HelpFlow(key: '', role: _role ?? 'student', title: HelpText.empty, steps: [const HelpFlowStep(pageId: '', action: HelpText.empty, narration: HelpText.empty)]),
        isNew: true);
  }

  @override
  Widget build(BuildContext context) {
    final pages = _shownPages, flows = _shownFlows;
    final both = _pages.where((p) => helpRowComplete(p.title)).length;
    final stale = _pages.where((p) => p.needsUpdate).length;
    final loaded = !_loading && _error == null;
    // redesign A1 + A2x/l (AdmContent help): the role's hero, Pages / Flows as its tabs, the Word guide on it
    return SupPage(
      pageKey: const ValueKey(adminHelpFeatureKey),
      role: admRole(context),
      width: AppWidth.wide,
      helpPageId: 'admin.help',
      title: _t('إدارة المساعدة', 'Help management'),
      kicker: _t('إدارة المساعدة', 'Help management'),
      headline: _t('صفحات المساعدة والجولات التعريفية', 'Help pages and the guided tours'),
      line: 'a2l_h_line'.tr,
      onRefresh: _load,
      // what the two lists count, and the pages nobody saved for the server's `stale_days`
      stats: loaded
          ? [
              AppHeroStat(value: '${_pages.length}', label: 'a2l_h_stat_pages'.tr),
              AppHeroStat(value: '${_flows.length}', label: 'a2l_h_stat_flows'.tr),
              if (_pages.isNotEmpty) AppHeroStat(value: '${(both * 100 / _pages.length).round()}%', label: 'a2l_h_stat_both'.tr),
              AppHeroStat(value: '$stale', label: 'a2l_h_needs_update'.tr),
            ]
          : const [],
      tabs: [AppTabItem(_t('الصفحات', 'Pages')), AppTabItem(_t('المسارات', 'Flows'))],
      tab: _flowsTab ? 1 : 0,
      onTab: (i) => setState(() => _flowsTab = i == 1),
      actions: [
        AppButton.primary(
          key: const ValueKey('help.admin.export'),
          label: 'a2l_h_export'.tr,
          icon: Icons.file_download_outlined,
          onPressed: () => showHelpExportSheet(context, api: widget.api, flows: _flows),
        ),
        SupMoreButton(items: [
          SupMenuItem(label: 'a2l_h_stale_title'.tr, icon: Icons.update_rounded, onTap: _pickStaleDays),
        ]),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _flowsTab ? _addFlow : _addPage,
        icon: const Icon(Icons.add_rounded),
        label: Text(_flowsTab ? _t('مسار جديد', 'New flow') : _t('مدخل جديد', 'New entry')),
      ),
      body: LayoutBuilder(builder: (context, box) {
        final split = box.maxWidth >= kHelpAdminSplitWidth;
        final pad = SupPage.bodyPadding(context, fab: true);
        // the open row of a wide window: the one tapped, else the first one shown
        HelpPageRow? page;
        HelpFlow? flow;
        if (split && loaded) {
          if (!_flowsTab && pages.isNotEmpty) {
            page = pages.firstWhere((p) => '${p.pageId}|${p.role}' == _openPage, orElse: () => pages.first);
          } else if (_flowsTab && flows.isNotEmpty) {
            flow = flows.firstWhere((f) => '${f.role}|${f.key}' == _openFlow, orElse: () => flows.first);
          }
        }
        final list = ListView(
          padding: split ? EdgeInsetsDirectional.fromSTEB(pad.left, pad.top, AppSpace.sm, pad.bottom) : pad,
          children: [
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              AppChoiceChip(label: _t('الكل', 'All'), selected: _role == null, onTap: () => setState(() => _role = null)),
              for (final r in helpRoles) AppChoiceChip(label: helpRoleLabel(r, _ar), selected: _role == r, onTap: () => setState(() => _role = r)),
            ]),
            AppSpace.gapSm,
            AppSearchField(controller: _search, hint: _t('ابحث في الصفحات والمسارات', 'Search the pages and flows'), onChanged: (v) => setState(() => _q = v)),
            AppSpace.gapMd,
            if (_loading)
              const AppListSkeleton(items: 6, padding: EdgeInsets.zero)
            else if (_error != null)
              AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: _t('إعادة المحاولة', 'Retry'), onAction: _load)
            else if (!_flowsTab && pages.isEmpty)
              AppEmpty(icon: Icons.info_outline_rounded, title: _t('لا توجد مداخل', 'No entries'))
            else if (_flowsTab && flows.isEmpty)
              AppEmpty(icon: Icons.route_outlined, title: _t('لا توجد مسارات', 'No flows'))
            else if (!_flowsTab)
              for (final p in pages)
                HelpAdminRow(
                  icon: helpRoleIcon(p.role),
                  title: p.title.of(AppConfig.lang).isEmpty ? p.pageId : p.title.of(AppConfig.lang),
                  id: p.pageId,
                  role: helpRoleLabel(p.role, _ar),
                  status: helpRowStatus(p.title, needsUpdate: p.needsUpdate),
                  selected: page != null && page.pageId == p.pageId && page.role == p.role,
                  onTap: split ? () => setState(() => _openPage = '${p.pageId}|${p.role}') : () => _openPageScreen(p.pageId, p.role),
                )
            else
              for (final f in flows)
                HelpAdminRow(
                  icon: Icons.route_rounded,
                  title: f.title.of(AppConfig.lang).isEmpty ? f.key : f.title.of(AppConfig.lang),
                  id: f.key,
                  role: helpRoleLabel(f.role, _ar),
                  status: (countText(f.steps.length, ar1: 'خطوة واحدة', ar2: 'خطوتين', arFew: '{n} خطوات', arMany: '{n} خطوة', en1: '1 step', en: '{n} steps'), AppTone.neutral),
                  selected: flow != null && flow.role == f.role && flow.key == f.key,
                  onTap: split ? () => setState(() => _openFlow = '${f.role}|${f.key}') : () => _openFlowScreen(f),
                ),
          ],
        );
        if (!split) return list;
        final Widget detail;
        if (page != null) {
          detail = AdminHelpEditPane(
            key: ValueKey('help.admin.pane.${page.pageId}|${page.role}'),
            api: widget.api,
            pageId: page.pageId,
            role: page.role,
            onDone: _changed,
          );
        } else if (flow != null) {
          detail = AdminHelpFlowPane(key: ValueKey('help.admin.flow.${flow.role}|${flow.key}'), api: widget.api, flow: flow, onDone: _load);
        } else {
          detail = const SizedBox.shrink();
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: AppWidth.strip, child: list),
          Expanded(
            child: SingleChildScrollView(
              primary: false,
              padding: EdgeInsetsDirectional.fromSTEB(AppSpace.sm, pad.top, pad.right, pad.bottom),
              child: AppCard(child: detail),
            ),
          ),
        ]);
      }),
    );
  }
}

/// Both languages of a row's title are written.
bool helpRowComplete(HelpText title) => title.ar.trim().isNotEmpty && title.en.trim().isNotEmpty;

/// A page row's badge: which language is missing, else "Needs an update" (not saved for the server's `stale_days`),
/// else complete.
(String, AppTone) helpRowStatus(HelpText title, {bool needsUpdate = false}) {
  if (helpRowComplete(title)) return needsUpdate ? ('a2l_h_needs_update'.tr, AppTone.warning) : ('a2l_h_complete'.tr, AppTone.success);
  if (title.en.trim().isEmpty) return ('a2l_h_no_en'.tr, AppTone.warning);
  return ('a2l_h_no_ar'.tr, AppTone.warning);
}

/// The glyph of a help role's rows.
IconData helpRoleIcon(String role) => switch (role) {
      'super_admin' => Icons.admin_panel_settings_outlined,
      'org_admin' => Icons.apartment_rounded,
      'org_member' => Icons.badge_outlined,
      'teacher' => Icons.co_present_outlined,
      'parent' => Icons.family_restroom_rounded,
      _ => Icons.school_outlined,
    };

/// One row of the list (the reference's `.hrow`): the role's glyph, the title, the id in its chip with the role, the
/// status badge at the end.
class HelpAdminRow extends StatelessWidget {
  const HelpAdminRow({
    super.key,
    required this.icon,
    required this.title,
    required this.id,
    required this.role,
    required this.status,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String title, id, role;
  final (String, AppTone) status;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        highlight: selected,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
        child: Row(children: [
          _HelpGlyph(icon: icon),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
              const SizedBox(height: AppSpace.xxs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                  decoration: BoxDecoration(color: c.inputBg, borderRadius: BorderRadius.circular(AppRadius.chip)),
                  child: Text(id, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(context)),
                ),
                Text(role, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          AppStatusBadge(label: status.$1, tone: status.$2, dense: true),
        ]),
      ),
    );
  }
}

/// The tinted square of a help row.
class _HelpGlyph extends StatelessWidget {
  const _HelpGlyph({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final k = appKitTone(context, AppTone.info);
    return Container(
      width: AppTouch.min,
      height: AppTouch.min,
      decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Icon(icon, size: AppIconSize.md, color: k.ink),
    );
  }
}

/// Picks the page id and role of a new entry.
class _NewEntrySheet extends StatefulWidget {
  const _NewEntrySheet({required this.api, this.role});
  final AdminHelpApi api;
  final String? role;

  @override
  State<_NewEntrySheet> createState() => _NewEntrySheetState();
}

class _NewEntrySheetState extends State<_NewEntrySheet> {
  List<String> _ids = const [];
  String? _id;
  late String _role = widget.role ?? 'student';

  @override
  void initState() {
    super.initState();
    widget.api.pageIds().then((v) {
      if (mounted) setState(() => _ids = v);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppConfig.lang == 'ar';
    return AppSheetContent(
      title: ar ? 'مدخل مساعدة جديد' : 'New help entry',
      children: [
        AppDropdown<String>(
          value: _ids.contains(_id) ? _id : null,
          decoration: InputDecoration(labelText: ar ? 'الصفحة' : 'Page'),
          items: [for (final i in _ids) DropdownMenuItem(value: i, child: Text(i, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => _id = v),
        ),
        AppSpace.gapSm,
        AppDropdown<String>(
          value: _role,
          decoration: InputDecoration(labelText: ar ? 'الدور' : 'Role'),
          items: [for (final r in helpRoles) DropdownMenuItem(value: r, child: Text(helpRoleLabel(r, ar)))],
          onChanged: (v) => setState(() => _role = v ?? _role),
        ),
        AppSpace.gapLg,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppButton.primary(
            label: ar ? 'متابعة' : 'Continue',
            onPressed: _id == null ? null : () => Navigator.pop(context, (_id!, _role)),
          ),
        ),
      ],
    );
  }
}

/// Edit one entry (or create it when [isNew]) as its own page (a phone, or a new entry).
class AdminHelpEditPage extends StatelessWidget {
  const AdminHelpEditPage({super.key, required this.api, required this.pageId, required this.role, this.isNew = false});
  final AdminHelpApi api;
  final String pageId, role;
  final bool isNew;

  @override
  Widget build(BuildContext context) => BasePage(
        useWebCard: true,
        width: AppWidth.reading,
        appBar: ScreenAppBar(title: pageId),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: AdminHelpEditPane(api: api, pageId: pageId, role: role, isNew: isNew),
        ),
      );
}

/// The editor of one entry (the reference's editor card): the title, the Arabic / English switch, Export and Delete
/// in its head, the form, Save. On its own page it pops `true` after a save or a delete; beside the list it calls
/// [onDone] instead.
class AdminHelpEditPane extends StatefulWidget {
  const AdminHelpEditPane({super.key, required this.api, required this.pageId, required this.role, this.isNew = false, this.onDone});
  final AdminHelpApi api;
  final String pageId, role;
  final bool isNew;
  final VoidCallback? onDone;

  @override
  State<AdminHelpEditPane> createState() => _AdminHelpEditPaneState();
}

class _AdminHelpEditPaneState extends State<AdminHelpEditPane> {
  HelpDraft? _draft;
  String? _error;
  bool _saving = false;

  /// The language the form shows (the app's language first).
  late String _lang = AppConfig.lang == 'ar' ? 'ar' : 'en';

  bool get _ar => AppConfig.lang == 'ar';
  String _t(String ar, String en) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.isNew) {
      setState(() => _draft = HelpDraft(HelpEntry(pageId: widget.pageId, role: widget.role, title: HelpText.empty, summary: HelpText.empty)));
      return;
    }
    setState(() => _error = null);
    try {
      final e = await widget.api.page(widget.pageId, widget.role);
      if (mounted) setState(() => _draft = HelpDraft(HelpEntry.fromJson({...e.toJson(), 'page_id': widget.pageId, 'role': widget.role})));
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  void _done() {
    final done = widget.onDone;
    if (done != null) {
      done();
    } else {
      Navigator.pop(context, true);
    }
  }

  Future<void> _save() async {
    final d = _draft;
    if (d == null) return;
    final bad = d.validate();
    if (bad != null) {
      showAppNotice(bad, error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.api.savePage(widget.pageId, widget.role, d.toEntry());
      if (!mounted) return;
      showAppNotice(_t('تم الحفظ', 'Saved'));
      setState(() => _saving = false);
      _done();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await appConfirm(context, message: _t('حذف هذا المدخل؟', 'Delete this entry?'), danger: true);
    if (!ok) return;
    try {
      await widget.api.deletePage(widget.pageId, widget.role);
      if (mounted) _done();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = _draft;
    if (_error != null) {
      return AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: _t('إعادة المحاولة', 'Retry'), onAction: _load);
    }
    if (d == null) return const AppListSkeleton(items: 4, withAvatar: false, padding: EdgeInsets.zero);
    final title = d.title.value.of(AppConfig.lang);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title.isEmpty ? widget.pageId : title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
            Text('${helpRoleLabel(widget.role, _ar)} · ${widget.pageId}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            AppTabs(
              key: const ValueKey('help.admin.lang'),
              hug: true,
              index: _lang == 'ar' ? 0 : 1,
              onChanged: (i) => setState(() => _lang = i == 0 ? 'ar' : 'en'),
              items: const [AppTabItem('عربي'), AppTabItem('English')],
            ),
            IconButton(
              tooltip: _t('تصدير', 'Export'),
              constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
              onPressed: () => showHelpExportSheet(context, api: widget.api, pageId: widget.pageId, role: widget.role),
              icon: const Icon(Icons.file_download_outlined),
            ),
            if (!widget.isNew)
              IconButton(
                tooltip: _t('حذف', 'Delete'),
                constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ]),
        ],
      ),
      AppSpace.gapMd,
      HelpEntryForm(key: ValueKey('help.admin.form.$_lang'), draft: d, lang: _lang),
      AppSpace.gapLg,
      AppButton.primary(label: _t('حفظ', 'Save'), icon: Icons.check_rounded, busy: _saving, expand: true, onPressed: _saving ? null : _save),
    ]);
  }
}

/// Edit one flow (or create it when [isNew]) as its own page.
class AdminHelpFlowPage extends StatelessWidget {
  const AdminHelpFlowPage({super.key, required this.api, required this.flow, this.isNew = false});
  final AdminHelpApi api;
  final HelpFlow flow;
  final bool isNew;

  @override
  Widget build(BuildContext context) => BasePage(
        useWebCard: true,
        width: AppWidth.reading,
        appBar: ScreenAppBar(title: isNew ? (AppConfig.lang == 'ar' ? 'مسار جديد' : 'New flow') : flow.key),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: AdminHelpFlowPane(api: api, flow: flow, isNew: isNew),
        ),
      );
}

/// The editor of one flow: its role and Delete in the head, the form, Save; pops `true` on its own page, calls
/// [onDone] beside the list.
class AdminHelpFlowPane extends StatefulWidget {
  const AdminHelpFlowPane({super.key, required this.api, required this.flow, this.isNew = false, this.onDone});
  final AdminHelpApi api;
  final HelpFlow flow;
  final bool isNew;
  final VoidCallback? onDone;

  @override
  State<AdminHelpFlowPane> createState() => _AdminHelpFlowPaneState();
}

class _AdminHelpFlowPaneState extends State<AdminHelpFlowPane> {
  late final FlowDraft _draft = FlowDraft(widget.flow, isNew: widget.isNew);
  List<String> _ids = const [];
  bool _saving = false;

  bool get _ar => AppConfig.lang == 'ar';
  String _t(String ar, String en) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    widget.api.pageIds().then((v) {
      if (mounted) setState(() => _ids = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _done() {
    final done = widget.onDone;
    if (done != null) {
      done();
    } else {
      Navigator.pop(context, true);
    }
  }

  Future<void> _save() async {
    final bad = _draft.validate();
    if (bad != null) {
      showAppNotice(bad, error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final f = _draft.toFlow();
      await widget.api.saveFlow(f.role, f.key, f);
      if (!mounted) return;
      showAppNotice(_t('تم الحفظ', 'Saved'));
      setState(() => _saving = false);
      _done();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await appConfirm(context, message: _t('حذف هذا المسار؟', 'Delete this flow?'), danger: true);
    if (!ok) return;
    try {
      await widget.api.deleteFlow(widget.flow.role, widget.flow.key);
      if (mounted) _done();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = widget.flow.title.of(AppConfig.lang);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title.isEmpty ? (widget.isNew ? _t('مسار جديد', 'New flow') : widget.flow.key) : title,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
            Text(helpRoleLabel(widget.flow.role, _ar), style: AppType.meta(context)),
          ]),
        ),
        if (!widget.isNew)
          IconButton(
            tooltip: _t('حذف', 'Delete'),
            constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
      ]),
      AppSpace.gapSm,
      HelpFlowForm(draft: _draft, pageIds: _ids),
      AppSpace.gapLg,
      AppButton.primary(label: _t('حفظ', 'Save'), icon: Icons.check_rounded, busy: _saving, expand: true, onPressed: _saving ? null : _save),
    ]);
  }
}
