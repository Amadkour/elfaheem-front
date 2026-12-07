// lib/features/quran/quran_teacher_hub.dart — the teacher's Quran page (Learning Hub Phase 6, D-1347), opened from
// Profile › "My Quran teaching":
//
//   QuranTeacherHubPage   GET /api/v1/me/quran/teacher-profile (+ /quran/meta, /edu/countries): the card editor
//                         (PUT, kill switch `quran.teacher_apply`), the record sheet over the teacher's quran
//                         programs, and the students of every program → that student's progress
//   QuranHubView          the page with plain values (Tea2Teach quran): students, programs, the green card, the editor
//   QuranCardForm         the editor with plain values (test/ui/quran_layout_test.dart): gender, introduction,
//                         ijazah, goals, session types, country; "Publish" / "Save as draft"
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredCourseForm;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_progress.dart';
import 'package:flutter_education_app/features/quran/quran_record_sheet.dart';
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' show TeacherHubPage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teacherOnboardingOff;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

/// The values the editor sends.
typedef QuranCardDraft = ({
  String gender,
  String bio,
  String ijazah,
  List<String> goals,
  List<String> sessionTypes,
  String? countryCode,
  String riwaya,
  int? yearsExperience,
  bool publish,
});

String quranStatusLabel(String? s) => switch (s) {
      'published' => t('منشورة', 'Published'),
      'pending' => t('بانتظار المراجعة', 'Waiting for review'),
      'draft' => t('مسودة', 'Draft'),
      _ => t('لم تُنشأ بعد', 'Not created yet'),
    };

KitTone? _statusTone(BuildContext context, String? s) => switch (s) {
      'published' => context.colors.kit.ok,
      'pending' => context.colors.kit.warn,
      _ => null,
    };

class QuranTeacherHubPage extends StatefulWidget {
  const QuranTeacherHubPage({super.key, this.api});

  final QuranApi? api;

  @override
  State<QuranTeacherHubPage> createState() => _QuranTeacherHubPageState();
}

class _QuranTeacherHubPageState extends State<QuranTeacherHubPage> {
  late final QuranApi _api = widget.api ?? QuranApi();
  QuranTeacher? _card;
  QuranMeta? _meta;
  List<(String, String)> _countries = const [];

