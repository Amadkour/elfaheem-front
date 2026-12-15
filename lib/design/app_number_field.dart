// lib/design/app_number_field.dart — THE numeric input (D-360).
//
//   AppNumberField(controller: _seats, label: 'Seats', min: 1, max: 500)
//   AppNumberField(controller: _grade, label: 'Grade', min: 0, max: 100, step: 0.5, decimals: 2, required: true)
//
// Type the number or use the two buttons (hold one to keep counting). The buttons clamp to [min] / [max]; a typed value
// outside them shows an error and fails `Form.validate()`. Both digit sets are accepted and stored as Latin, so
// `int.tryParse(controller.text)` keeps working in the caller; the well DRAWS the person's digits (D-2020).
// Too narrow for the well between its buttons (a table cell, two fields on a phone), the buttons go under the well.
//
// [AppNumberField.plain] is the design's `.k-in` with a unit (the platform settings): no step buttons, the number at the
// reading start in the app's digits, the unit muted right after the well's end ("45 | minutes"), 12 px under it like
// AppField. The caller's controller still holds Latin digits.
//
//   AppNumberField.plain(controller: _minutes, label: 'Duration', unit: 'minutes', min: 5, max: 600)
//
// Only for real quantities. A phone number, a code or an ID is text and keeps a text field.
//
// The look is the kit's field language (app_inputs.dart): the label above, the well with tabular figures centred
// between two 48 px tonal step buttons (emerald tint, emerald ink; a neutral well when they can go no further), the
// error under the well, the 2 px ring on keyboard focus of the well or of a button.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';

import 'app_area.dart' show AppAreaScope;
import 'app_buttons.dart' show appFocusRing, appKeyboardFocus;
import 'app_charts.dart' show appInk;
import 'app_contrast.dart' show ensureContrast;
import 'app_inputs.dart' show AppFieldLabel, appFieldDecoration, appFieldTextStyle;
import 'app_motion_kit.dart' show AppEase, AppPressScale;
import 'app_tokens.dart';

/// The text for [v] with at most [decimals] places and no trailing zeros.
String appNumberText(num v, int decimals) {
  if (decimals <= 0) return v.round().toString();
  final s = v.toStringAsFixed(decimals);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}

/// Keeps what can still become a valid number, and turns Arabic-Indic digits into Latin ones.
class AppNumberFormatter extends TextInputFormatter {
  AppNumberFormatter({required this.decimals, required this.negative, this.localDigits = false});

  final int decimals;
  final bool negative;

  /// Shows the accepted text in the app's digits (the plain field; its state keeps the caller's text Latin).
  final bool localDigits;

  static String latin(String s) {
    final out = StringBuffer();
    for (final u in s.runes) {
      if (u >= 0x0660 && u <= 0x0669) {
        out.writeCharCode(u - 0x0660 + 0x30);
      } else if (u >= 0x06F0 && u <= 0x06F9) {
        out.writeCharCode(u - 0x06F0 + 0x30);
      } else if (u == 0x066B) {
        out.write('.');
      } else {
        out.writeCharCode(u);
      }
    }
    return out.toString();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = latin(newValue.text);
    final sign = negative ? '-?' : '';
    final body = decimals > 0 ? '\\d*(\\.\\d{0,$decimals})?' : '\\d*';
    if (!RegExp('^$sign$body\$').hasMatch(text)) return oldValue;
    return newValue.copyWith(text: localDigits ? appDigits(text) : text, selection: newValue.selection, composing: TextRange.empty);
  }
}

/// [source] drawn in the person's digits: the source keeps its Latin text, so the caller parses and sends it as before.
/// For a numeric field that is not an [AppNumberField] (a raw `TextField`, a code, an ID); made in `build`, never
/// disposed: it holds nothing of its own. Pair it with [AppLatinDigits] so typed Arabic-Indic digits are stored Latin.
class AppDigitsController extends TextEditingController {
  AppDigitsController(this.source);

  static AppDigitsController? maybe(TextEditingController? source) => source == null ? null : AppDigitsController(source);

  final TextEditingController source;

  @override
  TextEditingValue get value => source.value;

  @override
  set value(TextEditingValue v) => source.value = v;

  @override
  void addListener(VoidCallback listener) => source.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => source.removeListener(listener);

  @override
  bool operator ==(Object other) => other is AppDigitsController && identical(other.source, source);

  @override
  int get hashCode => identityHashCode(source);

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) =>
      TextSpan(style: style, text: _shownText(text));
}

/// Typed or pasted Arabic-Indic digits become Latin ones; nothing is refused.
class AppLatinDigits extends TextInputFormatter {
  const AppLatinDigits();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = AppNumberFormatter.latin(newValue.text);
    return text == newValue.text ? newValue : newValue.copyWith(text: text, composing: TextRange.empty);
  }
}

