// lib/features/courses/projects/workspace/prj_versions_sheet.dart — «النسخ السابقة» of a team's workspace (D-2764):
// «احفظ نسخة» with an optional name, the list newest first (a person's own versions by name, the server's
// automatic ones — on every submission, at most one an hour of changes, before a restore — marked as such), and
// «استرجاع», which is a NEW save of the old files (the state before it is kept as an automatic version, so a restore
// can be undone). Also the conflict panel: when a teammate saved the open file meanwhile, the person chooses which
// copy stays.
//
//   showPrjVersionsSheet(context, api: api, courseId:, projectId:, beforeRestore: flushAll, onRestored: reload)
//   PrjVersionsList(body:, onRestore:, onSave:)          plain values (the layout test pumps it)
//   PrjConflictPanel(path:, mine:, theirs:, onKeepMine:, onTakeTheirs:)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_code_theme.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../prj_api.dart';
import '../prj_models.dart';
import '../prj_texts.dart';

/// Opens the versions sheet; resolves true when a version was restored (the page reloads its files).
Future<bool> showPrjVersionsSheet(
  BuildContext context, {
  required PrjApi api,
  required int courseId,
  required int projectId,
  bool readOnly = false,
  Future<void> Function()? beforeSave,
}) async {
  final r = await showAppSheet<bool>(
    context,
    (_) => _VersionsLoader(api: api, courseId: courseId, projectId: projectId, readOnly: readOnly, beforeSave: beforeSave),
  );
  return r == true;
}

class _VersionsLoader extends StatefulWidget {
  const _VersionsLoader({required this.api, required this.courseId, required this.projectId, required this.readOnly, this.beforeSave});
  final PrjApi api;
  final int courseId;
  final int projectId;
  final bool readOnly;
  final Future<void> Function()? beforeSave;

  @override
  State<_VersionsLoader> createState() => _VersionsLoaderState();
}

class _VersionsLoaderState extends State<_VersionsLoader> {
  PrjVersionsBody? _body;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final b = await widget.api.versions(widget.courseId, widget.projectId);
      if (mounted) {
        setState(() {
          _body = b;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = prjErrorMessage(e));
    }
  }

  Future<void> _save(String label) async {
    setState(() => _busy = true);
    try {
      await widget.beforeSave?.call();
      await widget.api.saveVersion(widget.courseId, widget.projectId, label: label);
      showAppNotice(t('حُفظت النسخة', 'Version saved'));
      await _load();
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(PrjVersion v) async {
    final ok = await appConfirm(context,
        message: t('سترجع ملفات الفريق إلى هذه النسخة. تُحفظ الحالة الحالية نسخةً تلقائية فيمكنك العودة إليها.',
            'The team\'s files go back to this version. The current state is kept as an automatic version, so you can come back to it.'),
        confirmLabel: t('استرجاع', 'Restore'));
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.beforeSave?.call();
      await widget.api.restoreVersion(widget.courseId, widget.projectId, v.id);
      showAppNotice(t('استُرجعت النسخة', 'Version restored'));
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      showAppNotice(prjErrorMessage(e), error: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: t('النسخ السابقة', 'Earlier versions'),
        icon: Icons.history_rounded,
        tone: AppTone.info,
        children: [
          if (_error != null)
            AppErrorState(message: _error, onRetry: _load, compact: true)
          else if (_body == null)
            const AppListSkeleton(items: 3, withAvatar: false)
          else
            PrjVersionsList(body: _body!, busy: _busy, readOnly: widget.readOnly, onSave: _save, onRestore: _restore),
        ],
      );
}

/// The list and the «احفظ نسخة» row, from plain values.
class PrjVersionsList extends StatefulWidget {
  const PrjVersionsList({super.key, required this.body, this.busy = false, this.readOnly = false, this.onSave, this.onRestore});
  final PrjVersionsBody body;
  final bool busy;
  final bool readOnly;
  final Future<void> Function(String label)? onSave;
  final ValueChanged<PrjVersion>? onRestore;

  @override
  State<PrjVersionsList> createState() => _PrjVersionsListState();
}

class _PrjVersionsListState extends State<PrjVersionsList> {
  final _label = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.body.items;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (!widget.readOnly && widget.onSave != null) ...[
        AppField(
          controller: _label,
          label: t('اسم النسخة (اختياري)', 'Version name (optional)'),
          hint: t('مثلًا: قبل إضافة الرسوم', 'e.g. before adding the charts'),
          maxLength: 80,
        ),
        AppSpace.gapXs,
        AppButton.primary(
          key: const ValueKey('prj.versions.save'),
          label: t('احفظ نسخة', 'Save a version'),
          icon: Icons.bookmark_add_outlined,
          busy: widget.busy,
          expand: true,
          onPressed: () async {
            await widget.onSave!(_label.text.trim());
            _label.clear();
          },
        ),
        AppSpace.gapMd,
      ],
      Text(t('${items.length} من ${widget.body.max} نسخة محفوظة', '${items.length} of ${widget.body.max} versions kept'), style: AppType.meta(context)),
      AppSpace.gapXs,
      if (items.isEmpty)
        Text(t('لا توجد نسخ بعد. تُحفظ نسخة تلقائيًا عند كل تسليم.', 'No versions yet. One is kept automatically at every submission.'),
            style: AppType.body(context))
      else
        for (final v in items) _VersionRow(version: v, readOnly: widget.readOnly || widget.busy, onRestore: widget.onRestore),
    ]);
  }
}

