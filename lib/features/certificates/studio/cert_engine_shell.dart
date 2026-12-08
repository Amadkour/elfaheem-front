// features/certificates/studio/cert_engine_shell.dart
//
// The workspace of the certificate studio (D-387, drawn after Tea2Certs "designer"): plain values and slots in, no
// provider read and no document owned.
//
//   wide (>= 720 px)   the hero: back, name + save status, Arabic / English, preview, ONE primary action (Save while
//                      there is something to save, then Issue) · a card on it: the panel of five tabs (the selected
//                      element's properties under the open tool) · the canvas bar over the dotted canvas
//   phone (< 720)      the same three, stacked: the hero, then a card with the bar, the canvas, the tabs and the open
//                      tool as a non-modal sheet under them
//
// Nothing here redraws on a drag: the bar's zoom and undo follow the controller through small listeners.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_contrast.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/design/export_layout/layout_canvas.dart' show LayoutAddOption;
import 'package:flutter_education_app/design/export_layout/layout_model.dart';
import 'package:flutter_education_app/design/studio/studio.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/certificates/studio/cert_engine_api.dart' show CertServerTemplate;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;

/// What the save status says.
enum CertSaveState { saved, unsaved, saving, conflict }

/// The tools. The panel's five tabs are the designs, the page, the languages, the text (with the pictures and the ready
/// wordings as its own sub-tabs) and the variables; the layers open from the bar over the canvas. [inspector] is the
/// selected element's own panel on a phone.
enum CertTool { templates, page, languages, elements, images, wordings, fields, layers, inspector }

/// From [kCertWide] the panel is a little wider; under [kCertCompact] it is a phone.
const double kCertWide = 1400, kCertCompact = 720;
const double kCertPanelWidth = 280, kCertPanelWide = 320;

/// The backdrop behind the page: one step away from the app's background, so the paper is the brightest thing there.
Color certBackdrop(BuildContext context) {
  final c = context.colors;
  return Color.alphaBlend(c.textDark.withValues(alpha: c.isDark ? .05 : .045), c.background);
}

/// The canvas's dotted table (`.ce-canvas`): a dot every 18 px.
class _Dots extends CustomPainter {
  const _Dots(this.fill, this.dot);
  final Color fill, dot;

  static const double _step = 18;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = fill);
    final p = Paint()..color = dot;
    for (var y = _step / 2; y < size.height; y += _step) {
      for (var x = _step / 2; x < size.width; x += _step) {
        canvas.drawCircle(Offset(x, y), 1, p);
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.fill != fill || old.dot != dot;
}

/// The status line: a check when saved, a dot when not, red when it was saved elsewhere meanwhile. [savedAt]: this
/// session's last save, said before it.
class CertStatusPill extends StatelessWidget {
  const CertStatusPill({super.key, required this.state, this.onConflict, this.onHero = false, this.savedAt});
  final CertSaveState state;
  final VoidCallback? onConflict;
  final bool onHero;
  final DateTime? savedAt;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color tone, String label, IconData? icon) = switch (state) {
      CertSaveState.saved => (c.success, t('كل التعديلات محفوظة', 'All changes saved'), Icons.check_rounded),
      CertSaveState.unsaved => (c.warning, t('تعديلات غير محفوظة', 'Unsaved changes'), null),
      CertSaveState.saving => (c.primary, t('جارٍ الحفظ…', 'Saving…'), null),
      CertSaveState.conflict => (c.danger, t('حُفظ في مكان آخر: اضغط للحل', 'Saved elsewhere: tap to resolve'), Icons.error_outline_rounded),
    };
    final ink = onHero ? c.onHeroMuted : ensureContrast(tone, [c.cardBg]);
    final style = AppType.meta(context).copyWith(color: onHero ? ink : (state == CertSaveState.saved ? c.textMedium : ink));
    final body = Row(mainAxisSize: MainAxisSize.min, children: [
      if (state == CertSaveState.saving)
        SizedBox.square(dimension: AppSpace.sm, child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: ink))
      else if (icon != null)
        Icon(icon, size: AppIconSize.xs, color: ink)
      else
        Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: onHero ? c.kit.warmOnDark : ink, shape: BoxShape.circle)),
      const SizedBox(width: AppSpace.xxs),
      if (savedAt != null && state != CertSaveState.conflict)
        Flexible(
          child: Text('${t('آخر حفظ', 'Last saved')} ${AppTime.time(savedAt!)}${t('،', ',')} ', maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
        ),
      Flexible(child: Text(label, key: const ValueKey('cert-save-state'), maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
    ]);
    if (state != CertSaveState.conflict) return Semantics(liveRegion: true, child: body);
    return Semantics(
      button: true,
      liveRegion: true,
      child: InkWell(
        key: const ValueKey('cert-conflict-pill'),
        borderRadius: AppRadius.chipAll,
        onTap: onConflict,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
          decoration: BoxDecoration(color: onHero ? c.heroGlass : tone.withValues(alpha: .12), borderRadius: AppRadius.chipAll),
          child: body,
        ),
      ),
    );
  }
}

/// The one primary action: Save while there is something to save, then Issue.
class CertPrimaryAction extends StatelessWidget {
  const CertPrimaryAction({super.key, required this.state, required this.onSave, required this.onIssue});
  final CertSaveState state;
  final VoidCallback onSave;
  final VoidCallback? onIssue;

  @override
  Widget build(BuildContext context) {
    final saving = state == CertSaveState.saving;
    final needsSave = state == CertSaveState.unsaved || state == CertSaveState.conflict;
    if (!needsSave && !saving && onIssue != null) {
      return AppButton.hot(
        key: const ValueKey('cert-issue'),
        label: t('إصدار', 'Issue'),
        icon: Icons.workspace_premium_outlined,
        size: AppButtonSize.sm,
        onPressed: onIssue,
      );
    }
    return AppButton.hot(
      key: const ValueKey('cert-save'),
      label: needsSave || saving ? t('حفظ', 'Save') : t('محفوظ', 'Saved'),
      glyph: 'tick',
      size: AppButtonSize.sm,
      busy: saving,
      onPressed: needsSave ? onSave : null,
    );
  }
}

/// The Arabic / English switch on the hero: which design is on the canvas.
class CertLangSwitch extends StatelessWidget {
  const CertLangSwitch({super.key, required this.languages, required this.lang, required this.onLang});
  final List<String> languages;
  final String lang;
  final ValueChanged<String> onLang;

