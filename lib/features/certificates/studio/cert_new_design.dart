// features/certificates/studio/cert_new_design.dart
//
// "A new design" (Tea2Certs, the wizard): the orientation, the look, the logo and the signature, then where to start
// from, beside a live sketch of the draft. [CertNewDesignForm] is plain values and callbacks; [CertNewDesignPage] is
// the page over the designer's provider, and it becomes the studio in place once the design exists (the list that
// opened it waits for one route). The ready designs stay one tap away ([CertNewDesignForm.ready]).
//
// The sketch follows the server's own drawing (back: features/certificates/certificate_draft_service.py): the paper, the
// double frame or the leading band, all from the app's primary colour.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_contrast.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/certificates/designer/cert_designer_panels.dart' show CertSignatureTuner;
import 'package:flutter_education_app/features/certificates/designer/certificate_design_models.dart' show colorToHex;
import 'package:flutter_education_app/features/certificates/designer/certificate_designer_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

/// Where a new design starts.
enum CertNewStart { draft, template, blank }

/// The looks, in the design's order.
const kCertNewStyles = ['classic', 'dark', 'modern'];

String certStyleLabel(String style) => switch (style) {
      'dark' => t('ليلي', 'Night'),
      'modern' => t('عصري', 'Modern'),
      _ => t('كلاسيكي', 'Classic'),
    };

/// The page: the form over a [CertificateDesignerProvider] of its own, then [studio] for the created design.
class CertNewDesignPage extends StatefulWidget {
  const CertNewDesignPage({super.key, required this.studio, required this.readyDesigns, this.orgId, this.provider});

  /// The editor of the design just made.
  final Widget Function(int designId) studio;

  /// The studio on a fresh page with the ready designs open over it.
  final Widget Function() readyDesigns;
  final int? orgId;

  @visibleForTesting
  final CertificateDesignerProvider? provider;

  @override
  State<CertNewDesignPage> createState() => _CertNewDesignPageState();
}

class _CertNewDesignPageState extends State<CertNewDesignPage> {
  late final CertificateDesignerProvider _p = widget.provider ?? CertificateDesignerProvider();
  Widget? _next;

  @override
  void dispose() {
    if (widget.provider == null) _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final next = _next;
    if (next != null) return next;
    return CertNewDesignView(
      provider: _p,
      orgId: widget.orgId,
      onCreated: (id) => setState(() => _next = widget.studio(id)),
      ready: AppTile(
        key: const ValueKey('cert-new-ready'),
        glyph: 'layers',
        title: t('أو اختر من التصاميم الجاهزة', 'Or pick a ready design'),
        subtitle: t('تصاميم كاملة بالعربية والإنجليزية، تغيّر ألوانها كما تشاء', 'Complete designs in Arabic and English, in the colours you like'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => setState(() => _next = widget.readyDesigns()),
      ),
    );
  }
}

/// The form wired to [provider]: uploads, the create calls and their errors.
class CertNewDesignView extends StatefulWidget {
  const CertNewDesignView({super.key, required this.provider, required this.ready, this.orgId, this.onCreated});
  final CertificateDesignerProvider provider;
  final int? orgId;

  /// The ready designs, under the three starting points.
  final Widget ready;

  /// Null: the host follows the provider's design itself.
  final ValueChanged<int>? onCreated;

  @override
  State<CertNewDesignView> createState() => _CertNewDesignViewState();
}

class _CertNewDesignViewState extends State<CertNewDesignView> {
  CertNewStart _start = CertNewStart.draft;
  CertificateDesignerProvider get _p => widget.provider;

  void _failed([String key = 'certd_upload_failed']) => showAppNotice(_p.errorMessage ?? key.tr, error: true);

