// lib/features/quran/quran_teacher_page.dart — one Quran teacher's card (Learning Hub Phase 6, D-1347):
// GET /api/v1/quran/teachers/{id}. Their programs ARE courses: "Book" opens the course page (AppNavigator.openCourse
// → CourseLinkLoader), whose existing enrol / checkout books it; no payment code here. A refusal there (403
// `quran_gender_rule`, `quran_teacher_unverified`) is drawn by apiErrorText.
//
//   QuranTeacherPage   loads the card (the list's copy shows at once)
//   QuranTeacherView   plain values (test/ui/quran_layout_test.dart)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuFramed, StuTwoColumns;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show TeacherProfilePage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teacherDiscoveryOff;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packagesText, teacherInitialName;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packageDayLabel;

/// One teacher identity (D-1664): a Quran teacher's Learning Hub v2 packages are shown and linked from the Quran
/// card and page while teacher discovery is on and some are published.
bool quranShowsPackages(QuranTeacher t) => t.packagesCount > 0 && !teacherDiscoveryOff();

class QuranTeacherPage extends StatefulWidget {
  const QuranTeacherPage({super.key, required this.teacherId, this.initial, this.api});

  final int teacherId;
  final QuranTeacher? initial;
  final QuranApi? api;

  @override
  State<QuranTeacherPage> createState() => _QuranTeacherPageState();
}

class _QuranTeacherPageState extends State<QuranTeacherPage> {
  late final QuranApi _api = widget.api ?? QuranApi();
  late QuranTeacher? _teacher = widget.initial;
  bool _loading = true;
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
      final r = await _api.teacher(widget.teacherId);
      if (!mounted) return;
      setState(() {
        _teacher = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_teacher == null) {
          _error = quranErrorText(e);
        } else {
          showAppNotice(quranErrorText(e), error: true);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = _teacher;
    return SdArea(area: AppArea.quran, child: BasePage(
      width: AppWidth.wide,
      appBar: ScreenAppBar(title: t('ملف المعلم', 'Teacher profile'), onRefresh: _load),
      child: SafeArea(
        child: tr == null
            ? (_loading ? const AppListSkeleton(items: 4) : AppErrorState(message: _error, onRetry: _load))
            : QuranTeacherView(
                teacher: tr,
                // the single card carries no `gender_ok`: the list's answer stands
                genderOk: widget.initial?.genderOk ?? tr.genderOk,
                onBook: (c) => AppNavigator.openCourse(c.id),
                onPackages: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  settings: RouteSettings(name: '/teachers/${tr.userId}'),
                  builder: (_) => TeacherProfilePage(teacherId: tr.userId),
                )),
                onRefresh: _load,
              ),
      ),
    ));
  }
}

class QuranTeacherView extends StatelessWidget {
  const QuranTeacherView({super.key, required this.teacher, this.genderOk, this.onBook, this.onPackages, this.onRefresh});

  final QuranTeacher teacher;
  final bool? genderOk;
  final ValueChanged<QuranCourse>? onBook;