  static const double _min = 72;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final radius = BorderRadius.circular(AppRadius.pill);
    return Material(
      color: c.heroGlass,
      borderRadius: radius,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxs),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final l in languages)
            Semantics(
              button: true,
              selected: l == lang,
              child: InkWell(
                key: ValueKey('cert-tab-$l'),
                borderRadius: radius,
                onTap: () => onLang(l),
                child: AnimatedContainer(
                  duration: motion.fast,
                  curve: AppMotion.curve,
                  constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs, minWidth: _min),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                  decoration: BoxDecoration(color: l == lang ? c.cardBg : null, borderRadius: radius),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      l == 'ar' ? t('العربية', 'Arabic') : 'English',
                      style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: l == lang ? c.textDark : c.onHero),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A round 36 px tool of the canvas bar in a full-height target.
class _RoundTool extends StatelessWidget {
  const _RoundTool({super.key, required this.glyph, required this.label, required this.onPressed});
  final String glyph, label;
  final VoidCallback? onPressed;

  static const double side = 36;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: label,
        excludeSemantics: true,
        onTap: onPressed,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: side + AppSpace.xxs,
            height: AppTouch.min,
            child: Center(
              child: Opacity(
                opacity: onPressed == null ? .45 : 1,
                child: Container(
                  width: side,
                  height: side,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg, border: Border.all(color: c.kit.line, width: AppBorder.strong)),
                  child: KitLineIcon(glyph, size: AppIconSize.sm, color: c.textDark),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chip of the canvas bar: a line glyph and a label (`.k-chip`).
class _BarChip extends StatelessWidget {
  const _BarChip({super.key, required this.glyph, required this.label, this.onTap, this.selected = false});
  final String glyph, label;

  /// Null under a menu button, which takes the tap itself.
  final VoidCallback? onTap;
  final bool selected;

  static const double _height = 34;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.pill);
    final ink = selected ? set.ink : c.textDark;
    final face = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: _height),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
          decoration: BoxDecoration(
            color: selected ? set.tint : c.cardBg,
            borderRadius: radius,
            border: Border.all(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            KitLineIcon(glyph, size: AppIconSize.sm, color: ink),
            const SizedBox(width: AppSpace.xs),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
    if (onTap == null) return face;
    return Semantics(button: true, selected: selected, child: InkWell(borderRadius: radius, onTap: onTap, child: face));
  }
}

/// The zoom pill of the canvas bar: out, the percentage (a menu with Fit), in.
class CertZoomCluster extends StatelessWidget {
  const CertZoomCluster({super.key, required this.ctl});
  final StudioController<Object?> ctl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget step(String glyph, String label, VoidCallback? go) => Tooltip(
          message: label,
          child: Semantics(
            button: true,
            enabled: go != null,
            label: label,
            excludeSemantics: true,
            onTap: go,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: go,
              child: SizedBox(
                width: _RoundTool.side,
                height: AppTouch.min,
                child: Center(child: KitLineIcon(glyph, size: AppIconSize.sm, color: go == null ? c.textLight : c.textDark)),
              ),
            ),
          ),
        );
    return ListenableBuilder(
      listenable: ctl,
      builder: (context, _) => Stack(alignment: Alignment.center, children: [
        Positioned.fill(
          child: Center(
            child: Container(
              height: _RoundTool.side,
              decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.pill), border: Border.all(color: c.kit.line, width: AppBorder.strong)),
            ),
          ),
        ),
        Row(mainAxisSize: MainAxisSize.min, children: [
          step('zoomout', translate('studio_zoom_out'), ctl.zoom > StudioController.minZoom + 1e-3 ? ctl.zoomOut : null),
          PopupMenuButton<double>(
            key: const ValueKey('cert-zoom'),
            tooltip: translate('studio_zoom'),
            onSelected: (v) => v < 0 ? ctl.fitPage() : ctl.setZoom(v),
            itemBuilder: (_) => [
              PopupMenuItem<double>(value: -1, child: Text(translate('studio_fit'), style: AppType.row(context))),
              const PopupMenuDivider(),
              for (final z in StudioController.zoomSteps.reversed)
                PopupMenuItem<double>(value: z, child: Text(appPercent((z * 100).round()), style: AppType.row(context))),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: AppSpace.xl, minHeight: AppTouch.min),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  appPercent((ctl.zoom * 100).round()),
                  style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ),
          ),
          step('zoomin', translate('studio_zoom_in'), ctl.zoom < StudioController.maxZoom - 1e-3 ? ctl.zoomIn : null),
        ]),
      ]),
    );
  }
}

/// Undo and redo, following the controller's history.
class CertUndoRedo extends StatelessWidget {
  const CertUndoRedo({super.key, required this.ctl});
  final StudioController<Object?> ctl;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ctl,
        builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          _RoundTool(key: const ValueKey('cert-undo'), glyph: 'studioundo', label: translate('studio_undo'), onPressed: ctl.canUndo ? ctl.undo : null),
          const SizedBox(width: AppSpace.xxs),
          _RoundTool(key: const ValueKey('cert-redo'), glyph: 'studioredo', label: translate('studio_redo'), onPressed: ctl.canRedo ? ctl.redo : null),
        ]),
      );
}

/// "Alignment": snap, grid and rulers, off the canvas unless they help.
class CertViewMenu extends StatelessWidget {
  const CertViewMenu({super.key, required this.ctl});
  final StudioController<Object?> ctl;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        key: const ValueKey('cert-view'),
        tooltip: t('العرض', 'View'),
        onSelected: (v) {
          switch (v) {
            case 'snap':
              ctl.toggleSnap();
            case 'grid':
              ctl.showGrid = !ctl.showGrid;
            case 'rulers':
              ctl.showRulers = !ctl.showRulers;
          }
        },
        itemBuilder: (_) => [
          CheckedPopupMenuItem(value: 'snap', checked: ctl.snapEnabled, child: Text(t('المحاذاة التلقائية', 'Smart alignment'))),
          CheckedPopupMenuItem(value: 'grid', checked: ctl.showGrid, child: Text(t('الشبكة', 'Grid'))),
          CheckedPopupMenuItem(value: 'rulers', checked: ctl.showRulers, child: Text(t('المساطر', 'Rulers'))),
        ],
        child: _BarChip(glyph: 'studiomove', label: t('محاذاة', 'Align')),
      );
}

/// "Copy from the other language": the words of the chip and of the Languages tab.
String certMirrorLabel(String lang) => lang == 'ar' ? t('انسخ من الإنجليزية', 'Copy from English') : t('انسخ من العربية', 'Copy from Arabic');

/// The bar over the canvas (`.ce-bar`): undo, redo, alignment, copy from the other language, the layers, the zoom.
class CertCanvasBar extends StatelessWidget {
  const CertCanvasBar({
    super.key,
    required this.ctl,
    required this.lang,
    required this.languages,
    required this.onMirror,
    required this.onManageLanguages,
    required this.layersOpen,
    required this.onLayers,
    required this.oneRow,
    this.keyboardAction,
  });

