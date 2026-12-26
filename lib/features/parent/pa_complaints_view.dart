// lib/features/parent/pa_complaints_view.dart — the parent's "Complaints and support" (Pa2Shared `screen=complaints`):
// the parent's hero, a new complaint written in place (kind, about which child, title, details, a file) and "My
// complaints" beside it. ComplaintsHubPage keeps the list, opening a row and the complaint to an organization; a sent
// one is the same POST /complaints as the full form's.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_inputs.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_attachement_widgets.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_model.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_model.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_widgets.dart' show hubStatusLabel;
import 'package:provider/provider.dart';

import 'pa_kit.dart';

class PaComplaintsView extends StatelessWidget {
  const PaComplaintsView({
    super.key,
    required this.rows,
    required this.loading,
    required this.failed,
    required this.onOpen,
    required this.onSent,
    required this.onRefresh,
    this.onOrganization,
    this.onFullForm,
  });

  final List<HubRow> rows;
  final bool loading, failed;
  final ValueChanged<HubRow> onOpen;
  final VoidCallback onSent;
  final Future<void> Function() onRefresh;

  /// A complaint to one of my organizations (its own form); null = I am in none.
  final VoidCallback? onOrganization;

  /// The long form (a course or a teacher by name, the priority, a suggested solution).
  final VoidCallback? onFullForm;

  @override
  Widget build(BuildContext context) {
    final kids = PaKids.maybeOf(context)?.kids ?? const <PaKid>[];
    final mine = AppCard(
      title: paT('شكاواي', 'My complaints'),
      action: rows.isEmpty ? null : Flexible(flex: 0, child: AppStatusBadge(label: appDigits('${rows.length}'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (failed && !loading) ...[
          AppBanner(icon: Icons.cloud_off_rounded, text: paT('ما قدرنا نحمّل القائمة كاملة.', 'The list could not be loaded in full.'), color: context.colors.warning),
          const SizedBox(height: AppSpace.sm),
        ],
        if (loading && rows.isEmpty)
          const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
        else if (rows.isEmpty)
          Text(paT('ما أرسلت أي شكوى للحين.', 'You have not sent a complaint yet.'), style: AppType.meta(context))
        else
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) Divider(height: AppSpace.lg, color: context.colors.kit.line),
            PaComplaintRow(row: r, onTap: () => onOpen(r)),
          ],
      ]),
    );
    return PaHeroPage(
      onRefresh: onRefresh,
      band: kids.length > 1 ? const PaSwitcherBand() : null,
      hero: PaHero(
        kicker: paT('الشكاوى والدعم', 'Complaints and support'),
        title: paT('وش صار؟ حنا نسمعك', 'What happened? We are listening'),
        subtitle: paT('نردّ عليك بالعادة خلال يوم عمل، وتتابع الشكوى من هنا.', 'We usually answer within a working day, and you follow it here.'),
      ),
      body: PaColumns(startFlex: 2, endFlex: 1, start: [
        ChangeNotifierProvider<ComplaintProvider>(
          create: (_) => ComplaintProvider(),
          child: PaComplaintForm(kids: kids, onSent: onSent, onOrganization: onOrganization, onFullForm: onFullForm),
        ),
      ], end: [mine]),
    );
  }
}

/// One of my complaints: its number and state, the title, the kind and the day; what support answered under it.
class PaComplaintRow extends StatelessWidget {
  const PaComplaintRow({super.key, required this.row, required this.onTap});

  final HubRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = switch (row.status) {
      HubStatus.resolved => AppTone.success,
      HubStatus.closed => AppTone.neutral,
      HubStatus.open => AppTone.info,
      _ => AppTone.warning,
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(appDigits(row.ref ?? '#${row.id}'), style: AppType.meta(context))),
          AppStatusBadge(label: hubStatusLabel(row.status, mine: true), tone: tone),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Row(children: [
          Expanded(child: Text(row.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700))),
          if (row.unread) ...[
            const SizedBox(width: AppSpace.xs),
            AppStatusBadge(label: paT('رد جديد', 'New reply'), tone: AppTone.danger),
          ],
        ]),
        Text(
          [PaComplaintForm.kindLabel(row.category), AppTime.date(row.createdAt, pattern: 'd MMMM')].where((x) => x.isNotEmpty).join(paT('، ', ', ')),
          style: AppType.meta(context),
        ),
        if (row.lastReply != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: AppSpace.xs),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(color: context.colors.kit.well, borderRadius: AppRadius.controlAll),
            child: Text('${paT('رد الدعم: ', 'Support: ')}${row.lastReply}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ),
      ]),
    );
  }
}

class PaComplaintForm extends StatefulWidget {
  const PaComplaintForm({super.key, required this.kids, required this.onSent, this.onOrganization, this.onFullForm});

  final List<PaKid> kids;
  final VoidCallback onSent;
  final VoidCallback? onOrganization, onFullForm;

  static const kinds = [
    ComplaintCategory.courseContent,
    ComplaintCategory.teacher,
    ComplaintCategory.payment,
    ComplaintCategory.technical,
    ComplaintCategory.general,
  ];

  static String kindLabel(String? category) => category == null
      ? ''
      : switch (ComplaintCategory.fromString(category)) {
          ComplaintCategory.courseContent => paT('حصة', 'A class'),
          ComplaintCategory.teacher => paT('معلم', 'A teacher'),
          ComplaintCategory.payment => paT('الدفع والاسترداد', 'Payment and refund'),
          ComplaintCategory.technical => paT('التطبيق', 'The app'),
          ComplaintCategory.student => paT('طالب', 'A student'),
          ComplaintCategory.general => paT('شي ثاني', 'Something else'),
        };

