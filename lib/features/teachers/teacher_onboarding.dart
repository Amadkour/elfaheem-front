// lib/features/teachers/teacher_onboarding.dart — the teacher's side of Learning Hub v2 (CONTRACT.md §1; D-1620,
// D-1621, D-1622): one flow for every subject.
//
//   TeacherHubPage          GET /me/teacher-profile (+ /me/packages once approved): the status card (none / draft /
//                           pending / rejected with the reason and "Fix and resubmit" / approved) and My packages
//   TeacherStatusCard       plain values (test/ui/teachers_layout_test.dart)
//   TeacherOnboardingWizard profile (name, gender, introduction, languages, years, photo) → specialties (from
//                           GET /teachers/specialties) + qualifications → documents: exactly what each chosen
//                           specialty asks for (TeacherDocumentsStep: its kinds and size limit shown and checked on
//                           the device before the upload; what is still owed listed) plus optional free files →
//                           review & submit. "Next" saves the draft (PUT, the whole object), so a document always has
//                           a profile to hang on; "Submit" saves, then POST …/submit (400 `documents_missing` lists
//                           what the server still wants and goes back to the documents step).
//
// Kill switch `teacher_onboarding`: the hub shows that it is switched off and opens nothing.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorDetail;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/personal_access.dart' show PersonalAccess;
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/admin_required_documents_page.dart' show docIcon;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/quran/quran_api.dart' show kQuranTabKey;
import 'package:flutter_education_app/features/quran/quran_teacher_hub.dart' show QuranTeacherHubPage;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzDashedBox;
import 'package:flutter_education_app/features/profile/public_profile/public_profile_page.dart' show TeacherVisibilityCard;
import 'package:flutter_education_app/features/profile/public_profile/public_profile.dart' show kMyProfileFeatureKey;
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart' show kTeachCentersFeature;
import 'package:flutter_education_app/features/teachers/centers/centers_page.dart' show TeacherCentersPage;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/course_packages/my_courses_section.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_dashboard.dart' show TeacherDashboardPage;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show TeacherProfilePage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_booking_slots.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/features/teachers/teacher_in_person_fields.dart';

// ── the hub ──────────────────────────────────────────────────────────────────

class TeacherHubPage extends StatefulWidget {
  const TeacherHubPage({super.key, this.api, this.recurrenceSlot});

  final TeachersApi? api;

  /// The package wizard's schedule slot (the shared RecurrencePicker is wired at merge).
  final RecurrenceSlotBuilder? recurrenceSlot;

  @override
  State<TeacherHubPage> createState() => _TeacherHubPageState();
}

class _TeacherHubPageState extends State<TeacherHubPage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  TeacherProfile? _profile;
  List<CourseWithPackages> _courses = const [];
  final _coursesKey = GlobalKey<MyCoursesSectionState>();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!teacherOnboardingOff()) unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _api.myProfile();
      if (!mounted) return;
      setState(() {
        _profile = p;
        _loading = false;
      });
      unawaited(_coursesKey.currentState?.reload());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = teachersErrorText(e);
      });
    }
  }

  Future<void> _openWizard({TeacherStep? at}) async {
    final p = _profile ?? TeacherProfile.empty;
    // the account's name starts the "name students see" field of a new profile (D-1658); no provider (a test) = none
    String? account;
    try {
      account = context.read<MyAuthProvider>().currentUser?.name;
    } on ProviderNotFoundException {
      account = null;
    }
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      settings: const RouteSettings(name: '/teacher/onboarding'),
      builder: (_) => TeacherOnboardingWizard(initial: p, api: _api, startAt: at, accountName: account),
    ));
    if (changed == true && mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    final linked = [for (final c in _courses) ...c.packages];
    final List<Widget> body;
    if (teacherOnboardingOff()) {
      body = [
        AppCard(
          child: AppEmpty(
            icon: Icons.lock_outline_rounded,
            title: t('التسجيل كمعلم متوقف الحين', 'Teacher sign-up is switched off right now'),
            message: t('وقّفته إدارة المنصة مؤقتاً. جرّب بعدين.', 'The platform switched it off for now. Come back later.'),
            actionLabel: t('رجوع', 'Back'),
            onAction: () => Navigator.of(context).maybePop(),
          ),
        ),
      ];
    } else if (p == null) {
      body = [_loading ? const AppListSkeleton(items: 4) : AppCard(child: AppErrorState(message: _error, onRetry: _load))];
    } else {
      body = [
        TeacherStatusCard(
          profile: p,
          onStart: () => _openWizard(),
          onFix: () => _openWizard(at: TeacherStep.profile),
        ),
        TeaSplit(
          main: [
            if (!packagesOff())
              AppCard(
                child: MyCoursesSection(
                  key: _coursesKey,
                  api: _api,
                  recurrenceSlot: widget.recurrenceSlot,
                  onLoaded: (l) {
                    if (mounted) setState(() => _courses = l);
                  },
                ),
              ),
          ],
          aside: [
            if (p.exists) TeacherHubCard(profile: p, onPreview: p.userId > 0 ? _preview : null),
            if (PersonalAccess.enabled && !AppConfig.disableList.contains(kMyProfileFeatureKey)) const TeacherVisibilityCard(),
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _links(p))),
          ],
        ),
      ];
    }
    final seats = linked.fold<int>(0, (n, x) => n + x.seatsTaken);
    final waiting = linked.fold<int>(0, (n, x) => n + x.waitlistCount);
    return T2HeroPage(
      title: t('الملف الشخصي', 'Profile'),
      onRefresh: _load,
      hero: TeaHero(
        kicker: t('الملف الشخصي', 'Profile'),
        title: t('ملفك يطلع للطلاب في صفحة «المعلمين»', 'Your profile shows on the Teachers page for students'),
        subtitle: t('يلقونك الطلاب بالمادة، ويحجزون باقاتك على طول.', 'Students find you by subject and book your packages directly.'),
        phoneGhosts: true,
        ghosts: [
          if (p != null && p.exists && !p.pending)
            TeaGlass(key: const ValueKey('teacher.hub.edit'), label: t('تعديل الملف', 'Edit the profile'), icon: Icons.edit_outlined, onTap: () => _openWizard()),
        ],
        stats: p == null || !p.exists || packagesOff()
            ? const []
            : [
                (value: appNumber(linked.length), label: t('باقات', 'Packages')),
                (value: appNumber(seats), label: t('طالب حجز', 'Students booked')),
                if (p.approved && p.rating != null && p.reviewsCount > 0) (value: appNumber(p.rating!, decimals: 1), label: t('تقييم الباقات', 'Rating')),
                if (p.approved) (value: appNumber(waiting), label: t('في قائمة الانتظار', 'On the waiting list')) else (value: teacherStatusLabel(p.status), label: t('حالة الملف', 'Profile state')),
              ],
      ),
      children: body,
    );
  }

  /// The page students get, from the Teachers list, a course or the shared link.
  void _preview() => unawaited(_push('/teachers/${_profile!.userId}', TeacherProfilePage(teacherId: _profile!.userId)));

  Future<void> _push(String name, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(settings: RouteSettings(name: name), builder: (_) => page));

  /// The ways on from here, in one card: each hidden by its own kill switch.
  List<Widget> _links(TeacherProfile p) {
    final c = context.colors;
    final go = Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight);
    return [
      // where the in-person classes are: new packages take the centre from here (W32)
      ParentComponent(
        featureKey: kTeachCentersFeature,
        child: TeaRow(
          key: const ValueKey('teacher.hub.centers'),
          icon: Icons.storefront_outlined,
          tone: c.kit.primaryTone,
          title: 'ctr_title'.tr,
          subtitle: 'ctr_sub'.tr,
          trailing: go,
          onTap: () => _push('/teacher/centers', const TeacherCentersPage()),
        ),
      ),
      // one way in (D-1665): the Quran record sheet and programs open from here, not from a second Profile entry
      ParentComponent(
        featureKey: kQuranTabKey,
        child: TeaRow(
          key: const ValueKey('teacher.hub.quran'),
          icon: Icons.menu_book_outlined,
          tone: c.kit.ok,
          title: t('تعليم القرآن', 'Teaching Quran'),
          subtitle: t('سجل التسميع والبرامج', 'The record sheet and the programs'),
          trailing: go,
          last: !p.approved,
          onTap: () => _push('/teacher/quran', const QuranTeacherHubPage()),
        ),
      ),
      if (p.approved && !packagesOff())
        // V5 T4: every package's review, students and earnings in one place
        TeaRow(
          key: const ValueKey('teacher.hub.dashboard'),
          icon: Icons.insights_rounded,
          tone: c.kit.primaryTone,
          title: t('لوحة باقاتي', 'My packages dashboard'),
          subtitle: t('المراجعة والطلاب والأرباح', 'Reviews, students and earnings'),
          trailing: go,
          onTap: () async {
            await _push('/teacher/dashboard', TeacherDashboardPage(api: _api));
            if (mounted) unawaited(_load());
          },
        ),
      // the weekly times students book one to one (booking.md, Teacher side); kill switch `booking`
      if (p.approved)
        ParentComponent(
          featureKey: 'booking',
          child: TeaRow(
            key: const ValueKey('teacher.hub.slots'),
            icon: Icons.event_available_outlined,
            tone: c.kit.warmTone,
            title: 't2_slots_title'.tr,
            subtitle: 't2_slots_entry_sub'.tr,
            trailing: go,
            last: true,
            onTap: () => _push('/teacher/booking-slots', const TeacherBookingSlotsPage()),
          ),
        ),
    ];
  }
}

