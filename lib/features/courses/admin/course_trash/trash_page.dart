// lib/features/courses/admin/course_trash/trash_page.dart
//
// The Super Admin's "Deleted courses" page (D-260): the trash (restore / delete permanently) and the permanently
// deleted record. Data comes from CourseTrashApi; the drawing is in trash_widgets.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/config/app_config.dart' show Trans;

import 'package:flutter_education_app/features/admin/admin_common.dart' show Debouncer, t;
import 'package:flutter_education_app/features/courses/admin/course_students/cs_widgets.dart' show CsAsyncBody, CsPager;
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_api.dart';
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_models.dart';
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_widgets.dart';
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_f.dart' show supNumber;

String _err(Object e) {
  final ex = ApiException.from(e);
  return trashErrorText(ex.code, ex.message);
}

/// Restore [item] (the reference's 103): the dialog, then the call; true when it came back.
Future<bool> trashRestoreFlow(BuildContext context, CourseTrashApi api, TrashItem item) async {
  final picked = await showAppSheet<({String reason, bool withStudents})>(
    context,
    (ctx) => SingleChildScrollView(
      child: TrashRestoreForm(
        item: item,
        onCancel: () => Navigator.pop(ctx),
        onConfirm: (reason, withStudents) => Navigator.pop(ctx, (reason: reason, withStudents: withStudents)),
      ),
    ),
    width: AppConfirmDialog.maxWidth + AppSpace.xxl,
  );
  if (picked == null || !context.mounted) return false;
  try {
    final r = await api.restore(item.courseId, reason: picked.reason, withStudents: picked.withStudents);
    var text = r.legacy || !picked.withStudents
        ? t('تم استرجاع الدورة (دون طلابها)', 'The course was restored (without its students)')
        : t('تم استرجاع الدورة و${countText(r.studentsRestored, ar1: 'طالب واحد', ar2: 'طالبين', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students')}', 'The course was restored with ${r.studentsRestored} students');
    if (r.expiredMeanwhile > 0) {
      text += t('. انتهى اشتراك ${r.expiredMeanwhile} طالب أثناء حذف الدورة ويمكن تمديده من «الدورات والطلاب».',
          '. ${r.expiredMeanwhile} subscriptions ended while the course was deleted; they can be extended from Courses & students.');
    }
    showAppNotice(text);
    return true;
  } catch (e) {
    showAppNotice(_err(e), error: true);
    return false;
  }
}

/// Delete [d]'s course for good (the reference's 104): the dialog with the plan, then the call; true when done.
Future<bool> trashPurgeFlow(BuildContext context, CourseTrashApi api, TrashDetail d) async {
  final reason = await showAppSheet<String>(
    context,
    (ctx) => SingleChildScrollView(
      child: TrashPurgeForm(
        courseId: d.item.courseId,
        name: d.item.name,
        plan: d.plan,
        onCancel: () => Navigator.pop(ctx),
        onConfirm: (r) => Navigator.pop(ctx, r),
      ),
    ),
    width: AppConfirmDialog.maxWidth + AppSpace.xxl,
  );
  if (reason == null || !context.mounted) return false;
  try {
    final r = await api.purge(d.item.courseId, reason: reason, confirm: '${d.item.courseId}');
    showAppNotice(t('تم الحذف النهائي (${r.rowsRemoved} سجل)', 'Permanently deleted (${r.rowsRemoved} records)'));
    return true;
  } catch (e) {
    showAppNotice(_err(e), error: true);
    return false;
  }
}

class CourseTrashPage extends StatefulWidget {
  const CourseTrashPage({super.key, this.api});
  final CourseTrashApi? api;

  @override
  State<CourseTrashPage> createState() => _CourseTrashPageState();
}

class _CourseTrashPageState extends State<CourseTrashPage> {
  late final CourseTrashApi _api = widget.api ?? CourseTrashApi();
  final _search = TextEditingController();
  final _delay = Debouncer();

  int _tab = 0; // 0 trash · 1 permanently deleted
  String _q = '';
  int _pageNo = 1;
  TrashPage<TrashItem> _trash = const TrashPage();
  TrashPage<PurgedItem> _purged = const TrashPage();
  bool _loading = true;
  String? _error;
  int _seq = 0;

  /// How many courses were deleted for good (the hero's figure), read once with the page.
  int? _purgedTotal;

  @override
  void initState() {
    super.initState();
    _load();
    _loadPurgedTotal();
  }

  Future<void> _loadPurgedTotal() async {
    try {
      final d = await _api.purged(page: 1, size: 1);
      if (mounted) setState(() => _purgedTotal = d.total);
    } catch (_) {
      // the figure just stays away
    }
  }

  Future<void> _restore(TrashItem it) async {
    if (await trashRestoreFlow(context, _api, it)) _load();
  }