/// Holds the Latin text and draws it in the person's digits. Every character maps to one character, so the caret and the
/// selection stay true.
class _DigitsController extends TextEditingController {
  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) =>
      TextSpan(style: style, text: _shownText(text));
}

/// A Latin number as it is drawn: Arabic-Indic digits and decimal mark when that is the person's choice.
String _shownText(String s) => AppDigits.arabicIndic ? appDigits(s).replaceAll('.', '٫') : s;

class AppNumberField extends StatefulWidget {
  const AppNumberField({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.min,
    this.max,
    this.step = 1,
    this.decimals = 0,
    this.required = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.textInputAction,
    this.focusNode,
    this.autofocus = false,
    this.helper,
  })  : plain = false,
        unit = null;

  /// The field without step buttons, with an optional [unit] at its end.
  const AppNumberField.plain({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.min,
    this.max,
    this.decimals = 0,
    this.required = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.textInputAction,
    this.focusNode,
    this.autofocus = false,
    this.helper,
    this.unit,
  })  : plain = true,
        step = 1;

  final bool plain;

  /// A muted word or sign at the end of a plain field (minutes, devices, %).
  final String? unit;

  final TextEditingController? controller;
  final num? initialValue;
  final String? label;
  final String? hint;
  final num? min;
  final num? max;
  final num step;

  /// 0 = whole numbers.
  final int decimals;
  final bool required;
  final bool enabled;

  /// The parsed value, null while the field is empty or not yet a number.
  final ValueChanged<num?>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Runs after the built-in empty and range checks pass.
  final FormFieldValidator<String>? validator;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  final bool autofocus;

  /// A short line under the field.
  final String? helper;

  @override
  State<AppNumberField> createState() => _AppNumberFieldState();
}

class _AppNumberFieldState extends State<AppNumberField> {
  late TextEditingController _controller;

  /// What the well edits: the same value as [_controller], drawn in the person's digits.
  final _DigitsController _shownController = _DigitsController();
  bool _ownsController = false;
  Timer? _repeat;
  String? _error;

  /// The plain field's own text: the caller's in the app's digits.
  TextEditingController? _plainShown;

  num? get _value => num.tryParse(_controller.text.trim());

  @override
  void initState() {
    super.initState();
    _attach();
    _shownController.addListener(_typed);
  }

  void _attach() {
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    if (widget.initialValue != null && _controller.text.isEmpty) {
      _controller.text = appNumberText(widget.initialValue!, widget.decimals);
    }
    if (widget.plain) (_plainShown ??= TextEditingController()).text = appDigits(_controller.text);
    _shownController.value = _controller.value;
    _controller.addListener(_changed);
  }

  void _typed() {
    if (_controller.value != _shownController.value) _controller.value = _shownController.value;
  }