/// Who I am on the platform (Tea2Teach hub, the side card): the photo, the facts, the subjects, the qualifications and
/// documents with what the review said of each.
class TeacherHubCard extends StatelessWidget {
  const TeacherHubCard({super.key, required this.profile, this.onPreview});
  final TeacherProfile profile;

  /// Open my page as a student sees it.
  final VoidCallback? onPreview;

  static const double _photo = 64;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = profile;
    final facts = [
      if (p.gender != null) teacherGenderLabel(p.gender),
      if (p.yearsExperience > 0) t('خبرة ${yearsText(p.yearsExperience)}', '${yearsText(p.yearsExperience)} of experience'),
      if (p.languages.isNotEmpty) p.languages.map(teacherLanguageLabel).join(t(' و', ' and ')),
    ].join(t('، ', ', '));
    final verified = {for (final b in p.verified) b.key};
    final owed = {for (final m in p.documentsMissing) ?m.specialty};
    final quals = [for (final l in p.qualifications.split('\n')) if (l.trim().isNotEmpty) l.trim()];
    Widget head(String text) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xs),
          child: Text(text, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        );
    return AppCard(
      key: const ValueKey('teacher.hub.card'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          AppAvatar(name: teacherInitialName(p.name), url: p.avatarUrl, size: _photo),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              UserText(block: false, p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              if (facts.isNotEmpty) Text(facts, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        ]),
        if (p.bio.trim().isNotEmpty) ...[
          AppSpace.gapSm,
          UserText(p.bio.trim(), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w400, height: 1.7)),
        ],
        head(t('المواد اللي تدرّسها', 'What you teach')),
        if (p.teaches.isEmpty)
          Text(t('تطلع هنا لحالها من دوراتك المنشورة.', 'They appear here by themselves, from your published courses.'), style: AppType.meta(context))
        else
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final s in p.taughtNames) _SubjectPill(label: s)]),
        if (p.subjects.isNotEmpty) ...[
          head(t('تخصصات توثّقها المنصة', 'Specialties the platform verifies')),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final s in p.subjects)
              _SubjectPill(
                label: owed.contains(s) ? t('${teacherSubjectLabel(s)}، تحتاج مؤهلًا', '${teacherSubjectLabel(s)}, needs proof') : teacherSubjectLabel(s),
                bad: owed.contains(s),
                verified: verified.contains(s),
              ),
          ]),
        ],
        if (quals.isNotEmpty || p.documents.isNotEmpty) ...[
          head(t('مؤهلاتك وشهاداتك', 'Your qualifications and certificates')),
          for (final (i, q) in quals.indexed) ...[
            if (i > 0) AppSpace.gapXs,
            TeaLine(icon: Icons.school_outlined, title: q),
          ],
          for (final d in p.documents) ...[
            AppSpace.gapXs,
            TeaLine(
              icon: Icons.workspace_premium_outlined,
              title: d.fileName.isEmpty ? teacherDocTypeLabel(d.docType) : '${teacherDocTypeLabel(d.docType)}، ${d.fileName}',
              error: d.status == 'rejected' ? d.rejectionReason : null,
              trailing: switch (d.status) {
                'approved' => TeaTag(t('موثّق', 'Verified'), tone: c.kit.ok),
                'rejected' => TeaTag(t('يحتاج تعديل', 'Needs a change'), tone: c.kit.error),
                _ => TeaTag(t('قيد المراجعة', 'In review'), tone: c.kit.warn),
              },
            ),
          ],
        ],
        if (onPreview != null) ...[
          AppSpace.gapMd,
          AppButton.secondary(key: const ValueKey('teacher.hub.preview'), label: t('شوف ملفي مثل ما يشوفه الطالب', 'See my profile as a student does'), icon: Icons.visibility_outlined, size: AppButtonSize.sm, onPressed: onPreview),
        ],
      ]),
    );
  }
}

class _SubjectPill extends StatelessWidget {
  const _SubjectPill({required this.label, this.bad = false, this.verified = false});
  final String label;
  final bool bad, verified;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = bad ? c.kit.error : AppAreaScope.of(context).tone;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs + AppSpace.hair),
      decoration: BoxDecoration(
        color: bad ? c.cardBg : tone.tint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: Color.lerp(tone.tint, tone.color, .3)!, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700))),
        if (verified) ...[
          const SizedBox(width: AppSpace.xxs),
          Icon(Icons.verified_rounded, size: AppIconSize.xs, color: tone.ink, semanticLabel: t('موثّق', 'Verified')),
        ],
      ]),
    );
  }
}

/// Why the packages are not open yet, in the profile's own state (D-1659): a profile under review is not told to
/// send it again.
String teacherPackagesLockedText(String status) => switch (status) {
      'pending' => t('ملفك تحت المراجعة الحين. تنفتح باقاتك أول ما يُعتمد، ونرسل لك إشعار.',
          'Your profile is under review now. Your packages open as soon as it is approved, and we will let you know.'),
      'rejected' => t('عدّل ملفك حسب ملاحظة المراجعة وأرسله من جديد: تنفتح الباقات بعد ما يُعتمد.',
          'Change your profile as the review asks and send it again: packages open once it is approved.'),
      _ => t('تنفتح الباقات بعد ما تعتمد المنصة ملفك: كمّل ملفك وأرسله للمراجعة أول.',
          'Packages open once the platform approves your profile: complete it and send it for review first.'),
    };