  /// The programs' students: the server's standing rows when it sends them, else each program's list.
  List<QuranStudentStanding>? _students;
  bool _loading = true, _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      QuranOutbox.flush(_api).then((r) {
        if (r.sent > 0) showAppNotice(t('أُرسلت التسجيلات المحفوظة على الجهاز', 'The entries kept on this device were sent'));
        for (final x in r.refused) {
          showAppNotice(x, error: true);
        }
      });
      final card = _api.myCard(), meta = _api.meta(), countries = _api.countries();
      final c = await card, m = await meta, l = await countries;
      if (!mounted) return;
      setState(() {
        _card = c;
        _meta = m;
        _countries = l;
        _loading = false;
      });
      await _loadStudents(c);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = quranErrorText(e);
      });
    }
  }

  Future<void> _loadStudents(QuranTeacher c) async {
    if (c.students.isNotEmpty || c.courses.isEmpty) {
      if (mounted) setState(() => _students = c.students);
      return;
    }
    final lists = await Future.wait([
      for (final p in c.courses)
        _api.courseStudents(p.id).then<List<QuranStudentStanding>?>(
            (l) => [for (final s in l) QuranStudentStanding(id: s.id, name: s.name, imageUrl: s.imageUrl, courseId: p.id)],
            onError: (Object _) => null),
    ]);
    // a list that failed must not read as "no students": the programs' own rows still open it
    if (mounted) setState(() => _students = lists.every((l) => l == null) ? null : [for (final l in lists) ...?l]);
  }

  Future<String?> _save(QuranCardDraft d) async {
    setState(() => _saving = true);
    try {
      final r = await _api.saveCard(
        gender: d.gender,
        bio: d.bio,
        ijazah: d.ijazah,
        goals: d.goals,
        sessionTypes: d.sessionTypes,
        countryCode: d.countryCode,
        riwaya: d.riwaya,
        yearsExperience: d.yearsExperience,
        publish: d.publish,
      );
      if (!mounted) return null;
      setState(() {
        _card = r;
        _saving = false;
      });
      showAppNotice(switch (r.status) {
        'published' => t('نُشرت بطاقتك: يراها الطلاب الآن', 'Your card is published: students can see it now'),
        'pending' => t('أُرسلت بطاقتك للمراجعة', 'Your card was sent for review'),
        _ => t('حُفظت المسودة', 'Draft saved'),
      });
      return null;
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      return quranErrorText(e);
    }
  }

  Future<void> _record() async {
    final m = _meta, c = _card;
    if (m == null || c == null) return;
    await showQuranRecordSheet(context, meta: m, api: _api, courses: c.courses);
  }

  Future<void> _programStudents(QuranCourse p) async {
    if (_meta == null) return;
    final picked = await showAppSheet<QuranStudentRef>(
      context,
      (_) => AppSheetContent(
        title: p.name,
        icon: Icons.groups_rounded,
        children: [_StudentList(load: () => _api.courseStudents(p.id))],
      ),
    );
    if (picked != null && mounted) await _openStudent(picked.id, picked.name);
  }

  Future<void> _openStudent(int id, String name) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/quran/students/$id'),
        builder: (_) => QuranProgressPage.student(studentId: id, name: name, api: _api),
      ));

  /// Opens the course form with the program type preset to a Quran program (D-1343).
  Future<void> _addProgram() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => deferredCourseForm(programKind: 'quran')));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _card;
    if (c == null) {
      return T2HeroPage(
        title: t('تعليم القرآن', 'My Quran teaching'),
        width: AppWidth.wide,
        onRefresh: _load,
        hero: TeaHero(kicker: t('تعليم القرآن', 'Teaching the Quran'), title: t('برامج التحفيظ والتسميع', 'Memorisation and recitation programs')),
        children: [_loading ? const AppListSkeleton(items: 4) : AppCard(child: AppErrorState(message: _error, onRetry: _load))],
      );
    }
    return QuranHubView(
      card: c,
      meta: _meta,
      students: _students,
      onRefresh: _load,
      onRecord: c.courses.isNotEmpty && _meta != null ? _record : null,
      onAddProgram: _addProgram,
      onProgram: _programStudents,
      onStudent: _openStudent,
      // one teacher identity (D-1665): with the teacher profile on, the name, photo, documents and the review live there
      onTeacherProfile:
          teacherOnboardingOff() ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TeacherHubPage())),
      form: QuranCardForm(initial: c, countries: _countries, saving: _saving, locked: quranTeacherApplyOff(), onSave: _save),
    );
  }
}

/// The page (Tea2Teach quran), plain values.
class QuranHubView extends StatefulWidget {
  const QuranHubView({
    super.key,
    required this.card,
    required this.form,
    required this.onAddProgram,
    required this.onProgram,
    required this.onStudent,
    this.meta,
    this.students,
    this.onRecord,
    this.onRefresh,
    this.onTeacherProfile,
  });

  final QuranTeacher card;
  final Widget form;
  final QuranMeta? meta;

  /// null = not loaded: the card and its figure stay away.
  final List<QuranStudentStanding>? students;
  final VoidCallback onAddProgram;
  final VoidCallback? onRecord, onTeacherProfile;
  final Future<void> Function()? onRefresh;
  final ValueChanged<QuranCourse> onProgram;
  final void Function(int id, String name) onStudent;

  @override
  State<QuranHubView> createState() => _QuranHubViewState();
}

class _QuranHubViewState extends State<QuranHubView> {
  int? _course;
  bool _all = false;

  /// The rows before "show all".
  static const int _first = 8;

  String? _courseName(int? id) => widget.card.courses.where((p) => p.id == id).firstOrNull?.name;