  Future<Uint8List?> _pick({bool allowBackground = true}) async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400);
    if (f == null) return null;
    final bytes = await f.readAsBytes();
    if (!mounted) return null;
    return showAppImageCropper(context, bytes, allowBackground: allowBackground);
  }

  Future<void> _logo() async {
    final b = await _pick();
    if (b != null && !await _p.uploadLogo(b) && mounted) _failed();
  }

  Future<void> _signature() async {
    final b = await _pick();
    if (b != null && !await _p.uploadSignature(b) && mounted) _failed('cert_signature_failed');
  }

  Future<void> _create() async {
    final color = colorToHex(context.colors.primary);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bool ok;
    switch (_start) {
      case CertNewStart.draft:
        ok = await _p.createDraft(themeColorHex: color, dark: dark, orgId: widget.orgId);
      case CertNewStart.template:
        final bytes = await _pick(allowBackground: false); // a whole certificate page
        if (bytes == null) return;
        ok = await _p.createFromTemplateImage(bytes, orgId: widget.orgId);
      case CertNewStart.blank:
        ok = await _p.createBlank(orgId: widget.orgId);
    }
    if (!mounted) return;
    final id = _p.design?.id;
    if (!ok || id == null) {
      _failed('certificate_action_failed');
    } else {
      widget.onCreated?.call(id);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _p,
        builder: (context, _) => T2HeroPage(
          title: t('الشهادات', 'Certificates'),
          hero: AppHero(
            kicker: t('تصميم جديد', 'New design'),
            title: t('لنجهّز لك أول مسودة', "Let's make your first draft"),
            subtitle: t('اختر الاتجاه والطابع، وارفع شعارك وتوقيعك، ونرتّب لك الباقي.', 'Pick the orientation and the look, add your logo and signature; we arrange the rest.'),
          ),
          children: [
            CertNewDesignForm(
              orientation: _p.wizardOrientation,
              onOrientation: _p.setWizardOrientation,
              style: _p.wizardStyle,
              onStyle: _p.setWizardStyle,
              logoUrl: _p.pendingLogoUrl,
              onLogo: () => unawaited(_logo()),
              onRemoveLogo: _p.removePendingLogo,
              logoHint: widget.orgId != null ? 'cert_logo_org_hint'.tr : t('يظهر أعلى الشهادة', 'Shown at the top of the certificate'),
              signatureUrl: _p.pendingSignatureUrl,
              onSignature: () => unawaited(_signature()),
              onRemoveSignature: _p.removePendingSignature,
              signatureTuner: _p.pendingSignatureUrl != null && _p.canReprocess('pending')
                  ? CertSignatureTuner(
                      ink: _p.sigInk('pending'),
                      strength: _p.sigStrength('pending'),
                      enabled: !_p.busy,
                      onInk: (ink) => _p.reprocessSignature('pending', inkColor: ink),
                      onStrength: (v) => _p.reprocessSignature('pending', keepInk: true, strength: v),
                    )
                  : null,
              start: _start,
              onStart: (s) => setState(() => _start = s),
              ready: widget.ready,
              busy: _p.busy,
              onCancel: () => unawaited(Navigator.of(context).maybePop()),
              onCreate: _create,
            ),
          ],
        ),
      );
}

/// The form card and the preview beside it (under it on a phone).
class CertNewDesignForm extends StatelessWidget {
  const CertNewDesignForm({
    super.key,
    required this.orientation,
    required this.onOrientation,
    required this.style,
    required this.onStyle,
    required this.logoUrl,
    required this.onLogo,
    required this.onRemoveLogo,
    required this.logoHint,
    required this.signatureUrl,
    required this.onSignature,
    required this.onRemoveSignature,
    required this.start,
    required this.onStart,
    required this.ready,
    required this.busy,
    required this.onCancel,
    required this.onCreate,
    this.signatureTuner,
  });

  final String orientation, style, logoHint;
  final ValueChanged<String> onOrientation, onStyle;
  final String? logoUrl, signatureUrl;
  final VoidCallback onLogo, onRemoveLogo, onSignature, onRemoveSignature, onCancel;

  /// The ink and strength of the uploaded signature's clean-up.
  final Widget? signatureTuner;
  final CertNewStart start;
  final ValueChanged<CertNewStart> onStart;
  final Widget ready;
  final bool busy;
  final Future<void> Function() onCreate;

