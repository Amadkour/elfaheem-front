// Grade Cam entry points (D-2341): who sees the two entries, and the screen they open. The screen checks the access
// first (students and a switched-off feature get a reason and nothing else), then shows the mode's home: resume the
// unfinished session, start a new one, the past ones. The scanning itself is grade_cam_screens.dart.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'grade_cam_api.dart';
import 'grade_cam_deps.dart';
import 'grade_cam_reader.dart' show gcReaderSupported;
import 'grade_cam_screens.dart';
import 'grade_cam_session.dart';
import 'ui/gc_home.dart';

/// The kill switch (and the per-user access key the super admin can set).
const kGradeCamFeatureKey = 'exam.grade_cam';

/// The route name of the Grade Cam home (the finish page pops back to it).
const kGradeCamHomeRoute = '/gc_home';

enum GcEntryMode { entry, review }

/// Everyone who is signed in and is not a student: teacher, admin, super admin, organization admin / staff, parent.
bool gradeCamAllowedFor(String? role) => role != null && role.isNotEmpty && role != 'student';

String gradeCamEntryTitle(GcEntryMode m) => m == GcEntryMode.entry ? t('رصد الدرجات', 'Enter grades') : t('مراجعة الدرجات', 'Review grades');

IconData gradeCamEntryIcon(GcEntryMode m) => m == GcEntryMode.entry ? Icons.edit_note_rounded : Icons.fact_check_outlined;

Future<void> openGradeCam(BuildContext context, GcEntryMode mode) =>
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: kGradeCamHomeRoute), builder: (_) => GradeCamEntryScreen(mode: mode)));

String gradeCamDeniedText(String? reason) => switch (reason) {
      'students_not_allowed' => t('هذه الميزة للمعلمين والإداريين فقط.', 'This feature is for teachers and staff only.'),
      'feature_disabled' => t('هذه الميزة متوقفة لحسابك الآن.', 'This feature is switched off for your account.'),
      _ => t('هذه الميزة غير متاحة لحسابك.', 'This feature is not available for your account.'),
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
      body = AppEmpty(icon: Icons.lock_outline_rounded, title: t('غير متاح', 'Not available'), message: gradeCamDeniedText(a.reason));
    } else {
      final list = _sessions!;
      final unfinished = list.where((s) => !s.finished).firstOrNull;
      final past = [for (final s in list) if (s != unfinished) s].take(20);
      body = Column(children: [
        if (a.offlineNote)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Text(
              t('أنت غير متصل: لم نتحقق من صلاحيتك بعد.', 'You are offline: your access has not been checked yet.'),
              key: const ValueKey('gc.home.offlinenote'),
              style: AppType.meta(context).copyWith(color: context.colors.textMedium),
            ),
          ),
        if (kIsWeb)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Text(
              t('على الويب لا تُحفظ الجلسة إذا أُغلقت هذه الصفحة. صدّر ملفك قبل الإغلاق.', 'On the web the session is not kept if this tab is closed. Export your file before closing.'),
              key: const ValueKey('gc.home.webnote'),
              style: AppType.meta(context).copyWith(color: context.colors.textMedium),
            ),
          ),
        if (!gcReaderSupported)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Text(
              t('القراءة التلقائية للدرجات تحتاج تطبيق الهاتف. هنا تُدخل كل غلاف بنفسك.', 'Reading the marks automatically needs the phone app. Here you type each cover yourself.'),
              key: const ValueKey('gc.home.readnote'),
              style: AppType.meta(context).copyWith(color: context.colors.textMedium),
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
      appBar: AppHeader(title: gradeCamEntryTitle(widget.mode)),
      child: body,
    );
  }
}
