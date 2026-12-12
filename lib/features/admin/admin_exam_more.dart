// lib/features/admin/admin_exam_more.dart
//
// The "Parents, sheets and data" tab of the exam settings (D-1130): four short cards over four existing APIs, each with
// a link to its own full page.
//
//   ExamParentsCard    what parents see of grades       GET | PUT /api/v1/admin/grades/visibility
//   ExamSheetsCard     the bubble sheet types           GET /api/v1/exam/omr/templates            → the library
//   ExamDataCard       the grading corrections store    GET | PUT /api/v1/exam/admin/feedback/settings, the export
//   ExamFlagsCard      students' review and read marks  GET | PUT /api/v1/admin/settings (the flags' keys only)
//
// The cards take plain values (the layout harness pumps them); [ExamMoreTab] owns the calls. A card whose call fails
// says so and offers Retry, the others stay.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/paper/templates/omr_template_library.dart' show openOmrTemplateLibrary;
import 'package:flutter_education_app/features/exams/paper/templates/omr_templates.dart'
    show OmrTemplateFamily, OmrTemplateRow, OmrTemplatesApi, groupFamilies;
import 'package:flutter_education_app/features/exams/parent_grade_visibility.dart';

import 'admin_common.dart' show asMap, asMapList, t;
import 'admin_feedback_settings.dart';
import 'admin_flags_settings_page.dart' show AdminFlagsSettingsPage;
import 'cfg_common.dart' show cfgErrorMessage;
import 'sup/sup_parts_d.dart';

/// The flags' part of the platform settings (the PUT carries all six keys).
class ExamFlags {
  const ExamFlags({
    this.review = true,
    this.read = true,
    this.perExam = 0,
    this.perCourse = 0,
    this.minStudents = 3,
    this.minTries = 2,
  });

  factory ExamFlags.fromJson(Map<String, dynamic> j) {
    int n(String k, int d) => (j[k] as num?)?.toInt() ?? d;
    return ExamFlags(
      review: j['allow_review_flags'] != false,
      read: j['allow_read_flags'] != false,
      perExam: n('review_limit_per_exam', 0),
      perCourse: n('review_limit_per_course', 0),
      minStudents: n('read_flag_teacher_min_students', 3),
      minTries: n('read_flag_teacher_min_wrong_tries', 2),
    );
  }

  final bool review, read;
  final int perExam, perCourse, minStudents, minTries;

  ExamFlags copyWith({bool? review, bool? read, int? perExam, int? perCourse}) => ExamFlags(
        review: review ?? this.review,
        read: read ?? this.read,
        perExam: perExam ?? this.perExam,
        perCourse: perCourse ?? this.perCourse,
        minStudents: minStudents,
        minTries: minTries,
      );

  Map<String, Object> toJson() => {
        'allow_review_flags': review,
        'allow_read_flags': read,
        'review_limit_per_exam': perExam,
        'review_limit_per_course': perCourse,
        'read_flag_teacher_min_students': minStudents,
        'read_flag_teacher_min_wrong_tries': minTries,
      };
}

/// A card that is loading, or could not load.
class _CardState extends StatelessWidget {
  const _CardState({required this.title, this.error, this.onRetry});

  final String title;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => SupPanel(title: title, children: [
        if (error == null)
          const AppSkeletonBox(height: AppTouch.min)
        else ...[
          Text(error!, style: AppType.meta(context)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.secondary(
                label: t('إعادة المحاولة', 'Retry'), icon: Icons.refresh_rounded, size: AppButtonSize.sm, onPressed: onRetry),
          ),
        ],
      ]);
}

String get _parentsTitle => t('رؤية أولياء الأمور للدرجات', 'What parents see of grades');
String get _sheetsTitle => t('أنواع أوراق التظليل', 'Bubble sheet types');
String get _dataTitle => t('بيانات تصحيح الاختبارات', 'Exam grading data');
String get _flagsTitle => t('علامات المراجعة والقراءة', 'Review and read marks');

class ExamParentsCard extends StatelessWidget {
  const ExamParentsCard({super.key, required this.value, this.onChanged});

  /// always · when_published · never
  final String value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => SupPanel(title: _parentsTitle, children: [
        SupSegment<String>(
          key: const ValueKey('exam.more.parents'),
          options: {for (final v in platformVisibilityChoices) v: parentVisibilityLabel(v)},
          value: value,
          onChanged: (v) => onChanged?.call(v),
        ),
        Text(parentVisibilityHint(value), style: AppType.meta(context)),
      ]);
}

