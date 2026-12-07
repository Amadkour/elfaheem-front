// lib/features/live/room/widgets/live_teacher_ended.dart
//
// What the teacher sees when a course class ends (Tea1Live screen=ended): "انتهى البث، الله يعطيك العافية", the
// class line, a paper card with how long it ran / who came / guests, the recording that is getting ready, the note
// that attendance was taken, and "ارجع للدورة". Plain values only (the golden and test/ui/t1_live_layout_test.dart
// pump it alone).
//
// RoomPage records a [LiveEndSummary] in [LiveEndHandoff] when the teacher ends a course class; PreJoinPage, which
// stays under the full-screen room, shows this page in its place once the room closes (live_room_host.dart's
// `closed`). Nothing else changes in the end flow (recorder drain, onEnd call, companion shutdown).
//
// Teacher motion: M10 (the card rises); no loop.
library;

import 'dart:developer' show log;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiClient;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/room/widgets/live_room_frame.dart' show LiveNightPage;

/// What the page needs from a finished class.
class LiveEndSummary {
  const LiveEndSummary({
    required this.title,
    required this.duration,
    required this.attended,
    this.guests = 0,
    this.recorded = false,
    this.recordingProgress,
    this.recordingReady = false,
    this.sessionId,
    this.subtitle,
  });

  /// The lesson ("المتتابعات الهندسية").
  final String title;

  /// The class line ("الرياضيات ٣ ثانوي، مجموعة أ"); null shows the lesson only.
  final String? subtitle;
  final Duration duration;

  /// Students who came (the roster's present count); guests are counted apart.
  final int attended;
  final int guests;

  /// A recording was made on this device and is being finished in the background.
  final bool recorded;

  /// How far the recording is (0..1); null (not known) shows the row without the bar.
  final double? recordingProgress;

  /// The recording is on the course page already.
  final bool recordingReady;

  /// The class, to ask how its recording is doing.
  final int? sessionId;

  LiveEndSummary withRecording({double? progress, bool ready = false}) => LiveEndSummary(
        title: title,
        subtitle: subtitle,
        duration: duration,
        attended: attended,
        guests: guests,
        recorded: recorded,
        recordingProgress: progress,
        recordingReady: ready,
        sessionId: sessionId,
      );
}

/// The one hand-off between the room (which ends the class) and the pre-join page (which shows the summary).
class LiveEndHandoff {
  LiveEndHandoff._();

  static LiveEndSummary? _pending;

  static void put(LiveEndSummary s) => _pending = s;

  /// The summary of the class that just ended, once.
  static LiveEndSummary? take() {
    final s = _pending;
    _pending = null;
    return s;
  }
}

/// "٥٠ د" / "١ س ٠٥ د": [d] for the stat tile, in the app's digits.
String liveDurationText(Duration d) {
  final m = d.inMinutes;
  final text = m >= 60
      ? 'lr_duration_hm'.tr.replaceAll('{h}', '${m ~/ 60}').replaceAll('{m}', '${m % 60}')
      : 'lr_duration_m'.tr.replaceAll('{m}', '${m < 1 ? 1 : m}');
  // a number and its unit stand apart in Arabic ("٥٠ د")
  return AppConfig.lang == 'ar' ? appDigits(text.replaceAllMapped(RegExp(r'(\d)(?=[^\d\s])'), (m) => '${m[1]} ')) : text;
}

/// The card and its icon (`.lv-sum`, `.k-bar`).
const double _kEndedWidth = 560;
const double _kEndedBar = 8;

class TeacherEndedView extends StatelessWidget {
  const TeacherEndedView({
    super.key,
    required this.summary,
    required this.onBack,
    this.onAddMaterials,
  });

  final LiveEndSummary summary;

  /// "ارجع للدورة".
  final VoidCallback onBack;

  /// "أضف مواد للحصة"; null hides it.
  final VoidCallback? onAddMaterials;