/// The profile's state and its one next step.
class TeacherStatusCard extends StatelessWidget {
  const TeacherStatusCard({super.key, required this.profile, this.onStart, this.onFix});

  final TeacherProfile profile;

  /// Start / continue / edit the profile.
  final VoidCallback? onStart;

  /// A rejected profile: "Fix and resubmit".
  final VoidCallback? onFix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = profile;
    final (String title, String line, String? action, VoidCallback? onTap) = switch (p.status) {
      'none' => (
          t('علّم على المنصة', 'Teach on the platform'),
          t('سوّ ملفك: موادك ومؤهلاتك ومستنداتك. تراجعه المنصة وبعدها تنفتح باقاتك للطلاب.',
              'Create your profile: your subjects, qualifications and documents. The platform reviews it, then your packages open to students.'),
          t('ابدأ ملفي', 'Start my profile'),
          onStart,
        ),
      'draft' => (
          t('ملفك مسودة', 'Your profile is a draft'),
          t('كمّل الخطوات وأرسله للمراجعة.', 'Finish the steps and send it for review.'),
          t('كمّل ملفي', 'Continue my profile'),
          onStart,
        ),
      'pending' => (
          t('ملفك قيد المراجعة', 'Your profile is under review'),
          p.submittedAt == null
              ? t('نرسل لك إشعار أول ما تخلص المراجعة.', 'We will notify you when the review ends.')
              : t('أرسلته في ${AppTime.date(p.submittedAt!)}. نرسل لك إشعار أول ما تخلص المراجعة.',
                  'Sent on ${AppTime.date(p.submittedAt!)}. We will notify you when the review ends.'),
          null,
          null,
        ),
      'rejected' => (
          t('رجع ملفك للتعديل', 'Your profile needs changes'),
          t('عدّل اللي طلبته المنصة وأرسله من جديد.', 'Change what the platform asked for, then send it again.'),
          t('عدّل وأرسل من جديد', 'Fix and resubmit'),
          onFix,
        ),
      _ => (
          t('ملفك معتمد', 'Your profile is approved'),
          p.reviewedAt == null
              ? t('يشوفونك الطلاب في قائمة المعلمين. إذا غيّرت الجنس أو المؤهلات أو أضفت تخصص يرجع للمراجعة.',
                  'Students see you in the teachers list. Changing your gender or qualifications, or adding a specialty, sends it back to review.')
              : t('اعتمدته الإدارة في ${AppTime.date(p.reviewedAt!)}. إذا غيّرت الجنس أو المؤهلات أو أضفت تخصص يرجع للمراجعة.',
                  'Approved on ${AppTime.date(p.reviewedAt!)}. Changing your gender or qualifications, or adding a specialty, sends it back to review.'),
          t('عدّل ملفي', 'Edit my profile'),
          onStart,
        ),
    };
    final kit = c.kit;
    final glyph = switch (p.status) {
      'approved' => Icons.shield_outlined,
      'pending' => Icons.hourglass_top_rounded,
      'rejected' => Icons.warning_amber_rounded,
      _ => Icons.badge_outlined,
    };
    final reason = (p.rejectionReason ?? '').trim();
    final green = p.approved;
    final tone = p.rejected ? kit.error : (p.pending ? kit.warn : kit.primaryTone);
    final ink = green ? c.onHero : (p.rejected ? tone.ink : c.textDark);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: ink)),
      const SizedBox(height: AppSpace.xxs),
      Text(
          key: p.rejected && reason.isNotEmpty ? const ValueKey('teacher.status.reason') : null,
          p.rejected && reason.isNotEmpty ? t('السبب: $reason', 'Why: $reason') : line,
          style: AppType.label(context).copyWith(color: green ? c.onHeroMuted : c.textMedium, fontWeight: FontWeight.w400, height: 1.7)),
    ]);
    final box = Container(
      width: TeaGlyph.big,
      height: TeaGlyph.big,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: green ? c.heroGlass : tone.tint, borderRadius: BorderRadius.circular(AppRadius.nav)),
      child: Icon(glyph, size: AppIconSize.lg, color: green ? c.onHero : tone.ink),
    );
    final Widget? end = action != null && !green
        ? AppButton.primary(key: const ValueKey('teacher.status.action'), label: action, onPressed: onTap)
        : (p.exists ? _StatusPath(status: p.status, tone: green ? null : tone) : null);
    final head = LayoutBuilder(builder: (context, size) {
      final row = Row(children: [box, AppSpace.gapSm, Expanded(child: text), if (size.maxWidth >= _wide && end != null) ...[AppSpace.gapMd, end]]);
      if (size.maxWidth >= _wide || end == null) return row;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        row,
        AppSpace.gapSm,
        Align(alignment: AlignmentDirectional.centerStart, child: end),
      ]);
    });
    if (green) return TeaGreenCard(key: ValueKey('teacher.status.${p.status}'), children: [head]);
    return AppCard(
      key: ValueKey('teacher.status.${p.status}'),
      variant: AppCardVariant.tint,
      tone: tone,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        head,
        // V5: what the specialties still need (draft / rejected)
        if (!p.pending && p.documentsMissing.isNotEmpty) ...[
          AppSpace.gapSm,
          TeacherMissingDocsBanner(key: const ValueKey('teacher.status.missing'), missing: p.documentsMissing),
        ],
      ]),
    );
  }

  static const double _wide = 620;
}

/// Draft → review → approved as three pills, the profile's own one filled (a rejected profile is back at review).
class _StatusPath extends StatelessWidget {
  const _StatusPath({required this.status, required this.tone});

  final String status;

  /// null: on the green card (glass pills, the current one light).
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final at = switch (status) {
      'approved' => 2,
      'pending' || 'rejected' => 1,
      _ => 0,
    };
    final labels = [t('مسودة', 'Draft'), t('مراجعة', 'Review'), t('معتمد', 'Approved')];
    return Semantics(
      label: labels[at],
      child: ExcludeSemantics(
        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (var i = 0; i < labels.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair, vertical: AppSpace.xxs),
              decoration: BoxDecoration(
                color: tone == null ? (i == at ? c.onHero : c.heroGlass) : (i == at ? tone!.color : tone!.tint),
                borderRadius: BorderRadius.circular(AppRadius.chip),
              ),
              child: Text(labels[i],
                  style: AppType.meta(context).copyWith(
                      fontWeight: FontWeight.w700, color: i == at ? (tone == null ? c.kit.ok.color : c.onHero) : (tone == null ? c.onHero : tone!.ink))),
            ),
        ]),
      ),
    );
  }
}

// ── the wizard ───────────────────────────────────────────────────────────────

String teacherStepTitle(TeacherStep s) => switch (s) {
      TeacherStep.profile => t('الملف', 'Profile'),
      TeacherStep.subjects => t('التخصص والمؤهلات', 'Specialty and qualifications'),
      TeacherStep.documents => t('المستندات', 'Documents'),
      TeacherStep.review => t('المراجعة', 'Review'),
    };

class TeacherOnboardingWizard extends StatefulWidget {
  const TeacherOnboardingWizard({super.key, required this.initial, this.api, this.startAt, this.accountName, this.specialties});

  final TeacherProfile initial;
  final TeachersApi? api;
  final TeacherStep? startAt;

  /// The specialty catalogue when the caller has it (a test); null = read GET /teachers/specialties.
  final List<TeacherSpecialty>? specialties;

  /// The account's name: the "name students see" starts with it while the profile has none.
  final String? accountName;

