// stu_exam_result_parts.dart: the side of the student's result page (Stu2Exams?screen=result), plain values only.
//
//   ExamAppealCard   "Do you see a marking mistake?": the request button, or the three steps of the one that was sent
//   StuStep          one numbered step on its line
//   ExamBankCard     "We saved 3 questions for review": opens the review page
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/features/exams/exam_insights.dart';

class ExamAppealCard extends StatelessWidget {
  const ExamAppealCard({super.key, this.appeal, this.onAsk});

  /// The latest request of this attempt (null: none yet).
  final Appeal? appeal;

  /// Null: a new request is not offered.
  final VoidCallback? onAsk;

  @override
  Widget build(BuildContext context) {
    final a = appeal;
    final button = onAsk == null
        ? null
        : AppButton.secondary(label: 'stu_res_ask'.tr, icon: Icons.cached_rounded, expand: true, size: AppButtonSize.sm, onPressed: onAsk);
    if (a == null) return AppCard(title: 'stu_res_mistake'.tr, child: button ?? const SizedBox.shrink());
    final decided = !a.open;
    final at = DateTime.tryParse(a.createdAt ?? '');
    final steps = <(String, String?)>[
      ('stu_res_step_sent'.tr, [a.questionLabel, if (at != null) stuAgo(at)].join('، ')),
      ((decided ? 'stu_res_step_seen' : 'stu_res_step_teacher').tr, decided ? null : 'stu_res_step_teacher_sub'.tr),
      (decided ? appealStateText(a.state) : 'stu_res_step_reply'.tr, decided ? a.note : 'stu_res_step_reply_sub'.tr),
    ];
    final done = decided ? 3 : 1;
    return AppCard(
      title: 'stu_res_mistake'.tr,
      action: AppStatusBadge(
          label: decided ? appealStateText(a.state) : 'stu_res_with_teacher'.tr,
          tone: a.state == 'accepted' ? AppTone.success : AppTone.warning),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, s) in steps.indexed)
          StuStep(number: i + 1, title: s.$1, sub: s.$2, done: i < done, now: i == done, last: i == steps.length - 1),
        if (decided && button != null) ...[const SizedBox(height: AppSpace.md), button],
      ]),
    );
  }
}

/// `.ex-step`: a numbered circle on its line, the words beside it.
class StuStep extends StatelessWidget {
  const StuStep({super.key, required this.number, required this.title, this.sub, this.done = false, this.now = false, this.last = false});

  final int number;
  final String title;
  final String? sub;
  final bool done, now, last;

  static const double _dot = 32;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final fill = done ? c.kit.ok.color : (now ? set.a : c.kit.track);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(
            width: _dot,
            height: _dot,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              boxShadow: now ? [BoxShadow(color: set.a.withValues(alpha: .18), spreadRadius: AppSpace.xxs + 1)] : null,
            ),
            child: done
                ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero)
                : Text(appDigits('$number'),
                    style: AppType.label(context).copyWith(color: now ? c.onHero : c.textMedium, fontWeight: FontWeight.w700)),
          ),
          if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: AppSpace.hair), color: c.kit.line)),
        ]),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.bodyStrong(context).copyWith(height: 1.5, fontWeight: FontWeight.w700)),
              if (sub != null && sub!.isNotEmpty) Text(appDigits(sub!), style: AppType.meta(context)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class ExamBankCard extends StatelessWidget {
  const ExamBankCard({super.key, required this.count, this.onOpen});

  final int count;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final sun = context.colors.kit.accent(AppAccent.sun);
    return AppCard(
      onTap: onOpen,
      child: Row(children: [
        AppIconBox(icon: Icons.bookmark_border_rounded, tone: sun),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                appDigits(countText(count,
                    ar1: 'أضفنا سؤالًا إلى المراجعة',
                    ar2: 'أضفنا سؤالين إلى المراجعة',
                    arFew: 'أضفنا {n} أسئلة إلى المراجعة',
                    arMany: 'أضفنا {n} سؤالًا إلى المراجعة',
                    en1: 'We saved 1 question for review',
                    en: 'We saved {n} questions for review')),
                style: AppType.bodyStrong(context).copyWith(height: 1.5, fontWeight: FontWeight.w700)),
            Text(count == 1 ? t('راجعه الآن', 'Review it now') : 'stu_res_review_now'.tr, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }
}
