// The library: the organization's saved templates for its own paper sheets (or the teacher's personal ones when there
// is no organization), a card each, and "New template". Entry point for every other screen: [openMarkTemplates].
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMapList, t;
import 'package:flutter_education_app/features/exams/marks/mark_templates_api.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_common.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_editor.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_new.dart';
import '../../hub/tea_sections.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

/// Opens the template library. With [pick] a tap on a card closes it and returns that template; otherwise a tap edits
/// it and the result is null. [orgId] null = the teacher's personal space; [kind] filters (and fixes the kind of a new one).
Future<MarkTemplate?> openMarkTemplates(BuildContext context, {int? orgId, String? kind, bool pick = false}) =>
    Navigator.of(context).push<MarkTemplate>(MaterialPageRoute(
      settings: const RouteSettings(name: MarkTemplatesPage.routeName),
      builder: (_) => MarkTemplatesPage(orgId: orgId, kind: kind, pick: pick),
    ));

class MarkTemplatesPage extends StatelessWidget {
  const MarkTemplatesPage({super.key, this.orgId, this.kind, this.pick = false, this.api, this.picker});
  static const routeName = '/exam/mark-templates';

  final int? orgId;
  final String? kind;
  final bool pick;
  final MarkTemplatesApi? api;
  final MarkImagePicker? picker;