  Future<void> _purge(TrashItem it) async {
    TrashDetail d;
    try {
      d = await _api.detail(it.courseId);
    } catch (e) {
      showAppNotice(_err(e), error: true);
      return;
    }
    if (!mounted) return;
    if (await trashPurgeFlow(context, _api, d)) {
      _load();
      _loadPurgedTotal();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _delay.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_tab == 0) {
        final d = await _api.trash(q: _q, page: _pageNo);
        if (mounted && seq == _seq) setState(() => _trash = d);
      } else {
        final d = await _api.purged(q: _q, page: _pageNo);
        if (mounted && seq == _seq) setState(() => _purged = d);
      }
    } catch (e) {
      if (mounted && seq == _seq) setState(() => _error = _err(e));
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  void _setTab(int i) {
    if (i == _tab) return;
    _tab = i;
    _pageNo = 1;
    _load();
  }

  void _setPage(int p) {
    _pageNo = p;
    _load();
  }

  void _setSearch(String v) {
    _q = v;
    _pageNo = 1;
    _load();
  }

  Future<void> _open(TrashItem item) async {
    await showAppDrawer<void>(
      context,
      title: t('دورة محذوفة', 'Deleted course'),
      width: 560,
      builder: (ctx) => _TrashDetailLoader(item: item, api: _api, onChanged: _load),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _tab == 0 ? _trash.items.length : _purged.items.length;
    final total = _tab == 0 ? _trash : _purged;
    final students = _trash.items.fold<int>(0, (s, it) => s + it.students);
    final paid = _trash.items.fold<int>(0, (s, it) => s + it.payments);
    final nearest = _trash.items.map((it) => it.purgeAt).nonNulls.fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    final keep = _trash.retentionDays;
    return SupPage(
      title: t('سلة الدورات', 'Course trash'),
      kicker: 'a2_trash_kicker'.tr,
      headline: keep == null ? 'a2_trash_head'.tr : t('الدورات المحذوفة تنتظر هنا ${daysText(keep)}', 'Deleted courses wait here for ${daysText(keep)}'),
      ride: true,
      line: 'a2_trash_line'.tr,
      onRefresh: _load,
      stats: [
        AppHeroStat(value: supNumber(_trash.total), label: 'a2_trash_in'.tr),
        AppHeroStat(value: supNumber(students), label: 'a2f_trash_students'.tr),
        nearest == null
            ? AppHeroStat(value: supNumber(paid), label: 'a2f_trash_payments'.tr)
            : AppHeroStat(
                value: daysText(nearest.difference(DateTime.now().toUtc()).inDays.clamp(0, 9999)),
                label: t('أقرب حذف نهائي', 'Until the next final deletion')),
        if (_trash.purgedThisYear != null)
          AppHeroStat(value: supNumber(_trash.purgedThisYear!), label: t('محذوفة نهائيًا هذه السنة', 'Deleted for good this year'))
        else if (_purgedTotal != null) AppHeroStat(value: supNumber(_purgedTotal!), label: 'a2f_trash_gone'.tr),
      ],
      tabs: [
        supTab(t('في السلة', 'In the trash'), count: _trash.total),
        supTab(t('محذوفة نهائيًا', 'Permanently deleted')),
      ],
      tab: _tab,
      onTab: _setTab,
      body: ListView(
        padding: SupPage.bodyPadding(context),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_tab == 1) ...[
                Text(t('محذوفة نهائيًا', 'Permanently deleted'), style: AppType.section(context)),
                AppSpace.gapSm,
              ],
              // a short record needs no search
              if (_tab == 0 || _q.isNotEmpty || _purged.pages > 1) ...[
                AppSearchField(
                  controller: _search,
                  dense: true,
                  hint: 'a2f_trash_search'.tr,
                  onChanged: (v) => _delay.run(() => _setSearch(v)),
                  onSubmitted: (v) => _delay.flush(() => _setSearch(v)),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
              CsAsyncBody(
                loading: _loading,
                error: _error,
                empty: items == 0,
                onRetry: _load,
                emptyIcon: _tab == 0 ? Icons.delete_outline_rounded : Icons.delete_forever_outlined,
                emptyTitle: _q.trim().isNotEmpty
                    ? t('ما لقينا شي مطابق', 'No matching courses')
                    : (_tab == 0 ? t('السلة فارغة', 'The trash is empty') : t('لا دورات محذوفة نهائيًا', 'No permanently deleted courses')),
                builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_tab == 0)
                    for (final (i, it) in _trash.items.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.sm),
                        // one entrance: the first rows settle in once per tab
                        child: AppReveal(
                          index: i,
                          group: 'trash.0',
                          cap: 6,
                          child: TrashCourseCard(item: it, onTap: () => _open(it), onRestore: () => _restore(it), onPurge: () => _purge(it)),
                        ),
                      )
                  else
                    for (final (i, it) in _purged.items.indexed) TrashPurgedCard(item: it, divider: i < _purged.items.length - 1),
                  if (total.pages > 1) CsPager(page: total.page, pages: total.pages, total: total.total, onPage: _setPage),
                ]),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Loads a trashed course's detail (history + purge plan) and offers restore / delete permanently.
class _TrashDetailLoader extends StatefulWidget {
  const _TrashDetailLoader({required this.item, required this.api, required this.onChanged});
  final TrashItem item;
  final CourseTrashApi api;
  final VoidCallback onChanged;

  @override
  State<_TrashDetailLoader> createState() => _TrashDetailLoaderState();
}

class _TrashDetailLoaderState extends State<_TrashDetailLoader> {
  TrashDetail? _detail;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await widget.api.detail(widget.item.courseId);
      if (mounted) setState(() => _detail = d);
    } catch (e) {
      if (mounted) setState(() => _error = _err(e));
    }
  }

  Future<void> _restore(TrashDetail d) async {
    setState(() => _busy = true);
    final ok = await trashRestoreFlow(context, widget.api, d.item);
    if (!mounted) return;
    if (ok) {
      widget.onChanged();
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  Future<void> _purge(TrashDetail d) async {
    setState(() => _busy = true);
    final ok = await trashPurgeFlow(context, widget.api, d);
    if (!mounted) return;
    if (ok) {
      widget.onChanged();
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    if (_error != null) {
      return AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load);
    }
    if (d == null) return const SizedBox(height: 220, child: AppListSkeleton());
    return IgnorePointer(
      ignoring: _busy,
      child: AnimatedOpacity(
        opacity: _busy ? 0.5 : 1,
        duration: AppMotion.of(context).fast,
        child: TrashDetailBody(detail: d, onRestore: () => _restore(d), onPurge: () => _purge(d)),
      ),
    );
  }
}