  final StudioController<LayoutElement>? ctl;
  final String lang;
  final List<String> languages;
  final VoidCallback onMirror, onManageLanguages, onLayers;
  final bool layersOpen;

  /// A short phone: the tools keep one row that scrolls sideways.
  final bool oneRow;

  /// The keyboard shortcuts button (web and desktop).
  final Widget? keyboardAction;

  /// From here the zoom hugs the end of one row.
  static const double _rowMin = 560;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ctl = this.ctl;
    final frame = BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.kit.line)));
    if (ctl == null) return Container(height: AppTouch.min + AppSpace.xs, decoration: frame);
    final tools = <Widget>[
      CertUndoRedo(ctl: ctl),
      Container(width: AppBorder.hairline, height: AppSpace.lg, color: c.kit.line),
      CertViewMenu(ctl: ctl),
      if (languages.length > 1)
        _BarChip(key: const ValueKey('cert-mirror'), glyph: 'studioswap', label: certMirrorLabel(lang), onTap: onMirror)
      else
        _BarChip(
          key: const ValueKey('cert-add-language'),
          glyph: 'addline',
          label: languages.first == 'ar' ? t('أضف نسخة إنجليزية', 'Add an English copy') : t('أضف نسخة عربية', 'Add an Arabic copy'),
          onTap: onManageLanguages,
        ),
      _BarChip(key: const ValueKey('cert-rail-layers'), glyph: 'layers', label: t('الطبقات', 'Layers'), selected: layersOpen, onTap: onLayers),
      ?keyboardAction,
    ];
    final zoom = CertZoomCluster(ctl: ctl);
    Widget row(List<Widget> w) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < w.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.xs), w[i]],
        ]);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: frame,
      child: Material(
        type: MaterialType.transparency,
        child: oneRow
            ? AppHScroll(thumbVisibility: false, child: row([...tools, zoom]))
            : LayoutBuilder(builder: (context, box) {
                if (box.maxWidth >= _rowMin) {
                  return Row(children: [
                    Expanded(child: AppHScroll(thumbVisibility: false, child: row(tools))),
                    const SizedBox(width: AppSpace.xs),
                    zoom,
                  ]);
                }
                return Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [...tools, zoom]);
              }),
      ),
    );
  }
}

/// The head of the studio on the teacher's hero: back, the design's name with the save status, the language switch,
/// preview and the primary action. A phone puts the second half on a row of its own; [tight] (the keyboard is up)
/// leaves it out.
class CertStudioHead extends StatelessWidget {
  const CertStudioHead({
    super.key,
    required this.title,
    required this.onRename,
    required this.saveState,
    required this.savedAt,
    required this.onBack,
    required this.onConflict,
    required this.languages,
    required this.lang,
    required this.onLang,
    required this.onPreview,
    required this.onSave,
    required this.onIssue,
    required this.more,
    required this.phone,
    this.tight = false,
  });

  final String title;
  final VoidCallback onRename, onBack, onConflict, onPreview, onSave;
  final VoidCallback? onIssue;
  final ValueListenable<CertSaveState> saveState;
  final DateTime? savedAt;
  final List<String> languages;
  final String lang;
  final ValueChanged<String> onLang;
  final Widget more;
  final bool phone, tight;

  /// Kicker, name and status: three lines; a phone has no kicker.
  static const double _wideText = 88, _phoneText = 60;

  /// The head's own height; the hero behind it reaches [overlapOf] further, under the card.
  static double heightOf(BuildContext context, {required bool phone, bool tight = false}) {
    final text = MediaQuery.textScalerOf(context);
    if (!phone) return AppSpace.ml + text.scale(_wideText) + AppSpace.ml;
    final row = math.max(AppTouch.min, text.scale(_phoneText));
    return AppSpace.xs + row + (tight ? 0 : AppTouch.min + AppSpace.xs) + AppSpace.sm;
  }

  static double overlapOf(bool phone) => phone ? AppHeroMetrics.overlapPhone : AppHeroMetrics.overlapWide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = ValueListenableBuilder<CertSaveState>(
      valueListenable: saveState,
      builder: (context, s, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
        if (!phone)
          Text(t('استوديو الشهادة', 'Certificate studio'),
              maxLines: 1, style: AppType.kicker(context).copyWith(color: AppHero.kickerInk(context, AppAreaScope.of(context)))),
        Flexible(
          child: Semantics(
            button: true,
            label: t('إعادة تسمية التصميم', 'Rename the design'),
            child: InkWell(
              key: const ValueKey('cert-title'),
              borderRadius: AppRadius.chipAll,
              onTap: onRename,
              child: Text(title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: (phone ? AppType.pageTitle(context) : AppType.headline(context)).copyWith(color: c.onHero)),
            ),
          ),
        ),
        Flexible(child: CertStatusPill(state: s, onConflict: onConflict, onHero: true, savedAt: savedAt)),
      ]),
    );
    final primary = ValueListenableBuilder<CertSaveState>(
      valueListenable: saveState,
      builder: (context, s, _) => CertPrimaryAction(state: s, onSave: onSave, onIssue: onIssue),
    );
    final preview = AppButton.onHero(key: const ValueKey('cert-preview'), label: t('معاينة', 'Preview'), glyph: 'eye', size: AppButtonSize.sm, onPressed: onPreview);
    final back = AppBackButton(onPressed: onBack, onHero: true);
    final menu = DecoratedBox(
      decoration: BoxDecoration(color: c.heroGlass, shape: BoxShape.circle, border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline)),
      child: SizedBox.square(dimension: AppTouch.min - AppSpace.xxs, child: Center(child: IconTheme.merge(data: IconThemeData(color: c.onHero), child: more))),
    );
    final switcher = languages.length > 1 ? CertLangSwitch(languages: languages, lang: lang, onLang: onLang) : null;
    if (phone) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.sm),
        child: Column(children: [
          Expanded(
            child: Row(children: [
              back,
              const SizedBox(width: AppSpace.sm),
              Expanded(child: name),
              const SizedBox(width: AppSpace.xs),
              if (tight) primary else preview,
            ]),
          ),
          if (!tight) ...[
            const SizedBox(height: AppSpace.xs),
            SizedBox(
              height: AppTouch.min,
              child: Row(children: [
                primary,
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: switcher == null ? null : FittedBox(fit: BoxFit.scaleDown, child: switcher),
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                menu,
              ]),
            ),
          ],
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.ml),
      child: Row(children: [
        back,
        const SizedBox(width: AppSpace.sm),
        Expanded(child: name),
        const SizedBox(width: AppSpace.sm),
        menu,
        if (switcher != null) ...[const SizedBox(width: AppSpace.sm), switcher],
        const SizedBox(width: AppSpace.sm),
        preview,
        const SizedBox(width: AppSpace.sm),
        primary,
      ]),
    );
  }
}

