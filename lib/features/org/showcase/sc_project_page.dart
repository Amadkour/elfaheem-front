// lib/features/org/showcase/sc_project_page.dart — ONE project (SHOWCASE_PLAN §6.3, AppWidth.content):
//
//   ScProjectPage   loads `GET …/projects/{pid}` once and posts the view (fire-and-forget, never blocks the page);
//                   «أعجبني» / «احفظ» flip at once and settle on the server's answer (rolled back on a failure);
//                   «مشاركة» copies the member link `/sc/<org>/<pid>`; ⋯ holds Edit (when the page has [onEdit] and I
//                   may edit) and «سحب موافقتي» (I am on the team and agreed). [embedded] = the detail pane of the
//                   browse split view (no own back button, no Scaffold).
//   ScProjectView   plain values: cover hero with a scrim, title, awards, chips, actions, then «نبذة», «صور المشروع»,
//                   «العرض المرئي», «التقرير», «مشاريع مشابهة» and on the side «الفريق», «بإشراف», «الروابط»,
//                   «التكريم», «التقدير» (only when public or for the team), the counts and the timeline (team /
//                   curators only: the server sends it to them alone). Two columns from AppWidth.reading, one below.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart' show openExternalLink;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import '../../../core/plural.dart';
import '../../admin/admin_common.dart' show t;
import 'sc_api.dart';
import 'sc_cards.dart';
import 'sc_media_view.dart';
import 'sc_models.dart';
import 'sc_texts.dart';

