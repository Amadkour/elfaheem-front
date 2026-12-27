// lib/features/teachers/teacher_discovery.dart — the student's side of Learning Hub v2 (CONTRACT.md §1, §2 +
// Corrections v2 C2 / C3; D-1629 .. D-1634). Kill switch `teacher_discovery` (the Learn tab and its pages),
// `packages` (Join).
//
//   TeachersTab          the Learn hub's "Teachers": search + filters (subject, gender, delivery, price range, rating,
//                        available) over GET /teachers, 20 a page, the next page loaded near the end of the list. With an
//                        AREA picked it lists the in-person packages there (GET /packages?area_id: the teachers' list has
//                        no area). Another tab opens it on its subject: openTeachers(context, subject: 'nahw')
//   TeacherProfilePage   GET /teachers/{id}: bio, subjects, qualifications, packages with the server's seats left (a
//                        learner is told the number only when few remain, else nothing), reviews if any
//                        (TeacherProfileView: plain values, the CourseSpace slot style — the hero block, sections,
//                        the packages beside them on wide windows)
//   PackagePage          GET /packages/{id}: Join / Join the waiting list / Pay now, and the states full /
//                        waitlisted (position) / pending payment (a 30 min hold, counted down) / offered (24 h to
//                        pay, highlighted) / declined (try again) / paid without a seat (under review) / held too often
//                        without paying (until when) / not approved yet; in person: "Agree with the teacher", the chat
//                        or the phone through POST /packages/{id}/contact, asked on the tap only; Leave warns that a paid seat is not refunded automatically
//                        (PackageView: plain values)
//   MyTeachersPage       «حجوزاتي» first (GET /me/package-bookings: what waits for my payment, for the teacher or for a
//                        seat; booking/my_bookings_section.dart, D-3125), then GET /me/teachers: my teachers with their
//                        active packages and the next session
//
// Paying: POST /packages/{id}/enroll answers `checkout` in the STORE's shape (`{url, token, …}`, Corrections v2 C2),
// so the seat is paid through the store's path (openPointsPaymentPage: the WebView / iframe), then the package is
// read again until it leaves pending_payment (or 30 s pass).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show kStuSide;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/api_error_text.dart' show apiRetryAfter;
import 'package:flutter_education_app/design/app_shell_nav.dart' show AppShellNav;
import 'package:flutter_education_app/features/hubs/packages_hub.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart' show ViewAsState;
import 'package:flutter_education_app/features/payments/points/points_card_checkout.dart' show openPointsPaymentPage;
import 'package:flutter_education_app/features/rewards/coupon_field.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show CouponQuote, CouponTarget, couponsOff;
import 'package:flutter_education_app/features/store/store_models.dart' show StoreCheckout;
import 'package:flutter_education_app/features/courses/student/list/stu_hero_search.dart';
import 'package:flutter_education_app/features/courses/seats/seat_contact_form.dart' show showSeatContactForm;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/teachers/package_address_box.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart' show openChatWith;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/teachers/teachers_hub_parts.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'anon_reviews.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/profile/public_profile/public_profile_view.dart' show PublicCourseGrid;
import 'package:flutter_education_app/utils/widget/app_navigator.dart' show AppNavigator;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/core/routing/pending_intent.dart' show PendingIntent;
import 'package:flutter_education_app/features/guest/guest_state.dart' show GuestGuard, GuestState;
import 'package:flutter_education_app/features/teachers/booking/my_bookings_section.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart' show PaChildBooking;
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/utils/live_events.dart' show LiveEvents;

const int kTeachersPageSize = 20;

// ── the tab ──────────────────────────────────────────────────────────────────

/// Opens "find a teacher" as a page of its own on one subject's teachers (`quran`, `tajweed`, `fiqh`, `nahw`; null =
/// every subject): the entry of the Nahw and Quran tabs. Hide the entry while `teacherDiscoveryOff()`.
Future<void> openTeachers(BuildContext context, {String? subject}) => Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/teachers', arguments: subject),
      builder: (_) => TeachersTab(subject: subject, pushed: true),
    ));

class TeachersTab extends StatefulWidget {
  const TeachersTab({super.key, this.api, this.hubApi, this.subject, this.pushed = false});

  final TeachersApi? api;
  final PackagesHubApi? hubApi;

  /// The subject the list starts on ([openTeachers]).
  final String? subject;

  /// On top of another page: a Back button.
  final bool pushed;

  @override
  State<TeachersTab> createState() => _TeachersTabState();
}

class _TeachersTabState extends State<TeachersTab> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  late final PackagesHubApi _hub = widget.hubApi ?? PackagesHubApi();
  late TeacherFilters _f = TeacherFilters(subject: widget.subject);
  final List<TeacherProfile> _items = [];

  /// With an area: the packages there that pass the other filters, and how many of them all the server has answered.
  final List<TeacherPackage> _packages = [];
  int _seen = 0;
  int _page = 0, _total = 0, _gen = 0;
  bool _loading = true, _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!teacherDiscoveryOff()) unawaited(_load());
  }

  Future<void> _load({bool next = false}) async {
    if (next && (_more || _loading || (_f.area == null ? _items.length : _seen) >= _total)) return;
    final gen = next ? _gen : ++_gen;
    final page = next ? _page + 1 : 1;
    setState(() {
      if (next) {
        _more = true;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      if (_f.area != null) {
        await _loadArea(gen, page);
        return;
      }
      final r = await _api.teachers(_f, page: page, size: kTeachersPageSize);
      if (!mounted || gen != _gen) return;
      setState(() {
        if (!next) {
          _items.clear();
          _packages.clear();
        }
        _items.addAll(r.items);
        _page = page;
        _total = r.items.isEmpty && next ? _items.length : r.total;
        _loading = false;
        _more = false;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _loading = false;
        _more = false;
        if (next) {
          showAppNotice(teachersErrorText(e), error: true);
        } else {
          _error = teachersErrorText(e);
        }
      });
    }
  }

  /// One more screenful of the area's packages: the filters the server does not know are applied here, so a page where
  /// nothing fits asks for the next one.
  Future<void> _loadArea(int gen, int from) async {
    final f = _f;
    final found = <TeacherPackage>[];
    var page = from, seen = from == 1 ? 0 : _seen, total = 0;
    while (true) {
      final r = await _hub.find(subject: f.subject, delivery: 'offline', areaId: f.area!.id, page: page);
      if (!mounted || gen != _gen) return;
      seen += r.items.length;
      total = r.items.isEmpty ? seen : r.total;
      found.addAll(r.items.where(f.matchesPackage));
      if (seen >= total || found.length >= kTeachersPageSize ~/ 2) break;
      page++;
    }
    setState(() {
      if (from == 1) {
        _items.clear();
        _packages.clear();
      }
      _packages.addAll(found);
      _page = page;
      _seen = seen;
      _total = total;
      _loading = false;
      _more = false;
    });
  }

  void _openPackage(TeacherPackage p) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/packages/${p.id}'),
        builder: (_) => PackagePage(packageId: p.id, initial: p, api: _api, hubApi: _hub),
      ));

  void _setFilters(TeacherFilters f) {
    if ((f.area == null) != (_f.area == null)) {
      _items.clear();
      _packages.clear();
    }
    _f = f;
    unawaited(_load());
  }

  void _open(TeacherProfile p) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/teachers/${p.userId}'),
        builder: (_) => TeacherProfilePage(teacherId: p.userId, initial: p, api: _api),
      ));

  void _mine() => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/me/teachers'),
        builder: (_) => MyTeachersPage(api: _api, fromTeachers: true),
      ));

  @override
  Widget build(BuildContext context) => SdArea(
        area: AppArea.learn,
        child: BasePage(
          width: AppWidth.wide,
          appBar: ScreenAppBar(onRefresh: _load, 
            title: 'sd_teachers_title'.tr,
            showBack: widget.pushed,
          ),
          child: SafeArea(
            child: teacherDiscoveryOff()
                ? AppEmpty(icon: Icons.person_search_outlined, title: 'u6_teachers_off'.tr, message: 'u6_teachers_off_body'.tr)
                : TeachersBrowseView(
              filters: _f,
              onFilters: _setFilters,
              items: _items,
              total: _total,
              loading: _loading,
              loadingMore: _more,
              error: _error,
              onRetry: _load,
              onNearEnd: () => _load(next: true),
              onOpen: _open,
              onMine: _mine,
              mineBadge: GuestState.active ? null : AttentionTabs.packagesToPay,
              packages: _f.area == null ? null : _packages,
              onPackage: _openPackage,
              areas: TeacherAreas.platform,
            ),
          ),
        ),
      );
}

/// The list with plain values (Stu2Teachers `screen=list`): the hero "لقِ معلمك" with the search and the filters
/// button (the screen's one forward button), the subject chips riding up over it, then the teacher cards, dealt in
/// (M5), one column on a phone, two or three on wider windows.
class TeachersBrowseView extends StatelessWidget {
  const TeachersBrowseView({
    super.key,
    required this.filters,
    required this.onFilters,
    required this.items,
    this.total = 0,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.onRetry,
    this.onNearEnd,
    this.onOpen,
    this.onMine,
    this.mineBadge,
    this.packages,
    this.onPackage,
    this.areas,
  });

  /// An area is picked: the in-person packages there, in place of the teachers.
  final List<TeacherPackage>? packages;
  final ValueChanged<TeacherPackage>? onPackage;

  /// Where the filter's area picker reads from; null = no area filter.
  final Future<TeacherAreas> Function()? areas;

  final TeacherFilters filters;
  final ValueChanged<TeacherFilters> onFilters;
  final List<TeacherProfile> items;
  final int total;
  final bool loading, loadingMore;
  final String? error;
  final Future<void> Function()? onRetry;
  final VoidCallback? onNearEnd;
  final ValueChanged<TeacherProfile>? onOpen;
  final VoidCallback? onMine;

  /// The attention tab counted on «معلميّ» (my bookings that wait for my payment); null = no count.
  final String? mineBadge;

  /// Below this the filters button drops under the search (the design keeps them side by side on a phone).
  static const double _sideBySide = 280;

  Future<void> _more(BuildContext context) async {
    final f = await showAppSheet<TeacherFilters>(
      context,
      (_) => AppSheetContent(
        title: 'sd_teachers_filters'.tr,
        icon: Icons.tune_rounded,
        tone: AppTone.neutral,
        children: [TeacherFiltersForm(initial: filters, areas: areas)],
      ),
    );
    if (f != null) onFilters(f);
  }

  Widget _mineChip() {
    final chip = AppChip(key: const ValueKey('teachers.mine'), label: t('معلميّ', 'My teachers'), icon: Icons.groups_2_outlined, onHero: true, onTap: onMine);
    return mineBadge == null ? chip : AttentionBadge(tabKey: mineBadge!, onOpen: onMine, child: chip);
  }

