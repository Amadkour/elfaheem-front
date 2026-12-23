// lib/design/app_shell.dart — ONE navigation shell for every role dashboard (student · teacher · parent · admin ·
// organization), D-062.
//
//   AppShell(width: constraints.maxWidth, currentIndex:, onTap:, items:, unreadCount:, showTopBar:)
//       picks the shell with Breakpoints.shellFor (app_responsive.dart):
//         WideShell    sidebar + top bar            (>= Breakpoints.desktop)
//         RailShell    NavigationRail + top bar     (>= Breakpoints.mobile)
//         MobileShell  bottom bar                   (phones)
//       The three are public too, for a dashboard that picks one by hand. Every shell keeps the tabs in a
//       [LazyTabStack] (D-077): a tab is built the first time it is shown (the open tab at once, the others on
//       their first visit, so a home's other tabs load nothing until visited) and then kept in an IndexedStack,
//       so it keeps its state. A tab switch from a deep link / onTap just changes currentIndex. Badges never
//       need a tab built: they come from DashboardItem.badge + attentionKeys, drawn by ShellBadge.
//       Each tab has its own navigator (D-081, app_shell_nav.dart): a page opened from inside a tab keeps the bar /
//       rail / sidebar, every tab keeps its own back stack, a tap on the current tab goes back to its root, the
//       system back pops the tab first (then goes to the home tab), and a [ShellFullScreen] page hides the chrome.
//       The tab stack is one GlobalKey'd subtree, so a rotation that changes the shell kind keeps every stack.
//   DashboardItem(icon, selectedIcon, label, onRefresh, screen, {badge, badgeTone, attentionKeys, attentionOrgId})
//       one tab. `label` is a translation key (or an already translated text — a missing key falls back to
//       itself). The count on the tab = `badge` (what the attention feed does not carry, set by the dashboard)
//       + the live count of `attentionKeys` (GET /me/attention, AttentionTabs), drawn by [ShellBadge] at the
//       LEAF: an attention tick repaints the badge, never the shell. `badgeTone` says what the count means
//       ([ShellBadgeTone]: attention = danger, reward = gold).
//   UserChipButton · NotificationIcon · CalendarIcon
//       the sidebar's user chip and the top bar's icons (the home headers use them too).
//   Pins and colour boxes (D-1170, shell_pins.dart): any page opened inside a tab can be pinned from its header; on
//       the sidebar / rail each pin is an entry under "Pinned" after the role's tabs (AppShell selects it itself, the
//       dashboard's index never sees it), on phones a strip at the top of Home. A long press on a tab (or Customize
//       tabs) gives each tab a colour box. `AppShell(pinScope:)` names the dashboard the pins belong to.
//
// The look (floating chrome, D-648, after the Spike admin reference): the page is the canvas; the sidebar is a white
// rounded card ([ChromeCard]) inset from the window by the page gutter — the wordmark on top, the tabs in groups under
// small muted labels (a one-tab group named like its tab draws none), the open tab a tinted pill in the primary ink
// with its count, the signed-in person in a tinted box at the foot, and a button folds it to its icons
// (appSidebarCollapsed); the top bar is a second floating card of one height on every shell page: the tab's title
// (the home it belongs to as one small line above it), the search pill (when the screen has a Ctrl+K palette), ghost
// icon buttons with small counts and the avatar. The phone's bottom bar is paper with a hairline, the open tab's icon
// on a tinted pill over its label in the primary ink.
// D-649 (the brand gradient layer): the sidebar (and the rail) is no longer white — it is a floating rounded card in
// the deep green gradient (primary_dark → a deeper forest, AppBrandLayer.sidebar) with a faint lattice, its text and
// icons in the on-hero roles, the open tab a soft glass pill with a 3 px gold bar on its start edge and cream ink, the
// person in a glass box; counts stay red. The top bar stays a white card (the intended contrast), its avatar ringed
// in the brand gradient; the phone bar stays light, its open tab on a brand-gradient pill.
// D-1340 (the phone bar's slots): the bar draws at most BottomNavMetrics.maxSlots (5) slots. More items than that:
// items sharing a DashboardItem.mobileGroup fold into ONE slot at the first member's place (a group with one visible
// member draws that tab itself); still too many, slots 5… fold into the built-in "More" group. A group slot is active
// while a member is open, its count is the members' sum, and a tap opens a sheet of its members ([ShellGroupSheet]).
// The items, their indexes, LazyTabStack and the wide shells do not change: only the phone bar draws slots.
// The redesign (KIT_SPEC §6, D-1810): the floating cards of D-648 / D-649 are gone. The sidebar is flush to the
// window's start edge, full height, a radial light of the brand primary through the ink to the deep with one soft light
// drifting at its bottom-end corner; the app mark, the name and a role chip on top; the tabs as 48 px glass rows (the
// open one a glass tile with a gradient bar on the window edge and its icon in the partner colour); the person in a
// glass box at the foot with the fold button. The top bar is flush and sticky: the home line over the title, the
// search pill, round buttons with counts, the avatar. The phone bar is paper with a hairline and ONE blob (M13
// AppMorphPill) sliding under the open slot in the tint of the open tab's area (DashboardItem.area) or the shell's role
// accent (AppShell.accent, else the role the shell is drawn for). Counts are the kit's live red.
// Colours come from context.colors only. Layout test: test/ui/app_shell_layout_test.dart,
// test/ui/redesign/app_shell_redesign_test.dart.
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../config/theme/theme_config_provider.dart';
import '../core/app_digits.dart' show appDigits;
import '../core/app_identity.dart';
import '../core/attention/attention_service.dart';
import '../core/inbox_badge.dart';
import '../core/routing/app_routes.dart' show AppRoutes;
import '../core/routing/deferred_screens.dart' show prefetchRoleParts;
import '../features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/profile/update_account_widget.dart';
import '../utils/widget/app_navigator.dart' show AppNavigator;
import '../utils/widget/app_network_image.dart';
import '../utils/widget/base_page.dart';
import 'app_focus_mode.dart' show AppFocusMode, AppFocusToggle;
import 'app_fold_head.dart' show AppFieldScope, AppFieldPaint, AppEllipseTransform;
import 'app_hero.dart' show AppHeroBarFill, AppHeroBarInfo, appHeroBarOf;
import 'app_refresh.dart' show refreshInk;
import 'app_reload.dart' show AppReloadBody, AppReloadScope;
import 'app_area.dart';
import 'app_contrast.dart' show ensureContrast, contrastRatio;
import 'app_gradients.dart' show AppBrandLayer, BrandInk;
import '../utils/widget/view_as_state.dart' show ViewAsState;
import 'app_keyboard.dart' show AppCommandPaletteScope;
import 'app_motion_kit.dart';
import 'listenable_selector.dart';
import 'app_tokens.dart';
import 'stu_home_tokens.dart';
import 'app_responsive.dart';
import 'app_shell_nav.dart';
import 'shell_pins.dart';
import 'calendar_entry.dart';
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistant, appAssistantFeatureKey;
import 'chrome_button.dart';
import 'sync_status_chip.dart' show SyncStatusChip;
import 'app_settings.dart' show appRoleLabel;
import 'app_kit.dart' show showAppSheet;
import 'app_sheet_header.dart' show AppSheetHeader;
import '../core/display/app_fonts.dart' show AppFonts;
import '../core/app_mode.dart' show AppModeController;
import '../core/app_time.dart' show AppTime;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'home_kit.dart' show homeGreetingKey, homeNow;
import 'quick_meeting_entry.dart' show QuickMeetingIcon, openMeetChoice;
import 'kit_line_icons.dart';
import 'context_switcher.dart' show contextSwitchVisible, leaveToPersonal, pendingElsewhere, showContextSwitcherSheet, spaceInMenu;
import 'app_badges.dart' show AppCountBadge;
import 'app_icons.dart' show DirIcons;
import '../core/personal_access.dart' show PersonalAccess;
import '../features/admin/admin_common.dart' show asMap;
import '../features/org/org_common.dart' show orgTypeIcons;
import '../features/org/org_ui.dart' show orgNameOf;
import 'app_names.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Model
// ─────────────────────────────────────────────────────────────────────────────

/// What a tab's count means, and so its colour (system.md §2): [attention] — things waiting on the person — is the
/// danger red; [reward] — what they earned (a new badge, points) — is the gold tint. Gold is never an alarm.
enum ShellBadgeTone { attention, reward }

/// A group of tabs that share ONE slot on the phone bar when the bar would hold more than
/// [BottomNavMetrics.maxSlots] (D-1340). [label] is a translation key. Groups are equal by [id].
@immutable
class ShellMobileGroup {
  const ShellMobileGroup(this.id, this.icon, this.selectedIcon, this.label);

  final String id;
  final IconData icon, selectedIcon;
  final String label;

  /// The fallback every role gets (rule 3): the slots past the fourth.
  static const more = ShellMobileGroup('more', Icons.more_horiz_rounded, Icons.more_horiz_rounded, 'more');

  @override
  bool operator ==(Object other) => other is ShellMobileGroup && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class DashboardItem {
  DashboardItem(
    this.icon,
    this.selectedIcon,
    this.label,
    this.onRefresh,
    this.screen, {
    this.badge = 0,
    this.badgeTone = ShellBadgeTone.attention,
    this.attentionKeys = const [],
    this.attentionOrgId,
    this.id,
    this.mobileGroup,
    this.hint,
    this.area,
    this.section,
    this.barAccessory,
    this.glyph,
    this.titleKey,
  });

  /// Drawn on the wide top bar after the title while this tab's first page is open (the parent's child chips,
  /// Pa2Today); null = none. The page then leaves out its own copy (it reads [ShellChrome.ownsHeaderOf]).
  WidgetBuilder? barAccessory;

  final IconData icon, selectedIcon;

  /// A kit line icon (kit_line_icons.dart) drawn instead of [icon] where the kit is gradient; null = the Material pair.
  final String? glyph;

  final String label;

  /// The drawn name when it differs from [label], which stays the tab's id, kill switch and help id.
  final String? titleKey;

  /// The name drawn for this tab.
  String get title => (titleKey ?? label).tr;

  /// The sidebar's heading over this tab (a translation key, the reference's `.k-navg`): drawn where the section
  /// changes from the entry above; null = none (the tabs at the top of a role's list).
  final String? section;

  /// The student area whose tint the phone bar's blob and this tab's selected icon take (KIT_SPEC §6); null = the
  /// shell's set (its role accent, or the home area).
  final AppArea? area;

  /// The phone bar's group this tab folds into when the bar is full (D-1340); null = a slot of its own.
  final ShellMobileGroup? mobileGroup;

  /// One line under the label in a group's sheet (a translation key); null = none.
  final String? hint;

  /// The tab's identity in the shell (its back stack, its URL `<home>/<tab>`): [label] unless set (a pinned page's
  /// `pin_…`, D-1170).
  final String? id;
  String get tabId => id ?? label;

  /// A stable key for what the person chooses about this tab (its colour, D-1170) when [label] is a translated text
  /// that changes with the language (the organization dashboards set their section keys here).
  String? prefKey;
  String get colorKey => prefKey ?? tabId;
  final Future<void> Function()? onRefresh;
  final Widget screen;

  /// Count the attention feed does not carry (0 = none). Set by the dashboard from its own provider.
  int badge;

  /// The meaning of the count, which picks its colour.
  final ShellBadgeTone badgeTone;

  /// AttentionTabs keys whose live counts are added to [badge] (drawn at the leaf, see [ShellBadge]).
  final List<String> attentionKeys;

  /// Only this organization's attention items (org dashboards).
  final int? attentionOrgId;
}

/// A sidebar / rail entry that OPENS a page instead of switching a tab (the reference's sidebar links: a parent's
/// "Book for your child", "Messages", "Calendar"): drawn among the tabs on wide windows only (a phone reaches the
/// same pages from the role's More page). [before] is the tab id it is drawn above (null: after the role's tabs);
/// [section] its heading (a translation key, as [DashboardItem.section]); [featureKey] hides it with the kill switch.
class ShellNavLink {
  ShellNavLink({
    required this.icon,
    required this.label,
    required this.onTap,
    this.before,
    this.section,
    this.featureKey,
    this.attentionKeys = const [],
  });

  final IconData icon;

  /// A translation key (or an already translated text).
  final String label;
  final void Function(BuildContext context) onTap;
  final String? before, section, featureKey;
  final List<String> attentionKeys;

  bool get visible => featureKey == null || !AppConfig.disableList.contains(featureKey);

  /// The entry as a tab, for the shell's row and count widgets (never in a tab stack).
  late final DashboardItem item =
      DashboardItem(icon, icon, label, null, const SizedBox.shrink(), attentionKeys: attentionKeys, id: 'link:$label');
}

/// The count on a tab: [DashboardItem.badge] + the live attention counts of its keys. Only this widget
/// rebuilds on an attention tick; an item without keys never listens (guests, tests).
class ShellBadge extends StatelessWidget {
  const ShellBadge({super.key, required this.item, required this.builder});

  final DashboardItem item;
  final Widget Function(BuildContext context, int count) builder;

  /// Test / preview hooks: the feed to listen to and where the counts come from.
  static Listenable Function() source = () => AttentionService.instance;
  static int Function(String tabKey, int? orgId) countOf =
      (key, orgId) => AttentionService.instance.count(key, orgId: orgId);

  int _live() {
    var n = 0;
    for (final k in item.attentionKeys) {
      n += countOf(k, item.attentionOrgId);
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    // a count that changes pops once (D-581)
    if (item.attentionKeys.isEmpty) return AppBump(trigger: item.badge, child: builder(context, item.badge));
    // rebuilds when this item's count moves, not on every answer of the feed (UX v3 phase 5)
    return ListenableSelector<int>(
      listenable: source(),
      select: () => item.badge + _live(),
      builder: (context, n) => AppBump(trigger: n, child: builder(context, n)),
    );
  }
}

String _badgeText(int n) => appDigits(n > 99 ? '99+' : '$n');

/// How far the floating sidebar and top bar sit in from the window's edges (D-648): the page gutter of [width].
double shellInset(double width) => AppSpace.gutter(width);

/// The desktop sidebar folded to its icons (D-631): one switch for the session, flipped by the sidebar's own button.
/// Presentation only: the tabs, their order and their callbacks are the same either way.
final ValueNotifier<bool> appSidebarCollapsed = ValueNotifier(false);


/// The shell's own measures, the few the tokens do not name.
abstract final class _ShellMetrics {
  /// The user chip's avatar (the home headers).
  static const double mark = 36;

  /// The app mark at the head of the sidebar, and the person's avatar at its foot (KIT_SPEC §6.2).
  static const double logo = 34;

  /// A guest's locks (Stu1Public): the sidebar row's lock, the phone bar's disc and its glyph.
  static const double lock = 15, lockBadge = 16, lockBadgeGlyph = 9;

  /// The rail: icons only (KIT_SPEC §6.2).
  static const double railW = 72;

  /// The slim bar focus mode leaves.
  static const double focusBarH = AppTouch.primary;

  /// The icon pill of a group sheet's row (D-1340).
  static const double pillH = 32;

  /// The phone bar's row: 70 = 8 + 50 + 12 (KIT_SPEC §6.1).
  static const double navRow = AppDashSize.bottomBar - AppSpace.xs - AppSpace.sm;

  /// The web top bar's round buttons, its avatar and its search pill (`.k-ib`, `.k-search`).
  static const double control = 42;

  /// The search pill's widest, and its narrowest (the owner, D-1900 v8: never squeezed under 150).
  static const double search = 300, searchMin = 150;

  /// The search pill's width in a bar row [room] wide: 0.3 of it, between [searchMin] and [search].
  static double searchIn(double room) => (room * 0.3).clamp(searchMin, search);

  /// The open tab's bar on the window edge: its width, its inset from the tile's top and bottom, its inner radius.
  static const double edgeBar = 4, edgeBarInset = 10, edgeBarRadius = 2;

  /// The soft light at the sidebar's bottom-end corner: its size and how far it hangs past the corner.
  static const double glow = 260, glowOutX = 80, glowOutY = 120;

  /// A count: on a sidebar row, on the phone bar and the rail.
  static const double countSide = 22, countNav = 18;

  /// A tab's glyph box on the sidebar (its colour box when the person gave it one).
  static const double tileGlyph = AppIconSize.xl - AppSpace.xxs;
}

/// A tab's count as a small pill in the colour of its meaning (KIT_SPEC §6): attention in the kit's live red with the
/// on-hero ink, reward in the gold tint and ink; [ring] (the surface under it) separates a pill that overlaps an icon.
class _CountPill extends StatelessWidget {
  const _CountPill(this.n, {required this.tone, this.ring, this.size = _ShellMetrics.countSide});