  Widget _studentsCard(BuildContext context, List<QuranStudentStanding> all) {
    final courses = widget.card.courses;
    final rows = [for (final s in all) if (_course == null || s.courseId == _course) s];
    final shown = _all ? rows : rows.take(_first).toList();
    final chips = courses.length < 2
        ? null
        : Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChoiceChip(key: const ValueKey('quran.hub.filter.all'), label: t('الكل', 'All'), selected: _course == null, onTap: () => setState(() => _course = null)),
            for (final p in courses)
              AppChoiceChip(
                  key: ValueKey('quran.hub.filter.${p.id}'), label: p.name, selected: _course == p.id, onTap: () => setState(() => _course = p.id)),
          ]);
    final title = Semantics(header: true, child: Text(t('الطلاب وتقدّمهم', 'Students and their progress'), style: AppType.section(context)));
    return AppCard(
      key: const ValueKey('quran.hub.students'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (chips != null && teaWide(context))
          Row(children: [Expanded(child: title), AppSpace.gapSm, Flexible(flex: 2, child: Align(alignment: AlignmentDirectional.centerEnd, child: chips))])
        else ...[
          title,
          if (chips != null) ...[AppSpace.gapSm, chips],
        ],
        AppSpace.gapXs,
        if (rows.isEmpty) AppEmpty(icon: Icons.groups_rounded, title: t('لا طلاب هنا بعد', 'No students here yet')),
        for (final (i, s) in shown.indexed)
          _StudentRow(
              student: s, program: _courseName(s.courseId), meta: widget.meta, last: i == shown.length - 1, onTap: () => widget.onStudent(s.id, s.name)),
        if (rows.length > shown.length)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeaLink(key: const ValueKey('quran.hub.students.all'), t('كل الطلاب (${appNumber(rows.length)})', 'All students (${rows.length})'),
                onTap: () => setState(() => _all = true)),
          ),
      ]),
    );
  }

  Widget _programs(BuildContext context) {
    final c = context.colors;
    final courses = widget.card.courses;
    int? count(int id) => widget.students?.where((s) => s.courseId == id).length;
    return AppCard(
      title: t('برامجي', 'My programs'),
      child: courses.isEmpty
          ? AppEmpty(
              icon: Icons.event_note_rounded,
              title: t('لا برامج قرآن منشورة بعد', 'No published Quran programs yet'),
              message: t('أضف برنامج قرآن: هو دورة نوعها "برنامج تحفيظ قرآن"، وبعد نشره يظهر هنا مع طلابه.',
                  'Add a Quran program: a course of the type "Quran program". Once published it shows here with its students.'),
              actionLabel: t('أضف برنامج قرآن', 'Add a Quran program'),
              onAction: widget.onAddProgram,
            )
          : TeaGrid(min: 260, children: [
              for (final (i, p) in courses.indexed)
                Material(
                  key: ValueKey('quran.hub.program.${p.id}'),
                  color: c.cardBg,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => widget.onProgram(p),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Row(children: [
                        TeaGlyph(icon: Icons.menu_book_outlined, tone: i.isEven ? c.kit.ok : c.kit.warn),
                        AppSpace.gapSm,
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                            Text(
                                [
                                  if (count(p.id) != null) _studentsText(count(p.id)!),
                                  ?switch (p.deliveryMode) {
                                    'online' => t('عن بُعد', 'Online'),
                                    'in_person' => t('حضوري', 'In person'),
                                    'both' => t('حضوري وعن بُعد', 'In person and online'),
                                    _ => null,
                                  },
                                ].join(t('، ', ', ')),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.meta(context)),
                            if (teaTight(context)) TeaTag(t('منشور', 'Published'), tone: c.kit.ok),
                          ]),
                        ),
                        if (!teaTight(context)) ...[AppSpace.gapXs, TeaTag(t('منشور', 'Published'), tone: c.kit.ok)],
                      ]),
                    ),
                  ),
                ),
            ]),
    );
  }

  static String _studentsText(int n) =>
      n == 0 ? t('لا طلاب بعد', 'No students yet') : appDigits(countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students'));

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final students = widget.students;
    final people = students == null ? null : {for (final s in students) s.id}.length;
    final add = TeaGlass(key: const ValueKey('quran.hub.add_program'), label: t('أضف برنامج قرآن', 'Add a Quran program'), icon: Icons.add_rounded, onTap: widget.onAddProgram);
    return T2HeroPage(
      title: t('تعليم القرآن', 'My Quran teaching'),
      width: AppWidth.wide,
      onRefresh: widget.onRefresh,
      hero: TeaHero(
        kicker: t('تعليم القرآن', 'Teaching the Quran'),
        title: t('برامج التحفيظ والتسميع', 'Memorisation and recitation programs'),
        subtitle: t('بطاقتك معلمًا للقرآن، وبرامجك، وتقدّم طلابك في الحفظ.', 'Your card as a Quran teacher, your programs and your students\' progress.'),
        primary: widget.onRecord == null
            ? null
            : AppButton.hot(
                key: const ValueKey('quran.hub.record'), label: t('سجّل تسميعًا', 'Log a recitation'), icon: Icons.mic_none_rounded, onPressed: widget.onRecord),
        ghosts: [add],
        phoneGhosts: true,
        stats: card.courses.isEmpty
            ? const []
            : [
                if (people != null) (value: appNumber(people), label: t('طالب', 'Students')),
                (value: appNumber(card.courses.length), label: t('برامج', 'Programs')),
                if (card.recitationsWeek != null) (value: appNumber(card.recitationsWeek!), label: t('تسميع آخر ٧ أيام', 'Recitations in 7 days')),
                if (card.juzDone != null) (value: appNumber(card.juzDone!), label: t('أجزاء ختمها طلابك', 'Juz your students finished')),
              ],
      ),
      children: [
        TeaSplit(main: [
          if (students != null && card.courses.isNotEmpty) _studentsCard(context, students),
          _programs(context),
        ], aside: [
          QuranGreenCard(card: card),
          widget.form,
          if (widget.onTeacherProfile != null)
            AppActionCard(
              key: const ValueKey('quran.hub.teacher_profile'),
              icon: Icons.co_present_rounded,
              title: t('ملفي معلمًا وباقاتي', 'My teacher profile and packages'),
              subtitle: t('وثّق مؤهلاتك وافتح باقات بمقاعد وسعر', 'Prove your qualifications and open packages with seats and a price'),
              onTap: widget.onTeacherProfile!,
            ),
        ]),
      ],
    );
  }
}

