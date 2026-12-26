// lib/features/parent/parent_overview_page.dart — the parent's "Today" tab (Track B.5, D-305), redrawn for the
// redesign (Pa2Today `screen=today|all|empty`, phase 4).
//
//   one child   (the child picked in the top bar's switcher, or the only one, with the server's pulse) the child's
//               hero (ParentPulseHero: greeting · "<name> is doing well this week" · one sentence · Full report (hot)
//               · Message the teacher · attendance / average / missed), then "Needs your attention", "This week",
//               Subjects; on a wide screen a side column with the 6-week bars, the learning path ring and the newest
//               marks (parent_pulse_widgets.dart)
//   all         (the "All" chip, or no pulse: an older server, `parent.insights` off) "My children's day": classes
//               today and a live one now, then one card per child: who · courses · attendance · open alerts ·
//               today's classes (a live tag on the running one) · newest marks · next exam; the card opens the
//               child's report
//   bookcase    both views end with «مكتبة أبنائي» (parent_home_shelf.dart): one shelf per child (the picked child's
//               first), its active courses as books; a book opens the child's course page
//   empty       no child linked yet: how linking works in three steps → the link page (and "add your child" when
//               the parent may create the child's account, `parent.create_child`)
// Data: ParentOverviewProvider (GET /api/v1/parent/overview — ONE call; the home budget in test/perf counts it).
// Skeleton while it loads, ErrorRetry (retried by itself when the connection comes back), pull to refresh.
// ParentOverviewBody takes plain values (test/ui/parent_home_layout_test.dart).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/home/home_booking.dart';
import 'package:flutter_education_app/core/offline/app_connectivity.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/boot_splash.dart' show SplashState;
import 'package:flutter_education_app/design/home_kit.dart' show HomeHeader;
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../config/theme/theme_config_provider.dart';
import '../auth/auth_provider.dart';
import 'pa_kit.dart';
import 'parent_home_shelf.dart';
import 'parent_message_teacher.dart';
import 'parent_overview.dart';
import 'parent_pulse.dart';
import 'parent_pulse_widgets.dart';
import 'parent_reports_page.dart';
import 'pay/pa_package_card.dart' show paPackagePrice;
import 'pay/pa_packages_page.dart' show PaPackagesPage;

class ParentOverviewPage extends StatefulWidget {
  const ParentOverviewPage({
    super.key,
    required this.onOpenAlerts,
    required this.onOpenLink,
    required this.onOpenChildren,
    this.onAddChild,
    this.onBook,
    this.footer,
  });

  /// "Book a new subject for <child>" (kill switch `booking`); null = not offered.
  final ValueChanged<int>? onBook;

  /// Alerts tab, optionally filtered on one child.
  final void Function(int? childId) onOpenAlerts;
  final VoidCallback onOpenLink;
  final VoidCallback onOpenChildren;

  /// "Add your child" (the parent creates the child's account); null = not offered.
  final VoidCallback? onAddChild;

  /// Under the page (the children's organizations card).
  final Widget? footer;

  @override
  State<ParentOverviewPage> createState() => _ParentOverviewPageState();
}

class _ParentOverviewPageState extends State<ParentOverviewPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    AppConnectivity.instance.online.addListener(_onConnectivity);
    // a child's booking moved (accepted, paid, cancelled): the bookings card follows
    _bookings = LiveEvents.instance.listen({LiveEvents.packageRequestUpdated}, (_) => _reload());
  }

  StreamSubscription<LiveEvent>? _bookings;

  void _reload() {
    if (mounted) context.read<ParentOverviewProvider>().load(silent: true);
  }

  void _openBookings(ParentChildOverview ch) => paPush<void>(context, PaPackagesPage(childId: ch.id),
      settings: RouteSettings(name: '/parent/children/${ch.id}/packages')).then((_) => _reload());

  @override
  void dispose() {
    _bookings?.cancel();
    AppConnectivity.instance.online.removeListener(_onConnectivity);
    super.dispose();
  }

  void _onConnectivity() {
    if (!mounted || !AppConnectivity.instance.isOnline) return;
    final p = context.read<ParentOverviewProvider>();
    if (p.hasError && !p.loaded) p.load();
  }

  void _openChild(ParentChildOverview ch) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ParentChildReportScreen(studentId: ch.id, studentName: ch.name)),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.watch<ParentOverviewProvider>();
    final user = context.watch<MyAuthProvider>().currentUser;
    return AppRefresh(
      onRefresh: () => p.load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpace.xl),
        children: [
          ParentOverviewBody(
            greeting: ParentHomeGreeting(name: _firstOr(user?.name, 'role_parent'.tr), helpPageId: 'home.parent'),
            data: p.data,
            loading: p.isLoading && !p.loaded,
            error: p.hasError && !p.loaded ? (p.errorMessage ?? 'generic_error'.tr) : null,
            onRetry: p.load,
            onOpenAlerts: widget.onOpenAlerts,
            onOpenLink: widget.onOpenLink,
            onOpenChildren: widget.onOpenChildren,
            onOpenChild: _openChild,
            onAddChild: widget.onAddChild,
            onBook: widget.onBook,
            onOpenBookings: _openBookings,
          ),
          if (widget.footer != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: paWide(context) ? AppSpace.lg : AppSpace.md),
              child: widget.footer,
            ),
        ],
      ),
    );
  }
}