  @override
  State<TeacherOnboardingWizard> createState() => _TeacherOnboardingWizardState();
}

class _TeacherOnboardingWizardState extends State<TeacherOnboardingWizard> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  late TeacherProfile _saved = widget.initial;
  late final TeacherProfileDraft _d = TeacherProfileDraft.of(widget.initial)
    ..name = widget.initial.name.trim().isEmpty ? (widget.accountName ?? '').trim() : widget.initial.name;
  late List<TeacherDoc> _docs = [...widget.initial.documents];
  late TeacherStep _step = widget.startAt ?? TeacherStep.profile;
  late final _name = TextEditingController(text: _d.name);
  late final _bio = TextEditingController(text: _d.bio);
  late final _quals = TextEditingController(text: _d.qualifications);
  late final _place = TextEditingController(text: _d.inpersonPlace);
  late final _address = TextEditingController(text: _d.inpersonAddress);
  String _docType = 'certificate';
  String? _error;
  bool _busy = false, _changed = false, _photoBusy = false;
  int? _deleting;
  // V5: the catalogue (null while it loads) and the required type being uploaded ("<type id>:<specialty>")
  late List<TeacherSpecialty>? _catalogue = widget.specialties;
  bool _catalogueFailed = false;
  String? _uploading;
  // what the server's submit answered was still owed (400 documents_missing)
  List<TeacherMissingDoc>? _serverMissing;

  @override
  void initState() {
    super.initState();
    if (_catalogue == null) unawaited(_loadCatalogue());
  }

  Future<void> _loadCatalogue() async {
    try {
      final r = await _api.specialties();
      if (mounted) setState(() => _catalogue = r.isEmpty ? teacherDefaultSpecialties() : r);
    } catch (_) {
      // the built-in four keep the wizard usable; the server still checks the documents at submit
      if (mounted) {
        setState(() {
          _catalogue = teacherDefaultSpecialties();
          _catalogueFailed = true;
        });
      }
    }
  }

  List<TeacherSpecialty> get _specs => _catalogue ?? const [];

  /// What the chosen specialties still owe (worked out on the device; the server's list after a refused submit).
  List<TeacherMissingDoc> get _missing {
    final local = teacherMissingDocs(_d.subjects, _specs, _docs);
    return local.isNotEmpty || _serverMissing == null ? local : _serverMissing!;
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _quals.dispose();
    _place.dispose();
    _address.dispose();
    super.dispose();
  }

  void _sync() {
    _d
      ..name = _name.text
      ..bio = _bio.text
      ..qualifications = _quals.text
      ..inpersonPlace = _place.text
      ..inpersonAddress = _address.text;
  }

  bool get _locked => _saved.pending;

  Future<bool> _saveDraft() async {
    _sync();
    try {
      final r = await _api.saveProfile(_d);
      _saved = r;
      if (r.documents.isNotEmpty || _docs.isEmpty) _docs = [...r.documents];
      _changed = true;
      return true;
    } catch (e) {
      if (mounted) setState(() => _error = teachersErrorText(e));
      return false;
    }
  }

  Future<void> _next() async {
    _sync();
    final e = teacherStepError(_step, _d, documents: _docs.length, missing: _missing);
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final ok = _step == TeacherStep.documents ? true : await _saveDraft();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _step = TeacherStep.values[_step.index + 1];
    });
  }

  void _back() {
    _sync();
    if (_step.index == 0) {
      Navigator.of(context).pop(_changed);
      return;
    }
    setState(() {
      _error = null;
      _step = TeacherStep.values[_step.index - 1];
    });
  }

  void _goTo(int i) {
    _sync();
    // back freely; forward only past steps that pass
    if (i > _step.index) {
      for (var s = 0; s < i; s++) {
        final e = teacherStepError(TeacherStep.values[s], _d, documents: _docs.length, missing: _missing);
        if (e != null) {
          setState(() {
            _step = TeacherStep.values[s];
            _error = e;
          });
          return;
        }
      }
    }
    setState(() {
      _error = null;
      _step = TeacherStep.values[i];
    });
  }

  Future<void> _submit() async {
    _sync();
    final bad = teacherFirstBadStep(_d, documents: _docs.length, missing: _missing);
    if (bad != null) {
      setState(() {
        _step = bad;
        _error = teacherStepError(bad, _d, documents: _docs.length, missing: _missing);
      });
      return;
    }
    if (_d.reReviewsAgainst(_saved)) {
      final ok = await appConfirm(context,
          message: t('تغيير الجنس أو المؤهلات أو إضافة تخصص يرجّع ملفك للمراجعة، وتختفي من قائمة المعلمين لين يُعتمد من جديد. نكمل؟',
              'Changing your gender or qualifications, or adding a specialty, sends your profile back to review, and you leave the teachers list until it is approved again. Go on?'),
          confirmLabel: t('أرسل للمراجعة', 'Send for review'));
      if (ok != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    if (!await _saveDraft()) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    try {
      // an approved profile that changed nothing review-worthy is simply saved
      if (!_saved.approved) _saved = await _api.submit();
      if (!mounted) return;
      showAppNotice(_saved.approved ? t('انحفظ ملفك', 'Your profile is saved') : t('أرسلنا ملفك للمراجعة', 'Your profile was sent for review'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = teachersErrorText(e);
          // the server's own list of what is owed: shown on the documents step, where they are uploaded
          if (teachersErrorCode(e) == 'documents_missing' && e is ApiException) {
            _serverMissing = teacherMissingDocsFromJson(apiErrorDetail(e)['missing']);
            _step = TeacherStep.documents;
          }
        });
      }
    }
  }

  /// Uploads a file for one required [type] (for [specialty], null = a type asked of every specialty): the picker
  /// offers only the kinds it takes, and its kind and size are checked before anything is sent.
  Future<void> _uploadRequired(TeacherDocType type, String? specialty) async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: teacherDocExtensionsFor(type.accept));
      if (f == null || !mounted) return;
      final Uint8List bytes = await f.readAsBytes();
      final err = teacherDocTypePickError(type, f.name, bytes.length);
      if (err != null) {
        showAppNotice(err, error: true);
        return;
      }
      if (!mounted) return;
      setState(() => _uploading = '${type.id}:$specialty');
      final doc = await _api.uploadDocument(fileName: f.name, bytes: bytes, typeId: type.id, specialtyKey: specialty);
      if (!mounted) return;
      setState(() {
        _uploading = null;
        _docs = [..._docs, doc];
        _changed = true;
        _error = null;
        _serverMissing = null;
      });
    } catch (e) {
      if (mounted) setState(() => _uploading = null);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final f = await FilePicker.pickFile(type: FileType.image);
      if (f == null || !mounted) return;
      final raw = await f.readAsBytes();
      if (!mounted) return;
      final picked = await cropImageWithName(context, raw, f.name, shape: CropShape.circle);
      if (picked == null || !mounted) return;
      setState(() => _photoBusy = true);
      final url = await _api.uploadPhoto(picked.bytes, picked.name);
      if (!mounted) return;
      setState(() {
        _photoBusy = false;
        if (url != null) {
          _d.avatarUrl = url;
          _changed = true;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _photoBusy = false);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  Future<void> _addDocument() async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: kTeacherDocExtensions);
      if (f == null || !mounted) return;
      final Uint8List bytes = await f.readAsBytes();
      final err = teacherDocPickError(f.name, bytes.length);
      if (err != null) {
        showAppNotice(err, error: true);
        return;
      }
      if (!mounted) return;
      setState(() => _busy = true);
      final doc = await _api.uploadDocument(docType: _docType, fileName: f.name, bytes: bytes);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _docs = [..._docs, doc];
        _changed = true;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  Future<void> _removeDocument(TeacherDoc d) async {
    final ok = await appConfirm(context,
        message: t('حذف "${d.fileName}"؟', 'Remove "${d.fileName}"?'), danger: true, confirmLabel: t('حذف', 'Remove'));
    if (ok != true || !mounted) return;
    setState(() => _deleting = d.id);
    try {
      await _api.deleteDocument(d.id);
      if (!mounted) return;
      setState(() {
        _deleting = null;
        _docs = [for (final x in _docs) if (x.id != d.id) x];
        _changed = true;
      });
    } catch (e) {
      if (mounted) setState(() => _deleting = null);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: T2Scope(
        child: BasePage(
        appBar: AppHeader(title: _saved.exists ? t('ملفي كمعلم', 'My teacher profile') : t('ملف معلم جديد', 'New teacher profile')),
        child: SafeArea(
          child: TeacherWizardBody(
            step: _step,
            onStep: _goTo,
            locked: _locked,
            error: _error,
            busy: _busy,
            onBack: _back,
            onNext: _step == TeacherStep.review ? _submit : _next,
            nextLabel: _step == TeacherStep.review
                ? (_saved.approved ? t('احفظ', 'Save') : t('أرسل للمراجعة', 'Send for review'))
                : t('التالي', 'Next'),
            child: switch (_step) {
              TeacherStep.profile => _profileStep(context),
              TeacherStep.subjects => _subjectsStep(context),
              TeacherStep.documents => _documentsStep(context),
              TeacherStep.review => TeacherReviewSummary(
                  draft: (_d..name = _name.text..bio = _bio.text..qualifications = _quals.text..inpersonPlace = _place.text),
                  documents: _docs,
                  missing: _missing,
                  specialties: _specs,
                  onEdit: (s) => _goTo(s.index),
                ),
            },
          ),
        ),
        ),
      ),
    );
  }

  Widget _profileStep(BuildContext context) {
    final c = context.colors;
    const photo = 84.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _SquarePhoto(name: teacherInitialName(_name.text), url: _d.avatarUrl, size: photo),
        AppSpace.gapMd,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(t('صورتك', 'Your photo'), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            Text(t('صورة واضحة لوجهك وخلفيتها فاتحة', 'A clear photo of your face on a light background'), style: AppType.meta(context)),
            AppSpace.gapXs,
            AppButton.secondary(
              key: const ValueKey('teacher.wizard.photo'),
              label: _d.avatarUrl == null ? t('أضف صورة', 'Add a photo') : t('تغيير', 'Change'),
              icon: Icons.photo_camera_outlined,
              size: AppButtonSize.sm,
              busy: _photoBusy,
              onPressed: _locked ? null : _pickPhoto,
            ),
          ]),
        ),
      ]),
      AppSpace.gapMd,
      TeaGrid(min: 240, gap: AppSpace.md, level: false, children: [
        AppField(
          key: const ValueKey('teacher.wizard.name'),
          controller: _name,
          label: t('الاسم الظاهر', 'The name students see'),
          required: true,
          maxLength: 120,
          enabled: !_locked,
        ),
        TeaLabeled(
          t('الجنس', 'Gender'),
          required: true,
          AppTabs(
            key: const ValueKey('teacher.wizard.gender'),
            expand: true,
            items: [for (final g in kTeacherGenders) AppTabItem(teacherGenderLabel(g))],
            index: _d.gender == null ? -1 : kTeacherGenders.indexOf(_d.gender!),
            onChanged: (i) => _locked ? null : setState(() => _d.gender = kTeacherGenders[i]),
          ),
        ),
      ]),
      AppSpace.gapSm,
      AppField(
        key: const ValueKey('teacher.wizard.bio'),
        controller: _bio,
        label: t('نبذة تعريفية', 'About you'),
        hint: t('خبرتك وطريقتك في التدريس ولمن تناسب', 'Your experience, how you teach and who it suits'),
        maxLines: 4,
        maxLength: 4000,
        required: true,
        enabled: !_locked,
      ),
      AppSpace.gapSm,
      TeaGrid(min: 240, gap: AppSpace.md, level: false, children: [
        TeachersChoiceRow(
          label: t('اللغات', 'Languages'),
          keyPrefix: 'teacher.wizard.lang',
          values: kTeacherLanguages,
          selected: _d.languages.contains,
          labelOf: teacherLanguageLabel,
          enabled: !_locked,
          onTap: (v) => setState(() => _d.languages = _d.languages.contains(v) ? [for (final x in _d.languages) if (x != v) x] : [..._d.languages, v]),
        ),
        AppNumberField(
          key: const ValueKey('teacher.wizard.years'),
          initialValue: _d.yearsExperience,
          label: t('سنوات الخبرة', 'Years of experience'),
          min: 0,
          max: 70,
          enabled: !_locked,
          onChanged: (v) => _d.yearsExperience = (v ?? 0).toInt(),
        ),
      ]),
    ]);
  }

  Widget _subjectsStep(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (_catalogue == null)
          const AppListSkeleton(items: 1, withAvatar: false, padding: EdgeInsets.zero)
        else
          TeachersChoiceRow(
            label: t('تخصصات تحتاج توثيقًا (اختياري)', 'Specialties that need verifying (optional)'),
            keyPrefix: 'teacher.wizard.subject',
            // the enabled specialties, plus one the card already holds (switching a specialty off never drops it)
            values: [
              for (final s in _specs) if (s.enabled || _d.subjects.contains(s.key)) s.key,
              for (final k in _d.subjects) if (!_specs.any((s) => s.key == k)) k,
            ],
            selected: _d.subjects.contains,
            labelOf: teacherSubjectLabel,
            enabled: !_locked,
            helper: _saved.approved
                ? null
                : t('اختر منها بس اللي تدرّسه فعلًا، أو خلّها فاضية: باقي موادك تطلع لحالها من دوراتك. لكل تخصص مستندات تطلبها المنصة في الخطوة الجاية، وكل تخصص معتمد ياخذ شارة «موثّق».',
                    'Pick only what you really teach, or none: your other subjects appear by themselves from your courses. Each specialty asks for its own documents in the next step, and each approved one gets a "Verified" badge.'),
            onTap: (v) => setState(() {
              _d.subjects = _d.subjects.contains(v) ? [for (final x in _d.subjects) if (x != v) x] : [..._d.subjects, v];
              _serverMissing = null;
            }),
          ),
        if (_saved.approved) ...[
          AppSpace.gapSm,
          TeaNote(
              key: const ValueKey('teacher.wizard.rereview'),
              icon: Icons.warning_amber_rounded,
              tone: context.colors.kit.warn,
              text: t('إذا أضفت تخصص يرجع ملفك للمراجعة، وتتوقف باقاتك الجديدة لين يُعتمد. إزالة تخصص ما تحتاج مراجعة.', 'Adding a specialty sends your profile back to review, and new packages wait until it is approved. Removing one needs no review.')),
        ],
        if (_catalogueFailed) ...[
          const SizedBox(height: AppSpace.xs),
          Text(t('ما قدرنا نحمّل قائمة التخصصات، فعرضنا الأساسية.', 'The specialty list could not load, so the main ones are shown.'),
              style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
        ],
        const SizedBox(height: AppSpace.md),
        TeachersChoiceRow(
          label: t('نوع الجلسات', 'Session types'),
          keyPrefix: 'teacher.wizard.session',
          values: kTeacherSessionTypes,
          selected: _d.sessionTypes.contains,
          labelOf: teacherSessionTypeLabel,
          enabled: !_locked,
          onTap: (v) => setState(() => _d.sessionTypes = _d.sessionTypes.contains(v) ? [for (final x in _d.sessionTypes) if (x != v) x] : [..._d.sessionTypes, v]),
        ),
        const SizedBox(height: AppSpace.md),
        TeachersChoiceRow(
          label: t('وين تدرّس؟', 'Where do you teach?'),
          keyPrefix: 'teacher.wizard.delivery',
          values: kTeacherDeliveryModes,
          selected: _d.delivery.contains,
          labelOf: packageDeliveryLabel,
          enabled: !_locked,
          onTap: (v) => setState(() => _d.delivery = _d.delivery.contains(v) ? [for (final x in _d.delivery) if (x != v) x] : [..._d.delivery, v]),
        ),
        // in person (server 0227): the place students see, and the address only accepted students get. A card that
        // already holds a centre address keeps the field (the package form prefills from it, D-2935), whatever the
        // delivery says
        if ((_d.delivery.contains('offline') && !seatRequestsOff()) || _saved.inpersonAddress.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          TeacherInPersonFields(place: _place, address: _address, enabled: !_locked),
        ],
        const SizedBox(height: AppSpace.md),
        AppField(
          key: const ValueKey('teacher.wizard.quals'),
          controller: _quals,
          label: t('المؤهلات', 'Qualifications'),
          hint: t('الإجازات والشهادات والدراسة، سطر لكل واحدة', 'Ijazahs, certificates and study, one per line'),
          maxLines: 5,
          maxLength: 2000,
          enabled: !_locked,
        ),
      ]);

  Widget _documentsStep(BuildContext context) => TeacherDocumentsStep(
        subjects: _d.subjects,
        specialties: _specs,
        loading: _catalogue == null,
        documents: _docs,
        missing: _missing,
        locked: _locked,
        uploading: _uploading,
        deleting: _deleting,
        busy: _busy,
        otherType: _docType,
        onOtherType: (v) => setState(() => _docType = v),
        onUpload: _uploadRequired,
        onUploadOther: _addDocument,
        onRemove: _removeDocument,
        canRemove: (d) => !_locked && _saved.docsEditable && d.status != 'approved',
      );
}

