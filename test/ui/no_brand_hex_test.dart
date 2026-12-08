// No brand colour may be a literal outside the theme / token files (a sister product recolours from ONE folder,
// lib/config/theme/). Pure black / white / transparent at any alpha are not brand colours and are ignored. A file that
// holds real colour CONTENT (paper and file templates, pens and pickers, third-party brands, artwork) is listed in
// [_allowed] with the reason; a new literal anywhere else fails here, and a brand colour fails even in a listed file.
import 'dart:io';

import 'package:flutter_education_app/config/theme/app_theme.dart';
import 'package:flutter_education_app/config/theme/kit_palette_defaults.dart';
import 'package:flutter_test/flutter_test.dart';

/// The one place brand colours live.
const _theme = 'lib/config/theme/';

const _allowed = <String, String>{
  // pickers: the colours a person chooses for their own picture, page or organization theme
  'lib/features/admin/admin_theme_page.dart': 'the super admin colour-picker swatches',
  'lib/design/studio/studio_props.dart': 'studio swatches for text and shapes on a page',
  'lib/design/app_image_background.dart': 'backdrop swatches for a PICTURE, the rainbow of the custom tile, the checkerboard',
  'lib/features/records/studio_panels.dart': 'text swatches burned into a recording',
  // documents: printed pages and files, the same in every theme
  'lib/design/export_hub/export_designer.dart': 'the printed page: its ink, its edge and its fill swatches',
  'lib/design/export_hub/export_sheet_studio.dart': 'zebra swatches of an Excel file',
  'lib/design/export_hub/export_flow_parts.dart': 'Excel / Word / PDF brands, the spreadsheet preview and its swatches',
  'lib/design/export_hub/export_hub.dart': 'Excel / Word / PDF brands',
  'lib/design/export_layout/layout_canvas.dart': 'the designed page: default ink and border of an element',
  'lib/design/export_layout/layout_element_view.dart': 'the designed page: default ink, border and image placeholder',
  'lib/design/export_layout/layout_start.dart': 'miniatures of a printed page',
  'lib/design/export_layout/layout_steps.dart': 'the printed table preview',
  'lib/design/studio/studio_canvas.dart': 'the grid on the paper',
  'lib/design/studio/studio_model.dart': 'default ink on the paper',
  'lib/features/certificates/designer/cert_canvas_item.dart': 'image and photo placeholders on the certificate',
  'lib/features/certificates/designer/certificate_designer_screen.dart': 'the dark certificate paper',
  'lib/features/exams/exam_paper_sheet.dart': 'miniatures of the printed exam paper',
  'lib/features/exams/hub/deliver/deliver_logic.dart': 'the printed exam page',
  'lib/features/exams/hub/deliver/paper_page_replay.dart': 'replays the colours of a PDF page',
  'lib/features/org/org_reports/report_page.dart': 'the printed report page',
  // pens and drawing content
  'lib/features/notebook/notebook_board.dart': 'the default pen',
  'lib/features/live/room/whiteboard/board_controller.dart': 'the default pen',
  'lib/features/live/room/whiteboard/board_painter.dart': 'board papers and pen colours',
  'lib/features/live/room/annotation/annotation_controller.dart': 'the default annotation pen',
  'lib/features/live/room/annotation/annot_rec_frames.dart': 'the laser dot drawn into a recording',
  'lib/features/live/room/annotation/live_presence.dart': 'one colour per person drawing, the same on every device and in the recording',
  'lib/features/live/room/annotation/presence_tags.dart': 'compares with the tag ink of live_presence.dart',
  'lib/features/live/room/room.dart': 'sticky-note papers',
  // third-party brands
  'lib/features/auth/google_auth_flow.dart': 'the Google logo',
  'lib/features/auth/verify_way.dart': 'Telegram and WhatsApp',
  'lib/features/payments/enrollment/enrollment_screen.dart': 'card networks (mada, Visa, Mastercard, Amex)',
  'lib/features/sessions/material/components/material_file_style.dart': 'Word / Excel / PowerPoint / Python file types',
  // artwork
  'lib/features/home/student/home_sections.dart': 'the brown shadows of the books on the wooden shelf',
};

final _patterns = <RegExp>[
  RegExp(r'Color\(0x(?![0-9A-Fa-f]{2}(?:000000|FFFFFF|ffffff)\))[0-9A-Fa-f]{8}\)'),
  RegExp(r'\b0xFF(?!000000\b|FFFFFF\b|ffffff\b)[0-9A-Fa-f]{6}\b'),
  RegExp(r'Color\.fromRGBO\((?!\s*0\s*,\s*0\s*,\s*0\b|\s*255\s*,\s*255\s*,\s*255\b)'),
  RegExp(r'Color\.fromARGB\('),
  RegExp(r'\bColors\.(?!white|black|transparent)[a-z]'),
];

Iterable<(String, List<String>)> _sources() sync* {
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    final p = f.path.replaceAll(String.fromCharCode(92), '/');
    if (p.endsWith('.dart') && !p.startsWith(_theme)) yield (p, f.readAsLinesSync());
  }
}

List<String> _hits(String path, List<String> lines, Iterable<RegExp> patterns) => [
      for (var i = 0; i < lines.length; i++)
        if (!lines[i].trimLeft().startsWith('//') && patterns.any((r) => r.hasMatch(lines[i]))) '$path:${i + 1}: ${lines[i].trim()}',
    ];

void main() {
  test('no colour literal outside the theme / listed content files, and every listed file still needs it', () {
    final bad = <String>[], used = <String>{};
    for (final (p, lines) in _sources()) {
      final hits = _hits(p, lines, _patterns);
      if (!_allowed.containsKey(p)) {
        bad.addAll(hits);
      } else if (hits.isNotEmpty) {
        used.add(p);
      }
    }
    expect(bad, isEmpty, reason: 'use context.colors / context.colors.kit, or list the file in _allowed with a reason');
    expect(_allowed.keys.where((k) => !used.contains(k)), isEmpty, reason: 'stale _allowed entries');
  });

  test('a brand colour is never retyped, not even as a hex string or in a listed file', () {
    String rgb(int argb) => (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    final brand = <String>{
      for (final v in kKitPaletteDefaults.brand.toJson().values)
        if (v is String) v.substring(v.length - 6).toUpperCase(),
      for (final c in const [AppTheme.primary, AppTheme.primaryDark, AppTheme.accent2, AppTheme.darkBackground, AppTheme.splashPage]) rgb(c.toARGB32()),
    }..removeAll(const {'FFFFFF', '000000'});
    final pattern = RegExp('(?:0x[0-9A-Fa-f]{2}|[\'"#])(?:${brand.join('|')})\\b', caseSensitive: false);
    final bad = [for (final (p, lines) in _sources()) ..._hits(p, lines, [pattern])];
    expect(bad, isEmpty, reason: 'use context.colors, or AppTheme.primaryHex where a file stores a hex');
  });

  test('AppTheme.primaryHex is AppTheme.primary, and the native splash wears the splash colours', () {
    expect(int.parse('FF${AppTheme.primaryHex}', radix: 16), AppTheme.primary.toARGB32());
    final pubspec = File('pubspec.yaml').readAsStringSync();
    String hex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    expect(pubspec, contains('color: "${hex(AppTheme.splashPage.toARGB32())}"'));
    expect(pubspec, contains('color_dark: "${hex(AppTheme.darkBackground.toARGB32())}"'));
  });
}
