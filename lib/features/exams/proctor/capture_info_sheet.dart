// lib/features/exams/proctor/capture_info_sheet.dart
//
// «ما الذي نسجّله؟» / "What do we record?" (companion plan §3.6): the panel the capture pill opens during a sitting.
// Plain values only, so the layout harness pumps it: what is on and where it comes from ("this device" / "your
// phone"), the one-line promise, then one fact a row, all built from the server's [CaptureFacts]
// (`attempt.proctoring.capture`), never from fixed text. An older engine sends no `capture`: [CaptureFacts.unknown]
// speaks a generic text that promises nothing either way.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_overlays.dart' show PillSensor;
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show xw;
import 'package:flutter_education_app/features/live/companion/companion_words.dart' show captureExamLine;

/// The promise at the top of the panel: the §3.6 sentence when the server says no video and no sound are kept,
/// otherwise the facts' own paragraph (an unknown engine: the generic text).
String captureInfoLine(CaptureFacts facts) {
  if (!facts.known || facts.videoStored || facts.audioStored) return facts.message();
  return captureExamLine(photos: facts.photos);
}

/// A sensor's row word: on / stopped / reconnecting.
String _sensorState(PillSensor s, {required bool camera}) => switch (s) {
      PillSensor.on || PillSensor.limited => camera ? t('الكاميرا تعمل', 'Camera on') : t('الميكروفون يعمل', 'Microphone on'),
      PillSensor.starting => camera ? t('جارٍ تشغيل الكاميرا…', 'Starting the camera…') : t('جارٍ تشغيل الميكروفون…', 'Starting the microphone…'),
      PillSensor.reconnecting => t('جارٍ إعادة الاتصال', 'Reconnecting'),
      PillSensor.lost => camera ? t('الكاميرا متوقفة', 'Camera stopped') : t('الميكروفون متوقف', 'Microphone stopped'),
    };

class CaptureInfoSheet extends StatelessWidget {
  const CaptureInfoSheet({super.key, required this.facts, this.camera, this.mic, this.cameraFromPhone = false, this.micFromPhone = false, this.onSelfView});
  final CaptureFacts facts;

  /// Shows the student's own picture on the paper again (null: it shows, or there is none).
  final VoidCallback? onSelfView;

  /// Null: the sitting does not use it (no row).
  final PillSensor? camera;
  final PillSensor? mic;
  final bool cameraFromPhone;
  final bool micFromPhone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = captureInfoLine(facts);
    final cam = camera, mc = mic;
    return AppSheetContent(
      title: captureInfoTitle(),
      icon: Icons.privacy_tip_outlined,
      footer: AppButton.primary(
        key: const ValueKey('capture_info.close'),
        label: t('حسنًا', 'OK'),
        expand: true,
        onPressed: () async => Navigator.of(context).maybePop(),
      ),
      children: [
        if (cam != null)
          _SensorRow(
            rowKey: const ValueKey('capture_info.camera'),
            icon: cam == PillSensor.lost ? Icons.videocam_off_rounded : Icons.videocam_rounded,
            on: cam == PillSensor.on || cam == PillSensor.limited,
            text: _sensorState(cam, camera: true),
            source: captureSourceWord(phone: cameraFromPhone),
          ),
        if (cam != null && mc != null) AppSpace.gapXs,
        if (mc != null)
          _SensorRow(
            rowKey: const ValueKey('capture_info.mic'),
            icon: mc == PillSensor.lost ? Icons.mic_off_rounded : Icons.mic_rounded,
            on: mc == PillSensor.on || mc == PillSensor.limited,
            text: _sensorState(mc, camera: false),
            source: captureSourceWord(phone: micFromPhone),
          ),
        if (onSelfView != null) ...[
          AppSpace.gapXs,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(
                key: const ValueKey('capture_info.self_view'),
                label: xw('xw_p8_show_me'),
                onPressed: () {
                  Navigator.of(context).pop();
                  onSelfView!();
                }),
          ),
        ],
        if (cam != null || mc != null) AppSpace.gapMd,
        Text(line, key: const ValueKey('capture_info.line'), style: AppType.body(context).copyWith(height: 1.6)),
        if (facts.known && line != facts.message()) ...[
          AppSpace.gapXs,
          Text(facts.message(), style: AppType.meta(context).copyWith(color: c.textMedium, height: 1.5)),
        ],
        AppSpace.gapMd,
        for (final r in facts.rows())
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(r.label, style: AppType.meta(context).copyWith(color: c.textMedium))),
              const SizedBox(width: AppSpace.sm),
              Flexible(child: Text(r.value, textAlign: TextAlign.end, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
            ]),
          ),
      ],
    );
  }
}

class _SensorRow extends StatelessWidget {
  const _SensorRow({required this.rowKey, required this.icon, required this.on, required this.text, required this.source});
  final Key rowKey;
  final IconData icon;
  final bool on;
  final String text;
  final String source;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(key: rowKey, children: [
      Icon(icon, size: AppIconSize.md, color: on ? c.kit.ok.ink : c.textMedium),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Text.rich(TextSpan(children: [
          TextSpan(text: text, style: AppType.bodyStrong(context)),
          TextSpan(text: ' · $source', style: AppType.meta(context).copyWith(color: c.textMedium)),
        ])),
      ),
    ]);
  }
}

/// Opens the panel over the sitting.
Future<void> showCaptureInfoSheet(BuildContext context,
        {required CaptureFacts facts, PillSensor? camera, PillSensor? mic, bool cameraFromPhone = false, bool micFromPhone = false, VoidCallback? onSelfView}) =>
    showAppSheet<void>(
        context,
        (_) => CaptureInfoSheet(facts: facts, camera: camera, mic: mic, cameraFromPhone: cameraFromPhone, micFromPhone: micFromPhone, onSelfView: onSelfView));