/// The greeting's plain values: the parent's name and the Info button's page id (drawn by the tab's top bar).
class ParentHomeGreeting {
  const ParentHomeGreeting({required this.name, this.leading, this.shellActions = const [], this.helpPageId});

  final String name;

  /// Kept for callers: the redesign's top bar carries the profile, the bell and the messages.
  final Widget? leading;
  final List<Widget> shellActions;
  final String? helpPageId;
}

/// The Today tab, over plain values (see the file header). [greeting] null = no greeting line in the hero.
class ParentOverviewBody extends StatefulWidget {
  const ParentOverviewBody({
    super.key,
    required this.data,
    this.greeting,
    this.loading = false,
    this.error,
    this.onRetry,
    required this.onOpenAlerts,
    required this.onOpenLink,
    required this.onOpenChildren,
    required this.onOpenChild,
    this.onMessageTeacher,
    this.onAddChild,
    this.onBook,
    this.onOpenCourse,
    this.onOpenLibrary,
    this.onOpenBookings,
  });

  /// A child's bookings of teachers' packages (the bookings card's row).
  final ValueChanged<ParentChildOverview>? onOpenBookings;

  /// "Book a new subject for <child>"; null = not offered.
  final ValueChanged<int>? onBook;

  /// A book on the bookcase; null = the child's course page ([parentOpenCourse]).
  final void Function(ParentChildOverview child, int courseId)? onOpenCourse;

  /// The bookcase's knob; null = the whole bookcase behind the cabinet doors ([parentOpenLibrary]).
  final ValueChanged<List<ParentChildOverview>>? onOpenLibrary;

  final ParentOverviewData? data;
  final ParentHomeGreeting? greeting;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final void Function(int? childId) onOpenAlerts;
  final VoidCallback onOpenLink;
  final VoidCallback onOpenChildren;
  final ValueChanged<ParentChildOverview> onOpenChild;

  /// "Message the teacher" for a child (a course preselected or null); null → the message sheet itself.
  final void Function(ParentChildOverview child, int? courseId)? onMessageTeacher;

  /// "Add your child" on the empty page; null = not offered.
  final VoidCallback? onAddChild;

  @override
  State<ParentOverviewBody> createState() => _ParentOverviewBodyState();
}

class _ParentOverviewBodyState extends State<ParentOverviewBody> {
  int? _local;
  bool _localPicked = false;

  static bool get _pulseOn => !AppConfig.disableList.contains('parent.insights');

  void _select(int? id) {
    final kids = PaKids.maybeOf(context, listen: false);
    if (kids != null) {
      kids.select(id);
    } else {
      setState(() {
        _local = id;
        _localPicked = true;
      });
    }
  }

  /// The child the page is about, or null for "all". One child only: that child.
  ParentChildOverview? _current(ParentOverviewData d, PaKids? kids) {
    if (d.children.isEmpty) return null;
    if (d.children.length == 1) return d.children.first;
    // outside the dashboard the first child is shown until a chip is picked (as the old home did)
    final first = d.children.first;
    final id = kids != null ? kids.selected : (_localPicked ? _local : (_pulseOn && first.pulse != null ? first.id : null));
    if (id == null) return null;
    for (final c in d.children) {
      if (c.id == id) return c;
    }
    return null;
  }

  void _message(ParentChildOverview ch, int? courseId) {
    final cb = widget.onMessageTeacher;
    if (cb != null) return cb(ch, courseId);
    showParentMessageTeacher(context, childId: ch.id, childName: ch.name, teachers: ch.pulse?.teachers ?? const [], courseId: courseId);
  }