/// A student's line: the face, the program, where he reached, the last grade and day.
class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.student, required this.program, required this.meta, required this.last, required this.onTap});
  final QuranStudentStanding student;
  final String? program;
  final QuranMeta? meta;
  final bool last;
  final VoidCallback onTap;

  static const double _nameWidth = 170;

  static KitTone _gradeTone(BuildContext context, int g) {
    final kit = context.colors.kit;
    return switch (g) { 5 => kit.ok, 4 => kit.primaryTone, 3 || 2 => kit.warn, _ => kit.error };
  }

  static String _day(DateTime d) {
    final a = AppTime.toZone(d), n = AppTime.toZone(AppTime.now());
    final days = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
    return switch (days) { 0 => t('اليوم', 'Today'), 1 => t('أمس', 'Yesterday'), _ => AppTime.date(d, pattern: 'd MMM') };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = student;
    final from = s.fromSurah == null ? null : meta?.surah(s.fromSurah!)?.name, to = s.toSurah == null ? null : meta?.surah(s.toSurah!)?.name;
    final where = [?from, if (to != from) ?to].join(t(' إلى ', ' to '));
    final known = s.percent != null;
    final head = Row(children: [
      TeaFace(name: s.name, url: s.imageUrl),
      AppSpace.gapSm,
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
          if ((program ?? '').isNotEmpty) Text(program!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      ),
      if (!known) Icon(Icons.chevron_right_rounded, color: c.textLight),
    ]);
    final grade = s.grade == null ? null : TeaTag(quranGradeLabel(s.grade!), tone: _gradeTone(context, s.grade!));
    final day = s.lastAt == null ? null : Text(_day(s.lastAt!), style: AppType.meta(context));
    final standing = !known
        ? null
        : Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark))),
                  AppSpace.gapXs,
                  Text(appPercent(s.percent!), style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: AppSpace.xxs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  child: LinearProgressIndicator(value: s.percent! / 100, minHeight: AppSpace.xs, color: c.kit.ok.color, backgroundColor: c.kit.track),
                ),
                if (teaTight(context)) ...[
                  const SizedBox(height: AppSpace.xxs),
                  Wrap(spacing: AppSpace.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [?grade, ?day]),
                ],
              ]),
            ),
            if (!teaTight(context)) ...[
              if (grade != null) ...[AppSpace.gapSm, grade],
              if (day != null) ...[AppSpace.gapSm, day],
            ],
          ]);
    return InkWell(
      key: ValueKey('quran.hub.student.${s.id}.${s.courseId ?? 0}'),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.strong))),
        child: LayoutBuilder(
          builder: (context, box) => standing == null
              ? head
              : box.maxWidth >= 520
                  ? Row(children: [SizedBox(width: _nameWidth, child: head), AppSpace.gapMd, Expanded(child: standing)])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, AppSpace.gapSm, standing]),
        ),
      ),
    );
  }
}

