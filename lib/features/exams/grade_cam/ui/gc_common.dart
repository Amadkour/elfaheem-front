// Grade Cam screens: what every body shares. Plain values only (no providers, no camera, no API), so the layout
// harness can pump each body. Words come from the gc_* translation keys.
//   gcMark / gcCounterText      numbers in the person's digits; "12 covers, 10 clean, 2 need a look"
//   gcStatusLabel / gcStatusTone  one colour and one word per cover status
//   GcKeypad                     the big numeric keypad (one-hand use), with the ½ key only when half marks are on
//   GcCellEditor                 the cropped cell + what was read as tappable chips + the keypad + Confirm
//   GcCrop                       a cropped cell image, with a calm placeholder when there is none
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../grade_cam_rules.dart';
import '../grade_cam_session.dart' show GcCoverStatus, GcMode;

/// A mark in the person's digits: 7, 7.5, empty = a dash.
String gcMark(num? v) {
  if (v == null) return '—';
  final whole = v == v.roundToDouble();
  return appNumber(v, decimals: whole ? 0 : 1);
}

/// "12 covers, 10 clean, 2 need a look".
String gcCounterText(int total, int clean, int review) {
  final covers = countText(total,
      ar1: 'ورقة واحدة', ar2: 'ورقتان', arFew: '${appNumber(total)} أوراق', arMany: '${appNumber(total)} ورقة', en1: '1 cover', en: '${appNumber(total)} covers', ar0: 'لا أوراق', en0: 'no covers');
  final ok = 'gc_common_clean_clean'.tr.replaceAll('{clean}', '${appNumber(clean)}');
  final look = 'gc_common_review_need_a_look'.tr.replaceAll('{review}', '${appNumber(review)}');
  final sep = 'gc_camera_chrome_text'.tr;
  return review == 0 ? '$covers$sep$ok' : '$covers$sep$ok$sep$look';
}

String gcModeLabel(GcMode m) => m == GcMode.entry ? 'gc_entry_enter_grades'.tr : 'gc_entry_review_grades'.tr;

String gcStatusLabel(GcCoverStatus s) => switch (s) {
      GcCoverStatus.clean => 'gc_common_clean'.tr,
      GcCoverStatus.corrected => 'gc_common_corrected'.tr,
      GcCoverStatus.needsCorrection => 'gc_common_needs_correction'.tr,
      GcCoverStatus.coverError => 'gc_common_cover_error'.tr,
      GcCoverStatus.added => 'gc_common_added'.tr,
      GcCoverStatus.ignored => 'gc_common_ignored'.tr,
      GcCoverStatus.duplicate => 'gc_common_duplicate'.tr,
      GcCoverStatus.pending => 'gc_common_waiting'.tr,
    };

AppTone gcStatusTone(GcCoverStatus s) => switch (s) {
      GcCoverStatus.clean => AppTone.success,
      GcCoverStatus.corrected => AppTone.info,
      GcCoverStatus.needsCorrection => AppTone.warning,
      GcCoverStatus.coverError => AppTone.danger,
      GcCoverStatus.added => AppTone.brand,
      GcCoverStatus.ignored => AppTone.neutral,
      GcCoverStatus.duplicate => AppTone.warning,
      GcCoverStatus.pending => AppTone.gold,
    };

class GcStatusChip extends StatelessWidget {
  const GcStatusChip(this.status, {super.key});
  final GcCoverStatus status;

  @override
  Widget build(BuildContext context) => AppStatusBadge(
      label: gcStatusLabel(status), tone: gcStatusTone(status), dense: true, icon: status == GcCoverStatus.pending ? Icons.schedule_rounded : null);
}

/// The words for a cell: "السؤال ٣" / "التحريري" …
String gcCellLabel(GcCell c) => switch (c.field) {
      GcField.question => 'gc_common_question_index'.tr.replaceAll('{index}', '${appNumber(c.index + 1)}'),
      GcField.written => 'gc_camera_chrome_written'.tr,
      GcField.coursework => 'gc_camera_chrome_coursework'.tr,
      GcField.practical => 'gc_common_practical_oral'.tr,
      GcField.totalTable => 'gc_camera_chrome_total'.tr,
      GcField.totalBox => 'gc_common_total_box'.tr,
    };

String gcMarkLabel(GcMark m) => switch (m) {
      GcMark.written => 'gc_camera_chrome_written'.tr,
      GcMark.coursework => 'gc_camera_chrome_coursework'.tr,
      GcMark.total => 'gc_camera_chrome_total'.tr,
    };

/// A value from the audit log or the sheet edits, in the person's digits ("40", "7.5", a text kept as it is).
String gcValueText(Object? v) {
  if (v == null || '$v'.isEmpty) return '—';
  final n = v is num ? v : num.tryParse('$v');
  return n == null ? appDigits('$v') : gcMark(n);
}

/// The Arabic / English name of a stored field key: q3, written, coursework, total, practical; others unchanged.
String gcFieldName(String key) {
  final q = RegExp(r'^q(\d+)$').firstMatch(key);
  if (q != null) {
    final n = int.parse(q.group(1)!);
    return 'gc_common_question_n'.tr.replaceAll('{n}', '${appNumber(n)}');
  }
  return switch (key) {
    'written' => 'gc_camera_chrome_written'.tr,
    'coursework' => 'gc_camera_chrome_coursework'.tr,
    'total' || 'totalTable' => 'gc_camera_chrome_total'.tr,
    'totalBox' => 'gc_common_total_box'.tr,
    'practical' => 'gc_common_practical_oral'.tr,
    _ => key,
  };
}

