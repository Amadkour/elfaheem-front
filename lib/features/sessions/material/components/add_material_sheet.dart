// shared/session/components/add_material_sheet.dart
//
// Bottom sheet (mobile) / centered dialog (wide screens & web) for adding a
// new material (file upload or external link).
// Scoped to TeacherCourseScreenProvider via context.read — no extra provider
// wrapper needed since it's always opened from within the provider scope.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show AppAccent;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/utils/helpers.dart';

/// The dialog's width on a wide window.
const double _kDialogW = 560;

/// What a picked file is.
enum _Pick { image, video, document, other }

// ─────────────────────────────────────────────────────────────────────────────
// Public entry — small button that opens the sheet/dialog
// ─────────────────────────────────────────────────────────────────────────────

class AddMaterialButton extends StatelessWidget {
  final int sessionId;

  const AddMaterialButton({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context) {
    // a tonal action in the panel header: the emerald tint with emerald ink (the gradient pill is gone, D-622)
    return AppButton.tonal(
      label: 'add_material'.tr,
      icon: Icons.add_rounded,
      size: AppButtonSize.sm,
      onPressed: () => showAddMaterialSheet(context, sessionId: sessionId),
    );
  }
}

/// Opens the Add Material UI, picking the right chrome for the current
/// screen size: a bottom sheet on phones, a centered card on wide screens.
Future<void> showAddMaterialSheet(
    BuildContext context, {
      required int sessionId,
      int initialMode = 0,
      int? initialFileType,
      ({String name, int size})? preview,
    }) async {
  final provider = context.read<TeacherCourseScreenProvider>();
  await showAppSheet<void>(
    context,
    mode: appSheetIsSide(context) ? AppSheetMode.dialog : AppSheetMode.auto,
    width: _kDialogW,
    (_) => ChangeNotifierProvider.value(
      value: provider,
      child: AddMaterialSheet(sessionId: sessionId, initialMode: initialMode, initialFileType: initialFileType, preview: preview),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// The sheet / dialog content
// ─────────────────────────────────────────────────────────────────────────────

class AddMaterialSheet extends StatefulWidget {
  final int sessionId;
  /// 0 = file, 1 = link; the Add materials page opens a link on the link tab.
  final int initialMode;

  /// What the zone picks straight away: 0 image · 1 video · 2 document · 3 any other file. Null: any file on the web,
  /// a question on a phone (the photo library and the files are two pickers there).
  final int? initialFileType;

  /// A file already chosen (a render).
  final ({String name, int size})? preview;

  const AddMaterialSheet({
    super.key,
    required this.sessionId,
    this.initialMode = 0,
    this.initialFileType,
    this.preview,
  });

  @override
  State<AddMaterialSheet> createState() => _AddMaterialSheetState();
}

class _AddMaterialSheetState extends State<AddMaterialSheet> {
  late int _mode = widget.initialMode; // 0 = file, 1 = link
  PlatformFile? _pickedFile;
  int _pickedSize = 0; // PlatformFile.size was removed in file_picker v12
  bool _saving = false;

  String? _nameError;
  String? _fileError;
  String? _urlError;
  String? _submitError;

  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();

  static const _documentExtensions = [
    'pdf',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'ppt',
    'pptx',
    'csv',
    'py',
    'txt',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  // ── File picker ────────────────────────────────────────────────────────────

  Future<void> _pickFile() async {
    final asked = widget.initialFileType;
    final kind = asked != null ? _Pick.values[asked] : (kIsWeb ? _Pick.other : await _askKind());
    if (kind == null || !mounted) return;
    // file_picker v12+: pickFile() returns PlatformFile? (null if cancelled).
    // Nothing is buffered here — mobile streams from disk via the background
    // upload queue (see _submit); on web the bytes are read in _submit.
    final f = await FilePicker.pickFile(
      type: switch (kind) {
        _Pick.image => FileType.image,
        _Pick.video => FileType.video,
        _Pick.document => FileType.custom,
        _Pick.other => FileType.any,
      },
      allowedExtensions: kind == _Pick.document ? _documentExtensions : null,
    );
    if (f == null) return;
    final size = f.lengthSync() ?? await f.length() ?? 0;
    if (!mounted) return;
    setState(() {
      _pickedFile = f;
      _pickedSize = size;
      _nameCtrl.text = _prettifyFileName(f.name);
      _fileError = null;
    });
    HapticFeedback.selectionClick();
  }

  /// Photos, videos and files live in different pickers on a phone.
  Future<_Pick?> _askKind() => showAppSheet<_Pick>(
        context,
        (ctx) => T2Scope(
          child: ClSheet(
            title: t('ماذا تريد أن ترفع؟', 'What do you want to upload?'),
            footer: const [],
            children: [
              for (final (i, (k, icon, label)) in [
                (_Pick.document, Icons.description_outlined, t('مستند (PDF أو عرض تقديمي)', 'A document (PDF, slides)')),
                (_Pick.video, Icons.videocam_outlined, t('فيديو', 'A video')),
                (_Pick.image, Icons.image_outlined, t('صورة', 'An image')),
                (_Pick.other, Icons.insert_drive_file_outlined, t('ملف آخر', 'Another file')),
              ].indexed) ...[
                if (i > 0) AppSpace.gapXs,
                ClOptionCard(title: label, icon: icon, selected: false, onTap: () => Navigator.of(ctx).pop(k)),
              ],
            ],
          ),
        ),
      );

  /// Turns a raw file name into a clean, human-friendly title.
  /// "lecture_03-intro_to_AI.final.pdf" -> "Lecture 03 Intro To AI Final"
  String _prettifyFileName(String fileName) {
    // 1. Remove the extension
    final dot = fileName.lastIndexOf('.');
    var name = dot > 0 ? fileName.substring(0, dot) : fileName;

    // 2. Replace separators with spaces
    name = name.replaceAll(RegExp(r'[_\-.]+'), ' ');

    // 3. Split camelCase: "introToAI" -> "intro To AI"
    name = name.replaceAllMapped(
      RegExp(r'(?<=[a-z])(?=[A-Z])'),
          (_) => ' ',
    );

    // 4. Collapse extra whitespace
    name = name.replaceAll(RegExp(r'\s+'), ' ').trim();

    // 5. Capitalize each word (no effect on Arabic, which has no casing)
    return name
        .split(' ')
        .map((w) => w.isEmpty
        ? w
        : w == w.toUpperCase() && w.length <= 4
        ? w // keep acronyms like AI, PDF, ML
        : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
  /// Video length in whole seconds (mobile/desktop only; null on web / on error).
  Future<int?> _probeDuration(PlatformFile f) async {
    if (kIsWeb || f.path == null) return null;
    final c = VideoPlayerController.file(File(f.path!));
    try {
      await c.initialize();
      final s = c.value.duration.inSeconds;
      return s > 0 ? s : null;
    } catch (_) {
      return null;
    } finally {
      await c.dispose();
    }
  }

  void _clearFile() {
    setState(() => _pickedFile = null);
  }

  Future<void> _pasteUrl() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty && mounted) {
      setState(() {
        _urlCtrl.text = text;
        _urlError = null;
      });
    }
  }

  // ── Submit ─────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    setState(() {
      _submitError = null;
      _nameError = _nameCtrl.text.trim().isEmpty
          ? 'please_enter_name'.tr
          : null;
      _fileError = _mode == 0 && _pickedFile == null
          ? 'please_pick_file'.tr
          : null;
      _urlError = _mode == 1 && _urlCtrl.text.trim().isEmpty
          ? 'please_enter_url'.tr
          : null;
    });

    if (_nameError != null || _fileError != null || _urlError != null) {
      HapticFeedback.selectionClick();
      return;
    }

    final name = _nameCtrl.text.trim();
    final prov = context.read<TeacherCourseScreenProvider>();

    if (_mode == 0) {
      final isVideo = _kindOf(_pickedFile!.name) == _Pick.video;
      // `path` is only valid on mobile / desktop; on web read the bytes.
      final path = kIsWeb ? null : _pickedFile!.path;
      Uint8List? bytes;
      if (kIsWeb) {
        try {
          bytes = await _pickedFile!.readAsBytes();
        } catch (_) {
          bytes = null;
        }
      }

      // `kIsWeb` is the reliable platform check — file_picker can hand back
      // a non-null `.path` on web too (a blob reference, not a filesystem
      // path), and dart:io.File(path) throws on web the instant it's built.
      //   • mobile/desktop -> stream from `path`
      //   • web            -> upload the picked `bytes`
      final bool canUpload = kIsWeb ? bytes != null : path != null;
      if (!canUpload) {
        setState(() => _fileError = 'file_load_failed'.tr);
        return;
      }

      final int? durationSeconds =
      isVideo ? await _probeDuration(_pickedFile!) : null;

      // Every file type now goes through the app-wide background upload
      // queue: the sheet closes immediately and progress / failures show in
      // UploadProgressFooter on any screen (presign -> PUT -> confirm).
      prov.uploadFileMaterialInBackground(
        sessionId: widget.sessionId,
        filePath: path ?? '',
        bytes: kIsWeb ? bytes : null,
        durationSeconds: durationSeconds,
        fileName: _pickedFile!.name,
        name: name,
        description: _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
      );
      if (mounted) Navigator.pop(context);
      return;
    } else {
      setState(() => _saving = true);
      try {
        await prov.addLinkMaterial(
          sessionId: widget.sessionId,
          name: name,
          url: _urlCtrl.text.trim(),
          description: _descCtrl.text.trim().isEmpty
              ? null
              : _descCtrl.text.trim(),
        );
        if (mounted) Navigator.pop(context);
      } catch (_) {
        if (mounted) setState(() => _submitError = 'generic_error'.tr);
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  bool get _isValid {
    if (_nameCtrl.text.trim().isEmpty) return false;
    if (_mode == 0) return _pickedFile != null || widget.preview != null;
    return _urlCtrl.text.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final sessions = Provider.of<TeacherCourseScreenProvider?>(context, listen: false)?.sessions ?? const [];
    final session = sessions.where((s) => s.id == widget.sessionId).map((s) => s.name).firstOrNull;
    final picked = _pickedFile == null ? widget.preview : (name: _pickedFile!.name, size: _pickedSize);
    return Directionality(
      textDirection: Helpers.pageDirection,
      child: T2Scope(
        child: ListenableBuilder(
          listenable: Listenable.merge([_nameCtrl, _urlCtrl]),
          builder: (context, _) => ClSheet(
            title: 't1_cp_mat_title'.tr,
            subtitle: session == null ? 't1_cp_mat_sub'.tr : '${'t1_cp_mat_sub'.tr}${t('، ', ', ')}$session',
            fill: false,
            busy: _saving,
            footer: [
              // faded while the form is incomplete; a tap still runs the checks, which say what is missing
              AnimatedOpacity(
                opacity: _isValid || _saving ? 1 : 0.5,
                duration: AppMotion.of(context).fast,
                child: AppButton.primary(
                  key: const ValueKey('material.add'),
                  label: 't1_cp_mat_add'.tr,
                  icon: Icons.upload_rounded,
                  size: AppButtonSize.lg,
                  expand: true,
                  busy: _saving,
                  onPressed: _saving ? null : _submit,
                ),
              ),
              AppButton.secondary(label: 't1_cp_cancel'.tr, size: AppButtonSize.lg, onPressed: _saving ? null : () => Navigator.pop(context)),
            ],
            children: [
              AppTabs(
                expand: true,
                index: _mode,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _mode = v;
                    _fileError = null;
                    _urlError = null;
                  });
                },
                items: [
                  AppTabItem('file_mode'.tr, icon: Icons.description_outlined),
                  AppTabItem('link_mode'.tr, icon: Icons.link_rounded),
                ],
              ),
              AppSpace.gapMd,
              if (_mode == 0)
                _DropZone(picked: picked, errorText: _fileError, onTap: _pickFile, onClear: _clearFile)
              else
                ClField(
                  controller: _urlCtrl,
                  label: 'url_label'.tr,
                  hint: 'link_url_hint'.tr,
                  ltr: true,
                  errorText: _urlError,
                  keyboard: TextInputType.url,
                  onChanged: (_) {
                    if (_urlError != null) setState(() => _urlError = null);
                  },
                  suffix: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                    child: ClLink(label: 'paste_url'.tr, onPressed: _pasteUrl),
                  ),
                ),
              AppSpace.gapMd,
              ClField(
                controller: _nameCtrl,
                label: 'name_label'.tr,
                hint: 'material_name_hint'.tr,
                errorText: _nameError,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
              ),
              AppSpace.gapMd,
              ClField(
                controller: _descCtrl,
                label: t('الوصف', 'Description'),
                note: 't1_cp_optional'.tr,
                hint: t('مثال: راجعها قبل حصة الخميس', 'For example: read it before Thursday'),
                minLines: 1,
                maxLines: 3,
              ),
              if (_submitError != null) ...[
                AppSpace.gapSm,
                AppBanner(icon: Icons.error_outline_rounded, text: _submitError!, color: context.colors.danger),
              ],
              if (_mode == 0) ...[
                AppSpace.gapSm,
                Row(children: [
                  Icon(Icons.info_outline_rounded, size: AppIconSize.sm, color: context.colors.textMedium),
                  AppSpace.gapXs,
                  Expanded(child: Text('t1_cp_mat_bg'.tr, style: AppType.meta(context))),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

_Pick _kindOf(String name) {
  final dot = name.lastIndexOf('.');
  return switch (dot < 0 ? '' : name.substring(dot + 1).toLowerCase()) {
    'mp4' || 'mov' || 'm4v' || 'mkv' || 'webm' || 'avi' || '3gp' || 'ts' || 'mpg' || 'mpeg' || 'wmv' || 'flv' => _Pick.video,
    'png' || 'jpg' || 'jpeg' || 'gif' || 'webp' || 'heic' || 'heif' || 'bmp' || 'svg' => _Pick.image,
    'pdf' || 'doc' || 'docx' || 'ppt' || 'pptx' || 'xls' || 'xlsx' || 'csv' || 'txt' => _Pick.document,
    _ => _Pick.other,
  };
}

/// The dashed zone (`.co-drop`): a tap picks a file, the chosen one sits in it with a remove button.
class _DropZone extends StatelessWidget {
  const _DropZone({required this.picked, required this.onTap, required this.onClear, this.errorText});

  final ({String name, int size})? picked;
  final String? errorText;
  final VoidCallback onTap, onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final p = picked;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CustomPaint(
        foregroundPainter: ClDashedEdge(color: errorText != null ? c.danger : Color.lerp(set.tint, set.mark, .35)!, radius: AppRadius.tile),
        child: Material(
          color: Color.lerp(c.cardBg, set.tint, .3),
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('material.pick'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.lg - 2),
              child: Column(children: [
                Icon(Icons.file_upload_outlined, size: AppIconSize.xl, color: set.ink),
                AppSpace.gapXs,
                Text(p == null ? t('اضغط لاختيار الملف', 'Press to choose the file') : t('اضغط لاختيار ملف آخر', 'Press to choose another file'),
                    textAlign: TextAlign.center, style: AppType.bodyStrong(context).copyWith(color: set.ink)),
                const SizedBox(height: AppSpace.xxs),
                Text(t('PDF، صور، فيديو، عروض تقديمية', 'PDF, images, video, slides'), textAlign: TextAlign.center, style: AppType.meta(context)),
                if (p != null) ...[
                  AppSpace.gapSm,
                  Material(
                    color: c.cardBg,
                    borderRadius: AppRadius.controlAll,
                    child: ClBoxRow(
                      lead: switch (_kindOf(p.name)) {
                        _Pick.video => ClLead(icon: Icons.videocam_outlined, tone: set.tone),
                        _Pick.image => ClLead(icon: Icons.image_outlined, tone: kit.accent(AppAccent.mint)),
                        _Pick.document => ClLead(icon: Icons.description_outlined, tone: kit.error),
                        _Pick.other => ClLead(icon: Icons.insert_drive_file_outlined, tone: kit.accent(AppAccent.sky)),
                      },
                      title: p.name,
                      subtitle: _humanFileSize(p.size),
                      trailing: [
                        ClBoxButton(key: const ValueKey('material.clear'), icon: Icons.close_rounded, tooltip: t('إزالة الملف', 'Remove the file'), onTap: onClear),
                      ],
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
      if (errorText != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, top: AppSpace.xxs),
          child: Text(errorText!, style: AppType.meta(context).copyWith(color: c.danger)),
        ),
    ]);
  }
}

String _humanFileSize(int bytes) {
  final units = t('بايت|ك.ب|م.ب|ج.ب', 'B|KB|MB|GB').split('|');
  var i = 0;
  var size = bytes < 0 ? 0.0 : bytes.toDouble();
  while (size >= 1024 && i < units.length - 1) {
    size /= 1024;
    i++;
  }
  return '${appNumber(size, decimals: i == 0 || size >= 10 ? 0 : 1)} ${units[i]}';
}