/// The card students see, on the Quran's green with its rays.
class QuranGreenCard extends StatelessWidget {
  const QuranGreenCard({super.key, required this.card});
  final QuranTeacher card;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = c.kit.ok.color;
    final pills = [if ((card.riwaya ?? '').isNotEmpty) card.riwaya!, for (final g in card.goals) quranGoalLabel(g)];
    final bio = card.bio.trim().isNotEmpty ? card.bio.trim() : (card.ijazah ?? '').trim();
    return Container(
      key: const ValueKey('quran.hub.card'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: teaGlow(a),
        gradient: LinearGradient(
            begin: AlignmentDirectional.topEnd, end: AlignmentDirectional.bottomStart, colors: [Color.lerp(a, AppAreaScope.of(context).heroEnd, .45)!, a]),
      ),
      child: CustomPaint(
        painter: _RaysPainter(c.onHero.withValues(alpha: .05), Directionality.of(context)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(t('بطاقتي معلمًا للقرآن', 'My card as a Quran teacher'), style: AppType.kicker(context).copyWith(color: c.kit.accent(AppAccent.sun).tint)),
            AppSpace.gapXs,
            Text(card.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            if (bio.isNotEmpty) ...[
              AppSpace.gapXs,
              Text(bio, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.onHeroMuted, height: 1.7)),
            ],
            if (pills.isNotEmpty) ...[
              AppSpace.gapSm,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final p in pills)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.hair),
                    decoration: BoxDecoration(color: c.onHero.withValues(alpha: .18), borderRadius: BorderRadius.circular(AppRadius.chip)),
                    child: Text(p, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Soft rays from the card's top start corner.
class _RaysPainter extends CustomPainter {
  const _RaysPainter(this.color, this.dir);
  final Color color;
  final TextDirection dir;

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = dir == TextDirection.rtl;
    final o = Offset(rtl ? size.width * .86 : size.width * .14, size.height * .08);
    final r = size.longestSide * 1.4;
    final paint = Paint()..color = color;
    const rays = 14;
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * math.pi / rays, b = a + math.pi / rays;
      canvas.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx + r * math.cos(a), o.dy + r * math.sin(a))
            ..lineTo(o.dx + r * math.cos(b), o.dy + r * math.sin(b))
            ..close(),
          paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.color != color || old.dir != dir;
}

class _StudentList extends StatefulWidget {
  const _StudentList({required this.load});

  final Future<List<QuranStudentRef>> Function() load;

  @override
  State<_StudentList> createState() => _StudentListState();
}

class _StudentListState extends State<_StudentList> {
  late final Future<List<QuranStudentRef>> _f = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<QuranStudentRef>>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
          if (s.hasError) return AppErrorState(message: quranErrorText(s.error!));
          final l = s.data ?? const [];
          if (l.isEmpty) {
            return AppEmpty(icon: Icons.groups_rounded, title: t('لا طلاب في هذا البرنامج بعد', 'No students in this program yet'));
          }
          return Column(mainAxisSize: MainAxisSize.min, children: [
            for (final st in l)
              ListTile(
                key: ValueKey('quran.hub.student.${st.id}'),
                minTileHeight: AppTouch.min,
                leading: AppAvatar(name: st.name, url: st.imageUrl, size: AppTouch.min - AppSpace.xs),
                title: Text(st.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).pop(st),
              ),
          ]);
        },
      );
}

class QuranCardForm extends StatefulWidget {
  const QuranCardForm({
    super.key,
    required this.initial,
    required this.onSave,
    this.countries = const [],
    this.saving = false,
    this.locked = false,
  });