  final int n;
  final ShellBadgeTone tone;
  final Color? ring;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final (Color fill, Color ink) = switch (tone) {
      ShellBadgeTone.attention => (k.gradient ? k.live.color : k.liveFill, c.onHero),
      ShellBadgeTone.reward => (k.warmTone.tint, k.warmTone.ink),
    };
    final pill = Container(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      padding: EdgeInsets.symmetric(horizontal: k.gradient ? 6 : AppSpace.xxs),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(k.gradient ? size / 2 : AppRadius.pill),
        border: ring == null ? null : Border.all(color: ring!, width: AppBorder.focus),
      ),
      child: Text(
        _badgeText(n),
        maxLines: 1,
        style: (k.gradient ? StuHomeType.tag(context) : AppType.overline(context))
            .copyWith(color: ink, height: 1.1, letterSpacing: 0, fontWeight: k.gradient ? FontWeight.w700 : FontWeight.w600),
      ),
    );
    // the design's count rests tilted -3 degrees
    return k.gradient ? Transform.rotate(angle: -3 * math.pi / 180, child: pill) : pill;
  }
}

/// The colours the sidebar's fill runs through (its three stops): what its inks are measured on.
List<Color> shellSideSurfaces(BuildContext context) {
  return context.colors.kit.field;
}

/// The tab bodies of a shell: an IndexedStack whose children stay placeholders until their tab is first shown
/// (D-077). A visited tab is remembered by its label, so it stays built when tabs before it come or go (an older
/// server, a permission change); its state lives as long as the shell does. Each built tab is a navigator of its
/// own (D-081): [ShellTabs] holds their stacks; without one ([tabs] null) the stack keeps its own.
class LazyTabStack extends StatefulWidget {
  const LazyTabStack({super.key, required this.index, required this.items, this.tabs});

  final int index;
  final List<DashboardItem> items;
  final ShellTabs? tabs;

  @override
  State<LazyTabStack> createState() => _LazyTabStackState();
}

class _LazyTabStackState extends State<LazyTabStack> {
  final Set<String> _visited = {};
  ShellTabs? _own;

  /// The labels built in the shell's first frame: they appear with the page; a tab opened later enters (D-580).
  Set<String>? _initial;

  ShellTabs get _tabs => widget.tabs ?? (_own ??= ShellTabs());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final current = widget.index.clamp(0, items.length - 1);
    _visited.add(items[current].tabId);
    _initial ??= {..._visited};
    _tabs.homeLabel = items.first.tabId; // the home's own URL; another tab is `<home>/<tab>` (D-170)
    _tabs.setActive(items[current].tabId);
    // Each tab's navigator draws its pages over a modal barrier, and a barrier BLOCKS the semantics of everything
    // painted before it in the same semantics container — the sidebar, the rail and the top bar (H12: at 1440 a
    // screen reader found no navigation at all). A container of its own keeps that block inside the tabs.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: IndexedStack(
      index: current,
      children: [
        for (var i = 0; i < items.length; i++)
          _visited.contains(items[i].tabId)
              ? KeyedSubtree(
                  key: ValueKey('tab:${items[i].tabId}'),
                  // the tab coming to the front fades in and rises 8 px (D-580)
                  child: AppTabEntrance(
                    active: i == current,
                    enterNow: !_initial!.contains(items[i].tabId),
                    child: _TabNavigatorHost(tab: _tabs.tab(items[i].tabId), screen: items[i].screen, active: i == current),
                  ),
                )
              : const SizedBox.shrink(),
      ],
      ),
    );
  }
}

/// One tab: its screen at the bottom of its own navigator. Named routes are built by the app's router (the root
/// navigator's onGenerateRoute), so `pushNamed` works the same inside a tab.
class _TabNavigatorHost extends StatelessWidget {
  const _TabNavigatorHost({required this.tab, required this.screen, required this.active});

  final ShellTab tab;
  final Widget screen;
  final bool active;

  NavigatorState? _root() {
    final ctx = tab.navKey.currentContext;
    return ctx == null ? null : Navigator.maybeOf(ctx, rootNavigator: true);
  }