  /// Opens the teacher's profile with the packages (D-1664).
  final VoidCallback? onPackages;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tr = teacher;
    final blocked = genderOk == false;
    // Stu2Quran `screen=teacher`: the teacher on the calm Quran hero, the rest in one card riding up over it
    final hero = AppHero(
      aboveTitle: tr.verified || (tr.ijazah ?? '').isNotEmpty
          ? Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xxs),
              child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
                if (tr.verified) AppStatusBadge(label: 's7q_verified'.tr, icon: Icons.verified_user_outlined, tone: AppTone.success, dense: true),
                if ((tr.ijazah ?? '').isNotEmpty) AppStatusBadge(label: tr.ijazah!, accent: AppAccent.sun, dense: true),
              ]),
            )
          : null,
      title: tr.name,
      subtitle: MediaQuery.sizeOf(context).width < Breakpoints.mobile ? null : quranGenderLabel(tr.gender),
      leading: AppAvatar(name: teacherInitialName(tr.name), url: tr.avatarUrl, size: AppHero.leadingSize(false)),
      icon: Icons.menu_book_outlined,
      stats: [
        if ((tr.yearsExperience ?? 0) > 0) AppHeroStat(value: appNumber(tr.yearsExperience!), label: 'w3_years'.tr),
        if (tr.studentsCount != null) AppHeroStat(value: appNumber(tr.studentsCount!), label: 'w3_students'.tr),
        if (tr.rating != null && tr.reviewsCount > 0) AppHeroStat(value: appNumber(tr.rating!, decimals: 1), label: 'w3_rating'.tr),
        if (tr.courses.isNotEmpty) AppHeroStat(value: appNumber(tr.courses.length), label: 'w3_programs'.tr),
      ],
    );
    final next = tr.nextFree;
    final programs = AppCard(
      title: t('البرامج', 'Programs'),
      action: tr.courses.isEmpty
          ? null
          : Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                  countText(tr.courses.length,
                      ar1: 'برنامج واحد', ar2: 'برنامجان', arFew: '${appNumber(tr.courses.length)} برامج', arMany: '${appNumber(tr.courses.length)} برنامجاً',
                      en1: '1 program', en: '${tr.courses.length} programs'),
                  style: AppType.meta(context))),
      child: tr.courses.isEmpty
          ? AppEmpty(
              icon: Icons.event_busy_rounded,
              title: t('لا برامج متاحة الآن', 'No programs open now'),
              message: t('عد لاحقاً، فالمعلم يفتح برامج جديدة.', 'Come back later: the teacher opens new programs.'),
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (next != null) ...[
                AppInfoRow(
                    Icons.event_available_outlined,
                    tr.nextFreeIsDay
                        ? '${'w3_starts'.tr}: ${packageDayLabel(next)}'
                        : '${'w3_next_free'.tr}: ${AppTime.date(next, pattern: 'EEEE')} ${AppTime.time(next)}'),
                AppSpace.gapXs,
              ],
              for (final (i, p) in tr.courses.indexed) ...[
                if (i > 0) AppSpace.gapSm,
                _ProgramRow(course: p, first: i == 0, blocked: blocked, onBook: onBook == null ? null : () => onBook!(p)),
              ],
            ]),
    );
    final about = AppCard(
      title: t('نبذة', 'About'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr.bio.trim().isNotEmpty ? tr.bio : t('لم يكتب المعلم نبذة بعد.', 'The teacher has not written an introduction yet.'),
            style: AppType.body(context).copyWith(color: tr.bio.trim().isNotEmpty ? c.textDark : c.textMedium, height: 1.8)),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final g in tr.goals) AppStatusBadge(label: quranGoalLabel(g), tone: AppTone.success, dense: true),
          for (final s in tr.sessionTypes) AppStatusBadge(label: quranSessionLabel(s), tone: AppTone.neutral, dense: true),
        ]),
      ]),
    );
    // the ijazah and its riwaya, as far as the server knows them
    final ijazah = (tr.ijazah ?? '').isEmpty
        ? null
        : AppCard(
            title: t('الإجازة والسند', 'The ijazah'),
            child: Row(children: [
              AppIconBox(icon: Icons.workspace_premium_outlined, tone: c.kit.accent(AppAccent.sun)),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr.ijazah!, style: AppType.bodyStrong(context)),
                  Text(
                      [
                        if ((tr.riwaya ?? '').isNotEmpty) '${t('رواية', 'Riwaya')} ${tr.riwaya}',
                        if (tr.verified) t('تحققت منها المنصة', 'checked by the platform'),
                      ].join('، '),
                      style: AppType.meta(context)),
                ]),
              ),
            ]),
          );
    final packages = !quranShowsPackages(tr)
        ? null
        : AppCard(
            title: t('الباقات', 'Packages'),
            child: AppActionCard(
              key: const ValueKey('quran.teacher.see_packages'),
              icon: Icons.inventory_2_outlined,
              title: '${t('اعرض الباقات', 'See the packages')} · ${packagesText(tr.packagesCount)}',
              subtitle: t('جلسات بمواعيد ومقاعد وسعر: انضم من صفحة المعلم.',
                  "Sessions with set times, seats and a price: join from the teacher's page."),
              onTap: onPackages,
            ),
          );
    final children = <Widget>[
      if (blocked) ...[
        AppCard(
          child: AppBanner(
            icon: Icons.info_outline_rounded,
            color: c.warning,
            text: t('الحجز مع هذا المعلم غير متاح لك: البرنامج يشترط أن يكون المعلم من نفس جنس الطالب.',
                'Booking with this teacher is not open to you: the program needs a teacher of the student\'s gender.'),
          ),
        ),
        AppSpace.gapMd,
      ],
      StuTwoColumns(
        main: [if (tr.courses.isNotEmpty || packages == null) programs, ?packages],
        side: [about, ?ijazah],
      ),
    ];
    // The body is its own semantics container with explicit child nodes, so a screen reader reaches every row and
    // the Book buttons (QA_PHASE6 4.4: on the web the body was missing from the tree).
    final list = Semantics(
      container: true,
      explicitChildNodes: true,
      child: SdHeroList(hero: hero, width: AppWidth.wide, children: children),
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

class _ProgramRow extends StatelessWidget {
  const _ProgramRow({required this.course, required this.blocked, this.onBook, this.first = false});

  /// The first program carries the filled button.
  final bool first;

  final QuranCourse course;
  final bool blocked;
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final price = coursePriceLabel(AppCurrencyX.fromCode(course.currency), course.fees);
    final how = switch (course.deliveryMode) {
      'in_person' => t('حضوري', 'In person'),
      'both' => t('أونلاين وحضوري', 'Online and in person'),
      _ => t('أونلاين', 'Online'),
    };
    final inPerson = course.deliveryMode == 'in_person';
    // Stu2Quran `.qr-prg`: a toned glyph, the name with how it is taught, then the price and Book
    return StuFramed(
      key: ValueKey('quran.program.${course.id}'),
      padding: AppSpace.card,
      color: c.kit.well,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppIconBox(
            icon: inPerson ? Icons.place_outlined : Icons.videocam_outlined, tone: c.kit.accent(inPerson ? AppAccent.mint : AppAccent.sky)),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(course.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              AppStatusBadge(label: how, accent: inPerson ? AppAccent.mint : AppAccent.sky, dense: true),
            ]),
            if (course.startDate != null)
              AppInfoRow(
                  Icons.calendar_today_outlined,
                  course.endDate == null
                      ? '${'w3_starts'.tr}: ${packageDayLabel(course.startDate!)}'
                      : 'w3_start_end'.tr.replaceAll('{a}', packageDayLabel(course.startDate!)).replaceAll('{b}', packageDayLabel(course.endDate!))),
            const SizedBox(height: AppSpace.sm),
            Row(children: [
              Expanded(
                child: Text(price, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpace.xs),
              AppButton(
                key: ValueKey('quran.book.${course.id}'),
                tooltip: blocked ? t('غير متاح لك', 'Not open to you') : '${t('احجز', 'Book')}: ${course.name}',
                label: t('احجز', 'Book'),
                variant: first ? AppButtonVariant.primary : AppButtonVariant.secondary,
                size: AppButtonSize.sm,
                onPressed: blocked ? null : onBook,
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}