  @override
  Widget build(BuildContext context) {
    final extra = filters.count - (filters.subject == null ? 0 : 1);
    final hero = AppHero(
      title: 'sd_teachers_hero'.tr,
      subtitle: 's7d_teachers_sub'.tr,
      // the count as a glass chip on the title row (Stu2Teachers: "٣ معلم")
      headAction: onMine != null
          ? _mineChip()
          : (loading || items.isEmpty || packages != null ? null : AppChip(label: appDigits(teachersText(total)), icon: Icons.groups_2_outlined, onHero: true)),
      wipe: false, // the cards are dealt in (M5): the screen's one hero move
      // the filter button sits beside the search, never at the end of the scrolling chips (off-screen in RTL, D-1654)
      bottom: LayoutBuilder(builder: (context, box) {
        final search = StuHeroSearch(
          key: const ValueKey('teachers.search'),
          hint: 'sd_teachers_search'.tr,
          debounce: const Duration(milliseconds: 350),
          onChanged: (q) => onFilters(filters.copyWith(q: q)),
        );
        final button = AppButton.hot(
          key: const ValueKey('teachers.filters'),
          label: extra > 0 ? '${'sd_teachers_filters'.tr} (${appDigits('$extra')})' : 'sd_teachers_filters'.tr,
          icon: Icons.filter_alt_outlined,
          onPressed: () => _more(context),
        );
        // a narrow phone stacks the button under the search
        if (box.maxWidth < MediaQuery.textScalerOf(context).scale(_sideBySide)) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            search,
            const SizedBox(height: AppSpace.xs),
            Align(alignment: AlignmentDirectional.centerStart, child: button),
          ]);
        }
        // a search row reads best at a form's width, at the hero's start (Stu2Teachers web)
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppWidth.form.max),
            child: Row(children: [Expanded(child: search), const SizedBox(width: AppSpace.xs), ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth / 2), child: button)]),
          ),
        );
      }),
    );
    // the subject chips lead the one white card that holds the list (Stu2Teachers)
    final chips = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          AppChip(
            key: const ValueKey('teachers.subject.all'),
            label: 'sd_teachers_all_subjects'.tr,
            selected: filters.subject == null,
            onTap: () => onFilters(filters.copyWith(subject: null)),
          ),
          for (final s in kTeacherSubjects) ...[
            const SizedBox(width: AppSpace.xs),
            AppChip(
              key: ValueKey('teachers.subject.$s'),
              label: teacherSubjectLabel(s),
              selected: filters.subject == s,
              onTap: () => onFilters(filters.copyWith(subject: filters.subject == s ? null : s)),
            ),
          ],
        ]),
    );
    final found = packages;
    final empty = found == null ? items.isEmpty : found.isEmpty;
    final Widget body;
    if (loading && empty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (error != null && empty) {
      body = AppErrorState(message: error, onRetry: onRetry);
    } else if (found != null && empty) {
      body = AppEmpty(
        icon: Icons.location_off_outlined,
        title: 'u6_area_none'.tr,
        message: 'u6_area_none_body'.tr,
        actionLabel: 'u6_area_remove'.tr,
        onAction: () => onFilters(filters.copyWith(area: null)),
      );
    } else if (found == null && items.isEmpty) {
      final narrowed = filters.count > 0 || filters.q.isNotEmpty;
      body = AppEmpty(
        icon: Icons.person_search_outlined,
        title: t('ما فيه معلمين بهالشروط', 'No teachers match'),
        message: t('خفّف التصفية أو جرّب مادة ثانية.', 'Loosen the filters or try another subject.'),
        actionLabel: narrowed ? t('امسح التصفية', 'Clear the filters') : t('معلميّ', 'My teachers'),
        onAction: narrowed ? () => onFilters(TeacherFilters.none) : onMine,
      );
    } else {
      body = LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= Breakpoints.desktop ? 3 : (box.maxWidth >= Breakpoints.mobile ? 2 : 1);
        final rows = <Widget>[];
        final n = found?.length ?? items.length;
        for (var i = 0; i < n; i += cols) {
          rows.add(Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var j = 0; j < cols; j++) ...[
                  if (j > 0) const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: i + j < n
                        ? AppDeal(
                            index: i + j,
                            group: found == null ? 'teachers.list' : 'teachers.area',
                            child: found == null
                                ? TeacherListCard(teacher: items[i + j], onTap: onOpen == null ? null : () => onOpen!(items[i + j]))
                                : PackageCard(
                                    package: found[i + j], showTeacher: true, onTap: onPackage == null ? null : () => onPackage!(found[i + j])),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ]),
            ),
          ));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      });
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600) onNearEnd?.call();
        return false;
      },
      child: AppRefresh(
        onRefresh: onRetry ?? () async {},
        child: SdHeroList(hero: hero, width: AppWidth.wide, children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              chips,
              const SizedBox(height: AppSpace.md),
              if (filters.area case final a?) ...[
                Row(children: [
                  Expanded(
                    child: Text('u6_area_head'.tr.replaceFirst('{n}', a.label),
                        key: const ValueKey('teachers.area'), style: AppType.section(context).copyWith(color: context.colors.textDark)),
                  ),
                  IconButton(
                    key: const ValueKey('teachers.area.remove'),
                    tooltip: 'u6_area_remove'.tr,
                    constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                    icon: Icon(Icons.close_rounded, size: AppIconSize.md, color: context.colors.textMedium),
                    onPressed: () => onFilters(filters.copyWith(area: null)),
                  ),
                ]),
                const SizedBox(height: AppSpace.xs),
              ],
              body,
              if (loadingMore) const AppListSkeleton(items: 1, padding: EdgeInsets.zero),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The filter sheet's form: gender, delivery, price range, lowest rating, available now. Pops the new filters.
class TeacherFiltersForm extends StatefulWidget {
  const TeacherFiltersForm({super.key, required this.initial, this.areas});

  final Future<TeacherAreas> Function()? areas;

  final TeacherFilters initial;

  @override
  State<TeacherFiltersForm> createState() => _TeacherFiltersFormState();
}

class _TeacherFiltersFormState extends State<TeacherFiltersForm> {
  late TeacherFilters _f = widget.initial;
  String? _error;

  void _apply() {
    if (_f.priceMin != null && _f.priceMax != null && _f.priceMin! > _f.priceMax!) {
      setState(() => _error = t('أقل سعر أكبر من أعلى سعر', 'The lowest price is above the highest'));
      return;
    }
    Navigator.of(context).pop(_f);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final genders = [null, ...kTeacherGenders];
    // Stu2Teachers `sheet=filter`: who teaches (a segmented control), how, the price ceiling, the rating, available now
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel(t('مين يدرّسك؟', 'Who teaches you?')),
      AppTabs(
        key: const ValueKey('teachers.f.gender'),
        expand: true,
        index: genders.indexOf(_f.gender).clamp(0, genders.length - 1),
        onChanged: (i) => setState(() => _f = _f.copyWith(gender: genders[i])),
        items: [AppTabItem(t('الكل', 'Anyone')), for (final g in kTeacherGenders) AppTabItem(teacherGenderLabel(g))],
      ),
      const SizedBox(height: AppSpace.md),
      if (widget.areas != null) ...[
        TeacherAreaField(
          key: const ValueKey('teachers.f.area'),
          areas: widget.areas!,
          label: 'u6_area'.tr,
          widen: true,
          value: _f.area,
          // an area is a place: the classes are in person, and packages carry no teacher rating
          onChanged: (a) => setState(() => _f = _f.copyWith(
              area: a, delivery: a == null ? (_f.area == null ? _f.delivery : null) : 'offline', minRating: a == null ? _f.minRating : null)),
        ),
        if (_f.area != null) Text('u6_area_hint'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.md),
      ],
      if (_f.area == null) ...[TeachersChoiceRow(
        label: t('طريقة الدراسة', 'How you study'),
        keyPrefix: 'teachers.f.delivery',
        values: kTeacherDeliveryModes,
        selected: (v) => _f.delivery == v,
        labelOf: packageDeliveryLabel,
        onTap: (v) => setState(() => _f = _f.copyWith(delivery: _f.delivery == v ? null : v)),
      ),
      const SizedBox(height: AppSpace.md)],
      TeachersChoiceRow(
        label: t('السعر الأقصى للباقة', 'Highest package price'),
        keyPrefix: 'teachers.f.pmax',
        values: const ['300', '600', 'any'],
        selected: (v) => v == 'any' ? _f.priceMax == null : _f.priceMax == double.parse(v),
        labelOf: (v) => v == 'any' ? t('أي سعر', 'Any price') : t('حتى ${appDigits(v)} ر.س', 'Up to SAR $v'),
        onTap: (v) => setState(() => _f = _f.copyWith(priceMax: v == 'any' ? null : double.parse(v))),
      ),
      const SizedBox(height: AppSpace.md),
      if (_f.area == null) TeachersChoiceRow(
        label: t('التقييم', 'Rating'),
        keyPrefix: 'teachers.f.rating',
        values: const ['4', '4.5'],
        selected: (v) => _f.minRating == double.parse(v),
        labelOf: (v) => t('${appDigits(v)} وأكثر', '$v and up'),
        onTap: (v) => setState(() => _f = _f.copyWith(minRating: _f.minRating == double.parse(v) ? null : double.parse(v))),
      ),
      const SizedBox(height: AppSpace.sm),
      AppSwitchTile(
        key: const ValueKey('teachers.f.available'),
        title: t('متاح الحين', 'Available now'),
        subtitle: t('عنده باقة فيها مقعد فاضي أو قائمة انتظار مفتوحة', 'Has a package with a free seat or an open waiting list'),
        icon: Icons.event_available_rounded,
        value: _f.available,
        onChanged: (v) => setState(() => _f = _f.copyWith(available: v)),
      ),
      if (_error != null) ...[
        const SizedBox(height: AppSpace.sm),
        AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!),
      ],
      const SizedBox(height: AppSpace.md),
      AppButtonRow(
        primary: AppButton.hot(key: const ValueKey('teachers.f.apply'), label: t('اعرض النتائج', 'Show results'), onPressed: _apply),
        secondary: [
          AppButton.ghost(
            key: const ValueKey('teachers.f.clear'),
            label: t('امسح', 'Clear'),
            onPressed: () => Navigator.of(context).pop(TeacherFilters(subject: _f.subject, q: _f.q)),
          ),
        ],
      ),
      const SizedBox(height: AppSpace.md),
    ]);
  }
}

// The kit subject of a teacher's subject (the same colour on every screen).
String teacherKitSubject(String s) => switch (s) {
      'quran' || 'tajweed' => 'quran',
      'fiqh' => 'islamic',
      'nahw' => 'arabic',
      _ => 'other',
    };

/// The price the teacher's packages start from: the server's `from_price` (of the asked subject, on a list card), else
/// the cheapest PAID published package of the profile (free only when every package is). Null when neither says.
String? teacherFromLabel(TeacherProfile p, {bool word = true}) {
  var price = p.from.price;
  var currency = p.from.currency;
  if (price == null) {
    for (final k in p.packages) {
      if (k.status != 'published') continue;
      // a paid price beats a free one whatever its amount: a free trial never makes the teacher read "free"
      final better = price == null || (k.finalPrice > 0 && (price <= 0 || k.finalPrice < price));
      if (better) {
        price = k.finalPrice;
        currency = k.currency;
      }
    }
  }
  if (price == null) return null;
  final label = packagePriceLabel(price, currency);
  return word && price > 0 ? '${t('من', 'From')} $label' : label;
}

/// A free package is open beside the paid ones: said on its own, next to the "from" price.
bool teacherHasFreeTrial(TeacherProfile p) {
  if (p.from.price != null) return p.from.freeTrial;
  final open = [for (final k in p.packages) if (k.status == 'published') k.finalPrice];
  return open.any((x) => x <= 0) && open.any((x) => x > 0);
}

/// A teacher in the list (Stu2Teachers): a card tinted in the first subject's colour, the initial on the solid
/// colour, the name, "معلم" / "معلمة", the subjects, how the classes are held, the rating and "شوف الملف".
class TeacherListCard extends StatelessWidget {
  const TeacherListCard({super.key, required this.teacher, this.onTap});

