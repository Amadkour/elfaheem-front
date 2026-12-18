// The teacher's proctoring report, drawn from plain values (PROCTOR_PLAN B9): the attempts list with its filters, one
// attempt's summary, frozen settings, actions and timeline, and the reason sheet the two actions share. The screens
// in proctor_report_screen.dart load the data and hand it here, so the layout harness can pump every state.
// A row's evidence photo is `ProctorPhotoThumb` (plain bytes: loading, failed or the picture); the screen fetches the
// bytes through the authenticated engine route, never a public URL.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show roundName;
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaBadge;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart' show ProctorConsequence;
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';

String proctorStudentName(Map<int, String> names, int id) => names[id] ?? t('طالب #$id', 'Student #$id');

/// The three filters, as chips with their counts.
class ProctorFilterBar extends StatelessWidget {
  const ProctorFilterBar({super.key, required this.items, required this.filter, required this.onFilter});
  final List<ProctorAttemptItem> items;
  final ProctorFilter filter;
  final ValueChanged<ProctorFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    String label(ProctorFilter f) => switch (f) {
          ProctorFilter.all => t('الكل', 'All'),
          ProctorFilter.locked => t('المقفلة', 'Locked'),
          ProctorFilter.flagged => t('المعلَّمة', 'Flagged'),
        };
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final f in ProctorFilter.values)
        AppChip(
          key: ValueKey('proctor.filter.${f.name}'),
          label: label(f),
          selected: filter == f,
          count: filterProctorAttempts(items, f).length,
          onTap: () => onFilter(f),
        ),
    ]);
  }
}

/// One attempt in the list.
class ProctorAttemptCard extends StatelessWidget {
  const ProctorAttemptCard({super.key, required this.item, required this.name, required this.onTap, this.showRound = false});
  final ProctorAttemptItem item;
  final bool showRound;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reason = item.locked ? proctorTeacherLockReason(item.lockReason) : null;
    final co = item.companion;
    return AppCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
          AppSpace.gapSm,
          Icon(Icons.chevron_right_rounded, color: c.textMedium),
        ]),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (item.locked) TeaBadge(t('مقفل', 'Locked'), color: c.danger, icon: Icons.lock_rounded),
          if (item.needsReview) TeaBadge(t('للمراجعة', 'To review'), color: c.warning, icon: Icons.flag_rounded),
          TeaBadge(appDigits(t('مؤشر الخطورة ${item.riskScore}', 'Risk ${item.riskScore}')), color: item.riskScore > 0 ? c.warning : c.textMedium),
          if (item.attemptNo > 1) TeaBadge(appDigits(t('المحاولة ${item.attemptNo}', 'Attempt ${item.attemptNo}')), color: c.textMedium),
          if (showRound) TeaBadge(roundName(item.roundNo), key: ValueKey('proctor.round.${item.attemptId}'), color: c.textMedium, icon: Icons.groups_rounded),
          if (co != null && co.used) TeaBadge(proctorCompanionBadgeText(co), color: c.textMedium, icon: Icons.phone_android_rounded),
        ]),
        if (reason != null) ...[
          AppSpace.gapXs,
          Text(reason, style: AppType.body(context).copyWith(color: c.textMedium)),
        ],
        if (item.locked && item.lockedMinute != null) ...[
          AppSpace.gapXs,
          Text(appDigits(t('انقفل عند الدقيقة ${item.lockedMinute} من الاختبار، ويكمّل منها أول ما تفتحه', 'Locked at minute ${item.lockedMinute} of the exam; it goes on from there when unlocked')),
              style: AppType.body(context).copyWith(color: c.danger)),
        ],
        AppSpace.gapXs,
        Text(
          appDigits('${proctorEventsText(item.eventCount)} • ${proctorPhotosText(item.photos)}'),
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
      ]),
    );
  }
}

