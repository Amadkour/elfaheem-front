// The three pickers of the exam wizard that tie an exam to its place (PROCTOR_PLAN A5): where in the course it sits
// (the whole course, a lesson, a live session, a video), whether it is the course's entry exam, and the certificate it
// hands out on passing. Plain values only (no provider, no request): the wizard loads the lists and holds the choice.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/hub/create/exam_scope.dart';

InputDecoration _label(String text, IconData icon) => InputDecoration(labelText: text, prefixIcon: Icon(icon, size: 20));

/// "What is this exam about?": the whole course, a lesson, a live session or a video. [sessions] are the course's
/// sessions (lessons and live ones), [videos] the videos of `scope.sessionId` when a video is the scope. [locked]
/// (an entry exam) shows the whole course and nothing to pick.
class ExamScopePicker extends StatelessWidget {
  const ExamScopePicker({
    super.key,
    required this.scope,
    required this.sessions,
    required this.videos,
    required this.onChanged,
    this.locked = false,
    this.loadingVideos = false,
  });
  final ExamScopeRef scope;
  final List<ScopeSession> sessions;
  final List<ScopeVideo> videos;
  final ValueChanged<ExamScopeRef> onChanged;
  final bool locked;
  final bool loadingVideos;

  @override
  Widget build(BuildContext context) {
    final k = scope.kind;
    final lessons = [for (final s in sessions) if (!s.live) s];
    final lives = [for (final s in sessions) if (s.live) s];
    final pool = k == ExamScopeKind.live ? lives : lessons;
    int? inList(int? id, Iterable<int> ids) => id != null && ids.contains(id) ? id : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppDropdown<ExamScopeKind>(
        key: const ValueKey('scope.kind'),
        value: locked ? ExamScopeKind.course : k,
        enabled: !locked,
        decoration: _label(t('ما موضوع الاختبار؟', 'What is the exam about?'), Icons.account_tree_outlined),
        items: [for (final v in ExamScopeKind.values) DropdownMenuItem(value: v, child: Text(examScopeKindLabel(v), overflow: TextOverflow.ellipsis))],
        onChanged: (v) {
          if (v == null || v == k) return;
          onChanged(v == ExamScopeKind.course ? const ExamScopeRef.course() : ExamScopeRef(v));
        },
      ),
      if (locked)
        _Hint(key: const ValueKey('scope.locked'), text: t('اختبار القبول يخص الدورة كلها', 'An entry exam is about the whole course'))
      else if (k != ExamScopeKind.course) ...[
        const SizedBox(height: AppSpace.sm),
        if (k == ExamScopeKind.material)
          AppDropdown<int?>(
            key: const ValueKey('scope.video_session'),
            value: inList(scope.sessionId, sessions.map((s) => s.id)),
            decoration: _label(t('الدرس الذي فيه الفيديو', 'The lesson that holds the video'), Icons.menu_book_outlined),
            items: [for (final s in sessions) DropdownMenuItem<int?>(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => onChanged(ExamScopeRef(k, sessionId: v)),
          )
        else
          AppDropdown<int?>(
            key: const ValueKey('scope.session'),
            value: inList(scope.sessionId, pool.map((s) => s.id)),
            decoration: _label(k == ExamScopeKind.live ? t('الجلسة المباشرة', 'The live session') : t('الدرس', 'The lesson'),
                k == ExamScopeKind.live ? Icons.videocam_outlined : Icons.menu_book_outlined),
            items: [for (final s in pool) DropdownMenuItem<int?>(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => onChanged(ExamScopeRef(k, sessionId: v, gatesNext: scope.gatesNext)),
          ),
        if (k == ExamScopeKind.material && scope.sessionId != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppDropdown<int?>(
            key: const ValueKey('scope.video'),
            value: inList(scope.materialId, videos.map((v) => v.id)),
            decoration: _label(t('الفيديو', 'The video'), Icons.play_circle_outline_rounded),
            items: [for (final v in videos) DropdownMenuItem<int?>(value: v.id, child: Text(v.name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => onChanged(ExamScopeRef(k, sessionId: scope.sessionId, materialId: v)),
          ),
          if (loadingVideos)
            _Hint(text: t('جارٍ تحميل الفيديوهات…', 'Loading the videos…'))
          else if (videos.isEmpty)
            _Hint(key: const ValueKey('scope.no_videos'), text: t('لا فيديوهات في هذا الدرس', 'This lesson has no videos')),
        ],
        if (pool.isEmpty && k != ExamScopeKind.material)
          _Hint(
              key: const ValueKey('scope.empty'),
              text: k == ExamScopeKind.live ? t('لا جلسات مباشرة في هذه الدورة', 'This course has no live sessions') : t('لا دروس في هذه الدورة', 'This course has no lessons')),
        if (k == ExamScopeKind.session)
          AppSwitchTile(
            key: const ValueKey('scope.gates_next'),
            title: t('أقفل ما بعده حتى يُجتاز', 'Lock what follows until it is passed'),
            subtitle: t('لا يفتح الطالب الدروس التالية قبل أن ينجح فيه', 'Students open the next lessons only after passing it'),
            value: scope.gatesNext,
            onChanged: (v) => onChanged(scope.withGatesNext(v)),
          ),
      ],
    ]);
  }
}

/// "This is the course's entry exam": students must pass it before they can join the course. [enabled] is false when
/// the exam cannot be one (it is on paper, or it has no course); [reason] says why.
class EntryExamSwitch extends StatelessWidget {
  const EntryExamSwitch({super.key, required this.value, required this.onChanged, this.enabled = true, this.reason});
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSwitchTile(
        key: const ValueKey('entry.switch'),
        title: t('هذا اختبار القبول للدورة', 'This is the course\'s entry exam'),
        subtitle: t('لا ينضم الطالب إلى الدورة قبل أن ينجح فيه. يخص الدورة كلها ويُؤدّى إلكترونيًا',
            'A student joins the course only after passing it. It covers the whole course and is taken online'),
        value: value && enabled,
        onChanged: enabled ? onChanged : null,
      ),
      if (!enabled && reason != null) _Hint(key: const ValueKey('entry.reason'), text: reason!),
    ]);
  }
}

/// "Certificate on passing": one of the course's certificates, or none. Nothing is shown while the course has none.
class ExamCertificatePicker extends StatelessWidget {
  const ExamCertificatePicker({super.key, required this.certificates, required this.selected, required this.onChanged});
  final List<ScopeCertificate> certificates;
  final int? selected;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (certificates.isEmpty && selected == null) return const SizedBox.shrink();
    final ok = selected != null && certificates.any((c) => c.id == selected) ? selected : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppDropdown<int?>(
        key: const ValueKey('exam.certificate'),
        value: ok,
        decoration: _label(t('شهادة عند النجاح', 'Certificate on passing'), Icons.workspace_premium_outlined),
        items: [
          DropdownMenuItem<int?>(value: null, child: Text(t('بلا شهادة', 'No certificate'))),
          for (final c in certificates) DropdownMenuItem<int?>(value: c.id, child: Text(c.title, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged,
      ),
      if (ok != null) _Hint(text: t('تصل الشهادة الطالب حين ينجح وتُنشر نتيجته', 'The student gets it when they pass and the result is published')),
    ]);
  }
}

class _Hint extends StatelessWidget {
  const _Hint({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSpace.xs, start: AppSpace.xxs, end: AppSpace.xxs, bottom: AppSpace.xs),
        child: Text(text, style: appText(12, c: context.colors.textMedium)),
      );
}
