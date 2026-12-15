// lib/features/courses/admin/course_trash/trash_widgets.dart
//
// Presentational pieces of the "Deleted courses" console: plain values in, callbacks out, no provider and no
// network (so the layout harness can pump them).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/features/admin/adm_table.dart' show AdmBook;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart' show SupConfirmView, SupConseq;
import 'package:flutter_education_app/features/admin/sup/sup_parts_e_ads.dart' show SupOption;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzDashedBox;
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_models.dart';

String _when(DateTime? d) => d == null ? '-' : AppTime.dateTime(d);

BoxDecoration _cardDeco(BuildContext context) {
  final c = context.colors;
  return BoxDecoration(color: c.cardBg, borderRadius: AppRadius.cardAll, border: Border.all(color: c.divider));
}

/// A small icon + text pair that never overflows.
class _Metric extends StatelessWidget {
  const _Metric(this.icon, this.text, {this.tone});
  final IconData icon;
  final String text;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final col = tone == null ? context.colors.textMedium : appInk(context, tone!);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 15, color: col),
      const SizedBox(width: AppSpace.xxs),
      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: col))),
    ]);
  }
}

/// A labelled line of a card ("Reason", text ...), wrapping instead of overflowing.
class _Line extends StatelessWidget {
  const _Line(this.icon, this.text, {this.maxLines = 2});
  final IconData icon;
  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xxs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 15, color: context.colors.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        ]),
      );
}

/// The course image, or its first letter on a tinted square.
class TrashAvatar extends StatelessWidget {
  const TrashAvatar({super.key, required this.name, this.imageUrl, this.size = 44});
  final String name;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '?' : String.fromCharCode(name.trim().runes.first);
    // a course without a cover keeps its subject's block tone (stable per name), the letter in the block's ink
    final tone = AppBlockColors.of(context, AppBlockTone.forKey(name));
    final fallback = Center(child: Text(letter, style: AppType.section(context).copyWith(color: tone.ink)));
    return ClipRRect(
      borderRadius: AppRadius.controlAll,
      child: Container(
        width: size,
        height: size,
        color: tone.surface,
        child: imageUrl == null
            ? fallback
            : Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

/// "Legacy" chip: deleted before the trash existed.
class TrashLegacyChip extends StatelessWidget {
  const TrashLegacyChip({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: t('حُذف قبل وجود سلة المحذوفات: الاسترجاع يعيد الدورة فقط دون طلابها', 'Deleted before the trash existed: restoring brings back the course only, not its students'),
        child: AppBadgePill(t('قديم', 'Legacy'), color: context.colors.warning, icon: Icons.history_rounded),
      );
}

/// Students / paid / sessions / payments of a trashed course.
class TrashImpactStrip extends StatelessWidget {
  const TrashImpactStrip(this.item, {super.key});
  final TrashItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
      _Metric(Icons.group_outlined, countText(item.students, ar1: 'طالب', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالباً', en1: '{n} student', en: '{n} students')),
      _Metric(Icons.verified_outlined, t('${item.paidStudents} مدفوع', '${item.paidStudents} paid'), tone: item.paidStudents > 0 ? c.success : null),
      _Metric(Icons.play_lesson_outlined, t('${item.sessions} جلسة', '${item.sessions} sessions')),
      _Metric(Icons.payments_outlined, t('${item.payments} دفعة', '${item.payments} payments')),
    ]);
  }
}

/// The students line of a trashed course (the reference's grey tag): who was enrolled.
String trashStudentsText(TrashItem it) {
  if (it.students == 0) return t('بدون طلاب', 'No students');
  return countText(it.students,
      ar1: 'طالب واحد كان مسجلًا', ar2: 'طالبان كانا مسجلين', arFew: '{n} طلاب كانوا مسجلين', arMany: '{n} طالبًا كانوا مسجلين',
      en1: '1 student was enrolled', en: '{n} students were enrolled');
}

/// How long a course has left ("erased for good in 26 days") when the server empties the trash, else how long it has
/// been there.
String trashAgeText(DateTime? deletedAt, DateTime now, {DateTime? purgeAt}) {
  if (purgeAt != null) {
    final left = purgeAt.difference(now).inDays;
    return left < 1 ? t('يُحذف نهائيًا اليوم', 'Erased for good today') : t('يُحذف نهائيًا بعد ${daysText(left)}', 'Erased for good in ${daysText(left)}');
  }
  if (deletedAt == null) return '';
  final d = now.difference(deletedAt).inDays;
  if (d < 1) return t('في السلة منذ اليوم', 'In the trash since today');
  return '${t('في السلة منذ', 'In the trash for')} ${daysText(d)}';
}

/// A course in the trash (the reference's `.da-tr`): the cover, the name, the teacher and who deleted it when, the
/// students and the time in the trash, then Restore and Delete permanently. Tapping the row opens the detail.
class TrashCourseCard extends StatelessWidget {
  const TrashCourseCard({super.key, required this.item, required this.onTap, this.onRestore, this.onPurge});
  final TrashItem item;
  final VoidCallback onTap;
  final VoidCallback? onRestore, onPurge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final it = item;
    final by = it.deletedBy == null ? '' : it.deletedBy!.name;
    final meta = [
      if (it.teacher != null) it.teacher!.name,
      if (by.isNotEmpty || it.deletedAt != null)
        '${t('حذفها', 'deleted by')} $by${it.deletedAt == null ? '' : ' ${t('يوم', 'on')} ${AppTime.date(it.deletedAt!, pattern: 'd MMMM')}'}',
    ].join('، ');
    final info = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // a book on its way out: the cover, faded
      Opacity(opacity: .72, child: AdmBook(seed: it.courseId, url: it.imageUrl, height: AppSpace.xxxl + AppSpace.lg)),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ],
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppStatusBadge(label: trashStudentsText(it), tone: AppTone.neutral, dense: true),
            if (it.deletedAt != null) AppStatusBadge(label: trashAgeText(it.deletedAt, DateTime.now().toUtc(), purgeAt: it.purgeAt), tone: AppTone.danger, dense: true),
            if (it.legacy) const TrashLegacyChip(),
          ]),
          if (it.reason != null) _Line(Icons.notes_rounded, it.reason!),
        ]),
      ),
    ]);
    final actions = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      if (onRestore != null) AppButton.primary(label: t('استرجاع', 'Restore'), icon: DirIcons.undo, size: AppButtonSize.sm, onPressed: onRestore),
      if (onPurge != null)
        AppButton.danger(label: t('حذف نهائي', 'Delete permanently'), size: AppButtonSize.sm, dangerOutline: true, onPressed: onPurge),
    ]);
    final hasActions = onRestore != null || onPurge != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.cardAll,
        onTap: onTap,
        child: Ink(
          padding: AppSpace.card,
          decoration: _cardDeco(context),
          child: LayoutBuilder(builder: (context, box) {
            if (!hasActions) return info;
            if (box.maxWidth >= AppWidth.strip * 1.3) {
              return Row(children: [Expanded(child: info), const SizedBox(width: AppSpace.sm), actions]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, AppSpace.gapSm, actions]);
          }),
        ),
      ),
    );
  }
}

