// lib/features/quran/quran_teachers_page.dart — the memorisation teachers: the small strip on the Quran home and the
// full list with its filters, pushed from the strip's "More" card and from the Teachers door.
//
//   QuranTeachersStrip   "Memorisation teachers": at most five small cards in a sideways row, the last item a "More"
//                        ghost of the same shape (a dashed outer frame only); no teachers = nothing is drawn
//   QuranTeachersPage    the full list (route `/quran/teachers`): starts from the answer the home already has (no
//                        request on opening), asks again when a filter changes or on a pull. When the platform's
//                        teacher discovery is on, the bar also opens every teacher of the subject (openTeachers)
//   QuranTeacherListView the list's body with plain values: the count, the filter chips, the same-gender note, the
//                        cards (or the empty / error state, with "tell me when a teacher is available")
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/notify_me.dart';
import 'package:flutter_education_app/design/app_dashed.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_tab.dart'
    show QuranFilterChips, QuranTeacherCard, QuranTeacherInitial, quranTeacherCountText;
import 'package:flutter_education_app/features/quran/quran_teacher_page.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show openTeachers;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teacherDiscoveryOff;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show TeacherRatingLine, teacherInitialName;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// Opens the full list. [initial] = the unfiltered answer the home already holds (null: the page asks itself).
Future<void> openQuranTeachers(BuildContext context, {required QuranApi api, QuranTeacherList? initial}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/quran/teachers'),
      builder: (_) => QuranTeachersPage(api: api, initial: initial),
    ));

/// Opens one teacher's page.
Future<void> openQuranTeacher(BuildContext context, QuranTeacher it, QuranApi api) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/quran/teachers/${it.userId}'),
      builder: (_) => QuranTeacherPage(teacherId: it.userId, initial: it, api: api),
    ));

// ═════════════════════════════════════════════════════════════════════════════
//  The strip on the home
// ═════════════════════════════════════════════════════════════════════════════

class QuranTeachersStrip extends StatelessWidget {
  const QuranTeachersStrip({super.key, required this.teachers, required this.onOpen, this.onMore});

  final List<QuranTeacher> teachers;
  final ValueChanged<QuranTeacher> onOpen;

  /// The full list (the row's last card); null = no such card.
  final VoidCallback? onMore;

  /// The home shows five.
  static const max = 5;

  @override
  Widget build(BuildContext context) {
    final shown = teachers.take(max).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('quran.teachers.strip'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            'hub_q_tab_teachers'.tr,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: StuHomeType.cardTitle(context).copyWith(color: context.colors.textDark),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, x) in shown.indexed) ...[
                  if (i > 0) const SizedBox(width: AppSpace.sm),
                  SizedBox(width: StuHome.teacherCardMax, child: _StripTeacher(teacher: x, onTap: () => onOpen(x))),
                ],
                if (onMore != null) ...[
                  const SizedBox(width: AppSpace.sm),
                  SizedBox(width: StuHome.teacherCardMax, child: _StripGhost(onTap: onMore!)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One teacher in the strip: the face, the name on up to two lines, "Verified" or the ijazah, the rating.
class _StripTeacher extends StatelessWidget {
  const _StripTeacher({required this.teacher, required this.onTap});

  final QuranTeacher teacher;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tr = teacher;
    final mint = c.kit.accent(AppAccent.mint);
    final line = tr.verified ? 's7q_verified'.tr : (tr.ijazah ?? '');
    return Semantics(
      button: true,
      label: [tr.name, if (line.isNotEmpty) line].join('، '),
      onTap: onTap,
      excludeSemantics: true,
      child: AppCard(
        key: ValueKey('quran.strip.teacher.${tr.userId}'),
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            (tr.avatarUrl ?? '').isNotEmpty
                ? AppAvatar(name: teacherInitialName(tr.name), url: tr.avatarUrl, size: AppDashSize.avatarSm)
                : QuranTeacherInitial(name: teacherInitialName(tr.name), id: tr.userId),
            const SizedBox(height: AppSpace.xs),
            Text(
              tr.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: StuHomeType.tileNext(context).copyWith(color: c.textDark),
            ),
            if (line.isNotEmpty)
              Text(
                line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: StuHomeType.meta(context).copyWith(
                  color: tr.verified ? appInkOn(context, mint.ink, c.cardBg) : c.textMedium,
                  fontWeight: tr.verified ? FontWeight.w700 : null,
                ),
              ),
            if (tr.rating != null && tr.reviewsCount > 0) ...[
              const SizedBox(height: AppSpace.xxs),
              TeacherRatingLine(rating: tr.rating, count: tr.reviewsCount),
            ],
          ],
        ),
      ),
    );
  }
}

/// The strip's "More": a teacher card with no teacher. Only the outer frame is dashed; the face's place is a plain
/// well with the way forward in it (the home's `_TeacherGhost` look).
class _StripGhost extends StatelessWidget {
  const _StripGhost({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = AppAreaScope.of(context).ink;
    final paper = Color.alphaBlend(ink.withValues(alpha: .05), c.cardBg);
    final well = Color.alphaBlend(ink.withValues(alpha: .12), c.cardBg);
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    final label = 'hub_q_tab_more'.tr;
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: AppDashedBox(
        color: ink.withValues(alpha: .55),
        fill: paper,
        radius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('quran.teachers.more'),
            onTap: onTap,
            customBorder: RoundedRectangleBorder(borderRadius: radius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: AppDashSize.avatarSm,
                      height: AppDashSize.avatarSm,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: well, shape: BoxShape.circle),
                      // arrow_forward turns with the reading direction by itself
                      child: Icon(Icons.arrow_forward_rounded, size: AppIconSize.lg, color: ink),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: StuHomeType.tileNext(context).copyWith(color: ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The full list
// ═════════════════════════════════════════════════════════════════════════════

class QuranTeachersPage extends StatefulWidget {
  const QuranTeachersPage({super.key, this.api, this.initial});

  final QuranApi? api;
  final QuranTeacherList? initial;

  @override
  State<QuranTeachersPage> createState() => _QuranTeachersPageState();
}

class _QuranTeachersPageState extends State<QuranTeachersPage> {
  late final QuranApi _api = widget.api ?? QuranApi();
  QuranFilters _filters = QuranFilters.empty;
  late List<QuranTeacher> _items = widget.initial?.items ?? const [];
  late int _total = widget.initial?.total ?? 0;
  late String _matching = widget.initial?.genderMatching ?? 'off';
  late bool _loading = widget.initial == null;
  String? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initial == null) _load();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.teachers(_filters);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        _matching = r.genderMatching;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = quranErrorText(e);
      });
    }
  }