/// The panel's tabs, in the design's order.
List<({CertTool tool, String glyph, String label})> _panelTabs() => [
      (tool: CertTool.templates, glyph: 'layers', label: t('تصاميم', 'Designs')),
      (tool: CertTool.page, glyph: 'picture', label: t('الصفحة', 'Page')),
      (tool: CertTool.languages, glyph: 'globe', label: t('اللغات', 'Languages')),
      (tool: CertTool.elements, glyph: 'texttool', label: t('النص', 'Text')),
      (tool: CertTool.fields, glyph: 'sliders', label: t('متغيرات', 'Variables')),
    ];

/// The sub-tabs of Text.
const _elementTools = [CertTool.elements, CertTool.images, CertTool.wordings];

String certToolTitle(CertTool tool) => switch (tool) {
      CertTool.templates => t('التصاميم الجاهزة', 'Ready designs'),
      CertTool.page => t('الصفحة', 'Page'),
      CertTool.languages => t('لغات الشهادة', "The certificate's languages"),
      CertTool.wordings => t('صيغ جاهزة', 'Ready wordings'),
      CertTool.elements => t('العناصر', 'Elements'),
      CertTool.fields => t('المتغيرات', 'Variables'),
      CertTool.images => t('الصور', 'Images'),
      CertTool.layers => t('الطبقات', 'Layers'),
      CertTool.inspector => t('الخصائص', 'Properties'),
    };

/// `.ce-ptabs`: five equal tabs, a glyph over its word, the chosen one tinted with a line under it.
class CertPanelTabs extends StatelessWidget {
  const CertPanelTabs({super.key, required this.tool, required this.onTool});
  final CertTool? tool;
  final ValueChanged<CertTool> onTool;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final at = _elementTools.contains(tool) ? CertTool.elements : tool;
    return Material(
      color: c.cardBg,
      shape: Border(bottom: BorderSide(color: c.kit.line)),
      child: Row(children: [
        for (final x in _panelTabs())
          Expanded(
            child: Semantics(
              button: true,
              selected: x.tool == at,
              label: x.label,
              excludeSemantics: true,
              child: InkWell(
                key: ValueKey('cert-rail-${x.tool.name}'),
                onTap: () => onTool(x.tool),
                child: AnimatedContainer(
                  duration: AppMotion.of(context).fast,
                  curve: AppMotion.curve,
                  constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.sm),
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.xs, horizontal: AppSpace.hair),
                  decoration: BoxDecoration(
                    color: set.tint.withValues(alpha: x.tool == at ? .5 : 0),
                    border: Border(bottom: BorderSide(color: set.a.withValues(alpha: x.tool == at ? 1 : 0), width: AppBorder.focus)),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                    KitLineIcon(x.glyph, size: AppIconSize.sm + AppSpace.hair, color: x.tool == at ? set.ink : c.textMedium),
                    const SizedBox(height: AppSpace.xxs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(x.label,
                          maxLines: 1, style: AppType.overline(context).copyWith(letterSpacing: 0, fontWeight: FontWeight.w700, color: x.tool == at ? set.ink : c.textMedium)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A tool under the tabs: its title (the layers and a phone's tools close from it), the Text tab's sub-tabs, the tool.
class CertToolPanel extends StatelessWidget {
  const CertToolPanel({super.key, required this.tool, required this.child, required this.onTool, this.onClose});
  final CertTool tool;
  final Widget child;
  final ValueChanged<CertTool> onTool;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final elements = _elementTools.contains(tool);
    // the inspector and the page carry their own headings
    final titled = !elements && tool != CertTool.inspector && tool != CertTool.page;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (elements || titled)
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(AppSpace.md, elements ? AppSpace.xs : (onClose == null ? AppSpace.md : AppSpace.xxs), onClose == null ? AppSpace.md : AppSpace.xxs, AppSpace.xxs),
          child: Row(children: [
            Expanded(
              child: elements
                  ? AppTabs(
                      expand: true,
                      items: [AppTabItem(t('عناصر', 'Elements')), AppTabItem(t('صور', 'Images')), AppTabItem(t('صيغ', 'Wordings'))],
                      index: _elementTools.indexOf(tool),
                      onChanged: (i) => onTool(_elementTools[i]),
                    )
                  : Text(certToolTitle(tool), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ),
            if (onClose != null)
              IconButton(
                key: const ValueKey('cert-panel-close'),
                tooltip: t('إغلاق', 'Close'),
                onPressed: onClose,
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: c.textMedium),
              ),
          ]),
        ),
      Expanded(child: child),
    ]);
  }
}

/// The selected element's quick bar over the canvas (`.ce-tip`): its properties, bold, centre on the page, delete.
class CertSelectionBar extends StatelessWidget {
  const CertSelectionBar({super.key, required this.ctl, required this.onProperties});
  final StudioController<LayoutElement> ctl;
  final VoidCallback onProperties;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = ctl.single?.payload;
    final editable = ctl.hasEditableSelection;
    final text = e != null && (e.kind == 'text' || e.kind == 'field');
    final bold = text && e.style.weight >= 700;
    Widget act(String id, String label, VoidCallback onTap, {String? face, bool on = false}) => Semantics(
          button: true,
          selected: on,
          label: label,
          excludeSemantics: true,
          child: InkWell(
            key: ValueKey('cert-tip-$id'),
            borderRadius: AppRadius.chipAll,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minWidth: AppSpace.xl, minHeight: AppSpace.xl),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
              decoration: BoxDecoration(color: on ? c.heroGlass : null, borderRadius: AppRadius.chipAll),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(face ?? label, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        );
    return Material(
      color: c.kit.deep,
      borderRadius: AppRadius.controlAll,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxs),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          act('edit', t('خصائص العنصر', 'Its properties'), onProperties, face: t('ع', 'Aa'), on: true),
          if (text && editable) act('bold', t('عريض', 'Bold'), () => ctl.record('weight', () => e.style.weight = bold ? 400 : 700), face: 'B', on: bold),
          if (editable) ...[
            act('centre', t('توسيط', 'Centre'), () => ctl.align(StudioAlign.centerH, toPage: true)),
            act('delete', t('حذف', 'Delete'), ctl.deleteSelection),
          ],
        ]),
      ),
    );
  }
}

/// The Languages tab: the certificate's languages, which one is on the canvas, and how to add or copy one.
class CertLanguagesPanel extends StatelessWidget {
  const CertLanguagesPanel({super.key, required this.languages, required this.lang, required this.onLang, required this.onManage, required this.onMirror});
  final List<String> languages;
  final String lang;
  final ValueChanged<String> onLang;
  final VoidCallback onManage, onMirror;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.lg),
        children: [
          Text(t('لكل لغة صفحة خاصة بها، وتصدر الشهادة باللغات المختارة.', 'Each language has a page of its own; the certificate comes out in the chosen ones.'),
              style: AppType.meta(context)),
          const SizedBox(height: AppSpace.sm),
          for (final l in const ['ar', 'en']) ...[
            AppTile(
              key: ValueKey('cert-language-$l'),
              glyph: 'globe',
              dense: true,
              title: l == 'ar' ? t('العربية', 'Arabic') : 'English',
              subtitle: !languages.contains(l) ? t('غير مضافة', 'Not added') : (l == lang ? t('على اللوحة الآن', 'On the canvas now') : t('اضغط لفتح صفحتها', 'Tap to open its page')),
              selected: l == lang,
              onTap: languages.contains(l) ? () => onLang(l) : onManage,
            ),
            const SizedBox(height: AppSpace.xs),
          ],
          AppButton.ghost(key: const ValueKey('cert-choose-languages'), label: t('اختيار اللغات', 'Choose the languages'), glyph: 'globe', size: AppButtonSize.sm, expand: true, onPressed: onManage),
          if (languages.length > 1) ...[
            const SizedBox(height: AppSpace.xs),
            AppButton.ghost(label: certMirrorLabel(lang), glyph: 'studioswap', size: AppButtonSize.sm, expand: true, onPressed: onMirror),
          ],
        ],
      );
}