  @override
  Widget build(BuildContext context) => TickerMode(
        enabled: active,
        child: ShellTabScreen(
          screen: screen,
          child: HeroControllerScope(
            controller: tab.hero,
            child: AppTabNavigator(
              key: tab.navKey,
              tab: tab,
              observers: [tab.observer],
              onGenerateInitialRoutes: (_, _) => [tab.makeRoot()],
              onGenerateRoute: (s) => _root()?.widget.onGenerateRoute?.call(s),
              onUnknownRoute: (s) => _root()?.widget.onUnknownRoute?.call(s),
            ),
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// AppShell — picks the shell for a width
// ─────────────────────────────────────────────────────────────────────────────

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.width,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.unreadCount = 0,
    this.showTopBar = true,
    this.pinScope,
    this.accent,
    this.links = const [],
  });

  final double width;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<DashboardItem> items;

  /// Which dashboard the pins and tab colours belong to (D-1170): `org<id>` for an organization's; null = the
  /// shell's own route ('/dashboard', '/teacher_dashboard', …).
  final String? pinScope;

  /// Unread notifications, for the top bar's bell (phones have none in the shell).
  final int unreadCount;

  /// False: the wide / rail shells draw no top bar (title · refresh · calendar · assistant · bell) because every
  /// page draws its own header with those actions — the organization dashboard (OrgPageHeader, D-103), so nothing
  /// appears twice.
  final bool showTopBar;

  /// The role accent the shell and its tabs take (KIT_SPEC §6); null = the accent of the role the shell is drawn for
  /// (the viewed role under View as, else the signed-in person's). A student has none: each page sets its own area.
  final AppRoleAccent? accent;

  /// Sidebar / rail entries that open a page (wide windows only), see [ShellNavLink].
  final List<ShellNavLink> links;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _tabs = ShellTabs();
  final _stackKey = GlobalKey(debugLabel: 'shell-tabs');

  /// This dashboard's pins and tab colours (D-1170); null for a guest.
  ShellPinScope? _pins;

  /// The pinned page on screen instead of the dashboard's own tab (its tab id); null = [AppShell.currentIndex].
  /// Only the sidebar / rail have pin entries; the dashboard's index never sees them.
  String? _pinTab;

  /// What the last build drew: its tabs (the role's, then the pins) and the open one.
  List<DashboardItem> _shown = const [];
  int _cur = 0;

  @override
  void initState() {
    super.initState();
    AppShellNav.register(_tabs);
    _tabs.addListener(_changed);
    _tabs.onPinnedRootPop = _goHome;
    AppFocusMode.instance.addListener(_changed);
    appSidebarCollapsed.addListener(_changed);
    AppFocusMode.instance.ensureLoaded();
    AppNavigator.requestedTab.addListener(_onTabRequested);
    // a request made before this shell existed (a `<home>/<tab>` URL, a refresh); then, once the home has drawn, the
    // web fetches the parts this role opens next while it is idle (D-1936)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onTabRequested();
      if (!mounted) return;
      String? role;
      try {
        role = context.read<MyAuthProvider>().currentUser?.role;
      } catch (_) {/* no auth provider (a test host) */}
      prefetchRoleParts(role);
    });
  }

  /// A tab asked for by its key (`/admin_dashboard/users`, D-170): every role's home switches to it. The dashboards
  /// that know other keys ('profile', 'last') answer those themselves. A pinned page's key (`pin_…`, a refreshed
  /// URL) is answered once the pins are read.
  void _onTabRequested() {
    final id = AppNavigator.requestedTab.value;
    if (id == null || !mounted) return;
    if (isShellPinTab(id)) {
      final pins = _pins;
      if (pins == null || !pins.loaded) return;
      AppNavigator.requestedTab.value = null; // consumed
      if (pins.pins.any((p) => p.tabId == id)) setState(() => _pinTab = id);
      return;
    }
    final i = widget.items.indexWhere((e) => e.tabId == id);
    if (i < 0) return;
    AppNavigator.requestedTab.value = null; // consumed
    if (_pinTab != null) setState(() => _pinTab = null);
    if (i != widget.currentIndex) widget.onTap(i);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tabs.hostRoute = ModalRoute.of(context);
    _bindPins();
  }

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    // the dashboard moved to one of its tabs (a deep link, its own code): that tab shows, not a pin
    if (old.currentIndex != widget.currentIndex) _pinTab = null;
    if (old.pinScope != widget.pinScope) _bindPins();
  }

  /// The scope of this person on this dashboard (`<user>|<dashboard>`); none for a guest.
  void _bindPins() {
    if (GuestState.active) {
      _pins?.removeListener(_pinsChanged);
      _pins = _tabs.pins = null;
      return;
    }
    int? uid;
    try {
      uid = Provider.of<MyAuthProvider>(context, listen: false).currentUser?.id;
    } on ProviderNotFoundException {
      uid = null;
    }
    final key = '${uid ?? 0}|${widget.pinScope ?? _tabs.hostRoute?.settings.name ?? 'home'}';
    if (_pins?.key == key) return;
    _pins?.removeListener(_pinsChanged);
    _pins = ShellPins.scope(key)..addListener(_pinsChanged);
    _tabs.pins = _pins;
  }

  void _pinsChanged() {
    if (!mounted) return;
    final pins = _pins;
    if (_pinTab != null && !(pins?.pins.any((p) => p.tabId == _pinTab) ?? false)) _pinTab = null;
    setState(() {});
    _onTabRequested();
  }

  @override
  void dispose() {
    _pins?.removeListener(_pinsChanged);
    _tabs.removeListener(_changed);
    AppFocusMode.instance.removeListener(_changed);
    appSidebarCollapsed.removeListener(_changed);
    AppNavigator.requestedTab.removeListener(_onTabRequested);
    AppShellNav.unregister(_tabs);
    _tabs.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// The pinned pages' entries, kept per pin so their tab keeps its page between builds.
  final Map<ShellPin, DashboardItem> _pinItems = {};

  /// The role's tabs, then (sidebar / rail only) one entry per pin.
  List<DashboardItem> _itemsFor(AppShellKind kind) {
    final pins = _pins;
    if (kind == AppShellKind.mobile || pins == null || pins.pins.isEmpty) return widget.items;
    _pinItems.removeWhere((p, _) => !pins.pins.contains(p));
    return [
      ...widget.items,
      for (final p in pins.pins)
        _pinItems.putIfAbsent(
          p,
          () => DashboardItem(Icons.push_pin_outlined, Icons.push_pin_rounded, p.title, null,
              ShellPinnedPage(scope: pins, pin: p), id: p.tabId),
        ),
    ];
  }

  int _currentIn(List<DashboardItem> items) {
    final pin = _pinTab;
    if (pin != null) {
      final i = items.indexWhere((e) => e.tabId == pin);
      if (i >= 0) return i;
    }
    return widget.items.isEmpty ? 0 : widget.currentIndex.clamp(0, widget.items.length - 1);
  }

  Widget _shellTools(BuildContext context) => _GlobalTools(unread: widget.unreadCount);

  /// [AppShell.accent], else the role's (View as first).
  AppRoleAccent? _accent() {
    if (widget.accent != null) return widget.accent;
    if (ViewAsState.active) return appRoleAccentFor(ViewAsState.instance.role);
    try {
      return appRoleAccentFor(Provider.of<MyAuthProvider>(context, listen: false).currentUser?.role);
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _onTap(int i) {
    if (i < 0 || i >= _shown.length) return;
    switch (shellTapAction(tapped: i, current: _cur, tabCanPop: _tabs.activeCanPop)) {
      case ShellTap.popToRoot:
        _tabs.popActiveToRoot();
      case ShellTap.switchTab:
      case ShellTap.none:
        final id = _shown[i].tabId;
        if (isShellPinTab(id)) {
          setState(() => _pinTab = id);
          return;
        }
        if (_pinTab != null) setState(() => _pinTab = null);
        widget.onTap(i);
    }
  }

  /// To the home tab (Back from a tab's first page, a pinned page that closed itself).
  void _goHome() {
    if (!mounted) return;
    if (_pinTab != null) setState(() => _pinTab = null);
    widget.onTap(0);
  }

  void _onBack() {
    switch (shellBackAction(tabCanPop: _tabs.activeCanPop, index: _cur)) {
      case ShellBack.popTab:
        _tabs.active?.navigator?.maybePop();
      case ShellBack.homeTab:
        _goHome();
      case ShellBack.leave:
        break;
    }
  }

  /// Customize tabs: a colour for each of the role's tabs and the pins.
  void _customize() {
    final pins = _pins;
    if (pins == null) return;
    showShellTabsSheet(context, scope: pins, tabs: [
      for (final it in widget.items) ShellTabEntry(tabId: it.colorKey, label: it.title, icon: it.selectedIcon),
    ]);
  }

  /// Phones: a pin opens inside Home, over its first page (the bar keeps the role's tabs, D-1160).
  void _openPinHere(ShellPin pin) {
    final pins = _pins;
    final nav = _tabs.active?.navigator;
    if (pins == null || nav == null) return;
    nav.push(MaterialPageRoute<void>(builder: (_) => ShellPinnedPage(scope: pins, pin: pin)));
  }

  /// The pins' strip on a phone's Home, at its first page.
  Widget? _strip(AppShellKind kind, bool full) {
    final pins = _pins;
    if (kind != AppShellKind.mobile || full || pins == null || pins.pins.isEmpty) return null;
    if (_cur != 0 || _tabs.activeCanPop) return null;
    return ShellPinStrip(pins: pins.pins, colors: pins.state.colors, onOpen: _openPinHere, onCustomize: _customize);
  }

  @override
  Widget build(BuildContext context) {
    final kind = Breakpoints.shellFor(widget.width);
    final items = _shown = _itemsFor(kind);
    final current = _cur = _currentIn(items);
    final pinnedFrom = items.length > widget.items.length ? widget.items.length : null;
    final customize = _pins == null ? null : _customize;
    final body = LazyTabStack(key: _stackKey, index: current, items: items, tabs: _tabs);
    final full = _tabs.fullScreen;
    final focus = kind != AppShellKind.mobile && AppFocusMode.instance.value;
    _tabs.bottomBar = full || kind != AppShellKind.mobile ? 0 : BottomNavMetrics.heightFor(context);
    // the flush side panel (KIT_SPEC §6.2)
    _tabs.sideChrome = full || focus
        ? 0
        : switch (kind) {
            AppShellKind.wide => appSidebarCollapsed.value ? _ShellMetrics.railW : Breakpoints.sidebarW,
            AppShellKind.rail => _ShellMetrics.railW,
            AppShellKind.mobile => 0,
          };
    final Widget shell = full
        ? ColoredBox(color: context.colors.background, child: body)
        : switch (kind) {
            AppShellKind.wide => WideShell(
                currentIndex: current, onTap: _onTap, dashboardItems: items, unreadCount: widget.unreadCount, body: body,
                showTopBar: widget.showTopBar, focus: focus, pinnedFrom: pinnedFrom, onCustomize: customize,
                links: widget.links),
            AppShellKind.rail => RailShell(
                currentIndex: current, onTap: _onTap, dashboardItems: items, unreadCount: widget.unreadCount, body: body,
                showTopBar: widget.showTopBar, focus: focus, pinnedFrom: pinnedFrom, onCustomize: customize,
                links: widget.links),
            AppShellKind.mobile => MobileShell(
                currentIndex: current, onTap: _onTap, dashboardItems: items, body: body,
                top: _strip(kind, full), onCustomize: customize),
          };
    final back = shellBackAction(tabCanPop: _tabs.activeCanPop, index: current);
    // the role accent over the chrome and the tabs (no budget: each page sets its own)
    final accent = _accent();
    final barAvailable = widget.showTopBar && !full && kind != AppShellKind.mobile;
    return ShellScope(
      tabs: _tabs,
      child: ShellChrome(
        barShown: barAvailable && !_tabs.activeCanPop,
        tools: barAvailable ? _shellTools : null,
        child: PopScope<Object?>(
          canPop: back == ShellBack.leave,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _onBack();
          },
          child: accent == null ? shell : AppAreaScope.role(role: accent, budget: false, child: shell),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FOCUS MODE (D-360)
// ─────────────────────────────────────────

/// The sidebar / rail: folds to nothing in focus mode and stays in the tree.
class _FocusFold extends StatelessWidget {
  const _FocusFold({required this.focus, required this.child});

  final bool focus;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedAlign(
          alignment: AlignmentDirectional.centerEnd,
          widthFactor: focus ? 0 : 1,
          duration: AppMotion.of(context).slow,
          curve: AppMotion.curve,
          child: ExcludeFocus(excluding: focus, child: ExcludeSemantics(excluding: focus, child: child)),
        ),
      );
}

/// The labelled way out of focus mode, on the slim bar it leaves, in the corner where it was entered: a paper
/// pill with a hairline (the canvas bar has no hero colour for a glass button to sit on).
class _FocusExitPill extends StatelessWidget {
  const _FocusExitPill();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      key: const ValueKey('app.focus.exit'),
      color: c.cardBg,
      shape: StadiumBorder(side: BorderSide(color: c.divider, width: AppBorder.hairline)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: AppFocusMode.instance.toggle,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.fullscreen_exit_rounded, size: AppIconSize.md, color: c.textDark),
              const SizedBox(width: AppSpace.xs),
              Text('ds_focus_exit'.tr, maxLines: 1, style: AppType.label(context).copyWith(color: c.textDark)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// WIDE LAYOUT (>= Breakpoints.desktop) — paper sidebar + canvas top bar
// ─────────────────────────────────────────────────────────────────────────────

class WideShell extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<DashboardItem> dashboardItems;
  final int unreadCount;

  /// The tab bodies ([AppShell] passes its keyed [LazyTabStack]); null = a stack of its own.
  final Widget? body;

  /// The first pinned page's index in [dashboardItems] (null: none), D-1170.
  final int? pinnedFrom;

  /// Customize tabs (a long press on a tab, the person's menu); null = none.
  final VoidCallback? onCustomize;

  /// Entries that open a page, among the tabs ([ShellNavLink]).
  final List<ShellNavLink> links;

  const WideShell({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.dashboardItems,
    required this.unreadCount,
    this.body,
    this.showTopBar = true,
    this.focus = false,
    this.pinnedFrom,
    this.onCustomize,
    this.links = const [],
  });

  /// False: no top bar — the pages draw their own header with these actions (the organization dashboard, D-103).
  final bool showTopBar;

  /// Focus mode: no side chrome and a slim top bar (title and the way out).
  final bool focus;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<MyAuthProvider>().currentUser;
    final current = currentIndex.clamp(0, dashboardItems.length - 1);
    final barShown = showTopBar && !(ShellScope.maybeOf(context)?.activeCanPop ?? false);
    // the reference's frame (KIT_SPEC §6.2): the sidebar runs the window's full height with the app's mark on top;
    // the light top bar sits over the page column only
    return AppFieldScope(
      child: BasePage(
        child: ValueListenableBuilder<bool>(
          valueListenable: appSidebarCollapsed,
          builder: (context, collapsed, _) => Row(children: [
            _FocusFold(
              focus: focus,
              // a guest's sidebar has no fold (Stu1Public): it always draws open
              child: collapsed && !GuestState.active
                  ? _RailColumn(
                      items: dashboardItems, current: current, onTap: onTap, user: barShown ? null : user, foldable: true,
                      pinnedFrom: pinnedFrom, onCustomize: onCustomize, links: links)
                  : _Sidebar(
                      items: dashboardItems, current: current, onTap: onTap, user: user,
                      pinnedFrom: pinnedFrom ?? dashboardItems.length, onCustomize: onCustomize, links: links),
            ),
            Expanded(
              child: _ShellPage(
                bar: barShown
                    ? _TopBar.forTab(context,
                        items: dashboardItems, current: current, unread: unreadCount, focus: focus, user: user,
                        onCustomize: onCustomize)
                    : null,
                body: body ?? LazyTabStack(index: current, items: dashboardItems),
                epoch: current,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The page column of the wide shells: the top bar over the tab bodies, which then pad for no status bar.
class _ShellPage extends StatelessWidget {
  const _ShellPage({required this.bar, required this.body, this.epoch});

  final Widget? bar;
  final Widget body;

  /// The open tab: a reload still showing is dropped when it changes.
  final Object? epoch;

  // the bar's refresh shows the tab's loading look over the body (D-2862, app_reload.dart)
  @override
  Widget build(BuildContext context) => AppReloadScope(
        epoch: epoch,
        child: Column(children: [
          ?bar,
          Expanded(
              child: MediaQuery.removePadding(context: context, removeTop: bar != null, child: AppReloadBody(child: body))),
        ]),
      );
}

/// The sidebar / rail surface (KIT_SPEC §6.2): flush to the window's start edge, full height, the radial brand fill
/// with one soft light at its bottom-end corner. Its subtree is a [ChromeBar], so the chrome buttons inside draw as
/// glass, and its text and icons take the on-hero inks.
class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: width,
      // D-1900: the sidebar is its piece of the window's green field (one gradient with the head and the phone bar)
      child: _SideFill(
        key: const ValueKey('app.shell.side'),
        child: DecoratedBox(
        decoration: BoxDecoration(
          // dark mode: a hairline of the ink so the deep panel still has an edge on the dark canvas
          border: c.isDark ? BorderDirectional(end: BorderSide(color: c.heroDivider, width: AppBorder.hairline)) : null,
        ),
        child: ClipRect(
          child: Stack(children: [
            const Positioned.fill(child: _SideGlow()),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: ChromeBar(
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: c.onHero),
                    child: IconTheme.merge(data: IconThemeData(color: c.onHeroMuted), child: child),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
      ),
    );
  }
}

/// The sidebar's own fill. The gradient kit (the design's StuHome): `radial-gradient(140% 70% at 100% 0%, field_a 0,
/// field_mid 45%, deep 100%)` over the panel itself, not the window's shared field; the flat kit keeps the window's
/// piece of the field ([AppFieldPaint], D-1900).
class _SideFill extends StatelessWidget {
  const _SideFill({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    if (!k.gradient) return AppFieldPaint(child: child);
    final center = AlignmentDirectional.topStart.resolve(Directionality.of(context));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          radius: 1,
          colors: k.field,
          stops: const [0, 0.45, 1],
          transform: AppEllipseTransform(center, 1.4, 0.7),
        ),
      ),
      child: child,
    );
  }
}

/// The sidebar's soft light: a 260 px disc in the shell set's second colour at 18 %, fading out, hanging past the
/// bottom-end corner. Still: it used to drift out and back for 18 s after every shell mount, a repaint on every frame
/// that kept taps waiting (D-1936); this is where it rested.
class _SideGlow extends StatelessWidget {
  const _SideGlow();

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final b = k.gradient ? k.decoA : AppAreaScope.of(context).b;
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(clipBehavior: Clip.none, children: [
          PositionedDirectional(
            end: -_ShellMetrics.glowOutX,
            bottom: -_ShellMetrics.glowOutY,
            width: _ShellMetrics.glow,
            height: _ShellMetrics.glow,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [b.withValues(alpha: .18), b.withValues(alpha: 0)]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// One entry of the side panel, in its order: a heading, a tab, a group of tabs or a link.
sealed class _SideEntry {
  const _SideEntry();
}

class _SideHeading extends _SideEntry {
  const _SideHeading(this.label);
  final String label;
}

class _SideTab extends _SideEntry {
  const _SideTab(this.index);
  final int index;
}

class _SideGroup extends _SideEntry {
  const _SideGroup(this.group, this.members);
  final ShellMobileGroup group;
  final List<int> members;
}

class _SideLink extends _SideEntry {
  const _SideLink(this.link);
  final ShellNavLink link;
}

/// The side panel's entries (KIT_SPEC §6.2, the reference's `.k-side`): the role's tabs in their order, each
/// [DashboardItem.section] as a heading where it changes, the tabs sharing a [DashboardItem.mobileGroup] as ONE
/// expandable row at the first member's place ([grouped]; a group with one visible member draws that tab), the links
/// above the tab they name (the rest after the tabs), then the pins under their heading.
List<_SideEntry> _sideEntries(List<DashboardItem> items, int pinnedFrom, List<ShellNavLink> links,
    {bool grouped = true, bool headings = true}) {
  final out = <_SideEntry>[];
  String? section;
  void head(String? s) {
    if (s == null || s == section) return;
    section = s;
    if (headings) out.add(_SideHeading(s.tr));
  }

  final end = pinnedFrom.clamp(0, items.length);
  final shown = [for (final l in links) if (l.visible) l];
  final ids = {for (var i = 0; i < end; i++) items[i].tabId};
  final byGroup = <ShellMobileGroup, List<int>>{};
  if (grouped) {
    for (var i = 0; i < end; i++) {
      final g = items[i].mobileGroup;
      if (g != null) byGroup.putIfAbsent(g, () => []).add(i);
    }
  }
  final drawn = <ShellMobileGroup>{};
  for (var i = 0; i < end; i++) {
    for (final l in shown) {
      if (l.before == items[i].tabId) {
        head(l.section);
        out.add(_SideLink(l));
      }
    }
    final g = items[i].mobileGroup;
    final members = g == null ? null : byGroup[g];
    if (members != null && members.length > 1) {
      if (drawn.add(g!)) {
        head(items[i].section);
        out.add(_SideGroup(g, members));
      }
      continue;
    }
    head(items[i].section);
    out.add(_SideTab(i));
  }
  for (final l in shown) {
    if (l.before == null || !ids.contains(l.before)) {
      head(l.section);
      out.add(_SideLink(l));
    }
  }
  if (end < items.length) {
    if (headings) out.add(_SideHeading('shell_group_pinned'.tr));
    for (var i = end; i < items.length; i++) {
      out.add(_SideTab(i));
    }
  }
  return out;
}

/// A group of tabs drawn as one tab: the group's glyphs and label, the members' counts summed (the phone bar's group
/// slot and the sidebar's group row, D-1340).
DashboardItem _groupItem(ShellMobileGroup group, List<DashboardItem> items, List<int> members) {
  final ms = [for (final i in members) items[i]];
  final orgs = {for (final m in ms) m.attentionOrgId};
  return DashboardItem(group.icon, group.selectedIcon, group.label, null, const SizedBox.shrink(),
      id: 'group:${group.id}',
      badge: ms.fold<int>(0, (n, m) => n + m.badge),
      badgeTone: ms.every((m) => m.badgeTone == ShellBadgeTone.reward) ? ShellBadgeTone.reward : ShellBadgeTone.attention,
      attentionKeys: [for (final m in ms) ...m.attentionKeys],
      attentionOrgId: orgs.length == 1 ? orgs.first : null);
}

/// The sidebar (KIT_SPEC §6.2, the reference's `.k-side`): the mark, the name and the role chip on top; the entries
/// ([_sideEntries]) under it; the person's card at the foot, whose menu holds the account, Customize tabs and the
/// fold.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.items,
    required this.current,
    required this.onTap,
    required this.user,
    required this.pinnedFrom,
    this.onCustomize,
    this.links = const [],
  });

  final List<DashboardItem> items;
  final int current;
  final ValueChanged<int> onTap;
  final UserModel? user;
  final int pinnedFrom;
  final VoidCallback? onCustomize;
  final List<ShellNavLink> links;

  @override
  Widget build(BuildContext context) {
    final entries = _sideEntries(items, pinnedFrom, links);
    final top = MediaQuery.paddingOf(context).top;
    return _SidePanel(
      width: Breakpoints.sidebarW,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(StuHome.sidebarPadH + AppSpace.xs, StuHome.sidebarPadV + top, StuHome.sidebarPadH + AppSpace.xs, 14),
            child: _SideHead(role: user?.role, guest: user == null && GuestState.active),
          ),
          Expanded(
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: 'shell_navigation'.tr,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: StuHome.sidebarPadH),
                children: [
                  for (final (n, e) in entries.indexed)
                    switch (e) {
                      _SideHeading(:final label) => _GroupLabel(label, first: n == 0),
                      _SideTab(:final index) => _SidebarTile(
                          item: items[index],
                          selected: current == index,
                          onTap: () => onTap(index),
                          onLongPress: onCustomize),
                      _SideGroup(:final group, :final members) => _SideGroupTile(
                          key: ValueKey('app.shell.group.${group.id}'),
                          group: group,
                          items: items,
                          members: members,
                          current: current,
                          onTap: onTap,
                          onLongPress: onCustomize),
                      _SideLink(:final link) => _SidebarTile(
                          key: ValueKey('app.shell.link.${link.label}'),
                          item: link.item,
                          selected: false,
                          onTap: () => link.onTap(context)),
                    },
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(StuHome.sidebarPadH, AppSpace.xs, StuHome.sidebarPadH, StuHome.sidebarPadV),
            child: user != null
                ? _SidebarUser(user: user!, onCustomize: onCustomize)
                : GuestState.active
                    // the guest's card (Stu1Public `.k-me`): no fold button on a guest's sidebar
                    ? const _GuestUserCard()
                    : const Align(alignment: AlignmentDirectional.centerEnd, child: _FoldButton()),
          ),
        ],
      ),
    );
  }
}

/// A group of tabs on the sidebar (the student's "Play and learn", the reference's `.su-gh` / `.su-sub`): one row
/// with the group's glyph, label, summed count and a chevron; a tap opens or closes its members, drawn under it, a
/// little in from the start. It opens by itself while one of its members is the open tab.
class _SideGroupTile extends StatefulWidget {
  const _SideGroupTile({
    super.key,
    required this.group,
    required this.items,
    required this.members,
    required this.current,
    required this.onTap,
    this.onLongPress,
  });

  final ShellMobileGroup group;
  final List<DashboardItem> items;
  final List<int> members;
  final int current;
  final ValueChanged<int> onTap;
  final VoidCallback? onLongPress;

  @override
  State<_SideGroupTile> createState() => _SideGroupTileState();
}

class _SideGroupTileState extends State<_SideGroupTile> {
  late bool _open = widget.members.contains(widget.current);

  @override
  void didUpdateWidget(_SideGroupTile old) {
    super.didUpdateWidget(old);
    final active = widget.members.contains(widget.current);
    if (active && !old.members.contains(old.current)) _open = true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final active = widget.members.contains(widget.current);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _SidebarTile(
        item: _groupItem(widget.group, widget.items, widget.members),
        // the open member carries the highlight; a closed group stands for it
        selected: active && !_open,
        expanded: _open,
        onTap: () => setState(() => _open = !_open),
        onLongPress: widget.onLongPress,
      ),
      if (_open)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpace.md, bottom: AppSpace.xxs),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: BorderDirectional(start: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline)),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: AppSpace.xs),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final i in widget.members)
                        _SidebarTile(
                          item: widget.items[i],
                          selected: widget.current == i,
                          dense: true,
                          onTap: () => widget.onTap(i),
                          onLongPress: widget.onLongPress,
                        ),
                    ]),
                  ),
                ),
              ),
    ]);
  }
}

/// The sidebar's head: the app mark, the app name (the one the super admin sets) and the role chip ("Guest" for a
/// guest, Stu1Public).
class _SideHead extends StatelessWidget {
  const _SideHead({this.role, this.guest = false});

  final String? role;
  final bool guest;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = role;
    final chip = guest ? 'guest_name'.tr : (r != null && r.isNotEmpty ? appRoleLabel(r) : null);
    // the design's 34 x 38 logo box fixes the head's height
    return SizedBox(height: 38, child: Row(children: [
      const _AppMark(),
      const SizedBox(width: StuHome.sidebarHeadGap),
      Expanded(
        // the admin-set name can be long ("مركز NEXTBRAIN"): it shrinks to fit the panel rather than lose its end
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            AppIdentity.instance.name.isNotEmpty ? AppIdentity.instance.name : 'NextBrain',
            maxLines: 1,
            style: AppType.section(context).copyWith(color: c.onHero, fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      if (chip != null) ...[
        const SizedBox(width: AppSpace.xs),
        // a long role name (an organization's) gives way with an ellipsis at half the panel, never pushing the head over
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Breakpoints.sidebarW / 2),
          child: Container(
          key: const ValueKey('app.shell.role'),
          height: StuHome.roleChipH,
          padding: const EdgeInsets.symmetric(horizontal: StuHome.tagPadH),
          decoration: BoxDecoration(
              color: c.onHero.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(StuHome.tagRadius)),
          child: Center(
            widthFactor: 1,
            child: Text(
              chip,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StuHomeType.tag(context).copyWith(color: c.onHero, letterSpacing: 0, height: 1.1),
            ),
          ),
          ),
        ),
      ],
    ]));
  }
}

/// The faint label ink of the side panel: the on-hero faint role, lifted until it reads (4.5:1) on every stop.
Color _faintInk(BuildContext context) {
  final c = context.colors;
  final under = shellSideSurfaces(context);
  return ensureContrast(Color.alphaBlend(c.onHeroFaint, under[1]), under);
}