  final TeacherProfile teacher;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = teacher;
    final sub = c.kit.subject(teacherKitSubject(p.subjects.isEmpty ? '' : p.subjects.first));
    final tone = sub.tone;
    final initial = teacherInitialName(p.name).trim();
    final tags = <String>[
      for (final d in p.delivery) d == 'offline' ? 'sd_in_person'.tr : 'sd_remote'.tr,
      if (p.sessionTypes.isNotEmpty)
        p.sessionTypes.length > 1 ? 'sd_group_and_individual'.tr : teacherSessionTypeLabel(p.sessionTypes.first),
    ];
    return AppCard(
      key: ValueKey('teachers.card.${p.userId}'),
      variant: AppCardVariant.tint,
      tone: tone,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // the initial on the solid colour, a soft lift in that colour (Stu2Teachers `.t-av`)
          ExcludeSemantics(
            child: p.avatarUrl != null && p.avatarUrl!.isNotEmpty
                ? AppAvatar(name: initial, url: p.avatarUrl, size: AppDashSize.avatarSm)
                : Container(
                    width: AppDashSize.avatarSm,
                    height: AppDashSize.avatarSm,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tone.color,
                      borderRadius: BorderRadius.circular(AppRadius.tile),
                      boxShadow: AppShadow.button(context, tone.color),
                    ),
                    child: Text(initial.isEmpty ? '؟' : initial.characters.first,
                        style: AppType.section(context).copyWith(color: sub.fg)),
                  ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              UserText(block: false, p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              if (p.gender != null)
                Text(teacherGenderLabel(p.gender), style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600)),
              if (p.taughtNames.isNotEmpty)
                Text(teachersJoin(p.taughtNames),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
        ]),
        // V5: one badge per verified specialty ("Verified Quran Teacher")
        if (p.verified.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          TeacherVerifiedBadges(badges: p.verified),
        ],
        if (tags.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final (i, s) in tags.indexed) AppStatusBadge(label: s, tone: i == 0 ? AppTone.info : AppTone.neutral, dense: true),
          ]),
        ],
        const SizedBox(height: AppSpace.sm),
        // Stu2Teachers `.tc-meta`: the rating at the start, the price from at the end
        Row(children: [
          Expanded(child: TeacherRatingLine(rating: p.rating, count: p.reviewsCount)),
          if (teacherFromLabel(p) case final from?) ...[
            const SizedBox(width: AppSpace.xs),
            Flexible(child: Text(from, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700))),
          ],
        ]),
        if (teacherHasFreeTrial(p)) ...[
          const SizedBox(height: AppSpace.xxs),
          AppInfoRow(Icons.card_giftcard_rounded, 'teacher_free_trial'.tr),
        ],
        if (p.nextFree != null) ...[
          const SizedBox(height: AppSpace.xxs),
          // a bare start date (no schedule yet) has no time of day: midnight UTC would read as 2:00 AM (D-1656)
          AppInfoRow(
              Icons.event_available_outlined,
              p.nextFreeIsDay
                  ? '${t('تبدأ', 'Starts')}: ${packageDayLabel(p.nextFree!)}'
                  : '${t('أقرب موعد', 'Next opening')}: ${AppTime.dateTime(p.nextFree!)}'),
        ],
        const SizedBox(height: AppSpace.xs),
        Row(children: [
          Flexible(
            child: Text('sd_teachers_open'.tr,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600)),
          ),
          Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: tone.ink),
        ]),
      ]),
    );
  }
}

// ── a teacher's page ─────────────────────────────────────────────────────────

class TeacherProfilePage extends StatefulWidget {
  const TeacherProfilePage({super.key, required this.teacherId, this.initial, this.api, this.fallback});

  /// Shown instead of an error when this teacher has no page here (no approved card, or the teachers part is off).
  final Widget? fallback;

  final int teacherId;
  final TeacherProfile? initial;
  final TeachersApi? api;

  @override
  State<TeacherProfilePage> createState() => _TeacherProfilePageState();
}

class _TeacherProfilePageState extends State<TeacherProfilePage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  late TeacherProfile? _p = widget.initial;
  bool _loading = true, _fellBack = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.teacher(widget.teacherId);
      if (!mounted) return;
      setState(() {
        _p = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_p == null) {
          _fellBack = widget.fallback != null;
          _error = teachersErrorText(e);
        } else {
          showAppNotice(teachersErrorText(e), error: true);
        }
      });
    }
  }

  Future<void> _openPackage(TeacherPackage pk) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/packages/${pk.id}'),
      builder: (_) => PackagePage(packageId: pk.id, initial: pk, api: _api, fromTeacher: true),
    ));
    if (mounted) unawaited(_load());
  }

  /// What the heart shows while the server's answer is not in yet (and after it).
  bool? _fav;
  bool _favBusy = false;

  Future<void> _toggleFavorite() async {
    if (_favBusy) return;
    final was = _fav ?? _p?.isFavorite ?? false;
    _favBusy = true;
    setState(() => _fav = !was);
    try {
      final on = await _api.setFavorite(widget.teacherId, !was);
      if (mounted) setState(() => _fav = on);
      showAppNotice((on ? 'w3_fav_on' : 'w3_fav_off').tr);
    } catch (e) {
      if (mounted) setState(() => _fav = was);
      showAppNotice(teachersErrorText(e), error: true);
    }
    _favBusy = false;
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (_fellBack) return widget.fallback!;
    final student = context.select<MyAuthProvider?, bool>((a) => a?.currentUser?.role == 'student');
    return SdArea(area: AppArea.learn, child: BasePage(
      width: AppWidth.content,
      appBar: ScreenAppBar(title: p?.name.isNotEmpty == true ? p!.name : t('المعلم', 'Teacher')),
      child: SafeArea(
        child: p == null
            ? (_loading ? const AppListSkeleton(items: 4) : AppErrorState(message: _error, onRetry: _load))
            : TeacherProfileView(teacher: p, packagesLoading: _loading && p.packages.isEmpty, onPackage: _openPackage, onCourse: (c) { if (int.tryParse(c.id) case final id?) AppNavigator.openCourse(id); }, onRefresh: _load, onMessage: () => openChatWith(context, peerId: p.userId),
                favorite: _fav ?? p.isFavorite, onFavorite: student && p.isFavorite != null ? _toggleFavorite : null),
      ),
    ));
  }
}

/// One teacher's page (Stu2Teachers `screen=profile`): the teacher on the learn hero (the initial on the subject colour,
/// "verified", message, the figures as glass tiles), then the packages and the reviews at the start and "About" with
/// the qualifications at the end (one column on a phone).
class TeacherProfileView extends StatelessWidget {
  const TeacherProfileView(
      {super.key, required this.teacher, this.onPackage, this.onCourse, this.onRefresh, this.onMessage, this.packagesLoading = false, this.favorite, this.onFavorite});

  /// The heart beside "Message": in my favorites or not; null [onFavorite] = no heart (not a student).
  final bool? favorite;
  final VoidCallback? onFavorite;

