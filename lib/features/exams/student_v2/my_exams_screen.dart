// My exams (S01): the student shell's Exams tab, every exam of every course in one list.
//
// Data: `GET /api/v1/exam/student/exams/all`, and for a member of an organization its exam timetable
// `GET /api/v1/org/public/me/exams` (rooms; exams without an online one): at most two requests. Course and teacher
// names come from the enrollments the home already loaded, never a request of their own. No connection: the exams kept
// on this phone, above the list when one is already loaded. Sittings waiting to be sent are listed first.
library;

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/boot_splash.dart' show SplashState;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_core.dart' show OfflineStage;
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart' show OfflineExamsList, openOfflineExam;
import 'package:flutter_education_app/features/exams/offline/offline_exam_service.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/home/student/stu_learn_switch.dart' show StuPhoneTools;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import 'stu_exam_cards.dart' show StuCourse;
import 'stu_exam_open.dart';
import 'stu_exams_logic.dart';
import 'stu_exams_view.dart';

/// The names of [courses] by id, in the open language.
Map<int, StuCourse> stuCourseNames(Iterable<CourseModel> courses) => {
      for (final c in courses)
        asInt(c.id): (
          title: (AppConfig.lang == 'ar' ? c.titleAr ?? c.titleEn : c.titleEn ?? c.titleAr) ?? '',
          teacher: c.teacher?.name ?? '',
        ),
    };

class MyExamsScreen extends StatefulWidget {
  const MyExamsScreen({super.key});

  @override
  State<MyExamsScreen> createState() => _MyExamsScreenState();
}

class _MyExamsScreenState extends State<MyExamsScreen> {
  final _api = ExamWsApi();
  List<StuExam>? _exams;
  List<StuWaiting> _waiting = const [];
  final Set<int> _saved = {};
  EngineResult? _failed;
  DateTime? _loadedAt;

  // the clock of "closes in 22 minutes" moves each minute; the list is asked again every five, and on an exam notice
  late final EventOrPoll _watch = EventOrPoll(
    names: const {LiveEvents.examNotice, LiveEvents.connectivity},
    every: const Duration(minutes: 1),
    fallbackEvery: const Duration(minutes: 1),
    onEvent: (_) => _loadedAt = null,
    poll: () async {
      if (!mounted) return;
      final at = _loadedAt;
      if (at == null || DateTime.now().difference(at) >= const Duration(minutes: 5) || _justOpened(at)) return _load();
      setState(() {});
    },
  );