/// A group's label: small faint text over its tabs — a heading, never a plate that reads as a button. English draws
/// it in capitals; Arabic has none and keeps its letters joined (no tracking).
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.title, {this.first = false});

  final String title;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final latin = AppConfig.lang != 'ar';
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(AppSpace.sm, first ? AppSpace.xxs : AppSpace.sm, AppSpace.sm, AppSpace.xxs),
      child: Semantics(
        header: true,
        child: Text(
          latin ? title.toUpperCase() : title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.overline(context).copyWith(
            color: _faintInk(context),
            fontWeight: FontWeight.w600,
            letterSpacing: latin ? 0.8 : 0,
          ),
        ),
      ),
    );
  }
}

/// The person's avatar on the chrome: their picture, else the initial on the warm-to-live gradient (KIT_SPEC §6.2).
class _ShellAvatar extends StatelessWidget {
  const _ShellAvatar({required this.user, required this.size});

  final UserModel user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final name = user.name;
    final image = user.imageUrl;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // 150°: from the top start-ish corner down to the bottom end
        gradient: k.gradient
            ? k.avatar
            : LinearGradient(
                begin: const Alignment(-0.5, -1),
                end: const Alignment(0.5, 1),
                colors: [k.hotA, k.live.color],
              ),
      ),
      child: image != null && image.isNotEmpty
          ? AppNetworkImage(url: image, enableFullscreen: false, heroTag: 'user_logo-shell-$size')
          // a name is in whichever language the person typed it: the other language's font draws it too
          : Text(name.isNotEmpty ? name.withoutTitle.characters.first : '؟',
              style: AppType.row(context)
                  .copyWith(
                      color: k.gradient ? context.colors.onHero : k.hotFg,
                      fontSize: k.gradient ? 16 : null,
                      fontWeight: k.gradient ? FontWeight.w700 : FontWeight.w600,
                      fontFamilyFallback: AppFonts.fallback)),
    );
  }
}

/// Opens the account editor (the person's avatar on the top bar and on the rail).
void _openAccount(BuildContext context) =>
    AppShellNav.navigatorFor(context).push(MaterialPageRoute(builder: (_) => EditAccountScreen()));

/// «مساحتك» in every avatar menu (D-2324): ONE two-line entry (the space's name, then "Personal" or the organization,
/// the count waiting elsewhere as a badge) and, inside an organization, the way back to the personal account. With
/// `shell.space_in_menu` off it is today's plain entry (the home pills are back then). [prefix] keys the entries.
List<Widget> _spaceEntries(BuildContext context, String prefix) {
  final mode = AppModeController.instance;
  if (GuestState.active || !contextSwitchVisible(mode)) return const [];
  final c = context.colors;
  if (!spaceInMenu) {
    return [
      MenuItemButton(
        key: ValueKey('$prefix.context'),
        leadingIcon: Icon(Icons.swap_horiz_rounded, size: AppIconSize.md, color: c.textMedium),
        onPressed: () => showContextSwitcherSheet(context),
        child: Text('ctx_switch_title'.tr, style: AppType.row(context).copyWith(color: c.textDark)),
      ),
    ];
  }
  final inOrg = mode.isOrg;
  final org = asMap(mode.current?['organization']);
  final pending = pendingElsewhere(mode);
  return [
    MenuItemButton(
      key: ValueKey('$prefix.context'),
      leadingIcon: Icon(
          inOrg ? (orgTypeIcons[org['type']] ?? Icons.account_balance_rounded) : Icons.person_rounded,
          size: AppIconSize.md,
          color: c.textMedium),
      trailingIcon: pending > 0 ? AppCountBadge(count: pending) : null,
      onPressed: () => showContextSwitcherSheet(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpace.xxl * 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ctx_personal_space'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
            Text(inOrg ? orgNameOf(org) : 'ctx_personal'.tr,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ],
        ),
      ),
    ),
    if (inOrg && PersonalAccess.enabled)
      MenuItemButton(
        key: ValueKey('$prefix.exit'),
        leadingIcon: Icon(DirIcons.logout, size: AppIconSize.md, color: c.textMedium, textDirection: TextDirection.ltr),
        onPressed: () => leaveToPersonal(context),
        child: Text('ctx_exit'.tr, style: AppType.row(context).copyWith(color: c.textDark)),
      ),
  ];
}

/// The signed-in person at the foot of the sidebar (the reference's `.k-me`): avatar, name and role in a soft glass
/// box. A tap opens its small menu: the account editor, Customize tabs and the fold (the sidebar's own buttons for
/// them left the panel with the redesign).
class _SidebarUser extends StatelessWidget {
  const _SidebarUser({required this.user, this.onCustomize});

  final UserModel user;
  final VoidCallback? onCustomize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget entry(String key, IconData icon, String label, VoidCallback onTap) => MenuItemButton(
          key: ValueKey('app.shell.user.$key'),
          leadingIcon: Icon(icon, size: AppIconSize.md, color: c.textMedium),
          onPressed: onTap,
          child: Text(label, style: AppType.row(context).copyWith(color: c.textDark)),
        );
    return ListenableBuilder(
      listenable: AppModeController.instance,
      builder: (context, _) => MenuAnchor(
      menuChildren: [
        entry('account', Icons.person_outline_rounded, 'my_profile'.tr, () => _openAccount(context)),
        ..._spaceEntries(context, 'app.shell.user'),
        if (onCustomize != null) entry('customize', Icons.palette_outlined, 'shell_customize'.tr, onCustomize!),
        entry('fold', Icons.menu_open_rounded, 'shell_collapse'.tr, () => appSidebarCollapsed.value = true),
      ],
      builder: (context, controller, _) => _userCard(context, () => controller.isOpen ? controller.close() : controller.open()),
    ));
  }

  Widget _userCard(BuildContext context, VoidCallback onTap) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.nav);
    return Semantics(
      button: true,
      label: user.name,
      child: Material(
        color: c.kit.gradient ? c.onHero.withValues(alpha: 0.08) : c.heroGlass.withValues(alpha: c.heroGlass.a / 2),
        borderRadius: c.kit.gradient ? BorderRadius.circular(StuHome.userCardRadius) : radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('app.shell.user'),
          onTap: onTap,
          hoverColor: c.heroDivider,
          focusColor: c.heroDivider,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: EdgeInsets.all(c.kit.gradient ? StuHome.userCardPad : AppSpace.xs),
              child: Row(children: [
                _ShellAvatar(user: user, size: _ShellMetrics.logo),
                SizedBox(width: c.kit.gradient ? StuHome.userCardPad : AppSpace.xs),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.row(context).copyWith(
                              color: c.onHero,
                              fontSize: c.kit.gradient ? 14 : null,
                              height: c.kit.gradient ? 1.35 : null,
                              fontWeight: c.kit.gradient ? FontWeight.w700 : FontWeight.w600,
                              fontFamilyFallback: AppFonts.fallback)),
                      // a student's grade (design: "الصف الثاني الثانوي"); everyone else, and a student with none, the role
                      Text(user.grade ?? appRoleLabel(user.role),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.meta(context).copyWith(
                              color: c.kit.gradient ? c.onHero.withValues(alpha: 0.7) : c.onHeroMuted,
                              fontSize: c.kit.gradient ? 11.5 : null,
                              height: c.kit.gradient ? 1.35 : null)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A guest at the foot of the sidebar (Stu1Public `.k-me`): a glass person mark, "Guest" over "browsing as a guest";
/// a tap signs in.
class _GuestUserCard extends StatelessWidget {
  const _GuestUserCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final g = c.kit.gradient;
    return Semantics(
      button: true,
      label: 'guest_name'.tr,
      excludeSemantics: true,
      child: Material(
        color: g ? c.onHero.withValues(alpha: 0.08) : c.heroGlass.withValues(alpha: c.heroGlass.a / 2),
        borderRadius: g ? BorderRadius.circular(StuHome.userCardRadius) : BorderRadius.circular(AppRadius.nav),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('app.shell.guest_user'),
          onTap: GuestGuard.goToLogin,
          hoverColor: c.heroDivider,
          focusColor: c.heroDivider,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: EdgeInsets.all(g ? StuHome.userCardPad : AppSpace.xs),
              child: Row(children: [
                // `.k-av.sm` on white 18 %, the person glyph 16 / stroke 2
                Container(
                  width: _ShellMetrics.logo,
                  height: _ShellMetrics.logo,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.onHero.withValues(alpha: 0.18)),
                  child: g
                      ? KitLineIcon('profile', size: AppIconSize.sm, color: c.onHero, stroke: 2)
                      : Icon(Icons.person_outline_rounded, size: AppIconSize.sm, color: c.onHero),
                ),
                SizedBox(width: g ? StuHome.userCardPad : AppSpace.xs),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('guest_name'.tr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.row(context).copyWith(
                              color: c.onHero, fontSize: g ? 14 : null, height: g ? 1.35 : null, fontWeight: FontWeight.w700)),
                      Text('guest_banner'.tr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.meta(context).copyWith(
                              color: g ? c.onHero.withValues(alpha: 0.7) : c.onHeroMuted,
                              fontSize: g ? 11.5 : null,
                              height: g ? 1.35 : null)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tab a guest cannot open yet (its page is a [GuestGate]): it shows the lock (Stu1Public `.p1-lock`).
bool _guestLocked(DashboardItem item) => GuestState.active && item.screen is GuestGate;

/// The lock at the end of a guest's locked sidebar row (Stu1Public `.p1-lock`: 15 px, stroke 2.2, 60 %).
class _GuestLock extends StatelessWidget {
  const _GuestLock({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'guest_locked_title'.tr,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xs),
          child: context.colors.kit.gradient
              ? KitLineIcon('lock', size: _ShellMetrics.lock, color: color.withValues(alpha: 0.6), stroke: 2.2)
              : Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: color.withValues(alpha: 0.6)),
        ),
      );
}

/// The lock on a guest's locked phone-bar or rail tab (Stu1Public `.p1-bl`): a 16 px white disc with a 9 px lock.
class _GuestLockBadge extends StatelessWidget {
  const _GuestLockBadge();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'guest_locked_title'.tr,
      child: Container(
        width: _ShellMetrics.lockBadge,
        height: _ShellMetrics.lockBadge,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.cardBg,
          boxShadow: [BoxShadow(color: c.shadowTone.withValues(alpha: 0.15), blurRadius: 3, offset: const Offset(0, 1))],
        ),
        child: KitLineIcon('lock', size: _ShellMetrics.lockBadgeGlyph, color: c.textLight, stroke: 3),
      ),
    );
  }
}

/// Folds the desktop sidebar to its icons, or opens it again: a glass button on the panel.
class _FoldButton extends StatelessWidget {
  const _FoldButton();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: appSidebarCollapsed,
        builder: (context, collapsed, _) => ChromeIconButton(
          key: const ValueKey('app.shell.fold'),
          icon: collapsed ? Icons.menu_rounded : Icons.menu_open_rounded,
          label: collapsed ? 'shell_expand'.tr : 'shell_collapse'.tr,
          onTap: () => appSidebarCollapsed.value = !collapsed,
        ),
      );
}

/// The app mark (the logo's glyph) at the sidebar's head and on the rail.
class _AppMark extends StatelessWidget {
  const _AppMark();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        // the white + orange mark: the panel is a hero surface
        child: SizedBox(
          // the design's 34 x 38 logo box on the gradient sidebar
          width: context.colors.kit.gradient ? StuHome.sidebarLogoW : _ShellMetrics.logo,
          height: context.colors.kit.gradient ? 38 : _ShellMetrics.logo,
          child: Image.asset(
            'assets/images/logo_mark_on_dark.png',
            fit: BoxFit.contain,
            errorBuilder: (context, _, _) =>
                Icon(Icons.school_rounded, color: context.colors.onHero, size: AppIconSize.lg),
          ),
        ),
      );
}

/// The signed-in user at the bottom of the sidebar / rail — opens the account editor. A quiet row on paper; on a
/// hero band ([ChromeBar]) the avatar turns to glass like the chrome buttons beside it.
class UserChipButton extends StatelessWidget {
  final UserModel user;
  final bool showLabel;

  /// With [showLabel]: the chip is as wide as its name (up to the width it is given) instead of filling it — the
  /// top bar's person chip (D-631).
  final bool hugLabel;

  /// The tinted box the chip sits in (the sidebar's person card): the role line is inked to read on it; null = paper.
  final Color? surface;

  /// On the brand panel (D-650 r3): the inks of the spot the chip sits on (the cream part's dark set at the foot).
  final BrandInk? brandInk;

  const UserChipButton(
      {super.key, required this.user, required this.showLabel, this.hugLabel = false, this.surface, this.brandInk});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = user.name;
    final initial = name.isNotEmpty ? name[0] : '؟';
    final image = user.imageUrl;
    final onBar = ChromeBar.of(context);
    // on paper (the top bar, D-649): the brand gradient fills the initials and rings the avatar, a paper gap between
    final ringed = !onBar && surface == null;
    final k = brandInk;
    const ringW = AppBorder.focus + AppBorder.strong;
    final inner = ringed ? _ShellMetrics.mark + AppSpace.xxs - 2 * ringW : _ShellMetrics.mark;
    Widget avatar = Container(
      width: inner,
      height: inner,
      // on paper the initial sits on the brand fill, its cream end past the letter (D-650 r2)
      decoration: ringed ? AppBrandLayer.buttonFill(context, content: AppIconSize.md, shape: BoxShape.circle) : BoxDecoration(
        color: k != null ? k.activeFill : onBar ? c.heroGlass : (ringed ? null : c.primaryFill),
        shape: BoxShape.circle,
        border: k != null
            ? Border.all(color: k.glassBorder, width: AppBorder.hairline)
            : onBar ? Border.all(color: c.heroGlassBorder, width: AppBorder.hairline) : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: image != null && image.isNotEmpty
          ? AppNetworkImage(url: image, enableFullscreen: false, heroTag: 'user_logo-dashboard')
          // a name is in whichever language the person typed it: the other language's font draws it too
          : Text(initial,
              style: AppType.row(context)
                  .copyWith(color: k?.ink ?? c.onHero, fontWeight: FontWeight.w600, fontFamilyFallback: AppFonts.fallback)),
    );
    if (ringed) {
      avatar = Container(
        padding: const EdgeInsets.all(AppBorder.focus),
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppBrandLayer.button(context)),
        child: Container(
          padding: const EdgeInsets.all(AppBorder.strong),
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg),
          child: avatar,
        ),
      );
    }
    return Padding(
      padding: showLabel
          ? (surface != null ? const EdgeInsets.all(AppSpace.xs) : const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.sm))
          : const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Semantics(
        button: true,
        label: name,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: AppRadius.controlAll,
            hoverColor: k?.hover ?? (onBar ? c.heroGlass : c.primary.withValues(alpha: 0.06)),
            focusColor: k?.hover ?? (onBar ? c.heroGlass : c.primary.withValues(alpha: 0.06)),
            onTap: () => AppShellNav.navigatorFor(context).push(MaterialPageRoute(builder: (_) => EditAccountScreen())),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: showLabel ? AppSpace.xs : AppSpace.xxs, vertical: AppSpace.xxs),
                child: Row(
                  mainAxisSize: showLabel && !hugLabel ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    avatar,
                    if (showLabel) ...[
                      const SizedBox(width: AppSpace.sm),
                      Flexible(
                        fit: hugLabel ? FlexFit.loose : FlexFit.tight,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.row(context)
                                  .copyWith(color: k?.ink ?? (onBar ? c.onHero : c.textDark), fontFamilyFallback: AppFonts.fallback),
                            ),
                            Text(
                              appRoleLabel(user.role),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.meta(context).copyWith(
                                  color: k?.muted ?? (onBar ? c.onHeroMuted : (surface != null ? c.blockMuted(surface!) : c.textLight))),
                            ),
                          ],
                        ),
                      ),
                    ],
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

// ── Sidebar tile ──────────────────────────────────────────────────────────────

/// The open tab's icon on the panel: the partner colour, lifted until it keeps 3:1 on the glass everywhere.
Color _activeGlyph(BuildContext context) {
  final c = context.colors;
  // D-1935: on the orange tile the glyph is the tile's deep ink
  final fg = c.navSelFg;
  if (fg != null) return fg;
  // the design's gradient kit: the open tab's icon is the light accent (orange in NextBrain)
  if (c.kit.gradient) return c.kit.navIconOn;
  return ensureContrast(
      c.kit.partner, [for (final s in shellSideSurfaces(context)) Color.alphaBlend(c.heroGlass, s)], min: 3);
}

