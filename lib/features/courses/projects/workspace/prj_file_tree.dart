// lib/features/courses/projects/workspace/prj_file_tree.dart — the team's files in the workspace (D-2764): grouped by
// folder, the open one marked, a dot on a file with unsaved changes, «ملف جديد» / «ارفع ملفًا», a ⋯ menu per file
// (rename, delete; an upload also opens), and the quota line. Plain values: the page owns the files and the calls.
// File names are drawn left-to-right (paths are ASCII by the server's rule) inside an Arabic page.
//
// Also here: [prjPathError] — the server's path rule, checked before a create / rename is sent.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../prj_models.dart';

/// Why [path] is not a valid workspace path (≤ 120 characters; letters, digits, `. _ - /` and space; no `..`, no
/// leading `/` or `.`), or null. [taken] = the paths already in the workspace.
String? prjPathError(String path, {Iterable<String> taken = const []}) {
  final p = path.trim();
  if (p.isEmpty) return t('اكتب اسم الملف', 'Write the file name');
  if (p.length > 120) return t('الاسم أطول من ١٢٠ حرفًا', 'The name is longer than 120 characters');
  if (p.startsWith('/') || p.startsWith('.')) return t('لا يبدأ الاسم بـ / أو .', 'The name cannot start with / or .');
  if (p.contains('..')) return t('لا يحتوي الاسم على ..', 'The name cannot contain ..');
  if (!RegExp(r'^[A-Za-z0-9._\- /]+$').hasMatch(p)) {
    return t('استخدم حروفًا إنجليزية وأرقامًا و . _ - / فقط', 'Use English letters, digits and . _ - / only');
  }
  if (p.endsWith('/')) return t('اكتب اسم الملف بعد المجلد', 'Write the file name after the folder');
  if (taken.contains(p)) return t('يوجد ملف بهذا الاسم', 'A file with this name exists');
  return null;
}

IconData prjFileIcon(PrjWorkspaceFile f) {
  if (f.isUpload) {
    final m = f.mime ?? '';
    if (m.startsWith('image/')) return Icons.image_outlined;
    if (m == 'application/pdf') return Icons.picture_as_pdf_outlined;
    return Icons.attach_file_rounded;
  }
  if (f.isDoc) return Icons.description_outlined;
  return Icons.code_rounded;
}

class PrjFileTree extends StatelessWidget {
  const PrjFileTree({
    super.key,
    required this.files,
    this.selectedPath,
    this.unsaved = const {},
    this.readOnly = false,
    this.canCreate = true,
    this.canUpload = false,
    this.usedBytes = 0,
    this.maxBytes = 0,
    this.maxFiles = 20,
    required this.onOpen,
    this.onNew,
    this.onUpload,
    this.onRename,
    this.onDelete,
  });

  final List<PrjWorkspaceFile> files;
  final String? selectedPath;
  final Set<String> unsaved;
  final bool readOnly;

  /// The project has a code or document kind (a new text file makes sense).
  final bool canCreate;