/// A variable row (`.ce-var`): the grip, the name and its short code. A tap adds it to the page, a drag drops it where
/// it should stand.
class _VarRow extends StatelessWidget {
  const _VarRow({required this.option, required this.code, required this.onAdd});
  final LayoutAddOption option;
  final String code;
  final ValueChanged<LayoutAddOption> onAdd;

  static const double _chipMax = 120;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.glyph);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
      decoration: BoxDecoration(color: set.tint, borderRadius: AppRadius.chipAll),
      child: Text('{$code}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
    );
    final row = Material(
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
      child: InkWell(
        key: ValueKey('cert-add-${option.label}'),
        borderRadius: radius,
        onTap: () => onAdd(option),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            child: Row(children: [
              KitLineIcon('grip', size: AppIconSize.sm, color: c.textMedium),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(option.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpace.xs),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: _chipMax), child: chip),
            ]),
          ),
        ),
      ),
    );
    final ghost = Material(type: MaterialType.transparency, child: AppAreaScope.keeper(context)(chip));
    final phone = MediaQuery.sizeOf(context).width < kCertCompact;
    if (phone) return LongPressDraggable<LayoutAddOption>(data: option, dragAnchorStrategy: pointerDragAnchorStrategy, feedback: ghost, child: row);
    return Draggable<LayoutAddOption>(data: option, affinity: Axis.horizontal, dragAnchorStrategy: pointerDragAnchorStrategy, feedback: ghost, child: row);
  }
}

/// Ready elements as a grid of tiles: icon over label, one tap adds it to the page.
class CertAddGrid extends StatelessWidget {
  const CertAddGrid({super.key, required this.options, required this.onAdd, this.hint, this.footer});
  final List<LayoutAddOption> options;
  final ValueChanged<LayoutAddOption> onAdd;
  final String? hint;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
      children: [
        if (hint != null) ...[
          Text(hint!, style: appText(12.5, c: c.textMedium, h: 1.45)),
          const SizedBox(height: AppSpace.sm),
        ],
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: AppSpace.xs,
          mainAxisSpacing: AppSpace.xs,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.25,
          children: [for (final o in options) _AddTile(option: o, onTap: () => onAdd(o))],
        ),
        if (footer != null) ...[const SizedBox(height: AppSpace.sm), footer!],
      ],
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.option, required this.onTap});
  final LayoutAddOption option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.inputBg,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.chipAll, side: BorderSide(color: c.divider)),
      child: InkWell(
        key: ValueKey('cert-add-${option.label}'),
        borderRadius: AppRadius.chipAll,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xs),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(option.icon, size: AppIconSize.lg, color: c.textMedium),
            const SizedBox(height: AppSpace.xxs + 2),
            Text(option.label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(12, w: FontWeight.w500, c: c.textDark, h: 1.2)),
          ]),
        ),
      ),
    );
  }
}

/// The Variables tab: the values that change per recipient, then the certificate's own variables.
class CertFieldsPanel extends StatelessWidget {
  const CertFieldsPanel({super.key, required this.options, required this.custom, required this.codeOf, required this.onAdd, required this.onNewVariable});
  final List<LayoutAddOption> options;
  final List<LayoutAddOption> custom;

  /// The short code a variable shows in its chip.
  final String Function(LayoutAddOption option) codeOf;
  final ValueChanged<LayoutAddOption> onAdd;
  final VoidCallback onNewVariable;

  @override
  Widget build(BuildContext context) {
    Widget row(LayoutAddOption o) => Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: _VarRow(option: o, code: codeOf(o), onAdd: onAdd));
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
      children: [
        Text(t('اسحبها إلى الشهادة أو اضغطها، وتُملأ تلقائيًا لكل طالب.', 'Drag one onto the certificate, or tap it: it is filled in for each student.'), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.sm),
        for (final o in options) row(o),
        if (custom.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(t('متغيراتك', 'Your variables'), style: AppType.label(context)),
          const SizedBox(height: AppSpace.xs),
          for (final o in custom) row(o),
        ],
        AppButton.ghost(
          key: const ValueKey('cert-new-variable'),
          label: t('متغيّر جديد', 'New variable'),
          glyph: 'addline',
          size: AppButtonSize.sm,
          expand: true,
          onPressed: onNewVariable,
        ),
      ],
    );
  }
}

/// The Templates tab. ONE slot: the studio's ready-made designs as thumbnails, a tap replaces this language's design;
/// the full gallery (colours, starters) opens from the button.
class CertTemplatesSlot extends StatefulWidget {
  const CertTemplatesSlot({super.key, required this.lang, required this.load, required this.onPick, required this.onBrowse, this.previewOf});
  final String lang;
  final Future<List<CertServerTemplate>> Function() load;

  /// The real render of a template (the list carries names only); null while there is none to show.
  final Future<Uint8List?> Function(String key, String lang)? previewOf;
  final ValueChanged<CertServerTemplate> onPick;
  final VoidCallback onBrowse;

