// A new template: choose what the sheet is (cover · mark sheet · MCQ answer table), photograph (phone) or upload (web
// and fallback) a BLANK sheet, let the server propose the boxes (`/mark-templates/detect`), then open the editor.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/marks/mark_templates_api.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_common.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_editor.dart';
import '../../hub/tea_sections.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

class MarkTemplateNewPage extends StatelessWidget {
  const MarkTemplateNewPage({super.key, this.orgId, this.kind, this.api, this.picker});
  final int? orgId;

  /// Fixed by the caller (an exam needs an answer table): the choice step is skipped.
  final MarkKind? kind;
  final MarkTemplatesApi? api;
  final MarkImagePicker? picker;

  @override
  Widget build(BuildContext context) => T2Scope(child: _MarkTemplateNewView(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _MarkTemplateNewView extends StatefulWidget {
  const _MarkTemplateNewView(this.page);
  final MarkTemplateNewPage page;

  @override
  State<_MarkTemplateNewView> createState() => _MarkTemplateNewPageState();
}

class _MarkTemplateNewPageState extends State<_MarkTemplateNewView> {
  late final MarkTemplatesApi _api = widget.page.api ?? MarkTemplatesApi();
  late MarkKind? _kind = widget.page.kind;
  bool _busy = false, _wholePhoto = false;
  String? _error;

  Future<void> _capture({required bool camera}) async {
    final kind = _kind;
    if (kind == null) return;
    final img = await (widget.page.picker ?? defaultMarkImagePicker)(camera: camera);
    if (img == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await _api.detect(img, orgId: widget.page.orgId, wholePhoto: _wholePhoto && kind == MarkKind.cover);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = markErrorText(r);
      });
      return;
    }
    final det = MarkDetect.fromJson(r.map);
    final spec = MarkSheetSpec.fromDetect(r.map, kind);
    final Uint8List bytes = img.$2;
    setState(() => _busy = false);
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => MarkTemplateEditorPage(api: _api, picker: widget.page.picker, orgId: widget.page.orgId, kind: kind, spec: spec, image: bytes, blankKey: det.blankKey),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    return TeaPage(
      pageKey: const ValueKey(kMarkTemplatesFeatureKey),
      bar: t('قالب ورقة جديد', 'New sheet template'),
      kicker: t('قالب ورقة جديد', 'New sheet template'),
      title: kind == null ? t('ما نوع الورقة؟', 'What kind of sheet is it?') : kind.label,
      subtitle: kind == null ? t('اختر ما يناسب ورقتك المطبوعة.', 'Pick what matches your printed sheet.') : kind.hint,
      steps: TeaSteps(steps: teaSteps([t('نوع الورقة', 'The sheet'), t('ورقة فارغة', 'A blank sheet'), t('الخانات', 'The boxes')], kind == null ? 0 : 1,
          onTap: widget.page.kind == null && !_busy ? (_) => setState(() => _kind = null) : null)),
      width: AppWidth.form,
      children: [
        AppCard(
          child: _busy
              ? Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const CircularProgressIndicator(),
                    AppSpace.gapMd,
                    Text(t('نبحث عن الخانات في الورقة…', 'Looking for the boxes on the sheet…'), style: AppType.row(context), textAlign: TextAlign.center),
                  ]),
                )
              : kind == null
                  ? _kindStep(context)
                  : _captureStep(context, kind),
        ),
      ],
    );
  }

  Widget _kindStep(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final k in MarkKind.values)
          TeaRow(icon: kindIcon(k), title: k.label, subtitle: k.hint, last: k == MarkKind.values.last, onTap: () => setState(() => _kind = k)),
      ]);

  Widget _captureStep(BuildContext context, MarkKind kind) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      TeaHead(t('صوّر ورقة فارغة', 'A picture of a blank sheet'),
          trailing: widget.page.kind == null ? AppButton.link(label: t('تغيير', 'Change'), onPressed: () => setState(() => _kind = null)) : null),
      AppSpace.gapSm,
      TeaBanner(
        icon: Icons.lightbulb_outline_rounded,
        text: t('استخدم ورقة فارغة غير معبأة. ضعها على سطح مستوٍ في إضاءة جيدة وأظهرها كاملة.', 'Use a BLANK sheet, nothing filled in. Lay it flat in good light and show all of it.'),
      ),
      if (kind == MarkKind.cover) ...[
        AppSpace.gapXs,
        AppSwitchTile(
          key: const ValueKey('mk.whole_photo'),
          title: t('رقم الطالب خارج الجدول المطبوع', "The student's number is outside the printed table"),
          subtitle: t('نحتفظ بالصورة كاملة لتحديد الرقم في أي مكان، مثل ركن مطوي.', 'We keep the whole photo so you can mark the number anywhere, like a folded corner.'),
          value: _wholePhoto,
          onChanged: (v) => setState(() => _wholePhoto = v),
        ),
      ],
      AppSpace.gapMd,
      if (_error != null) ...[TeaBanner(icon: Icons.error_outline_rounded, text: _error!, color: context.colors.danger), AppSpace.gapSm],
      if (canUseCamera) ...[
        AppButton.primary(expand: true, label: t('تصوير الورقة الفارغة', 'Photograph the blank sheet'), icon: Icons.photo_camera_outlined, onPressed: () => _capture(camera: true)),
        AppSpace.gapSm,
        AppButton.secondary(expand: true, label: t('رفع صورة بدلًا من ذلك', 'Upload a picture instead'), icon: Icons.upload_file_rounded, onPressed: () => _capture(camera: false)),
      ] else
        AppButton.primary(expand: true, label: t('رفع صورة الورقة الفارغة', 'Upload the blank sheet picture'), icon: Icons.upload_file_rounded, onPressed: () => _capture(camera: false)),
    ]);
  }
}