  final TeacherProfile teacher;
  final ValueChanged<TeacherPackage>? onPackage;
  final ValueChanged<CourseModel>? onCourse;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onMessage;
  final bool packagesLoading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final p = teacher;
    final sub = k.subject(teacherKitSubject(p.subjects.isEmpty ? '' : p.subjects.first));
    final initial = teacherInitialName(p.name).trim();
    final from = teacherFromLabel(p, word: false);
    final hero = AppHero(
      kicker: p.status == 'approved' ? teacherG(p.gender, 'معلم موثّق', 'معلمة موثّقة', 'sd_teacher_verified'.tr) : null,
      kickerPill: true,
      title: p.name,
      subtitle: p.taughtNames.isEmpty ? teacherGenderLabel(p.gender) : teachersJoin(p.taughtNames),
      leading: p.avatarUrl != null && p.avatarUrl!.isNotEmpty
          ? AppAvatar(name: initial, url: p.avatarUrl, size: AppHero.leadingSize(false))
          : Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [sub.tone.color.withValues(alpha: .75), sub.tone.color]),
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: c.heroGlassBorder, width: AppBorder.focus)),
              child: Text(initial.isEmpty ? '؟' : initial.characters.first, style: AppType.headline(context).copyWith(color: sub.fg)),
            ),
      leadingWide: AppDashSize.avatar + AppSpace.lg,
      icon: Icons.person_outline_rounded,
      headAction: onMessage == null && onFavorite == null
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [
              if (onMessage != null)
                Flexible(child: AppChip(key: const ValueKey('teacher.message'), label: t('مراسلة', 'Message'), icon: Icons.chat_bubble_outline_rounded, onHero: true, onTap: onMessage)),
              if (onMessage != null && onFavorite != null) const SizedBox(width: AppSpace.xs),
              if (onFavorite != null)
                Semantics(
                  toggled: favorite ?? false,
                  child: IconButton(
                    key: const ValueKey('teacher.favorite'),
                    tooltip: 'w3_fav'.tr,
                    onPressed: onFavorite,
                    style: IconButton.styleFrom(
                        minimumSize: const Size.square(AppTouch.min),
                        backgroundColor: c.heroGlass,
                        foregroundColor: c.onHero,
                        side: BorderSide(color: c.heroGlassBorder, width: AppBorder.strong)),
                    icon: Icon(favorite ?? false ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: AppIconSize.sm),
                  ),
                ),
            ]),
      stats: [
        if (p.rating != null && p.reviewsCount > 0) AppHeroStat(value: appDigits(p.rating!.toStringAsFixed(1)), label: teacherG(p.gender, 'تقييمه', 'تقييمها', 'Rating')),
        if (p.studentsCount != null)
          AppHeroStat(value: appNumber(p.studentsCount!), label: 'w3_students_taught'.tr)
        else if (p.reviewsCount > 0)
          AppHeroStat(value: appDigits('${p.reviewsCount}'), label: t('تقييم', 'Reviews')),
        if (p.yearsExperience > 0) AppHeroStat(value: appDigits('${p.yearsExperience}'), label: t('سنوات خبرة', 'Years of experience')),
        if (from != null) AppHeroStat(value: from, label: t('الباقات من', 'Packages from')),
      ],
    );
    final packages = AppCard(
      title: t('الباقات', 'Packages'),
      action: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(t('المقاعد محدودة', 'Seats are limited'), style: AppType.meta(context).copyWith(color: c.textMedium))),
      child: packagesLoading
          ? const AppListSkeleton(items: 2, withAvatar: false, padding: EdgeInsets.zero)
          : p.packages.isEmpty
              ? AppEmpty(
                  icon: Icons.event_busy_rounded,
                  title: t('ما فيه باقات مفتوحة الحين', 'No packages open now'),
                  message: teacherG(p.gender, 'ارجع بعدين: المعلم يفتح باقات جديدة.', 'ارجع بعدين: المعلمة تفتح باقات جديدة.', 'Come back later: the teacher opens new packages.'),
                  actionLabel: onRefresh == null ? null : t('حدّث', 'Refresh'),
                  onAction: onRefresh == null ? null : () => onRefresh!(),
                )
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, pk) in p.packages.indexed) ...[
                    if (i > 0) const SizedBox(height: AppSpace.sm),
                    AppDeal(index: i, group: 'teacher.packs', child: _packageRow(context, pk, i)),
                  ],
                ]),
    );
    final courses = p.courses.isEmpty
        ? null
        : AppCard(
            key: const ValueKey('teacher.courses'),
            title: t('الدورات', 'Courses'),
            action: Align(alignment: AlignmentDirectional.centerEnd, child: AppCountBadge(count: p.courses.length, tone: AppTone.info)),
            child: PublicCourseGrid(courses: p.courses, onOpen: (c) => onCourse?.call(c)),
          );
    final reviews = p.reviews.isEmpty
        ? null
        : AppCard(
            title: t('آراء الطلاب', 'Reviews'),
            action: p.rating == null
                ? null
                : Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AppStatusBadge(
                    label: t('${appDigits(p.rating!.toStringAsFixed(1))} من ${reviewsText(p.reviewsCount)}',
                        '${p.rating!.toStringAsFixed(1)} from ${p.reviewsCount} reviews'),
                    tone: AppTone.gold,
                    icon: Icons.star_rounded,
                    dense: true)),
            child: AnonReviewList(p.reviews),
          );
    final quals = [for (final l in p.qualifications.split('\n')) if (l.trim().isNotEmpty) l.trim()];
    final about = AppCard(
      title: teacherG(p.gender, 'عنه', 'عنها', 'About'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (p.bio.trim().isEmpty)
          Text(teacherG(p.gender, 'المعلم ما كتب نبذة للحين.', 'المعلمة ما كتبت نبذة للحين.', 'The teacher has not written an introduction yet.'),
              style: AppType.body(context).copyWith(color: c.textMedium))
        else
          UserText(p.bio.trim(), style: AppType.body(context).copyWith(color: c.textMedium)),
        if (quals.isNotEmpty) const SizedBox(height: AppSpace.sm),
        for (final (i, q) in quals.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          Row(children: [
            AppIconBox(icon: i == 0 ? Icons.workspace_premium_outlined : Icons.school_outlined, size: AppDashSize.glyph - AppSpace.xxs),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: UserText(q, style: i == 0 ? AppType.bodyStrong(context).copyWith(color: c.textDark) : AppType.meta(context).copyWith(color: c.textMedium))),
          ]),
        ],
        if (p.languages.isNotEmpty || p.sessionTypes.isNotEmpty || p.delivery.isNotEmpty) const SizedBox(height: AppSpace.sm),
        if (p.languages.isNotEmpty) AppInfoRow(Icons.translate_rounded, teachersJoin(p.languages.map(teacherLanguageLabel))),
        if (p.sessionTypes.isNotEmpty || p.delivery.isNotEmpty)
          AppInfoRow(Icons.groups_rounded, [...p.sessionTypes.map(teacherSessionTypeLabel), ...p.delivery.map(packageDeliveryLabel)].join(' · ')),
        // where the teacher teaches in person (the city / area; never the address)
        if (p.inpersonPlace.isNotEmpty && p.delivery.contains('offline')) AppInfoRow(Icons.place_outlined, p.inpersonPlace),
      ]),
    );
    // the courses first, then the ways to book; "no packages" is only said when there is nothing else to show
    final lead = <Widget>[
      ?courses,
      if (courses == null || packagesLoading || p.packages.isNotEmpty) packages,
      ?reviews,
    ];
    final leadColumn = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, w) in lead.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.md), w],
    ]);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= Breakpoints.desktop;
      final Widget content = wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: leadColumn),
              const SizedBox(width: AppSpace.md),
              SizedBox(width: kStuSide, child: about),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              leadColumn,
              const SizedBox(height: AppSpace.md),
              about,
            ]);
      final ways = packagesLoading || onPackage == null ? const <(TeacherStudyOption, TeacherPackage)>[] : _ways();
      final list = SdHeroList(hero: hero, width: AppWidth.wide, children: [
        if (ways.length > 1) ...[
          TeacherStudyChooser(
            title: teacherG(p.gender, 'كيف تبي تدرس معه؟', 'كيف تبي تدرس معها؟', 'How would you like to study?'),
            subject: p.taughtNames.firstOrNull,
            bookLabel: teacherG(p.gender, 'احجز معه', 'احجز معها', 'Book'),
            options: [for (final w in ways) w.$1],
            onBook: (i) => onPackage!(ways[i].$2),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        content,
      ]);
      return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
    });
  }

  /// The group and the one-to-one way to study, each from its cheapest package with a free seat.
  List<(TeacherStudyOption, TeacherPackage)> _ways() {
    (TeacherStudyOption, TeacherPackage)? way(bool group) {
      TeacherPackage? low;
      for (final p in teacher.packages) {
        if ((p.maxStudents > 1) != group || p.isFull || p.sessionsCount < 1) continue;
        if (low == null || p.finalPrice / p.sessionsCount < low.finalPrice / low.sessionsCount) low = p;
      }
      if (low == null) return null;
      return (
        TeacherStudyOption(
          icon: group ? Icons.groups_outlined : Icons.person_outline_rounded,
          title: group ? t('مع مجموعة طلاب', 'With a group') : teacherG(teacher.gender, 'فردي معه', 'فردي معها', 'One to one'),
          line: group
              ? 'tp28_group_line'.tr.replaceFirst('{n}', countText(low.maxStudents, ar1: 'طالب واحد', ar2: 'طالبين', arFew: '{n} طلاب', arMany: '{n} طالب', en1: '1 student', en: '{n} students'))
              : t('الشرح على مستواك، وأنت تختار مواعيدك.', 'At your own pace, at times you choose.'),
          price: packagePriceLabel(low.finalPrice / low.sessionsCount, low.currency),
          priceNote: low.isFree ? '' : t('للحصة', 'per class'),
          tag: t('الحصة ${minutesText(low.sessionMinutes)}', '${minutesText(low.sessionMinutes)} a class'),
        ),
        low,
      );
    }

    return [?way(true), ?way(false)];
  }

  Widget _packageRow(BuildContext context, TeacherPackage pk, int index) {
    final k = context.colors.kit;
    final state = packageJoinState(pk);
    final refund = packageJoinRefund(state);
    final mine = packageJoinMine(state) || refund;
    final tone = refund ? k.warn : (mine ? k.ok : (pk.isClosedFull ? k.error : ((pk.seatsLeft ?? 9) <= 2 ? k.warn : k.ok)));
    final label = mine
        ? packageJoinLabel(state, position: pk.myEnrollment?.position)
        : state == PackageJoinState.joinWaitlist
            ? t('قائمة انتظار مفتوحة', 'Waiting list open')
            : packageSeatsText(pk);
    return TeacherPackageRow(
      key: ValueKey('package.card.${pk.id}'),
      sessions: appDigits('${pk.sessionsCount}'),
      sessionsWord: countText(pk.sessionsCount, ar1: 'حصة', ar2: 'حصتين', arFew: 'حصص', arMany: 'حصة', en1: 'class', en: 'classes'),
      title: pk.title,
      meta: [minutesText(pk.sessionMinutes), packageHowLabel(pk, forStudent: true)].join(' · '),
      seatsTaken: packageSeatsShown(pk),
      seatsMax: pk.maxStudents,
      leftLabel: label,
      leftTone: tone,
      price: packagePriceLabel(pk.finalPrice, pk.currency),
      tone: k.accent(const [AppAccent.sun, AppAccent.sky, AppAccent.grape][index % 3]),
      priceNote: pk.isFree
          ? null
          : pk.sessionsCount == 1
              ? t('للحصة', 'per class')
              : t('${packagePriceLabel(pk.finalPrice / pk.sessionsCount, pk.currency)} للحصة', '${packagePriceLabel(pk.finalPrice / pk.sessionsCount, pk.currency)} per class'),
      onTap: onPackage == null ? null : () => onPackage!(pk),
    );
  }
}

// ── a package's page ─────────────────────────────────

class PackagePage extends StatefulWidget {
  const PackagePage(
      {super.key, required this.packageId, this.initial, this.api, this.hubApi, this.bkApi, this.fromTeacher = false, this.autoJoin = false, this.fromCourse = false, this.autoPay = false});

  /// Opened from the «انقبل طلبك» / «فضى لك مقعد» notice: the payment starts at once — only when my booking still
  /// waits for it (an old notice of a booking that is paid, declined or ended since starts nothing).
  final bool autoPay;

  /// Opened from its course's page: «افتح الدورة» goes Back to it instead of opening the course a second time.
  final bool fromCourse;

  final PackagesHubApi? hubApi;

  /// The package read with its offer and the booking calls (tests pass a fake).
  final BkPackagesApi? bkApi;

  /// Opened from a package card's button (the course page, D-2920): the booking starts at once (my details for a
  /// request, the payment for an accepted or a direct one), so the tap is one step, not two.
  final bool autoJoin;

  /// Opened from its teacher's page: "the other packages" is one Back away.
  final bool fromTeacher;

  final int packageId;
  final TeacherPackage? initial;
  final TeachersApi? api;

  @override
  State<PackagePage> createState() => _PackagePageState();
}