/// «امتياز · 96 / 100» with the score kept left-to-right inside Arabic text (else it reads «100 / 96»).
String scEvaluationText(ScEvaluation e) {
  final lri = String.fromCharCode(0x2066), pdi = String.fromCharCode(0x2069);
  String n(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';
  final score = e.score == null ? '' : (e.outOf == null ? n(e.score!) : '${n(e.score!)} / ${n(e.outOf!)}');
  return [if (e.gradeLabel.isNotEmpty) e.gradeLabel, if (score.isNotEmpty) '$lri$score$pdi'].join(' · ');
}

/// The member link of a project (opened by the app's deep link handler).
String scProjectLink(int orgId, int projectId) => 'https://alfheemacademy.com/app/sc/$orgId/$projectId';  // the web app lives under /app/ (D-270)

class ScProjectPage extends StatefulWidget {
  const ScProjectPage({
    super.key,
    required this.api,
    required this.projectId,
    this.orgId,
    this.initial,
    this.embedded = false,
    this.onEdit,
    this.onOpenProject,
  });

  final ScApi api;
  final int projectId;

  /// For «مشاركة»; null hides it.
  final int? orgId;

  /// The card the list already had: drawn while the page loads.
  final ScCard? initial;
  final bool embedded;

  /// Opens the wizard on this project (the submit package wires it); null = no Edit entry.
  final void Function(ScProject project)? onEdit;

  /// Opens a related project (default: push another project page).
  final ValueChanged<ScCard>? onOpenProject;

  @override
  State<ScProjectPage> createState() => _ScProjectPageState();
}

class _ScProjectPageState extends State<ScProjectPage> {
  ScProject? _p;
  Object? _error;
  bool _liked = false, _saved = false;
  int _likes = 0, _saves = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ScProjectPage old) {
    super.didUpdateWidget(old);
    if (old.projectId != widget.projectId) {
      _p = null;
      _error = null;
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.projectId;
    try {
      final p = await widget.api.project(id);
      if (!mounted || id != widget.projectId) return;
      setState(() {
        _p = p;
        _error = null;
        _liked = p.me.liked || p.card.liked;
        _saved = p.me.saved || p.card.saved;
        _likes = p.card.likesCount;
        _saves = p.card.savesCount;
      });
      if (p.card.status == 'approved') {
        // fire-and-forget: the page never waits for it, and a failure is not the reader's problem
        widget.api.markViewed(id).catchError((Object _) {});
      }
    } catch (e) {
      if (mounted && id == widget.projectId) setState(() => _error = e);
    }
  }

  Future<void> _like() async {
    final want = !_liked;
    final was = (_liked, _likes);
    setState(() {
      _liked = want;
      _likes = (_likes + (want ? 1 : -1)).clamp(0, 1 << 31);
    });
    try {
      final c = await widget.api.setLiked(widget.projectId, want);
      if (mounted) setState(() { _liked = c.liked; _likes = c.likesCount; });
    } catch (e) {
      if (mounted) setState(() { _liked = was.$1; _likes = was.$2; });
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  Future<void> _save() async {
    final want = !_saved;
    final was = (_saved, _saves);
    setState(() {
      _saved = want;
      _saves = (_saves + (want ? 1 : -1)).clamp(0, 1 << 31);
    });
    try {
      final c = await widget.api.setSaved(widget.projectId, want);
      if (mounted) setState(() { _saved = c.saved; _saves = c.savesCount; });
      showAppNotice(want ? t('حُفظ المشروع في «مشاريعي»', 'Saved to My projects') : t('أُزيل من المحفوظات', 'Removed from saved'));
    } catch (e) {
      if (mounted) setState(() { _saved = was.$1; _saves = was.$2; });
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  Future<void> _share() async {
    final org = widget.orgId;
    if (org == null) return;
    await Clipboard.setData(ClipboardData(text: scProjectLink(org, widget.projectId)));
    showAppNotice(t('انتسخ رابط المشروع لأعضاء المؤسسة', 'Project link copied (for members of the organization)'));
  }

  Future<void> _withdrawConsent() async {
    final ok = await appConfirm(context,
        danger: true,
        confirmLabel: t('سحب موافقتي', 'Withdraw my consent'),
        message: t('المشروع بينشال من المعرض ويرجع للفريق للتعديل. تبي تسحب موافقتك على نشره؟',
            'The project leaves the showcase and goes back to the team. Withdraw your consent to publication?'));
    if (!ok) return;
    try {
      final p = await widget.api.consent(widget.projectId, accept: false);
      if (mounted) setState(() => _p = p);
      showAppNotice(t('سُحبت موافقتك', 'Your consent was withdrawn'));
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  void _openRelated(ScCard card) {
    if (widget.onOpenProject != null) return widget.onOpenProject!(card);
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/showcase/project/${card.id}'),
      builder: (_) => ScProjectPage(api: widget.api, projectId: card.id, orgId: widget.orgId, initial: card, onEdit: widget.onEdit),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final Widget body;
    if (p != null) {
      final me = p.me;
      body = ScProjectView(
        project: p,
        liked: _liked,
        saved: _saved,
        likes: _likes,
        saves: _saves,
        embedded: widget.embedded,
        onLike: _like,
        onSave: _save,
        onShare: widget.orgId == null ? null : _share,
        onEdit: widget.onEdit != null && me.canEdit ? () => widget.onEdit!(p) : null,
        onWithdrawConsent: me.myConsent == 'accepted' && p.card.status != 'draft' ? _withdrawConsent : null,
        onOpenMedia: (m) => openScMedia(context, widget.api, p.id, m),
        onOpenRelated: _openRelated,
        onOpenLink: (l) => openExternalLink(l.url),
      );
    } else if (_error != null) {
      body = Center(
        child: AppErrorState(message: appErrorMessage(_error), onRetry: () {
          setState(() => _error = null);
          _load();
        }),
      );
    } else {
      body = ScProjectSkeleton(card: widget.initial, embedded: widget.embedded);
    }
    if (widget.embedded) return body;
    return Scaffold(backgroundColor: context.colors.background, body: SafeArea(bottom: false, child: body));
  }
}

/// The page while it loads: the card's cover and title when the list had them, bones for the rest.
class ScProjectSkeleton extends StatelessWidget {
  const ScProjectSkeleton({super.key, this.card, this.embedded = false});

  final ScCard? card;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final c = card;
    return SingleChildScrollView(
      child: AppWidthBox(
        width: AppWidth.content,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: AppSpace.md),
          if (!embedded) const Align(alignment: AlignmentDirectional.centerStart, child: AppBackButton()),
          const SizedBox(height: AppSpace.sm),
          if (c != null) ScCover.of(c, aspect: 16 / 9, radius: BorderRadius.circular(AppRadius.block))
          else AspectRatio(aspectRatio: 16 / 9, child: AppSkeletonBox(radius: AppRadius.block, height: double.infinity)),
          const SizedBox(height: AppSpace.lg),
          if (c != null)
            Text(c.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.headline(context))
          else
            const AppSkeletonBox(width: AppWidth.control, height: AppSpace.lg),
          const SizedBox(height: AppSpace.lg),
          const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero),
        ]),
      ),
    );
  }
}

/// The project page, plain values.
class ScProjectView extends StatelessWidget {
  const ScProjectView({
    super.key,
    required this.project,
    this.liked = false,
    this.saved = false,
    this.likes = 0,
    this.saves = 0,
    this.embedded = false,
    this.onLike,
    this.onSave,
    this.onShare,
    this.onEdit,
    this.onWithdrawConsent,
    this.onOpenMedia,
    this.onOpenRelated,
    this.onOpenLink,
  });

  final ScProject project;
  final bool liked, saved;
  final int likes, saves;
  final bool embedded;
  final VoidCallback? onLike, onSave, onShare, onEdit, onWithdrawConsent;
  final ValueChanged<ScMedia>? onOpenMedia;
  final ValueChanged<ScCard>? onOpenRelated;
  final ValueChanged<ScLink>? onOpenLink;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= AppWidth.reading.max;
      final main = _main(context);
      final side = _side(context);
      return SingleChildScrollView(
        key: const ValueKey('sc.project.scroll'),
        child: AppWidthBox(
          width: AppWidth.content,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xxl),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _hero(context, wide),
              const SizedBox(height: AppSpace.lg),
              _head(context, wide),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: main)),
                  const SizedBox(width: AppSpace.xl),
                  Expanded(flex: 2, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: side)),
                ])
              else ...[
                ...main.take(1),
                ...side,
                ...main.skip(1),
              ],
            ]),
          ),
        ),
      );
    });
  }

  ScCard get _c => project.card;

  Widget _hero(BuildContext context, bool wide) {
    final c = context.colors;
    final award = _c.topAward;
    return Stack(children: [
      ScCover.of(_c, aspect: wide ? 21 / 9 : 16 / 9, radius: BorderRadius.circular(AppRadius.block)),
      // a soft scrim at the top keeps the back button and the ribbon readable on any picture
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: AppTouch.primary * 2,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.block)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.blockInk.withValues(alpha: 0.38), c.blockInk.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
      ),
      PositionedDirectional(
        top: AppSpace.sm,
        start: AppSpace.sm,
        end: AppSpace.sm,
        child: Row(children: [
          if (!embedded) const AppBackButton(onHero: true),
          Expanded(
            child: award == null
                ? const SizedBox.shrink()
                : Align(alignment: AlignmentDirectional.centerEnd, child: ScAwardRibbon.of(award)),
          ),
        ]),
      ),
    ]);
  }

  Widget _head(BuildContext context, bool wide) {
    final c = context.colors;
    final chips = <(IconData, String)>[
      if (_c.programTitle.isNotEmpty) (Icons.account_tree_rounded, _c.programTitle),
      if (_c.levelLabel.isNotEmpty) (Icons.school_rounded, _c.levelLabel),
      if (_c.year > 0) (Icons.event_rounded, scYearLabel(_c.year)),
      if (project.courseTitle.isNotEmpty) (Icons.menu_book_rounded, t('المقرر: ${project.courseTitle}', 'Course: ${project.courseTitle}')),
    ];
    final menu = <(String, IconData, VoidCallback, bool)>[
      if (onEdit != null) (t('تعديل المشروع', 'Edit project'), Icons.edit_rounded, onEdit!, false),
      if (onWithdrawConsent != null) (t('سحب موافقتي', 'Withdraw my consent'), Icons.undo_rounded, onWithdrawConsent!, true),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_c.status != 'approved') ...[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusBadge(label: _c.statusLabel, tone: _c.status == 'changes' || _c.status == 'rejected' ? AppTone.warning : AppTone.info),
        ),
        const SizedBox(height: AppSpace.xs),
      ],
      Text(_c.title, style: (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.textDark)),
      if (_c.summary.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text(_c.summary, style: AppType.body(context).copyWith(color: c.textMedium)),
      ],
      if (_c.awards.length > 1) ...[
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final a in _c.awards) ScAwardRibbon.of(a)]),
      ],
      if (chips.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final (icon, label) in chips) ScInfoChip(label: label, icon: icon),
        ]),
      ],
      const SizedBox(height: AppSpace.md),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _Toggle(
          key: const ValueKey('sc.project.like'),
          on: liked,
          icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: '${t('أعجبني', 'Like')} · ${appCompactNumber(likes)}',
          onTap: onLike,
          danger: true,
        ),
        _Toggle(
          key: const ValueKey('sc.project.save'),
          on: saved,
          icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          label: saved ? t('محفوظ', 'Saved') : t('احفظ', 'Save'),
          onTap: onSave,
        ),
        if (onShare != null)
          _Toggle(key: const ValueKey('sc.project.share'), on: false, icon: Icons.ios_share_rounded, label: t('مشاركة', 'Share'), onTap: onShare),
        if (menu.isNotEmpty)
          PopupMenuButton<int>(
            key: const ValueKey('sc.project.more'),
            tooltip: t('المزيد', 'More'),
            icon: Icon(Icons.more_horiz_rounded, color: c.textMedium),
            onSelected: (i) => menu[i].$3(),
            itemBuilder: (_) => [
              for (var i = 0; i < menu.length; i++)
                PopupMenuItem<int>(
                  value: i,
                  height: AppTouch.min,
                  child: Row(children: [
                    Icon(menu[i].$2, size: AppIconSize.md, color: menu[i].$4 ? c.danger : c.textMedium),
                    const SizedBox(width: AppSpace.sm),
                    Flexible(child: Text(menu[i].$1, style: AppType.row(context).copyWith(color: menu[i].$4 ? c.danger : c.textDark))),
                  ]),
                ),
            ],
          ),
      ]),
    ]);
  }

  List<Widget> _main(BuildContext context) {
    final c = context.colors;
    final text = project.description.trim().isNotEmpty ? project.description.trim() : _c.summary;
    final video = project.video, pdf = project.pdf;
    return [
      if (text.isNotEmpty)
        AppSection(
          title: t('نبذة', 'About'),
          child: SelectableText(text, style: AppType.body(context).copyWith(color: c.textDark, height: 1.7)),
        ),
      if (project.images.isNotEmpty) AppSection(title: t('صور المشروع', 'Pictures'), child: ScGallery(images: project.images)),
      if (video != null)
        AppSection(
          title: t('العرض المرئي', 'Video'),
          child: ScVideoTile(media: video, onPlay: onOpenMedia == null ? null : () => onOpenMedia!(video)),
        ),
      if (pdf != null)
        AppSection(
          title: t('التقرير', 'Report'),
          child: ScReportCard(media: pdf, onOpen: onOpenMedia == null ? null : () => onOpenMedia!(pdf)),
        ),
      if (project.related.isNotEmpty)
        AppSection(
          title: t('مشاريع مشابهة', 'Similar projects'),
          child: ScShelfView(title: '', items: project.related, onOpen: onOpenRelated),
        ),
      if (project.timeline.isNotEmpty)
        AppSection(title: t('سجل المشروع', 'Project history'), child: _Timeline(events: project.timeline)),
    ];
  }

  List<Widget> _side(BuildContext context) {
    final eval = project.evaluation;
    final links = [for (final l in project.links) if (l.valid) l];
    return [
      AppSection(
        title: t('الفريق', 'Team'),
        subtitle: _c.teamLine.isEmpty ? null : _teamCount(project.team.isEmpty ? _c.students.length : project.team.length),
        child: AppCard(child: _People(people: project.team.isEmpty ? _c.students : project.team)),
      ),
      if (project.supervisors.isNotEmpty || (_c.supervisorName ?? '').isNotEmpty)
        AppSection(
          title: t('بإشراف', 'Supervised by'),
          child: AppCard(
            child: _People(
              people: project.supervisors.isNotEmpty
                  ? project.supervisors
                  : [ScMember(userId: 0, name: _c.supervisorName!, kind: 'supervisor')],
            ),
          ),
        ),
      if (links.isNotEmpty)
        AppSection(
          title: t('الروابط', 'Links'),
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Column(children: [
              for (final l in links)
                _Row(
                  icon: _linkIcon(l.kind),
                  title: l.label.isNotEmpty ? l.label : scLinkKindLabel(l.kind),
                  subtitle: Uri.tryParse(l.url)?.host ?? '',
                  trailing: Icons.open_in_new_rounded,
                  onTap: onOpenLink == null ? null : () => onOpenLink!(l),
                ),
            ]),
          ),
        ),
      if (_c.awards.isNotEmpty)
        AppSection(
          title: t('التكريم', 'Awards'),
          child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final a in _c.awards) ScAwardRibbon.of(a)]),
        ),
      if (!eval.isEmpty && (eval.public || project.me.onTeam || project.me.canCurate))
        AppSection(
          title: t('التقدير', 'Evaluation'),
          child: AppBlock(
            tone: AppBlockTone.gold,
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(children: [
              const Icon(Icons.grade_rounded, size: AppIconSize.lg),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(scEvaluationText(eval), style: AppType.section(context))),
              if (!eval.public) ...[
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text(t('غير معلن', 'Private'), style: AppType.meta(context))),
              ],
            ]),
          ),
        ),
      AppSection(
        title: t('أرقام', 'Numbers'),
        child: Row(children: [
          Expanded(child: _Figure(icon: Icons.visibility_rounded, value: _c.viewsCount, label: t('مشاهدة', 'Views'))),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: _Figure(icon: Icons.favorite_rounded, value: likes, label: t('إعجاب', 'Likes'))),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: _Figure(icon: Icons.bookmark_rounded, value: saves, label: t('حفظ', 'Saves'))),
        ]),
      ),
    ];
  }

  static String _teamCount(int n) => countText(n,
      ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');

  static IconData _linkIcon(String kind) => switch (kind) {
        'repo' => Icons.code_rounded,
        'demo' => Icons.rocket_launch_rounded,
        'video' => Icons.smart_display_rounded,
        'design' => Icons.design_services_rounded,
        _ => Icons.link_rounded,
      };
}