/// A cropped cell image; [bytes] null = a quiet placeholder (the photo is not kept).
class GcCrop extends StatelessWidget {
  const GcCrop(this.bytes, {super.key, this.label});
  final Uint8List? bytes;
  final String? label;

  static const double _height = 72;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      image: true,
      label: label ?? 'gc_common_cell_image'.tr,
      child: Container(
        height: _height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: c.cardBg2,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: c.cardEdge, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: bytes == null || bytes!.isEmpty
            ? Icon(Icons.image_not_supported_outlined, color: c.textMedium, size: AppIconSize.lg)
            : Image.memory(bytes!, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: c.textMedium)),
      ),
    );
  }
}

/// The big numeric keypad. [text] is what has been typed; [onChanged] gets the new text. The ½ key (adds ".5") exists only
/// when [allowDot] (half marks).
class GcKeypad extends StatelessWidget {
  const GcKeypad({super.key, required this.text, required this.onChanged, this.allowDot = false, this.maxLength = 6});

  final String text;
  final ValueChanged<String> onChanged;
  final bool allowDot;
  final int maxLength;

  void _tap(String k) {
    if (k == '<') {
      onChanged(text.isEmpty ? text : text.substring(0, text.length - 1));
    } else if (k == '½') {
      // the only fraction a mark can have is a half
      if (!allowDot || text.contains('.')) return;
      onChanged('${text.isEmpty ? '0' : text}.5');
    } else if (text.length < maxLength) {
      onChanged('$text$k');
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', allowDot ? '½' : '', '0', '<'];
    return Directionality(
      // digits keep their order on a keypad in both languages
      textDirection: TextDirection.ltr,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var r = 0; r < 4; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.xs),
                Expanded(child: _Key(keys[r * 3 + i], onTap: _tap)),
              ],
            ]),
          ),
      ]),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.k, {required this.onTap});
  final String k;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    if (k.isEmpty) return const SizedBox(height: AppTouch.primary);
    final c = context.colors;
    final back = k == '<';
    final shown = k == '½' ? 'gc_common_half'.tr : appDigits(k);
    return Semantics(
      button: true,
      label: back ? 'gc_common_delete'.tr : shown,
      excludeSemantics: true,
      child: Material(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.control),
          onTap: () => onTap(k),
          child: SizedBox(
            height: AppTouch.primary,
            child: Center(child: back ? Icon(Icons.backspace_outlined, color: c.textDark) : Text(shown, style: (k == '½' ? AppType.section(context) : AppType.figureLarge(context)).copyWith(color: c.textDark))),
          ),
        ),
      ),
    );
  }
}

// ── a problem sheet that can be put away, and the bar that brings it back ────────────────────────────────────────

/// Set by the sheet's "Discard this scan" button: the sheet then closes with no answer, and the caller knows the
/// person chose to throw the scan away (as opposed to a back press / tap outside / swipe, which never do).
class GcDiscardRequest {
  bool requested = false;
}

/// [body] with a quiet secondary "Discard this scan" under it (only when [req] is given).
Widget gcDiscardable(BuildContext ctx, Widget body, GcDiscardRequest? req) {
  if (req == null) return body;
  return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Flexible(child: body),
    Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.sm),
      child: AppButton.secondary(
        key: const ValueKey('gc.discard'),
        label: 'gc_common_discard_this_scan'.tr,
        icon: Icons.delete_outline_rounded,
        expand: true,
        onPressed: () {
          req.requested = true;
          Navigator.pop(ctx);
        },
      ),
    ),
  ]);
}

/// "1 cover waiting for you": drawn while a problem sheet was put away and the cover is still held. Tap = reopen.
class GcWaitingBar extends StatelessWidget {
  const GcWaitingBar({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = 'gc_common_1_cover_waiting_for_you'.tr;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.warning,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          key: const ValueKey('gc.waiting'),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.pending_actions_rounded, size: AppIconSize.md, color: c.onHero),
                AppSpace.gapXs,
                Flexible(child: Text(label, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short, persistent line on the camera screen: the number reader cannot run on this device (no runtime for its CPU),
/// so every cover is typed by hand. Drawn over the dark preview, so on-hero colours.
class GcReaderNotice extends StatelessWidget {
  const GcReaderNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = 'gc_common_number_reading_isn_t_available'.tr;
    return Semantics(
      liveRegion: true,
      label: label,
      child: Container(
        key: const ValueKey('gc.readerUnavailable'),
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
        decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(AppRadius.card)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.edit_note_rounded, size: AppIconSize.md, color: c.onHero),
          AppSpace.gapXs,
          Flexible(child: Text(label, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
        ]),
      ),
    );
  }
}

/// A date and time with a comma between them (AppTime.dateTime uses a dot-like glyph that reads as a zero next to digits).
String gcDateTime(DateTime utc) => '${AppTime.date(utc)}${'gc_camera_chrome_text'.tr}${AppTime.time(utc)}';