/// The list page's body: filters, then cards riskiest first (or an empty state).
class ProctorAttemptsBody extends StatelessWidget {
  const ProctorAttemptsBody({super.key, required this.items, required this.names, required this.filter, required this.onFilter, required this.onOpen, this.showRound = false});

  /// The exam has more than one round: every row says its round.
  final bool showRound;
  final List<ProctorAttemptItem> items;
  final Map<int, String> names;
  final ProctorFilter filter;
  final ValueChanged<ProctorFilter> onFilter;
  final ValueChanged<ProctorAttemptItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final shown = filterProctorAttempts(items, filter);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ProctorFilterBar(items: items, filter: filter, onFilter: onFilter),
      AppSpace.gapMd,
      if (shown.isEmpty)
        AppEmpty(
          icon: Icons.verified_user_outlined,
          title: items.isEmpty ? t('ما فيه محاولات مراقَبة للحين', 'No supervised attempts yet') : t('ما فيه شي في هالتصنيف', 'Nothing in this filter'),
        )
      else
        for (final i in shown) ProctorAttemptCard(key: ValueKey('proctor.attempt.${i.attemptId}'), item: i, name: proctorStudentName(names, i.studentId), showRound: showRound, onTap: () => onOpen(i)),
    ]);
  }
}

/// The settings the attempt started under, in a few plain lines.
List<String> proctorSettingsLines(ProctorOptions o) {
  String once(ProctorConsequence cs) => proctorConsequenceName(cs);
  return [
    proctorPresetName(o.preset),
    if (o.deviceCheck) t('فحص الجهاز قبل البدء', 'Device check before starting'),
    if (o.cameraRequired) t('الكاميرا مطلوبة', 'Camera required'),
    if (o.micRequired) t('الميكروفون مطلوب', 'Microphone required'),
    if (o.fullscreen) t('ملء الشاشة', 'Full screen'),
    if (o.leave.enabled) appDigits(t('مهلة الخروج ${o.leave.seconds} ثانية، والنتيجة: ${once(o.leave.consequence)}', 'Leave grace ${o.leave.seconds} s, then: ${once(o.leave.consequence)}')),
    if (o.look.enabled) appDigits(t('كشف الالتفات: حتى ${o.look.max} تنبيهات، والنتيجة: ${once(o.look.consequence)}', 'Look-away detection: up to ${o.look.max} warnings, then: ${once(o.look.consequence)}')),
    if (o.audio.enabled) t('كشف الصوت', 'Voice detection'),
    if (o.evidence.photos) appDigits(t('صور الأدلة حتى ${o.evidence.maxPhotos}', 'Evidence photos up to ${o.evidence.maxPhotos}')),
  ];
}

/// One attempt: who, the state, the counts, the frozen settings, the two actions, the timeline.
class ProctorReportBody extends StatelessWidget {
  const ProctorReportBody({
    super.key,
    required this.report,
    required this.studentName,
    this.busy = false,
    this.onUnlock,
    this.onRetry,
    this.photo,
  });
  final ProctorReport report;
  final String studentName;
  final bool busy;
  final VoidCallback? onUnlock, onRetry;