/// A permanently deleted course: one entry of the reference's timeline — the date, the name, who deleted it and
/// what was erased.
class TrashPurgedCard extends StatelessWidget {
  const TrashPurgedCard({super.key, required this.item, this.divider = false});
  final PurgedItem item;

  /// A hairline under the entry (every entry but the last).
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = item.summary;
    final erased = [
      if (item.purgedBy != null) item.purgedBy!.name,
      s.files > 0
          ? countText(s.files, ar1: 'مُسح ملف واحد', ar2: 'مُسح ملفان', arFew: 'مُسحت {n} ملفات', arMany: 'مُسح {n} ملفًا',
              en1: '1 file erased', en: '{n} files erased')
          : t('${appNumber(s.rowsRemoved)} سجل مُسح', '${appNumber(s.rowsRemoved)} records removed'),
      if (!item.erased) t('بقيت مدفوعاته', 'its payments are kept'),
    ].join('، ');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)) : null),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: AppWidth.chip * .6,
          child: Text(item.purgedAt == null ? '-' : AppTime.date(item.purgedAt!, pattern: 'd MMMM'),
              style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
        ),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            Text(erased, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            if (item.purgeReason != null) _Line(Icons.notes_rounded, item.purgeReason!),
          ]),
        ),
      ]),
    );
  }
}

/// A tiny "table: n" list that opens and closes.
class _CountList extends StatelessWidget {
  const _CountList(this.counts);
  final TrashCounts counts;

  @override
  Widget build(BuildContext context) {
    final e = counts.byTable.entries.where((x) => x.value > 0).toList();
    return Column(children: [
      for (final x in e)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Row(children: [
            Expanded(child: Text(trashTableLabel(x.key), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            Text('${x.value}', style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.textDark)),
          ]),
        ),
    ]);
  }
}

/// What a permanent delete would do, in plain words, with the per-table list one tap away.
class TrashPurgePlanView extends StatefulWidget {
  const TrashPurgePlanView(this.plan, {super.key});
  final TrashPurgePlan plan;

