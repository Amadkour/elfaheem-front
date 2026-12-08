// lib/features/quran/admin/quran_admin_page.dart — SUPER ADMIN: verify and review Quran teachers (Learning Hub
// Phase 6, D-1347 / D-1350). Without it, switching `quran.teacher_verification_required` or
// `quran.content_review_required` on would hide every teacher for good.
//
//   GET  /api/v1/admin/quran/teachers[?status=pending|published|draft] the cards (super admin); the page asks once
//                                                                      without a status and filters by tab
//   POST /api/v1/admin/quran/teachers/{id}/verify {verified}           verify / remove the verification
//   POST /api/v1/admin/quran/teachers/{id}/review {approve}            a pending card: approve / return to draft
//
//   QuranAdminPage         redesign A2x/l (reference row 041, AdmContent quran): the role's hero with the four
//                          counts, the status tabs on it, the cards three to a row; every action asks first
//   QuranAdminTeacherCard  one teacher over plain values (tested by the layout harness)
//
// Entry: the admin services hub (super admin, hidden with `student_tab_quran`) and the module switches page under
// the two Quran flags.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/features/admin/adm_frame.dart';
import 'package:flutter_education_app/features/admin/adm_kit.dart' show AdmPage;
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry, t;
import 'package:flutter_education_app/features/admin/sup/sup_parts_f.dart' show supGrid;
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranErrorText;
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart' show TeacherReviewPage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teacherOnboardingOff;

/// The three admin calls (a fake one in tests).
class QuranAdminApi {
  QuranAdminApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  /// The cards of one status, or every card when [status] is null.
  Future<List<QuranTeacher>> teachers(String? status) async {
    final r = await _api.get('/api/v1/admin/quran/teachers', queryParams: {'status': ?status});
    final items = r is Map ? r['items'] : null;
    return [
      for (final j in (items is List ? items : const []))
        if (j is Map) QuranTeacher.fromJson(Map<String, dynamic>.from(j)),
    ];
  }

  Future<void> verify(int teacherId, bool verified) =>
      _api.post('/api/v1/admin/quran/teachers/$teacherId/verify', body: {'verified': verified});

  Future<void> review(int teacherId, bool approve) =>
      _api.post('/api/v1/admin/quran/teachers/$teacherId/review', body: {'approve': approve});
}

/// The status tabs, in order.
const List<String> kQuranAdminStatuses = ['pending', 'published', 'draft'];

class QuranAdminPage extends StatefulWidget {
  const QuranAdminPage({super.key, this.api, this.initialStatus = 'pending'});

  final QuranAdminApi? api;
  final String initialStatus;

  @override
  State<QuranAdminPage> createState() => _QuranAdminPageState();
}

class _QuranAdminPageState extends State<QuranAdminPage> {
  late final QuranAdminApi _api = widget.api ?? QuranAdminApi();
  late int _tab = kQuranAdminStatuses.contains(widget.initialStatus) ? kQuranAdminStatuses.indexOf(widget.initialStatus) : 0;

  /// Every card (one call, the server's cap of 200): the tabs filter it, the hero counts it.
  List<QuranTeacher>? _all;
  String? _error;
  int? _busyId;

  String get _status => kQuranAdminStatuses[_tab];