  static const double _twoFrom = 900, _side = 340, _rowFrom = 560, _sideBySide = 310;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final preview = _Preview(orientation: orientation, style: style, logoUrl: logoUrl, signatureUrl: signatureUrl);
        if (box.maxWidth < _twoFrom) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_form(context), const SizedBox(height: AppSpace.md), preview]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _form(context)),
          const SizedBox(width: AppSpace.ml),
          SizedBox(width: _side, child: preview),
        ]);
      });

  Widget _form(BuildContext context) {
    final c = context.colors;
    Widget gap() => const SizedBox(height: AppSpace.ml);
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= _rowFrom;
        final logo = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppFieldLabel(t('الشعار', 'Logo')),
          _AssetTile(
            id: 'logo',
            glyph: 'picture',
            url: logoUrl,
            name: logoUrl == null ? t('ارفع شعارك', 'Upload your logo') : t('شعارك', 'Your logo'),
            note: logoUrl == null ? logoHint : null,
            enabled: !busy,
            onPick: onLogo,
            onRemove: onRemoveLogo,
          ),
        ]);
        final signature = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppFieldLabel(t('صورة توقيعك', 'Your signature')),
          _AssetTile(
            id: 'signature',
            glyph: 'signing',
            url: signatureUrl,
            name: signatureUrl == null ? t('ارفع توقيعك', 'Upload your signature') : t('توقيعك', 'Your signature'),
            note: signatureUrl == null ? t('صوّره على ورقة بيضاء، ونزيل الخلفية', 'On white paper; we remove the background') : null,
            done: signatureUrl == null ? null : t('أزلنا الخلفية', 'Background removed'),
            enabled: !busy,
            onPick: onSignature,
            onRemove: onRemoveSignature,
          ),
          ?signatureTuner,
        ]);
        final starts = [
          for (final (s, glyph, tone, title, body) in [
            (CertNewStart.draft, 'magic', AppAreaScope.of(context).tone, t('مسودة من ألوان التطبيق', "A draft in the app's colours"), t('الأسرع، وتعدّلها لاحقًا', 'The fastest; change it later')),
            (CertNewStart.template, 'uploadup', c.kit.partnerTone, t('قالبي الخاص', 'My own template'), t('ارفع صورة شهادتك', 'Upload a picture of your certificate')),
            (CertNewStart.blank, 'blankpage', null, t('صفحة فارغة', 'A blank page'), t('صمّم من الصفر', 'Design from nothing')),
          ])
            _Option(
              key: ValueKey('cert-new-start-${s.name}'),
              selected: start == s,
              onTap: () => onStart(s),
              label: title,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                tone == null ? const _MutedGlyph('blankpage') : AppIconBox(glyph: glyph, tone: tone),
                const SizedBox(height: AppSpace.sm),
                Text(title, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                const SizedBox(height: AppSpace.xxs),
                Text(body, style: AppType.meta(context)),
              ]),
            ),
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppFieldLabel(t('الاتجاه', 'Orientation')),
          _even([
            for (final o in const ['landscape', 'portrait'])
              _Option(
                key: ValueKey('cert-new-$o'),
                selected: orientation == o,
                onTap: () => onOrientation(o),
                label: o == 'landscape' ? 'cert_orientation_landscape'.tr : 'cert_orientation_portrait'.tr,
                child: Flex(
                  direction: box.maxWidth < _sideBySide ? Axis.vertical : Axis.horizontal,
                  crossAxisAlignment: box.maxWidth < _sideBySide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                  children: [
                    _Sheet(landscape: o == 'landscape', on: orientation == o),
                    const SizedBox(width: AppSpace.sm, height: AppSpace.xs),
                    Flexible(
                      flex: box.maxWidth < _sideBySide ? 0 : 1,
                      child: Padding(
                        // clear of the round mark in the corner
                        padding: EdgeInsetsDirectional.only(end: box.maxWidth < _sideBySide ? 0 : AppSpace.md),
                        child: Text(o == 'landscape' ? 'cert_orientation_landscape'.tr : 'cert_orientation_portrait'.tr,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                      ),
                    ),
                  ],
                ),
              ),
          ]),
          gap(),
          AppFieldLabel(t('الطابع', 'Look')),
          _even([
            for (final s in kCertNewStyles)
              _Option(
                key: ValueKey('cert-new-style-$s'),
                selected: style == s,
                onTap: () => onStyle(s),
                label: certStyleLabel(s),
                marked: false,
                padding: AppSpace.xs,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(borderRadius: AppRadius.chipAll, border: Border.all(color: c.kit.line)),
                    child: ClipRRect(borderRadius: AppRadius.chipAll, child: CertDraftSketch(style: s, small: true)),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(certStyleLabel(s),
                      textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                  const SizedBox(height: AppSpace.xxs),
                ]),
              ),
          ]),
          gap(),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: logo), const SizedBox(width: AppSpace.sm), Expanded(child: signature)])
          else ...[logo, gap(), signature],
          gap(),
          AppFieldLabel(t('من أين تبدأ؟', 'Where do you start?')),
          if (wide) _even(starts) else for (final (i, w) in starts.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.xs), w],
          const SizedBox(height: AppSpace.sm),
          ready,
          gap(),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            children: [
              AppButton.ghost(label: 'cancel'.tr, onPressed: busy ? null : onCancel),
              AppButton(
                key: const ValueKey('cert-new-go'),
                label: switch (start) {
                  CertNewStart.draft => t('جهّز المسودة', 'Make the draft'),
                  CertNewStart.template => t('ارفع قالبي', 'Upload my template'),
                  CertNewStart.blank => t('افتح الصفحة', 'Open the page'),
                },
                trailingIcon: Icons.arrow_forward_rounded,
                busy: busy,
                onPressed: onCreate,
              ),
            ],
          ),
        ]);
      }),
    );
  }

  /// Equal cards of one height on a row.
  Widget _even(List<Widget> cards) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in cards.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.xs), Expanded(child: w)],
        ]),
      );
}

