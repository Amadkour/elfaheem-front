// ─────────────────────────────────────────────────────────────────────────────
// features/courses/student/components/course_instractor_profile.dart
// ─────────────────────────────────────────────────────────────────────────────
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/rating_widget.dart';
import 'package:flutter_education_app/features/auth/teacher_document_model.dart';
import 'package:flutter_education_app/features/auth/teacher_document_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/courses/teacher/component/teacher_stats.dart';
import 'package:flutter_education_app/features/home/teacher/home_screen.dart';
import 'package:flutter_education_app/features/profile/instructor_courses_section.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show kStuSide;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf, courseToneKeyOf;
import '../../design/app_async.dart';

// ─────────────────────────────────────────────────────────────────────────────
// SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class InstructorProfileScreen extends StatefulWidget {
  final TeacherProfileData teacher;
  final TeacherStats? stats;
  final bool studentView;

  const InstructorProfileScreen({
    super.key,
    required this.teacher,
    this.studentView = true,
    this.stats,
  });

  @override
  State<InstructorProfileScreen> createState() =>
      _InstructorProfileScreenState();
}

class _InstructorProfileScreenState extends State<InstructorProfileScreen> {
  /// The teacher's public, personal courses (GET /courses?teacher_id=…&scope=personal), page by page.
  late final InstructorCoursesController _courses =
      InstructorCoursesController(teacherId: widget.teacher.id);

  @override
  void initState() {
    super.initState();
    _courses.load();

    // Load approved public docs for this teacher
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TeacherDocumentProvider>().loadPublicDocuments(
        widget.teacher.id,
      );
    });
  }

  @override
  void dispose() {
    _courses.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.teacher;
    final hero = ParentComponent(
      featureKey: 'instructor.profile_card',
      child: _InstructorHero(teacher: t),
    );
    final about = _AboutSection(teacher: t);
    final main = <Widget>[
      AppCard(padding: const EdgeInsets.all(AppSpace.lg), child: InstructorCoursesBlock(controller: _courses)),
      _DocumentsSection(teacherId: t.id),
      // the teacher's own preview has no rating form: nothing to show under the heading
      if (widget.studentView) _RatingSection(teacher: t, studentView: widget.studentView),
      if (widget.stats != null)
        ParentComponent(
          featureKey: 'instructor.teacher_stats',
          child: Padding(padding: const EdgeInsets.only(top: AppSpace.md), child: StatsRow(stats: widget.stats!, isFull: true)),
        ),
    ];
    return SdArea(
      area: AppArea.learn,
      child: BasePage(
        key: const ValueKey('course_instructor'),
        width: AppWidth.content,
        appBar: ScreenAppBar(title: t.name),
        child: LayoutBuilder(builder: (ctx, box) {
          final wide = box.maxWidth >= Breakpoints.desktop;
          Widget stack(List<Widget> xs) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final x in xs) x,
              ]);
          final Widget content = wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: stack(main)),
                  const SizedBox(width: AppSpace.md),
                  SizedBox(width: kStuSide, child: about),
                ])
              : stack([about, const SizedBox(height: AppSpace.md), ...main]);
          return SdHeroList(hero: hero, width: AppWidth.wide, children: [content]);
        }),
      ),
    );
  }

}

// ─────────────────────────────────────────────────────────────────────────────
// HERO  (Stu2Teachers `screen=profile`: the learn hero, the initial on the subject colour or the photo, glass figures)
// ─────────────────────────────────────────────────────────────────────────────

class _InstructorHero extends StatelessWidget {
  final TeacherProfileData teacher;

  const _InstructorHero({required this.teacher});

  @override
  Widget build(BuildContext context) {
    final tp = teacher.teacherProfile;
    final spec = (AppConfig.lang == 'ar' ? tp?.specialization?.nameAr : tp?.specialization?.nameEn) ?? '';
    final stats = !AppConfig.disableList.contains('instructor.stats')
        ? [
            if (tp != null) AppHeroStat(value: appDigits('${tp.experienceYears}'), label: 'experience'.tr),
            if (tp != null) AppHeroStat(value: _payment(tp.paymentType), label: 'pricing'.tr),
            AppHeroStat(value: appDigits('${teacher.createdAt.year}'), label: 'joined'.tr),
          ]
        : const <AppHeroStat>[];
    return AppHero(
      kicker: teacher.isVerified ? 'verified'.tr : null,
      kickerPill: true,
      title: teacher.name,
      subtitle: spec.isEmpty ? null : spec,
      leading: InstructorAvatar(teacher: teacher, size: AppHero.leadingSize(false), canOpen: false),
      leadingWide: AppDashSize.avatar + AppSpace.lg,
      icon: Icons.person_outline_rounded,
      stats: stats,
    );
  }