class _PackagePageState extends State<PackagePage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  late final PackagesHubApi _hub = widget.hubApi ?? PackagesHubApi();
  late TeacherPackage? _p = widget.initial;

  /// The same package with its offer and my booking's times (D-2955).
  BkPackage? _bk;
  late final BkPackagesApi _bkApi = widget.bkApi ?? BkPackagesApi();
  bool _loading = true, _busy = false, _contacting = false;

  /// Back from the payment page and the bank has not answered yet.
  bool _unconfirmed = false;

  /// 429 `seat_hold_limit`: no new hold before this instant.
  DateTime? _holdUntil;
  String? _error;

  /// D-2920: a request waiting for the teacher is watched (`package_request_updated`, a slow poll as the fallback);
  /// the moment it is accepted the payment opens by itself.
  EventOrPoll? _watch;
  String? _lastStatus;
  bool _autoDone = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _watch?.stop();
    super.dispose();
  }

  void _afterLoad(TeacherPackage p) {
    final now = p.myEnrollment?.status;
    final was = _lastStatus;
    _lastStatus = now;
    // D-2956: watched while any booking of mine is live, so a withdrawn acceptance, a seat offered from the waiting
    // list or a hold that ran out refresh this page by themselves
    _syncWatch(kBkLiveStatuses.contains(now));
    if (was == 'requested' && now == 'approved') {
      showAppNotice('pkr_accepted_notice'.tr);
      // F03: the payment opens by itself only while this page is the one in front (a sheet, a dialog or another page
      // on top keeps it: the notice says it, the Pay button waits), as the course page's list does
      final route = mounted ? ModalRoute.of(context) : null;
      if (route == null || route.isCurrent) unawaited(_join());
      return;
    }
    if ((was == 'requested' || was == 'approved') && now == 'declined') showAppNotice('pkr_declined_notice'.tr, error: true);
    if (widget.autoPay && !_autoDone) {
      _autoDone = true;
      final b = _bk?.id == p.id ? _bk! : BkPackage(p);
      if (const {'approved', 'offered', 'pending_payment'}.contains(now) && !b.notPayable && !b.paused && !p.isFree && !packagesOff()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_join());
        });
      }
      return;
    }
    if (widget.autoJoin && !_autoDone) {
      _autoDone = true;
      final req = packageRequestState(p);
      final b = _bk?.id == p.id ? _bk! : BkPackage(p);
      if (req != PackageRequestState.waiting && packageJoinActionable(bkJoinState(b)) && !packagesOff()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_join());
        });
      }
    }
  }

  void _syncWatch(bool on) {
    if (on && _watch == null) {
      _watch = EventOrPoll(
        names: const {LiveEvents.packageRequestUpdated},
        match: (e) => '${e.data['package_id'] ?? ''}' == '${widget.packageId}',
        every: const Duration(seconds: 20),
        fallbackEvery: const Duration(minutes: 2),
        poll: () async {
          if (!_busy) await _load();
        },
      )..start();
    } else if (!on && _watch != null) {
      _watch!.stop();
      _watch = null;
    }
  }

  Future<TeacherPackage?> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await _bkApi.package(widget.packageId);
      final r = b.package;
      if (!mounted) return r;
      setState(() {
        _p = r;
        _bk = b;
        _loading = false;
      });
      _afterLoad(r);
      return r;
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (_p == null) {
            _error = teachersErrorText(e);
          } else {
            showAppNotice(teachersErrorText(e), error: true);
          }
        });
      }
      return null;
    }
  }

  Future<void> _pay(PackageEnrollResult r) async {
    final c = StoreCheckout.fromJson({...?r.checkout, 'url': r.checkoutUrl});
    if (c == null || !c.canOpen) return;
    unawaited(_load()); // the held seat, so a lost connection after paying never shows "pay" again
    final back = await openPointsPaymentPage(context, c.url);
    if (!mounted) return;
    // closed without paying, or the card was refused: nothing to wait for. One read says where the seat stands and the
    // Pay button is free again at once (it used to stay busy for 30 s)
    final gaveUp = back == 'cancelled' || back == 'failed';
    setState(() => _busy = true);
    try {
      // the webhook settles the seat: read the package again until it leaves pending_payment (30 s at most)
      for (var i = 0; i < (gaveUp ? 1 : 10) && mounted; i++) {
        final p = await _load();
        if (p == null || p.myEnrollment?.status != 'pending_payment') break;
        if (!gaveUp) await Future<void>.delayed(const Duration(seconds: 3));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    final now = _p?.myEnrollment?.status;
    setState(() => _unconfirmed = !gaveUp && now == 'pending_payment');
    if (now == 'active') {
      showAppNotice('pkb_paid_welcome'.tr);
    } else if (back == 'failed') {
      showAppNotice('pkb_pay_failed'.tr, error: true);
    } else if (back == 'cancelled' && now == 'pending_payment') {
      showAppNotice('pkb_pay_left'.tr);
    } // every other answer (held, declined, paid without a seat) is said by the page itself
  }

  Future<void> _join() async {
    final p = _p;
    if (p == null || packagesOff() || _busy) return;
    // a visitor from the landing: the sign-in first, then back to this course (D-1324)
    if (!GuestGuard.ensure(context,
        reasonKey: 'guest_reason_enroll',
        // D-2958: back on this course with this package's booking open
        intent: p.courseId == null ? null : PendingIntent.forPackage('${p.courseId}', p.id))) {
      return;
    }
    // D-2920: the teacher approves first: my details go to the teacher, the payment comes after the yes
    final req = packageRequestState(p);
    if (req == PackageRequestState.waiting) return;
    // D-2955: every booking but a waiting-list place and a refunded seat goes through the one booking sheet
    final bk = _bk?.id == p.id ? _bk! : BkPackage(p);
    final js = bkJoinState(bk);
    if (!packageJoinActionable(js)) return; // a closed course, a paused or full individual package: nothing to start
    // B1 #6: accepted, but the group filled up meanwhile: nothing to pay now
    if (bk.notPayable && (p.myEnrollment?.status == 'approved')) {
      showAppNotice('pkb_not_payable'.tr, error: true);
      return;
    }
    if (js != PackageJoinState.joinWaitlist && js != PackageJoinState.refundSeatFree) return _book(p);
    // Games v3: a paid package asks once, with the coupon box (one coupon off the price before fees)
    String? coupon;
    // money already here pays the seat that freed up: nothing to ask
    if (!p.isFree && !couponsOff() && packageJoinState(p) != PackageJoinState.refundSeatFree) {
      final go = await showAppSheet<PackageJoinChoice>(context, (_) => PackageJoinSheet(package: p));
      if (go == null || !mounted) return;
      coupon = go.couponCode;
    }
    // a home visit package: the student's address goes with the booking (a seat held already has it)
    SeatContact? address;
    // an accepted request already carries the address
    if (p.asksAddress && !(p.myEnrollment?.live ?? false) && p.myEnrollment?.status != 'approved') {
      address = await _askAddress();
      if (address == null || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final r = await _api.enroll(p.id, couponCode: coupon, contact: address);
      if (!mounted) return;
      if (r.needsPayment) {
        await _pay(r);
      } else if (r.status == 'pending_payment') {
        showAppNotice('u6_no_checkout'.tr, error: true);
        await _load();
      } else {
        final pos = r.position == null ? '' : t(': رقم ${r.position}', ': number ${r.position}');
        showAppNotice(r.waitlisted
            // a free package has nothing to pay: no payment words at all (D-1657)
            ? (p.isFree
                ? t('دخلت قائمة الانتظار$pos. بنبلّغك أول ما يتوفّر مقعد.', 'You joined the waiting list$pos. We will tell you when a seat frees.')
                : t('دخلت قائمة الانتظار$pos. ما تدفع إلا إذا جاك مقعد.', 'You joined the waiting list$pos. You only pay if a seat is offered.'))
            : t('تم، انضميت للباقة', 'You joined the package'));
        await _load();
      }
    } catch (e) {
      if (!mounted) return;
      final code = teachersErrorCode(e);
      if (code == 'seat_hold_limit') {
        final wait = apiRetryAfter(e as ApiException) ?? const Duration(hours: 1);
        setState(() => _holdUntil = AppTime.now().add(wait));
        unawaited(_load());
        return;
      }
      showAppNotice(teachersErrorText(e), error: true);
      if (code == 'package_full' || code == 'already_enrolled' || code == 'package_closed') unawaited(_load());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// D-2955: the booking sheet (times → my details → confirm) sends the booking itself; this page then pays, or says
  /// the request went to the teacher.
  Future<void> _book(TeacherPackage p) async {
    String name = '', phone = '';
    String? country;
    try {
      final u = Provider.of<MyAuthProvider>(context, listen: false).currentUser;
      name = u?.name ?? '';
      phone = u?.phone ?? '';
      country = u?.country;
    } catch (_) {}
    final bk = _bk?.id == p.id ? _bk! : BkPackage(p);
    // B1 #4: a Pay / continue-pay says so, so the server never turns it into a new request
    final intent = bk.paysNow ? 'pay' : null;
    var changed = false;
    final r = await showPackageBookingSheet(
      context,
      bk,
      enroll: (c) => _bkApi.enroll(p.id, couponCode: c.couponCode, contact: c.contact, times: c.times, intent: intent),
      // a seat held again and again without paying (B8): the page shows when booking opens again
      closesOn: (e) {
        // 409 request_closed: my booking changed meanwhile (declined, expired, withdrawn): close, read it again and
        // let the page say where it stands now
        if (teachersErrorCode(e) == 'request_closed') {
          changed = true;
          return true;
        }
        if (teachersErrorCode(e) != 'seat_hold_limit') return false;
        final wait = e is ApiException ? apiRetryAfter(e) ?? const Duration(hours: 1) : const Duration(hours: 1);
        if (mounted) setState(() => _holdUntil = AppTime.now().add(wait));
        return true;
      },
      reload: () async {
        await _load();
        return _bk;
      },
      prefillName: name,
      prefillPhone: phone,
      country: country,
    );
    if (r == null || !mounted) {
      if (mounted && changed) showAppNotice('pkb_err_state_changed'.tr, error: true);
      if (mounted) unawaited(_load());
      return;
    }
    if (r.needsPayment) return _pay(r);
    if (r.requested) {
      showAppNotice('pkr_sent'.tr);
    } else if (r.status == 'pending_payment') {
      showAppNotice('u6_no_checkout'.tr, error: true);
    } else if (r.waitlisted) {
      showAppNotice(t('دخلت قائمة الانتظار', 'You joined the waiting list'));
    } else {
      showAppNotice(t('تم، انضميت للباقة', 'You joined the package'));
    }
    await _load();
  }

  /// "Cancel the request" (requested or accepted, nothing paid).
  Future<void> _cancelRequest() async {
    final p = _p;
    if (p == null || _busy) return;
    if (!await appConfirm(context, message: 'pkr_cancel_confirm'.tr, danger: true, confirmLabel: 'pkr_cancel'.tr, cancelLabel: 'ds_back'.tr)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await _api.leave(p.id);
      showAppNotice('pkr_cancelled'.tr);
      await _load();
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The account's own name and phone prefill the address form (nothing without a signed-in user).
  Future<SeatContact?> _askAddress({SeatContact? initial, bool editing = false, bool request = false, bool needAddress = true}) {
    String name = '', phone = '';
    String? country;
    try {
      final u = Provider.of<MyAuthProvider>(context, listen: false).currentUser;
      name = u?.name ?? '';
      phone = u?.phone ?? '';
      country = u?.country;
    } catch (_) {}
    return showSeatContactForm(context,
        initial: initial,
        prefillName: name,
        prefillPhone: phone,
        country: country,
        title: (request ? 'pkr_form_title' : 'ip_address_step').tr,
        subtitle: (request ? 'pkr_form_hint' : 'ip_address_hint').tr,
        submitLabel: (editing ? 'r2_seat_contact_save' : request ? 'pkr_send' : 'continue').tr,
        addressRequired: needAddress,
        editing: editing);
  }

  /// "My address": the student gives or changes the address of their home visit seat.
  Future<void> _editAddress() async {
    final p = _p;
    if (p == null) return;
    final next = await _askAddress(initial: p.myEnrollment?.contact, editing: true);
    if (next == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.updateEnrollmentContact(p.id, next);
      showAppNotice('r2_seat_contact_saved'.tr);
      await _load();
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Agree with the teacher": asked on the tap only (a student without a seat has ten a day). A chat and no phone opens
  /// the chat at once; else the sheet offers what the server gave.
  Future<void> _contact() async {
    final p = _p;
    if (p == null || _contacting) return;
    setState(() => _contacting = true);
    try {
      final r = await _hub.contact(p.id);
      if (!mounted) return;
      var chat = r.canChat && r.phone == null;
      if (!chat) {
        chat = await showAppSheet<bool>(
                context, (ctx) => PackageContactSheet(contact: r, teacher: p.teacher?.name ?? '', onChat: () => Navigator.of(ctx).pop(true))) ==
            true;
      }
      if (chat && mounted) unawaited(AppShellNav.navigatorFor(context).pushNamed('/chat', arguments: r.conversationId));
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _contacting = false);
    }
  }

  /// «افتح الدورة» on a seat that is mine: the package's course (what I paid for), one tap from the payment.
  void _openCourse() {
    final id = _p?.courseId;
    if (id == null) return;
    if (widget.fromCourse && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    unawaited(AppNavigator.openCourse(id));
  }

  void _others() {
    if (widget.fromTeacher) {
      Navigator.of(context).maybePop();
      return;
    }
    final id = _p!.teacherId;
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/teachers/$id'),
      builder: (_) => TeacherProfilePage(teacherId: id, api: _api),
    ));
  }

  /// Runs after the leave sheet inside [PackageView] was confirmed.
  Future<void> _leave() async {
    final p = _p;
    if (p == null) return;
    setState(() => _busy = true);
    try {
      await _api.leave(p.id);
      showAppNotice(t('طلعت من الباقة', 'You left the package'));
      await _load();
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final student = context.select<MyAuthProvider?, bool>((a) => a?.currentUser?.role == 'student') && !ViewAsState.active;
    return SdArea(area: AppArea.learn, child: BasePage(
      width: AppWidth.reading,
      appBar: ScreenAppBar(title: t('الباقة', 'Package')),
      child: SafeArea(
        child: p == null
            ? (_loading ? const AppListSkeleton(items: 4) : AppErrorState(message: _error, onRetry: _load))
            : PackageView(
                package: p,
                booking: _bk?.id == p.id ? _bk : null,
                busy: _busy,
                joinOff: packagesOff(),
                onJoin: _join,
                onAddress: _editAddress,
                onLeave: _leave,
                onCancelRequest: _cancelRequest,
                onOpenCourse: p.courseId != null ? _openCourse : null,
                onRefresh: () async {
                  if (_holdUntil != null && !_holdUntil!.isAfter(AppTime.now())) _holdUntil = null;
                  await _load();
                },
                unconfirmed: _unconfirmed,
                holdUntil: _holdUntil,
                onContact: student ? _contact : null,
                contacting: _contacting,
                onOthers: p.teacherId > 0 && !teacherDiscoveryOff() ? _others : null,
              ),
      ),
    ));
  }
}

/// What the join sheet decided: go, with this coupon (null = none).
class PackageJoinChoice {
  const PackageJoinChoice(this.couponCode);
  final String? couponCode;
}

/// The paid package's join sheet (Games v3): the price, the coupon box, then Join.
class PackageJoinSheet extends StatefulWidget {
  const PackageJoinSheet({super.key, required this.package, this.coupon});

  final TeacherPackage package;

  /// The coupon box (tests pass a plain one); null = the real CouponField for this package.
  final Widget? coupon;

  @override
  State<PackageJoinSheet> createState() => _PackageJoinSheetState();
}

class _PackageJoinSheetState extends State<PackageJoinSheet> {
  CouponQuote? _q;

  @override
  Widget build(BuildContext context) {
    final p = widget.package;
    final q = _q;
    // a seat held for me is mine to pay for although the package is full
    final queue = packageJoinState(p) == PackageJoinState.joinWaitlist;
    return AppSheetContent(
      title: t('الانضمام للباقة', 'Join the package'),
      icon: Icons.groups_rounded,
      children: [
        Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        AppSpace.gapXs,
        Text(
          q == null
              ? packagePriceLabel(p.finalPrice, p.currency)
              : t('${packagePriceLabel(q.priceAfter, p.currency)} بعد خصم القسيمة', '${packagePriceLabel(q.priceAfter, p.currency)} after the coupon'),
          key: const ValueKey('package.join.price'),
          style: AppType.section(context),
        ),
        if (queue) ...[
          AppSpace.gapXs,
          Text(t('الباقة ممتلئة: نحفظ لك القسيمة وتنحسب لك أول ما يجيك مقعد.', 'The package is full: the coupon is kept and used when a seat is offered.'),
              style: AppType.meta(context)),
        ],
        AppSpace.gapMd,
        widget.coupon ??
            CouponField(
              key: const ValueKey('package.join.coupon'),
              target: CouponTarget.package,
              targetId: p.id,
              onChanged: (v) => setState(() => _q = v),
            ),
        AppSpace.gapLg,
        AppButton.primary(
          key: const ValueKey('package.join.go'),
          label: queue ? t('ادخل قائمة الانتظار', 'Join the waiting list') : t('انضم وادفع', 'Join and pay'),
          icon: queue ? Icons.hourglass_top_rounded : Icons.lock_rounded,
          expand: true,
          onPressed: () => Navigator.of(context).pop(PackageJoinChoice(q?.coupon.code)),
        ),
      ],
    );
  }
}

/// The first three classes of a package with a weekly rule: the day, the outline's title for it and the time, then
/// "and 5 more". Empty without a rule or a start time.
List<(String, String, String)> packageClassRows(TeacherPackage p) {
  final r = RecurrenceRule.fromJson(p.schedule);
  final first = r?.firstDate();
  if (r == null || first == null) return const [];
  final out = <(String, String, String)>[];
  for (var i = 0; i < 70 && out.length < 3 && out.length < p.sessionsCount; i++) {
    final d = DateTime(first.year, first.month, first.day + i);
    if (!r.matches(d)) continue;
    final m = r.startOn(d.weekday - 1); // each weekday may have its own time (fx1229)
    final n = out.length + 1;
    final topic = p.outline.length >= n ? p.outline[n - 1].title : '';
    out.add((
      AppTime.date(DateTime.utc(d.year, d.month, d.day, 12), pattern: 'EEEE'),
      appDigits(topic.isEmpty ? t('الحصة $n', 'Class $n') : t('الحصة $n: $topic', 'Class $n: $topic')),
      m == null ? '' : appDigits(AppTime.clockMinutes(m)),
    ));
  }
  final more = p.sessionsCount - out.length;
  if (out.isNotEmpty && more > 0) out.add(('…', appDigits(t('وبعدها ${sessionsText(more)} في نفس المواعيد', 'then ${sessionsText(more)} at the same times')), ''));
  return out;
}

/// A package (Stu2Teachers `screen=pack`, every join state): the package on the learn hero, ONE card with the facts
/// table at the start and the state box at the end (a phone: the box first and the pay bar pinned at the bottom).
/// Plain values; [onLeave] runs after the student confirmed the leave sheet this view shows.
class PackageView extends StatelessWidget {
  const PackageView(
      {super.key,
      required this.package,
      this.onJoin,
      this.onLeave,
      this.onAddress,
      this.onRefresh,
      this.busy = false,
      this.joinOff = false,
      this.unconfirmed = false,
      this.holdUntil,
      this.onContact,
      this.contacting = false,
      this.onOthers,
      this.onCancelRequest,
      this.onOpenCourse,
      this.booking});

  /// «افتح الدورة» on a seat that is mine (a package of a course); null = not offered.
  final VoidCallback? onOpenCourse;

  /// The offer and my booking's times (D-2957): drawn under the state box; null = an older server's package.
  final BkPackage? booking;

  /// D-2920: "Cancel the request" while it waits for the teacher or is accepted and not paid; null = not offered.
  final VoidCallback? onCancelRequest;

  /// The seat is held and the student came back from the payment page: the bank has not confirmed yet.
  final bool unconfirmed;

  /// 429 `seat_hold_limit`: booking opens again at this instant.
  final DateTime? holdUntil;

  /// "Agree with the teacher" (a student; null = not offered), shown on an in-person package and to who holds a seat.
  final VoidCallback? onContact;
  final bool contacting;

  /// The teacher's other packages, on a full one.
  final VoidCallback? onOthers;

  final TeacherPackage package;
  final VoidCallback? onJoin, onLeave;

  /// "My address" on a home visit package I hold (give or change it); null = not offered.
  final VoidCallback? onAddress;
  final Future<void> Function()? onRefresh;
  final bool busy, joinOff;

  /// The leave sheet (Stu2Teachers `sheet=leave`): what leaving costs, "Stay" as the forward button.
  Future<void> _confirmLeave(BuildContext context) async {
    final p = package;
    // F12: the refund warning follows what I PAID (my booking), never the package's price now (a free seat of a package
    // that has a price since, or a paid seat of one made free)
    final paid = booking?.paidSomething ?? (p.myEnrollment?.status == 'active' && !p.isFree);
    final waiting = p.myEnrollment?.status == 'waitlisted';
    final go = await showAppSheet<bool>(
      context,
      (ctx) => AppSheetContent(
        title: (waiting ? 'pkb_leave_wait_q' : 'pkb_leave_q').tr,
        icon: DirIcons.logout,
        tone: AppTone.danger,
        children: [
          Text(
            (paid ? 'pkb_leave_paid_body' : waiting ? 'pkb_leave_wait_body' : 'pkb_leave_body').tr,
            key: ValueKey('package.leave.body.${paid ? 'paid' : waiting ? 'wait' : 'free'}'),
            style: AppType.body(ctx).copyWith(color: ctx.colors.textDark),
          ),
          // a seat I leave takes its classes out of my schedule (a waiting-list place has none)
          if (!waiting && !p.isRecorded) ...[
            AppSpace.gapXs,
            Text('pkb_leave_calendar'.tr, key: const ValueKey('package.leave.calendar'), style: AppType.body(ctx).copyWith(color: ctx.colors.textDark)),
          ],
          AppSpace.gapLg,
          AppButtonRow(
            primary: AppButton.hot(key: const ValueKey('package.leave.stay'), label: (waiting ? 'pkb_leave_wait_stay' : 'pkb_leave_stay').tr, onPressed: () => Navigator.of(ctx).pop(false)),
            secondary: [
              AppButton.danger(
                key: const ValueKey('package.leave.go'),
                label: (waiting ? 'pkb_leave_wait_go' : 'pkb_leave_go').tr,
                dangerOutline: true,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ],
      ),
    );
    if (go == true) onLeave?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final p = package;
    final bk = booking;
    // D-2956: an individual package never queues; a new booking on a closed course or a paused package is not open
    final state = bk == null ? packageJoinState(p) : bkJoinState(bk);
    // D-2920: a booking the teacher approves first (null = books directly)
    final req = packageRequestState(p);
    final waiting = req == PackageRequestState.waiting;
    final mine = packageJoinMine(state);
    final approvedReq = req == PackageRequestState.approved;
    final paused = bk?.paused ?? p.status == 'paused';
    // the course is closed: nothing new is booked or asked for (an accepted request still pays, a seat stays mine)
    final shut = (bk?.courseClosed ?? p.courseClosed) && !mine && !approvedReq && !waiting && p.myEnrollment?.status != 'refund_due';
    final asking = !shut && !paused && (req == PackageRequestState.ask || req == PackageRequestState.declined);
    // an acceptance that ended unpaid: the button asks again (D-2957)
    final askAgain = req == PackageRequestState.declined || bk?.ended != null;
    final limited = holdUntil != null && (state == PackageJoinState.pay || state == PackageJoinState.retryPayment);
    final until = limited ? holdUntil : p.myEnrollment?.expiresAt;
    final counting = until != null && (limited || state == PackageJoinState.pendingPayment || state == PackageJoinState.offered);
    // the place line is the card's and the sheet's: the area while the centre address is hidden, never an address on a
    // place by agreement (D-2935, F02, F07); an older server's package keeps its own words
    final place = bk != null && bk.offer != null
        ? bkPlaceText(bk)
        : packagePlaceText(inPerson: p.inPerson, location: p.location, area: TeacherArea.of(p.hub), arrange: p.hub.arrangeWithStudent);
    final first = packageFirstDay(p.schedule, p.startDate);
    final teacher = (p.teacher?.name ?? '').trim();
    // a checkout open now says its own amount (a price that changed meanwhile, a coupon)
    final due = state == PackageJoinState.pendingPayment || state == PackageJoinState.offered || (bk?.pricedForMe ?? false) ? bk?.mine?.priceDue : null;
    final price = packagePriceLabel(due ?? p.finalPrice, p.currency);
    // B1 #6: accepted, and the group filled up meanwhile: Pay is off and the box says why
    final notPayable = (bk?.notPayable ?? false) && p.myEnrollment?.status == 'approved';
    final hero = AppHero(
      aboveTitle: teacher.isEmpty
          ? null
          : Text(t('باقة مع $teacher', 'A package with $teacher'), style: AppType.label(context).copyWith(color: c.onHeroMuted)),
      title: p.title,
      subtitle: [
        if (p.isLinked && (p.course?.name ?? '').isNotEmpty) p.course!.name,
        ...packageSubjectParts(p),
        if (first != null) packageStartsText(first),
      ].join(AppConfig.lang == 'ar' ? '، ' : ', '),
      icon: Icons.inventory_2_outlined,
    );

    final classes = packageClassRows(p);

    // ── the facts: the teacher, the subject, who it is for, how, how long, then the days and times
    final table = PackageFactsTable(
      rows: [
        if (teacher.isNotEmpty) (t('المعلم', 'Teacher'), teacher),
        if (p.isLinked && (p.course?.name ?? '').isNotEmpty) (t('الدورة', 'Course'), p.course!.name),
        if (packageSubjectParts(p).isNotEmpty) (t('المادة', 'Subject'), packageSubjectParts(p).join(AppConfig.lang == 'ar' ? '، ' : ', ')),
        if (!p.isLinked)
          (
            t('نوع الحصص', 'Class type'),
            p.maxStudents <= 1 ? t('فردي', 'One to one') : t('مجموعة طلاب، حتى ${appDigits('${p.maxStudents}')}', 'A group, up to ${p.maxStudents}'),
          ),
        (t('طريقة الدراسة', 'How'), packageHowLabel(p, forStudent: true)),
        // one wording everywhere for a place by agreement: «المكان بالاتفاق مع المعلم» (card, sheet, this page)
        if (bk != null && bkPlaceOf(bk) == 'agreed') ('u6_place'.tr, 'pkb_place_agreed'.tr) else if (place != null) ('u6_place'.tr, place),
        (t('الحصص', 'Classes'), '${sessionsText(p.sessionsCount)} × ${minutesText(p.sessionMinutes)}'),
        if (p.waitlistCount > 0 && !p.isRecorded) (t('قائمة الانتظار', 'Waiting list'), waitingText(p.waitlistCount)),
      ],
      // a recorded package has no times to agree: no schedule block at all
      scheduleTitle: p.isRecorded ? null : t('المواعيد', 'Schedule'),
      // the teacher set the times (a group's schedule, an individual `fixed`, D-3101): the student picks nothing
      scheduleNote: p.schedule != null
          ? t('ثابتة طول الباقة', 'Fixed for the whole package')
          : (bk != null && !p.isRecorded && bkImposedTimes(bk)?.announced == false ? 'w27b_teacher_set_times'.tr : null),
      classes: p.isRecorded ? const [] : classes,
      schedule: p.isRecorded || classes.isNotEmpty
          ? null
          : packageScheduleText(p.schedule, p.sessionsCount) ??
              // an individual package: how its times are set (picked from the teacher's times, or proposed)
              (bk == null ? null : bkTimesSummary(bk)) ??
              t('المعلم يتفق مع الطلاب على المواعيد', 'The teacher agrees the times with the students'),
    );

    // ── the state box: ONE state, ONE button
    final canAct = packageJoinActionable(state) && !joinOff && state != PackageJoinState.waitlisted && !waiting;
    final payable = !limited && !asking && !waiting && (state == PackageJoinState.pay || state == PackageJoinState.retryPayment || state == PackageJoinState.pendingPayment || state == PackageJoinState.offered) && !p.isFree;
    final String primaryLabel = asking ? (askAgain ? 'pkr_ask_again' : 'pkr_ask').tr : switch (state) {
      // the amount stands beside the button (the box's total, the phone's bar): the button does not repeat it
      PackageJoinState.pay || PackageJoinState.pendingPayment || PackageJoinState.offered when payable => 'pkb_pay_now'.tr,
      PackageJoinState.pay || PackageJoinState.pendingPayment || PackageJoinState.offered => 'pkb_pv_confirm_pay'.tr.replaceAll('{price}', price),
      PackageJoinState.join => 'pkb_join_join'.tr,
      PackageJoinState.joinWaitlist => 'pkb_join_waitlist'.tr,
      _ => packageJoinLabel(state, position: p.myEnrollment?.position),
    };
    // a state with nothing to press has no dead button: its box says what to do
    final showPrimary = packageJoinActionable(state) && !limited && !(joinOff && !mine) && !waiting;
    // a seat taken: its classes are in my schedule
    // D-2945: an individual booking has its own series (my_enrollment.series_id), a group the package's
    final seriesId = p.myEnrollment?.seriesId ?? p.seriesId;
    final mySchedule = state == PackageJoinState.active && seriesId != null;
    // back from the payment page with no word from the bank: checking comes first, paying again is the small button
    final checkFirst = state == PackageJoinState.pendingPayment && unconfirmed && onRefresh != null;
    final primary = checkFirst
        ? AppButton.hot(key: const ValueKey('package.check'), label: 'u6_hold_check'.tr, expand: true, onPressed: busy ? null : () => onRefresh!())
        : mySchedule
        ? AppButton.hot(
            key: const ValueKey('package.schedule'),
            label: 'pkb_pv_open_schedule'.tr,
            expand: true,
            onPressed: () => Navigator.of(context).pushNamed('/calendar'))
        : state == PackageJoinState.active && onOpenCourse != null
        // paid (or joined) and no classes of my own in the schedule yet: the course itself is the next step
        ? AppButton.hot(key: const ValueKey('package.course'), label: 'pkb_open_course'.tr, expand: true, onPressed: onOpenCourse)
        : paused && approvedReq
        // accepted, and the package is paused meanwhile: the payment waits (D-2956)
        ? AppButton.hot(key: const ValueKey('package.join.paused'), label: 'pkb_pay_now'.tr, expand: true, onPressed: null)
        : !showPrimary
        ? null
        : AppButton.hot(
            key: ValueKey('package.join.${state.name}'),
            label: primaryLabel,
            icon: asking ? Icons.send_rounded : payable ? null : Icons.add_rounded,
            busy: busy,
            expand: true,
            onPressed: canAct && !busy && !notPayable ? onJoin : null,
          );
    final seats = packageSeatsText(p);
    final (PackageBoxTone tone, String headline, IconData? headIcon, Color headColor, String? message) = switch (state) {
      _ when limited => (PackageBoxTone.plain, 'u6_limit_title'.tr, Icons.timer_outlined, c.textDark, 'u6_limit_body'.tr),
      _ when paused && !mine => (PackageBoxTone.plain, 'pkb_paused'.tr, Icons.pause_circle_outline_rounded, c.textMedium, approvedReq ? 'pkb_paused_body'.tr : null),
      _ when shut => (PackageBoxTone.plain, 'pkb_booking_closed'.tr, Icons.lock_outline_rounded, c.textMedium, 'pkb_booking_closed_body'.tr),
      _ when waiting => (PackageBoxTone.wait, 'pkr_waiting_title'.tr, Icons.hourglass_top_rounded, k.accent(AppAccent.sky).ink, 'pkr_waiting_body'.tr),
      _ when req == PackageRequestState.approved && state == PackageJoinState.pay =>
        (PackageBoxTone.ok, 'pkr_approved_title'.tr, Icons.check_circle_rounded, k.ok.ink, 'pkr_approved_body'.tr),
      _ when req == PackageRequestState.declined => (PackageBoxTone.plain, 'pkr_declined_title'.tr, Icons.info_outline_rounded, c.textMedium, 'pkr_declined_body'.tr),
      _ when asking && (state == PackageJoinState.pay || state == PackageJoinState.join) =>
        (PackageBoxTone.on, seats.isEmpty ? 'u6_open'.tr : seats, null, k.ok.ink, 'pkr_ask_note'.tr),
      PackageJoinState.retryPayment => (PackageBoxTone.on, 'u6_retry_title'.tr, Icons.credit_card_off_outlined, k.warmTone.ink, 'u6_retry_body'.tr),
      PackageJoinState.refundDue => (PackageBoxTone.wait, 'u6_refund_title'.tr, Icons.verified_outlined, k.accent(AppAccent.sky).ink, 'u6_refund_body'.tr),
      PackageJoinState.refundSeatFree => (PackageBoxTone.ok, 'u6_refund_title'.tr, Icons.verified_outlined, k.ok.ink, 'u6_refund_free_body'.tr),
      PackageJoinState.underReview => (PackageBoxTone.wait, 'u6_review_chip'.tr, Icons.hourglass_top_rounded, k.accent(AppAccent.sky).ink, 'u6_review_body'.tr),
      PackageJoinState.active => (
          PackageBoxTone.ok,
          'pkb_join_active'.tr,
          Icons.check_circle_rounded,
          k.ok.ink,
          p.isRecorded
              ? 'pkb_pv_lessons_on_course'.tr
              : seriesId != null
                  ? 'pkb_pv_in_schedule'.tr
                  : (bk?.mine?.times.isNotEmpty ?? false) || (bk?.offer?.timeMode == 'fixed')
                      // times fixed or picked already: never "the teacher agrees the times with you"
                      ? 'pkb_active_times_set'.tr
                      : 'pkb_pv_agree_times'.tr,
        ),
      PackageJoinState.waitlisted => (
          PackageBoxTone.wait,
          packageJoinLabel(state, position: p.myEnrollment?.position),
          Icons.hourglass_top_rounded,
          k.accent(AppAccent.sky).ink,
          (p.isFree ? 'pkb_pv_wait_free' : 'pkb_pv_wait_paid').tr,
        ),
      PackageJoinState.pendingPayment => (PackageBoxTone.on, 'pkb_pv_held'.tr, null, k.warmTone.ink, unconfirmed ? 'u6_hold_wait'.tr : bkHoldBody(bk)),
      PackageJoinState.offered => (PackageBoxTone.on, 'pkb_pv_offered'.tr, null, k.warmTone.ink, null),
      PackageJoinState.full => (PackageBoxTone.plain, 'u6_full'.tr, null, c.textMedium, [if (p.hub.retryPayment) 'u6_full_after_decline'.tr, 'u6_full_body'.tr].join(' ')),
      PackageJoinState.joinWaitlist => (PackageBoxTone.plain, 'u6_full'.tr, null, c.textMedium, '${p.hub.retryPayment ? '${'u6_full_after_decline'.tr} ' : ''}${'pkb_pv_join_wait_body'.tr}'),
      PackageJoinState.closed || PackageJoinState.notOpen => (PackageBoxTone.plain, packageJoinLabel(state), Icons.block_rounded, c.textMedium, null),
      _ => (PackageBoxTone.on, seats.isEmpty ? 'u6_open'.tr : seats, null, k.ok.ink, null),
    };
    final cancelRequest = (waiting || approvedReq) && onCancelRequest != null
        ? AppButton.ghost(key: const ValueKey('package.request.cancel'), label: 'pkr_cancel'.tr, size: AppButtonSize.sm, onPressed: busy ? null : onCancelRequest)
        : null;
    // my schedule is the big button of a seat with classes: the course stays one small tap away
    final courseLink = mySchedule && onOpenCourse != null
        ? AppButton.ghost(key: const ValueKey('package.course'), label: 'pkb_open_course'.tr, size: AppButtonSize.sm, onPressed: onOpenCourse)
        : null;
    final leaveSeat = mine
        ? AppButton.ghost(
            key: const ValueKey('package.leave'),
            label: (state == PackageJoinState.waitlisted ? 'pkb_leave_wait_go' : 'pkb_leave_go').tr,
            size: AppButtonSize.sm,
            onPressed: busy ? null : () => _confirmLeave(context),
          )
        : null;
    final leave = cancelRequest ?? (mine
        ? (courseLink == null ? leaveSeat : Wrap(spacing: AppSpace.xs, children: [courseLink, leaveSeat!]))
        : state == PackageJoinState.full && onOthers != null
            ? AppButton.ghost(key: const ValueKey('package.others'), label: 'u6_others'.tr, size: AppButtonSize.sm, onPressed: onOthers)
            : null);
    final payAgain = checkFirst
        ? AppButton.ghost(key: const ValueKey('package.join.pendingPayment'), label: 'u6_hold_unpaid'.tr, size: AppButtonSize.sm, onPressed: canAct && !busy ? onJoin : null)
        : null;
    final seated = mine && state != PackageJoinState.waitlisted;
    final contact = onContact != null && (seated || (p.inPerson && p.status == 'published' && state != PackageJoinState.underReview))
        ? PackageContactBox(
            icon: p.inPerson ? Icons.handshake_outlined : Icons.chat_bubble_outline_rounded,
            title: (p.inPerson ? 'u6_agree_title' : 'u6_ask_title').tr,
            message: [
              p.inPerson ? bkContactBody(bk, seated: seated, schedule: p.schedule != null, status: p.myEnrollment?.status) : 'u6_ask_body'.tr,
              if (p.hub.showPhone) 'u6_agree_phone'.tr,
            ].join(' '),
            label: (p.inPerson && bkContactAgrees(bk, schedule: p.schedule != null, status: p.myEnrollment?.status) ? 'u6_agree_action' : 'u6_ask_action').tr,
            busy: contacting,
            onTap: onContact,
          )
        : null;

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= Breakpoints.mobile;
      // a phone pins the pay bar, so the box has no button of its own there
      final bar = !wide && primary != null;
      final stateBox = PackageStateBox(
        seatsTaken: limited || packageJoinRefund(state) || state == PackageJoinState.underReview ? null : packageSeatsShown(p),
        seatsMax: p.maxStudents,
        tone: tone,
        headline: headline,
        headlineIcon: headIcon,
        headlineColor: headColor,
        message: notPayable ? 'pkb_not_payable'.tr : message,
        countUntil: counting ? until : null,
        countLabel: limited ? 'u6_limit_count'.tr : counting ? (state == PackageJoinState.offered ? 'pkb_pv_keep_it' : 'pkb_pv_finish_within').tr : null,
        onCountDone: onRefresh,
        // a phone's pay bar already says the amount
        total: asking || (payable && !bar) ? price : null,
        totalNote: payable && p.sessionsCount > 1 ? 'pkb_pv_per_class'.tr.replaceAll('{price}', packagePriceLabel((due ?? p.finalPrice) / p.sessionsCount, p.currency)) : null,
        primary: bar ? null : primary,
        link: payAgain == null ? leave : Wrap(spacing: AppSpace.xs, children: [payAgain, ?leave]),
      );
      // a home visit seat I hold: the address I gave (or the ask for it, for a seat booked before it was asked)
      final address = onAddress != null && seated && p.asksAddress && p.myEnrollment?.status != 'waitlisted'
          ? PackageAddressBox(contact: p.myEnrollment?.contact, onEdit: onAddress!, busy: busy)
          : null;
      // the box says where the booking stands only when its headline is that booking's own; about anything else (a
      // limit, a paused package, a closed course, a full package, a failed payment) the status line stays
      final boxSaysStatus = !limited && !shut && !(paused && !mine) &&
          (waiting ||
              req == PackageRequestState.declined ||
              (approvedReq && state == PackageJoinState.pay) ||
              state == PackageJoinState.pendingPayment ||
              state == PackageJoinState.offered ||
              state == PackageJoinState.active);
      final block = booking != null && bkStatusShows(booking!)
          ? PackageBookingStatus(
              package: booking!,
              saidStatus: boxSaysStatus,
              saidAmount: payable,
              saidNotPayable: notPayable,
            )
          : null;
      final status = block != null && block.showsAnything(context) ? block : null;
      final side = contact == null && address == null && status == null
          ? stateBox
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              stateBox,
              if (status != null) ...[const SizedBox(height: AppSpace.md), status],
              if (address != null) ...[const SizedBox(height: AppSpace.md), address],
              if (contact != null) ...[const SizedBox(height: AppSpace.md), contact],
            ]);
      final joinOffBanner = joinOff && !mine
          ? AppBanner(icon: Icons.lock_outline_rounded, color: c.warning, text: t('الانضمام للباقات موقّف الحين من إدارة المنصة.', 'Joining packages is switched off by the platform right now.'))
          : null;
      final Widget facts = AppCard(
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 5, child: table),
                const SizedBox(width: AppSpace.md),
                Expanded(flex: 3, child: side),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [side, const SizedBox(height: AppSpace.md), table]),
      );
      final list = SdHeroList(hero: hero, width: AppWidth.wide, children: [
        facts,
        if (joinOffBanner != null) ...[const SizedBox(height: AppSpace.md), joinOffBanner],
        if (p.goal.trim().isNotEmpty)
          AppSection(title: t('الهدف', 'Goal'), child: UserText(p.goal.trim(), style: AppType.body(context).copyWith(color: c.textDark))),
        if (p.description.trim().isNotEmpty)
          AppSection(title: t('عن الباقة', 'About the package'), child: UserText(p.description.trim(), style: AppType.body(context).copyWith(color: c.textDark))),
        const SizedBox(height: AppSpace.lg),
      ]);
      final body = onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
      if (!bar) return body;
      return Column(children: [
        Expanded(child: body),
        Container(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.md),
          decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: k.line, width: AppBorder.hairline))),
          child: Row(children: [
            if (payable || mySchedule)
              Flexible(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpace.md),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(mySchedule ? 'pkb_card_joined'.tr : packageAmountLabel(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                    Text(mySchedule ? sessionsText(p.sessionsCount) : price, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
                  ]),
                ),
              ),
            Expanded(flex: 2, child: primary),
          ]),
        ),
      ]);
    });
  }
}