/// «أعجبني» / «احفظ»: a pill that is tinted while on.
class _Toggle extends StatelessWidget {
  const _Toggle({super.key, required this.on, required this.icon, required this.label, this.onTap, this.danger = false});

  final bool on;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = danger ? c.danger : c.primary;
    final tint = appTintOn(context, tone);
    final ink = on ? appInkOn(context, tone, tint) : c.textDark;
    return Semantics(
      button: true,
      toggled: on,
      child: Material(
        color: on ? tint : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: on ? tint : c.divider, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: AppIconSize.md, color: on ? ink : (danger ? c.danger : c.textMedium)),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Team members / supervisors; a hidden member reads «عضو في الفريق» with a lock, never a name.
class _People extends StatelessWidget {
  const _People({required this.people});

  final List<ScMember> people;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return Text(t('ما فيه أعضاء ظاهرين', 'No members shown'), style: AppType.meta(context));
    }
    final c = context.colors;
    return Column(children: [
      for (var i = 0; i < people.length; i++) ...[
        if (i > 0) Divider(height: AppSpace.md, color: c.divider),
        Row(children: [
          _Avatar(member: people[i]),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(people[i].displayName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppType.row(context).copyWith(color: people[i].nameShown ? c.textDark : c.textMedium)),
              if (people[i].roleLabel.isNotEmpty)
                Text(people[i].roleLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        ]),
      ],
    ]);
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.member});