  /// Builds the picture of a row's photo (C5); null draws the placeholder.
  final Widget Function(ProctorTimelineRow row)? photo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reason = report.locked ? proctorTeacherLockReason(report.lockReason) : null;
    final settings = proctorSettingsLines(report.options);
    final kinds = report.kindCounts;
    final co = report.companion;
    final lossText = co == null ? '' : proctorCompanionLossText(co.drops, report.companionLostSeconds, co.handoffs);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(studentName, style: AppType.bodyStrong(context)),
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            TeaBadge(proctorStateLabel(report.state), color: report.locked ? c.danger : c.textMedium, icon: report.locked ? Icons.lock_rounded : null),
            if (report.needsReview) TeaBadge(t('للمراجعة', 'To review'), color: c.warning, icon: Icons.flag_rounded),
            TeaBadge(appDigits(t('مؤشر الخطورة ${report.riskScore}', 'Risk ${report.riskScore}')), color: report.riskScore > 0 ? c.warning : c.textMedium),
            if (co != null && co.used) TeaBadge(proctorCompanionBadgeText(co), color: c.textMedium, icon: Icons.phone_android_rounded),
          ]),
          if (reason != null) ...[
            AppSpace.gapSm,
            Text(reason, style: AppType.body(context)),
          ],
          if (lossText.isNotEmpty) ...[
            AppSpace.gapXs,
            Text(lossText, style: AppType.body(context).copyWith(color: c.textMedium)),
          ],
          if (kinds.isNotEmpty) ...[
            AppSpace.gapSm,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final e in kinds.entries) TeaBadge(appDigits('${proctorEventLabel(e.key)} • ${e.value}'), color: c.textMedium, icon: proctorKindIcon(e.key)),
            ]),
          ],
          AppSpace.gapMd,
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            if (report.locked)
              AppButton.primary(key: const ValueKey('proctor.unlock'), label: t('افتح له الاختبار', 'Unlock the exam for them'), icon: Icons.lock_open_rounded, busy: busy, onPressed: onUnlock == null ? null : () async => onUnlock!()),
            AppButton.ghost(key: const ValueKey('proctor.retry'), label: t('اسمح بمحاولة ثانية', 'Allow another attempt'), icon: Icons.replay_rounded, onPressed: busy || onRetry == null ? null : () async => onRetry!()),
          ]),
        ]),
      ),
      AppSpace.gapMd,
      AppCard(
        title: t('إعدادات المراقبة وقت البدء', 'Settings when it started'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          for (final s in settings)
            Padding(padding: const EdgeInsets.only(bottom: AppSpace.xxs), child: Text(s, style: AppType.body(context))),
        ]),
      ),
      AppSpace.gapMd,
      AppCard(
        title: t('الأحداث بالترتيب', 'Timeline'),
        child: report.rows.isEmpty
            ? Text(t('ما انسجّل أي حدث', 'No events were recorded'), style: AppType.body(context).copyWith(color: c.textMedium))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                for (final r in report.rows) ProctorTimelineTile(key: ValueKey('proctor.row.${r.id}'), row: r, photo: photo, underReview: report.needsReview),
              ]),
      ),
    ]);
  }
}