  void _act(ParentChildOverview ch, PulseInsight i) {
    final a = i.action;
    if (a == null) return;
    switch (a.kind) {
      case PulseActionKind.messageTeacher:
        _message(ch, a.courseId);
      case PulseActionKind.openReport:
        widget.onOpenChild(ch);
      case PulseActionKind.openAlerts:
        widget.onOpenAlerts(ch.id);
    }
  }

  /// The bookcase, [first]'s shelf on top.
  Widget _shelf(ParentOverviewData d, [ParentChildOverview? first]) {
    final kids = first == null ? d.children : [first, for (final c in d.children) if (c.id != first.id) c];
    final open = widget.onOpenLibrary;
    final course = widget.onOpenCourse;
    return ParentHomeShelf(
      children: kids,
      onOpenCourse: (c, id) => course != null ? course(c, id) : parentOpenCourse(context, c, id),
      onAll: () => open != null ? open(kids) : parentOpenLibrary(context, kids),
    );
  }

  String? get _greetingLine {
    final g = widget.greeting;
    if (g == null) return null;
    return HomeHeader.greetingLine(g.name.trim());
  }

  @override
  Widget build(BuildContext context) {
    final kids = PaKids.maybeOf(context);
    final d = widget.data;
    final wide = paWide(context);
    final gutter = wide ? AppSpace.lg : AppSpace.md;

    Widget frame(Widget hero, List<Widget> body) {
      Widget content = PaStack(children: body);
      // switching children crossfades the picture in place (it is the same page, another child)
      content = AnimatedSwitcher(
        duration: AppMotion.of(context).base,
        layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
        child: KeyedSubtree(key: ValueKey('pa.today.${kids?.selected ?? _local}'), child: content),
      );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // a preview of the body alone (no dashboard band): the switcher above the hero
        if (kids == null && d != null && d.children.length > 1)
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, AppSpace.xs, gutter, AppSpace.xs),
            child: ParentChildSwitcher(children: d.children, selectedId: _current(d, null)?.id, onSelect: _select),
          ),
        AppHeroOverlap(
          hero: ValueListenableBuilder<int>(valueListenable: AppTime.version, builder: (_, _, _) => hero),
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.content.max), child: content)),
          ),
        ),
      ]);
    }

    if (d == null) {
      final hero = AppHero(kicker: _greetingLine, title: 'pa_today_title'.tr);
      if (widget.loading) return frame(hero, const [AppListSkeleton(items: 3, padding: EdgeInsets.zero)]);
      return frame(hero, [ErrorRetry(message: widget.error ?? 'generic_error'.tr, onRetry: widget.onRetry ?? () {})]);
    }
    if (d.children.isEmpty) return _empty(d, frame);

    final ch = _current(d, kids);
    final pulse = _pulseOn ? ch?.pulse : null;
    if (ch != null && pulse != null) return _one(ch, pulse, frame, wide);
    return _all(d, ch, frame);
  }

  // ── no child linked yet ─────────────────────────────────────────────────

  Widget _empty(ParentOverviewData d, Widget Function(Widget, List<Widget>) frame) {
    final pending = d.pendingRequests;
    final name = widget.greeting?.name.trim() ?? '';
    final hero = PaHero(
      kicker: name.isEmpty ? null : paFmt('pa_hello_name', {'name': name}),
      title: 'pa_empty_title'.tr,
      subtitle: 'pa_empty_sub'.tr,
    );
    final c = context.colors;
    final wide = paWide(context);
    final steps = [
      PaStep(n: 1, title: 'pa_step1_title'.tr, text: 'pa_step1_text'.tr),
      PaStep(n: 2, title: 'pa_step2_title'.tr, text: 'pa_step2_text'.tr),
      PaStep(n: 3, title: 'pa_step3_title'.tr, text: 'pa_step3_text'.tr),
    ];
    final link = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(child: AppIconBox(glyph: 'link', size: AppDashSize.disc)),
        const SizedBox(height: AppSpace.sm),
        Text('pa_my_kids_day'.tr, textAlign: TextAlign.center, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xs),
        Text(
          pending > 0
              ? countText(pending,
                  ar1: 'عندك طلب ربط واحد تحت المراجعة.', ar2: 'عندك طلبين ربط تحت المراجعة.', arFew: 'عندك {n} طلبات ربط تحت المراجعة.', arMany: 'عندك {n} طلب ربط تحت المراجعة.',
                  en1: 'One link request is waiting for review.', en: '{n} link requests are waiting for review.')
              : 'pa_empty_card_sub'.tr,
          textAlign: TextAlign.center,
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
        const SizedBox(height: AppSpace.md),
        PaGrid(columns: wide ? 3 : 1, gap: AppSpace.sm, children: steps),
        const SizedBox(height: AppSpace.md),
        Center(
          child: AppButton.primary(
            key: const ValueKey('pa.today.link'),
            label: pending > 0 ? 'pa_my_requests'.tr : 'pa_link_child'.tr,
            glyph: 'link',
            onPressed: widget.onOpenLink,
          ),
        ),
      ]),
    );
    // "Your child has no account?" (Pa2Today `screen=empty`, the side card): the parent creates it here when allowed
    final add = widget.onAddChild;
    final noAccount = AppCard(
      variant: AppCardVariant.tint,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppIconBox(glyph: 'profile', tone: c.kit.warmTone),
        const SizedBox(height: AppSpace.sm),
        Text('pa_no_account_title'.tr, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xxs),
        Text('pa_no_account_text'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
        if (add != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.secondary(
            key: const ValueKey('pa.today.add'),
            label: 'pa_add_child_cta'.tr,
            icon: Icons.person_add_alt_1_rounded,
            size: AppButtonSize.sm,
            onPressed: add,
          ),
        ],
      ]),
    );
    return frame(hero, [
      PaColumns(start: [link], end: [noAccount], startFlex: 2, endFlex: 1),
    ]);
  }

  // ── one child ───────────────────────────────────────────────────────────

  Widget _one(ParentChildOverview ch, ParentPulse p, Widget Function(Widget, List<Widget>) frame, bool wide) {
    final canMessage = parentMessageTeacherOn && p.teachers.isNotEmpty;
    final hero = ParentPulseHero(
      child: ch,
      pulse: p,
      greeting: _greetingLine,
      onOpenReport: () => widget.onOpenChild(ch),
      onMessage: canMessage ? () => _message(ch, null) : null,
    );
    final insights = ParentInsightsCard(childName: ch.name, insights: p.insights, canMessage: canMessage, onAction: (i) => _act(ch, i));
    final week = ParentWeekCard(events: p.upcoming);
    final subjects = p.subjects.isEmpty
        ? null
        : ParentSubjectsCard(
            subjects: p.subjects,
            childId: ch.id,
            childName: ch.name,
            onMessage: canMessage ? (s) => _message(ch, s.courseId) : null,
          );
    final r = p.roadmap;
    final road = r == null
        ? null
        : (r.total > 0 ? ParentPathCard(roadmap: r, childId: ch.id) : ParentRoadmapCard(roadmap: r, childName: ch.name));
    final marks = ch.latestMarks.isEmpty && ch.nextExam == null ? null : ParentMarksCard(child: ch, onOpenAll: () => widget.onOpenChild(ch));
    final six = ParentSixWeeksCard(pulse: p, childId: ch.id);
    final book = widget.onBook;
    final promo = book == null ? null : ParentBookPromo(childName: ch.name, onTap: () => book(ch.id));
    final d = widget.data;
    final shortcuts = ParentShortcuts(
      alerts: d?.alertsTotal ?? 0,
      requests: d?.pendingRequests ?? 0,
      onAlerts: () => widget.onOpenAlerts(ch.id),
      onChildren: widget.onOpenChildren,
      onMessage: canMessage ? () => _message(ch, null) : null,
      onLink: widget.onOpenLink,
    );
    return frame(hero, [
      ?ParentBookingsCard.of([ch], onOpen: widget.onOpenBookings),
      PaColumns(start: [insights, week], end: [six, ?road, ?marks, ?promo], startFlex: 2, endFlex: 1),
      ?subjects,
      if (d != null) _shelf(d, ch),
      shortcuts,
    ]);
  }

  // ── every child ─────────────────────────────────────────────────────────

  Widget _all(ParentOverviewData d, ParentChildOverview? only, Widget Function(Widget, List<Widget>) frame) {
    final shown = only == null ? d.children : [only];
    final reachable = parentMessageTeacherOn ? shown.where((c) => c.pulse?.teachers.isNotEmpty ?? false).firstOrNull : null;
    final now = DateTime.now().toUtc();
    final live = [
      for (final c in d.children)
        for (final s in c.todaySessions)
          if (s.startsAt != null && s.endsAt != null && !now.isBefore(s.startsAt!) && now.isBefore(s.endsAt!)) (c, s),
    ];
    final today = d.sessionsToday;
    final classes = countText(today,
        ar0: 'ما فيه حصص اليوم', ar1: 'حصة وحدة اليوم', ar2: 'حصتين اليوم', arFew: '{n} حصص اليوم', arMany: '{n} حصة اليوم',
        en0: 'no classes today', en1: '1 class today', en: '{n} classes today');
    final title = paFmt(live.isEmpty ? 'pa_all_title' : 'pa_all_title_live', {'classes': appDigits(classes)});
    final atts = [for (final c in d.children) ?c.attendancePct30d];
    final avg = atts.isEmpty ? null : (atts.reduce((a, b) => a + b) / atts.length).round();
    final sub = [
      if (live.isNotEmpty) paFmt('pa_all_live_line', {'name': live.first.$1.name.split(' ').first, 'title': live.first.$2.title}),
      if (d.children.length > 1) 'pa_all_hint'.tr,
    ].join(' ');
    final hero = PaHero(
      kicker: _greetingLine,
      title: title,
      subtitle: sub.isEmpty ? null : sub,
      action: PaGlassButton(
        key: const ValueKey('pa.today.children'),
        label: 'pa_tab_kids'.tr,
        trailingIcon: Icons.chevron_right_rounded,
        onPressed: widget.onOpenChildren,
      ),
      stats: [
        AppHeroStat(label: 'pa_linked_kids'.tr, value: appDigits('${d.children.length}')),
        AppHeroStat(label: 'pa_classes_today'.tr, value: appDigits('$today')),
        AppHeroStat(label: 'pa_avg_attendance'.tr, value: avg == null ? '—' : appDigits('$avg%')),
        AppHeroStat(label: 'pa_open_alerts'.tr, value: appDigits('${d.alertsTotal}'), onTap: () => widget.onOpenAlerts(null)),
      ],
    );
    return frame(hero, [
      ?ParentBookingsCard.of(shown, onOpen: widget.onOpenBookings),
      LayoutBuilder(
        builder: (context, box) => PaGrid(
          stretch: false,
          // three blocks side by side on a desktop page (Pa2 `.k-g3`), one under the other below
          columns: box.maxWidth >= Breakpoints.desktop * .9 ? 3 : (box.maxWidth >= Breakpoints.mobile ? 2 : 1),
          children: [
            for (final x in shown)
              ParentChildOverviewCard(child: x, onOpen: () => widget.onOpenChild(x), onOpenAlerts: () => widget.onOpenAlerts(x.id)),
          ],
        ),
      ),
      _shelf(d, only),
      ParentShortcuts(
        alerts: d.alertsTotal,
        requests: d.pendingRequests,
        onAlerts: () => widget.onOpenAlerts(null),
        onChildren: widget.onOpenChildren,
        // the message sheet names its child: the first one with a teacher to write to
        onMessage: reachable == null ? null : () => _message(reachable, null),
        onLink: widget.onOpenLink,
      ),
    ]);
  }
}