  /// The server's word ("free", "paid") in the app's language.
  static String _payment(String s) => s == 'free' || s == 'paid' ? s.tr : s;
}

// ─────────────────────────────────────────────────────────────────────────────
// AVATAR
// ─────────────────────────────────────────────────────────────────────────────

class InstructorAvatar extends StatelessWidget {
  final TeacherProfileData teacher;
  final double size;
  final bool canOpen;
  final bool showTitle;
  final bool showImage;

  const InstructorAvatar({
    super.key,
    required this.teacher,
    required this.size,
    required this.canOpen,
    this.showTitle = false,
    this.showImage = true,
  });

  @override
  Widget build(BuildContext context) => ParentComponent(
    featureKey: 'instructor.avatar',
    child: _featureContent(context),
  );

  Widget _featureContent(BuildContext context) {
    final c = context.colors;
    final spec = teacher.teacherProfile?.specialization;
    final en = courseSubjectKeyOf(spec?.nameEn ?? '');
    final sub = c.kit.subject(courseToneKeyOf(en != 'other' ? en : courseSubjectKeyOf(spec?.nameAr ?? ''), seed: teacher.name));
    // the hero's own avatar is a rounded tile like the teachers page; a small one in a list is a circle
    final radius = canOpen ? BorderRadius.circular(size) : BorderRadius.circular(AppRadius.tile);
    final photo = (teacher.imageUrl ?? '').isNotEmpty;
    Widget w = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: canOpen ? c.divider : c.heroGlassBorder, width: canOpen ? AppBorder.hairline : AppBorder.focus),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: photo
            ? AppNetworkImage(
                url: teacher.imageUrl!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                enableFullscreen: !canOpen,
                heroTag: 'instructor_avatar_${teacher.id}-${DateTime.timestamp()}',
              )
            : Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [sub.tone.color.withValues(alpha: .75), sub.tone.color]),
                ),
                child: Text(
                  teacher.initials,
                  style: AppType.headline(context).copyWith(color: sub.fg),
                ),
              ),
      ),
    );

    if (showTitle) {
      w = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showImage) ...[w, const SizedBox(width: AppSpace.xs)],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(teacher.name, style: AppType.row(context).copyWith(color: c.textDark), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (canOpen) ...[
                      const SizedBox(width: AppSpace.xxs),
                      Icon(Icons.open_in_new, size: AppIconSize.xs, color: c.primary),
                    ],
                  ],
                ),
                if (teacher.teacherProfile != null)
                  Text(
                    '${teacher.teacherProfile!.experienceYears} ${'experience'.tr}',
                    style: AppType.meta(context).copyWith(color: c.textMedium),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      );
    }

    if (canOpen) {
      return InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => InstructorProfileScreen(teacher: teacher)),
        ),
        child: w,
      );
    }
    return w;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BADGES ROW
// ─────────────────────────────────────────────────────────────────────────────

class _BadgesRow extends StatelessWidget {
  final TeacherProfileData teacher;

  const _BadgesRow({required this.teacher});

  @override
  Widget build(BuildContext context) => ParentComponent(
    featureKey: 'instructor.badges',
    child: _featureContent(context),
  );

  Widget _featureContent(BuildContext context) {
    final badges = <_BadgeData>[
      if (teacher.isVerified)
        _BadgeData(icon: Icons.verified_rounded, label: 'verified'.tr, tone: AppTone.brand),
      if (teacher.isActive)
        _BadgeData(icon: Icons.circle, label: 'active'.tr, tone: AppTone.success),
      if (teacher.teacherProfile?.paymentType == 'free')
        _BadgeData(icon: Icons.auto_awesome_rounded, label: 'free'.tr, tone: AppTone.neutral),
      if (teacher.teacherProfile?.teachingType == 'both')
        _BadgeData(icon: Icons.devices_rounded, label: 'live_and_recorded'.tr, tone: AppTone.neutral)
      else if (teacher.teacherProfile?.teachingType == 'live')
        _BadgeData(icon: Icons.wifi_tethering_rounded, label: 'live_only'.tr, tone: AppTone.neutral)
      else if (teacher.teacherProfile?.teachingType == 'recorded')
        _BadgeData(icon: Icons.videocam_rounded, label: 'record'.tr, tone: AppTone.neutral),
    ];

    return Wrap(
      alignment: WrapAlignment.start,
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      children: badges.map((b) => _Badge(data: b)).toList(),
    );
  }
}