  final QuranTeacher initial;

  /// null = saved; else the refusal's text.
  final Future<String?> Function(QuranCardDraft draft) onSave;
  final List<(String, String)> countries;
  final bool saving;

  /// `quran.teacher_apply` is off: the card shows, the editor is read only.
  final bool locked;

  @override
  State<QuranCardForm> createState() => _QuranCardFormState();
}

class _QuranCardFormState extends State<QuranCardForm> {
  late String? _gender = widget.initial.gender;
  late final _bio = TextEditingController(text: widget.initial.bio);
  late final _ijazah = TextEditingController(text: widget.initial.ijazah ?? '');
  late final _riwaya = TextEditingController(text: widget.initial.riwaya ?? '');
  late final _years = TextEditingController(text: widget.initial.yearsExperience == null ? '' : '${widget.initial.yearsExperience}');
  late Set<String> _goals = {...widget.initial.goals};
  late Set<String> _sessions = {...widget.initial.sessionTypes};
  late String? _country = widget.initial.countryCode;
  String? _error;

  /// The fields under the design's three: open for a card that has no gender yet.
  late bool _more = widget.initial.gender == null;

  @override
  void dispose() {
    _bio.dispose();
    _ijazah.dispose();
    _riwaya.dispose();
    _years.dispose();
    super.dispose();
  }

  Future<void> _save(bool publish) async {
    if (_gender == null) {
      setState(() {
        _more = true;
        _error = t('اختر: معلم أم معلمة', 'Choose: male or female teacher');
      });
      return;
    }
    if (publish && (_goals.isEmpty || _sessions.isEmpty)) {
      setState(() => _error = t('اختر هدفاً واحداً ونوع جلسة واحداً على الأقل قبل النشر',
          'Choose at least one goal and one session type before publishing'));
      return;
    }
    setState(() => _error = null);
    final r = await widget.onSave((
      gender: _gender!,
      bio: _bio.text.trim(),
      ijazah: _ijazah.text.trim(),
      goals: [for (final g in quranGoals) if (_goals.contains(g)) g],
      sessionTypes: [for (final s in quranSessionTypes) if (_sessions.contains(s)) s],
      countryCode: _country,
      riwaya: _riwaya.text.trim(),
      yearsExperience: int.tryParse(_years.text.trim()),
      publish: publish,
    ));
    if (mounted && r != null) setState(() => _error = r);
  }