  /// The project has the `files` or `document` kind (uploads allowed).
  final bool canUpload;
  final int usedBytes;
  final int maxBytes;
  final int maxFiles;
  final ValueChanged<PrjWorkspaceFile> onOpen;
  final VoidCallback? onNew;
  final VoidCallback? onUpload;
  final ValueChanged<PrjWorkspaceFile>? onRename;
  final ValueChanged<PrjWorkspaceFile>? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sorted = [...files]..sort((a, b) {
        final fa = a.path.contains('/'), fb = b.path.contains('/');
        if (fa != fb) return fa ? 1 : -1; // the top level first, then folders
        return a.path.toLowerCase().compareTo(b.path.toLowerCase());
      });
    final full = files.length >= maxFiles;
    final rows = <Widget>[];
    String? folder;
    for (final f in sorted) {
      final i = f.path.lastIndexOf('/');
      final dir = i < 0 ? null : f.path.substring(0, i);
      if (dir != null && dir != folder) {
        rows.add(_FolderRow(name: dir));
      }
      folder = dir;
      rows.add(_FileRow(
        file: f,
        nested: dir != null,
        selected: f.path == selectedPath,
        unsaved: unsaved.contains(f.path),
        readOnly: readOnly,
        onOpen: () => onOpen(f),
        onRename: onRename == null || f.isUpload ? null : () => onRename!(f),
        onDelete: onDelete == null ? null : () => onDelete!(f),
      ));
    }
    final quota = [
      countText(files.length, ar1: 'ملف واحد', ar2: 'ملفان', arFew: 'ملفات', arMany: 'ملفًا', en1: 'file', en: 'files'),
      t('من $maxFiles', 'of $maxFiles'),
      if (maxBytes > 0 && usedBytes > 0) '· ${fileSizeLabel(usedBytes)} / ${fileSizeLabel(maxBytes)}',
    ].join(' ');
    return ColoredBox(
      color: c.cardBg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.sm, end: AppSpace.xxs, top: AppSpace.xs),
          child: Row(children: [
            Expanded(child: Text(t('الملفات', 'Files'), style: AppType.section(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (!readOnly && canCreate && onNew != null)
              AppIconButton(key: const ValueKey('prj.tree.new'), icon: Icons.note_add_outlined, tooltip: t('ملف جديد', 'New file'), onPressed: full ? null : onNew),
            if (!readOnly && canUpload && onUpload != null)
              AppIconButton(key: const ValueKey('prj.tree.upload'), icon: Icons.upload_file_rounded, tooltip: t('ارفع ملفًا', 'Upload a file'), onPressed: full ? null : onUpload),
          ]),
        ),
        Expanded(
          child: files.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Text(t('لا توجد ملفات بعد', 'No files yet'), style: AppType.meta(context)),
                )
              : ListView(padding: const EdgeInsets.only(bottom: AppSpace.sm), children: rows),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xxs, AppSpace.sm, AppSpace.sm),
          child: Text(quota, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ]),
    );
  }
}

class _FolderRow extends StatelessWidget {
  const _FolderRow({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: AppSpace.sm, end: AppSpace.sm, top: AppSpace.xs),
        child: Row(children: [
          Icon(Icons.folder_outlined, size: AppIconSize.sm, color: context.colors.textMedium),
          AppSpace.gapXs,
          Expanded(
            child: Text(name, style: AppType.meta(context), maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr),
          ),
        ]),
      );
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.file,
    required this.nested,
    required this.selected,
    required this.unsaved,
    required this.readOnly,
    required this.onOpen,
    this.onRename,
    this.onDelete,
  });
  final PrjWorkspaceFile file;
  final bool nested;
  final bool selected;
  final bool unsaved;
  final bool readOnly;
  final VoidCallback onOpen;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final menu = !readOnly && (onRename != null || onDelete != null);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
      child: Material(
        color: selected ? c.primaryWash : Colors.transparent,
        borderRadius: AppRadius.chipAll,
        child: InkWell(
          key: ValueKey('prj.tree.file.${file.path}'),
          borderRadius: AppRadius.chipAll,
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: nested ? AppSpace.lg : AppSpace.xs),
              child: Row(children: [
                Icon(prjFileIcon(file), size: AppIconSize.md, color: selected ? c.primary : c.textMedium),
                AppSpace.gapXs,
                Expanded(
                  child: Semantics(
                    selected: selected,
                    label: unsaved ? '${file.name}, ${t('تغييرات غير محفوظة', 'unsaved changes')}' : file.name,
                    excludeSemantics: true,
                    child: Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      textAlign: Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left,
                      style: AppType.row(context).copyWith(color: selected ? c.primary : c.textDark),
                    ),
                  ),
                ),
                if (unsaved)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                    child: SizedBox.square(
                      dimension: AppSpace.xs,
                      child: DecoratedBox(decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle)),
                    ),
                  ),
                if (menu)
                  PopupMenuButton<String>(
                    tooltip: t('خيارات الملف', 'File options'),
                    icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: c.textMedium),
                    onSelected: (v) => v == 'rename' ? onRename?.call() : onDelete?.call(),
                    itemBuilder: (_) => [
                      if (onRename != null) PopupMenuItem(value: 'rename', child: Text(t('أعد التسمية', 'Rename'))),
                      if (onDelete != null) PopupMenuItem(value: 'delete', child: Text(t('احذف', 'Delete'))),
                    ],
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