  int _count(String status) => (_all ?? const <QuranTeacher>[]).where((p) => p.status == status).length;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final items = await _api.teachers(null);
      if (!mounted) return;
      setState(() {
        _all = items;
        
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = quranErrorText(e));
    }
  }

  Future<void> _act(QuranTeacher p, String action) async {
    final (message, danger) = switch (action) {
      'verify' => (t('توثيق ${p.name}؟ سيظهر للطلاب حين يُشترط التوثيق.', 'Verify ${p.name}? They show to students when verification is required.'), false),
      'unverify' => (t('إزالة توثيق ${p.name}؟ يختفي من القائمة حين يُشترط التوثيق.', 'Remove the verification of ${p.name}? They leave the list when verification is required.'), true),
      'approve' => (t('نشر بطاقة ${p.name}؟', 'Publish the card of ${p.name}?'), false),
      _ => (t('إعادة بطاقة ${p.name} إلى المسودة؟', 'Return the card of ${p.name} to draft?'), true),
    };
    if (!await appConfirm(context, message: message, danger: danger)) return;
    setState(() => _busyId = p.userId);
    try {
      switch (action) {
        case 'verify':
          await _api.verify(p.userId, true);
        case 'unverify':
          await _api.verify(p.userId, false);
        case 'approve':
          await _api.review(p.userId, true);
        default:
          await _api.review(p.userId, false);
      }
      showAppNotice(t('تم الحفظ', 'Saved'));
      if (mounted) await _load();
    } catch (e) {
      showAppNotice(quranErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  String _headline() {
    final n = _count('pending');
    return countText(n,
        ar0: 'a2l_q_head_0'.tr,
        ar1: 'a2l_q_head_1'.tr,
        ar2: 'a2l_q_head_2'.tr,
        arFew: 'a2l_q_head_few'.tr,
        arMany: 'a2l_q_head_many'.tr,
        en0: 'a2l_q_head_0'.tr,
        en1: 'a2l_q_head_1'.tr,
        en: 'a2l_q_head_few'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final items = all?.where((p) => p.status == _status).toList();
    final Widget list;
    if (_error != null && all == null) {
      list = ErrorRetry(message: _error!, onRetry: _load);
    } else if (items == null) {
      list = const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
    } else if (items.isEmpty) {
      list = AppEmpty(
        icon: Icons.menu_book_rounded,
        title: switch (_status) {
          'pending' => t('لا بطاقات بانتظار المراجعة', 'No cards waiting for review'),
          'published' => t('لا بطاقات منشورة', 'No published cards'),
          _ => t('لا مسودات', 'No drafts'),
        },
      );
    } else {
      // the reference's three cards to a row on a wide window, one under the other on a phone
      list = LayoutBuilder(
        builder: (context, box) => supGrid(box.maxWidth, [
          for (final p in items)
            QuranAdminTeacherCard(
              key: ValueKey('quran.admin.${p.userId}'),
              teacher: p,
              busy: _busyId == p.userId,
              onVerify: (v) => _act(p, v ? 'verify' : 'unverify'),
              onReview: p.status == 'pending' ? (approve) => _act(p, approve ? 'approve' : 'draft') : null,
            ),
        ], cell: AppWidth.chip * 1.8),
      );
    }
    final loaded = all != null;
    return AdmPage(
      width: AppWidth.full,
      ride: true,
      title: t('معلمو القرآن', 'Quran teachers'),
      kicker: t('معلمو القرآن', 'Quran teachers'),
      headline: loaded ? _headline() : t('معلمو القرآن', 'Quran teachers'),
      subtitle: 'a2l_q_line'.tr,
      icon: Icons.verified_user_rounded,
      helpPageId: 'admin.quran',
      onRefresh: _load,
      // the four figures of the reference, all counted from the one list
      stats: loaded
          ? [
              AppHeroStat(value: appNumber(_count('pending')), label: t('بانتظار المراجعة', 'Waiting for review')),
              AppHeroStat(value: appNumber(_count('published')), label: t('منشورة', 'Published')),
              AppHeroStat(value: appNumber(all.where((p) => p.verified).length), label: t('موثّق', 'Verified')),
              AppHeroStat(value: appNumber(_count('draft')), label: t('مسودات', 'Drafts')),
            ]
          : const [],
      body: AdmSplit(
        children: (context, _) => [
          AdmListCard(children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.xs,
              children: [
                AppTabs(
                  hug: true,
                  index: _tab,
                  onChanged: (i) => i == _tab ? null : setState(() => _tab = i),
                  items: [
                    AppTabItem('${t('بانتظار المراجعة', 'Pending')}${loaded && _count('pending') > 0 ? ' ${appNumber(_count('pending'))}' : ''}'),
                    AppTabItem(t('منشورة', 'Published')),
                    AppTabItem(t('مسودات', 'Drafts')),
                  ],
                ),
                // one review for every teacher (D-1665): documents, approve and reject are on Teacher review; a card
                // approved there shows here as published, and this page adds the Quran "verified" badge
                if (!teacherOnboardingOff())
                  AdmLink(
                    key: const ValueKey('quran.admin.teacher_review'),
                    label: 'a2l_q_review_note'.tr,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TeacherReviewPage())),
                  ),
              ],
            ),
            list,
          ]),
        ],
      ),
    );
  }
}

/// "11 years teaching" (v9).
String quranYearsText(int n) => countText(n,
    ar1: 'سنة تدريس', ar2: 'سنتا تدريس', arFew: '{n} سنوات تدريس', arMany: '{n} سنة تدريس', en1: '1 year teaching', en: '{n} years teaching');

