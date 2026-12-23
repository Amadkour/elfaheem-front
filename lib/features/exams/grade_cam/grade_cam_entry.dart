// Grade Cam entry points (D-2341): who sees the two entries, and the screen they open. The screen checks the access
// first (students and a switched-off feature get a reason and nothing else), then shows the mode's home: resume the
// unfinished session, start a new one, the past ones. The scanning itself is grade_cam_screens.dart.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'grade_cam_api.dart';
import 'grade_cam_deps.dart';
import 'grade_cam_reader.dart' show gcReaderSupported;
import 'grade_cam_screens.dart';
import 'grade_cam_session.dart';
import 'link/gc_link_api.dart';
import 'link/gc_link_phone.dart';
import 'link/gc_link_web_page.dart';
import 'link/gc_link_web_view.dart';
import 'ui/gc_home.dart';

/// The kill switch (and the per-user access key the super admin can set).
const kGradeCamFeatureKey = 'exam.grade_cam';

/// The route name of the Grade Cam home (the finish page pops back to it).
const kGradeCamHomeRoute = '/gc_home';

enum GcEntryMode { entry, review }

/// Everyone who is signed in and is not a student: teacher, admin, super admin, organization admin / staff, parent.
bool gradeCamAllowedFor(String? role) => role != null && role.isNotEmpty && role != 'student';

String gradeCamEntryTitle(GcEntryMode m) => m == GcEntryMode.entry ? 'gc_entry_enter_grades'.tr : 'gc_entry_review_grades'.tr;

IconData gradeCamEntryIcon(GcEntryMode m) => m == GcEntryMode.entry ? Icons.edit_note_rounded : Icons.fact_check_outlined;

Future<void> openGradeCam(BuildContext context, GcEntryMode mode) =>
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: kGradeCamHomeRoute), builder: (_) => GradeCamEntryScreen(mode: mode)));

String gradeCamDeniedText(String? reason) => switch (reason) {
      'students_not_allowed' => 'gc_entry_this_feature_is_for_teachers'.tr,
      'feature_disabled' => 'gc_entry_this_feature_is_switched_off'.tr,
      _ => 'gc_entry_this_feature_is_not_available'.tr,
    };

class GradeCamEntryScreen extends StatefulWidget {
  const GradeCamEntryScreen({super.key, required this.mode, this.deps});
  final GcEntryMode mode;

  /// Tests hand fakes; the app uses the real ones.
  final GradeCamDeps? deps;

  @override
  State<GradeCamEntryScreen> createState() => _GradeCamEntryScreenState();
}

class _GradeCamEntryScreenState extends State<GradeCamEntryScreen> {
  late final GradeCamDeps _deps = widget.deps ?? GradeCamDeps();
  GcAccessResult? _access;
  List<GcSession>? _sessions;

  /// Sessions linked to the phone that are still open (D-2866): the phone's «جلسة مفتوحة على حاسوبك», the web's
  /// way back to its live sheet.
  List<GcRemoteSession> _linked = const [];

  bool get _linkOffered => _mode == GcMode.entry && !gcLinkSwitchedOff;

