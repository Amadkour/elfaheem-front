// lib/features/courses/projects/prj_locked_card.dart — the student's LOCKED project (D-2761): a muted block with a lock,
// the checklist of what opens it (✓ / ○, a line with a target is a link) and «١ من ٢». It is built from a
// [PrjLockedCard] ONLY, and that class has no title, brief, deadline, mode, rubric or file: there is nothing of the
// project to draw even by mistake (test/ui/projects/prj_student_test.dart feeds a payload that carries them anyway).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'prj_models.dart';
import 'prj_texts.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// «مشروع الدورة ١ — مقفل».
String prjLockedTitle(int position) => _t('مشروع الدورة ${appDigits('${position < 1 ? 1 : position}')} — مقفل',
    'Course project ${position < 1 ? 1 : position} — locked');

/// The locked card. [onOpenTarget] opens the exam / lesson / material a line names (the integration routes it).
class PrjLockedCardView extends StatelessWidget {
  const PrjLockedCardView({super.key, required this.card, this.onOpenTarget});

  final PrjLockedCard card;
  final void Function(PrjTarget target)? onOpenTarget;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    final total = card.totalCount > 0 ? card.totalCount : card.requirements.length;
    return AppBlock(
      tone: AppBlockTone.paper,
      semanticLabel: prjLockedTitle(card.position),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: AppTouch.min - AppSpace.xs,
            height: AppTouch.min - AppSpace.xs,
            decoration: BoxDecoration(color: c.kit.track, borderRadius: BorderRadius.circular(AppRadius.glyph)),
            child: Icon(Icons.lock_outline_rounded, size: AppIconSize.lg, color: c.textMedium),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(prjLockedTitle(card.position), style: AppType.section(context), maxLines: 3, overflow: TextOverflow.ellipsis)),
        ]),
        if (total > 0) ...[
          const SizedBox(height: AppSpace.md),
          Row(children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: (card.unlockedCount / total).clamp(0.0, 1.0),
                  minHeight: AppSpace.xs,
                  backgroundColor: c.kit.track,
                  color: c.primary,
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Text(appDigits(prjUnlockedOf(card.unlockedCount, total)), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
          ]),
        ],
        if (card.requirements.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          for (final r in card.requirements) _Line(req: r, ar: ar, onOpenTarget: onOpenTarget),
        ],
        const SizedBox(height: AppSpace.sm),
        Text(_t('يُفتح تلقائيًا عند إتمام المتطلبات', 'It opens by itself when the requirements are done'), style: AppType.label(context)),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.req, required this.ar, this.onOpenTarget});
  final PrjRequirement req;
  final bool ar;
  final void Function(PrjTarget target)? onOpenTarget;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final target = req.target;
    final link = target != null && !req.done && onOpenTarget != null;
    final label = req.label(ar);
    final when = req.kind == PrjRequirementKind.opensAt && req.at != null ? AppTime.dateTime(req.at!) : null;
    final done = req.done;
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Row(children: [
        Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: AppIconSize.lg, color: done ? c.success : c.textLight),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label,
                style: AppType.body(context).copyWith(
                    color: link ? c.primary : (done ? c.textMedium : c.textDark),
                    fontWeight: link ? FontWeight.w600 : FontWeight.w500,
                    decoration: done ? TextDecoration.lineThrough : null),
                maxLines: 4,
                overflow: TextOverflow.ellipsis),
            if (when != null) Text(when, style: AppType.label(context)),
          ]),
        ),
        if (link) Icon(Icons.arrow_forward_rounded, size: AppIconSize.sm, color: c.primary),
      ]),
    );
    final sem = '$label, ${done ? _t('منجز', 'done') : _t('غير منجز', 'not done')}';
    if (!link) return Semantics(label: sem, excludeSemantics: true, child: body);
    return Semantics(
      label: sem,
      button: true,
      excludeSemantics: true,
      child: InkWell(borderRadius: BorderRadius.circular(AppRadius.chip), onTap: () => onOpenTarget!(target), child: body),
    );
  }
}