  final ScMember member;

  static const double size = AppTouch.min - AppSpace.xs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final url = member.nameShown ? (member.avatar ?? '') : '';
    final name = member.name.trim();
    final initial = member.nameShown && name.isNotEmpty ? name.characters.first : '';
    final tint = appTintOn(context, c.primary);
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: ClipOval(
          child: url.isNotEmpty
              ? AppNetworkImage(url: url)
              : ColoredBox(
                  color: tint,
                  child: Center(
                    child: initial.isEmpty
                        ? Icon(member.nameShown ? Icons.person_rounded : Icons.lock_outline_rounded,
                            size: AppIconSize.md, color: appInkOn(context, c.primary, tint))
                        : Text(initial, style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, c.primary, tint))),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.subtitle = '', this.trailing, this.onTap});

  final IconData icon;
  final String title, subtitle;
  final IconData? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
          child: Row(children: [
            Icon(icon, size: AppIconSize.md, color: c.primary),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
            if (trailing != null) Icon(trailing, size: AppIconSize.sm, color: c.textLight),
          ]),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.icon, required this.value, required this.label});

  final IconData icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: AppIconSize.sm, color: c.textMedium),
        const SizedBox(height: AppSpace.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(appCompactNumber(value), style: AppType.figure(context)),
        ),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ]),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.events});

  final List<ScEvent> events;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < events.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Icon(Icons.circle, size: AppSpace.xs, color: i == 0 ? c.primary : c.divider),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(events[i].label, style: AppType.row(context)),
                Text(
                  [
                    if (events[i].actorName.isNotEmpty) events[i].actorName,
                    if (events[i].at != null) AppTime.dateTime(events[i].at!),
                  ].join(' · '),
                  style: AppType.meta(context),
                ),
                if (events[i].note.isNotEmpty) Text(events[i].note, style: AppType.body(context).copyWith(color: c.textMedium)),
              ]),
            ),
          ]),
        ],
      ]),
    );
  }
}
