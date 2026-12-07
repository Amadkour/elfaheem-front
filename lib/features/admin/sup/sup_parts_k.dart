// lib/features/admin/sup/sup_parts_k.dart
//
// Pieces of the reference's review screens (group A2x/k: the transfer review, the payments' reject and receipt
// sheets, the store's reject sheet), next to the SupPage frame of `sup_kit.dart`:
//
//   SupFact(label:, value:)             a fact in a light box: the label over its value
//   supFactGrid(facts)                  fact boxes two to a row (one on a narrow column), rows as tall as their tallest
//   SupPriceRows(rows)                  a price breakdown in a light box: label and amount per line, the last one strong
//   SupReceiptCanvas(url:)              a receipt on a striped canvas, zoomable in place (two fingers / the wheel)
//   SupReceiptView / showSupReceipt     the receipt sheet: title and line with Close, the canvas, Open / Rotate
//   SupReasonView / showSupReason       the reject sheet: a red mark, the question, one line, ready reasons (chips or
//                                       radio cards), the reason field, Cancel and the red confirm
//
// Motion: M9 on the buttons (the kit's), M14 on the sheets; nothing loops.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// A fact in a light box: the label over its value.
class SupFact extends StatelessWidget {
  const SupFact({super.key, required this.label, required this.value, this.ltr = false, this.child, this.strong = true});

  final String label, value;

  /// The value is a number, a phone or an e-mail: always left to right.
  final bool ltr;

  /// Drawn instead of the value (a chip that opens a record).
  final Widget? child;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs + AppSpace.hair),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.hair),
        child ??
            Text(value.isEmpty ? '—' : value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: ltr && value.isNotEmpty ? TextDirection.ltr : null,
                style: (strong ? AppType.row(context) : AppType.body(context)).copyWith(color: c.textDark)),
      ]),
    );
  }
}

/// Fact boxes two to a row (one on a column narrower than two chips; up to [perRow] when every box still gets a
/// chip's width), each row as tall as its tallest box.
Widget supFactGrid(List<Widget> facts, {double gap = AppSpace.xs + AppSpace.hair, int perRow = 2}) => LayoutBuilder(builder: (context, box) {
      final fit = (box.maxWidth / AppWidth.chip).floor();
      final step = fit < 2 ? 1 : (fit < perRow ? 2 : perRow);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < facts.length; i += step) ...[
          if (i > 0) SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = 0; j < step; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: i + j < facts.length ? facts[i + j] : const SizedBox.shrink()),
              ],
            ]),
          ),
        ],
      ]);
    });

/// A price breakdown: one line per (label, amount), parted by hairlines; the last line (the total) strong on a tint.
class SupPriceRows extends StatelessWidget {
  const SupPriceRows({super.key, required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = AppAreaScope.roleOf(context) ?? AppRoleAccent.superAdmin;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xxs),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              color: i == rows.length - 1 ? c.kit.role(role).tint : null,
              border: i == 0 ? null : Border(top: BorderSide(color: c.divider, width: AppBorder.hairline)),
            ),
            child: Row(children: [
              Expanded(
                child: Text(rows[i].$1,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: i == rows.length - 1 ? AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700) : AppType.meta(context)),
              ),
              AppSpace.gapSm,
              Text(rows[i].$2,
                  style: AppType.label(context).copyWith(color: c.textDark, fontWeight: i == rows.length - 1 ? FontWeight.w800 : FontWeight.w600)),
            ]),
          ),
      ]),
    );
  }
}

/// A receipt on a striped canvas, zoomable in place (pinch or the mouse wheel), the hint under it. [turns] rotates
/// it by quarter turns. No picture: a quiet mark and "No receipt".
class SupReceiptCanvas extends StatelessWidget {
  const SupReceiptCanvas({super.key, required this.url, this.height = AppWidth.control, this.turns = 0, this.hint = true});

  final String url;
  final double height;
  final int turns;
  final bool hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget quiet(IconData icon, String text) => Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: AppIconSize.xl, color: c.textLight),
          const SizedBox(height: AppSpace.xxs),
          Text(text, style: AppType.meta(context)),
        ]);
    final canvas = Container(
      height: height,
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _Stripes(c.divider.withValues(alpha: .45)),
        child: url.isEmpty
            ? Center(child: quiet(Icons.receipt_long_outlined, 'a2k_no_receipt'.tr))
            : InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Center(
                    child: RotatedBox(
                      quarterTurns: turns,
                      child: Image.network(
                        url,
                        fit: BoxFit.contain,
                        loadingBuilder: (_, child, progress) => progress == null ? child : const Center(child: AppBusySpinner()),
                        errorBuilder: (_, _, _) => quiet(Icons.broken_image_outlined, 'receipt_load_failed'.tr),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
    if (!hint) return canvas;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      canvas,
      AppSpace.gapSm,
      Text('a2k_zoom_hint'.tr, textAlign: TextAlign.center, style: AppType.meta(context)),
    ]);
  }
}