// ── my teachers ─────────────────────────────────

class MyTeachersPage extends StatefulWidget {
  const MyTeachersPage({super.key, this.api, this.bookings, this.asTab = false, this.fromTeachers = false});

  /// A tab of the student home.
  final bool asTab;

  /// Opened from the teachers' list: "New teacher" is one Back away. Otherwise it opens the Teachers tab.
  final bool fromTeachers;

  final TeachersApi? api;

  /// Reads my open bookings (tests pass a fake); null = GET /me/package-bookings.
  final Future<List<PaChildBooking>> Function()? bookings;

  @override
  State<MyTeachersPage> createState() => _MyTeachersPageState();
}

class _MyTeachersPageState extends State<MyTeachersPage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  List<MyTeacher>? _items;
  String? _error;

  /// My open bookings (D-3125), read beside the teachers: neither one's failure hides the other.
  List<PaChildBooking>? _bookings;
  String? _bookingsError;

  /// Any booking of mine that moves (accepted, declined, a seat offered, paid) reloads both lists.
  EventOrPoll? _watch;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    if (packagesOff()) return;
    _watch = EventOrPoll(
      names: const {LiveEvents.packageRequestUpdated},
      match: (_) => true,
      every: const Duration(minutes: 1),
      fallbackEvery: const Duration(minutes: 5),
      poll: _load,
    )..start();
  }

  @override
  void dispose() {
    _watch?.stop();
    super.dispose();
  }

  Future<void> _load() => Future.wait<void>([_loadTeachers(), if (!packagesOff()) _loadBookings()]);

  Future<void> _loadTeachers() async {
    try {
      final r = await _api.myTeachers();
      if (mounted) {
        setState(() {
          _items = r;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = teachersErrorText(e));
    }
  }

  Future<void> _loadBookings() async {
    try {
      final r = await (widget.bookings ?? fetchMyBookings)();
      if (mounted) {
        setState(() {
          _bookings = r;
          _bookingsError = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _bookingsError = teachersErrorText(e));
    }
  }

  void _browse() {
    if (widget.fromTeachers) {
      Navigator.of(context).maybePop();
      return;
    }
    if (!widget.asTab) Navigator.of(context).popUntil((r) => r.isFirst);
    AppNavigator.requestedTab.value = null;
    AppNavigator.requestedTab.value = 'teachers';
  }

  Future<void> _openBooking(PaChildBooking b, {bool pay = false}) async {
    final confirm = pay && myBookingStep(b) == MyBookingStep.confirm;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/packages/${b.package.id}'),
      builder: (_) => PackagePage(packageId: b.package.id, api: _api, autoPay: pay && !confirm, autoJoin: confirm),
    ));
    if (mounted) unawaited(_load());
  }

  Future<void> _cancelBooking(PaChildBooking b) async {
    final request = const {'requested', 'waitlisted'}.contains(b.status);
    final ok = await appConfirm(context,
        message: (request ? 'pkr_cancel_confirm' : 'pkp_cancel_confirm').tr, danger: true, confirmLabel: (request ? 'pkp_cancel_request' : 'pkp_cancel_booking').tr, cancelLabel: 'ds_back'.tr);
    if (!ok || !mounted) return;
    try {
      await _api.leave(b.package.id);
      showAppNotice('pkp_cancelled_notice'.tr);
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => SdArea(area: AppArea.learn, child: BasePage(
        width: AppWidth.reading,
        appBar: widget.asTab
            ? ScreenAppBar(title: 'mbk_title'.tr, showBack: false, onRefresh: _load)
            : ScreenAppBar(title: t('معلميّ', 'My teachers')),
        child: SafeArea(
          child: _items == null && _error == null
              ? const AppListSkeleton(items: 3)
              : MyTeachersView(
                  items: _items ?? const [],
                  error: _items == null ? _error : null,
                  bookings: _bookings ?? const [],
                  bookingsError: _bookings == null ? _bookingsError : null,
                  onRetry: _load,
                  onBooking: _openBooking,
                  onPayBooking: (b) => _openBooking(b, pay: true),
                  onCancelBooking: _cancelBooking,
                  onRefresh: _load,
                  onBrowse: _browse,
                  onTeacher: (m) => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => TeacherProfilePage(teacherId: m.teacher.userId, initial: m.teacher, api: _api),
                  )),
                  onMessage: (m) => openChatWith(context, peerId: m.teacher.userId),
                  onPackage: (pk) async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PackagePage(packageId: pk.id, initial: pk, api: _api)));
                    if (mounted) unawaited(_load());
                  },
                ),
        ),
      ));
}