/// One teacher card with its actions (the reference's `.qcard`): the avatar, the name and who they teach, the
/// verified badge; the ijazah in its own box; the goals as chips; Approve and publish (a pending card) and the
/// verification at the bottom. [onReview] is null unless the card is pending (the server reviews only those).
class QuranAdminTeacherCard extends StatelessWidget {
  const QuranAdminTeacherCard({
    super.key,
    required this.teacher,
    required this.onVerify,
    this.onReview,
    this.busy = false,
  });

  final QuranTeacher teacher;
  final ValueChanged<bool> onVerify;
  final ValueChanged<bool>? onReview;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = teacher;
    // the reference's line: the recitation and the years of teaching first (v9, when the teacher said them)
    final who = [
      if ((p.riwaya ?? '').trim().isNotEmpty) p.riwaya!.trim(),
      if (p.gender != null) quranGenderLabel(p.gender),
      ...p.sessionTypes.map(quranSessionLabel),
      if ((p.yearsExperience ?? 0) > 0) quranYearsText(p.yearsExperience!),
    ].join(t('، ', ', '));
    final ijazah = (p.ijazah ?? '').trim();
    final verify = p.verified
        ? AppButton.secondary(
            key: ValueKey('quran.admin.unverify.${p.userId}'),
            label: t('إزالة التوثيق', 'Remove verification'),
            size: AppButtonSize.sm,
            onPressed: busy ? null : () => onVerify(false),
          )
        : AppButton.secondary(
            key: ValueKey('quran.admin.verify.${p.userId}'),
            label: 'a2l_q_verify'.tr,
            size: AppButtonSize.sm,
            busy: busy && onReview == null,
            onPressed: busy ? null : () => onVerify(true),
          );
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          // the initial of the name, not of its title ("أ.", "د.")
          AdmAvatar(name: p.name.replaceFirst(RegExp(r'^\S{1,3}\.\s*'), ''), url: p.avatarUrl, seed: p.userId, size: AppTouch.min - AppSpace.xxs),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              AutoDirText(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
              if (who.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(who, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ],
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          AppStatusBadge(
            label: p.verified ? t('موثّق', 'Verified') : t('غير موثّق', 'Not verified'),
            tone: p.verified ? AppTone.success : AppTone.warning,
            dense: true,
          ),
        ]),
        if (ijazah.isNotEmpty) ...[
          AppSpace.gapSm,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              color: c.kit.accent(AppAccent.sky).tint.withValues(alpha: .35),
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: c.divider, width: AppBorder.hairline),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(t('الإجازة', 'Ijazah'), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
              AutoDirText(ijazah, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            ]),
          ),
        ],
        if (p.goals.isNotEmpty) ...[
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final g in p.goals) AppStatusBadge(label: quranGoalLabel(g), tone: AppTone.neutral, dense: true),
          ]),
        ],
        AppSpace.gapSm,
        if (onReview == null)
          Align(alignment: AlignmentDirectional.centerStart, child: verify)
        else
          Row(children: [
            Expanded(
              child: AppButton.primary(
                key: ValueKey('quran.admin.approve.${p.userId}'),
                label: t('اعتمد وانشر', 'Approve and publish'),
                icon: MediaQuery.sizeOf(context).width < AppWidth.strip + AppWidth.chip ? null : Icons.check_rounded,
                size: AppButtonSize.sm,
                busy: busy,
                expand: true,
                onPressed: busy ? null : () => onReview!(true),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.chip * .7), child: verify),
            // the card back to its teacher as a draft: kept, one tap behind the card's menu
            PopupMenuButton<int>(
              key: ValueKey('quran.admin.more.${p.userId}'),
              tooltip: t('المزيد', 'More'),
              enabled: !busy,
              onSelected: (_) => onReview!(false),
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: ValueKey('quran.admin.draft.${p.userId}'),
                  value: 0,
                  child: Row(children: [
                    const Icon(DirIcons.undo, size: AppIconSize.md),
                    const SizedBox(width: AppSpace.sm),
                    Flexible(child: Text(t('إعادة للمسودة', 'Return to draft'))),
                  ]),
                ),
              ],
              child: SizedBox.square(
                dimension: AppTouch.min,
                child: Icon(Icons.more_vert_rounded, color: c.textLight, size: AppIconSize.md),
              ),
            ),
          ]),
      ]),
    );
  }
}