  @override
  void didUpdateWidget(covariant AppNumberField old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      _controller.removeListener(_changed);
      if (_ownsController) _controller.dispose();
      _attach();
    }
  }

  @override
  void dispose() {
    _repeat?.cancel();
    _plainShown?.dispose();
    _shownController.dispose();
    _controller.removeListener(_changed);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _changed() {
    final shown = _plainShown;
    if (shown != null && AppNumberFormatter.latin(shown.text) != _controller.text) {
      final text = appDigits(_controller.text);
      shown.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    }
    if (_shownController.value != _controller.value) _shownController.value = _controller.value;
    final e = _rangeError(_controller.text);
    if (e != _error && mounted) setState(() => _error = e);
    if (mounted) setState(() {}); // the buttons' enabled state
  }

  String? _rangeError(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty || text == '-' || text == '.') return null;
    final v = num.tryParse(text);
    if (v == null) return 'ds_num_invalid'.tr;
    final min = widget.min;
    final max = widget.max;
    if (min != null && v < min) return 'ds_num_min'.tr.replaceAll('{n}', _shownText(appNumberText(min, widget.decimals)));
    if (max != null && v > max) return 'ds_num_max'.tr.replaceAll('{n}', _shownText(appNumberText(max, widget.decimals)));
    return null;
  }

  String? _validate(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return widget.required ? 'ds_num_required'.tr : null;
    if (num.tryParse(text) == null) return 'ds_num_invalid'.tr;
    return _rangeError(text) ?? widget.validator?.call(raw);
  }

  bool get _canDown => widget.enabled && (widget.min == null || _value == null || _value! > widget.min!);
  bool get _canUp => widget.enabled && (widget.max == null || _value == null || _value! < widget.max!);

  void _bump(int direction) {
    final min = widget.min;
    final max = widget.max;
    var next = (_value ?? (min ?? 0)) + widget.step * direction;
    if (_value == null && min != null && direction > 0) next = min;
    if (min != null && next < min) next = min;
    if (max != null && next > max) next = max;
    final text = appNumberText(next, widget.decimals);
    _controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    widget.onChanged?.call(next);
  }

  void _startRepeat(int direction) {
    _repeat?.cancel();
    _repeat = Timer(const Duration(milliseconds: 400), () {
      _repeat = Timer.periodic(const Duration(milliseconds: 90), (_) {
        if (!(direction > 0 ? _canUp : _canDown)) {
          _repeat?.cancel();
          return;
        }
        _bump(direction);
      });
    });
  }

  void _stopRepeat() => _repeat?.cancel();

  @override
  Widget build(BuildContext context) {
    final negative = widget.min == null || widget.min! < 0;
    final label = widget.label;
    if (widget.plain) return _plain(context, negative);
    final field = TextFormField(
      controller: _shownController,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      validator: _validate,
      autovalidateMode: AutovalidateMode.disabled,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimals > 0, signed: negative),
      textInputAction: widget.textInputAction,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      style: appFieldTextStyle(context).copyWith(
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      inputFormatters: [AppNumberFormatter(decimals: widget.decimals, negative: negative)],
      onChanged: (_) => widget.onChanged?.call(_value),
      onFieldSubmitted: widget.onSubmitted,
      decoration: appFieldDecoration(
        context,
        hint: widget.hint == null ? null : appDigits(widget.hint!),
        helper: widget.helper == null ? null : appDigits(widget.helper!),
        errorText: _error,
        enabled: widget.enabled,
      ).copyWith(
        // the digits are centred: no side room beyond the well's own
        contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm + 1),
      ),
    );
    return Semantics(
      container: true,
      label: label,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (label != null) AppFieldLabel(label, required: widget.required),
        _StepperRow(children: [
          _StepButton(
            icon: Icons.remove_rounded,
            semantic: label == null ? 'ds_num_decrease'.tr : '${'ds_num_decrease'.tr} $label',
            enabled: _canDown,
            onStep: () => _bump(-1),
            onHold: () => _startRepeat(-1),
            onRelease: _stopRepeat,
          ),
          field,
          _StepButton(
            icon: Icons.add_rounded,
            semantic: label == null ? 'ds_num_increase'.tr : '${'ds_num_increase'.tr} $label',
            enabled: _canUp,
            onStep: () => _bump(1),
            onHold: () => _startRepeat(1),
            onRelease: _stopRepeat,
          ),
        ]),
      ]),
    );
  }

  Widget _plain(BuildContext context, bool negative) {
    final c = context.colors;
    final unit = widget.unit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Semantics(
        container: true,
        label: widget.label,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.label != null) AppFieldLabel(widget.label!, required: widget.required),
          TextFormField(
            controller: _plainShown,
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            enabled: widget.enabled,
            validator: (v) => _validate(v == null ? null : AppNumberFormatter.latin(v)),
            autovalidateMode: AutovalidateMode.disabled,
            keyboardType: TextInputType.numberWithOptions(decimal: widget.decimals > 0, signed: negative),
            textInputAction: widget.textInputAction,
            // a number reads left to right; the well starts at the reading edge
            textAlign: rtl ? TextAlign.right : TextAlign.left,
            textDirection: TextDirection.ltr,
            style: appFieldTextStyle(context).copyWith(fontWeight: FontWeight.w600),
            inputFormatters: [AppNumberFormatter(decimals: widget.decimals, negative: negative, localDigits: true)],
            onChanged: (v) {
              _controller.text = AppNumberFormatter.latin(v);
              widget.onChanged?.call(_value);
            },
            onFieldSubmitted: widget.onSubmitted == null ? null : (v) => widget.onSubmitted!(AppNumberFormatter.latin(v)),
            decoration: appFieldDecoration(
              context,
              hint: widget.hint == null ? null : appDigits(widget.hint!),
              helper: widget.helper == null ? null : appDigits(widget.helper!),
              errorText: _error == null ? null : appDigits(_error!),
              enabled: widget.enabled,
              suffix: unit == null || unit.isEmpty
                  ? null
                  : Padding(
                      padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, end: AppSpace.md),
                      child: Align(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(unit, style: AppType.label(context).copyWith(color: c.textLight)),
                      ),
                    ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// [down, well, up] in a row; below [_RenderStepperRow.inlineMin] the well on its own line with the two buttons under it.
/// A render object, not a LayoutBuilder: number fields sit in dialogs, which ask for intrinsic sizes.
class _StepperRow extends MultiChildRenderObjectWidget {
  const _StepperRow({required super.children}) : assert(children.length == 3);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStepperRow(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderStepperRow renderObject) =>
      renderObject.direction = Directionality.of(context);
}

class _StepperParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderStepperRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _StepperParentData>, RenderBoxContainerDefaultsMixin<RenderBox, _StepperParentData> {
  _RenderStepperRow(this._direction);

  static const double _button = AppTouch.min;
  static const double _gap = AppSpace.xs;

  /// Two buttons, two gaps and a well that shows three digits.
  static const double inlineMin = 2 * (_button + _gap) + 44;

  TextDirection _direction;
  set direction(TextDirection v) {
    if (v == _direction) return;
    _direction = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _StepperParentData) child.parentData = _StepperParentData();
  }

  RenderBox get _down => firstChild!;
  RenderBox get _well => childAfter(_down)!;
  RenderBox get _up => lastChild!;

  Size _run(BoxConstraints constraints, {required bool dry}) {
    final w = constraints.hasBoundedWidth ? constraints.maxWidth : math.max(constraints.minWidth, computeMaxIntrinsicWidth(double.infinity));
    Size lay(RenderBox b, BoxConstraints k) {
      if (dry) return b.getDryLayout(k);
      b.layout(k, parentUsesSize: true);
      return b.size;
    }

    void put(RenderBox b, double start, double top, double width) {
      if (dry) return;
      (b.parentData! as _StepperParentData).offset = Offset(_direction == TextDirection.rtl ? w - start - width : start, top);
    }

    final inline = w >= inlineMin;
    final bw = inline ? _button : math.min(_button, math.max(0.0, w / 2));
    final bk = BoxConstraints.tightFor(width: bw, height: _button);
    final wellW = inline ? w - 2 * (_button + _gap) : w;
    lay(_down, bk);
    lay(_up, bk);
    final wellH = lay(_well, BoxConstraints.tightFor(width: wellW)).height;
    final row = inline ? 0.0 : wellH + (w - 2 * bw).clamp(0.0, AppSpace.xxs);
    put(_down, 0, row, bw);
    put(_well, inline ? _button + _gap : 0, 0, wellW);
    put(_up, w - bw, row, bw);
    return constraints.constrain(Size(w, inline ? math.max(_button, wellH) : row + _button));
  }

  @override
  void performLayout() => size = _run(constraints, dry: false);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _run(constraints, dry: true);

  @override
  double computeMinIntrinsicWidth(double height) => inlineMin;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(inlineMin, 2 * (_button + _gap) + _well.getMaxIntrinsicWidth(double.infinity));

  double _heightFor(double width) {
    if (!width.isFinite) return math.max(_button, _well.getMaxIntrinsicHeight(width));
    return width >= inlineMin
        ? math.max(_button, _well.getMaxIntrinsicHeight(width - 2 * (_button + _gap)))
        : _well.getMaxIntrinsicHeight(width) + AppSpace.xxs + _button;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.icon,
    required this.semantic,
    required this.enabled,
    required this.onStep,
    required this.onHold,
    required this.onRelease,
  });

  final IconData icon;
  final String semantic;
  final bool enabled;
  final VoidCallback onStep;
  final VoidCallback onHold;
  final VoidCallback onRelease;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  bool _focus = false;
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.enabled;
    // the role's accent beside its buttons, else the primary
    final set = AppAreaScope.roleOf(context) == null ? null : AppAreaScope.of(context);
    final tint = set?.tint ?? c.primaryTint, accent = set?.a ?? c.primary;
    final ink = ensureContrast(appInk(context, accent), [Color.alphaBlend(tint, c.cardBg)]);
    final motion = AppMotion.of(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semantic,
      excludeSemantics: true,
      onTap: enabled ? widget.onStep : null,
      child: Listener(
        onPointerDown: enabled ? (_) => widget.onHold() : null,
        onPointerUp: (_) => widget.onRelease(),
        onPointerCancel: (_) => widget.onRelease(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? widget.onStep : null,
            onHover: (v) => setState(() => _hover = v),
            onFocusChange: (v) => setState(() => _focus = v),
            borderRadius: AppRadius.controlAll,
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
            child: AppPressScale(
              scale: 0.94,
              enabled: enabled,
              child: AnimatedContainer(
                duration: motion.fast,
                curve: AppEase.out,
                width: AppTouch.min,
                height: AppTouch.min,
                decoration: BoxDecoration(
                  color: !enabled
                      ? c.inputBg
                      : _hover
                          ? Color.lerp(tint, accent, 0.08)
                          : tint,
                  borderRadius: AppRadius.controlAll,
                  border: enabled ? null : Border.all(color: c.divider, width: AppBorder.hairline),
                  boxShadow: _focus && enabled && appKeyboardFocus() ? appFocusRing(context) : null,
                ),
                child: Icon(widget.icon, size: AppIconSize.md, color: enabled ? ink : c.textLight),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