class _BadgeData {
  final IconData icon;
  final String label;
  final AppTone tone;

  const _BadgeData({
    required this.icon,
    required this.label,
    required this.tone,
  });
}

/// A badge on the hero block: a paper pill on a warm hairline, the glyph in its meaning's ink, the label in ink.
class _Badge extends StatelessWidget {
  final _BadgeData data;

  const _Badge({required this.data});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: AppIconSize.xl),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(data.icon, color: appToneInk(context, data.tone), size: AppIconSize.xs),
          const SizedBox(width: AppSpace.xxs),
          Flexible(
            child: Text(
              data.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: c.textDark),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ABOUT
// ─────────────────────────────────────────────────────────────────────────────

/// "About": the heading, the bio and the teacher's badges in one card.
class _AboutSection extends StatelessWidget {
  final TeacherProfileData teacher;

  const _AboutSection({required this.teacher});

  @override
  Widget build(BuildContext context) => ParentComponent(
        featureKey: 'instructor.about',
        child: _SectionCard(
          icon: Icons.info_rounded,
          title: 'about'.tr,
          children: [_AboutText(teacher: teacher), const SizedBox(height: AppSpace.md), _BadgesRow(teacher: teacher)],
        ),
      );
}

class _AboutText extends StatefulWidget {
  final TeacherProfileData teacher;

  const _AboutText({required this.teacher});

  @override
  State<_AboutText> createState() => _AboutTextState();
}

class _AboutTextState extends State<_AboutText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final about = widget.teacher.teacherProfile?.about;
    final hasAbout = about != null && about.isNotEmpty;
    final text = hasAbout ? about : 'no_bio_hint'.tr;
    final style = AppType.body(context).copyWith(
      height: 1.7,
      color: hasAbout ? c.textDark : c.textMedium,
      fontStyle: hasAbout ? null : FontStyle.italic,
    );

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // the card grows from where it is to the whole text and back (interruptible)
          AnimatedSize(
            duration: AppMotion.of(context).slow,
            curve: AppEase.out,
            alignment: AlignmentDirectional.topStart,
            child: Text(
              text,
              maxLines: _expanded ? null : 3,
              overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (text.length > 120) ...[
            const SizedBox(height: AppSpace.xs),
            AppButton.ghost(
              size: AppButtonSize.sm,
              label: _expanded ? 'show_less'.tr : 'show_more'.tr,
              trailingIcon: _expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              onPressed: () => setState(() => _expanded = !_expanded),
            ),
          ],
        ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DOCUMENTS SECTION
// ─────────────────────────────────────────────────────────────────────────────

class _DocumentsSection extends StatelessWidget {
  final int teacherId;

  const _DocumentsSection({required this.teacherId});

  @override
  Widget build(BuildContext context) => ParentComponent(
    featureKey: 'instructor.documents',
    child: _featureContent(context),
  );

  Widget _featureContent(BuildContext context) {
    final provider = context.watch<TeacherDocumentProvider>();
    final docs = provider.publicDocs;

    // most teachers have none: the card appears when there is something in it, no loader gap before
    if (provider.isLoadingPublic || docs.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: _SectionCard(
        icon: Icons.workspace_premium_rounded,
        title: 'verified_documents'.tr,
        children: [
          for (final (i, doc) in docs.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.sm), _DocumentCard(doc: doc)],
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  final TeacherDocumentModel doc;

  const _DocumentCard({required this.doc});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final well = appTintOn(context, c.primary, surface: c.cardBg);

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(
              children: [
                // Icon well
                Container(
                  width: AppTouch.min - AppSpace.xxs,
                  height: AppTouch.min - AppSpace.xxs,
                  decoration: BoxDecoration(color: well, borderRadius: AppRadius.chipAll),
                  child: Icon(
                    doc.isPdf
                        ? Icons.picture_as_pdf_rounded
                        : Icons.image_rounded,
                    color: appInkOn(context, c.primary, well),
                    size: AppIconSize.md,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),

                // Title + status
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doc.title, style: AppType.bodyStrong(context)),
                      const SizedBox(height: AppSpace.xxs),
                      // the real review status: the teacher (and reviewing admins) also get pending / rejected
                      // documents here; everyone else gets approved ones only
                      Wrap(
                        spacing: AppSpace.xs,
                        runSpacing: AppSpace.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DocStatusBadge(status: doc.status),
                          Text(_fmtDate(doc.uploadedAt), style: AppType.meta(context)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Image preview (for image docs)
          if (doc.isImage)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
              child: _DocImagePreview(url: doc.fileUrl),
            ),

          // PDF chip (for pdf docs)
          if (doc.isPdf)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
              child: _PdfChip(
                fileName: doc.fileName ?? 'document.pdf',
                fileUrl: doc.fileUrl,
              ),
            ),
        ],
      ),
    );
  }

  String _fmtDate(DateTime d) => AppTime.date(d);
}

/// A teacher document's review status as a small pill: approved → "Verified", pending → "Pending review",
/// rejected → "Rejected". Unknown values show as pending (never as verified).
class DocStatusBadge extends StatelessWidget {
  const DocStatusBadge({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, AppTone tone, String label) = switch (status) {
      'approved' => (Icons.verified_rounded, AppTone.success, 'verified'.tr),
      'rejected' => (Icons.cancel_rounded, AppTone.danger, 'doc_rejected'.tr),
      _ => (Icons.hourglass_top_rounded, AppTone.warning, 'doc_pending'.tr),
    };
    return AppStatusBadge(label: label, tone: tone, icon: icon, dense: true);
  }
}

// ── Tappable full-screen image preview ───────────────────────────────────────

class _DocImagePreview extends StatelessWidget {
  final String url;

  const _DocImagePreview({required this.url});

  /// The preview's height, and the broken-image placeholder's.
  static const double _height = 180, _brokenHeight = 100;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: () => _openFullscreen(context),
      child: Hero(
        tag: 'doc_$url',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: Image.network(
            url,
            width: double.infinity,
            height: _height,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: double.infinity,
              height: _brokenHeight,
              decoration: BoxDecoration(
                color: c.inputBg,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Icon(
                Icons.broken_image_rounded,
                size: AppIconSize.xl,
                color: c.textLight,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openFullscreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: context.colors.heroShade,
          appBar: AppBar(
            backgroundColor: context.colors.heroShade,
            automaticallyImplyLeading: false,
            leading: const AppBackButton(onHero: true),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Hero(
                tag: 'doc_$url',
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A PDF document: a paper chip on a hairline, the file glyph in the danger tone made legible, opens the file.
class _PdfChip extends StatelessWidget {
  final String fileName;
  final String fileUrl;

  const _PdfChip({required this.fileName, required this.fileUrl});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        side: BorderSide(color: c.divider, width: AppBorder.hairline),
      ),
      child: AppAsyncTap(onTap: () async {
          await openExternalLink(fileUrl);
        }, builder: (busy, run) => InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: run,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.picture_as_pdf_rounded, size: AppIconSize.sm, color: c.blockAccentInk(c.danger, c.cardBg)),
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(fileName, style: AppType.label(context).copyWith(color: c.textDark), overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ),
      )),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RATING SECTION
// ─────────────────────────────────────────────────────────────────────────────

class _RatingSection extends StatelessWidget {
  final TeacherProfileData teacher;
  final bool studentView;

  const _RatingSection({required this.teacher, required this.studentView});

  @override
  Widget build(BuildContext context) => ParentComponent(
    featureKey: 'instructor.rating',
    child: _featureContent(context),
  );

  Widget _featureContent(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: _SectionCard(
        icon: Icons.star_half_rounded,
        title: 'ratings_and_reviews'.tr,
        children: [
          RatingWidget(
            type: RateType.doctor,
            sourceId: teacher.id.toString(),
            canEdit: studentView,
            compact: studentView,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION HEADER
// ─────────────────────────────────────────────────────────────────────────────

/// A white card with its heading inside (Stu2Teachers `screen=profile`).
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.icon, required this.title, required this.children});

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_SectionHeader(icon: icon, title: title), ...children]),
      );
}

/// The heading inside a section card: the section face in ink after a quiet glyph.
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: AppSpace.sectionHead.bottom),
      child: Row(
        children: [
          Icon(icon, color: c.textMedium, size: AppIconSize.md),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Semantics(
              header: true,
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LOADING SKELETON  (unchanged from original)
// ─────────────────────────────────────────────────────────────────────────────

class _LoadingSkeleton extends StatefulWidget {
  @override
  State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<_LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _shimmer;

  @override
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _shimmer = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedBuilder(
      animation: _shimmer,
      builder: (_, _) {
        final color = Color.lerp(c.divider, c.inputBg, _shimmer.value)!;
        return SingleChildScrollView(
          child: Column(
            children: [
              Container(height: 300, decoration: BoxDecoration(color: color)),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: List.generate(
                        3,
                            (_) => Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            height: 80,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: c.brMedium,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 100,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: c.brMedium,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 180,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: c.brMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