  @override
  State<CertTemplatesSlot> createState() => _CertTemplatesSlotState();
}

class _CertTemplatesSlotState extends State<CertTemplatesSlot> {
  late final Future<List<CertServerTemplate>> _items = widget.load();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
      children: [
        AppButton.ghost(
          key: const ValueKey('cert-browse-templates'),
          label: t('كل التصاميم والألوان', 'All designs and colours'),
          glyph: 'layers',
          size: AppButtonSize.sm,
          expand: true,
          onPressed: widget.onBrowse,
        ),
        const SizedBox(height: AppSpace.sm),
        FutureBuilder<List<CertServerTemplate>>(
          future: _items,
          builder: (context, snap) {
            if (!snap.hasData) {
              return AppShimmer(
                child: Column(children: [for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: AppSpace.xs), child: AppSkeletonBox(height: 120, radius: AppRadius.chip))]),
              );
            }
            final items = snap.data!;
            if (items.isEmpty) {
              return Text(t('افتح المعرض لاختيار تصميم جاهز.', 'Open the gallery to pick a ready design.'), style: appText(12.5, c: c.textMedium));
            }
            return Column(children: [
              for (final tp in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.sm),
                  child: _TemplateTile(template: tp, lang: widget.lang, previewOf: widget.previewOf, onTap: () => widget.onPick(tp)),
                ),
            ]);
          },
        ),
      ],
    );
  }
}

class _TemplateTile extends StatefulWidget {
  const _TemplateTile({required this.template, required this.lang, required this.onTap, this.previewOf});
  final CertServerTemplate template;
  final String lang;
  final VoidCallback onTap;
  final Future<Uint8List?> Function(String key, String lang)? previewOf;

  @override
  State<_TemplateTile> createState() => _TemplateTileState();
}

class _TemplateTileState extends State<_TemplateTile> {
  late Future<Uint8List?> _loaded = _load();

  Future<Uint8List?> _load() async {
    final own = widget.template.preview(widget.lang);
    if (own != null) return own;
    final of = widget.previewOf;
    return of == null ? null : of(widget.template.key, widget.lang);
  }

  @override
  void didUpdateWidget(_TemplateTile old) {
    super.didUpdateWidget(old);
    if (old.template.key != widget.template.key || old.lang != widget.lang) _loaded = _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final template = widget.template, lang = widget.lang, onTap = widget.onTap;
    final blank = Icon(template.orientation == 'portrait' ? Icons.crop_portrait_rounded : Icons.crop_landscape_rounded, color: c.textLight);
    return Semantics(
      button: true,
      label: template.name(lang),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('cert-slot-template-${template.key}'),
        borderRadius: AppRadius.chipAll,
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            height: 128,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: c.inputBg, borderRadius: AppRadius.chipAll, border: Border.all(color: c.divider)),
            child: FutureBuilder<Uint8List?>(
              future: _loaded,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const AppShimmer(child: AppSkeletonBox(height: 128, radius: AppRadius.chip));
                final preview = snap.data;
                if (preview == null) return blank;
                return Image.memory(preview, fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true, errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: c.textLight));
              },
            ),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(template.name(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(12.5, w: FontWeight.w500, c: c.textDark)),
        ]),
      ),
    );
  }
}

/// What an empty page says: a ready design, or the first element.
class CertEmptyPage extends StatelessWidget {
  const CertEmptyPage({super.key, required this.onTemplates, required this.onAddText});
  final VoidCallback onTemplates, onAddText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(color: c.cardBg, borderRadius: AppRadius.cardAll, border: Border.all(color: c.divider), boxShadow: AppElevation.of(context, 2)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.workspace_premium_outlined, size: AppIconSize.hero, color: ensureContrast(c.primary, [c.cardBg])),
          const SizedBox(height: AppSpace.sm),
          Text(t('شهادتك تبدأ من هنا', 'Your certificate starts here'), textAlign: TextAlign.center, style: AppType.section(context)),
          const SizedBox(height: AppSpace.xxs),
          Text(t('ابدأ بقالب جاهز أو أضف أول عنصر إلى الصفحة.', 'Start from a ready design, or add the first element to the page.'), textAlign: TextAlign.center, style: AppType.body(context)),
          const SizedBox(height: AppSpace.md),
          AppButton(
            key: const ValueKey('cert-empty-templates'),
            label: t('تصفّح التصاميم الجاهزة', 'Browse the ready designs'),
            glyph: 'layers',
            expand: true,
            onPressed: onTemplates,
          ),
          const SizedBox(height: AppSpace.xs),
          AppButton.ghost(key: const ValueKey('cert-empty-text'), label: t('أضف عنوانًا', 'Add a title'), glyph: 'texttool', expand: true, onPressed: onAddText),
        ]),
      ),
    );
  }
}

/// Loading: the shape of the workspace, not a spinner.
class CertStudioSkeleton extends StatelessWidget {
  const CertStudioSkeleton({super.key});

  static const double _paperMax = 720, _tabs = 60;

  @override
  Widget build(BuildContext context) => T2Scope(
        child: LayoutBuilder(builder: (context, box) {
          final c = context.colors;
          final phone = box.maxWidth < kCertCompact;
          final paper = AspectRatio(
            aspectRatio: 1.414,
            child: Container(
              decoration: BoxDecoration(color: c.cardBg, boxShadow: AppElevation.of(context, 2)),
              padding: const EdgeInsets.all(AppSpace.md),
              child: const AppShimmer(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    AppSkeletonBox(width: 220, height: 20),
                    SizedBox(height: AppSpace.md),
                    AppSkeletonBox(width: 140, height: 12),
                    SizedBox(height: AppSpace.lg),
                    AppSkeletonBox(width: 260, height: 26),
                    SizedBox(height: AppSpace.md),
                    AppSkeletonBox(width: 300, height: 12),
                  ]),
                ),
              ),
            ),
          );
          final bar = Container(height: AppTouch.min + AppSpace.xs, decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.kit.line))));
          final canvas = Expanded(
            child: CustomPaint(
              painter: _dots(context),
              child: Center(
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: _paperMax), child: Padding(padding: const EdgeInsets.all(AppSpace.lg), child: paper)),
              ),
            ),
          );
          return _StudioFrame(
            phone: phone,
            tight: box.maxHeight < _StudioFrame.tightUnder,
            head: const SizedBox.shrink(),
            child: phone
                ? Column(children: [bar, canvas, Container(height: _tabs, color: c.cardBg)])
                : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(
                      width: kCertPanelWidth,
                      color: c.cardBg,
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        child: AppShimmer(
                          child: Column(children: [
                            for (var i = 0; i < 6; i++) const Padding(padding: EdgeInsets.only(bottom: AppSpace.sm), child: AppSkeletonBox(height: AppTouch.min, radius: AppRadius.glyph)),
                          ]),
                        ),
                      ),
                    ),
                    Expanded(child: Column(children: [bar, canvas])),
                  ]),
          );
        }),
      );
}