  void _onFilters(QuranFilters f) {
    if (f == _filters) return;
    setState(() => _filters = f);
    _load();
  }

  @override
  Widget build(BuildContext context) => SdArea(
        area: AppArea.quran,
        child: BasePage(
          width: AppWidth.wide,
          appBar: ScreenAppBar(onRefresh: _load, 
            title: 'sd_quran_teachers'.tr,
            actions: [
              if (!teacherDiscoveryOff())
                AppIconButton(
                  key: const ValueKey('quran.teachers.all'),
                  tooltip: 'hub_q_tab_all_teachers'.tr,
                  icon: Icons.travel_explore_rounded,
                  onPressed: () => openTeachers(context, subject: 'quran'),
                ),
            ],
          ),
          child: SafeArea(
            child: QuranTeacherListView(
              filters: _filters,
              onFilters: _onFilters,
              items: _items,
              total: _loading ? null : _total,
              genderMatching: _matching,
              loading: _loading,
              error: _error,
              onOpen: (it) => openQuranTeacher(context, it, _api),
              onRetry: _load,
              onRefresh: _load,
              notify: NotifyMeButton(kind: NotifyMeKind.quranTeachers, label: 'w3_notify_quran'.tr, onOpen: _load),
            ),
          ),
        ),
      );
}

/// The list's body with plain values (test/ui/quran_layout_test.dart).
class QuranTeacherListView extends StatelessWidget {
  const QuranTeacherListView({
    super.key,
    required this.filters,
    required this.onFilters,
    required this.items,
    this.total,
    this.genderMatching = 'off',
    this.loading = false,
    this.error,
    this.onOpen,
    this.onRetry,
    this.onRefresh,
    this.notify,
  });

  final QuranFilters filters;
  final ValueChanged<QuranFilters> onFilters;
  final List<QuranTeacher> items;
  final int? total;
  final String genderMatching;
  final bool loading;
  final String? error;
  final ValueChanged<QuranTeacher>? onOpen;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;

  /// "Tell me when a teacher is available", under the empty list (core/notify_me.dart).
  final Widget? notify;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Widget body;
    if (loading && items.isEmpty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (error != null) {
      body = AppErrorState(message: error, onRetry: onRetry);
    } else if (items.isEmpty) {
      final empty = AppEmpty(
        key: const ValueKey('quran.empty'),
        icon: Icons.menu_book_outlined,
        title: filters.isEmpty ? 'sd_quran_empty_title'.tr : t('لا يوجد معلمون لهذه الاختيارات', 'No teachers for these choices'),
        message: filters.isEmpty ? 'sd_quran_empty_msg'.tr : t('غيّر الاختيارات أو امسح التصفية.', 'Change the choices or clear the filters.'),
        actionLabel: filters.isEmpty ? null : t('امسح التصفية', 'Clear the filters'),
        onAction: filters.isEmpty ? null : () => onFilters(QuranFilters.empty),
      );
      body = filters.isEmpty && notify != null
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [empty, Center(child: notify)])
          : empty;
    } else {
      body = LayoutBuilder(
        builder: (context, box) {
          // three columns on a wide page, two on a tablet, one on a phone
          final cols = box.maxWidth >= Breakpoints.contentMax ? 3 : (box.maxWidth >= Breakpoints.mobile ? 2 : 1);
          final rows = <Widget>[];
          for (var i = 0; i < items.length; i += cols) {
            if (i > 0) rows.add(const SizedBox(height: AppSpace.sm));
            rows.add(Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = i; j < i + cols; j++) ...[
                  if (j > i) const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: j < items.length
                        ? QuranTeacherCard(teacher: items[j], onTap: () => onOpen?.call(items[j]))
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ));
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows);
        },
      );
    }
    final n = total;
    final card = AppCard(
      key: const ValueKey('quran.teachers.list'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (n != null && n > 0)
            Semantics(
              liveRegion: true,
              child: Text(
                quranTeacherCountText(n, gender: filters.gender),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.textMedium),
              ),
            ),
          if (n != null && n > 0) const SizedBox(height: AppSpace.xs),
          QuranFilterChips(value: filters, onChanged: onFilters),
          if (genderMatching == 'same') ...[
            const SizedBox(height: AppSpace.sm),
            AppBanner(
              icon: Icons.info_outline_rounded,
              text: t('الحجز متاح مع معلم من نفس جنس الطالب فقط.', 'Booking is open only with a teacher of the student\'s gender.'),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          body,
        ],
      ),
    );
    final list = LayoutBuilder(
      builder: (context, box) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.gutter(box.maxWidth), AppSpace.md, AppSpace.gutter(box.maxWidth), AppSpace.xxl),
        children: [AppWidthBox(width: AppWidth.wide, gutters: false, child: card)],
      ),
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}