/// An idle row's ink in the gradient kit: the design's on-hero ink at 78 %, raised only as far as it needs to keep
/// 4.5:1 on every stop of the fill, also under the hover wash (the petrol fill is lighter than the design's navy).
Color _idleInk(BuildContext context) {
  final c = context.colors;
  final under = [for (final s in shellSideSurfaces(context)) ...[s, Color.alphaBlend(c.navHover, s)]];
  for (var a = 0.78; a < 1; a += 0.02) {
    final ink = c.onHero.withValues(alpha: a);
    if ([for (final s in under) contrastRatio(Color.alphaBlend(ink, s), s)].every((r) => r >= 4.5)) return ink;
  }
  return c.onHero;
}

/// The open tab's bar on the window edge (start side, inset top and bottom): the partner colour down to the warm.
class _EdgeBar extends StatelessWidget {
  const _EdgeBar();

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    return ExcludeSemantics(
      child: DecoratedBox(
        key: const ValueKey('app.shell.edge'),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [k.gradient ? k.decoA : k.partner, k.warm]),
          borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(_ShellMetrics.edgeBarRadius)),
        ),
      ),
    );
  }
}

/// A side-panel tab's box (sidebar and rail): the open one an orange tile (D-1935, [fill] = the kit's `nav_sel`) or,
/// without one, the glass tile with a hairline inside; the idle one bare.
BoxDecoration _navTileDecoration(ThemeConfigProvider c, bool selected, BorderRadius radius, Color? fill) {
  if (fill != null) {
    return BoxDecoration(
      color: selected ? fill : fill.withValues(alpha: 0),
      borderRadius: radius,
      border: Border.all(color: c.heroGlassBorder.withValues(alpha: 0), width: AppBorder.hairline),
    );
  }
  return BoxDecoration(
    color: selected ? c.heroGlass : c.heroGlass.withValues(alpha: 0),
    borderRadius: radius,
    border: Border.all(
        color: selected ? c.heroGlassBorder : c.heroGlassBorder.withValues(alpha: 0), width: AppBorder.hairline),
  );
}

/// Tracks the pointer over a side-panel tab (D-1935): [builder] gets whether it is hovered and the callback to hand
/// the tab's InkWell.
class _NavHover extends StatefulWidget {
  const _NavHover({required this.builder});

  final Widget Function(BuildContext context, bool hovered, ValueChanged<bool> onHover) builder;

  @override
  State<_NavHover> createState() => _NavHoverState();
}

class _NavHoverState extends State<_NavHover> {
  bool _hovered = false;

  void _set(bool v) {
    if (v != _hovered && mounted) setState(() => _hovered = v);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _hovered, _set);
}

/// The hover hint on a side-panel tab's start edge (D-1935): a short bar in the orange, at the selected tab's edge
/// bar place (it mirrors in Arabic). Nothing without the kit key `nav_hover`.
Widget _hoverEdge(BuildContext context, bool show, {double outset = AppSpace.sm}) {
  final edge = context.colors.kit.navHoverEdge;
  if (edge == null) return const SizedBox.shrink();
  return PositionedDirectional(
    start: -outset,
    top: _ShellMetrics.edgeBarInset * 1.6,
    bottom: _ShellMetrics.edgeBarInset * 1.6,
    width: _ShellMetrics.edgeBar,
    child: ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: AppMotion.of(context).fast,
        curve: AppMotion.curve,
        child: DecoratedBox(
          key: const ValueKey('app.shell.hover_edge'),
          decoration: BoxDecoration(
            color: edge,
            borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(_ShellMetrics.edgeBarRadius)),
          ),
        ),
      ),
    ),
  );
}

/// One tab of the sidebar (KIT_SPEC §6.2): a 48 px row, the idle one in the muted on-hero ink with a faint wash on
/// hover; the open one a glass tile with a hairline inside, the on-hero ink, its icon in the partner colour and the
/// gradient bar on the window edge (it mirrors in Arabic). Counts in the live red at the end. A group's row
/// ([expanded] set) ends in a chevron; a group's member ([dense]) is a smaller row whose bar sits on the group's line.
class _SidebarTile extends StatelessWidget {
  final DashboardItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// A group's row: whether its members show; null = a tab.
  final bool? expanded;

  /// A group's member under its row.
  final bool dense;

  const _SidebarTile(
      {super.key,
      required this.item,
      required this.selected,
      required this.onTap,
      this.onLongPress,
      this.expanded,
      this.dense = false});

  @override
  Widget build(BuildContext context) => _NavHover(builder: _build);

  Widget _build(BuildContext context, bool hovered, ValueChanged<bool> onHover) {
    final c = context.colors;
    // D-1935: the open tab is an orange tile with the deep ink when the palette has one; else the glass tile
    final fill = c.navSel;
    final g = c.kit.gradient;
    // the design's rows: idle ink white 78 %, the open row full on-hero ink
    final ink = selected ? (c.navSelFg ?? c.onHero) : (g ? _idleInk(context) : c.onHeroMuted);
    final radius = g ? BorderRadius.circular(StuHome.navRowRadius) : AppRadius.controlAll;
    // a real button for screen readers and the keyboard (H12): focusable, Enter / Space, selected state read out
    final open = expanded;
    final edge = dense ? -(AppSpace.xs + AppBorder.hairline) : -(g ? StuHome.sidebarPadH : AppSpace.sm);
    return Padding(
      padding: EdgeInsets.only(bottom: g ? StuHome.sidebarRowGap : AppSpace.xxs),
      child: Semantics(
        button: true,
        selected: selected,
        expanded: open,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            onHover: onHover,
            customBorder: RoundedRectangleBorder(borderRadius: radius),
            hoverColor: c.navHover,
            focusColor: c.navHover,
            highlightColor: c.navHover,
            splashColor: c.heroDivider,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  key: const ValueKey('app.shell.tile'),
                  duration: AppMotion.of(context).fast,
                  curve: AppMotion.curve,
                  constraints: BoxConstraints(minHeight: g ? StuHome.navRowH : AppTouch.min),
                  padding: EdgeInsets.symmetric(horizontal: g ? StuHome.navRowPadH : AppSpace.sm),
                  decoration: _navTileDecoration(c, selected, radius, fill),
                  child: Row(
                    children: [
                      // a tab the person coloured sits on its colour box instead (D-1170)
                      _ColorOr(
                        item: item,
                        selected: selected,
                        box: g ? StuHome.navIcon : _ShellMetrics.tileGlyph,
                        fallback: shellNavIcon(context, item, selected, size: dense ? AppIconSize.sm : (g ? StuHome.navIcon : AppIconSize.md),
                            color: selected
                                ? _activeGlyph(context)
                                : (g ? c.onHero.withValues(alpha: 0.85) : c.onHeroMuted)),
                      ),
                      SizedBox(width: g ? StuHome.navRowGap : AppSpace.sm),
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: (dense ? AppType.label(context) : (g ? StuHomeType.navRow(context) : AppType.row(context)))
                              .copyWith(color: ink, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (_guestLocked(item)) _GuestLock(color: ink),
                      // a group shows its members' count only while they are folded away
                      if (open != true)
                        ShellBadge(
                          item: item,
                          builder: (context, n) => n <= 0
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsetsDirectional.only(start: AppSpace.xs),
                                  child: _CountPill(n, tone: item.badgeTone),
                                ),
                        ),
                      // the design draws no chevron on a closed group; an open one shows it (the way back)
                      if (open != null && !(g && !open))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: AppSpace.xs),
                          child: Icon(open ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
                              size: AppIconSize.sm, color: ink),
                        ),
                    ],
                  ),
                ),
                if (selected)
                  PositionedDirectional(
                    start: edge,
                    top: _ShellMetrics.edgeBarInset,
                    bottom: _ShellMetrics.edgeBarInset,
                    width: _ShellMetrics.edgeBar,
                    child: const _EdgeBar(),
                  )
                else
                  _hoverEdge(context, hovered, outset: g ? StuHome.sidebarPadH : AppSpace.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The help entry of a role home's tab: `home.student` for the first tab, `home.student/my_courses` for the others
/// (the role from the signed-in person's home route); null for a guest or a tab-less shell.
String? shellHelpPageId(BuildContext context, String tabKey, bool first) {
  try {
    final route = Provider.of<MyAuthProvider>(context, listen: false).homeRoute;
    for (final h in AppRoutes.homes) {
      if (h.path == route) return first ? h.id : '${h.id}/$tabKey';
    }
  } on ProviderNotFoundException {
    return null;
  }
  return null;
}

// ── Top bar (wide + rail) ─────────────────────────────────────────────────────

/// The app-wide actions the shell offers: the top bar draws a role's few ([_barToolsFor]), the person's menu the rest.
enum _ShellTool { meet, calendar, chat, assistant, help, bell, inbox, viewAs, notebook }

/// The student's notebook button on the top bar (home v2): "My notebooks", which loads only when it is opened. The
/// student home registers what it opens while it is shown, so the shell never imports the notebook (the editor is
/// heavy); unset = the button is hidden. Kill switches: `student_home.notebook`, and the notebook's own `course.notebook`.
class ShellStudentTools {
  ShellStudentTools._();

  static void Function(BuildContext context)? openNotebook;
  static const featureKey = 'student_home.notebook';
}

/// The admin console's two top-bar buttons that open admin pages (the references' AdmHome / SupHome bars): the
/// requests & approvals inbox (an admin's) and View as (the super admin's). The dashboard registers what they open
/// while it is shown, so the shell never imports the admin pages (a deferred part); unset = the button is hidden.
class ShellAdminTools {
  ShellAdminTools._();

  static VoidCallback? openInbox;
  static VoidCallback? openViewAs;
}

/// The student's notebook button: see [ShellStudentTools].
class _NotebookTool extends StatelessWidget {
  const _NotebookTool();

  @override
  Widget build(BuildContext context) => ChromeIconButton(
      key: const ValueKey('app.shell.notebook'),
      icon: Icons.menu_book_outlined,
      label: 'nbs_title'.tr,
      onTap: () => ShellStudentTools.openNotebook?.call(context));
}

/// The buttons on a role's top bar, in their order (the references' `tools`): a student's messages, assistant and
/// bell; a teacher's Meet now, calendar, messages, assistant and bell; a parent's calendar, messages and bell; an
/// admin's bell and help (a super admin's help and bell). Every other action stays one tap away in the person's menu ([_ShellMenu]).
List<_ShellTool> _barToolsFor(String? role) {
  if (GuestState.active) return const []; // a guest has no bell: the bar holds the sign-in pill (Stu1Public)
  return switch (role) {
    // no assistant here: its floating button is on every student page already (the owner, home v2 round 6)
    'student' => const [_ShellTool.notebook, _ShellTool.chat, _ShellTool.bell],
    'teacher' => const [_ShellTool.meet, _ShellTool.calendar, _ShellTool.chat, _ShellTool.assistant, _ShellTool.bell],
    'parent' => const [_ShellTool.calendar, _ShellTool.chat, _ShellTool.bell],
    'admin' => const [_ShellTool.inbox, _ShellTool.bell, _ShellTool.help],
    'super-admin' || 'developer' => const [_ShellTool.viewAs, _ShellTool.help, _ShellTool.bell],
    _ => const [_ShellTool.calendar, _ShellTool.chat, _ShellTool.assistant, _ShellTool.bell],
  };
}

/// A page's phone header buttons for a role (the references' `mtools`): a teacher's Meet now, calendar, messages and
/// bell; everyone else's messages and bell (an admin's bell). The rest is in the avatar's menu.
List<_ShellTool> _phoneToolsFor(String? role) {
  if (GuestState.active) return const [];
  return switch (role) {
    'teacher' => const [_ShellTool.meet, _ShellTool.calendar, _ShellTool.chat, _ShellTool.bell],
    'admin' || 'super-admin' || 'developer' => const [_ShellTool.bell],
    'student' => const [_ShellTool.notebook, _ShellTool.chat, _ShellTool.bell],
    _ => const [_ShellTool.chat, _ShellTool.bell],
  };
}

/// The phone header has a search button for a role whose references show one (an admin's and the super admin's
/// `mtools` lead with it; a student's stands beside the messages, home v2): it opens the screen's palette, the wide
/// bar's search pill.
bool _phoneSearchFor(String? role) =>
    !GuestState.active && (role == 'admin' || role == 'super-admin' || role == 'developer' || role == 'student');

/// The role the shell is drawn for: the viewed one under View as, else the signed-in person's.
String? _shellRole(UserModel? user) => ViewAsState.active ? ViewAsState.instance.role : user?.role;

/// A tool can be offered at all (a guest has no account; the kill switches).
bool _toolOn(_ShellTool t, {String? helpPageId}) {
  if (GuestState.active && t != _ShellTool.bell) return false;
  final off = AppConfig.disableList;
  return switch (t) {
    _ShellTool.meet => !off.contains('live.quick_meeting'),
    _ShellTool.calendar => !off.contains(calendarEntryFeatureKey),
    _ShellTool.chat => !off.contains(chatEntryFeatureKey),
    _ShellTool.assistant => !off.contains(appAssistantFeatureKey),
    _ShellTool.help => helpPageId != null && !off.contains(helpInfoFeatureKey),
    _ShellTool.bell => true,
    _ShellTool.inbox => ShellAdminTools.openInbox != null,
    _ShellTool.viewAs => ShellAdminTools.openViewAs != null && !ViewAsState.active,
    _ShellTool.notebook =>
        ShellStudentTools.openNotebook != null && !off.contains(ShellStudentTools.featureKey) && !off.contains('course.notebook'),
  };
}

/// The top bar over a tab's first page (KIT_SPEC §6.2, the reference's `.k-top`): over the page column only, 68
/// high, the canvas with a hairline under it. At the start a small line (the greeting of the hour on a student's
/// home, the date on another role's, else the tab's section or home) over the page's title; at the end the search
/// pill (the screen's Ctrl+K palette), the role's round buttons with their counts ([_barToolsFor]) and the person's
/// avatar, whose menu holds the account and every other action (calendar, refresh, help, focus mode, Customize tabs,
/// the fold).
class _TopBar extends StatelessWidget {
  final String title;

  /// The small line over the title; null = none.
  final String? kicker;
  final int unread;
  final Future<void> Function()? onRefresh;
  final String? helpPageId;

  /// Focus mode: a slim bar with the title and the way out, in the corner where focus mode was entered.
  final bool focus;

  /// The signed-in person's avatar at the end; null = none (a guest, a test).
  final UserModel? user;

  /// Customize tabs, in the person's menu; null = none.
  final VoidCallback? onCustomize;

  const _TopBar({
    required this.title,
    this.kicker,
    required this.unread,
    required this.onRefresh,
    this.helpPageId,
    this.focus = false,
    this.user,
    this.onCustomize,
    this.accessory,
  });

  /// After the title (the tab's [DashboardItem.barAccessory]); null = none.
  final Widget? accessory;

  /// The bar for the open tab of [items].
  factory _TopBar.forTab(
    BuildContext context, {
    required List<DashboardItem> items,
    required int current,
    required int unread,
    required bool focus,
    required UserModel? user,
    VoidCallback? onCustomize,
  }) {
    final item = items[current];
    final pinned = isShellPinTab(item.tabId);
    final String? kicker;
    if (current == 0) {
      kicker = _shellRole(user) == 'student'
          ? homeGreetingKey(homeNow().hour).tr
          : AppTime.date(DateTime.now().toUtc(), pattern: 'EEEE d MMMM');
    } else {
      kicker = (item.section ?? items.first.label).tr;
    }
    return _TopBar(
      title: item.title,
      kicker: kicker,
      accessory: item.barAccessory?.call(context),
      unread: unread,
      onRefresh: item.onRefresh,
      helpPageId: pinned ? null : shellHelpPageId(context, item.label, current == 0),
      focus: focus,
      user: user,
      onCustomize: onCustomize,
    );
  }

  @override
  Widget build(BuildContext context) {
    // focus mode keeps the slim canvas bar it always had: the title and the way out
    if (focus) {
      return Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'shell_top_bar'.tr,
        child: SizedBox(
          height: _ShellMetrics.focusBarH,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.lg, end: AppSpace.md),
            child: Row(children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context)),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              const _FocusExitPill(),
            ]),
          ),
        ),
      );
    }
    // a tab's first page that opens on a full-bleed hero: the bar wears the hero's colour, one block (v11 P5)
    final root = ShellScope.maybeOf(context)?.active?.root;
    if (root == null) return _bar(context, null);
    return ValueListenableBuilder<AppHeroBarInfo?>(valueListenable: appHeroBarOf(root), builder: (context, hero, _) => _bar(context, hero));
  }

  /// The bar itself; [hero] non-null = over that hero, in its colour with the on-hero inks and glass controls.
  Widget _bar(BuildContext context, AppHeroBarInfo? claim) {
    final c = context.colors;
    // S1 safety net (D-2860): a STUDENT tab whose first page claims no hero (loading, empty, a plain list) still wears
    // the home's hero bar, so the bar never flips from petrol to paper between tabs; this narrows D-2041 for students
    final hero = claim ??
        (c.kit.gradient && _shellRole(user) == 'student'
            ? AppHeroBarInfo(
                set: c.kit.area(AppArea.home),
                height: AppDashSize.topBarWide + MediaQuery.paddingOf(context).top,
                width: MediaQuery.sizeOf(context).width)
            : null);
    final onHero = hero != null;
    final palette = AppCommandPaletteScope.openerOf(context);
    final top = MediaQuery.paddingOf(context).top;
    final onBar = [for (final t in _barToolsFor(_shellRole(user))) if (_toolOn(t, helpPageId: helpPageId)) t];
    final heading = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (kicker != null && kicker!.isNotEmpty)
        Text(kicker!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (c.kit.gradient ? StuHomeType.topSmall(context) : AppType.meta(context))
                .copyWith(color: onHero ? c.onHeroMuted : c.textMedium, fontWeight: FontWeight.w600)),
      Semantics(
        header: true,
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: (c.kit.gradient ? StuHomeType.topTitleWide(context) : AppType.pageTitle(context))
              .copyWith(color: onHero ? c.onHero : c.textDark, height: 1.3),
        ),
      ),
    ]);
    Widget fill(Widget child) => hero == null
        ? ChromeGhost(child: _BarBlur(enabled: c.kit.gradient, child: child))
        : ChromeBar(child: AppHeroBarFill(hero: hero, child: child));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'shell_top_bar'.tr,
      child: fill(
          Container(
          key: const ValueKey('app.shell.top'),
          // 68 high; a large text scale grows it rather than clipping the title
          constraints: BoxConstraints(minHeight: AppDashSize.topBarWide + top),
          padding: EdgeInsetsDirectional.only(
              start: c.kit.gradient ? StuHome.topBarPadWide : AppSpace.lg,
              // the avatar's 48 target overhangs its 28 inset by 3
              end: c.kit.gradient ? StuHome.topBarPadWide - 3 : AppSpace.lg,
              top: top),
          // over a hero the fill is the hero's own (no rule: the bar and the hero are one block)
          decoration: onHero
              ? null
              : BoxDecoration(
                  // the design's bar: the page colour at 88 % over a 12 px blur
                  color: c.kit.gradient ? c.background.withValues(alpha: 0.88) : c.background,
                  border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline)),
                ),
          child: LayoutBuilder(builder: (context, box) {
            final search = palette == null ? 0.0 : _ShellMetrics.searchIn(box.maxWidth);
            // no room for the title's own minimum (a squeezed window): the gaps go too
            final tight = box.maxWidth < search + AppTouch.primary * 2;
            return Row(children: [
              if (accessory == null)
                Expanded(child: heading)
              else
                Expanded(
                  child: Row(children: [
                    Flexible(child: heading),
                    SizedBox(width: tight ? 0 : AppSpace.md),
                    Expanded(flex: 3, child: Align(alignment: AlignmentDirectional.centerStart, child: accessory)),
                  ]),
                ),
              // the gaps are fixed: a Flexible one would keep a share of the free room and push the tools off the edge
              if (palette != null) ...[
                SizedBox(width: tight ? 0 : AppSpace.md),
                SizedBox(width: search, child: _TopSearch(onTap: palette, glass: onHero, role: _shellRole(user))),
              ],
              // design: 14 between the search and the first tool (the tool's plate sits 3 inside its 48 target)
              SizedBox(width: tight ? 0 : (c.kit.gradient ? 11 : AppSpace.xxs)),
              // the buttons keep their size: the title and the search give way first; only a row too narrow for them
              // at all (a squeezed window) scales them down
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(0.0, box.maxWidth - search - AppTouch.primary * 2)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    // offline / syncing / waiting writes (D-1351); draws nothing while online with nothing waiting
                    if (!GuestState.active) const SyncStatusChip(),
                    if (GuestState.active) const _GuestSignInPill(),
                    // the page's reload, in its own colour and visible (D-2862)
                    if (onRefresh != null) ...[
                      _ChromeRefresh(onRefresh: onRefresh!),
                      if (c.kit.gradient) const SizedBox(width: AppSpace.xs),
                    ],
                    for (var i = 0; i < onBar.length; i++) ...[

                      // 42 px plates 14 apart: 8 between the 48 targets (3 + 8 + 3)
                      if (i > 0 && c.kit.gradient) const SizedBox(width: 8),
                      _toolButton(onBar[i]),
                    ],
                    if (user != null) ...[
                      SizedBox(width: c.kit.gradient ? 8 : AppSpace.xxs),
                      _ShellMenu(
                        user: user!,
                        exclude: onBar.toSet(),
                        helpPageId: helpPageId,
                        onCustomize: onCustomize,
                      ),
                    ],
                  ]),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _toolButton(_ShellTool t) => switch (t) {
        _ShellTool.meet => const QuickMeetingIcon(),
        _ShellTool.calendar => const CalendarIcon(),
        _ShellTool.chat => const ChatEntryIcon(),
        _ShellTool.assistant => ChromeIconButton(
            icon: Icons.auto_awesome_rounded, label: 'assistant_entry_title'.tr, onTap: AppAssistant.openPanel),
        _ShellTool.help => HelpInfoButton(pageId: helpPageId!),
        _ShellTool.bell => NotificationIcon(unreadCount: unread),
        _ShellTool.inbox => const _InboxTool(),
        _ShellTool.viewAs => ChromeIconButton(
            icon: Icons.visibility_outlined, label: 'view_as_user'.tr, onTap: ShellAdminTools.openViewAs),
        _ShellTool.notebook => const _NotebookTool(),
      };
}

/// The top bar's frosted backing (the design's `backdrop-filter: blur(12px)`): clips the blur to the bar. [enabled]
/// false = no blur (the flat kit, whose bar is opaque).
class _BarBlur extends StatelessWidget {
  const _BarBlur({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => enabled
      ? ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), child: child))
      : child;
}