/// `.k-opt`: a choice card; the chosen one is tinted, edged in the area's colour and lifted, with a round mark.
class _Option extends StatelessWidget {
  const _Option({super.key, required this.selected, required this.onTap, required this.label, required this.child, this.marked = true, this.padding = AppSpace.md});
  final bool selected, marked;
  final VoidCallback onTap;
  final String label;
  final double padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.of(context).fast,
        curve: AppMotion.curve,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: selected ? Color.alphaBlend(set.tint.withValues(alpha: .5), c.cardBg) : c.cardBg,
          border: Border.all(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
          boxShadow: selected ? AppElevation.of(context, 2) : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Stack(children: [
              Padding(padding: EdgeInsets.all(padding), child: child),
              if (marked)
                PositionedDirectional(
                  top: AppSpace.sm,
                  end: AppSpace.sm,
                  child: Container(
                    width: AppIconSize.lg,
                    height: AppIconSize.lg,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? set.a : null,
                      border: selected ? null : Border.all(color: c.kit.line, width: AppBorder.strong),
                    ),
                    child: selected ? KitLineIcon('tick', size: AppIconSize.xs, color: appInkOnFill(context, set.a), stroke: 2.6) : null,
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The page's outline on an orientation card.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.landscape, required this.on});
  final bool landscape, on;

  static const double _long = 56, _short = 40, _tall = 48, _narrow = 34;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: _tall,
        child: Center(
          widthFactor: 1,
          child: Container(
            width: landscape ? _long : _narrow,
            height: landscape ? _short : _tall,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpace.xxs),
              color: context.colors.cardBg,
              border: Border.all(color: on ? AppAreaScope.of(context).a : context.colors.textLight, width: AppBorder.focus),
            ),
          ),
        ),
      );
}

class _MutedGlyph extends StatelessWidget {
  const _MutedGlyph(this.glyph);
  final String glyph;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: AppDashSize.glyph,
      height: AppDashSize.glyph,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.kit.track, borderRadius: BorderRadius.circular(AppRadius.glyph)),
      child: KitLineIcon(glyph, size: AppIconSize.md, color: c.textMedium),
    );
  }
}