  @override
  State<PaComplaintForm> createState() => _PaComplaintFormState();
}

class _PaComplaintFormState extends State<PaComplaintForm> {
  final _title = TextEditingController(), _body = TextEditingController();
  ComplaintCategory _kind = ComplaintCategory.courseContent;
  int? _kid;
  bool _tried = false;

  /// The child picked in the switcher starts the form; a pick of its own inside the form stays until the switcher moves.
  int? _fromSwitcher;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final picked = PaKids.maybeOf(context)?.selected;
    if (picked == _fromSwitcher) return;
    _fromSwitcher = picked;
    _kid = picked;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  // the server's own limits (data/complaint_schemas.py)
  bool get _titleOk => _title.text.trim().length >= 3;
  bool get _bodyOk => _body.text.trim().length >= 10;

  Future<void> _send() async {
    setState(() => _tried = true);
    if (!_titleOk || !_bodyOk) return;
    final p = context.read<ComplaintProvider>();
    final about = widget.kids.where((k) => k.id == _kid).firstOrNull;
    final sent = await p.createComplaint(
      title: _title.text.trim(),
      description: _body.text.trim(),
      category: _kind,
      priority: ComplaintPriority.medium,
      // the child travels as the label: `student` targets are a teacher's
      targetType: 'general',
      targetLabel: about?.name,
    );
    if (!mounted) return;
    if (sent == null) {
      showAppNotice(paT('ما قدرنا نرسلها. جرّب مرة ثانية.', 'It could not be sent. Try again.'), error: true);
      return;
    }
    showAppNotice(paT('وصلتنا شكواك.', 'We have your complaint.'));
    _title.clear();
    _body.clear();
    setState(() => _tried = false);
    widget.onSent();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ComplaintProvider>();
    final kit = context.colors.kit;
    final busy = p.isSending || p.isUploadingImage;
    Widget label(String s) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xs),
          child: Text(s, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: context.colors.textDark)),
        );
    return AppCard(
      title: paT('شكوى جديدة', 'A new complaint'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(paT('وش نوعها؟', 'What kind?'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: context.colors.textDark)),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          for (final k in PaComplaintForm.kinds)
            AppChip(key: ValueKey('pa.cmp.kind.${k.name}'), label: PaComplaintForm.kindLabel(k.toJson()), selected: _kind == k, onTap: () => setState(() => _kind = k)),
        ]),
        if (widget.kids.isNotEmpty) ...[
          label(paT('بخصوص مين؟', 'About whom?')),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
            for (final k in widget.kids)
              AppChip(key: ValueKey('pa.cmp.kid.${k.id}'), label: k.firstName, selected: _kid == k.id, onTap: () => setState(() => _kid = k.id)),
            AppChip(key: const ValueKey('pa.cmp.kid.me'), label: paT('حسابي', 'My account'), selected: _kid == null, onTap: () => setState(() => _kid = null)),
          ]),
        ],
        const SizedBox(height: AppSpace.md),
        AppField(
          key: const ValueKey('pa.cmp.title'),
          controller: _title,
          label: paT('العنوان', 'Title'),
          maxLength: 200,
          errorText: _tried && !_titleOk ? paT('اكتب عنوان من 3 أحرف على الأقل', 'At least 3 letters') : null,
          onChanged: (_) => _tried ? setState(() {}) : null,
        ),
        const SizedBox(height: AppSpace.md),
        AppField(
          key: const ValueKey('pa.cmp.body'),
          controller: _body,
          label: paT('التفاصيل', 'Details'),
          maxLines: 4,
          errorText: _tried && !_bodyOk ? paT('اشرح وش صار في 10 أحرف على الأقل', 'At least 10 letters') : null,
          onChanged: (_) => _tried ? setState(() {}) : null,
        ),
        const SizedBox(height: AppSpace.md),
        PaDashedBox(
          color: kit.fieldEdge,
          child: Row(children: [
            Icon(Icons.attach_file_rounded, size: AppIconSize.md, color: context.colors.textMedium),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(paT('أرفق صورة أو ملف (اختياري)', 'Attach a picture or a file (optional)'), style: AppType.meta(context))),
            const SizedBox(width: AppSpace.xs),
            AppButton.secondary(key: const ValueKey('pa.cmp.file'), label: paT('اختيار', 'Choose'), size: AppButtonSize.sm, onPressed: busy ? null : p.pickComplaintFile),
          ]),
        ),
        if (p.pendingAttachments.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final (i, a) in p.pendingAttachments.indexed) PendingAttachmentTile(attachment: a, onRemove: () => p.removeComplaintImage(i)),
          ]),
        ],
        const SizedBox(height: AppSpace.md),
        AppButton.primary(key: const ValueKey('pa.cmp.send'), label: paT('أرسل الشكوى', 'Send the complaint'), expand: true, busy: busy, onPressed: busy ? null : _send),
        if (widget.onOrganization != null || widget.onFullForm != null)
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.md, children: [
            if (widget.onFullForm != null) PaTextLink(key: const ValueKey('chub.new'), label: paT('شكوى بتفاصيل أكثر', 'A complaint with more details'), onTap: widget.onFullForm!),
            if (widget.onOrganization != null) PaTextLink(key: const ValueKey('pa.cmp.org'), label: paT('شكوى إلى مؤسسة', 'A complaint to an organization'), onTap: widget.onOrganization!),
          ]),
      ]),
    );
  }
}
