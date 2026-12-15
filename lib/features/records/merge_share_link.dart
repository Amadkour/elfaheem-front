// lib/features/records/merge_share_link.dart — the fourth place a merged video can go: a quick share link
// (teacher-home C3). The SAME guest link as a lesson video's (D-841: https://…/s/video/v_<secret>, the same public
// page and routes), made on the Studio DRAFT itself, so the video is shared without being published in the course.
//
//   GET    /api/v1/studio/drafts/{did}/guest-links            → MaterialGuestLinks {draft_id, links, enabled}
//   POST   /api/v1/studio/drafts/{did}/guest-links            {expires_days: 1|7|30|null} → + created
//   DELETE /api/v1/studio/drafts/{did}/guest-links/{lid}      → the list (that link stops at once, even mid-play)
//
// The draft keeps its file while a link lives (the server answers 409 material_draft_shared to a discard), and a
// link stops when the draft is published (share the published video from its class then). Kill switches
// `materials.merge_link` AND `materials.guest_link` (either one hides the destination). No download in any app;
// screenshots are blocked in the phone apps, which a browser cannot do — the sheet says so in one line.
//
//   RemoteMergeShareLinkApi     the three calls
//   MergeLinkExpiryPicker       how long a new link works (1 · 7 · 30 days · never; 7 by default)
//   MergeShareLinkPanel         the made link: the address, views, its expiry, Copy · Share · Revoke
//
// Both widgets are plain values (test/ui/course_merge_test.dart pumps them with the layout harness). Strings:
// `vmerge_link_*` (assets/translation.json). API tests: test/org/merge_share_link_api_test.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart';

/// The kill switch of the quick share link on a merged draft (feature catalog `materials.merge_link`).
const kMergeLinkFeatureKey = 'materials.merge_link';

/// A new link's default life, in days.
const kMergeLinkDefaultDays = 7;

/// The destination shows: both switches are on for this person's platform.
bool get mergeShareLinkOn =>
    !AppConfig.disableList.contains(kMergeLinkFeatureKey) && !AppConfig.disableList.contains(kMaterialGuestLinkKey);

/// The live links of a list (not expired), newest first as the server sends them.
List<MaterialGuestLink> liveMergeLinks(MaterialGuestLinks l) => [for (final x in l.links) if (!x.expired) x];

/// A refusal of the link calls in the person's language. A code the app does not know shows the server's own
/// words (they come in the person's language), e.g. why a draft with a live link cannot be discarded.
String mergeLinkErrorText(Object e) {
  final ex = ApiException.from(e);
  return switch (ex.code) {
    'material_draft_not_ready' => 'vmerge_err_draft_not_ready'.tr,
    'material_draft_published' => 'vmerge_err_link_published'.tr,
    'feature_disabled' => 'vmerge_err_link_off'.tr,
    'material_draft_shared' => ex.message,
    _ => materialGuestErrorText(e),
  };
}

abstract class MergeShareLinkApi {
  Future<MaterialGuestLinks> list(int draftId);
  Future<MaterialGuestLinks> create(int draftId, {int? expiresDays = kMergeLinkDefaultDays, bool shareOnly = false});
  Future<MaterialGuestLinks> revoke(int draftId, int linkId);
}

class RemoteMergeShareLinkApi implements MergeShareLinkApi {
  RemoteMergeShareLinkApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  String _base(int draftId) => '/api/v1/studio/drafts/$draftId/guest-links';

  @override
  Future<MaterialGuestLinks> list(int draftId) async => MaterialGuestLinks.fromJson(asMap(await _api.get(_base(draftId))));

  @override
  Future<MaterialGuestLinks> create(int draftId, {int? expiresDays = kMergeLinkDefaultDays, bool shareOnly = false}) async =>
      MaterialGuestLinks.fromJson(
          asMap(await _api.post(_base(draftId), body: {'expires_days': expiresDays, if (shareOnly) 'share_only': true})));

  @override
  Future<MaterialGuestLinks> revoke(int draftId, int linkId) async =>
      MaterialGuestLinks.fromJson(asMap(await _api.delete('${_base(draftId)}/$linkId')));
}

/// The one honest line under the link: what the link prevents, and what a browser cannot.
class MergeLinkHonestLine extends StatelessWidget {
  const MergeLinkHonestLine({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.hair),
        child: Icon(Icons.shield_outlined, size: AppIconSize.sm, color: c.textLight),
      ),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Text('vmerge_link_honest'.tr, key: const ValueKey('vmerge.link.honest'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ),
    ]);
  }
}

/// How long a new link works: four chips and the honest line.
class MergeLinkExpiryPicker extends StatelessWidget {
  const MergeLinkExpiryPicker({super.key, this.expiresDays = kMergeLinkDefaultDays, this.busy = false, this.onExpiry});

  final int? expiresDays;
  final bool busy;
  final ValueChanged<int?>? onExpiry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('vmerge_link_expiry'.tr, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final d in materialGuestExpiries)
          AppChip(
            key: ValueKey('vmerge.link.expiry.${d ?? 'never'}'),
            label: materialGuestExpiryLabel(d),
            selected: d == expiresDays,
            onTap: busy || onExpiry == null ? null : () => onExpiry!(d),
          ),
      ]),
      const SizedBox(height: AppSpace.sm),
      const MergeLinkHonestLine(),
    ]);
  }
}

/// The made link: the address (LTR), how often it was opened, until when it works, then Copy · Share · Revoke.
class MergeShareLinkPanel extends StatelessWidget {
  const MergeShareLinkPanel({super.key, required this.link, this.busy = false, this.onCopy, this.onShare, this.onRevoke});

  final MaterialGuestLink link;
  final bool busy;
  final VoidCallback? onCopy;

  /// Null: no share sheet here (the web copies instead).
  final VoidCallback? onShare;
  final VoidCallback? onRevoke;

  String get _views => link.openedAt == null && link.views == 0
      ? 'vmerge_link_not_opened'.tr
      : countText(link.views, ar1: 'مشاهدة واحدة', ar2: 'مشاهدتان', arFew: '{n} مشاهدات', arMany: '{n} مشاهدة', en1: '1 view', en: '{n} views');

  String get _until {
    final e = link.expiresAt;
    return e == null ? 'vmerge_link_never'.tr : 'vmerge_link_until'.tr.replaceAll('{date}', AppTime.date(e));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final address = link.link.replaceFirst(RegExp('^https?://'), '');
    return Container(
      key: ValueKey('vmerge.link.panel.${link.id}'),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.link_rounded, size: AppIconSize.md, color: c.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                address,
                key: const ValueKey('vmerge.link.address'),
                maxLines: 1,
                style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Text('$_views · $_until', key: const ValueKey('vmerge.link.facts'), style: AppType.meta(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppPill(key: const ValueKey('vmerge.link.copy'), icon: Icons.copy_rounded, label: 'vmerge_link_copy'.tr, onTap: busy ? null : onCopy),
          if (onShare != null)
            AppPill(key: const ValueKey('vmerge.link.share'), icon: Icons.share_outlined, label: 'vmerge_link_share'.tr, onTap: busy ? null : onShare),
          AppPill(
            key: const ValueKey('vmerge.link.revoke'),
            icon: Icons.link_off_rounded,
            label: 'vmerge_link_revoke'.tr,
            color: c.danger,
            onTap: busy ? null : onRevoke,
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        const MergeLinkHonestLine(),
      ]),
    );
  }
}