/// The profile step's photo: a rounded square (the circle is the student's view).
class _SquarePhoto extends StatelessWidget {
  const _SquarePhoto({required this.name, required this.size, this.url});
  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [set.b, set.a]),
      ),
      child: (url ?? '').isNotEmpty
          ? AppAvatar(name: name, url: url, size: size)
          : Text(name.isEmpty ? '' : name.withoutTitle.characters.first, style: AppType.headline(context).copyWith(color: c.onHero)),
    );
  }
}

/// The wizard's frame: the step tabs, the body, the error and Back / Next (plain values; the layout test draws it).
class TeacherWizardBody extends StatelessWidget {
  const TeacherWizardBody({
    super.key,
    required this.step,
    required this.onStep,
    required this.child,
    required this.onBack,
    required this.onNext,
    required this.nextLabel,
    this.error,
    this.busy = false,
    this.locked = false,
  });

  final TeacherStep step;
  final ValueChanged<int> onStep;
  final Widget child;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final String nextLabel;
  final String? error;
  final bool busy, locked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = switch (step) {
      TeacherStep.profile => t('عرّف الطلاب بنفسك', 'Introduce yourself to students'),
      TeacherStep.subjects => t('وش تدرّس، ووش مؤهلاتك؟', 'What do you teach, and what are your qualifications?'),
      TeacherStep.documents => t('ارفع المستندات', 'Upload the documents'),
      TeacherStep.review => t('راجع وأرسل', 'Check and send'),
    };
    return T2HeroScroll(
      hero: TeaHero(
        kicker: t('ملفي كمعلم', 'My teacher profile'),
        title: title,
        subtitle: t('أربع خطوات، وبعدها تراجعه الإدارة.', 'Four steps, then the platform reviews it.'),
      ),
      children: [
        TeaStepsBar(
          key: const ValueKey('teacher.wizard.steps'),
          labels: [for (final s in TeacherStep.values) teacherStepTitle(s)],
          index: step.index,
          onTap: onStep,
        ),
        if (locked)
          AppBanner(
            icon: Icons.hourglass_top_rounded,
            color: c.warning,
            text: t('ملفك تحت المراجعة: تشوفه هنا وما يتغير لين تخلص.', 'Your profile is under review: you can see it here, and it cannot change until the review ends.'),
          ),
        TeaSplit(
          main: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                child,
                if (error != null) ...[
                  AppSpace.gapMd,
                  AppBanner(key: const ValueKey('teacher.wizard.error'), icon: Icons.error_outline_rounded, color: c.danger, text: error!),
                ],
                TeaFoot(
                  back: TeaFoot.backButton(
                      key: const ValueKey('teacher.wizard.back'), label: step.index == 0 ? t('إغلاق', 'Close') : t('رجوع', 'Back'), onTap: busy ? null : onBack),
                  next: AppButton.primary(
                    key: const ValueKey('teacher.wizard.next'),
                    label: nextLabel,
                    trailingIcon: Icons.chevron_right_rounded,
                    busy: busy,
                    onPressed: busy || locked ? null : onNext,
                  ),
                ),
              ]),
            ),
          ],
          aside: [const _WhatStudentsSee()],
        ),
      ],
    );
  }
}

