// lib/features/org/showcase/sc_consent_card.dart — consent in the Projects Showcase (SHOWCASE_PLAN §1): the card a
// student answers when a team or a supervisor adds them («أوافق على نشر المشروع» is required to publish, «أظهر اسمي»
// is optional), and the checklist of the team's answers in the wizard's last step. Plain values, no provider.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show t;
import 'sc_models.dart';
import 'sc_texts.dart';

/// «طُلبت موافقتك على نشر مشروع»: who invited me, the project, the name switch and the two answers.
class ScConsentCard extends StatefulWidget {
  const ScConsentCard({super.key, required this.request, required this.onAnswer, this.initialShowName = true});

  final ScConsentRequest request;

  /// `accept` and whether my name may be shown. A returned Future keeps the buttons busy.
  final Future<void> Function(bool accept, bool showName) onAnswer;
  final bool initialShowName;

  @override
  State<ScConsentCard> createState() => _ScConsentCardState();
}

class _ScConsentCardState extends State<ScConsentCard> {
  late bool _showName = widget.initialShowName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final card = widget.request.card;
    final from = widget.request.invitedBy.trim();
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.verified_user_rounded, color: c.primary, size: AppIconSize.lg),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                widget.request.nominated
                    ? t('مشروعك انرشّح للمعرض', 'Your project was nominated for the showcase')
                    : t('مطلوب موافقتك على نشر مشروع', 'Your agreement to publish a project is requested'),
                style: AppType.bodyStrong(context),
              ),
              if (from.isNotEmpty)
                Text(t('من $from', 'From $from'), style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
        AppSpace.gapSm,
        Text(card.title, style: AppType.section(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        if (card.summary.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(card.summary, style: AppType.body(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        ],
        if (card.chips.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Text(card.chips.join(' · '), style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
        AppSpace.gapXs,
        AppSwitchTile(
          title: t('أظهر اسمي', 'Show my name'),
          subtitle: t('إذا طفّيته بتطلع «عضو في الفريق» بدون اسمك', 'When off, you appear as «A team member» without your name'),
          value: _showName,
          onChanged: (v) => setState(() => _showName = v),
        ),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
          AppButton.primary(
            label: t('أوافق على نشر المشروع', 'I agree to publish the project'),
            icon: Icons.check_rounded,
            onPressed: () => widget.onAnswer(true, _showName),
          ),
          AppButton.secondary(
            label: t('ما أوافق', 'I do not agree'),
            onPressed: () => widget.onAnswer(false, _showName),
          ),
        ]),
      ]),
    );
  }
}

/// One line per team member with the state of their consent (the wizard's review step).
class ScConsentChecklist extends StatelessWidget {
  const ScConsentChecklist({super.key, required this.members});

  final List<ScMember> members;

  /// Students who have not agreed yet.
  static int pendingOf(List<ScMember> members) => members.where((m) => m.isStudent && m.consent != 'accepted').length;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final students = [for (final m in members) if (m.isStudent) m];
    if (students.isEmpty) {
      return Text(t('للحين ما انضاف طلاب للفريق', 'No students are on the team yet'), style: AppType.meta(context));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final m in students)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Row(children: [
            Icon(
              switch (m.consent) { 'accepted' => Icons.check_circle_rounded, 'declined' => Icons.cancel_rounded, _ => Icons.schedule_rounded },
              size: AppIconSize.md,
              color: switch (m.consent) { 'accepted' => c.success, 'declined' => c.danger, _ => c.warning },
            ),
            AppSpace.gapXs,
            Expanded(
              child: Text(m.name.trim().isEmpty ? t('عضو في الفريق', 'A team member') : m.name.trim(),
                  style: AppType.body(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            AppSpace.gapXs,
            Flexible(
              child: Text(scConsentLabel(m.consent), style: AppType.meta(context), textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ]),
        ),
    ]);
  }
}