class _VersionRow extends StatelessWidget {
  const _VersionRow({required this.version, required this.readOnly, this.onRestore});
  final PrjVersion version;
  final bool readOnly;
  final ValueChanged<PrjVersion>? onRestore;

  @override
  Widget build(BuildContext context) {
    final v = version;
    final title = v.label.trim().isNotEmpty ? v.label.trim() : (v.auto ? t('نسخة تلقائية', 'Automatic version') : t('نسخة', 'Version'));
    final meta = [
      if (v.createdAt != null) AppTime.dateTime(v.createdAt!),
      if (v.createdBy != null && v.createdBy!.name.isNotEmpty) v.createdBy!.name,
      t('${v.files} ملف', '${v.files} files'),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        child: Row(children: [
          Icon(v.auto ? Icons.schedule_rounded : Icons.bookmark_outline_rounded, size: AppIconSize.md, color: context.colors.textMedium),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.row(context), maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(meta, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (!readOnly && onRestore != null)
            AppButton.ghost(key: ValueKey('prj.versions.restore.${v.id}'), label: t('استرجاع', 'Restore'), onPressed: () => onRestore!(v)),
        ]),
      ),
    );
  }
}

/// A teammate saved [path] while it was being edited here: which copy stays. [theirs] null content + deleted = they
/// deleted it (keeping mine writes it again).
class PrjConflictPanel extends StatelessWidget {
  const PrjConflictPanel({
    super.key,
    required this.path,
    required this.mine,
    required this.theirs,
    required this.onKeepMine,
    required this.onTakeTheirs,
  });
  final String path;
  final String mine;
  final PrjFileConflict theirs;
  final VoidCallback onKeepMine;
  final VoidCallback onTakeTheirs;

  @override
  Widget build(BuildContext context) {
    final who = theirs.by?.name.trim().isNotEmpty == true ? theirs.by!.name.trim() : t('زميل في الفريق', 'A teammate');
    final line = theirs.deleted
        ? t('حذف $who هذا الملف بينما كنت تعدّله.', '$who deleted this file while you were editing it.')
        : t('حفظ $who نسخة أحدث من هذا الملف بينما كنت تعدّله.', '$who saved a newer copy of this file while you were editing it.');
    return AppSheetContent(
      title: t('تغيّر الملف من زميل', 'A teammate changed this file'),
      subtitle: path,
      icon: Icons.merge_type_rounded,
      tone: AppTone.warning,
      footer: AppButtonRow(
        primary: AppButton.primary(
          key: const ValueKey('prj.conflict.mine'),
          label: theirs.deleted ? t('أبقِ ملفي', 'Keep my file') : t('أبقِ نسختي', 'Keep my copy'),
          onPressed: onKeepMine,
        ),
        secondary: [
          AppButton.secondary(
            key: const ValueKey('prj.conflict.theirs'),
            label: theirs.deleted ? t('احذفه أنا أيضًا', 'Delete it here too') : t('خذ نسخة زميلي', 'Take their copy'),
            onPressed: onTakeTheirs,
          ),
        ],
      ),
      children: [
        Text(line, style: AppType.body(context)),
        AppSpace.gapSm,
        Text(t('النسخة التي لا تختارها تبقى في «النسخ السابقة» إن كانت محفوظة.', 'The copy you do not choose stays in «Earlier versions» if it was saved there.'),
            style: AppType.meta(context)),
        if (!theirs.deleted) ...[
          AppSpace.gapMd,
          _Preview(title: t('نسخة زميلك', 'Their copy'), text: theirs.content ?? ''),
        ],
        AppSpace.gapSm,
        _Preview(title: t('نسختك', 'Your copy'), text: mine),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.title, required this.text});
  final String title;
  final String text;

  static const int _lines = 8;

  @override
  Widget build(BuildContext context) {
    final ct = AppCodeTheme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: AppType.label(context)),
      AppSpace.gapXs,
      DecoratedBox(
        decoration: BoxDecoration(
          color: ct.console,
          borderRadius: AppRadius.controlAll,
          border: Border.all(color: ct.edge, width: AppBorder.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Text(
            text.isEmpty ? '—' : text,
            maxLines: _lines,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            style: ct.sized(AppCodeTheme.small, color: ct.consoleText),
          ),
        ),
      ),
    ]);
  }
}