  Widget _chips(String title, List<String> values, bool Function(String) on, String Function(String) label, void Function(String) toggle) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppFieldLabel(title),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final v in values)
            AppChoiceChip(
              key: ValueKey('quran.card.$v'),
              label: label(v),
              selected: on(v),
              onTap: widget.locked ? () {} : () => setState(() => toggle(v)),
            ),
        ]),
        const SizedBox(height: AppSpace.md),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final card = widget.initial;
    final countries = [
      ...widget.countries,
      if (_country != null && !widget.countries.any((e) => e.$1 == _country)) (_country!, _country!),
    ];
    Widget box(Widget child) => Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: child);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          Semantics(header: true, child: Text(t('تعديل البطاقة', 'Edit the card'), style: AppType.section(context))),
          TeaTag(quranStatusLabel(card.status), tone: _statusTone(context, card.status)),
        ]),
        if (card.verified) ...[
          AppSpace.gapXs,
          Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: t('موثّق من المنصة', 'Verified by the platform'), tone: AppTone.success, icon: Icons.verified_rounded, dense: true)),
        ],
        if (widget.locked) ...[
          AppSpace.gapSm,
          AppBanner(icon: Icons.lock_outline_rounded, color: c.warning, text: t('تعديل البطاقة متوقف حاليًا من إدارة المنصة', 'Editing the card is switched off by the platform right now')),
        ],
        AppSpace.gapSm,
        box(AppField(
          controller: _ijazah,
          label: t('الإجازة (اختياري)', 'Ijazah (optional)'),
          hint: t('مثال: إجازة برواية حفص عن عاصم', 'e.g. an ijazah in the Hafs narration'),
          maxLength: 300,
          enabled: !widget.locked,
        )),
        _chips(t('أنواع الحصص', 'Class types'), quranSessionTypes, _sessions.contains, quranSessionLabel,
            (v) => _sessions = _sessions.contains(v) ? ({..._sessions}..remove(v)) : {..._sessions, v}),
        _chips(t('الأهداف', 'Goals'), quranGoals, _goals.contains, quranGoalLabel,
            (v) => _goals = _goals.contains(v) ? ({..._goals}..remove(v)) : {..._goals, v}),
        if (!_more)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeaLink(key: const ValueKey('quran.card.more'), t('النبذة والرواية والخبرة والدولة', 'Introduction, narration, experience and country'),
                onTap: () => setState(() => _more = true)),
          )
        else ...[
          _chips(t('أنا', 'I am'), quranGenders, (v) => _gender == v, quranGenderLabel, (v) => _gender = v),
          box(AppDropdown<String>(
            key: const ValueKey('quran.card.country'),
            decoration: InputDecoration(labelText: t('الدولة', 'Country')),
            enabled: !widget.locked,
            value: _country ?? '',
            items: [
              DropdownMenuItem(value: '', child: Text(t('غير محددة', 'Not set'), overflow: TextOverflow.ellipsis)),
              for (final e in countries) DropdownMenuItem(value: e.$1, child: Text(e.$2, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _country = (v ?? '').isEmpty ? null : v),
          )),
          // v9: shown on the card ("حفص عن عاصم، 11 سنة تدريس"); both optional
          box(AppField(
            key: const ValueKey('quran.card.riwaya'),
            controller: _riwaya,
            label: 'v9_q_riwaya'.tr,
            hint: 'v9_q_riwaya_hint'.tr,
            maxLength: 80,
            enabled: !widget.locked,
          )),
          box(AppNumberField(
            key: const ValueKey('quran.card.years'),
            controller: _years,
            label: 'v9_q_years'.tr,
            min: 0,
            max: 70,
            enabled: !widget.locked,
          )),
          box(AppField(
            controller: _bio,
            label: t('نبذة عنك', 'About you'),
            hint: t('خبرتك وطريقتك في التحفيظ', 'Your experience and how you teach'),
            maxLines: 5,
            maxLength: 4000,
            enabled: !widget.locked,
          )),
        ],
        if (card.verified)
          Text(
            key: const ValueKey('quran.card.reverify'),
            t('تغيير الجنس أو الإجازة يحتاج إلى توثيق جديد من المنصة.', 'Changing the gender or the ijazah needs a new verification by the platform.'),
            style: AppType.meta(context),
          )
        else
          Text(t('يراها الطلاب في تبويب القرآن بعد النشر.', 'Students see it in the Quran tab once published.'), style: AppType.meta(context)),
        if (_error != null) ...[
          AppSpace.gapSm,
          AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!),
        ],
        AppSpace.gapMd,
        Row(children: [
          Expanded(
            child: AppButton.primary(
              key: const ValueKey('quran.card.publish'),
              label: t('نشر البطاقة', 'Publish the card'),
              size: AppButtonSize.sm,
              expand: true,
              busy: widget.saving,
              onPressed: widget.locked || widget.saving ? null : () => _save(true),
            ),
          ),
          AppSpace.gapXs,
          Expanded(
            child: AppButton.secondary(
              key: const ValueKey('quran.card.draft'),
              label: t('حفظ كمسودة', 'Save as draft'),
              size: AppButtonSize.sm,
              expand: true,
              onPressed: widget.locked || widget.saving ? null : () => _save(false),
            ),
          ),
        ]),
      ]),
    );
  }
}