  @override
  Widget build(BuildContext context) => T2Scope(child: _MarkTemplatesView(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _MarkTemplatesView extends StatefulWidget {
  const _MarkTemplatesView(this.page);
  final MarkTemplatesPage page;

  @override
  State<_MarkTemplatesView> createState() => _MarkTemplatesPageState();
}

class _MarkTemplatesPageState extends State<_MarkTemplatesView> {
  late final MarkTemplatesApi _api = widget.page.api ?? MarkTemplatesApi();
  List<MarkTemplate>? _items;
  String? _error;
  bool _loading = true;
  MarkKind? _filter;

  MarkKind? get _fixedKind => MarkKind.parse(widget.page.kind);

  @override
  void initState() {
    super.initState();
    _filter = _fixedKind;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items == null;
      _error = null;
    });
    final r = await _api.list(orgId: widget.page.orgId, kind: widget.page.kind);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _items = [for (final m in asMapList(r.map['items'])) MarkTemplate.fromJson(m)].where((x) => !x.retired).toList();
      } else {
        _error = markErrorText(r);
      }
    });
  }

  Future<void> _new() async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => MarkTemplateNewPage(orgId: widget.page.orgId, kind: _fixedKind, api: _api, picker: widget.page.picker)));
    if (mounted) _load();
  }

  Future<void> _edit(MarkTemplate tpl) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => MarkTemplateEditorPage(api: _api, picker: widget.page.picker, orgId: widget.page.orgId, template: tpl)));
    if (mounted) _load();
  }

  Future<void> _retire(MarkTemplate tpl) async {
    final ok = await appConfirm(context, message: teaDigits(t('حذف القالب "${tpl.name}"؟ الجلسات التي استخدمته تبقى كما هي.', 'Delete the template "${tpl.name}"? Sessions that used it are not changed.')), danger: true, confirmLabel: t('حذف', 'Delete'));
    if (!ok || !mounted) return;
    final r = await _api.retire(tpl.id);
    if (!mounted) return;
    if (r.ok) {
      showAppNotice(t('تم حذف القالب', 'Template deleted'));
      _load();
    } else {
      showAppNotice(markErrorText(r), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final shown = [for (final x in items ?? const <MarkTemplate>[]) if (_filter == null || x.kind == _filter) x];
    final filters = <MarkKind?>[null, ...MarkKind.values];
    return TeaPage(
      pageKey: const ValueKey(kMarkTemplatesFeatureKey),
      bar: widget.page.pick ? t('اختيار قالب ورقة', 'Choose a sheet template') : t('قوالب أوراقي', 'My sheet templates'),
      barActions: [AppRefreshAction(onRefresh: _load)],
      kicker: t('أوراقي', 'My sheets'),
      title: widget.page.pick ? t('اختيار قالب ورقة', 'Choose a sheet template') : t('قوالب أوراقي', 'My sheet templates'),
      subtitle: widget.page.orgId == null
          ? t('قوالبك الشخصية: لا يراها غيرك.', 'Your personal templates: only you see them.')
          : t('قوالب المؤسسة: يراها كل معلمي المؤسسة.', 'The organization\'s templates: every teacher of the organization sees them.'),
      primary: items == null ? null : AppButton.onHero(label: t('قالب جديد', 'New template'), icon: Icons.add_rounded, onPressed: _new),
      tabs: _fixedKind != null
          ? null
          : AppTabs(
              onHero: true,
              narrow: true,
              index: filters.indexOf(_filter),
              onChanged: (i) => setState(() => _filter = filters[i]),
              items: [for (final k in filters) AppTabItem(k == null ? t('الكل', 'All') : k.label)],
            ),
      width: AppWidth.content,
      onRefresh: _load,
      children: [
        if (_loading)
          const AppCard(child: AppListSkeleton(items: 4, padding: EdgeInsets.zero))
        else if (items == null)
          AppCard(
              child: AppEmpty(
                  icon: Icons.error_outline_rounded, title: _error ?? t('تعذّر التحميل', 'Could not load'), actionLabel: t('إعادة المحاولة', 'Try again'), onAction: _load))
        else if (shown.isEmpty)
          AppCard(
            child: AppEmpty(
              icon: Icons.description_outlined,
              title: t('لا توجد قوالب بعد', 'No templates yet'),
              message: t('صوّر ورقة فارغة وسنقترح عليك أماكن الحقول.', 'Photograph a blank sheet and we propose where the fields are.'),
              actionLabel: t('قالب جديد', 'New template'),
              onAction: _new,
            ),
          )
        else
          for (final (i, x) in shown.indexed)
            AppReveal(
              index: i,
              group: 'mark.templates',
              child: MarkTemplateCard(
                item: x,
                onTap: () => widget.page.pick ? Navigator.of(context).pop(x) : _edit(x),
                onDelete: widget.page.pick ? null : () => _retire(x),
              ),
            ),
      ],
    );
  }
}

class MarkTemplateCard extends StatelessWidget {
  const MarkTemplateCard({super.key, required this.item, this.onTap, this.onDelete});
  final MarkTemplate item;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Each sheet kind keeps its block tone everywhere: a stable tint behind its icon.
        _KindTile(kind: item.kind),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
              if (item.kind != null) TeaBadge(item.kind!.label),
              TeaBadge(t('${item.fieldsCount} حقول', '${item.fieldsCount} fields'), color: c.textMedium),
              if (item.totalMax != null) TeaBadge(t('المجموع ${numText(item.totalMax!)}', 'Total ${numText(item.totalMax!)}'), color: appInk(context, c.warning)),
              TeaBadge(t('الإصدار ${item.version}', 'Version ${item.version}'), color: c.textMedium),
            ]),
            AppSpace.gapXs,
            Text(
              [
                if (item.ownerName.isNotEmpty) item.ownerName,
                if (item.updatedAt != null) AppTime.dateTime(item.updatedAt!),
              ].join(' · '),
              style: AppType.meta(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ]),
        ),
        if (onDelete != null)
          IconButton(
            tooltip: t('حذف القالب', 'Delete template'),
            constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline_rounded, color: c.textMedium),
          ),
      ]),
    );
  }
}

class _KindTile extends StatelessWidget {
  const _KindTile({required this.kind});
  final MarkKind? kind;

  @override
  Widget build(BuildContext context) {
    final b = AppBlockColors.of(context, switch (kind) {
      MarkKind.answerTable => AppBlockTone.sky,
      MarkKind.markSheet => AppBlockTone.peach,
      MarkKind.cover => AppBlockTone.emerald,
      null => AppBlockTone.paper,
    });
    return AppIconBox(icon: kindIcon(kind), tone: KitTone(b.ink, b.surface, b.ink), size: AppTouch.min);
  }
}