/// The logo's or the signature's row: its picture, what it is, "change".
class _AssetTile extends StatelessWidget {
  const _AssetTile({
    required this.id,
    required this.glyph,
    required this.url,
    required this.name,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
    this.note,
    this.done,
  });
  final String id, glyph, name;
  final String? url, note, done;
  final bool enabled;
  final VoidCallback onPick, onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.glyph);
    final has = (url ?? '').isNotEmpty;
    return Material(
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
      child: InkWell(
        key: ValueKey('cert-new-$id'),
        borderRadius: radius,
        onTap: enabled ? onPick : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.primary + AppSpace.xxs),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xs, AppSpace.xs),
            child: Row(children: [
              SizedBox(
                width: AppSpace.xl + AppSpace.xxs,
                height: AppSpace.xl + AppSpace.xxs,
                child: has
                    ? Image.network(url!, fit: BoxFit.contain, excludeFromSemantics: true, errorBuilder: (_, _, _) => KitLineIcon(glyph, size: AppIconSize.lg, color: c.textDark))
                    : Center(child: KitLineIcon(glyph, size: AppIconSize.lg, color: c.textMedium)),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                  if (note != null) Text(note!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  if (done != null)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      KitLineIcon('tick', size: AppIconSize.xs, color: c.kit.ok.ink),
                      const SizedBox(width: AppSpace.xxs),
                      Flexible(child: Text(done!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.kit.ok.ink, fontWeight: FontWeight.w700))),
                    ]),
                ]),
              ),
              if (has)
                IconButton(
                  key: ValueKey('cert-new-$id-remove'),
                  tooltip: 'remove'.tr,
                  onPressed: enabled ? onRemove : null,
                  icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.textMedium),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                child: Text(has ? t('تغيير', 'Change') : t('رفع', 'Upload'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: set.ink)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.orientation, required this.style, required this.logoUrl, required this.signatureUrl});
  final String orientation, style;
  final String? logoUrl, signatureUrl;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(t('معاينة', 'Preview'), style: AppType.section(context))),
            AppStatusBadge(label: t('مسودة', 'Draft'), tone: AppTone.brand),
          ]),
          const SizedBox(height: AppSpace.sm),
          DecoratedBox(
            decoration: BoxDecoration(borderRadius: AppRadius.chipAll, boxShadow: AppElevation.of(context, 2)),
            child: ClipRRect(
              borderRadius: AppRadius.chipAll,
              child: CertDraftSketch(style: style, landscape: orientation != 'portrait', logoUrl: logoUrl, signatureUrl: signatureUrl),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(t('نجهّز نسخة عربية وأخرى إنجليزية، ويمكنك أن تعكس إحداهما من الأخرى.', 'We make an Arabic and an English copy; you can mirror one from the other.'), style: AppType.meta(context)),
        ]),
      );
}

/// A sketch of the draft the server draws in [style], from the app's primary colour. Printed paper: it does not follow
/// the dark theme.
class CertDraftSketch extends StatelessWidget {
  const CertDraftSketch({super.key, required this.style, this.landscape = true, this.small = false, this.logoUrl, this.signatureUrl});
  final String style;
  final bool landscape, small;
  final String? logoUrl, signatureUrl;