/// The admin's requests & approvals button: the queues' count (users + money + courses / late certificates) on its
/// corner.
class _InboxTool extends StatelessWidget {
  const _InboxTool();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AttentionService.instance,
        builder: (context, _) {
          final a = AttentionService.instance;
          return ChromeIconButton(
            icon: Icons.inbox_outlined,
            label: 'a1_group_approvals'.tr,
            badge: a.count(AttentionTabs.adminUsers) + a.count(AttentionTabs.adminFinance) + a.count(AttentionTabs.adminApprovals),
            onTap: ShellAdminTools.openInbox,
          );
        },
      );
}

/// The person's avatar on the top bar and its menu: the account first, then every app-wide action the bar does not
/// carry ([exclude]), refresh, focus mode, Customize tabs and the sidebar's fold — so nothing the bar used to hold is
/// more than two taps away.
class _ShellMenu extends StatelessWidget {
  const _ShellMenu({
    super.key,
    required this.user,
    this.exclude = const {},
    this.helpPageId,
    this.onCustomize,
    this.size = _ShellMetrics.control,
    this.phone = false,
  });

  final UserModel user;
  final Set<_ShellTool> exclude;
  final String? helpPageId;
  final VoidCallback? onCustomize;

  /// The avatar's size.
  final double size;

  /// A phone header's menu: no focus mode and no sidebar fold.
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    bool offers(_ShellTool t) => !exclude.contains(t) && _toolOn(t, helpPageId: helpPageId);
    final nav = AppShellNav.navigatorFor(context);
    final mode = AppModeController.instance;
    final wide = !phone && MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    Widget entry(String key, IconData icon, String label, VoidCallback onTap) => MenuItemButton(
          key: ValueKey('app.shell.menu.$key'),
          leadingIcon: Icon(icon, size: AppIconSize.md, color: c.textMedium),
          onPressed: onTap,
          child: Text(label, style: AppType.row(context).copyWith(color: c.textDark)),
        );
    return ListenableBuilder(
      listenable: AppModeController.instance,
      builder: (context, _) => _menu(context, offers, entry, nav, mode, wide),
    );
  }

  Widget _menu(BuildContext context, bool Function(_ShellTool) offers,
      Widget Function(String, IconData, String, VoidCallback) entry, NavigatorState nav, AppModeController mode, bool wide) {
    final c = context.colors;
    return MenuAnchor(
      alignmentOffset: const Offset(0, AppSpace.xxs),
      menuChildren: [
        entry('account', Icons.person_outline_rounded, 'my_profile'.tr, () => _openAccount(context)),
        ..._spaceEntries(context, 'app.shell.menu'),
        if (offers(_ShellTool.meet))
          entry('meet', Icons.video_call_outlined, t('اجتماع مباشر الآن', 'Meet now'),
              () => openMeetChoice(context)),
        if (offers(_ShellTool.calendar)) entry('calendar', Icons.event_outlined, 'my_calendar'.tr, () => openMyCalendar(context)),
        if (offers(_ShellTool.chat)) entry('chat', Icons.forum_outlined, 'chat_title'.tr, () => nav.pushNamed('/chat')),
        if (offers(_ShellTool.assistant))
          entry('assistant', Icons.auto_awesome_outlined, 'assistant_entry_title'.tr, AppAssistant.openPanel),
        if (offers(_ShellTool.help)) entry('help', Icons.help_outline_rounded, 'help'.tr, () => showHelpForPage(context, helpPageId!)),
        if (!phone) entry('focus', Icons.fullscreen_rounded, 'ds_focus_enter'.tr, AppFocusMode.instance.toggle),
        if (onCustomize != null) entry('customize', Icons.palette_outlined, 'shell_customize'.tr, onCustomize!),
        if (wide)
          entry('fold', appSidebarCollapsed.value ? Icons.menu_rounded : Icons.menu_open_rounded,
              (appSidebarCollapsed.value ? 'shell_expand' : 'shell_collapse').tr,
              () => appSidebarCollapsed.value = !appSidebarCollapsed.value),
      ],
      builder: (context, controller, _) {
        final waiting = spaceInMenu && !GuestState.active && contextSwitchVisible(mode) ? pendingElsewhere(mode) : 0;
        return Semantics(
          button: true,
          label: waiting > 0
              ? 'shell_space_a11y'.tr.replaceAll('{name}', user.name).replaceAll('{n}', appDigits('$waiting'))
              : user.name,
          excludeSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('app.shell.avatar'),
              customBorder: const CircleBorder(),
              onTap: () => controller.isOpen ? controller.close() : controller.open(),
              child: SizedBox.square(
                dimension: AppTouch.min,
                child: Stack(alignment: Alignment.center, children: [
                  _ShellAvatar(user: user, size: size),
                  if (waiting > 0)
                    PositionedDirectional(
                      top: AppSpace.xxs,
                      end: AppSpace.xxs,
                      child: Container(
                        key: const ValueKey('app.shell.avatar.dot'),
                        width: AppSpace.sm,
                        height: AppSpace.sm,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.kit.live.color,
                          border: Border.all(color: c.cardBg, width: AppBorder.strong),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A page's phone header buttons (the reference's `.k-mtop` tools, KIT_SPEC §6.1): search first for an admin or the
/// super admin (when the screen has a palette), messages and the bell with their
/// counts, then the person's avatar, whose menu holds every other app-wide action — Meet now, the calendar, the
/// assistant, help, the context switcher, refresh — so a phone header carries two buttons and loses nothing. On a hero
/// band ([ChromeBar]) the buttons draw as glass. A guest gets the bell and help.
///
///   AppFoldHead(toolbar: (context, fold) => Row(children: [logo, Expanded(child: title), const ShellPhoneTools()]))
class ShellPhoneTools extends StatelessWidget {
  const ShellPhoneTools({super.key, this.helpPageId, this.onRefresh, this.unread = 0});

  /// The page's help entry (in the menu); null = none.
  final String? helpPageId;
  final Future<void> Function()? onRefresh;

  /// Unread notifications for the bell (the inbox's to-dos are added).
  final int unread;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<MyAuthProvider?>()?.currentUser; // none above a bare page (a test, a preview): no menu
    final guest = GuestState.active;
    final role = _shellRole(user);
    final tools = [for (final t in _phoneToolsFor(role)) if (_toolOn(t, helpPageId: helpPageId)) t];
    final palette = _phoneSearchFor(role) ? AppCommandPaletteScope.openerOf(context) : null;
    final search = palette == null
        ? null
        : ChromeIconButton(
            key: const ValueKey('app.shell.phone_search'), icon: Icons.search_rounded, label: _TopSearch.hintFor(role), onTap: palette);
    // a student's search stands right before the messages (else it leads, as it does for an admin)
    final besideChat = role == 'student' && tools.contains(_ShellTool.chat);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      // the page's reload, in its own colour, first and never folded (D-2862)
      if (onRefresh != null) _ChromeRefresh(onRefresh: onRefresh!),
      if (search != null && !besideChat) search,
      for (final t in tools) ...[
        if (search != null && besideChat && t == _ShellTool.chat) search,
        switch (t) {
          _ShellTool.meet => const QuickMeetingIcon(),
          _ShellTool.calendar => const CalendarIcon(),
          _ShellTool.chat => const ChatEntryIcon(),
          _ShellTool.help => HelpInfoButton(pageId: helpPageId!),
          _ShellTool.assistant => ChromeIconButton(
              icon: Icons.auto_awesome_rounded, label: 'assistant_entry_title'.tr, onTap: AppAssistant.openPanel),
          _ShellTool.bell => NotificationIcon(unreadCount: unread),
          _ShellTool.inbox => const _InboxTool(),
          _ShellTool.viewAs => ChromeIconButton(
              icon: Icons.visibility_outlined, label: 'view_as_user'.tr, onTap: ShellAdminTools.openViewAs),
          _ShellTool.notebook => const _NotebookTool(),
        },
      ],
      if (guest && helpPageId != null) HelpInfoButton(pageId: helpPageId!),
      if (guest) const _GuestSignInPill(),
      // the design's student bar holds chat and the bell only: the account is the "My account" tab; kept while the
      // person can switch context (that entry lives only in this menu)
      if (!guest && user != null && !(role == 'student' && !contextSwitchVisible(AppModeController.instance)))
        _ShellMenu(
          key: const ValueKey('app.shell.phone_menu'),
          user: user,
          exclude: tools.toSet(),
          helpPageId: helpPageId,
          size: _ShellMetrics.logo,
          phone: true,
        ),
    ]);
  }
}

/// A guest's "Sign in" in the top bar (Stu1Public): an outlined pill, in place of the strip the app used to draw above
/// the shell.
class _GuestSignInPill extends StatelessWidget {
  const _GuestSignInPill();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
        child: AppButton.secondary(size: AppButtonSize.sm, label: 'sa_guest_signin'.tr, onPressed: GuestGuard.goToLogin),
      );
}

/// The wide shell top bar's search and tools for a page that draws the bar on its own hero (AppFoldHead, D-1900):
/// the glass search pill (when the screen has a palette), refresh, the global tools, help, focus mode and the
/// avatar — the same set the shell's own bar carries, as glass. [search] false: the tools only.
class ShellHeroTools extends StatelessWidget {
  const ShellHeroTools({super.key, this.onRefresh, this.helpPageId, this.unread = 0, this.search = true});

  final Future<void> Function()? onRefresh;
  final String? helpPageId;
  final int unread;
  final bool search;

  @override
  Widget build(BuildContext context) {
    final palette = search ? AppCommandPaletteScope.openerOf(context) : null;
    final user = context.watch<MyAuthProvider>().currentUser;
    // the search keeps at least [_ShellMetrics.searchMin]; the buttons keep their full size (D-1900 v8) and only a
    // very squeezed row scales them down
    return LayoutBuilder(builder: (context, box) => Row(children: [
      if (palette != null)
        SizedBox(width: _ShellMetrics.searchIn(box.maxWidth), child: _TopSearch(onTap: palette, glass: true)),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (onRefresh != null) _ChromeRefresh(onRefresh: onRefresh!),
            _GlobalTools(unread: unread),
            if (helpPageId != null) HelpInfoButton(pageId: helpPageId!),
            const AppFocusToggle(),
            if (user != null) ...[
              const SizedBox(width: AppSpace.xxs),
              _ShellMenu(key: const ValueKey('app.shell.hero_menu'), user: user, size: _ShellMetrics.control, phone: true),
            ],
          ]),
        ),
      ),
    ]));
  }
}