/// The side card of every step: what of this the students see.
class _WhatStudentsSee extends StatelessWidget {
  const _WhatStudentsSee();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      variant: AppCardVariant.dark,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TeaRound.face(context, Icons.visibility_outlined),
        AppSpace.gapSm,
        Text(t('وش يشوف الطالب؟', 'What does the student see?'), style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
        const SizedBox(height: AppSpace.xxs),
        Text(
            t('صورتك واسمك ونبذتك وموادك وتقييمك، وباقاتك المنشورة. المستندات ما يشوفها إلا الإدارة.',
                'Your photo, name, introduction, subjects and rating, and your published packages. Only the platform sees the documents.'),
            style: AppType.label(context).copyWith(color: c.onHeroMuted, fontWeight: FontWeight.w400, height: 1.7)),
      ]),
    );
  }
}

/// One attached document: its type, name and size, its review state and Remove (until approval).
class TeacherDocRow extends StatelessWidget {
  const TeacherDocRow({super.key, required this.doc, this.onRemove, this.onOpen, this.busy = false, this.label});

  final TeacherDoc doc;
  final VoidCallback? onRemove;
  final VoidCallback? onOpen;
  final bool busy;

  /// What the document is when it fulfils a required type (V5); null = its free type's name.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = doc;
    final meta = [if (d.fileName.isNotEmpty) d.fileName, if ((d.size ?? 0) > 0) fileSizeLabel(d.size)].join(t('، ', ', '));
    return Semantics(
      container: true,
      child: TeaLine(
        key: ValueKey('teacher.doc.${d.id}'),
        onTap: onOpen,
        icon: d.isPdf ? Icons.description_outlined : Icons.image_outlined,
        title: label ?? teacherDocTypeLabel(d.docType),
        subtitle: meta,
        error: d.status == 'rejected' ? d.rejectionReason : null,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          TeaTag(d.status == 'pending' ? t('مرفوع', 'Uploaded') : teacherStatusLabel(d.status),
              tone: switch (d.status) { 'rejected' => c.kit.error, _ => c.kit.ok }),
          if (onRemove != null)
            busy
                ? const SizedBox(width: AppTouch.min, height: AppTouch.min, child: Center(child: SizedBox.square(dimension: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: 2))))
                : AppIconButton(
                    key: ValueKey('teacher.doc.remove.${d.id}'),
                    icon: Icons.delete_outline_rounded,
                    tooltip: t('حذف ${d.fileName}', 'Remove ${d.fileName}'),
                    onPressed: onRemove,
                  ),
        ]),
      ),
    );
  }
}