  GcMode get _mode => widget.mode == GcEntryMode.entry ? GcMode.entry : GcMode.review;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = _access ?? await _resolveAccess();
    if (!mounted) return;
    if (!a.allowed) {
      setState(() => _access = a);
      return;
    }
    List<GcSession> all = const [];
    try {
      all = await (await _deps.repo()).list();
    } catch (_) {
      // no readable sessions: the home just shows the Start button
    }
    if (!mounted) return;
    setState(() {
      _access = a;
      _sessions = [for (final s in all) if (s.mode == _mode) s];
    });
    unawaited(_loadLinked());
  }

  Future<void> _loadLinked() async {
    final api = _deps.linkApi();
    if (api == null || !_linkOffered) return;
    try {
      final now = DateTime.now().toUtc();
      final open = [
        for (final s in await api.linkedSessions())
          if (gcLinkStillOpen(s, now)) s,
      ];
      if (mounted) setState(() => _linked = open.take(1).toList());
    } catch (_) {
      // an older server, no network: no card, nothing else changes
    }
  }

  Future<void> _openLinked(GcRemoteSession s) async {
    if (kIsWeb) {
      await _go(GcLinkWebPage(clientId: s.clientId, deps: _deps, api: _deps.linkApi()));
    } else {
      await openGcLinkPhone(Navigator.of(context), s.clientId);
      if (mounted) _load();
    }
  }

  /// The server's answer, or - when it cannot be reached - the offline rule: never a student, and only if the last
  /// answer for this user was "allowed" (no earlier answer: allowed with a small note). A real answer is cached.
  Future<GcAccessResult> _resolveAccess() async {
    String? role;
    var userId = '';
    try {
      final u = Provider.of<MyAuthProvider>(context, listen: false).currentUser;
      role = u?.role;
      userId = u == null ? '' : '${u.id}';
    } catch (_) {}
    final r = await _deps.access();
    if (r.offline) return gcAccessWhenOffline(role: role, userId: userId);
    await gcCacheAccess(userId, r);
    return r;
  }

  GcSessionSummary _summary(GcSession s) => GcSessionSummary(
        id: s.id,
        title: s.title.isEmpty ? gradeCamEntryTitle(widget.mode) : s.title,
        mode: s.mode,
        covers: s.total,
        clean: s.clean + s.corrected,
        review: s.needingAttention,
        updatedAt: s.updatedAt,
      );

  Future<void> _go(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _load();
  }

  GcSession? _byId(String id) {
    for (final s in _sessions ?? const <GcSession>[]) {
      if (s.id == id) return s;
    }
    return null;
  }

  void _open(GcSessionSummary x) {
    final s = _byId(x.id);
    if (s == null) return;
    _go(s.finished ? GcCoversPage(session: s, deps: _deps) : GcCameraScreen(session: s, deps: _deps));
  }

  @override
  Widget build(BuildContext context) {
    final a = _access;
    Widget body;
    if (a == null || (a.allowed && _sessions == null)) {
      body = const AppListSkeleton();
    } else if (!a.allowed) {
      body = AppEmpty(icon: Icons.lock_outline_rounded, title: 'gc_entry_not_available'.tr, message: gradeCamDeniedText(a.reason));
    } else {
      final list = _sessions!;
      final unfinished = list.where((s) => !s.finished).firstOrNull;
      final past = [for (final s in list) if (s != unfinished) s].take(20);
      body = Column(children: [
        const SizedBox(height: AppSpace.md), // the first note clears the header (it sat under it)
        if (a.offlineNote)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.md, bottom: AppSpace.xs),
            child: Text(
              'gc_entry_you_are_offline_your_access'.tr,
              key: const ValueKey('gc.home.offlinenote'),
              style: AppType.meta(context).copyWith(color: context.colors.textMedium),
            ),
          ),
        if (kIsWeb)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.md, bottom: AppSpace.xs),
            child: Text(
              'gc_entry_on_the_web_the_session'.tr,
              key: const ValueKey('gc.home.webnote'),
              style: AppType.meta(context).copyWith(color: context.colors.textMedium),
            ),
          ),
        if (!gcReaderSupported)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.md, bottom: AppSpace.xs),
            child: Text(
              'gc_entry_reading_the_marks_automatically_needs'.tr,
              key: const ValueKey('gc.home.readnote'),
              style: AppType.meta(context).copyWith(color: context.colors.textMedium),
            ),
          ),
        if (_linkOffered && (kIsWeb || _linked.isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppWidthBox(
              width: AppWidth.form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final s in _linked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: GcLinkResumeCard(
                      title: s.title.isEmpty ? gradeCamEntryTitle(widget.mode) : s.title,
                      covers: s.covers.isEmpty ? (s.coversCount ?? 0) : s.covers.length,
                      onPhone: !kIsWeb,
                      onOpen: () => _openLinked(s),
                    ),
                  ),
                if (kIsWeb) GcLinkStartCard(onStart: () => _go(GcLinkWebPage(deps: _deps, api: _deps.linkApi()))),
              ]),
            ),
          ),
        Expanded(
          child: GcHomeBody(
            mode: _mode,
            unfinished: unfinished == null ? null : _summary(unfinished),
            past: [for (final s in past) _summary(s)],
            onStart: () => _go(GcSetupPage(mode: _mode, deps: _deps)),
            onResume: _open,
            onOpenPast: _open,
          ),
        ),
      ]);
    }
    return BasePage(
      key: const ValueKey(kGradeCamFeatureKey),
      enableFooterWidget: false,
      appBar: AppHeader(title: gradeCamEntryTitle(widget.mode), actions: const [HelpInfoButton(pageId: 'exams.grade_cam')]),
      child: body,
    );
  }
}
