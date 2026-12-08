// student_complaint_view.dart: one complaint as the student reads it (Stu1Comm?screen=complaints, the open one), from
// plain values: the title with its status, the facts, the talk as bubbles, what happened so far, the rest of the text.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_model.dart';

/// `.k-st` of a complaint: waiting · in progress · solved · closed.
KitTone complaintTone(BuildContext context, ComplaintStatus s) {
  final c = context.colors;
  return switch (s) {
    ComplaintStatus.open => c.kit.accent(AppAccent.sun),
    ComplaintStatus.inProgress => c.kit.accent(AppAccent.sky),
    ComplaintStatus.resolved => c.kit.ok,
    ComplaintStatus.closed => KitTone(c.textMedium, c.kit.track, c.textMedium),
  };
}

String _at(DateTime d) => '${stuAgo(d)} ${AppTime.time(d.toUtc())}';

class StudentComplaintView extends StatefulWidget {
  const StudentComplaintView({super.key, required this.complaint, required this.myId, this.statusLabel = '', this.categoryLabel = '', this.files, this.input, this.onClose});

  /// "It is solved, close it" (null: not mine to close, or closed already).
  final VoidCallback? onClose;

  final ComplaintModel complaint;
  final int myId;
  final String statusLabel, categoryLabel;

  /// Draws the attachments of a message (the page knows how to open them).
  final Widget Function(List<ComplaintAttachment>)? files;

  /// The reply line at the end (null: the complaint is closed).
  final Widget? input;

  @override
  State<StudentComplaintView> createState() => _StudentComplaintViewState();
}

class _StudentComplaintViewState extends State<StudentComplaintView> {
  bool _more = false;

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - AppSpace.hair, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: context.colors.kit.track, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    final x = widget.complaint;
    final tone = complaintTone(context, x.status);
    final where = (x.courseTitle ?? x.targetLabel ?? '').trim();
    final answered = [for (final r in x.replies) if (r.isAdmin) r];
    final steps = <(String, String?, Color)>[
      ('stu_cmp_sent'.tr, _at(x.createdAt), context.colors.kit.line),
      if (x.receivedAt != null || x.isReadByAdmin || x.status != ComplaintStatus.open || answered.isNotEmpty)
        ('stu_cmp_received'.tr, x.receivedAt == null ? null : _at(x.receivedAt!), context.colors.kit.accent(AppAccent.sky).color),
      if (answered.isNotEmpty)
        ('stu_cmp_answered'.tr.replaceAll('{name}', answered.last.senderName.trim()), _at(answered.last.createdAt), AppAreaScope.of(context).a),
      if (x.resolvedAt != null) ('stu_cmp_solved'.tr, _at(x.resolvedAt!), context.colors.kit.ok.color),
    ];
    final idea = (x.suggestedSolution ?? '').trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(x.title, style: AppType.section(context).copyWith(height: 1.5))),
        const SizedBox(width: AppSpace.xs),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing + AppSpace.lg),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Text(widget.statusLabel,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (widget.categoryLabel.isNotEmpty) _chip(widget.categoryLabel),
        if (where.isNotEmpty) _chip(where),
      ]),
      const SizedBox(height: AppSpace.md),
      ComplaintBubble(mine: true, text: x.description, time: _at(x.createdAt), files: x.attachments.isEmpty ? null : widget.files?.call(x.attachments)),
      for (final r in x.replies) ...[
        const SizedBox(height: AppSpace.sm),
        ComplaintBubble(
          mine: r.senderId == widget.myId,
          who: r.senderId == widget.myId ? null : r.senderName,
          text: r.message,
          time: _at(r.createdAt),
          files: r.attachments.isEmpty ? null : widget.files?.call(r.attachments),
        ),
      ],
      const SizedBox(height: AppSpace.lg),
      for (final (i, s) in steps.indexed) _Step(title: s.$1, at: s.$2, color: s.$3, last: i == steps.length - 1),
      if (idea.isNotEmpty) ...[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: StuLink('stu_cmp_more'.tr, icon: _more ? Icons.expand_less_rounded : Icons.expand_more_rounded, onTap: () => setState(() => _more = !_more)),
        ),
        if (_more)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text('${'stu_cmp_idea'.tr} $idea', textDirection: contentDirection(idea), style: AppType.body(context)),
          ),
      ],
      if (widget.onClose != null && answered.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.secondary(
              key: const ValueKey('complaint.close'), label: 'w3_cmp_close'.tr, icon: Icons.check_rounded, size: AppButtonSize.sm, onPressed: widget.onClose),
        ),
      ],
      if (widget.input != null) ...[const SizedBox(height: AppSpace.md), widget.input!],
    ]);
  }
}

/// `.c1-bub`: mine on the area's fill at the end, theirs on paper with its edge.
class ComplaintBubble extends StatelessWidget {
  const ComplaintBubble({super.key, required this.mine, required this.text, required this.time, this.who, this.files});

  final bool mine;
  final String? who;
  final String text, time;
  final Widget? files;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    const big = Radius.circular(AppRadius.tile + AppSpace.hair), small = Radius.circular(AppSpace.xs - AppSpace.hair);
    final ink = mine ? set.btnFg : c.textDark;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: .88,
        alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(
            color: mine ? null : c.cardBg,
            gradient: mine ? set.button : null,
            border: mine ? null : Border.all(color: c.kit.line, width: AppBorder.strong),
            borderRadius: BorderRadiusDirectional.only(
                topStart: mine ? big : small, topEnd: mine ? small : big, bottomStart: big, bottomEnd: big),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ((who ?? '').trim().isNotEmpty) Text(who!, style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
            if (text.trim().isNotEmpty) Text(text, textDirection: contentDirection(text), style: AppType.body(context).copyWith(color: ink, height: 1.75)),
            if (files != null) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: files),
            const SizedBox(height: AppSpace.xxs),
            Text(appDigits(time), style: AppType.meta(context).copyWith(color: mine ? ink.withValues(alpha: .85) : c.textMedium)),
          ]),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.title, required this.color, required this.last, this.at});

  final String title;
  final String? at;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? AppSpace.xs : AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 18,
          height: 18,
          margin: const EdgeInsets.only(top: AppSpace.hair),
          padding: const EdgeInsets.all(AppSpace.hair),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 2)),
          child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: title, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            if (at != null) TextSpan(text: ' · ${appDigits(at!)}', style: AppType.meta(context)),
          ])),
        ),
      ]),
    );
  }
}