  @override
  State<TrashPurgePlanView> createState() => _TrashPurgePlanViewState();
}

class _TrashPurgePlanViewState extends State<TrashPurgePlanView> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = widget.plan;
    final keptTotal = p.kept.total;
    final String text;
    final Color tone;
    final IconData icon;
    if (p.erased) {
      text = t('سيُمسح كل شيء: الدورة وكل محتواها، ولا يبقى منها أثر.', 'Everything is erased: the course and all of its content, leaving no trace.');
      tone = c.danger;
      icon = Icons.delete_forever_outlined;
    } else if (p.purged) {
      text = t('سيُمسح محتوى الدورة، وتبقى مدفوعاتها وأرباحها وشهاداتها كسجلات مالية.',
          "The course's content is erased; its payments, earnings and certificates are kept as financial records.");
      tone = c.warning;
      icon = Icons.receipt_long_outlined;
    } else {
      final why = p.blockedBy == null ? '' : ' (${p.blockedBy})';
      text = t('لا يمكن حذف هذه الدورة نهائيًا الآن$why. أزل ما يمنع ذلك أولاً.', 'This course cannot be permanently deleted right now$why. Remove what blocks it first.');
      tone = c.danger;
      icon = Icons.block_rounded;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AppBanner(icon: icon, text: text, color: tone),
      if (!p.blocked) ...[
        const SizedBox(height: AppSpace.sm),
        Text(t('${p.rowsRemoved} سجل سيُمسح', '${p.rowsRemoved} records will be removed'), style: AppType.row(context)),
        if (keptTotal > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(t('$keptTotal سجل يبقى', '$keptTotal records are kept'), style: AppType.meta(context)),
          ),
        if (!p.removed.isEmpty || !p.kept.isEmpty || !p.detached.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              label: Text(_open ? t('إخفاء التفاصيل', 'Hide details') : t('التفاصيل لكل جدول', 'Details per table')),
            ),
          ),
        if (_open) ...[
          if (!p.removed.isEmpty) ...[
            Text(t('يُمسح', 'Removed'), style: AppType.section(context)),
            _CountList(p.removed),
          ],
          if (!p.kept.isEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(t('يبقى', 'Kept'), style: AppType.section(context)),
            _CountList(p.kept),
          ],
          if (!p.detached.isEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(t('يُفصل عن الدورة', 'Detached from the course'), style: AppType.section(context)),
            _CountList(p.detached),
          ],
        ],
      ],
    ]);
  }
}

/// The course's life: deleted, restored, permanently deleted. Newest first.
class TrashHistoryTimeline extends StatelessWidget {
  const TrashHistoryTimeline(this.entries, {super.key});
  final List<TrashHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final rows = <_Event>[];
    for (final e in entries) {
      if (e.purgedAt != null || e.state == 'purged' || e.state == 'erased') {
        rows.add(_Event(Icons.delete_forever_outlined, t('حُذف نهائياً', 'Permanently deleted'), e.purgedAt, e.purgedBy, e.purgeReason, danger: true));
      }
      if (e.restoredAt != null) {
        rows.add(_Event(Icons.restore_from_trash_rounded, t('تم الاسترجاع', 'Restored'), e.restoredAt, e.restoredBy, e.restoreReason, success: true));
      }
      final via = trashViaLabel(e.via);
      rows.add(_Event(Icons.delete_outline_rounded, via.isEmpty ? t('حُذف', 'Deleted') : via, e.deletedAt, e.deletedBy, e.deleteReason));
    }
    if (rows.isEmpty) return Text(t('لا سجل', 'No history'), style: AppType.meta(context));
    return Column(children: [for (final r in rows) _EventTile(r)]);
  }
}

class _Event {
  const _Event(this.icon, this.title, this.at, this.by, this.reason, {this.danger = false, this.success = false});
  final IconData icon;
  final String title;
  final DateTime? at;
  final TrashPerson? by;
  final String? reason;
  final bool danger;
  final bool success;
}

class _EventTile extends StatelessWidget {
  const _EventTile(this.e);
  final _Event e;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = e.danger ? c.danger : (e.success ? c.success : c.textMedium);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(e.icon, size: 18, color: appInk(context, tone)),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text('${_when(e.at)} · ${trashPersonText(e.by)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            if (e.reason != null) Text(e.reason!, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
  }
}

