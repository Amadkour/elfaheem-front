// lib/features/org/org_more_entry.dart
//
// The "join your university" card of the student's More page (P5-M): plain values, no provider, so the layout
// harness and the review renders draw it as it is. The page owns the memberships (OrgMembershipProvider) and hands
// [orgMoreOf] their list; the card draws one of three states:
//   none     prominent: a tinted card with the page's ONE filled button
//   pending  a slim row: "your request is under review"
//   member   a slim row: the organization's name (and how many, when more than one)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

enum OrgMoreState { none, pending, member }

/// Which state the card is in. Loaded: an active membership wins, then a pending request, else none. Not loaded yet:
/// a seed from the app mode's live organizations counts as a member (so a member never sees the join card flash).
({OrgMoreState state, Map<String, dynamic>? org, int count}) orgMoreOf({
  required bool loaded,
  required List<Map<String, dynamic>> mine,
  required List<Map<String, dynamic>> seed,
}) {
  Map<String, dynamic>? orgOf(Map<String, dynamic> m) {
    final o = m['organization'];
    return o is Map ? Map<String, dynamic>.from(o) : null;
  }

  if (!loaded) {
    if (seed.isEmpty) return (state: OrgMoreState.none, org: null, count: 0);
    return (state: OrgMoreState.member, org: orgOf(seed.first), count: seed.length);
  }
  final active = mine.where((m) => m['status'] == 'active').toList();
  if (active.isNotEmpty) return (state: OrgMoreState.member, org: orgOf(active.first), count: active.length);
  if (mine.any((m) => m['status'] == 'pending')) return (state: OrgMoreState.pending, org: null, count: 0);
  return (state: OrgMoreState.none, org: null, count: 0);
}

/// A member's or a pending request's organization as a box of the More grid (the join prompt stays a card).
AppMoreBox? orgMoreBox({
  required OrgMoreState state,
  String? orgName,
  IconData? orgIcon,
  int orgCount = 0,
  required VoidCallback onTap,
}) {
  if (state == OrgMoreState.none) return null;
  final member = state == OrgMoreState.member;
  var sub = member ? 'stu_more_org_member_sub'.tr : 'stu_more_org_pending_sub'.tr;
  if (member && orgCount > 1) {
    final n = countText(orgCount,
        ar1: 'مؤسسة واحدة', ar2: 'مؤسستان', arFew: '{n} مؤسسات', arMany: '{n} مؤسسة', en1: '1 organization', en: '{n} organizations');
    sub = '${appDigits(n)} · $sub';
  }
  return AppMoreBox(
    id: 'org',
    key: const ValueKey('more.org.row'),
    icon: member ? (orgIcon ?? Icons.account_balance_outlined) : Icons.hourglass_top_rounded,
    title: member ? (orgName ?? '') : 'stu_more_org_pending_title'.tr,
    meta: sub,
    featureKeys: const ['student_home.org'],
    onTap: onTap,
  );
}

class OrgMoreCard extends StatelessWidget {
  const OrgMoreCard({
    super.key,
    required this.state,
    this.orgName,
    this.orgIcon,
    this.orgCount = 0,
    required this.onTap,
  });

  final OrgMoreState state;
  final String? orgName;
  final IconData? orgIcon;
  final int orgCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (state == OrgMoreState.none) return _join(context);

    final member = state == OrgMoreState.member;
    final title = member ? (orgName ?? '') : 'stu_more_org_pending_title'.tr;
    var sub = member ? 'stu_more_org_member_sub'.tr : 'stu_more_org_pending_sub'.tr;
    if (member && orgCount > 1) {
      final n = countText(orgCount,
          ar1: 'مؤسسة واحدة',
          ar2: 'مؤسستان',
          arFew: '{n} مؤسسات',
          arMany: '{n} مؤسسة',
          en1: '1 organization',
          en: '{n} organizations');
      sub = '${appDigits(n)} · $sub';
    }
    final tone = member ? c.kit.primaryTone : c.kit.warn;
    return Semantics(
      button: true,
      label: '$title, $sub',
      onTap: onTap,
      excludeSemantics: true,
      child: AppCard(
        key: const ValueKey('more.org.row'),
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(children: [
          AppIconBox(
            icon: member ? (orgIcon ?? Icons.account_balance_outlined) : Icons.hourglass_top_rounded,
            tone: tone,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
              const SizedBox(height: AppSpace.xxs),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
        ]),
      ),
    );
  }

  Widget _join(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.hotTone;
    return AppCard(
      key: const ValueKey('more.org.join'),
      variant: AppCardVariant.tint,
      tone: tone,
      highlight: true,
      child: LayoutBuilder(builder: (context, box) {
        final cta = AppButton.hot(
          key: const ValueKey('more.org.join.cta'),
          label: 'stu_more_org_join_cta'.tr,
          size: AppButtonSize.md,
          onPressed: onTap,
        );
        final texts = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('stu_more_org_join_title'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
          const SizedBox(height: AppSpace.xxs),
          Text('stu_more_org_join_sub'.tr, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]);
        final icon = AppIconBox(icon: Icons.account_balance_outlined, tone: tone, solid: true);
        if (box.maxWidth >= Breakpoints.mobile) {
          return Row(children: [
            icon,
            const SizedBox(width: AppSpace.sm),
            Expanded(child: texts),
            const SizedBox(width: AppSpace.md),
            cta,
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            icon,
            const SizedBox(width: AppSpace.sm),
            Expanded(child: texts),
          ]),
          const SizedBox(height: AppSpace.sm),
          Align(alignment: AlignmentDirectional.centerStart, child: cta),
        ]);
      }),
    );
  }
}