class ExamSheetsCard extends StatelessWidget {
  const ExamSheetsCard({super.key, required this.families, required this.onLibrary});

  final List<OmrTemplateFamily> families;
  final VoidCallback onLibrary;

  static const _max = 3;

  (String, KitTone?) _status(BuildContext context, OmrTemplateFamily f) {
    final k = context.colors.kit;
    if (f.hasPending) return (t('تنتظر', 'Waiting'), k.warn);
    return switch (f.current.status) {
      'published' => (t('معتمدة', 'Approved'), k.ok),
      'rejected' => (t('مرفوضة', 'Turned down'), k.error),
      'retired' => (t('متوقفة', 'Retired'), null),
      _ => (t('مسودة', 'Draft'), null),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = families.take(_max).toList();
    return SupPanel(
      title: _sheetsTitle,
      gap: 0,
      trailing: AppButton.ghost(
          key: const ValueKey('exam.more.library'), label: t('المكتبة', 'Library'), size: AppButtonSize.sm, onPressed: onLibrary),
      children: [
        if (rows.isEmpty) Text(t('لا أوراق بعد', 'No sheets yet'), style: AppType.meta(context)),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SupDashedLine(),
          InkWell(
            onTap: onLibrary,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Row(children: [
                Container(
                  width: AppTouch.min - AppSpace.sm,
                  height: AppTouch.min - AppSpace.sm,
                  decoration: BoxDecoration(color: c.kit.well, borderRadius: AppRadius.controlAll),
                  child: Icon(Icons.grid_view_rounded, size: AppIconSize.sm, color: c.textDark),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(appDigits(rows[i].current.displayName), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                    Text(
                      [
                        t('الإصدار ${appNumber(rows[i].current.version)}', 'Version ${rows[i].current.version}'),
                        rows[i].current.shape,
                      ].join('، '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context),
                    ),
                  ]),
                ),
                AppSpace.gapXs,
                SupTag(_status(context, rows[i]).$1, tone: _status(context, rows[i]).$2),
              ]),
            ),
          ),
        ],
      ],
    );
  }
}

class ExamDataCard extends StatefulWidget {
  const ExamDataCard({super.key, required this.settings, required this.onSave, required this.onExport, required this.onMore, this.busy = false});

  final FeedbackSettings settings;
  final ValueChanged<FeedbackDraft> onSave;
  final VoidCallback onExport, onMore;
  final bool busy;

  @override
  State<ExamDataCard> createState() => _ExamDataCardState();
}

class _ExamDataCardState extends State<ExamDataCard> {
  late FeedbackDraft _d = FeedbackDraft.of(widget.settings);
  late final _days = TextEditingController(text: _d.days);

  @override
  void didUpdateWidget(ExamDataCard old) {
    super.didUpdateWidget(old);
    if (identical(old.settings, widget.settings)) return;
    _d = FeedbackDraft.of(widget.settings);
    _days.text = _d.days;
  }

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final dirty = _d.enabled != s.enabled || _days.text.trim() != '${s.retentionDays}';
    _d.days = _days.text.trim();
    return SupPanel(title: _dataTitle, gap: AppSpace.xs, children: [
      SupSwitchRow(
        title: t('جمع ملاحظات الأسئلة', 'Collect question feedback'),
        subtitle: t('تساعد التصحيح الآلي على التحسن', 'It helps the automatic grading improve'),
        value: _d.enabled,
        onChanged: widget.busy ? null : (v) => setState(() => _d.enabled = v),
      ),
      SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: [
        AppNumberField.plain(
          key: const ValueKey('exam.more.days'),
          controller: _days,
          label: t('مدة الاحتفاظ', 'Kept for'),
          unit: t('يوم', 'days'),
          min: 1,
          max: feedbackMaxDays,
          onChanged: (_) => setState(() {}),
        ),
        if (s.records != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: SupField(label: t('السجلات المحفوظة', 'Saved records'), child: SupBox(text: appNumber(s.records!))),
          ),
      ]),
      if (dirty)
        AppButton.primary(
          label: t('حفظ', 'Save'),
          icon: Icons.check_rounded,
          size: AppButtonSize.sm,
          expand: true,
          busy: widget.busy,
          onPressed: widget.busy || _d.validate() != null ? null : () => widget.onSave(_d),
        ),
      AppButton.secondary(
        label: t('تنزيل التصدير', 'Download the export'),
        icon: Icons.download_rounded,
        size: AppButtonSize.sm,
        expand: true,
        onPressed: widget.busy ? null : widget.onExport,
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: _MoreLink(t('المؤسسات وصيغ التصدير', 'Organizations and export formats'), widget.onMore),
      ),
    ]);
  }
}