  /// An exam's opening time came since the list was read: its Start button is the server's to give.
  bool _justOpened(DateTime loadedAt) {
    final now = AppTime.now();
    return (_exams ?? const <StuExam>[]).any((e) {
      final at = e.notOpen ? e.opensAt(now) : null;
      return at != null && !at.isAfter(now) && at.isAfter(loadedAt);
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
    _watch.start();
  }

  @override
  void dispose() {
    _watch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _loadedAt = DateTime.now();
    final both = await Future.wait([_api.studentExamsAll(), _timetable()]);
    if (!mounted) return;
    final r = both[0] as EngineResult;
    setState(() {
      if (r.ok) {
        _failed = null;
        _exams = mergeStuExams(StudentExamsAll.fromJson(r.map).items, both[1] as List<ExamSlot>);
      } else {
        _failed = r; // a list already on screen stays
      }
    });
    if (!offlineExamsSupported) return;
    unawaited(_readWaiting());
    if (r.ok) unawaited(_warm());
  }

  /// The organization's exam timetable, for a member only; a failure leaves the list without rooms.
  Future<List<ExamSlot>> _timetable() async {
    if (!AppModeController.instance.available) return const [];
    try {
      return ExamSlot.parse(await ApiClient().get('/api/v1/org/public/me/exams'));
    } catch (_) {
      return const [];
    }
  }

  /// The sittings of this phone that are not with the server yet.
  Future<void> _readWaiting() async {
    final store = OfflineExamStore.instance;
    final sid = await offlineStudentId();
    final out = <StuWaiting>[];
    for (final s in await store.sittings()) {
      if (s.studentId != sid || (s.stage != OfflineStage.inProgress && s.stage != OfflineStage.waitingToSync)) continue;
      final p = await store.package(s.examId, s.n);
      out.add((examId: s.examId, title: p?.title ?? '', finished: s.stage == OfflineStage.waitingToSync));
    }
    if (mounted) setState(() => _waiting = out);
  }

  /// Online: keep the encrypted copy (and its key once it opens) of every offline-enabled exam on the phone.
  Future<void> _warm() async {
    final offline = [for (final e in _exams ?? const <StuExam>[]) if (e.offline) e];
    if (offline.isEmpty) return;
    await OfflineExamSync.instance.warmOnce();
    for (final e in offline) {
      final p = await OfflineExamSync.instance.warmExam(e.raw!);
      if (p != null && mounted) setState(() => _saved.add(p.examId));
    }
  }

  Future<void> _download(StuExam e) async {
    final p = await OfflineExamSync.instance.warmExam(e.raw!);
    if (!mounted) return;
    if (p == null) {
      showAppNotice(xw('xw_p8_download_failed'), error: true);
      return;
    }
    setState(() => _saved.add(p.examId));
  }

  Future<void> _open(StuExam e, {bool result = false}) async {
    if (e.raw == null) return;
    if (await openStudentExamItem(context, e.raw!, result: result) && mounted) await _load();
  }

  Future<void> _check(StuExam e) async {
    if (await checkStudentDevice(context, examId: e.id, brief: e.brief) && mounted) await _load();
  }

  Future<void> _openWaiting(StuWaiting w) async {
    final p = await OfflineExamStore.instance.latestPackage(w.examId);
    if (p == null || !mounted) return;
    await openOfflineExam(context, p);
    if (mounted) await _load();
  }

  Widget _body(BuildContext context) {
    final exams = _exams;
    if (exams == null) {
      final f = _failed;
      if (f == null) return const AppListSkeleton(items: 4);
      if (f.status == 0 && offlineExamsSupported) return const OfflineExamsList(shrinkWrap: true);
      return AppErrorState(message: f.unavailable ? xw('xw_p8_unavailable') : engineFailText(f), onRetry: _load);
    }
    final list = StuExamsView(
      exams: exams,
      now: AppTime.now(),
      courses: stuCourseNames([...context.watch<HomeProvider>().myCourses, ...context.watch<MyCoursesProvider>().allCourses]),
      waiting: _waiting,
      saved: _saved,
      onOpen: _open,
      onResult: (e) => _open(e, result: true),
      onCheck: _check,
      onDownload: offlineExamsSupported ? _download : null,
      onWaiting: _openWaiting,
    );
    if (_failed?.status != 0 || !offlineExamsSupported) return list;
    // the connection went after the list was read: what is kept on the phone comes first
    return Column(key: const ValueKey('stu.exams.offline'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppBanner(icon: Icons.wifi_off_rounded, text: xw('xw_fix_offline_now')),
      AppSpace.gapMd,
      const OfflineExamsList(shrinkWrap: true),
      AppSpace.gapLg,
      list,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final name = SplashState.firstName(context.read<MyAuthProvider>().currentUser?.name ?? '');
    // every student tab opens on the home's hero (D-2860): the kicker and the sentence of the day, the refresh at the
    // end of its title row; the bar above wears its colour
    final hero = StuExamsHero(
      exams: _exams,
      now: AppTime.now(),
      kicker: name.isEmpty ? xw('xw_p8_kicker_plain') : xwFill('xw_p8_kicker', {'name': name}),
      headAction: AppRefreshAction(onRefresh: _load, color: refreshInk(context, onHero: true)),
    );
    return AppAreaScope(
      area: AppArea.exam,
      child: BasePage(
        // a wide page: the shell's bar holds the title
        appBar: wide ? null : ScreenAppBar(title: xw('xw_p8_title'), showBack: false, actions: const [StuPhoneTools()]),
        child: SafeArea(
          child: AppRefresh(
            onRefresh: _load,
            child: LayoutBuilder(
              builder: (context, box) {
                final side = AppSpace.gutter(box.maxWidth);
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: AppSpace.xl),
                  children: [
                    hero,
                    Padding(
                      padding: EdgeInsets.fromLTRB(side, wide ? AppSpace.lg : AppSpace.md, side, 0),
                      child: AppWidthBox(width: AppWidth.content, gutters: false, child: _body(context)),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
