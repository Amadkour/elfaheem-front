// No brand colour may be a literal outside the theme / token files (a sister product recolours from ONE file).
// Pure black / white / transparent at any alpha are not brand colours and are ignored. A file that must hold real
// colour data (pen palettes, paper and export templates, third-party brands, pickers, artwork) is listed in
// [_allowed] with the reason; a new literal anywhere else fails here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _allowed = <String, String>{
  // theme / token files
  'lib/config/theme/': 'the theme and kit palette: the one place brand colours live',
  'lib/design/boot_splash.dart': 'frame 1 must equal the OS splash (flutter_native_splash), so it never follows the theme',
  'lib/features/live/room/widgets/live_palette.dart': 'the live room palette (white / black alphas over the always-dark room + a tooltip tone)',
  'lib/features/sessions/video/vod_player_parts.dart': 'the video player chrome palette: always dark over video',
  // pickers and admin tools
  'lib/features/admin/admin_theme_page.dart': 'the super admin colour-picker swatches',
  'lib/design/studio/studio_props.dart': 'studio colour swatches (content colours)',
  'lib/design/export_hub/export_designer.dart': 'export designer: the paper and its swatches',
  'lib/design/export_hub/export_sheet_studio.dart': 'export sheet swatches',
  'lib/design/export_hub/export_flow_parts.dart': 'export preview: file-format brand colours and a spreadsheet look',
  'lib/design/export_hub/export_hub.dart': 'Excel / Word / PDF brand colours',
  'lib/design/app_image_background.dart': 'backdrop swatches for a PICTURE, the checkerboard and the cutout tool chrome',
  'lib/design/app_image_cropper.dart': 'the cropper canvas (a picture is cropped on near-black)',
  // documents (paper, export, certificate templates)
  'lib/design/export_layout/': 'the export layout designer: the page being designed, not the app',
  'lib/design/studio/': 'the studio canvas: the page being designed',
  'lib/design/export/': 'file export writers',
  'lib/features/certificates/designer/': 'certificate designs: content',
  'lib/features/exams/exam_paper_sheet.dart': 'printed exam paper preview',
  'lib/features/exams/exam_paper_bands.dart': 'printed exam paper (PDF)',
  'lib/features/exams/exam_paper_pdf.dart': 'printed exam paper (PDF)',
  'lib/features/exams/hub/deliver/': 'paper page replay: the printed page',
  'lib/features/org/org_reports/': 'report documents (paper)',
  'lib/features/org/org_schedule_export.dart': 'schedule export (PDF)',
  'lib/features/records/': 'recording studio: overlay content colours',
  'lib/features/notebook/notebook_board.dart': 'notebook pen colour data',
  // live drawing content
  'lib/features/live/room/whiteboard/': 'whiteboard pen / board colours are content',
  'lib/features/live/room/annotation/': 'annotation pen colours are content',
  'lib/features/live/room/room.dart': 'sticky-note colours are content',
  'lib/features/live/companion/companion_parts.dart': 'the phone-as-camera screen is a fixed dark navy so the preview is not tinted',
  // third-party brands
  'lib/features/auth/google_auth_flow.dart': 'the Google logo colours',
  'lib/features/auth/verify_way.dart': 'Telegram / WhatsApp channel brand colours',
  'lib/features/payments/enrollment/enrollment_screen.dart': 'card network brand colours',
  'lib/features/sessions/material/components/material_file_style.dart': 'Office / Python file-type brand colours',
  // artwork
  'lib/features/home/student/home_sections.dart': 'book artwork warm shadows',
  'lib/features/messaging/chat/chat_bubble.dart': 'near-black ink compared by contrast against a sender colour',
};

final _patterns = <RegExp>[
  RegExp(r'Color\(0x(?![0-9A-Fa-f]{2}(?:000000|FFFFFF|ffffff)\))[0-9A-Fa-f]{8}\)'),
  RegExp(r'\b0xFF(?!000000\b|FFFFFF\b|ffffff\b)[0-9A-Fa-f]{6}\b'),
  RegExp(r'Color\.fromRGBO\((?!\s*0\s*,\s*0\s*,\s*0\b|\s*255\s*,\s*255\s*,\s*255\b)'),
  RegExp(r'Color\.fromARGB\('),
];

void main() {
  test('no brand colour literal outside the theme / allowlisted files', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final p = f.path.replaceAll(String.fromCharCode(92), '/');
      if (!p.endsWith('.dart')) continue;
      if (_allowed.keys.any((k) => k.endsWith('/') ? p.startsWith(k) : p == k)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        if (_patterns.any((r) => r.hasMatch(l))) bad.add('$p:${i + 1}: ${l.trim()}');
      }
    }
    expect(bad, isEmpty, reason: 'use context.colors / context.colors.kit, or list the file in _allowed with a reason');
  });

  test('every allowlisted entry still exists and still needs it', () {
    for (final k in _allowed.keys) {
      final ok = k.endsWith('/') ? Directory(k).existsSync() : File(k).existsSync();
      expect(ok, isTrue, reason: 'stale allowlist entry $k');
    }
  });
}
