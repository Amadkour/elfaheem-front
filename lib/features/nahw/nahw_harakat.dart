// lib/features/nahw/nahw_harakat.dart — the harakat helper (V5 G8): a row of buttons that put a mark (fatha, damma,
// kasra, sukun, the three tanween, shadda) at the cursor of an Arabic field. The server compares a typed answer WITH
// its tashkeel when the stored answer carries harakat, and a phone keyboard hides the marks behind a long press, so
// every field that takes a case ending (the student's `fix`, the admin's case_ending options) has this row under it.
//
//   nahwHarakat        the eight marks: code point, Arabic and English name
//   nahwInsertMark     pure: the field's value with a mark at the cursor (or replacing the selection)
//   NahwHarakatRow     the buttons (48 dp each, named for a screen reader); the field keeps its focus and keyboard
//   NahwHarakatField   an AppField with the row under it
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// A mark: its code point and its name in both languages.
typedef NahwHaraka = ({int code, String ar, String en});

const List<NahwHaraka> nahwHarakat = [
  (code: 0x064E, ar: 'فتحة', en: 'Fatha'),
  (code: 0x064F, ar: 'ضمة', en: 'Damma'),
  (code: 0x0650, ar: 'كسرة', en: 'Kasra'),
  (code: 0x0652, ar: 'سكون', en: 'Sukun'),
  (code: 0x064B, ar: 'تنوين فتح', en: 'Tanween fath'),
  (code: 0x064C, ar: 'تنوين ضم', en: 'Tanween damm'),
  (code: 0x064D, ar: 'تنوين كسر', en: 'Tanween kasr'),
  (code: 0x0651, ar: 'شدة', en: 'Shadda'),
];

/// [v] with the mark [code] at the cursor (a selection is replaced); no cursor = at the end.
TextEditingValue nahwInsertMark(TextEditingValue v, int code) {
  final mark = String.fromCharCode(code);
  final text = v.text;
  final sel = v.selection;
  final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
  final end = sel.isValid ? sel.end.clamp(start, text.length) : text.length;
  final next = text.replaceRange(start, end, mark);
  return TextEditingValue(text: next, selection: TextSelection.collapsed(offset: start + mark.length));
}

/// The mark drawn on a dotted circle (U+25CC), the usual way to show a haraka alone.
String nahwMarkGlyph(int code) => '${String.fromCharCode(0x25CC)}${String.fromCharCode(code)}';

class NahwHarakatRow extends StatelessWidget {
  const NahwHarakatRow({super.key, required this.controller, this.onChanged, this.keyPrefix = 'nahw.haraka'});

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  /// The buttons' keys are `<keyPrefix>.<code point in hex>` (tests).
  final String keyPrefix;

  void _put(int code) {
    controller.value = nahwInsertMark(controller.value, code);
    onChanged?.call(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // a tap here is "inside" the field: it keeps its focus, so the phone keyboard stays open
    return TextFieldTapRegion(
      child: Semantics(
        container: true,
        label: t('أزرار الحركات', 'Harakat buttons'),
        child: Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          for (final h in nahwHarakat)
            Tooltip(
              message: t(h.ar, h.en),
              child: Semantics(
                button: true,
                label: t('أضف ${h.ar}', 'Add ${h.en.toLowerCase()}'),
                excludeSemantics: true,
                child: Material(
                  color: c.inputBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    side: BorderSide(color: c.divider, width: AppBorder.hairline),
                  ),
                  child: InkWell(
                    key: ValueKey('$keyPrefix.${h.code.toRadixString(16)}'),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    onTap: () => _put(h.code),
                    child: SizedBox.square(
                      dimension: AppTouch.min,
                      child: Center(
                        child: Text(
                          nahwMarkGlyph(h.code),
                          textDirection: TextDirection.rtl,
                          style: AppType.section(context).copyWith(color: c.textDark, height: 1.2),
                        ),
                      ),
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

/// An Arabic text field with the harakat row under it.
class NahwHarakatField extends StatelessWidget {
  const NahwHarakatField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
    this.helper,
    this.fieldKey,
    this.keyPrefix = 'nahw.haraka',
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;
  final String keyPrefix;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppField(key: fieldKey, controller: controller, label: label, helper: helper, maxLines: maxLines, onChanged: onChanged),
      NahwHarakatRow(controller: controller, onChanged: onChanged, keyPrefix: keyPrefix),
    ]);
  }
}