/// «حجوزات المعلمين» on the parent home (D-3130): one row per child with an open booking, a payment first ("A booking
/// waits for payment for Reem"); a tap opens that child's bookings, where it is paid. From the overview's own data.
class ParentBookingsCard extends StatelessWidget {
  const ParentBookingsCard({super.key, required this.children, this.onOpen});

  final List<ParentChildOverview> children;
  final ValueChanged<ParentChildOverview>? onOpen;

  /// Null when none of [children] has an open booking.
  static Widget? of(List<ParentChildOverview> children, {ValueChanged<ParentChildOverview>? onOpen}) {
    final having = [for (final c in children) if (c.packageBookings.isNotEmpty) c];
    if (having.isEmpty) return null;
    bool pays(ParentChildOverview c) => c.packageBookings.any((b) => b.needsMe);
    return ParentBookingsCard(
        key: const ValueKey('pa.today.bookings'), onOpen: onOpen, children: [...having.where(pays), ...having.where((c) => !pays(c))]);
  }

  @override
  Widget build(BuildContext context) => AppCard(
        title: 'pkp_title'.tr,
        child: PaStack(gap: AppSpace.xs, children: [for (final c in children) _row(context, c)]),
      );

  Widget _row(BuildContext context, ParentChildOverview ch) {
    final b = ch.packageBookings.firstWhere((x) => x.needsMe, orElse: () => ch.packageBookings.first);
    final pays = ch.packageBookings.where((x) => x.needsMe).length;
    final title = switch (b.step) {
      HomeBookingStep.pay => 'pa_bk_pay_for',
      HomeBookingStep.confirm => 'pa_bk_confirm_for',
      HomeBookingStep.blocked => 'pa_bk_blocked_for',
      HomeBookingStep.waitTeacher => 'pa_bk_wait_for',
      HomeBookingStep.waitSeat => 'pa_bk_seat_for',
    };
    return AppTile(
      key: ValueKey('pa.today.booking.${ch.id}'),
      icon: b.needsMe ? Icons.payments_outlined : Icons.hourglass_top_rounded,
      title: paFmt(title, {'name': ch.name.trim().split(' ').first}),
      subtitle: [b.name, if (b.step == HomeBookingStep.pay && b.amount > 0) paPackagePrice(b.amount, b.currency)].join(' · '),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (pays > 1) AppCountBadge(count: pays),
        const Icon(Icons.chevron_right_rounded, size: AppIconSize.md),
      ]),
      onTap: onOpen == null ? null : () => onOpen!(ch),
    );
  }
}