/// The whole detail: impact, what restoring brings back, history, the two actions.
class TrashDetailBody extends StatelessWidget {
  const TrashDetailBody({super.key, required this.detail, required this.onRestore, required this.onPurge});
  final TrashDetail detail;
  final VoidCallback onRestore;
  final VoidCallback onPurge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final it = detail.item;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TrashAvatar(name: it.name, imageUrl: it.imageUrl, size: 56),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(it.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            if (it.teacher != null) Text(it.teacher!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
      const SizedBox(height: AppSpace.sm),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (it.wasPublished) AppBadgePill(t('كان منشوراً', 'Was published'), color: c.success),
        if (it.legacy) const TrashLegacyChip(),
      ]),
      _Line(Icons.schedule_rounded, '${_when(it.deletedAt)} · ${trashPersonText(it.deletedBy)}', maxLines: 3),
      if (it.reason != null) _Line(Icons.notes_rounded, it.reason!, maxLines: 6),
      const SizedBox(height: AppSpace.md),
      Text(t('الأثر', 'Impact'), style: AppType.section(context)),
      const SizedBox(height: AppSpace.xs),
      TrashImpactStrip(it),
      const SizedBox(height: AppSpace.sm),
      AppBanner(
        icon: Icons.info_outline_rounded,
        color: c.primary,
        text: it.legacy
            ? t('الاسترجاع يعيد الدورة فقط، ولا يعيد طلابها لأنها حُذفت قبل وجود سلة المحذوفات.', 'Restoring brings back the course only, not its students, because it was deleted before the trash existed.')
            : t('الاسترجاع يعيد الدورة بحالة نشرها السابقة، وطلابها بحالة اشتراكهم السابقة.', 'Restoring brings back the course with its previous published state, and its students with their previous status.'),
      ),
      const SizedBox(height: AppSpace.md),
      Text(t('السجل', 'History'), style: AppType.section(context)),
      const SizedBox(height: AppSpace.xs),
      TrashHistoryTimeline(detail.history),
      const SizedBox(height: AppSpace.sm),
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        AppButton(label: t('استرجاع', 'Restore'), icon: Icons.restore_from_trash_rounded, onPressed: onRestore),
        AppButton(label: t('حذف نهائي', 'Delete permanently'), icon: Icons.delete_forever_outlined, variant: AppButtonVariant.danger, onPressed: onPurge),
      ]),
    ]);
  }
}

/// Body of the restore dialog (the reference's 103): what comes back, an optional reason, Cancel and Restore.
class TrashRestoreForm extends StatefulWidget {
  const TrashRestoreForm({super.key, required this.item, required this.onCancel, required this.onConfirm});
  final TrashItem item;
  final VoidCallback onCancel;
  final void Function(String reason, bool withStudents) onConfirm;

  @override
  State<TrashRestoreForm> createState() => _TrashRestoreFormState();
}

class _TrashRestoreFormState extends State<TrashRestoreForm> {
  final _reason = TextEditingController();
  late bool _students = !widget.item.legacy && widget.item.students > 0;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final teacher = it.teacher?.name;
    final has = !it.legacy && it.students > 0;
    final ended = it.expiredStudents > 0
        ? countText(it.expiredStudents,
            ar1: 'انتهى اشتراك طالب منهم وهي في السلة',
            ar2: 'انتهى اشتراك طالبين منهم وهي في السلة',
            arFew: 'انتهى اشتراك {n} منهم وهي في السلة',
            arMany: 'انتهى اشتراك {n} منهم وهي في السلة',
            en1: 'One subscription ended while it was in the trash',
            en: '{n} subscriptions ended while it was in the trash')
        : t('الاشتراكات التي انتهت وهي في السلة تبقى منتهية ويمكن تمديدها', 'Subscriptions that ended while it was in the trash stay ended and can be extended');
    return SupConfirmView(
      icon: DirIcons.undo,
      tone: AppTone.success,
      title: t('ترجع «${it.name}»؟', 'Bring back "${it.name}"?'),
      message: teacher == null
          ? null
          : t('تعود الدورة إلى $teacher بحالة نشرها السابقة.', 'The course comes back to $teacher with its previous published state.'),
      confirmLabel: t('استرجاع', 'Restore'),
      onCancel: widget.onCancel,
      onConfirm: () => widget.onConfirm(_reason.text, _students || !it.canSkipStudents),
      extra: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (has)
          SupOption(
            key: const ValueKey('trash.with_students'),
            title: t('استرجاعها مع الطلاب', 'Bring it back with its students'),
            subtitle:
                '${countText(it.students, ar1: 'يعود الوصول لطالب واحد', ar2: 'يعود الوصول لطالبين', arFew: 'يعود الوصول لـ {n} طلاب', arMany: 'يعود الوصول لـ {n} طالبًا', en1: '1 student gets access back', en: '{n} students get access back')}. $ended',
            selected: _students,
            onTap: () => setState(() => _students = true),
          ),
        if (has && it.canSkipStudents) AppSpace.gapSm,
        if (!has || it.canSkipStudents)
          SupOption(
            key: const ValueKey('trash.without_students'),
            title: t('استرجاعها بدون طلاب', 'Bring it back without students'),
            subtitle: it.legacy
                ? t('المحتوى فقط: حُذفت قبل وجود سلة المحذوفات.', 'The content only: it was deleted before the trash existed.')
                : t('المحتوى فقط', 'The content only'),
            selected: !_students,
            onTap: () => setState(() => _students = false),
          ),
        AppSpace.gapMd,
        AppField(controller: _reason, label: t('السبب (اختياري)', 'Reason (optional)')),
      ]),
    );
  }
}