/// The top bar's search (`.k-search`): a 42 px pill on the card colour with the kit's line, the hint and a `Ctrl K` key
/// cap, opening the screen's palette. Its target is 48 high.
class _TopSearch extends StatelessWidget {
  const _TopSearch({required this.onTap, this.glass = false, this.role});

  final VoidCallback onTap;

  /// On a hero (ShellHeroTools): the glass pill in the on-hero inks.
  final bool glass;

  /// The role whose search this is: the hint names what it finds (the references' `.k-search`); null = the short one.
  final String? role;

  static String hintFor(String? role) => switch (role) {
        'student' => 'shell_search_hint_student'.tr,
        'teacher' => 'shell_search_hint_teacher'.tr,
        'admin' => 'shell_search_hint_admin'.tr,
        'super-admin' || 'developer' => 'shell_search_hint_super'.tr,
        _ => 'shell_search_hint'.tr,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final hint = hintFor(role);
    final d = k.gradient && !glass; // the design's search: icon 16, 13.5 text, padding 14, gap 8
    return Semantics(
      button: true,
      label: hint,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        height: AppTouch.min,
        child: Center(
          child: Material(
            color: glass ? c.heroGlass : c.cardBg,
            shape: StadiumBorder(side: BorderSide(color: glass ? c.heroGlassBorder : k.line, width: AppBorder.strong)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('app.shell.search'),
              onTap: onTap,
              hoverColor: c.primary.withValues(alpha: 0.04),
              child: SizedBox(
                height: _ShellMetrics.control,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(start: d ? StuHome.searchPad : AppSpace.sm, end: d ? StuHome.searchPad : AppSpace.xs),
                  child: Row(children: [
                    Icon(Icons.search_rounded, size: d ? StuHome.searchIcon : AppIconSize.md, color: glass ? c.onHeroMuted : (d ? c.textLight : c.textMedium)),
                    SizedBox(width: d ? StuHome.searchGap : AppSpace.xs),
                    Expanded(
                      child: Text(hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: (d ? StuHomeType.search(context) : AppType.label(context)).copyWith(color: glass ? c.onHeroMuted : (d ? c.textLight : c.textMedium))),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Container(
                      padding: d
                          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
                          : const EdgeInsets.symmetric(horizontal: AppSpace.xs - AppSpace.xxs / 2),
                      decoration: BoxDecoration(
                        color: glass ? c.heroGlass : c.background,
                        borderRadius: d ? BorderRadius.circular(6) : AppRadius.chipAll,
                        border: Border.all(color: glass ? c.heroGlassBorder : k.line, width: AppBorder.hairline),
                      ),
                      child: Text('Ctrl K',
                          maxLines: 1,
                          textDirection: TextDirection.ltr,
                          style: AppType.overline(context).copyWith(color: glass ? c.onHeroMuted : c.textMedium, letterSpacing: 0, fontSize: d ? 11 : null)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An icon column (the rail, and the desktop sidebar folded): the mark (or the fold button when [foldable]), the tabs
/// as icon cells with the open one's glass tile and edge bar (a group's members one by one, the links among them), the
/// person at the bottom when no top bar carries them.
class _RailColumn extends StatelessWidget {
  const _RailColumn({
    required this.items,
    required this.current,
    required this.onTap,
    this.user,
    this.foldable = false,
    this.pinnedFrom,
    this.onCustomize,
    this.links = const [],
  });

  final List<DashboardItem> items;
  final int current;
  final ValueChanged<int> onTap;
  final UserModel? user;

  final bool foldable;
  final int? pinnedFrom;
  final VoidCallback? onCustomize;
  final List<ShellNavLink> links;

  @override
  Widget build(BuildContext context) {
    final entries = _sideEntries(items, pinnedFrom ?? items.length, links, grouped: false, headings: false);
    final pins = pinnedFrom ?? items.length;
    return _SidePanel(
      width: _ShellMetrics.railW,
      child: Column(
        children: [
          SizedBox(
            height: AppDashSize.topBarWide + MediaQuery.paddingOf(context).top,
            child: Padding(
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
              child: Center(child: foldable ? const _FoldButton() : const _AppMark()),
            ),
          ),
          Expanded(
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: 'shell_navigation'.tr,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                children: [
                  for (final e in entries)
                    if (e is _SideTab) ...[
                      if (e.index == pins && pins > 0) const _RailRule(),
                      _RailTile(
                          item: items[e.index],
                          selected: current == e.index,
                          onTap: () => onTap(e.index),
                          onLongPress: onCustomize),
                    ] else if (e is _SideLink)
                      _RailTile(item: e.link.item, selected: false, onTap: () => e.link.onTap(context)),
                ],
              ),
            ),
          ),
          if (user != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: _ShellMenu(key: const ValueKey('app.shell.rail_menu'), user: user!, size: _ShellMetrics.logo, phone: true),
            ),
        ],
      ),
    );
  }
}

/// The app-wide actions, in one order on every header: calendar, messages, assistant, notifications.
class _GlobalTools extends StatelessWidget {
  const _GlobalTools({required this.unread});

  final int unread;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        // offline / syncing / waiting writes (D-1351); draws nothing while online with nothing waiting
        if (!GuestState.active) const SyncStatusChip(),
        if (!GuestState.active) const CalendarIcon(),
        if (!GuestState.active) const ChatEntryIcon(),
        if (!GuestState.active && !AppConfig.disableList.contains(appAssistantFeatureKey))
          ChromeIconButton(
            icon: Icons.auto_awesome_rounded,
            label: 'assistant_entry_title'.tr,
            onTap: AppAssistant.openPanel,
          ),
        NotificationIcon(unreadCount: unread),
      ]);
}

/// Refresh, the same paper square as its neighbours; the icon turns into a spinner while it runs.
class _ChromeRefresh extends StatefulWidget {
  const _ChromeRefresh({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  State<_ChromeRefresh> createState() => _ChromeRefreshState();
}

class _ChromeRefreshState extends State<_ChromeRefresh> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await AppReloadScope.run(context, widget.onRefresh);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ChromeIconButton(
      icon: Icons.refresh_rounded, label: 'refresh'.tr, busy: _busy, onTap: _run, tone: refreshInk(context));
}

/// Opens the personal overall calendar ('/calendar' with no org/dept = every source the user belongs to).
/// The same icon every role uses: [CalendarEntryIcon] (lib/design/calendar_entry.dart, kill switch `calendar.entry`).
class CalendarIcon extends StatelessWidget {
  const CalendarIcon({super.key});

  @override
  Widget build(BuildContext context) => const CalendarEntryIcon();
}

/// The bell — opens the inbox page on its Notifications tab ('/notifications'). Its count is the ACTIONABLE one:
/// [unreadCount] unread notifications plus the inbox's to-dos ([InboxBadge], fed by the answers the app already has;
/// announcements and offers never count). [withTodos] false: the unread count alone (0 = a plain bell, where the
/// screen draws the counts itself).
class NotificationIcon extends StatelessWidget {
  const NotificationIcon({super.key, required this.unreadCount, this.withTodos = true});

  final int unreadCount;
  final bool withTodos;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: InboxBadge.instance,
        builder: (context, _) => ChromeIconButton(
          icon: Icons.notifications_rounded,
          label: 'notifications'.tr,
          badge: withTodos ? inboxActionableCount(todo: InboxBadge.instance.todo, unread: unreadCount) : unreadCount,
          onTap: () => AppShellNav.navigatorFor(context).pushNamed('/notifications'),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// RAIL LAYOUT (Breakpoints.mobile … desktop) — paper rail + canvas top bar
// ─────────────────────────────────────────────────────────────────────────────

class RailShell extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<DashboardItem> dashboardItems;
  final int unreadCount;

  /// The tab bodies ([AppShell] passes its keyed [LazyTabStack]); null = a stack of its own.
  final Widget? body;

  /// The first pinned page's index in [dashboardItems] (null: none), D-1170.
  final int? pinnedFrom;

  /// Customize tabs (a long press on a tab, the person's menu); null = none.
  final VoidCallback? onCustomize;

  /// Entries that open a page, among the tabs ([ShellNavLink]).
  final List<ShellNavLink> links;

  const RailShell({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.dashboardItems,
    required this.unreadCount,
    this.body,
    this.showTopBar = true,
    this.focus = false,
    this.pinnedFrom,
    this.onCustomize,
    this.links = const [],
  });

  /// False: no top bar — the pages draw their own header with these actions (the organization dashboard, D-103).
  final bool showTopBar;

  /// Focus mode: no side chrome and a slim top bar (title and the way out).
  final bool focus;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<MyAuthProvider>().currentUser;
    final current = currentIndex.clamp(0, dashboardItems.length - 1);
    final barShown = showTopBar && !(ShellScope.maybeOf(context)?.activeCanPop ?? false);
    return AppFieldScope(
      child: BasePage(
        child: Row(children: [
          _FocusFold(
            focus: focus,
            child: _RailColumn(
                items: dashboardItems, current: current, onTap: onTap, user: barShown ? null : user,
                pinnedFrom: pinnedFrom, onCustomize: onCustomize, links: links),
          ),
          Expanded(
            child: _ShellPage(
              bar: barShown
                  ? _TopBar.forTab(context,
                      items: dashboardItems, current: current, unread: unreadCount, focus: focus, user: user,
                      onCustomize: onCustomize)
                  : null,
              body: body ?? LazyTabStack(index: current, items: dashboardItems),
              epoch: current,
            ),
          ),
        ]),
      ),
    );
  }
}

/// One rail tab: an icon-only 48 px cell (the label is its tooltip and its screen-reader name), the open one the
/// sidebar's glass tile with the edge bar and the partner-coloured icon, its count at the top-end corner.
class _RailTile extends StatelessWidget {
  const _RailTile({required this.item, required this.selected, required this.onTap, this.onLongPress});

  final DashboardItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => _NavHover(builder: _build);

  Widget _build(BuildContext context, bool hovered, ValueChanged<bool> onHover) {
    final c = context.colors;
    final radius = AppRadius.controlAll;
    return Tooltip(
      message: item.title,
      excludeFromSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xxs),
        child: Semantics(
          button: true,
          selected: selected,
          label: item.title,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              onHover: onHover,
              customBorder: RoundedRectangleBorder(borderRadius: radius),
              hoverColor: c.navHover,
              focusColor: c.navHover,
              child: Stack(clipBehavior: Clip.none, children: [
                AnimatedContainer(
                  key: const ValueKey('app.shell.rail_tile'),
                  duration: AppMotion.of(context).fast,
                  curve: AppMotion.curve,
                  height: AppTouch.min,
                  alignment: Alignment.center,
                  decoration: _navTileDecoration(c, selected, radius, c.navSel),
                  child: _ColorOr(
                    item: item,
                    selected: selected,
                    box: _ShellMetrics.tileGlyph,
                    fallback: shellNavIcon(context, item, selected, size: AppIconSize.lg, color: selected ? _activeGlyph(context) : c.onHeroMuted),
                  ),
                ),
                if (selected)
                  const PositionedDirectional(
                    start: -AppSpace.sm,
                    top: _ShellMetrics.edgeBarInset,
                    bottom: _ShellMetrics.edgeBarInset,
                    width: _ShellMetrics.edgeBar,
                    child: _EdgeBar(),
                  )
                else
                  _hoverEdge(context, hovered),
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: ShellBadge(
                    item: item,
                    builder: (context, n) => n <= 0
                        ? (_guestLocked(item) ? const _GuestLockBadge() : const SizedBox.shrink())
                        : _CountPill(n, tone: item.badgeTone, size: _ShellMetrics.countNav, ring: c.kit.ink),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MOBILE LAYOUT (< Breakpoints.mobile) — the floating bar, scroll-linked
// ─────────────────────────────────────────────────────────────────────────────

class MobileShell extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<DashboardItem> dashboardItems;

  /// The tab bodies ([AppShell] passes its keyed [LazyTabStack]); null = a stack of its own.
  final Widget? body;

  /// Over the tabs: the pinned pages' strip on Home (D-1170); null = nothing.
  final Widget? top;

  /// Customize tabs (a long press on a tab); null = none.
  final VoidCallback? onCustomize;

  const MobileShell({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.dashboardItems,
    this.body,
    this.top,
    this.onCustomize,
  });

  @override
  State<MobileShell> createState() => _MobileShellState();
}

/// The floating bar follows the page's scroll like YouTube's: scrolling down slides it out by the scroll's own
/// distance, any scroll up brings it back the same way, and when the scroll ends it settles fully shown or fully
/// hidden, whichever is nearer (instant under Reduce motion). It is always shown at the page's top, on a page too short
/// to scroll, on a tab change, when the keyboard closes and while a screen reader is on. Only the tab's outermost
/// vertical scrollable drives it (horizontal lists and scrollables nested in another vertical one are ignored). The
/// bar overlays the page (BasePage.extendBody; the tab's BasePages keep no bottom safe area, PageUnderFloatingBar),
/// which reads the bar's room as its MediaQuery bottom padding to pad its scroll's end, so
/// hiding it never resizes the page.
class _MobileShellState extends State<MobileShell> with SingleTickerProviderStateMixin {
  /// 0: the bar fully shown, 1: fully below the screen's edge.
  late final AnimationController _hide = AnimationController(vsync: this);

  /// Per notification context: true when that scrollable sits inside another vertical scrollable of the tab.
  final Expando<bool> _nested = Expando<bool>();

  bool _keyboard = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (_keyboard && !keyboard) _reveal();
    _keyboard = keyboard;
    if (MediaQuery.accessibleNavigationOf(context)) _reveal();
  }

  @override
  void didUpdateWidget(MobileShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) _reveal();
  }

  @override
  void dispose() {
    _hide.dispose();
    super.dispose();
  }

  void _reveal() {
    _hide.stop();
    _hide.value = 0;
  }

  /// Settle on the nearer end.
  void _snap() {
    final target = _hide.value < 0.5 ? 0.0 : 1.0;
    if (_hide.value == target) return;
    final motion = AppMotion.of(context);
    if (motion.off) {
      _hide.value = target;
    } else {
      _hide.animateTo(target, duration: motion.fast, curve: AppMotion.curve);
    }
  }

  bool _isNested(ScrollNotification n) {
    final ctx = n.context;
    if (ctx == null) return n.depth > 0;
    final known = _nested[ctx];
    if (known != null) return known;
    var own = false, nested = false;
    ctx.visitAncestorElements((e) {
      if (identical(e, context)) return false;
      if (e is StatefulElement && e.state is ScrollableState) {
        if (!own) {
          own = true; // the scrollable that sent it
        } else if ((e.state as ScrollableState).widget.axis == Axis.vertical) {
          nested = true;
          return false;
        }
      }
      return true;
    });
    return _nested[ctx] = nested;
  }

  bool _onScroll(ScrollNotification n) {
    final m = n.metrics;
    if (m.axis != Axis.vertical || _isNested(n)) return false;
    if (MediaQuery.accessibleNavigationOf(context)) return false;
    final up = m.axisDirection == AxisDirection.up; // a reversed list: its top is the far end
    final atTop = up ? m.pixels >= m.maxScrollExtent : m.pixels <= m.minScrollExtent;
    if (m.maxScrollExtent <= m.minScrollExtent || atTop) {
      _reveal();
      return false;
    }
    if (n is ScrollUpdateNotification) {
      final d = n.scrollDelta ?? 0;
      if (d == 0 || m.outOfRange) return false; // the bounce past the end moves nothing
      _hide.stop();
      final travel = BottomNavMetrics.heightFor(context);
      _hide.value = (_hide.value + (up ? -d : d) / travel).clamp(0.0, 1.0);
    } else if (n is ScrollEndNotification) {
      _snap();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.dashboardItems;
    final current = widget.currentIndex.clamp(0, items.length - 1);
    final tabs = widget.body ?? LazyTabStack(index: current, items: items);
    final top = widget.top;
    // the bar and the page run to the screen's bottom edge (BasePage's safe area would stop them over the home
    // indicator, where the hidden bar would still show): the bar keeps the indicator's inset as its own bottom gap
    final safe = MediaQuery.paddingOf(context).bottom;
    final bar = _BottomNav(
        onSelect: widget.onTap, index: current, dashboardItems: items, onLongPress: widget.onCustomize, safeBottom: safe);
    final page = AppFieldScope(
      child: BasePage(
        extendBody: true,
        bottomNavigationBar: AnimatedBuilder(
          animation: _hide,
          child: bar,
          builder: (context, child) => FractionalTranslation(
            translation: Offset(0, _hide.value),
            child: Visibility(
              visible: _hide.value < 1,
              maintainState: true,
              maintainAnimation: true,
              maintainSize: true,
              child: child!,
            ),
          ),
        ),
        // one Column always, so the keyed tab stack keeps its place when the strip comes and goes
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: Column(children: [
            if (top != null) SafeArea(bottom: false, child: top),
            Expanded(
              child: Builder(
                  builder: (context) => PageUnderFloatingBar(
                      child: MediaQuery.removePadding(context: context, removeTop: top != null, child: tabs))),
            ),
          ]),
        ),
      ),
    );
    return MediaQuery.removePadding(context: context, removeBottom: true, child: page);
  }
}

/// One slot of the phone bar (D-1340): one tab ([group] null, [members] = its index) or a group of tabs.
@immutable
class ShellNavSlot {
  const ShellNavSlot(this.members, [this.group]);

  /// Indexes into the items, in their order.
  final List<int> members;

  /// Null: the slot is the tab `members.single` itself.
  final ShellMobileGroup? group;

  bool get isGroup => group != null;
}

/// The phone bar's slots for [items] (D-1340): rule 1 (at most [max] items: one slot each), rule 2 (items of one
/// [DashboardItem.mobileGroup] fold into one slot at the first member's place; one member draws the tab itself),
/// rule 3 (still more than [max]: slots [max]… and on fold into [ShellMobileGroup.more]).
List<ShellNavSlot> shellNavSlots(List<DashboardItem> items, {int max = BottomNavMetrics.maxSlots}) {
  if (items.length <= max) return [for (var i = 0; i < items.length; i++) ShellNavSlot([i])];
  final slots = <ShellNavSlot>[];
  final byGroup = <ShellMobileGroup, List<int>>{};
  for (var i = 0; i < items.length; i++) {
    final g = items[i].mobileGroup;
    if (g == null) {
      slots.add(ShellNavSlot([i]));
      continue;
    }
    final members = byGroup[g];
    if (members != null) {
      members.add(i);
      continue;
    }
    final list = byGroup[g] = [i];
    slots.add(ShellNavSlot(list, g));
  }
  final folded = [for (final sl in slots) sl.isGroup && sl.members.length == 1 ? ShellNavSlot(sl.members) : sl];
  if (folded.length <= max) return folded;
  return [
    ...folded.take(max - 1),
    ShellNavSlot([for (final sl in folded.skip(max - 1)) ...sl.members], ShellMobileGroup.more),
  ];
}

/// The phone bar (KIT_SPEC §6.1, the reference's `.k-bnav`): docked across the bottom, the card colour with a
/// hairline on top, 70 high (8 over the row, 12 under it) plus the home indicator's inset. ONE blob (M13
/// [AppMorphPill]) in the tint of the open tab's area (or the shell's role set) slides under the open slot; the open
/// tab's icon takes that set's ink and its label the text ink. At most five slots (D-1340). [MobileShell] slides it
/// out and back with the page's scroll.
class _BottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  final List<DashboardItem> dashboardItems;
  final VoidCallback? onLongPress;

  const _BottomNav(
      {required this.index, required this.onSelect, required this.dashboardItems, this.onLongPress, this.safeBottom = 0});

  /// The home indicator's inset under the bar (MobileShell lifts the safe area off the page and hands it here).
  final double safeBottom;

  /// The bar's padding around its row (`.k-bnav`: 8 8 12).
  static const EdgeInsets pad = EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xs, AppSpace.xs, AppSpace.sm);

  /// The room under the row: the home indicator's inset.
  static double bottomGap(double safeBottom) => safeBottom;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final slots = shellNavSlots(dashboardItems);
    final active = slots.indexWhere((sl) => sl.members.contains(index));
    // the open tab's set: its area (a student's tabs), else the shell's (the role accent)
    final area = active < 0 || index >= dashboardItems.length ? null : dashboardItems[index].area;
    final set = area != null ? c.kit.area(area) : AppAreaScope.of(context);
    // the references' bar (StuHome, Tea1Home): the open slot in the set's tint, its icon in the set's ink. The
    // palette's orange selected tile (nav_sel, D-1935) stays on the sidebar and the rail, on the dark panel
    final blob = set.tint, ink = set.ink;
    final row = SizedBox(
      height: pad.vertical + BottomNavMetrics.rowFor(context),
      child: AppMorphPill(
        key: const ValueKey('app.shell.blob'),
        count: slots.length,
        index: active < 0 ? 0 : active,
        inset: pad,
        gap: AppSpace.xxs,
        radius: BorderRadius.circular(AppRadius.nav),
        color: active < 0 ? blob.withValues(alpha: 0) : blob,
        child: Padding(
          padding: pad,
          child: Row(
            spacing: AppSpace.xxs,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final sl in slots)
                Expanded(
                  child: sl.isGroup
                      ? _GroupSlot(
                          group: sl.group!,
                          items: dashboardItems,
                          members: sl.members,
                          index: index,
                          onSelect: onSelect,
                          onLongPress: onLongPress,
                          ink: ink)
                      : _BottomTab(
                          item: dashboardItems[sl.members.single],
                          active: sl.members.single == index,
                          onTap: () => onSelect(sl.members.single),
                          onLongPress: onLongPress,
                          ink: ink),
                ),
            ],
          ),
        ),
      ),
    );
    final g = c.kit.gradient;
    final bar = Material(
      key: const ValueKey('app.shell.bottom'),
      // the design's flat bar: white 96 % over a 12 px blur, a hairline on top
      color: g ? c.cardBg.withValues(alpha: 0.96) : c.cardBg,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomGap(safeBottom)),
          child: MediaQuery.removePadding(context: context, removeBottom: true, child: row),
        ),
      ),
    );
    return _BarBlur(enabled: g, child: bar);
  }
}

/// A group's slot on the phone bar (D-1340): the group's icon and label, active while one of its members is the open
/// tab, the members' counts summed. A tap ALWAYS opens the group's sheet; a long press is Customize tabs.
class _GroupSlot extends StatelessWidget {
  const _GroupSlot({
    required this.group,
    required this.items,
    required this.members,
    required this.index,
    required this.onSelect,
    required this.ink,
    this.onLongPress,
  });

  final ShellMobileGroup group;
  final List<DashboardItem> items;
  final List<int> members;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback? onLongPress;

  /// The open member's ink (the bar's set).
  final Color ink;
  /// The slot drawn as a tab of its own: the group's glyphs, the members' summed count.
  DashboardItem _asItem() => _groupItem(group, items, members);

  Future<void> _open(BuildContext context) async {
    final picked = await showAppSheet<int>(
      context,
      (ctx) => ShellGroupSheet(
        title: group.label.tr,
        items: items,
        members: members,
        current: index,
        onPick: (i) => Navigator.of(ctx).pop(i),
      ),
    );
    if (picked != null) onSelect(picked);
  }

  @override
  Widget build(BuildContext context) => _BottomTab(
        key: ValueKey('shell.group.${group.id}'),
        item: _asItem(),
        active: members.contains(index),
        onTap: () => _open(context),
        onLongPress: onLongPress,
        ink: ink,
      );
}

/// A phone-bar group's members as a sheet (D-1340), from plain values: the title, then one row per member in the
/// items' order (its icon pill or colour box, the label, a one-line hint, its count, a mirrored chevron); the open
/// tab's row is marked selected. Each row is at least [AppTouch.min] high; a tap calls [onPick] with the item's index.
class ShellGroupSheet extends StatelessWidget {
  const ShellGroupSheet({
    super.key,
    required this.title,
    required this.items,
    required this.members,
    required this.current,
    required this.onPick,
  });

  final String title;
  final List<DashboardItem> items;
  final List<int> members;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSheetHeader(title),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final i in members)
                      _GroupRow(
                          key: ValueKey('shell.group.row.${items[i].tabId}'),
                          item: items[i],
                          selected: i == current,
                          onTap: () => onPick(i)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({super.key, required this.item, required this.selected, required this.onTap});

  final DashboardItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hint = item.hint;
    // D-1935: the open row in the orange tone when the palette has one; else the primary tint
    final warm = c.navSel != null ? c.kit.warmTone : null;
    final selFill = warm?.tint ?? c.primaryTint;
    final ink = selected ? (warm?.ink ?? c.blockAccentInk(c.primary, c.primaryTint)) : c.textDark;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? selFill : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.card),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Row(
                  children: [
                    _ColorOr(
                      item: item,
                      selected: selected,
                      box: _ShellMetrics.pillH + AppSpace.xxs,
                      fallback: Container(
                        width: _ShellMetrics.pillH + AppSpace.xxs,
                        height: _ShellMetrics.pillH + AppSpace.xxs,
                        decoration: BoxDecoration(
                          color: selected ? c.cardBg : c.primaryTint,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        alignment: Alignment.center,
                        child: shellNavIcon(context, item, selected, size: AppIconSize.md,
                            color: selected && warm != null
                                ? c.blockAccentInk(warm.ink, c.cardBg)
                                : c.blockAccentInk(c.primary, selected ? c.cardBg : c.primaryTint)),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.row(context)
                                  .copyWith(color: ink, fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
                          if (hint != null)
                            Text(hint.tr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.meta(context)
                                    .copyWith(color: selected ? c.blockAccentInk(c.textMedium, selFill) : c.textMedium)),
                        ],
                      ),
                    ),
                    ShellBadge(
                      item: item,
                      builder: (context, n) => n > 0
                          ? Padding(
                              padding: const EdgeInsetsDirectional.only(start: AppSpace.xs),
                              child: _CountPill(n, tone: item.badgeTone),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(width: AppSpace.xxs),
                    Icon(Icons.chevron_right_rounded, size: AppIconSize.lg, color: c.textLight),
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

/// One phone tab (KIT_SPEC §6.1): the icon over its label, both muted; the open tab's icon in the set's ink and its
/// label in the text ink at w600, over the bar's blob. The whole slot is the target (≥ 48 px).
class _BottomTab extends StatelessWidget {
  const _BottomTab(
      {super.key, required this.item, required this.active, required this.onTap, required this.ink, this.onLongPress});

  final DashboardItem item;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// The open tab's icon ink.
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onField = ChromeBar.of(context);
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ShellBadge(
                item: item,
                builder: (context, n) => Stack(clipBehavior: Clip.none, children: [
                  // a tab with a colour box keeps its box as the icon (D-1170)
                  if (onField)
                    // the green bar (D-1900 v4): the open tab's icon sits in a soft light pill, the others bare
                    AnimatedContainer(
                      duration: AppMotion.of(context).base,
                      curve: AppMotion.curve,
                      width: AppHeroMetrics.navPillW,
                      height: AppHeroMetrics.navPillH,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        // D-1935: the orange pill with the deep ink when the palette has one
                        color: c.navSel != null
                            ? (active ? c.navSel! : c.navSel!.withValues(alpha: 0))
                            : (active ? c.onHero.withValues(alpha: 0.18) : c.onHero.withValues(alpha: 0)),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                            color: active && c.navSel == null ? c.heroGlassBorder : c.heroGlassBorder.withValues(alpha: 0),
                            width: AppBorder.hairline),
                      ),
                      child: _ColorOr(
                        item: item,
                        selected: active,
                        box: AppIconSize.lg,
                        fallback: shellNavIcon(context, item, active, size: AppIconSize.lg, color: active ? (c.navSelFg ?? c.onHero) : c.onHeroMuted),
                      ),
                    )
                  else
                    _ColorOr(
                      item: item,
                      selected: active,
                      box: c.kit.gradient ? StuHome.bottomIcon : AppIconSize.lg,
                      fallback: shellNavIcon(context, item, active, size: c.kit.gradient ? StuHome.bottomIcon : AppIconSize.lg, color: active ? ink : c.textMedium),
                    ),
                  if (n > 0)
                    PositionedDirectional(
                      top: -AppSpace.xxs,
                      end: onField ? AppSpace.xxs : -AppSpace.sm,
                      child: _CountPill(n, tone: item.badgeTone, size: _ShellMetrics.countNav),
                    )
                  else if (_guestLocked(item))
                    PositionedDirectional(
                      top: -AppSpace.xxs,
                      end: onField ? AppSpace.xxs : -AppSpace.sm,
                      child: const _GuestLockBadge(),
                    ),
                ]),
              ),
              SizedBox(height: c.kit.gradient ? StuHome.bottomLabelGap : AppSpace.xxs),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (c.kit.gradient && !onField
                        ? StuHomeType.bottomLabel(context).copyWith(color: active ? c.textDark : c.textMedium)
                        : BottomNavMetrics.labelStyle(context, active: active))
                    .copyWith(
                    color: onField ? (active ? c.onHero : c.onHeroMuted) : null,
                    fontWeight: onField && active ? FontWeight.w700 : null),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The phone bar's height (its row + the safe area under it), for what floats above it (the app assistant).
class BottomNavMetrics {
  BottomNavMetrics._();

  /// The most slots the phone bar draws (D-1340); more tabs fold into groups.
  static const int maxSlots = 5;

  /// The size and line of a tab's label (the overline role, tracking off: spaced Arabic loses its joins).
  static const double _labelSize = 11;
  static const double _labelLine = 1.3;

  static TextStyle labelStyle(BuildContext context, {required bool active}) {
    final c = context.colors;
    return AppType.overline(context).copyWith(
      fontSize: _labelSize,
      height: _labelLine,
      letterSpacing: 0,
      // `.k-bnav a`: every label at 700, the open one in the text ink
      fontWeight: FontWeight.w700,
      color: active ? c.textDark : c.textMedium,
    );
  }

  /// The tabs' row: 50 (KIT_SPEC §6.1), taller only when a large text scale needs it.
  static double rowFor(BuildContext context) {
    final label = MediaQuery.textScalerOf(context).scale(_labelSize) * _labelLine;
    final need = AppSpace.xxs + AppHeroMetrics.navPillH + AppSpace.xxs + label + AppSpace.xxs;
    return need > _ShellMetrics.navRow ? need : _ShellMetrics.navRow;
  }

  /// The floating bar's box: the stadium (its padding + the row) and the gap under it (the home-indicator inset, or 8).
  /// MobileShell's page reads it as its bottom padding, and the bar slides this far to hide.
  static double heightFor(BuildContext context) =>
      _BottomNav.pad.vertical + rowFor(context) + _BottomNav.bottomGap(MediaQuery.paddingOf(context).bottom);
}

// ─────────────────────────────────────────────────────────────────────────────
// Colour boxes and Customize tabs (D-1170)
// ─────────────────────────────────────────────────────────────────────────────

/// The colour the person gave [item]'s tab, if any.
ShellTabColor? _tabColor(BuildContext context, DashboardItem item) =>
    ShellScope.maybeOf(context)?.pins?.state.colorOf(item.colorKey);

/// [item]'s colour box when the person gave its tab a colour, else [fallback] (the shell's own glyph).
class _ColorOr extends StatelessWidget {
  const _ColorOr({required this.item, required this.selected, required this.box, required this.fallback});

  final DashboardItem item;
  final bool selected;
  final double box;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final col = _tabColor(context, item);
    // the same width either way, so the labels of coloured and plain tabs line up
    if (col == null) return SizedBox(width: box, height: box, child: Center(child: fallback));
    return ShellColorBox(icon: selected ? item.selectedIcon : item.icon, color: col, size: box);
  }
}

/// The rail's line between the role's tabs and the pins.
class _RailRule extends StatelessWidget {
  const _RailRule();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xs),
        child: Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.heroGlassBorder),
      );
}

/// A tab's glyph: where the kit is gradient, the kit line icon the tab names, else the one the design draws for its
/// Material icon (every role's sidebar, rail and phone bar, a pin, a group); else its Material icon.
Widget shellNavIcon(BuildContext context, DashboardItem item, bool on, {required double size, required Color color}) {
  if (context.colors.kit.gradient) {
    final glyph = item.glyph ?? kitLineGlyphForIcon(item.icon) ?? kitLineGlyphForIcon(item.selectedIcon);
    if (glyph != null) return KitLineIcon(glyph, size: size, color: color);
  }
  return Icon(on ? item.selectedIcon : item.icon, size: size, color: color);
}