/// The review step: everything the profile says, each part with Edit, and what still blocks submitting.
class TeacherReviewSummary extends StatelessWidget {
  const TeacherReviewSummary({
    super.key,
    required this.draft,
    required this.documents,
    required this.onEdit,
    this.missing = const [],
    this.specialties = const [],
  });

  final TeacherProfileDraft draft;
  final List<TeacherDoc> documents;
  final ValueChanged<TeacherStep> onEdit;

  /// V5: the required documents the chosen specialties still owe, and the catalogue that names each type.
  final List<TeacherMissingDoc> missing;
  final List<TeacherSpecialty> specialties;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = draft;
    final bad = teacherFirstBadStep(d, documents: documents.length, missing: missing);
    Widget row(TeacherStep s, String label, String value, {bool last = false}) =>
        TeaKv(key: ValueKey('teacher.review.edit.$label'), label: label, value: value.trim().isEmpty ? '—' : value.trim(), last: last, onTap: () => onEdit(s));
    final facts = [
      teacherGenderLabel(d.gender),
      if (d.yearsExperience > 0) yearsText(d.yearsExperience),
      if (d.languages.isNotEmpty) d.languages.map(teacherLanguageLabel).join(t(' و', ' and ')),
    ].join(t('، ', ', '));
    final where = [...d.sessionTypes.map(teacherSessionTypeLabel), ...d.delivery.map(packageDeliveryLabel)];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        AppAvatar(name: teacherInitialName(d.name), url: d.avatarUrl, size: TeacherHubCard._photo),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            UserText(block: false, d.name.trim().isEmpty ? '—' : d.name.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            Text(facts, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
        TeaLink(key: const ValueKey('teacher.review.edit.profile'), t('تعديل', 'Edit'), onTap: () => onEdit(TeacherStep.profile)),
      ]),
      if (d.bio.trim().isNotEmpty) ...[
        AppSpace.gapSm,
        UserText(d.bio.trim(), maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w400, height: 1.7)),
      ],
      AppSpace.gapSm,
      row(TeacherStep.subjects, t('تخصصات التوثيق', 'Specialties'), d.subjects.map(teacherSubjectLabel).join(t('، ', ', '))),
      row(TeacherStep.subjects, t('المؤهلات', 'Qualifications'), d.qualifications.trim().split('\n').where((x) => x.trim().isNotEmpty).join(t('، ', ', '))),
      if (where.isNotEmpty) row(TeacherStep.subjects, t('الجلسات', 'Sessions'), where.join(t('، ', ', '))),
      if (d.delivery.contains('offline') && d.inpersonPlace.trim().isNotEmpty) row(TeacherStep.subjects, 'tp28_review_place'.tr, d.inpersonPlace),
      row(
          TeacherStep.documents,
          t('المستندات', 'Documents'),
          documents.isEmpty
              ? t('ما فيه مستندات', 'No documents')
              : t('${appNumber(documents.length)} مرفوعة: ${documents.map((x) => teacherDocTitle(x, specialties)).join('، ')}',
                  '${documents.length} uploaded: ${documents.map((x) => teacherDocTitle(x, specialties)).join(', ')}'),
          last: true),
      AppSpace.gapSm,
      if (bad != null)
        AppBanner(
          icon: Icons.error_outline_rounded,
          color: c.warning,
          text: '${teacherStepTitle(bad)}: ${teacherStepError(bad, d, documents: documents.length, missing: missing)}',
          action: AppButton.tonal(label: t('أصلح', 'Fix'), size: AppButtonSize.sm, onPressed: () => onEdit(bad)),
        )
      else
        TeaNote(
            icon: Icons.check_rounded,
            tone: c.kit.ok,
            text: t('كل شي جاهز. بعد الإرسال توصلك رسالة أول ما تعتمده الإدارة.', 'Everything is ready. After you send it, you get a message when the platform approves it.')),
    ]);
  }
}

// ── V5: documents per specialty ──────────────────────────────────────────────

/// What a document is, in the reader's words: its required type's title (and specialty), else its free type.
String teacherDocTitle(TeacherDoc d, List<TeacherSpecialty> specialties) {
  if (d.typeId != null) {
    for (final s in specialties) {
      for (final x in s.documents) {
        if (x.id == d.typeId) return d.specialtyKey == null || x.allSpecialties ? x.title : '${x.title} (${teacherSubjectLabel(d.specialtyKey!)})';
      }
    }
  }
  return teacherDocTypeLabel(d.docType);
}

/// "Still needed: …" as a warning banner, one line per owed document.
class TeacherMissingDocsBanner extends StatelessWidget {
  const TeacherMissingDocsBanner({super.key, required this.missing});

  final List<TeacherMissingDoc> missing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppBanner(
      icon: Icons.assignment_late_outlined,
      color: c.warning,
      text: '${t('مستندات مطلوبة ما انرفعت للحين', 'Required documents not uploaded yet')}:\n${missing.map((m) => '• ${m.title}').join('\n')}',
    );
  }
}

/// The documents step from plain values (the layout test draws it): for every chosen specialty, exactly the types it
/// asks for (title, required / optional, the kinds and the size it takes, what was uploaded and Upload); the types
/// every specialty asks for once on top; then optional free files (the older doc types).
class TeacherDocumentsStep extends StatelessWidget {
  const TeacherDocumentsStep({
    super.key,
    required this.subjects,
    required this.specialties,
    required this.documents,
    this.missing = const [],
    this.loading = false,
    this.locked = false,
    this.busy = false,
    this.uploading,
    this.deleting,
    this.otherType = 'other',
    this.onOtherType,
    this.onUpload,
    this.onUploadOther,
    this.onRemove,
    this.canRemove,
  });

  final List<String> subjects;
  final List<TeacherSpecialty> specialties;
  final List<TeacherDoc> documents;
  final List<TeacherMissingDoc> missing;
  final bool loading, locked, busy;