  static const double _long = 340, _short = 240;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = landscape ? _long : _short, h = landscape ? _short : _long;
    final night = style == 'dark';
    final paper = switch (style) {
      'dark' => Color.lerp(Colors.black, c.kit.deep, .35)!,
      'modern' => Colors.white,
      _ => Color.lerp(Colors.white, c.primary, .05)!,
    };
    final accent = night ? ensureContrast(Color.lerp(c.primary, Colors.white, .15)!, [paper]) : ensureContrast(c.primary, [paper]);
    final ink = ensureContrast(Color.lerp(night ? Colors.white : Colors.black, c.primary, .12)!, [paper]);
    final soft = ink.withValues(alpha: .72);
    Text text(String s, double size, {Color? color, FontWeight? weight}) => Text(s,
        textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(fontSize: size, height: 1.4, color: color ?? soft, fontWeight: weight));
    Widget medal(double d) => Container(width: d, height: d, decoration: BoxDecoration(color: accent, shape: BoxShape.circle));
    Widget foot(String name, String role, {Widget? over}) => Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(height: AppIconSize.lg + AppSpace.hair, child: over == null ? null : Align(alignment: Alignment.bottomCenter, child: over)),
          Container(width: 64, height: 1, color: soft.withValues(alpha: .4)),
          const SizedBox(height: AppSpace.xxs - AppBorder.hairline),
          text(name, 8),
          text(role, 7),
        ]);
    final body = small
        ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            medal(26),
            const SizedBox(height: AppSpace.xs + AppSpace.hair),
            Text(t('شهادة', 'Certificate'), style: AppType.headline(context).copyWith(fontSize: 26, color: accent)),
            text(t('الاسم', 'The name'), 18, color: ink, weight: FontWeight.w700),
          ])
        : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if ((logoUrl ?? '').isNotEmpty)
              SizedBox(height: AppSpace.xl + AppSpace.hair, child: Image.network(logoUrl!, fit: BoxFit.contain, excludeFromSemantics: true, errorBuilder: (_, _, _) => medal(26)))
            else
              medal(26),
            const SizedBox(height: AppSpace.xs),
            Text(t('شهادة إتمام', 'Certificate of Completion'), maxLines: 1, style: AppType.headline(context).copyWith(fontSize: 20, color: accent)),
            text(t('نشهد بأن', 'This certifies that'), 8),
            const SizedBox(height: AppSpace.hair),
            text(t('سليم المنصوري', 'Salim Mansour'), 15, color: ink, weight: FontWeight.w700),
            const SizedBox(height: AppSpace.hair),
            text(t('أتمّ دورة «الرياضيات» بتقدير ممتاز', 'completed the course "Mathematics" with distinction'), 8),
            const SizedBox(height: AppSpace.xs),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Flexible(
                child: foot(t('توقيعك', 'Your signature'), t('المعلم', 'Teacher'),
                    over: (signatureUrl ?? '').isEmpty
                      ? KitLineIcon('signing', size: 18, color: ink)
                      : Image.network(signatureUrl!, height: 24, fit: BoxFit.contain, excludeFromSemantics: true, errorBuilder: (_, _, _) => KitLineIcon('signing', size: 18, color: ink))),
              ),
              Flexible(child: foot(AppTime.date(AppTime.now()), t('التاريخ', 'Date'))),
            ]),
          ]);
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: w / h,
        child: FittedBox(
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: w,
              height: h,
              child: CustomPaint(
                painter: _Frame(style: style, paper: paper, accent: accent, theme: c.primary, rtl: Directionality.of(context) == TextDirection.rtl, landscape: landscape, bold: small),
                child: Padding(padding: const EdgeInsets.all(AppSpace.lg), child: body),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The paper and its frame: a double rule (classic, night) or the band on the leading edge (modern).
class _Frame extends CustomPainter {
  const _Frame({required this.style, required this.paper, required this.accent, required this.theme, required this.rtl, required this.landscape, required this.bold});
  final String style;
  final Color paper, accent, theme;
  final bool rtl, landscape, bold;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = paper);
    if (style == 'modern') {
      final light = Paint()..color = Color.lerp(theme, paper, .55)!;
      if (landscape) {
        Rect at(double x, double w) => Rect.fromLTWH(rtl ? s.width - x - w : x, 0, w, s.height);
        canvas
          ..drawRect(at(0, s.width * .055), Paint()..color = theme)
          ..drawRect(at(s.width * .055 + 3, 3), light);
      } else {
        canvas
          ..drawRect(Rect.fromLTWH(0, 0, s.width, s.height * .045), Paint()..color = theme)
          ..drawRect(Rect.fromLTWH(0, s.height * .045 + 3, s.width, 3), light);
      }
      return;
    }
    Paint rule(double w) => Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    final outer = (Offset.zero & s).deflate(12);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(outer, const Radius.circular(AppSpace.xxs - AppBorder.hairline)), rule(bold ? 4 : 2))
      ..drawRRect(RRect.fromRectAndRadius(outer.deflate(bold ? 7 : 5), const Radius.circular(AppSpace.hair)), rule(bold ? 1.6 : .8));
  }

  @override
  bool shouldRepaint(_Frame o) => o.style != style || o.paper != paper || o.accent != accent || o.rtl != rtl || o.landscape != landscape || o.bold != bold;
}