/// Body of the permanent-delete dialog (the reference's 104): "this cannot be undone", what is erased and what stays,
/// a reason (5+ characters) and the course's name (or id) typed back, then Cancel and Delete permanently.
class TrashPurgeForm extends StatefulWidget {
  const TrashPurgeForm({super.key, required this.courseId, required this.plan, required this.onCancel, required this.onConfirm, this.name});
  final int courseId;

  /// The course's name: typing it (or the id) confirms.
  final String? name;
  final TrashPurgePlan plan;
  final VoidCallback onCancel;
  final void Function(String reason) onConfirm;

  @override
  State<TrashPurgeForm> createState() => _TrashPurgeFormState();
}

class _TrashPurgeFormState extends State<TrashPurgeForm> {
  final _reason = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _typed {
    final v = _confirm.text.trim();
    final n = (widget.name ?? '').trim();
    return v == '${widget.courseId}' || (n.isNotEmpty && v == n);
  }

  bool get _ready => !widget.plan.blocked && _reason.text.trim().length >= 5 && _typed;

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    final named = (widget.name ?? '').trim().isNotEmpty;
    return SupConfirmView(
      icon: Icons.delete_outline_rounded,
      danger: true,
      title: named
          ? t('تحذف «${widget.name}» نهائيًا؟', 'Delete "${widget.name}" for good?')
          : t('تحذف الدورة ${widget.courseId} نهائيًا؟', 'Delete course ${widget.courseId} for good?'),
      message: p.blocked ? null : t('لا يمكن التراجع عن هذا الحذف.', 'This cannot be undone.'),
      consequences: p.blocked
          ? const []
          : [
              for (final e in p.removed.byTable.entries.where((x) => x.value > 0))
                SupConseq(t('تُمسح: ${trashTableLabel(e.key)} (${appNumber(e.value)})', 'Erased: ${trashTableLabel(e.key)} (${appNumber(e.value)})'),
                    tone: AppTone.danger),
              if (p.erased && p.removed.isEmpty) SupConseq(t('تُمسح الدورة وكل محتواها', 'The course and all of its content are erased'), tone: AppTone.danger),
              for (final e in p.kept.byTable.entries.where((x) => x.value > 0))
                SupConseq(t('تبقى: ${trashTableLabel(e.key)} (${appNumber(e.value)})', 'Kept: ${trashTableLabel(e.key)} (${appNumber(e.value)})'),
                    tone: AppTone.success),
            ],
      confirmLabel: t('حذف نهائي', 'Delete permanently'),
      enabled: _ready,
      onCancel: widget.onCancel,
      onConfirm: () => widget.onConfirm(_reason.text),
      extra: p.blocked
          ? TrashPurgePlanView(p)
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppField(controller: _reason, label: t('السبب (٥ أحرف على الأقل)', 'Reason (at least 5 characters)'), onChanged: (_) => setState(() {})),
              AppFieldLabel(named
                  ? t('اكتب اسم الدورة للتأكيد', 'Type the course name to confirm')
                  : t('اكتب رقم الدورة ${widget.courseId} للتأكيد', 'Type the course id ${widget.courseId} to confirm')),
              // the reference's dashed red box: typing here is the last step before the delete
              WzDashedBox(
                color: context.colors.kit.error.color.withValues(alpha: .6),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.colors.kit.error.tint.withValues(alpha: .35),
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                  ),
                  child: TextField(
                    controller: _confirm,
                    textDirection: named ? null : TextDirection.ltr,
                    keyboardType: named ? null : TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    style: AppType.bodyStrong(context).copyWith(color: context.colors.kit.error.ink),
                    decoration: InputDecoration(
                      hintText: named ? widget.name : '${widget.courseId}',
                      hintStyle: AppType.body(context).copyWith(color: context.colors.textLight),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                    ),
                  ),
                ),
              ),
            ]),
    );
  }
}