  /// The required type being uploaded: `<type id>:<specialty>`.
  final String? uploading;
  final int? deleting;
  final String otherType;
  final ValueChanged<String>? onOtherType;
  final void Function(TeacherDocType type, String? specialty)? onUpload;
  final VoidCallback? onUploadOther;
  final ValueChanged<TeacherDoc>? onRemove;
  final bool Function(TeacherDoc doc)? canRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (loading) return const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero);
    final chosen = [for (final k in subjects) ...specialties.where((s) => s.key == k)];
    // the types every specialty asks for, once (the first specialty that lists one names it)
    final common = <int, TeacherDocType>{};
    for (final s in chosen) {
      for (final x in s.documents) {
        if (x.allSpecialties) common.putIfAbsent(x.id, () => x);
      }
    }
    final knownIds = {for (final s in specialties) for (final x in s.documents) x.id};
    final free = [for (final d in documents) if (d.typeId == null || !knownIds.contains(d.typeId)) d];
    Widget typeRow(TeacherDocType tp, String? spec) => TeacherDocTypeRow(
          key: ValueKey('teacher.doctype.${tp.id}.${spec ?? 'all'}'),
          type: tp,
          documents: [
            for (final d in documents)
              if (d.typeId == tp.id && (spec == null || d.specialtyKey == null || d.specialtyKey == spec)) d,
          ],
          missing: missing.any((m) => m.typeId == tp.id && m.specialty == spec) ||
              (tp.groupKey != null && missing.any((m) => m.groupKey == tp.groupKey && m.specialty == spec)),
          busy: uploading == '${tp.id}:$spec',
          deleting: deleting,
          onUpload: locked || busy || uploading != null || onUpload == null ? null : () => onUpload!(tp, spec),
          onRemove: onRemove,
          canRemove: canRemove,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(
          key: const ValueKey('teacher.docs.intro'),
          chosen.isEmpty
              ? 'tp28_docs_intro_plain'.tr
              : t('ارفع اللي يطلبه كل تخصص اخترته. ما يشوفها إلا إدارة المنصة، وكل تخصص معتمد ياخذ شارة «موثّق».',
                  'Upload what each specialty you chose asks for. Only the platform\'s reviewers see them, and each approved specialty gets a "Verified" badge.'),
          style: AppType.body(context).copyWith(color: c.textMedium)),
      if (missing.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        TeacherMissingDocsBanner(key: const ValueKey('teacher.docs.missing'), missing: missing),
      ],
      if (common.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        _SpecialtyHeader(title: t('لكل التخصصات', 'For every specialty'), icon: Icons.badge_outlined),
        for (final tp in common.values) ...[typeRow(tp, null), const SizedBox(height: AppSpace.xs)],
      ],
      for (final s in chosen)
        if (s.documents.any((x) => !x.allSpecialties)) ...[
          const SizedBox(height: AppSpace.md),
          _SpecialtyHeader(key: ValueKey('teacher.docs.specialty.${s.key}'), title: s.name, icon: teacherSubjectIcon(s.key)),
          for (final tp in s.documents)
            if (!tp.allSpecialties) ...[typeRow(tp, s.key), const SizedBox(height: AppSpace.xs)],
        ],
      const SizedBox(height: AppSpace.md),
      // with no specialty this is the one document the review needs (the server refuses a profile with none)
      _SpecialtyHeader(
          key: const ValueKey('teacher.docs.other'),
          title: chosen.isEmpty ? 'tp28_docs_own'.tr : t('مستندات أخرى (اختياري)', 'Other documents (optional)'),
          icon: chosen.isEmpty ? Icons.workspace_premium_outlined : Icons.attach_file_rounded),
      Text(chosen.isEmpty ? 'tp28_docs_own_hint'.tr : 'tp28_docs_other_hint'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.xs),
      if (!locked) ...[
        AppDropdown<String>(
          key: const ValueKey('teacher.wizard.doctype'),
          decoration: InputDecoration(labelText: t('نوع المستند', 'Document type')),
          value: otherType,
          items: [for (final d in kTeacherDocTypes) DropdownMenuItem(value: d, child: Text(teacherDocTypeLabel(d), overflow: TextOverflow.ellipsis))],
          onChanged: (v) => onOtherType?.call(v ?? 'other'),
        ),
        const SizedBox(height: AppSpace.sm),
        _DropBox(
          key: const ValueKey('teacher.wizard.adddoc'),
          title: chosen.isEmpty && free.isEmpty ? 'tp28_docs_upload_own'.tr : t('ارفع مستندًا إضافيًا', 'Upload an extra document'),
          busy: busy,
          onTap: busy || uploading != null ? null : onUploadOther,
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      for (final d in free) ...[
        TeacherDocRow(
          doc: d,
          busy: deleting == d.id,
          onRemove: onRemove != null && (canRemove?.call(d) ?? false) ? () => onRemove!(d) : null,
        ),
        const SizedBox(height: AppSpace.xs),
      ],
    ]);
  }
}

class _SpecialtyHeader extends StatelessWidget {
  const _SpecialtyHeader({super.key, required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Semantics(
        header: true,
        child: Row(children: [
          Icon(icon, size: AppIconSize.md, color: c.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark))),
        ]),
      ),
    );
  }
}

/// One required document type: its title and whether it is required, its description, the kinds and size it
/// takes, the files uploaded for it, and Upload (plain values).
class TeacherDocTypeRow extends StatelessWidget {
  const TeacherDocTypeRow({
    super.key,
    required this.type,
    required this.documents,
    this.missing = false,
    this.busy = false,
    this.deleting,
    this.onUpload,
    this.onRemove,
    this.canRemove,
  });

  final TeacherDocType type;
  final List<TeacherDoc> documents;

  /// Still owed (the row is outlined in the warning tone).
  final bool missing;
  final bool busy;
  final int? deleting;
  final VoidCallback? onUpload;
  final ValueChanged<TeacherDoc>? onRemove;
  final bool Function(TeacherDoc doc)? canRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tp = type;
    final done = documents.any((d) => d.status != 'rejected');
    final rules = [
      tp.rulesLabel,
      if (tp.groupKey != null) t('يكفي واحد من هذي المجموعة', 'One of this group is enough'),
    ].join(t('، ', ', '));
    final tag = TeaTag(
      done ? t('مرفوع', 'Uploaded') : (tp.isRequired ? t('مطلوب', 'Required') : t('اختياري', 'Optional')),
      tone: done ? c.kit.ok : (tp.isRequired ? c.kit.warn : null),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(docIcon(tp.iconName), color: missing ? c.kit.warn.ink : AppAreaScope.of(context).ink, size: AppIconSize.md),
          AppSpace.gapXs,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(tp.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              if ((tp.description ?? '').trim().isNotEmpty)
                Text(tp.description!.trim(), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              Text(rules, key: ValueKey('teacher.doctype.rules.${tp.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapXs,
          tag,
        ]),
        for (final d in documents) ...[
          const SizedBox(height: AppSpace.xs),
          TeacherDocRow(
            doc: d,
            busy: deleting == d.id,
            onRemove: onRemove != null && (canRemove?.call(d) ?? false) ? () => onRemove!(d) : null,
          ),
        ],
        if (onUpload != null || busy) ...[
          AppSpace.gapXs,
          _DropBox(
            key: ValueKey('teacher.doctype.upload.${tp.id}'),
            title: done ? t('ارفع ملفًا آخر', 'Upload another file') : t('ارفع الملف', 'Upload the file'),
            busy: busy,
            tight: done,
            onTap: onUpload,
          ),
        ],
      ]),
    );
  }
}

/// The dashed upload box.
class _DropBox extends StatelessWidget {
  const _DropBox({super.key, required this.title, this.busy = false, this.tight = false, this.onTap});
  final String title;
  final bool busy;

  /// One line: a file is already there.
  final bool tight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final icon = busy ? const AppBusySpinner() : Icon(Icons.upload_rounded, size: AppIconSize.lg, color: c.textDark);
    final name = Text(title, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700));
    return Semantics(
      button: true,
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        child: WzDashedBox(
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            child: tight
                ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [icon, AppSpace.gapXs, Flexible(child: name)])
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    icon,
                    AppSpace.gapXs,
                    name,
                    Text(t('الكاميرا أو الصور أو ملف', 'The camera, photos or a file'), textAlign: TextAlign.center, style: AppType.meta(context)),
                  ]),
          ),
        ),
      ),
    );
  }
}