/// My teachers (Stu2Teachers `screen=mine`): the learn hero with the counts, my open bookings (D-3125), then one card
/// per teacher with the package they study, the next class and "Message".
class MyTeachersView extends StatelessWidget {
  const MyTeachersView({
    super.key,
    required this.items,
    this.onTeacher,
    this.onPackage,
    this.onBrowse,
    this.onRefresh,
    this.onMessage,
    this.bookings = const [],
    this.onBooking,
    this.onPayBooking,
    this.onCancelBooking,
    this.error,
    this.bookingsError,
    this.onRetry,
  });

  final List<MyTeacher> items;

  /// What is not a seat yet: waiting for my payment, for the teacher or for a seat.
  final List<PaChildBooking> bookings;
  final ValueChanged<PaChildBooking>? onBooking, onPayBooking, onCancelBooking;

  /// A list that could not be read says so in its own place; the other one stays.
  final String? error, bookingsError;
  final VoidCallback? onRetry;
  final ValueChanged<MyTeacher>? onTeacher, onMessage;
  final ValueChanged<TeacherPackage>? onPackage;
  final VoidCallback? onBrowse;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final packages = items.fold<int>(0, (s, m) => s + m.activePackages.length);
    final next = [for (final m in items) ?m.nextSession]..sort();
    final hero = AppHero(
      title: t('معلميّ', 'My teachers'),
      subtitle: t('اللي تدرس معهم الحين', 'The teachers you study with now'),
      headAction: onBrowse == null
          ? null
          : AppChip(key: const ValueKey('myteachers.browse'), label: t('معلم جديد', 'New teacher'), icon: Icons.person_search_outlined, onHero: true, onTap: onBrowse),
      stats: items.isEmpty
          ? const []
          : [
              AppHeroStat(value: appDigits('${items.length}'), label: t('معلمين', 'Teachers')),
              AppHeroStat(value: appDigits('$packages'), label: t('باقات شغّالة', 'Active packages')),
              if (next.isNotEmpty) AppHeroStat(value: AppTime.date(next.first, pattern: 'EEE'), label: t('أقرب حصة', 'Next class')),
            ],
    );
    final cards = <Widget>[
      if (bookingsError != null) ...[
        AppCard(key: const ValueKey('mbk.error'), title: 'mbk_title'.tr, child: AppErrorState(message: bookingsError, onRetry: onRetry)),
        const SizedBox(height: AppSpace.lg),
      ],
      if (bookings.isNotEmpty) ...[
        MyBookingsSection(key: const ValueKey('mbk.section'), items: bookings, onOpen: onBooking, onPay: onPayBooking, onCancel: onCancelBooking),
        const SizedBox(height: AppSpace.lg),
      ],
      if (error != null)
        AppCard(child: AppErrorState(message: error, onRetry: onRetry))
      else if (items.isEmpty && bookings.isEmpty)
        AppCard(
          child: AppEmpty(
            icon: Icons.school_outlined,
            title: t('ما عندك معلمين للحين', 'No teachers yet'),
            message: t('انضم لباقة معلم وتلقاه هنا مع موعد حصتك الجاية.', 'Join a teacher\'s package to find them here with your next session.'),
            actionLabel: t('تصفح المعلمين', 'Browse teachers'),
            onAction: onBrowse,
          ),
        )
      else
        for (final (i, m) in items.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          AppDeal(
            index: i,
            group: 'teachers.mine',
            child: MyTeacherCard(
              key: ValueKey('myteacher.${m.teacher.userId}'),
              initial: teacherInitialName(m.teacher.name).trim().isEmpty ? '؟' : teacherInitialName(m.teacher.name).trim().characters.first,
              name: m.teacher.name,
              subject: teachersJoin(m.teacher.taughtNames),
              tone: k.subject(teacherKitSubject(m.teacher.subjects.isEmpty ? '' : m.teacher.subjects.first)).tone,
              packageTitle: m.activePackages.isEmpty
                  ? t('ما فيه باقة شغّالة', 'No active package')
                  : '${m.activePackages.first.title}${m.activePackages.length > 1 ? ' +${appDigits('${m.activePackages.length - 1}')}' : ''}',
              nextText: m.nextSession == null
                  ? t('ما فيه حصة جاية محددة', 'No next class set')
                  : '${t('الحصة الجاية', 'Next class')}: ${appDigits('${AppTime.date(m.nextSession!, pattern: 'EEEE')} ${AppTime.time(m.nextSession!)}')}',
              usedText: m.sessionsTotal > 0 ? t('${appDigits('${m.sessionsDone}')} من ${appDigits(sessionsText(m.sessionsTotal))}', '${m.sessionsDone} of ${sessionsText(m.sessionsTotal)}') : null,
              progress: m.sessionsTotal > 0 ? m.sessionsDone / m.sessionsTotal : null,
              messageLabel: t('راسل', 'Message'),
              onTap: m.activePackages.isNotEmpty && onPackage != null ? () => onPackage!(m.activePackages.first) : (onTeacher == null ? null : () => onTeacher!(m)),
              onMessage: onMessage == null ? null : () => onMessage!(m),
            ),
          ),
        ],
    ];
    final list = SdHeroList(hero: hero, width: AppWidth.wide, children: cards);
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}