class ExamFlagsCard extends StatefulWidget {
  const ExamFlagsCard({super.key, required this.flags, required this.onSave, required this.onMore, this.busy = false});

  final ExamFlags flags;
  final ValueChanged<ExamFlags> onSave;
  final VoidCallback onMore;
  final bool busy;

  @override
  State<ExamFlagsCard> createState() => _ExamFlagsCardState();
}

class _ExamFlagsCardState extends State<ExamFlagsCard> {
  late ExamFlags _f = widget.flags;
  late final _exam = TextEditingController(text: '${_f.perExam}');
  late final _course = TextEditingController(text: '${_f.perCourse}');

  @override
  void didUpdateWidget(ExamFlagsCard old) {
    super.didUpdateWidget(old);
    if (identical(old.flags, widget.flags)) return;
    _f = widget.flags;
    _exam.text = '${_f.perExam}';
    _course.text = '${_f.perCourse}';
  }

  @override
  void dispose() {
    _exam.dispose();
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exam = int.tryParse(_exam.text.trim()), course = int.tryParse(_course.text.trim());
    final s = widget.flags;
    final dirty = _f.review != s.review || _f.read != s.read || exam != s.perExam || course != s.perCourse;
    return SupPanel(title: _flagsTitle, gap: AppSpace.xs, children: [
      SupSwitchRow(
        title: t('السماح بعلامات المراجعة', 'Allow review marks'),
        subtitle: t('يعلّم الطالب سؤالًا ليرجع إليه', 'A student marks a question to come back to'),
        value: _f.review,
        onChanged: widget.busy ? null : (v) => setState(() => _f = _f.copyWith(review: v)),
      ),
      SupSwitchRow(
        title: t('السماح بعلامات القراءة', 'Allow read marks'),
        subtitle: t('يحفظ موضعًا في الدرس ليراجعه لاحقًا', 'They keep a place in the lesson to review later'),
        value: _f.read,
        onChanged: widget.busy ? null : (v) => setState(() => _f = _f.copyWith(read: v)),
      ),
      SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: [
        AppNumberField.plain(
          key: const ValueKey('exam.more.per_exam'),
          controller: _exam,
          label: t('حد لكل اختبار', 'Limit per exam'),
          helper: t('${appNumber(0)} = بلا حد', '0 = no limit'),
          min: 0,
          max: 100000,
          enabled: _f.review,
          onChanged: (_) => setState(() {}),
        ),
        AppNumberField.plain(
          key: const ValueKey('exam.more.per_course'),
          controller: _course,
          label: t('حد لكل دورة', 'Limit per course'),
          min: 0,
          max: 100000,
          enabled: _f.review,
          onChanged: (_) => setState(() {}),
        ),
      ]),
      if (dirty)
        AppButton.primary(
          label: t('حفظ', 'Save'),
          icon: Icons.check_rounded,
          size: AppButtonSize.sm,
          expand: true,
          busy: widget.busy,
          onPressed: widget.busy || exam == null || course == null
              ? null
              : () => widget.onSave(_f.copyWith(perExam: exam, perCourse: course)),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: _MoreLink(t('متى تصل الأسئلة الصعبة إلى المعلم', 'When hard questions reach the teacher'), widget.onMore),
      ),
    ]);
  }
}

/// A quiet link to a card's full page.
class _MoreLink extends StatelessWidget {
  const _MoreLink(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = supRoleTone(context).ink;
    return InkWell(
      borderRadius: AppRadius.controlAll,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(label, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
          Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: ink),
        ]),
      ),
    );
  }
}

/// The tab: loads the four parts side by side and saves each on its own.
class ExamMoreTab extends StatefulWidget {
  const ExamMoreTab({super.key});

  @override
  State<ExamMoreTab> createState() => _ExamMoreTabState();
}

class _ExamMoreTabState extends State<ExamMoreTab> {
  static const _settingsPath = '/api/v1/admin/settings';