/// One event on the timeline.
class ProctorTimelineTile extends StatelessWidget {
  const ProctorTimelineTile({super.key, required this.row, this.photo, this.underReview = false});
  final ProctorTimelineRow row;
  final bool underReview;
  final Widget Function(ProctorTimelineRow row)? photo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cons = proctorConsequenceLabel(row.consequence);
    final note = row.isUnlock ? '${row.meta['reason'] ?? ''}'.trim() : '';
    final label = proctorTimelineLabel(row);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(proctorTimelineIcon(row), size: AppIconSize.md, color: row.consequence == 'lock' ? c.danger : c.primary),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppType.bodyStrong(context)),
            Text(
              appDigits([if (row.at != null) AppTime.dateTime(row.at!), ?cons].join(' • ')),
              style: AppType.body(context).copyWith(color: c.textMedium),
            ),
            if (note.isNotEmpty) Text(note, style: AppType.body(context)),
            if (row.photoReady) ...[
              AppSpace.gapXs,
              photo?.call(row) ?? const ProctorPhotoPlaceholder(),
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(proctorKeptText(row, underReview), style: AppType.meta(context)),
              ),
            ] else if (row.photoPurged) ...[
              AppSpace.gapXs,
              const ProctorPhotoPurged(),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// "Kept until <date>" through AppTime; while the integrity review is open the date is not fixed.
String proctorKeptText(ProctorTimelineRow row, bool underReview) {
  if (underReview) return t('الصورة محفوظة لين ينحسم الاعتراض', 'Kept until the review is decided');
  final d = row.photoKeptUntil;
  if (d == null) return t('الصورة محفوظة', 'The photo is kept');
  return appDigits(t('محفوظة لين ${AppTime.date(d)}', 'Kept until ${AppTime.date(d)}'));
}

/// One evidence photo from plain values: a skeleton while [loading], the placeholder strip when the bytes are missing
/// ([bytes] null: failed or purged), else the picture; a tap opens it larger.
class ProctorPhotoThumb extends StatelessWidget {
  const ProctorPhotoThumb({super.key, required this.bytes, this.loading = false});
  final Uint8List? bytes;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final b = bytes;
    if (!loading && b == null) return const ProctorPhotoPlaceholder();
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 0.6,
      child: b == null
          ? const AspectRatio(aspectRatio: 4 / 3, child: AppSkeletonBox(height: double.infinity, radius: AppRadius.chip))
          : Semantics(
        button: true,
        label: t('صورة المراقبة، اضغط عشان تكبّرها', 'Proctoring photo, tap to enlarge'),
        child: InkWell(
          borderRadius: AppRadius.chipAll,
          onTap: () => showAppDialog<void>(
            context,
            title: t('صورة المراقبة', 'Proctoring photo'),
            body: InteractiveViewer(child: Image.memory(b, fit: BoxFit.contain, gaplessPlayback: true)),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.chipAll,
            child: AspectRatio(aspectRatio: 4 / 3, child: Image.memory(b, fit: BoxFit.cover, gaplessPlayback: true,
                errorBuilder: (_, _, _) => const ProctorPhotoPlaceholder())),
          ),
        ),
      ),
    );
  }
}

/// The strip drawn when a photo was deleted after the retention period.
class ProctorPhotoPurged extends StatelessWidget {
  const ProctorPhotoPurged({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: c.kit.well, borderRadius: AppRadius.chipAll),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.delete_outline, size: AppIconSize.sm, color: c.textMedium),
        AppSpace.gapXs,
        Flexible(child: Text(t('انحذفت الصورة بعد ما خلصت مدة الحفظ', 'Deleted after the retention period'), style: AppType.body(context).copyWith(color: c.textMedium))),
      ]),
    );
  }
}

/// The strip drawn when a photo cannot be shown (the request failed or the picture is unreadable).
class ProctorPhotoPlaceholder extends StatelessWidget {
  const ProctorPhotoPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: c.kit.well, borderRadius: AppRadius.chipAll),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.broken_image_outlined, size: AppIconSize.sm, color: c.textMedium),
        AppSpace.gapXs,
        Flexible(child: Text(t('ما قدرنا نعرض الصورة', 'The photo could not be shown'), style: AppType.body(context).copyWith(color: c.textMedium))),
      ]),
    );
  }
}

/// The reason both actions need (the server refuses an empty one). Pops the text.
class ProctorReasonSheet extends StatefulWidget {
  const ProctorReasonSheet({super.key, required this.title, required this.hint, required this.confirmLabel});
  final String title, hint, confirmLabel;

  @override
  State<ProctorReasonSheet> createState() => _ProctorReasonSheetState();
}

class _ProctorReasonSheetState extends State<ProctorReasonSheet> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _ok => _c.text.trim().length >= 3;

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(title: widget.title, children: [
      AppField(
        key: const ValueKey('proctor.reason'),
        controller: _c,
        label: t('السبب', 'Reason'),
        hint: widget.hint,
        maxLines: 3,
        required: true,
        onChanged: (_) => setState(() {}),
      ),
      AppSpace.gapMd,
      AppButton.primary(
        key: const ValueKey('proctor.reason.ok'),
        label: widget.confirmLabel,
        expand: true,
        onPressed: _ok ? () async => Navigator.of(context).pop(_c.text.trim()) : null,
      ),
    ]);
  }
}