/// The newest marks and the next exam of one child (the side column): "All marks" opens the child's report; each mark
/// is a score pill, "course، exam" and when it was handed in; the next exam in a warm box.
class ParentMarksCard extends StatelessWidget {
  const ParentMarksCard({super.key, required this.child, this.onOpenAll});
  final ParentChildOverview child;

  /// "All marks" (the child's full report); null = no link.
  final VoidCallback? onOpenAll;

  @override
  Widget build(BuildContext context) {
    final exam = child.nextExam;
    final all = onOpenAll;
    return AppCard(
      title: 'pa_latest_marks'.tr,
      action: all == null
          ? null
          : Flexible(flex: 0, child: PaTextLink(label: 'pa_all_marks'.tr, onTap: all)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (child.latestMarks.isEmpty)
          Text('pl_ov_no_marks'.tr, style: AppType.body(context).copyWith(color: context.colors.textMedium))
        else
          for (final m in child.latestMarks) _MarkLine(mark: m, withWhen: true),
        if (exam != null) ...[
          const SizedBox(height: AppSpace.sm),
          _NextExam(exam: exam, boxed: true),
        ],
      ]),
    );
  }
}

/// "Book a new subject for <name>" (Pa2Today `.td-promo`): the dark gradient card under the marks; opens the booking
/// with the child picked.
class ParentBookPromo extends StatelessWidget {
  const ParentBookPromo({super.key, required this.childName, required this.onTap});