CustomPainter _dots(BuildContext context) => _Dots(certBackdrop(context), context.colors.textDark.withValues(alpha: .12));

/// The hero band with the head on it and the workspace card riding over its foot.
class _StudioFrame extends StatelessWidget {
  const _StudioFrame({required this.phone, required this.tight, required this.head, required this.child});
  final bool phone, tight;
  final Widget head, child;

  /// Under this height (a phone on its side, the keyboard up) the head keeps one row.
  static const double tightUnder = 560;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final head = CertStudioHead.heightOf(context, phone: phone, tight: tight);
    final side = phone ? AppSpace.sm : AppSpace.lg;
    final radius = BorderRadius.vertical(top: const Radius.circular(AppRadius.cardWide), bottom: phone ? Radius.zero : const Radius.circular(AppRadius.cardWide));
    return ColoredBox(
      color: c.background,
      child: Stack(children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + head + CertStudioHead.overlapOf(phone),
          child: const AppHeroSurface(child: SizedBox.expand()),
        ),
        Positioned.fill(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: top),
            SizedBox(height: head, child: Material(type: MaterialType.transparency, child: this.head)),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 0, side, phone ? 0 : AppSpace.ml),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: c.cardBg, borderRadius: radius, boxShadow: AppElevation.of(context, 2)),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: Material(color: c.cardBg, child: SafeArea(top: false, left: false, right: false, child: child)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// The whole workspace. The canvas and the bodies come from the studio; this widget owns only which tool is open.
class CertStudioShell extends StatefulWidget {
  const CertStudioShell({
    super.key,
    required this.ctl,
    required this.title,
    required this.onRename,
    required this.saveState,
    required this.onSave,
    required this.onIssue,
    required this.onConflict,
    required this.onPreview,
    required this.onBack,
    required this.languages,
    required this.lang,
    required this.onLang,
    required this.onManageLanguages,
    required this.onMirror,
    required this.more,
    required this.canvas,
    required this.inspector,
    required this.toolBody,
    required this.emptyPage,
    required this.pageCaption,
    required this.onPageTap,
    this.savedAt,
    this.banner,
    this.keyboardAction,
  });

  /// Null until the first frame of the canvas (the controller lives inside it).
  final StudioController<LayoutElement>? ctl;
  final String title, pageCaption;
  final VoidCallback onRename, onSave, onConflict, onPreview, onBack, onManageLanguages, onMirror, onPageTap;
  final VoidCallback? onIssue;
  final ValueListenable<CertSaveState> saveState;

  /// This session's last save (UTC); null before the first one.
  final DateTime? savedAt;
  final List<String> languages;
  final String lang;
  final ValueChanged<String> onLang;
  final Widget more, canvas, inspector;
  final Widget Function(BuildContext context, CertTool tool) toolBody;
  final Widget Function(BuildContext context) emptyPage;
  final Widget? banner;

  /// The slot for the keyboard-shortcuts button of the canvas bar.
  final Widget? keyboardAction;

  @override
  State<CertStudioShell> createState() => CertStudioShellState();
}

class CertStudioShellState extends State<CertStudioShell> {
  CertTool? _tool;
  bool _toolDefaulted = false, _compact = false;

  /// What was open before the selection (a phone), the page or the layers took the panel.
  CertTool? _before;

  /// A short window holds the tool or the inspector, not both: the last one asked for.
  bool _toolFirst = false;
  String _lastSelected = '';
  StudioController<LayoutElement>? _listening;

  /// A phone this tall opens on the variables, as the design draws it; a shorter one keeps the canvas whole.
  static const double _tallPhone = 780;

  /// The panel shows the tool and the selected element's properties together from this height.
  static const double _splitMin = 420;

  @override
  void initState() {
    super.initState();
    _watch(widget.ctl);
  }

  @override
  void didUpdateWidget(covariant CertStudioShell old) {
    super.didUpdateWidget(old);
    if (old.ctl != widget.ctl) _watch(widget.ctl);
  }

  @override
  void dispose() {
    _listening?.removeListener(_onCtl);
    super.dispose();
  }

  String _selectionOf(StudioController<LayoutElement>? ctl) => ctl == null ? '' : ctl.selection.join(' ');

  void _watch(StudioController<LayoutElement>? ctl) {
    _listening?.removeListener(_onCtl);
    _listening = ctl?..addListener(_onCtl);
    _lastSelected = _selectionOf(ctl);
  }

  void _onCtl() {
    final now = _selectionOf(_listening);
    if (now == _lastSelected) return;
    final had = _lastSelected.isNotEmpty;
    _lastSelected = now;
    setState(() {
      _toolFirst = false;
      if (_compact) {
        if (now.isNotEmpty && _tool != CertTool.inspector && _tool != CertTool.layers) {
          if (_tool != CertTool.page) _before = _tool;
          _tool = CertTool.inspector;
        } else if (now.isEmpty && had && _tool == CertTool.inspector) {
          _tool = _before;
        }
      } else if (now.isNotEmpty && _tool == CertTool.page) {
        _tool = _before ?? CertTool.fields;
      }
    });
    final id = _listening?.single?.id;
    if (_compact && id != null && _tool == CertTool.inspector) _revealAfterMotion(id);
  }

  /// The sheet slides up: keep the selected element in view above it.
  void _revealAfterMotion(String id) {
    final d = AppMotion.of(context).base + const Duration(milliseconds: 40);
    unawaited(Future<void>.delayed(d, () {
      if (mounted) _listening?.reveal(id);
    }));
  }

  /// The studio asks for the properties (a double click, "Page and background"): the selected element's, else the
  /// page's.
  void showInspector() {
    if (_lastSelected.isEmpty) {
      _open(CertTool.page);
      return;
    }
    setState(() {
      _toolFirst = false;
      if (_compact) _tool = CertTool.inspector;
    });
    final id = _listening?.single?.id;
    if (_compact && id != null) _revealAfterMotion(id);
  }

  /// The studio opens the templates tab from an empty page.
  void showTool(CertTool tool) => _open(tool);

  void _open(CertTool tool) {
    if (tool == CertTool.page) _listening?.clearSelection();
    setState(() {
      if (_tool != CertTool.page && _tool != CertTool.layers && _tool != CertTool.inspector) _before = _tool;
      _tool = tool;
      _toolFirst = true;
    });
  }

  /// A phone's tab closes its own sheet; on a wide window a tab only opens.
  void _tap(CertTool tool) {
    if (_compact && _tool == tool) {
      setState(() => _tool = _before = null);
    } else {
      _open(tool);
    }
  }

  void _layers() => _tool == CertTool.layers ? setState(() => _tool = _before ?? (_compact ? null : CertTool.fields)) : _open(CertTool.layers);

  static bool _isPhone(BoxConstraints box) => box.maxWidth < kCertCompact;

  /// The redesign (Tea2Certs designer): the workspace is a paper card riding on the teacher's hero, which carries the
  /// design's name, the language switch, the preview and the save; the panel of five tabs at the start, the canvas bar
  /// and the dotted canvas beside it, all three stacked on a phone.
  @override
  Widget build(BuildContext context) => T2Scope(
        child: LayoutBuilder(builder: (context, box) {
          _compact = _isPhone(box);
          if (!_toolDefaulted) {
            _toolDefaulted = true;
            _tool = _before = _compact && box.maxHeight < _tallPhone ? null : CertTool.fields;
          }
          final tight = box.maxHeight < _StudioFrame.tightUnder;
          return _StudioFrame(
            phone: _compact,
            tight: tight,
            head: Listener(
              onPointerDown: _giveKeysToCanvas,
              child: CertStudioHead(
                title: widget.title,
                onRename: widget.onRename,
                saveState: widget.saveState,
                savedAt: widget.savedAt,
                onBack: widget.onBack,
                onConflict: widget.onConflict,
                languages: widget.languages,
                lang: widget.lang,
                onLang: widget.onLang,
                onPreview: widget.onPreview,
                onSave: widget.onSave,
                onIssue: widget.onIssue,
                more: widget.more,
                phone: _compact,
                tight: tight,
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ?widget.banner,
              Expanded(child: _compact ? _phone(context, tight: tight, tall: box.maxHeight >= _tallPhone) : _wide(context)),
            ]),
          );
        }),
      );

  Widget _bar({required bool oneRow}) => Listener(
        onPointerDown: _giveKeysToCanvas,
        child: CertCanvasBar(
          ctl: widget.ctl,
          lang: widget.lang,
          languages: widget.languages,
          onMirror: widget.onMirror,
          onManageLanguages: widget.onManageLanguages,
          layersOpen: _tool == CertTool.layers,
          onLayers: _layers,
          oneRow: oneRow,
          keyboardAction: widget.keyboardAction,
        ),
      );

  Widget _canvas(BuildContext context) {
    final ctl = widget.ctl;
    return Stack(children: [
      Positioned.fill(child: CustomPaint(painter: _dots(context))),
      Positioned.fill(child: widget.canvas),
      if (ctl != null)
        Positioned.fill(
          child: ListenableBuilder(
            listenable: ctl,
            builder: (context, _) => ctl.items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: SingleChildScrollView(child: widget.emptyPage(context)),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      if (!_compact)
        PositionedDirectional(
          bottom: AppSpace.sm,
          start: AppSpace.sm,
          child: _PageCaption(text: widget.pageCaption, onTap: widget.onPageTap),
        ),
    ]);
  }

  Widget _toolOf(BuildContext context, CertTool tool, {VoidCallback? onClose}) => CertToolPanel(
        tool: tool,
        onTool: _open,
        onClose: onClose,
        child: tool == CertTool.page || tool == CertTool.inspector ? widget.inspector : widget.toolBody(context, tool),
      );

  Widget _wide(BuildContext context) {
    final c = context.colors;
    final tool = _tool ?? CertTool.fields;
    final selected = _lastSelected.isNotEmpty && tool != CertTool.page;
    final body = LayoutBuilder(builder: (context, box) {
      final own = _toolOf(context, tool, onClose: tool == CertTool.layers ? _layers : null);
      if (!selected) return own;
      if (box.maxHeight < _splitMin) return _toolFirst ? own : widget.inspector;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(flex: 11, child: own),
        Container(height: AppBorder.hairline, color: c.kit.line),
        Expanded(flex: 10, child: widget.inspector),
      ]);
    });
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        width: MediaQuery.sizeOf(context).width >= kCertWide ? kCertPanelWide : kCertPanelWidth,
        decoration: BoxDecoration(color: c.cardBg, border: BorderDirectional(end: BorderSide(color: c.kit.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Listener(onPointerDown: _giveKeysToCanvas, child: CertPanelTabs(tool: tool, onTool: _tap)),
          Expanded(child: Material(type: MaterialType.transparency, child: body)),
        ]),
      ),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_bar(oneRow: false), Expanded(child: _canvas(context))])),
    ]);
  }

  Widget _phone(BuildContext context, {required bool tight, required bool tall}) {
    final tool = _tool;
    return LayoutBuilder(
      builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!tight) _bar(oneRow: !tall),
        Expanded(child: _canvas(context)),
        CertPanelTabs(tool: tool, onTool: _tap),
        _CompactSheet(
          open: tool != null,
          height: (box.maxHeight * .41).clamp(math.min(_sheetMin, box.maxHeight * .5), _sheetMax).toDouble(),
          child: tool == null ? const SizedBox.shrink() : _toolOf(context, tool, onClose: () => setState(() => _tool = _before = null)),
        ),
      ]),
    );
  }

  static const double _sheetMin = 208, _sheetMax = 460;

  /// A click on the head, the tabs or the bar leaves the shortcuts on the canvas.
  void _giveKeysToCanvas(PointerDownEvent _) => StudioKeyboard.focusCanvas();
}

class _PageCaption extends StatelessWidget {
  const _PageCaption({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: Material(
        color: c.cardBg.withValues(alpha: .9),
        borderRadius: AppRadius.chipAll,
        child: InkWell(
          key: const ValueKey('cert-page-caption'),
          borderRadius: AppRadius.chipAll,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              KitLineIcon('picture', size: AppIconSize.xs, color: c.textMedium),
              const SizedBox(width: AppSpace.xxs),
              Text(text, style: AppType.meta(context)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The phone's non-modal sheet under the tabs: the canvas above stays live, so a tool or a property change shows at
/// once.
class _CompactSheet extends StatelessWidget {
  const _CompactSheet({required this.open, required this.height, required this.child});
  final bool open;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        key: const ValueKey('cert-sheet'),
        duration: AppMotion.of(context).base,
        curve: AppMotion.curve,
        height: open ? height : 0,
        color: context.colors.cardBg,
        clipBehavior: Clip.hardEdge,
        // laid out at its full height while it slides
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: height,
          maxHeight: height,
          child: Material(type: MaterialType.transparency, child: child),
        ),
      );
}
