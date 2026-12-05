// lib/features/admin/governance/publish_review_parts.dart
//
// The plain-values parts of the course publish queue's review (the reference's AdmApprovals `screen=courses`, D-2010):
// the course as the students will see it (cover, teacher, level, description, the first lessons, the plans on sale),
// the reviewer's checklist (cover, description, lessons, prices, level, intro video) and the decision (publish, or
// send it back with the changes to make). PublishReviewBlock lays the three out: side by side on a wide window, one
// under the other on a phone. Everything here takes plain values, so the layout harness and the goldens pump it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart' show roadmapLevelLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;

import '../approvals/admin_approvals_inbox.dart' show admAgeText;
import '../sup/sup_parts_k.dart' show SupFact, supFactGrid;
import 'gov_api.dart';

/// "Sent 2 days ago" / "أرسلها قبل يومين".
String publishSentText(DateTime? at, DateTime now) => at == null ? '' : 'v8q_sent'.tr.replaceAll('{age}', admAgeText(at, now));

String _planLabel(String plan) => switch (plan) {
      'monthly' => 'v8q_plan_monthly'.tr,
      'six_months' => 'v8q_plan_six'.tr,
      _ => 'v8q_plan_yearly'.tr,
    };

String _lessonsLine(PublishItem it) {
  final total = countText(it.lessonsTotal,
      ar1: 'درس واحد', ar2: 'درسين', arFew: '{n} دروس', arMany: '{n} درس', en1: '1 lesson', en: '{n} lessons');
  if (it.lessonsLive == 0) return total;
  return '$total، ${countText(it.lessonsLive, ar1: 'مباشرة واحدة', ar2: 'مباشرتين', arFew: '{n} مباشرة', arMany: '{n} مباشرة', en1: '1 live', en: '{n} live')}';
}

/// The course's cover: the image when there is one, else a tinted tile with the book glyph.
class PublishCover extends StatelessWidget {
  const PublishCover({super.key, this.url, this.size = AppDashSize.ring});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit.accent(AppAccent.mint);
    final glyph = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Icon(Icons.menu_book_rounded, size: AppIconSize.xl, color: k.ink),
    );
    if (url == null) return ExcludeSemantics(child: glyph);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        child: Image.network(url!, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => glyph),
      ),
    );
  }
}

/// One lesson row: the kind's glyph (play = recorded, calendar = live), the name, and "recorded, 24 min" /
/// "live, Sunday 8 PM".
class PublishLessonRow extends StatelessWidget {
  const PublishLessonRow({super.key, required this.lesson});

  final PublishLesson lesson;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit.primaryTone;
    final meta = lesson.live
        ? [
            'v8q_live'.tr,
            if (lesson.at != null) '${AppTime.date(lesson.at!, pattern: 'EEEE')} ${AppTime.time(lesson.at!)}',
          ].join('، ')
        : [
            'v8q_recorded'.tr,
            if ((lesson.minutes ?? 0) > 0)
              countText(lesson.minutes!, ar1: 'دقيقة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 min', en: '{n} min'),
          ].join('، ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(children: [
        Container(
          width: AppTouch.min,
          height: AppTouch.min,
          decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Icon(lesson.live ? Icons.event_rounded : Icons.play_arrow_rounded, size: AppIconSize.md, color: k.ink),
        ),
        AppSpace.gapSm,
        Expanded(
          child: Text(lesson.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
        ),
        AppSpace.gapSm,
        Flexible(child: Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppType.meta(context))),
      ]),
    );
  }
}

/// The waiting course as the students will see it.
class PublishCourseCard extends StatelessWidget {
  const PublishCourseCard({super.key, required this.item, required this.now});