  final String childName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final first = childName.trim().split(' ').first;
    return AppCard(
      key: const ValueKey('pa.today.book'),
      variant: AppCardVariant.dark,
      onTap: onTap,
      child: Row(children: [
        Container(
          width: AppDashSize.glyph,
          height: AppDashSize.glyph,
          decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.glyph)),
          child: KitLineIcon('schedule', size: AppIconSize.md, color: c.onHero),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(paFmt('pa_book_promo', {'name': first}), maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            Text('pa_book_promo_sub'.tr, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        Icon(Icons.chevron_right_rounded, color: c.onHero),
      ]),
    );
  }
}

/// The four ways on from Today (Pa2Today `.td-sc`): alerts (count), children, message the teacher, link requests
/// (count). Four in a row on a wide page, two by two on a phone.
class ParentShortcuts extends StatelessWidget {
  const ParentShortcuts({
    super.key,
    required this.alerts,
    required this.requests,
    required this.onAlerts,
    required this.onChildren,
    required this.onLink,
    this.onMessage,
  });

  final int alerts, requests;
  final VoidCallback onAlerts, onChildren, onLink;

  /// null: not offered (no teacher, or the switch is off).
  final VoidCallback? onMessage;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final items = <Widget>[
      _Shortcut(key: const ValueKey('pa.sc.alerts'), icon: Icons.notifications_none_rounded, tone: kit.warmTone, label: 'pl_tab_alerts'.tr, count: alerts, onTap: onAlerts),
      _Shortcut(key: const ValueKey('pa.sc.kids'), icon: Icons.people_outline_rounded, tone: kit.ok, label: 'pa_tab_kids'.tr, onTap: onChildren),
      if (onMessage != null)
        _Shortcut(key: const ValueKey('pa.sc.msg'), icon: Icons.chat_bubble_outline_rounded, tone: kit.accent(AppAccent.sky), label: 'pa_message_teacher'.tr, onTap: onMessage!),
      _Shortcut(key: const ValueKey('pa.sc.link'), icon: Icons.link_rounded, tone: kit.accent(AppAccent.grape), label: 'pa_link_requests'.tr, count: requests, onTap: onLink),
    ];
    final perRow = paWide(context) ? 4 : 2;
    final rows = (items.length / perRow).ceil();
    final gap = paWide(context) ? AppSpace.md : AppSpace.sm;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var r = 0; r < rows; r++) ...[
        if (r > 0) SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < perRow; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(child: r * perRow + i < items.length ? items[r * perRow + i] : const SizedBox.shrink()),
            ],
          ]),
        ),
      ],
    ]);
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({super.key, required this.icon, required this.tone, required this.label, required this.onTap, this.count = 0});

  final IconData icon;
  final KitTone tone;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wide = paWide(context);
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.all(wide ? AppSpace.md : AppSpace.sm),
      child: Semantics(
        button: true,
        label: count > 0 ? '$label ${appDigits('$count')}' : label,
        child: ExcludeSemantics(
          child: Row(children: [
            paIconBox(icon, tone: tone),
            SizedBox(width: wide ? AppSpace.sm : AppSpace.xs),
            Expanded(
              child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppType.tileTitle(context).copyWith(fontSize: wide ? null : AppType.label(context).fontSize)),
            ),
            if (count > 0) ...[const SizedBox(width: AppSpace.xxs), AppCountBadge(count: count)],
          ]),
        ),
      ),
    );
  }
}