  @override
  Widget build(BuildContext context) => LiveNightPage(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.ml, vertical: AppSpace.xl),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: (box.maxHeight - AppSpace.xl * 2).clamp(0, double.infinity)),
                  child: Center(
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: _kEndedWidth), child: _body(context)),
                  ),
                ),
              ),
            ),
          ),
      );

  Widget _body(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final s = summary;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final line = [s.title, if ((s.subtitle ?? '').trim().isNotEmpty) s.subtitle!.trim()].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: AppDashSize.ring,
            height: AppDashSize.ring,
            decoration: BoxDecoration(
              color: c.heroGlass,
              borderRadius: BorderRadius.circular(AppRadius.block),
            ),
            child: Icon(Icons.check_rounded, size: AppIconSize.hero, color: c.onHero),
          ),
        ),
        const SizedBox(height: AppSpace.ml),
        Semantics(
          header: true,
          child: Text(
            't1_lv_end_title'.tr,
            textAlign: TextAlign.center,
            style: (phone ? AppType.headline(context) : AppType.display(context)).copyWith(color: c.onHero),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          line,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppType.body(context).copyWith(color: c.onHeroMuted),
        ),
        const SizedBox(height: AppSpace.ml),
        AppReveal(
          index: 0,
          group: 'live_end',
          rise: AppSpace.xs,
          child: Container(
            padding: EdgeInsets.all(phone ? AppSpace.ml : AppSpace.lg),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.hero),
              boxShadow: AppShadow.card(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Stats(summary: s),
                if (s.recorded) ...[
                  const SizedBox(height: AppSpace.md),
                  _RecordingRow(progress: s.recordingProgress, ready: s.recordingReady),
                ],
                const SizedBox(height: AppSpace.md),
                Container(
                  key: const ValueKey('live_end.attendance'),
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.fact_check_outlined, size: AppIconSize.md, color: set.ink),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(
                          appDigits('t1_lv_end_att'.tr.replaceAll('{n}', '${s.attended}')),
                          style: AppType.meta(context).copyWith(color: set.ink, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                // "Back to the course" fills the start, "Add materials" beside it (Tea1Live ended); one under the other
                // when the card is narrow
                LayoutBuilder(builder: (context, box) {
                  final back = AppButton.primary(
                    key: const ValueKey('live_end.back'),
                    label: 't1_lv_end_back'.tr,
                    expand: true,
                    onPressed: onBack,
                  );
                  if (onAddMaterials == null) return back;
                  final more = AppButton.secondary(
                    key: const ValueKey('live_end.materials'),
                    label: 't1_lv_end_materials'.tr,
                    icon: phone ? null : Icons.attach_file_rounded,
                    expand: true,
                    onPressed: onAddMaterials,
                  );
                  if (box.maxWidth < AppWidth.form.max * .5 || MediaQuery.textScalerOf(context).scale(1) > 1.1) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      back,
                      const SizedBox(height: AppSpace.sm),
                      more,
                    ]);
                  }
                  return Row(children: [
                    Expanded(child: back),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: more),
                  ]);
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.summary});

  final LiveEndSummary summary;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (liveDurationText(summary.duration), 't1_lv_end_len'.tr),
      (appDigits('${summary.attended}'), 't1_lv_end_came'.tr),
      (appDigits('${summary.guests}'), 't1_lv_end_guests'.tr),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, t) in tiles.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpace.sm),
            Expanded(child: _StatTile(value: t.$1, label: t.$2)),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});

  final String value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: AppType.headline(context).copyWith(color: c.textDark)),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
      ),
    );
  }
}

class _RecordingRow extends StatelessWidget {
  const _RecordingRow({this.progress, this.ready = false});

  final double? progress;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final p = progress?.clamp(0.0, 1.0);
    return Row(
      key: const ValueKey('live_end.recording'),
      children: [
        Container(
          width: AppDashSize.ringSm,
          height: AppDashSize.ringSm,
          decoration: BoxDecoration(color: c.kit.live.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Icon(Icons.circle_outlined, size: AppIconSize.sm, color: c.kit.live.ink),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(child: Text(ready ? t('التسجيل جاهز', 'The recording is ready') : 't1_lv_end_rec'.tr, style: AppType.row(context).copyWith(color: c.textDark))),
                if (p != null) Text(appPercent(p * 100), style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
              if (p != null) ...[
                const SizedBox(height: AppSpace.xxs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(value: p, minHeight: _kEndedBar, backgroundColor: c.kit.track, color: set.a),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The page itself: [TeacherEndedView] with "ارجع للدورة" popping it (back to where the teacher came from).
class TeacherEndedPage extends StatefulWidget {
  const TeacherEndedPage({super.key, required this.summary});

  final LiveEndSummary summary;

  @override
  State<TeacherEndedPage> createState() => _TeacherEndedPageState();
}

class _TeacherEndedPageState extends State<TeacherEndedPage> {
  late LiveEndSummary _summary = widget.summary;
  EventOrPoll? _watch;

  @override
  void initState() {
    super.initState();
    if (_summary.recorded && _summary.sessionId != null) {
      _watch = EventOrPoll(poll: _readRecording, every: const Duration(seconds: 15))..start(pollNow: true);
    }
  }

  /// `recording_status` and, where the server sends it, `progress` (0..100).
  Future<void> _readRecording() async {
    try {
      final r = await ApiClient.instance.get('/api/v1/live-sessions/${_summary.sessionId}/recording-assembly-status');
      if (!mounted || r is! Map) return;
      final status = '${r['recording_status'] ?? ''}';
      final p = r['progress'];
      final ready = status == 'uploaded';
      if (ready || status == 'failed') _watch?.stop();
      setState(() => _summary = _summary.withRecording(progress: ready ? 1 : (p is num ? p / 100 : null), ready: ready));
    } catch (e) {
      // the row stays as it is: the recording goes on without this page
      log('live ended: recording status: $e');
    }
  }

  @override
  void dispose() {
    _watch?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const ValueKey('live_ended'),
        backgroundColor: context.colors.kit.deep,
        body: TeacherEndedView(summary: _summary, onBack: () => Navigator.of(context).maybePop()),
      );
}