  final PublishItem item;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final who = [
      if (item.teacherName.isNotEmpty) item.teacherName,
      if (item.level != null) roadmapLevelLabel(item.level),
      if (item.type != null) 'v8q_type_${item.type}'.tr,
    ].join('، ');
    final badges = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
      AppStatusBadge(label: 'ow_pq_status_${item.status}'.tr, tone: AppTone.warning, dense: true),
      if (item.submittedAt != null) AppStatusBadge(label: publishSentText(item.submittedAt, now), dense: true),
    ]);
    final currency = AppCurrencyX.fromCode(item.currency);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PublishCover(url: item.imageUrl),
          AppSpace.gapMd,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(item.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.headline(context).copyWith(color: c.textDark)),
              if (who.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(who, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ],
              AppSpace.gapXs,
              badges,
            ]),
          ),
        ]),
        if (item.description.isNotEmpty) ...[
          AppSpace.gapMd,
          Text(item.description, maxLines: 6, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
        ],
        AppSpace.gapMd,
        Row(children: [
          Expanded(child: Text('v8q_lessons'.tr, style: AppType.section(context).copyWith(color: c.textDark))),
          Text(_lessonsLine(item), style: AppType.meta(context)),
        ]),
        if (item.lessons.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text('v8q_no_lessons'.tr, style: AppType.meta(context)),
          )
        else
          for (var i = 0; i < item.lessons.length; i++) ...[
            if (i > 0) Divider(height: AppSpace.xxs, thickness: AppBorder.hairline, color: c.kit.line),
            PublishLessonRow(lesson: item.lessons[i]),
          ],
        if (item.lessonsTotal > item.lessons.length)
          Text(
              countText(item.lessonsTotal - item.lessons.length,
                  ar1: 'ودرس تاني', ar2: 'ودرسين كمان', arFew: 'و{n} دروس كمان', arMany: 'و{n} درس كمان', en1: 'and 1 more lesson', en: 'and {n} more lessons'),
              style: AppType.meta(context)),
        if (item.prices.isNotEmpty) ...[
          AppSpace.gapMd,
          supFactGrid([
            for (final p in item.prices) SupFact(label: _planLabel(p.plan), value: coursePriceLabel(currency, p.price)),
          ], perRow: 3),
        ],
      ]),
    );
  }
}

/// One line of the checklist: done (tick) or missing (cross), what is checked, and what was found.
class PublishCheck {
  const PublishCheck(this.label, this.value, this.ok);

  final String label, value;
  final bool ok;
}

/// The reviewer's checklist of [item]: cover, description, lessons, prices, level, intro video.
List<PublishCheck> publishChecks(PublishItem item) {
  final chars = item.description.trim().length;
  return [
    PublishCheck('v8q_ck_cover'.tr, item.imageUrl != null ? 'v8q_ck_uploaded'.tr : 'v8q_ck_missing'.tr, item.imageUrl != null),
    PublishCheck(
        'v8q_ck_desc'.tr,
        chars == 0
            ? 'v8q_ck_missing'.tr
            : countText(chars, ar1: 'حرف واحد', ar2: 'حرفين', arFew: '{n} حروف', arMany: '{n} حرف', en1: '1 character', en: '{n} characters'),
        chars >= 80),
    PublishCheck(
        'v8q_lessons'.tr,
        countText(item.lessonsTotal, ar1: 'درس واحد', ar2: 'درسين', arFew: '{n} دروس', arMany: '{n} درس', en1: '1 lesson', en: '{n} lessons'),
        item.lessonsTotal > 0),
    PublishCheck(
        'v8q_ck_prices'.tr,
        item.prices.isEmpty
            ? 'free'.tr
            : countText(item.prices.length, ar1: 'باقة واحدة', ar2: 'باقتين', arFew: '{n} باقات', arMany: '{n} باقة', en1: '1 plan', en: '{n} plans'),
        true),
    PublishCheck('v8q_ck_level'.tr, item.level == null ? 'v8q_ck_missing'.tr : roadmapLevelLabel(item.level), item.level != null),
    PublishCheck('v8q_ck_video'.tr, item.hasIntroVideo ? 'v8q_ck_there'.tr : 'v8q_ck_missing'.tr, item.hasIntroVideo),
  ];
}

class PublishChecklist extends StatelessWidget {
  const PublishChecklist({super.key, required this.checks});