/// One child's day in the "all" view: a card in the child's own tone — who · courses and classes today · attendance
/// and open alerts · today's classes · newest marks · next exam; the card opens the child's report.
class ParentChildOverviewCard extends StatelessWidget {
  const ParentChildOverviewCard({super.key, required this.child, required this.onOpen, required this.onOpenAlerts});

  final ParentChildOverview child;
  final VoidCallback onOpen;
  final VoidCallback onOpenAlerts;

  @override
  Widget build(BuildContext context) {
    final tone = paKidTone(context, child.id);
    final c = context.colors;
    final pad = MediaQuery.sizeOf(context).width < Breakpoints.mobile ? AppSpace.card : AppSpace.cardWide;
    // Pa2 `.td-blk`: the child's colour as a band on top, the child's tint fading into the card
    return AppCard(
      onTap: onOpen,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(height: AppBorder.focus * 2.5, color: tone.color),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tone.tint, c.cardBg],
              stops: const [0, .35],
            ),
          ),
          child: Padding(padding: pad, child: _body(context)),
        ),
      ]),
    );
  }

  /// The heading of a block inside the card (`.k-t` at 13 / 700).
  static TextStyle _blockHead(BuildContext context) =>
      AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700);

  Widget _body(BuildContext context) {
    final ch = child;
    final att = ch.attendancePct30d;
    final exam = ch.nextExam;
    final hot = ch.openAlerts > 0;
    final courses = countText(ch.courses,
        ar0: 'ما فيه دورات', ar1: 'دورة وحدة', ar2: 'دورتين', arFew: '{n} دورات', arMany: '{n} دورة',
        en0: 'no courses', en1: '1 course', en: '{n} courses');
    final classes = countText(ch.todaySessions.length,
        ar0: 'ما فيه حصص اليوم', ar1: 'حصة وحدة اليوم', ar2: 'حصتين اليوم', arFew: '{n} حصص اليوم', arMany: '{n} حصة اليوم',
        en0: 'no classes today', en1: '1 class today', en: '{n} classes today');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          label: ch.name,
          child: Row(children: [
            PaKidAvatar(id: ch.id, name: ch.name, size: AppDashSize.glyph),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
                Text(appDigits('$courses${paT('، ', ', ')}$classes'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppStatusBadge(
            label: att == null ? 'pl_ov_attendance_none'.tr : paFmt('pa_attendance_month', {'n': appDigits('$att%')}),
            tone: att == null ? AppTone.neutral : (att >= 75 ? AppTone.success : (att >= 50 ? AppTone.warning : AppTone.danger)),
          ),
          Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: onOpenAlerts,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Center(
                  widthFactor: 1,
                  child: AppStatusBadge(
                    label: hot ? countText(ch.openAlerts,
                        ar1: 'تنبيه واحد مفتوح', ar2: 'تنبيهين مفتوحة', arFew: '{n} تنبيهات مفتوحة', arMany: '{n} تنبيه مفتوح', en1: '1 open alert', en: '{n} open alerts') : 'pl_ov_alerts_none'.tr,
                    tone: hot ? AppTone.danger : AppTone.success,
                  ),
                ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Text('pa_classes_today'.tr, style: _blockHead(context)),
        if (ch.todaySessions.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text('sv_pl_ov_no_sessions'.tr, style: AppType.meta(context)),
          )
        else
          for (final (i, s) in ch.todaySessions.indexed) ...[
            if (i > 0) PaDashedRule(color: context.colors.kit.line), // `.k-sc-row`
            ParentEventLine(event: s),
          ],
        if (ch.latestMarks.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Text('pa_latest_marks'.tr, style: _blockHead(context)),
          for (final m in ch.latestMarks) _MarkLine(mark: m, comma: true),
        ],
        const SizedBox(height: AppSpace.xs),
        if (exam == null)
          _NoExam()
        else
          _NextExam(exam: exam, boxed: true),
      ]);
  }
}

/// "No exam coming" in the same warm box as the next exam.
class _NoExam extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final warn = context.colors.kit.warn;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: warn.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
      child: Row(children: [
        KitLineIcon('schedule', size: AppIconSize.sm, color: warn.ink),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text('pl_ov_no_exam'.tr, style: AppType.label(context).copyWith(color: warn.ink, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// The next exam: a calendar glyph · "Next exam · name · when"; [boxed] in a warm box (Pa2 `.td-next`).
class _NextExam extends StatelessWidget {
  const _NextExam({required this.exam, this.boxed = false});
  final ParentNextExam exam;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warn = c.kit.warn;
    final at = exam.startsAt;
    final line = Row(children: [
      KitLineIcon('schedule', size: AppIconSize.sm, color: warn.ink),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Text(
          boxed
              ? paFmt('pa_next_exam_line', {'name': exam.name, 'when': at == null ? '' : AppTime.date(at, pattern: 'EEEE d MMM')})
              : '${'pl_ov_next_exam'.tr} · ${exam.name}${at == null ? '' : ' · ${AppTime.dateTime(at)}'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.label(context).copyWith(color: boxed ? warn.ink : c.textDark, fontWeight: boxed ? FontWeight.w700 : null),
        ),
      ),
    ]);
    if (!boxed) return line;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: warn.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
      child: line,
    );
  }
}

/// When a mark was handed in, in words ("3 days ago", "a week ago").
String _when(DateTime? at) {
  if (at == null) return '';
  final days = DateTime.now().toUtc().difference(at).inDays;
  if (days <= 0) return 'pp_today'.tr;
  if (days == 1) return 'pa_yesterday'.tr;
  if (days < 7) return paFmt('pa_ago', {'when': daysText(days)});
  if (days < 14) return 'pa_week_ago'.tr;
  return AppTime.date(at);
}

/// One mark: the figure as a pill in its score tone · course، exam (and when, [withWhen]).
class _MarkLine extends StatelessWidget {
  const _MarkLine({required this.mark, this.withWhen = false, this.comma = false});
  final ParentMark mark;
  final bool withWhen;

  /// "course، exam" (Pa2) rather than "course · exam".
  final bool comma;

  static const double _figureWidth = AppTouch.primary;

  @override
  Widget build(BuildContext context) {
    final pct = mark.percentage;
    final kit = context.colors.kit;
    final tone = pct == null
        ? KitTone(context.colors.textMedium, kit.well, context.colors.textMedium)
        : (mark.passed == false ? kit.live : (pct >= 75 ? kit.ok : (pct >= 50 ? kit.warn : kit.live)));
    final label = [if (mark.course.isNotEmpty) mark.course, mark.exam].join(withWhen || comma ? paT('، ', ', ') : ' · ');
    final when = withWhen ? _when(mark.submittedAt) : '';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: withWhen ? AppSpace.xs : AppSpace.xxs),
      child: Row(children: [
        SizedBox(
          width: _figureWidth,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaScorePill(label: pct == null ? '—' : appDigits('${pct.round()}%'), tone: tone),
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700)),
            if (when.isNotEmpty) Text(when, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
  }
}

/// The greeting's name: the first name of [full] (titles dropped), or [fallback] when there is none (D-750).
String _firstOr(String? full, String fallback) {
  final first = SplashState.firstName(full ?? '');
  return first.isEmpty ? fallback : first;
}