class _Stripes extends CustomPainter {
  _Stripes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppSpace.xs;
    const step = AppSpace.lg;
    for (var x = -size.height; x < size.width; x += step) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.color != color;
}

/// The receipt sheet: the title and one line with Close, the zoomable receipt, then Open in browser and Rotate.
class SupReceiptView extends StatefulWidget {
  const SupReceiptView({super.key, required this.url, this.title, this.subtitle});

  final String url;
  final String? title, subtitle;

  @override
  State<SupReceiptView> createState() => _SupReceiptViewState();
}

class _SupReceiptViewState extends State<SupReceiptView> {
  int _turns = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = BorderSide(color: c.divider, width: AppBorder.hairline);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.lg, AppSpace.md, AppSpace.sm, AppSpace.md),
        decoration: BoxDecoration(border: Border(bottom: line)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(header: true, child: Text(widget.title ?? 'a2k_receipt_title'.tr, style: AppType.section(context))),
              if ((widget.subtitle ?? '').isNotEmpty) Text(widget.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppIconButton(icon: Icons.close_rounded, tooltip: 'close'.tr, onPressed: () => Navigator.of(context).maybePop()),
        ]),
      ),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: SupReceiptCanvas(url: widget.url, turns: _turns, height: AppWidth.control + AppSpace.xxl),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
        decoration: BoxDecoration(border: Border(top: line)),
        child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          AppButton.secondary(
            label: 'a2k_open_browser'.tr,
            icon: Icons.link_rounded,
            onPressed: widget.url.isEmpty ? null : () => openExternalLink(widget.url, webOnlyWindowName: '_blank'),
          ),
          AppButton.secondary(
            label: 'a2k_copy_link'.tr,
            icon: Icons.copy_rounded,
            onPressed: widget.url.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: widget.url));
                    showAppNotice('a2k_copied'.tr);
                  },
          ),
          AppButton.secondary(
            label: 'a2k_rotate'.tr,
            icon: Icons.rotate_right_rounded,
            onPressed: widget.url.isEmpty ? null : () => setState(() => _turns = (_turns + 1) % 4),
          ),
        ]),
      ),
    ]);
  }
}

/// Opens [SupReceiptView] (a dialog on wide windows, a bottom sheet on phones).
Future<void> showSupReceipt(BuildContext context, {required String url, String? title, String? subtitle}) =>
    showAppSheet<void>(context, (_) => SupReceiptView(url: url, title: title, subtitle: subtitle), width: AppWidth.strip + AppSpace.xxl);

/// The reject sheet from plain values: a red mark, the question, one line, the ready reasons (chips, or radio cards
/// with [radio]), the reason field, then Cancel and the red confirm. [framed] puts the mark and the title in a head
/// row with Close over a hairline (the approvals' review), else the mark sits on top (the finance pages).
class SupReasonView extends StatefulWidget {
  const SupReasonView({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.line,
    this.reasons = const [],
    this.radio = false,
    this.framed = false,
    this.fieldLabel,
    this.hint,
    this.initial,
    this.optional = false,
  });

  final String title, confirmLabel;
  final String? line, fieldLabel, hint, initial;

  /// The reason may stay empty (Confirm is never disabled).
  final bool optional;
  final List<String> reasons;
  final bool radio, framed;
  final ValueChanged<String> onConfirm;
  final VoidCallback onCancel;

  @override
  State<SupReasonView> createState() => _SupReasonViewState();
}

class _SupReasonViewState extends State<SupReasonView> {
  late final _ctl = TextEditingController(text: widget.initial ?? '');