  final List<PublishCheck> checks;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = checks.where((x) => x.ok).length;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Semantics(header: true, child: Text('v8q_checklist'.tr, style: AppType.section(context).copyWith(color: c.textDark))),
          ),
          AppStatusBadge(
            label: 'v8q_of'.tr.replaceAll('{a}', '$done').replaceAll('{b}', '${checks.length}'),
            tone: done == checks.length ? AppTone.success : AppTone.warning,
            dense: true,
          ),
        ]),
        AppSpace.gapSm,
        for (var i = 0; i < checks.length; i++) ...[
          if (i > 0) Divider(height: AppSpace.xxs, thickness: AppBorder.hairline, color: c.kit.line),
          _CheckRow(check: checks[i]),
        ],
      ]),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check});

  final PublishCheck check;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = appKitTone(context, check.ok ? AppTone.success : AppTone.danger);
    return Semantics(
      label: '${check.label}: ${check.value}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Row(children: [
          Container(
            width: AppIconSize.xl,
            height: AppIconSize.xl,
            decoration: BoxDecoration(color: k.tint, shape: BoxShape.circle),
            child: Icon(check.ok ? Icons.check_rounded : Icons.close_rounded, size: AppIconSize.sm, color: k.ink),
          ),
          AppSpace.gapSm,
          Expanded(child: Text(check.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark))),
          AppSpace.gapSm,
          Flexible(child: Text(check.value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppType.meta(context))),
        ]),
      ),
    );
  }
}

/// The decision: publish it for the students, or write the changes to make and send it back to the teacher.
class PublishDecision extends StatefulWidget {
  const PublishDecision({super.key, required this.onApprove, required this.onReject, this.busy = false});

  final VoidCallback onApprove;
  final ValueChanged<String> onReject;
  final bool busy;

  @override
  State<PublishDecision> createState() => _PublishDecisionState();
}

class _PublishDecisionState extends State<PublishDecision> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ready = _note.text.trim().length >= 3;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppButton.primary(
          key: const ValueKey('publish_queue.approve'),
          label: 'v8q_publish'.tr,
          icon: Icons.visibility_rounded,
          expand: true,
          busy: widget.busy,
          onPressed: widget.busy ? null : widget.onApprove,
        ),
        AppSpace.gapMd,
        Text('v8q_or_changes'.tr, style: AppType.section(context).copyWith(color: c.textDark)),
        AppSpace.gapXs,
        AppField(
          key: const ValueKey('publish_queue.reason'),
          controller: _note,
          label: 'ow_pq_reason'.tr,
          hint: 'v8q_changes_hint'.tr,
          maxLines: 3,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
        ),
        AppSpace.gapXs,
        AppButton.danger(
          key: const ValueKey('publish_queue.reject'),
          dangerOutline: true,
          label: 'v8q_send_back'.tr,
          icon: Icons.undo_rounded,
          expand: true,
          onPressed: widget.busy || !ready ? null : () => widget.onReject(_note.text.trim()),
        ),
      ]),
    );
  }
}

/// One waiting course with its checklist and the decision: side by side on a wide window (the course first), one
/// under the other on a phone.
class PublishReviewBlock extends StatelessWidget {
  const PublishReviewBlock({
    super.key,
    required this.item,
    required this.now,
    required this.onApprove,
    required this.onReject,
    this.busy = false,
  });

  final PublishItem item;
  final DateTime now;
  final VoidCallback onApprove;
  final ValueChanged<String> onReject;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final course = PublishCourseCard(item: item, now: now);
    final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      PublishChecklist(checks: publishChecks(item)),
      AppSpace.gapMd,
      PublishDecision(key: ValueKey('publish_queue.decision.${item.courseId}'), onApprove: onApprove, onReject: onReject, busy: busy),
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < AppWidth.reading.max) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [course, AppSpace.gapMd, side]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 3, child: course),
        AppSpace.gapMd,
        Expanded(flex: 2, child: side),
      ]);
    });
  }
}