  String? _parents, _parentsError;
  List<OmrTemplateFamily>? _sheets;
  String? _sheetsError;
  FeedbackSettings? _data;
  String? _dataError;
  ExamFlags? _flags;
  String? _flagsError;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _loadParents();
    _loadSheets();
    _loadData();
    _loadFlags();
  }

  String _err(EngineResult r) => r.unavailable ? t('غير متاح على هذا الخادم بعد', 'Not available on this server yet') : r.message;

  Future<void> _loadParents() async {
    setState(() => _parentsError = null);
    final r = await ParentVisibilityApi().load();
    if (!mounted) return;
    setState(() => r.ok ? _parents = ParentVisibility.fromJson(r.map).parentsSee : _parentsError = _err(r));
  }

  Future<void> _loadSheets() async {
    setState(() => _sheetsError = null);
    final r = await OmrTemplatesApi().list();
    if (!mounted) return;
    setState(() => r.ok
        ? _sheets = groupFamilies([for (final m in asMapList(r.map['items'])) OmrTemplateRow.fromJson(m)])
        : _sheetsError = _err(r));
  }

  Future<void> _loadData() async {
    setState(() => _dataError = null);
    final r = await FeedbackApi().platform();
    if (!mounted) return;
    setState(() => r.ok ? _data = FeedbackSettings.fromJson(r.map) : _dataError = _err(r));
  }

  Future<void> _loadFlags() async {
    setState(() => _flagsError = null);
    try {
      final v = asMap(await ApiClient().get(_settingsPath));
      if (mounted) setState(() => _flags = ExamFlags.fromJson(v));
    } catch (e) {
      if (mounted) setState(() => _flagsError = cfgErrorMessage(ApiException.from(e)));
    }
  }

  Future<void> _saveParents(String v) async {
    final before = _parents;
    if (v == before || _busy.contains('parents')) return;
    setState(() {
      _parents = v;
      _busy.add('parents');
    });
    final r = await ParentVisibilityApi().save(v);
    if (!mounted) return;
    setState(() {
      _busy.remove('parents');
      if (!r.ok) _parents = before;
    });
    showAppNotice(r.ok ? t('حُفظت رؤية أولياء الأمور', 'What parents see is saved') : _err(r), error: !r.ok);
  }

  Future<void> _saveData(FeedbackDraft d) async {
    setState(() => _busy.add('data'));
    final r = await FeedbackApi().savePlatform(d);
    if (!mounted) return;
    setState(() {
      _busy.remove('data');
      if (r.ok) _data = FeedbackSettings.fromJson({'records': _data?.records, ...r.map});
    });
    showAppNotice(r.ok ? t('تم الحفظ', 'Saved') : feedbackCodeText(r.code, r.message), error: !r.ok);
  }

  Future<void> _export() async {
    setState(() => _busy.add('data'));
    await saveFeedbackExport(() => FeedbackApi().exportPlatform(format: 'csv'), 'csv');
    if (mounted) setState(() => _busy.remove('data'));
  }

  Future<void> _saveFlags(ExamFlags f) async {
    setState(() => _busy.add('flags'));
    try {
      final r = asMap(await ApiClient().put(_settingsPath, body: f.toJson()));
      if (!mounted) return;
      setState(() => _flags = r.containsKey('allow_review_flags') ? ExamFlags.fromJson(r) : f);
      showAppNotice(t('حُفظت العلامات', 'The marks are saved'));
    } catch (e) {
      showAppNotice(cfgErrorMessage(ApiException.from(e)), error: true);
    }
    if (mounted) setState(() => _busy.remove('flags'));
  }

  Future<void> _open(Widget page, VoidCallback reload) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) reload();
  }

  Future<void> _library() async {
    await openOmrTemplateLibrary(context);
    if (mounted) _loadSheets();
  }

  @override
  Widget build(BuildContext context) {
    final parents = _parents, sheets = _sheets, data = _data, flags = _flags;
    return SupGrid(children: [
      parents == null
          ? _CardState(title: _parentsTitle, error: _parentsError, onRetry: _loadParents)
          : ExamParentsCard(value: parents, onChanged: _busy.contains('parents') ? null : _saveParents),
      sheets == null
          ? _CardState(title: _sheetsTitle, error: _sheetsError, onRetry: _loadSheets)
          : ExamSheetsCard(families: sheets, onLibrary: _library),
      data == null
          ? _CardState(title: _dataTitle, error: _dataError, onRetry: _loadData)
          : ExamDataCard(
              settings: data,
              busy: _busy.contains('data'),
              onSave: _saveData,
              onExport: _export,
              onMore: () => _open(const AdminFeedbackSettingsPage(), _loadData),
            ),
      flags == null
          ? _CardState(title: _flagsTitle, error: _flagsError, onRetry: _loadFlags)
          : ExamFlagsCard(
              flags: flags,
              busy: _busy.contains('flags'),
              onSave: _saveFlags,
              onMore: () => _open(const AdminFlagsSettingsPage(), _loadFlags),
            ),
    ]);
  }
}
