// lib/features/org/home_org_mix.dart
//
// The organization part of the student / teacher home, sized by GET /api/v1/home/mix:
//   org_weight 10  not in any organization          → the slim "join your university" card only
//   org_weight 50  organization + independent courses → organizations card + 2 latest news
//   org_weight 70  organization only                  → a full block: each organization, 3 news, quick actions
// "required" items (mandatory forms, terms to accept) open in a sheet by themselves — once per app session.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../admin/admin_common.dart';
import 'org_common.dart';
import 'org_providers.dart' show orgBase;
import 'org_member_pages.dart' show OrgHomeEntry;
import 'org_member_parts.dart' show MemberRow;
import 'org_member_space.dart' show OrgFormFillScreen;
import 'org_terms_pages.dart' show TermCard;
import 'org_availability_pages.dart' show AvailabilityRequestScreen;
import 'org_academic_pages.dart' show MyAcademicPathPage;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/core/startup_gate.dart';
import '../admin/admin_list.dart' show IconBadge;

/// "My academic path" as a pushed page of its own (the required "choose your department" step opens it).
Route<void> academicPathRoute(int orgId) => MaterialPageRoute<void>(
      builder: (context) => BasePage(
        useWebCard: true,
        maxWith: 760,
        child: Column(children: [
          AppPageHeader(title: t('مساري الأكاديمي', 'My academic path'), icon: Icons.route_rounded, onBack: () => Navigator.of(context).maybePop()),
          Expanded(child: MyAcademicPathPage(orgId: orgId)),
        ]),
      ),
    );

class HomeOrgMix extends StatefulWidget {
  const HomeOrgMix({super.key, this.showJoin = true});

  /// False: the "required from you" sheet and the blocking availability request only, no "Join your university"
  /// entry (the student home, whose entry moved to the More page: v11 P5).
  final bool showJoin;

  @override
  State<HomeOrgMix> createState() => _HomeOrgMixState();
}

class _HomeOrgMixState extends State<HomeOrgMix> {
  static bool _requiredShown = false;   // once per app session
  static bool _blockingOpen = false;
  Map<String, dynamic>? _mix;
  Object? _error; // the load failed and nothing is on screen yet: a compact Retry instead of a vanished block

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await StartupGate.ready; // the home first (D-1930)
      final r = await ApiClient().get('/api/v1/home/mix');
      if (!mounted || r is! Map) return;
      final mix = Map<String, dynamic>.from(r);
      setState(() {
        _mix = mix;
        _error = null;
      });
      // (organization news now lives on the organization's own home tab — no feed call here)
      final req = asMapList(mix['required']);
      // BLOCKING: availability requests open as a frozen screen until submitted (every time, not once per session)
      final block = req.where((x) => x['kind'] == 'availability').toList();
      if (block.isNotEmpty && !_blockingOpen && mounted) {
        _blockingOpen = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          for (final b in block) {
            if (!mounted) break;
            await Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => AvailabilityRequestScreen(requestId: asInt(b['id']))));
          }
          _blockingOpen = false;
          _load();
        });
        return;
      }
      req.removeWhere((x) => x['kind'] == 'availability');
      if (req.isNotEmpty && !_requiredShown && mounted) {
        _requiredShown = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _showRequired(req));
      }
    } catch (e) {
      if (mounted && _mix == null) setState(() => _error = e);
    }
  }

  Future<void> _showRequired(List<Map<String, dynamic>> req) async {
    await showAdminSheet<void>(context, (ctx) {
      final c = ctx.colors;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SheetHeader(t('مطلوب منك', 'Needs your action')),
          Text(t('مؤسستك تحتاج منك هذه الخطوات — تأخذ دقيقة واحدة.', 'Your institution needs these from you. It takes a minute.'),
              style: AppType.body(ctx).copyWith(color: c.textMedium)),
          AppSpace.gapSm,
          for (final r in req)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: MemberRow(
                icon: r['kind'] == 'form' ? Icons.edit_document : (r['kind'] == 'department_choice' ? Icons.how_to_vote_rounded : Icons.gavel_rounded),
                tone: c.warning,
                title: '${r['title']}',
                subtitle: r['kind'] == 'form' ? t('نموذج إلزامي', 'Mandatory form')
                    : (r['kind'] == 'department_choice' ? t('اختر قسمك العلمي', 'Choose your department') : t('لائحة تحتاج موافقتك', 'Needs your agreement')),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (r['kind'] == 'platform') {
                    await showPlatformRequirement(context, r);
                  } else if (r['kind'] == 'department_choice') {
                    await Navigator.of(context).push(academicPathRoute(asInt(r['org_id'])));
                  } else if (r['kind'] == 'form') {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrgFormFillScreen(formId: asInt(r['id']))));
                  } else {
                    final t0 = await ApiClient().get('$orgBase/public/${r['org_id']}/terms');
                    final item = asMapList((t0 as Map)['items']).where((x) => x['id'] == r['id']).toList();
                    if (item.isNotEmpty && mounted) {
                      await showAdminSheet<void>(context, (c2) => SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
                          child: TermCard(item: item.first, onAcked: () => Navigator.pop(c2))));
                    }
                  }
                  _requiredShown = false;
                  _load();
                },
              ),
            ),
        ]),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = _mix;
    final weight = asInt(m?['org_weight']);
    // "Needs your action" lives in ONE place: the unified inbox entry (InboxEntry) above this block.
    // Here only the "join your university" entry for people outside any organization; the organization itself
    // lives in its own home tab.
    if (!widget.showJoin) return const SizedBox.shrink();
    if (m == null && _error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: AppErrorState(
            compact: true,
            message: appErrorMessage(_error),
            onRetry: () {
              setState(() => _error = null);
              _load();
            }),
      );
    }
    if (m == null || weight <= 10) return const OrgHomeEntry();
    return const SizedBox.shrink();
  }
}


/// A requirement from the platform: read it, then "I agree" (ack) or "Got it" (info).
Future<void> showPlatformRequirement(BuildContext context, Map<String, dynamic> r) async {
  await showAdminSheet<void>(context, (ctx) {
    final c = ctx.colors;
    final ack = r['ack_kind'] != 'info';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(ack ? Icons.fact_check_rounded : Icons.info_rounded, ack ? c.warning : c.primary, size: 46),
          AppSpace.gapSm,
          Expanded(child: Text('${r['title']}', style: AppType.section(ctx))),
        ]),
        if ('${r['body'] ?? ''}'.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: Text('${r['body']}', style: AppType.body(ctx).copyWith(color: c.textMedium))),
        if ('${r['link_url'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppPill(label: t('فتح الرابط', 'Open the link'), icon: Icons.open_in_new_rounded, onTap: () => openFileUrl('${r['link_url']}')),
            ),
          ),
        AppSpace.gapMd,
        AppButton.primary(
          expand: true,
          size: AppButtonSize.lg,
          onPressed: () async {
            try {
              await ApiClient().post('/api/v1/requirements/${r['id']}/ack');
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (e) {
              showAppNotice(appErrorMessage(e), error: true);
            }
          },
          icon: ack ? Icons.check_rounded : Icons.thumb_up_alt_rounded,
          label: ack ? t('قرأت وأوافق', 'I have read and agree') : t('تم الاطلاع', 'Got it'),
        ),
      ]),
    );
  });
}