  /// Radio cards start on the first reason (the reference); chips start with none.
  late String? _picked = widget.radio && widget.reasons.isNotEmpty ? widget.reasons.first : null;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  String get _reason {
    final typed = _ctl.text.trim();
    return typed.isNotEmpty ? typed : (_picked ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = appKitTone(context, AppTone.danger);
    final mark = Container(
      width: AppTouch.min,
      height: AppTouch.min,
      decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Icon(Icons.close_rounded, size: AppIconSize.lg, color: k.ink),
    );
    final title = Semantics(
      header: true,
      child: Text(widget.title, style: (widget.framed ? AppType.section(context) : AppType.headline(context)).copyWith(color: c.textDark)),
    );
    final ok = widget.optional || _reason.isNotEmpty;
    final confirm = AppButton.danger(
      key: const ValueKey('sup_reason.ok'),
      label: widget.confirmLabel,
      expand: true,
      onPressed: ok ? () => widget.onConfirm(_reason) : null,
    );
    final cancel = AppButton.secondary(key: const ValueKey('sup_reason.cancel'), label: 'cancel'.tr, expand: true, onPressed: widget.onCancel);

    final reasons = widget.reasons.isEmpty
        ? const <Widget>[]
        : widget.radio
            ? [
                for (final r in widget.reasons) ...[
                  _RadioCard(label: r, selected: _picked == r && _ctl.text.trim().isEmpty, onTap: () => setState(() => _picked = r)),
                  AppSpace.gapSm,
                ],
              ]
            : [
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  for (final r in widget.reasons)
                    AppChoiceChip(label: r, selected: _picked == r && _ctl.text.trim().isEmpty, onTap: () => setState(() => _picked = r)),
                ]),
                AppSpace.gapMd,
              ];
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if ((widget.line ?? '').isNotEmpty) ...[
        Text(widget.line!, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6)),
        AppSpace.gapMd,
      ],
      ...reasons,
      AppFieldLabel(widget.fieldLabel ?? (widget.reasons.isEmpty ? 'a2k_reason'.tr : 'a2k_or_write_reason'.tr)),
      TextField(
        key: const ValueKey('sup_reason.field'),
        controller: _ctl,
        minLines: 2,
        maxLines: 4,
        onChanged: (_) => setState(() {}),
        style: appFieldTextStyle(context),
        decoration: appFieldDecoration(context, hint: widget.hint ?? 'a2k_reason_hint'.tr),
      ),
    ]);

    if (!widget.framed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Align(alignment: AlignmentDirectional.centerStart, child: mark),
          AppSpace.gapMd,
          title,
          AppSpace.gapXs,
          body,
          AppSpace.gapLg,
          Row(children: [Expanded(child: cancel), AppSpace.gapSm, Expanded(child: confirm)]),
        ]),
      );
    }
    final line = BorderSide(color: c.divider, width: AppBorder.hairline);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.lg, AppSpace.md, AppSpace.md, AppSpace.md),
        decoration: BoxDecoration(border: Border(bottom: line)),
        child: Row(children: [
          mark,
          AppSpace.gapSm,
          Expanded(child: title),
          AppIconButton(icon: Icons.close_rounded, tooltip: 'close'.tr, onPressed: widget.onCancel),
        ]),
      ),
      Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.lg), child: body)),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
        decoration: BoxDecoration(border: Border(top: line)),
        child: Row(children: [Expanded(flex: 3, child: confirm), AppSpace.gapSm, Expanded(child: cancel)]),
      ),
    ]);
  }
}

/// A ready reason as a radio card.
class _RadioCard extends StatelessWidget {
  const _RadioCard({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = c.kit.role(AppAreaScope.roleOf(context) ?? AppRoleAccent.admin);
    return Semantics(
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? role.tint : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          side: BorderSide(color: selected ? role.ink : c.divider, width: selected ? AppBorder.strong : AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Row(children: [
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    size: AppIconSize.md, color: selected ? role.ink : c.textLight),
                AppSpace.gapSm,
                Expanded(child: Text(label, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [SupReasonView] (a dialog on wide windows, a bottom sheet on phones). Resolves to the reason, or null on
/// Cancel / Close.
Future<String?> showSupReason(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? line,
  List<String> reasons = const [],
  bool radio = false,
  bool framed = false,
  String? fieldLabel,
  String? hint,
  bool optional = false,
}) =>
    showAppSheet<String>(
      context,
      (ctx) => SupReasonView(
        title: title,
        confirmLabel: confirmLabel,
        line: line,
        reasons: reasons,
        radio: radio,
        framed: framed,
        fieldLabel: fieldLabel,
        hint: hint,
        optional: optional,
        onConfirm: (r) => Navigator.of(ctx).pop(r),
        onCancel: () => Navigator.of(ctx).pop(),
      ),
      width: AppWidth.strip + AppSpace.xxl,
    );
