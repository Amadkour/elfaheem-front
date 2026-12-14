// entry_exam_card.dart: plain-values widgets of the entry exam (A7). No provider, no request: the page hands the
// values and the callbacks (so the layout harness pumps them as they are).
//
//   EntryExamCard     above the enroll / buy button of a course with an entry exam: the exam, where the student stands,
//                     the ONE action (take · wait · retry · blocked); passed → "Qualified" and the enroll button comes back
//   ResultCertificateCard  the result page: "Your certificate has been sent"
//   ResultQualifiedCard    the result page of an entry exam: "You are qualified — enroll now"
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/entry_exam/entry_exam.dart';

class EntryExamCard extends StatelessWidget {
  const EntryExamCard({super.key, required this.exam, this.onAction});

  final EntryExam exam;

  /// Starts the exam (take / retry) or opens the enrollment (enroll). Null: no button.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final action = exam.action;
    final tone = switch (exam.state) {
      EntryState.passed => AppTone.success,
      EntryState.pending => AppTone.info,
      EntryState.failed => AppTone.warning,
      EntryState.notTaken => AppTone.brand,
    };
    final facts = entryFacts(exam);
    final pressable = onAction != null && (action == EntryAction.take || action == EntryAction.retry);
    return AppCard(
      key: const ValueKey('entry.card'),
      title: entryTitle(),
      action: AppStatusBadge(label: _badge(exam), tone: tone, dense: true),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (exam.title.isNotEmpty) ...[
          Text(exam.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
          AppSpace.gapXs,
        ],
        Text(entryStateText(exam), style: AppType.body(context).copyWith(color: c.textMedium)),
        if (facts.isNotEmpty) ...[
          AppSpace.gapXs,
          Text(appDigits(facts), style: AppType.meta(context).copyWith(color: c.textLight)),
        ],
        if (pressable) ...[
          AppSpace.gapMd,
          AppButton.primary(
              key: const ValueKey('entry.action'),
              label: entryCtaLabel(action),
              icon: Icons.quiz_rounded,
              expand: true,
              onPressed: onAction),
        ] else if (action == EntryAction.wait || action == EntryAction.blocked) ...[
          AppSpace.gapSm,
          Text(entryCtaLabel(action), key: const ValueKey('entry.note'), style: AppType.bodyStrong(context)),
        ],
      ]),
    );
  }

  static String _badge(EntryExam e) => switch (e.state) {
        EntryState.passed => entryBadgePassed(),
        EntryState.pending => entryBadgePending(),
        EntryState.failed => entryBadgeFailed(),
        EntryState.notTaken => entryBadgeRequired(),
      };
}

/// "Your certificate has been sent" (a visible pass of an exam with a certificate).
class ResultCertificateCard extends StatelessWidget {
  const ResultCertificateCard({super.key, this.certificateTitle});
  final String? certificateTitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('result.certificate'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.workspace_premium_rounded, size: AppIconSize.lg, color: c.warning),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(certificateSentTitle(), style: AppType.bodyStrong(context)),
            AppSpace.gapXs,
            Text(certificateSentBody(certificateTitle), style: AppType.body(context).copyWith(color: c.textMedium)),
          ]),
        ),
      ]),
    );
  }
}

/// "You are qualified — enroll now" (a visible pass of an entry exam).
class ResultQualifiedCard extends StatelessWidget {
  const ResultQualifiedCard({super.key, this.onEnroll});

  /// Opens the course (null: the text only).
  final VoidCallback? onEnroll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('result.qualified'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.verified_rounded, size: AppIconSize.lg, color: c.success),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(qualifiedTitle(), style: AppType.bodyStrong(context)),
              AppSpace.gapXs,
              Text(qualifiedBody(), style: AppType.body(context).copyWith(color: c.textMedium)),
            ]),
          ),
        ]),
        if (onEnroll != null) ...[
          AppSpace.gapMd,
          AppButton.hot(key: const ValueKey('result.enroll'), label: qualifiedLabel(), icon: Icons.school_rounded, expand: true, onPressed: onEnroll),
        ],
      ]),
    );
  }
}
