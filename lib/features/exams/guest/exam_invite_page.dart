// An invited guest's exam (D-2463, kill switch `exam.guest_invites`): the e-mailed link `/exam-invite#<token>` opens
// this page with no account. It calls only the public invite routes (auth: false, the token in the body, never in a
// URL), then the sitting runs on the guest bearer (`ExamGuestPass`), which never touches the account's tokens, so a
// refused call can never send the visitor to the sign-in page. One attempt per invite; the result is the teacher's.
//
//   POST /api/v1/exam/public/invites/open   {token, lang}  → {exam, invite, consent}
//   POST /api/v1/exam/public/invites/start  {token, name, access_code?, text_hash, lang, platform, device_id}
//                                            → {attempt, exam_session, guest_token, resumed}
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredExamHub, deferredExamWorkspace;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, t;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show WsTab;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields_widgets.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show ExamTakingScreen, openEngineExam;

const _base = '${ExamEngineApi.base}/public/invites';

/// The token of an invite link: `/exam-invite#<token>` (also under the web folder `/app/`). The browser keeps the
/// part after `#` to itself, so on the web it is read from the address bar. '' = the page with no token (it says
/// the link is not valid); null = not an invite link.
String? examInviteTokenFromRoute(String? name) {
  if (name == null || name.isEmpty) return null;
  final hash = name.indexOf('#');
  final path = hash < 0 ? name : name.substring(0, hash);
  final seg = (Uri.tryParse(path)?.pathSegments ?? const <String>[]).where((s) => s.isNotEmpty).toList();
  final ok = (seg.length == 1 && seg[0] == 'exam-invite') || (seg.length == 2 && seg[0] == 'app' && seg[1] == 'exam-invite');
  if (!ok) return null;
  if (hash >= 0) return name.substring(hash + 1).trim();
  if (kIsWeb) return Uri.base.fragment.trim();
  return '';
}

/// Words of the invite codes (ar + en).
String examInviteCodeText(String? code, String fallback) => switch (code) {
      'invite_not_found' => t('رابط الدعوة غير صالح', 'This invite link is not valid'),
      'invite_expired' => t('انتهت صلاحية رابط الدعوة', 'This invite link has expired'),
      'invite_used' => t('استُخدمت هذه الدعوة بالفعل', 'This invite has already been used'),
      'name_required' => t('اكتب اسمك مثل ما تبي يظهر للمعلم', 'Type your name as the teacher should see it'),
      'access_code_required' => t('اكتب رمز الدخول عشان تبدأ الاختبار', 'Enter the access code to start the exam'),
      'access_code_invalid' => t('رمز الدخول غلط', 'The access code is not correct'),
      'access_code_locked' => t('محاولات غلط كثيرة. جرّب بعد ربع ساعة', 'Too many wrong tries. Try again in 15 minutes'),
      'rate_limited' => t('طلبات كثيرة في وقت قصير. جرّب بعد شوي', 'Too many requests. Try again shortly'),
      'feature_disabled' => t('دعوات الضيوف متوقفة حاليًا', 'Guest invitations are switched off right now'),
      'exam_not_started' => t('ما بدأ الاختبار للحين', 'The exam has not started yet'),
      'exam_ended' => t('انتهى وقت الاختبار', 'The exam has ended'),
      'consent_changed' => t('تغيّر نص الإقرار. افتح الرابط من جديد', 'The consent text changed. Open the link again'),
      _ => fallback,
    };

class ExamInviteApi {
  ExamInviteApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  Future<EngineResult> open(String token) =>
      engineCall(() => _api.post('$_base/open', body: {'token': token, 'lang': AppConfig.lang == 'en' ? 'en' : 'ar'}, auth: false));

  Future<EngineResult> start(String token, {required String name, String? accessCode, String? textHash, required String deviceId, Map<String, dynamic> info = const {}}) =>
      engineCall(() => _api.post('$_base/start', auth: false, body: {
            'token': token,
            'name': name.trim(),
            if (accessCode != null && accessCode.trim().isNotEmpty) 'access_code': accessCode.trim(),
            'text_hash': ?textHash,
            'lang': AppConfig.lang == 'en' ? 'en' : 'ar',
            'platform': DeviceIdService.platform == 'web' ? 'web' : 'mobile',
            'device_id': deviceId,
            ...info,
          }));
}

/// What the open call said, as the page draws it.
class ExamInviteInfo {
  const ExamInviteInfo({required this.title, this.description, this.startsAt, this.endsAt, this.minutes, this.questions = 0, this.needsCode = false,
      this.name, this.emailHint, this.used = false, this.consentTitle, this.consentBody, this.consentHash, this.infoFields = const []});

  factory ExamInviteInfo.fromJson(Map<String, dynamic> j) {
    final e = asMap(j['exam']);
    final i = asMap(j['invite']);
    final c = j['consent'] is Map ? asMap(j['consent']) : null;
    DateTime? at(Object? v) => v == null ? null : DateTime.tryParse('$v');
    return ExamInviteInfo(
      title: '${e['title'] ?? ''}',
      description: (e['description'] ?? '').toString().trim().isEmpty ? null : '${e['description']}',
      startsAt: at(e['starts_at']),
      endsAt: at(e['ends_at']),
      minutes: e['duration_minutes'] == null ? null : asInt(e['duration_minutes']),
      questions: asInt(e['question_count']),
      needsCode: e['needs_code'] == true,
      name: (i['name'] ?? '').toString().trim().isEmpty ? null : '${i['name']}',
      emailHint: i['email_hint']?.toString(),
      used: i['used'] == true,
      consentTitle: c?['title']?.toString(),
      consentBody: c?['body']?.toString(),
      consentHash: c?['text_hash']?.toString(),
      infoFields: examInfoFieldsOf(e['info_fields']),
    );
  }

  final String title;
  final String? description;
  final DateTime? startsAt, endsAt;
  final int? minutes;
  final int questions;
  final bool needsCode;
  final String? name, emailHint;
  final bool used;
  final String? consentTitle, consentBody, consentHash;
  /// D-2730: the exam's ungraded details, asked before the first question like for a student.
  final List<ExamInfoField> infoFields;

  /// The same invite with the fields a refusal named (the server's list wins).
  ExamInviteInfo withInfoFields(List<ExamInfoField> fields) => ExamInviteInfo(
      title: title, description: description, startsAt: startsAt, endsAt: endsAt, minutes: minutes, questions: questions,
      needsCode: needsCode, name: name, emailHint: emailHint, used: used, consentTitle: consentTitle, consentBody: consentBody,
      consentHash: consentHash, infoFields: fields);
}

class ExamInvitePage extends StatefulWidget {
  const ExamInvitePage({super.key, required this.token, this.api});
  final String token;
  final ExamInviteApi? api;

  @override
  State<ExamInvitePage> createState() => _ExamInvitePageState();
}

class _ExamInvitePageState extends State<ExamInvitePage> {
  late final _api = widget.api ?? ExamInviteApi();
  final _name = TextEditingController();
  final _code = TextEditingController();
  ExamInviteInfo? _info;
  String? _fatal, _error;
  bool _loading = true, _busy = false, _agreed = false, _infoErrors = false;
  Map<String, String> _infoValues = const {};

  @override
  void initState() {
    super.initState();
    ExamGuestPass.token = null;
    _open();
  }

  @override
  void dispose() {
    ExamGuestPass.token = null;   // the guest bearer never outlives the page
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (widget.token.length < 16) {
      setState(() {
        _loading = false;
        _fatal = examInviteCodeText('invite_not_found', '');
      });
      return;
    }
    final r = await _api.open(widget.token);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!r.ok) {
        _fatal = examInviteCodeText(r.code, r.message);
        return;
      }
      _info = ExamInviteInfo.fromJson(r.map);
      if (_name.text.isEmpty && _info!.name != null) _name.text = _info!.name!;
    });
  }

  Future<void> _start() async {
    final info = _info;
    if (info == null || _busy) return;
    if (_name.text.trim().isEmpty) return setState(() => _error = examInviteCodeText('name_required', ''));
    if (!infoValuesReady(info.infoFields, _infoValues)) {
      return setState(() {
        _infoErrors = true;
        _error = infoFieldsCodeText('info_required');
      });
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final device = await DeviceIdService.instance.id();
    final r = await _api.start(widget.token, name: _name.text, accessCode: _code.text, textHash: info.consentHash, deviceId: device,
        info: infoStartBody(info.infoFields, _infoValues));
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        if (isInfoRefusal(r.code)) {
          final fields = infoFieldsOfRefusal(r.detail);
          if (fields.isNotEmpty) _info = info.withInfoFields(fields);
          _infoErrors = true;
        }
        _error = infoFieldsCodeText(r.code) ?? examInviteCodeText(r.code, r.message);
      });
      return;
    }
    final guest = '${r.map['guest_token'] ?? ''}';
    ExamGuestPass.token = guest.isEmpty ? null : guest;
    setState(() => _busy = false);
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ExamTakingScreen(examTitle: info.title, startReply: r.map, deviceId: device, examId: asInt(asMap(r.map['attempt'])['exam_id']),
            renewGuest: () => _renewGuest(info, device))));
    if (mounted) setState(() => _info = ExamInviteInfo.fromJson({'exam': {'title': info.title}, 'invite': {'used': true}}));
  }

  /// After a pause the guest token is gone: the same start call gives a fresh token and session from the new deadline.
  Future<Map<String, dynamic>?> _renewGuest(ExamInviteInfo info, String device) async {
    final r = await _api.start(widget.token, name: _name.text, accessCode: _code.text, textHash: info.consentHash, deviceId: device,
        info: infoStartBody(info.infoFields, _infoValues));
    if (!r.ok) return null;
    final guest = '${r.map['guest_token'] ?? ''}';
    if (guest.isNotEmpty) ExamGuestPass.token = guest;
    return r.map;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.md),
            child: AppWidthBox(
              width: AppWidth.form,
              child: _loading
                  ? const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
                  : _fatal != null
                      ? AppEmpty(icon: Icons.link_off_rounded, title: _fatal!)
                      : ExamInviteView(
                          info: _info!,
                          name: _name,
                          code: _code,
                          agreed: _agreed,
                          onAgree: (v) => setState(() => _agreed = v),
                          infoValues: _infoValues,
                          showInfoErrors: _infoErrors,
                          onInfo: (v) => setState(() => _infoValues = v),
                          error: _error,
                          busy: _busy,
                          onStart: _start,
                        ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The invite's card: the exam, the guest's name, the access code when the exam has one, the consent, Start. Plain
/// values (pumped by the layout harness).
class ExamInviteView extends StatelessWidget {
  const ExamInviteView({super.key, required this.info, required this.name, required this.code, required this.agreed, required this.onAgree, required this.onStart, this.error, this.busy = false,
      this.infoValues = const {}, this.onInfo, this.showInfoErrors = false});
  final ExamInviteInfo info;
  final Map<String, String> infoValues;
  final ValueChanged<Map<String, String>>? onInfo;
  final bool showInfoErrors;
  final TextEditingController name, code;
  final bool agreed, busy;
  final ValueChanged<bool> onAgree;
  final VoidCallback onStart;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (info.used) {
      return AppEmpty(icon: Icons.task_alt_rounded, title: t('سُلّمت إجاباتك', 'Your answers are in'), message: t('بتوصلك النتيجة من المعلم', 'Your teacher will send you the result'));
    }
    final needsConsent = info.consentHash != null;
    final lines = <(String, String)>[
      if (info.startsAt != null) (t('يُفتح', 'Opens'), AppTime.dateTime(info.startsAt!)),
      if (info.endsAt != null) (t('يُغلق', 'Closes'), AppTime.dateTime(info.endsAt!)),
      if (info.minutes != null && info.minutes! > 0) (t('المدة', 'Duration'), t('${info.minutes} دقيقة', '${info.minutes} min')),
      if (info.questions > 0) (t('الأسئلة', 'Questions'), '${info.questions}'),
    ];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const AppIconBox(icon: Icons.assignment_outlined, size: 40),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(info.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
        ]),
        const SizedBox(height: AppSpace.xs),
        Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: t('ضيف مدعو', 'Invited guest'), tone: AppTone.brand, dense: true)),
        if (info.description != null) ...[const SizedBox(height: AppSpace.sm), Text(info.description!, style: AppType.body(context))],
        for (final (k, v) in lines)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Row(children: [
              Expanded(child: Text(k, style: AppType.meta(context))),
              Flexible(child: Text(v, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
            ]),
          ),
        const SizedBox(height: AppSpace.md),
        AppField(controller: name, label: t('اسمك', 'Your name'), hint: t('مثل ما تبي يظهر للمعلم', 'As the teacher should see it'), icon: Icons.person_outline_rounded),
        if (info.needsCode) ...[
          const SizedBox(height: AppSpace.sm),
          AppField(controller: code, label: t('رمز الدخول', 'Access code'), ltr: true, icon: Icons.key_outlined),
        ],
        if (info.infoFields.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          ExamInfoFieldsForm(
            key: ValueKey('invite.info.${info.infoFields.length}'),
            fields: info.infoFields,
            values: infoValues,
            onChanged: onInfo ?? (_) {},
            showErrors: showInfoErrors,
          ),
        ],
        if (needsConsent) ...[
          const SizedBox(height: AppSpace.sm),
          if ((info.consentBody ?? '').isNotEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(AppRadius.card)),
              child: Text(info.consentBody!, style: AppType.meta(context)),
            ),
          AppSwitchTile(title: t('قرأت الإقرار وأوافق عليه', 'I have read and accept the consent'), value: agreed, onChanged: onAgree),
        ],
        if (error != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(error!, style: AppType.meta(context).copyWith(color: c.danger)),
        ],
        const SizedBox(height: AppSpace.md),
        AppButton.primary(
          key: const ValueKey('invite.start'),
          label: t('ابدأ الاختبار', 'Start the exam'),
          icon: Icons.play_arrow_rounded,
          expand: true,
          busy: busy,
          onPressed: busy || (needsConsent && !agreed) ? null : onStart,
        ),
      ]),
    );
  }
}

/// What a guest sees after handing in: no result screen (it reads the account's routes), only a thank-you.
class GuestExamDonePage extends StatelessWidget {
  const GuestExamDonePage({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: AppEmpty(icon: Icons.task_alt_rounded, title: t('سُلّمت إجاباتك', 'Your answers are in'), message: t('«$title»: بتوصلك النتيجة من المعلم', '"$title": your teacher will send you the result')),
            ),
          ),
        ),
      );
}

/// `/exams/<id>`: the exam's page for who manages it (exams redesign; `?tab=` names its tab), else the invitation's link
/// for a signed-in student (D-2463). The exam is looked up the way the student's
/// list has it, then opened as from the list; a link to an exam the student may not take says so.
int? examLinkIdFromRoute(String? name) {
  if (name == null || name.isEmpty) return null;
  var seg = (Uri.tryParse(name)?.pathSegments ?? const <String>[]).where((s) => s.isNotEmpty).toList();
  if (seg.length == 3 && seg[0] == 'app') seg = seg.sublist(1);
  if (seg.length != 2 || seg[0] != 'exams') return null;
  return int.tryParse(seg[1]);
}

class ExamLinkOpener extends StatefulWidget {
  const ExamLinkOpener({super.key, required this.examId, this.tab, this.round, this.staff});
  final int examId;
  final WsTab? tab;
  final int? round;

  /// The account is not a student's: ask for the exam as its manager first (null = by its role; tests say).
  final bool? staff;

  @override
  State<ExamLinkOpener> createState() => _ExamLinkOpenerState();
}

class _ExamLinkOpenerState extends State<ExamLinkOpener> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _go());
  }

  /// It is mine to manage: this address is the exam's own page (the exams hub while `exam.workspace` is off).
  bool _manage = false;

  /// True = the person manages (or grades) the exam and its page is shown here.
  Future<bool> _asManager() async {
    final r = await ExamAuthoringApi().exam(widget.examId);
    if (!mounted || !r.ok) return false;
    setState(() => _manage = true);
    return true;
  }

  Future<void> _go() async {
    final role = widget.staff == null ? context.read<MyAuthProvider>().currentUser?.role : null;
    final staff = widget.staff ?? (role != null && role != 'student' && role != 'parent');
    if (staff && await _asManager()) return;
    if (!mounted) return;
    final r = await ExamEngineApi().studentExams(examId: widget.examId);
    if (!mounted) return;
    final items = r.ok ? [for (final m in (r.map['items'] as List? ?? const [])) if (m is Map) asMap(m)] : const <Map<String, dynamic>>[];
    final item = items.where((m) => asInt(m['id']) == widget.examId).firstOrNull;
    if (item == null) {
      // a student account may teach in an organization
      if (!staff && await _asManager()) return;
      if (!mounted) return;
      setState(() => _error = r.ok ? t('هذا الاختبار مو متاح لك', 'This exam is not open to you') : r.message);
      return;
    }
    await openEngineExam(context, item);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) => _manage
      ? (examWorkspaceOn() ? deferredExamWorkspace(examId: widget.examId, tab: widget.tab, round: widget.round) : deferredExamHub())
      : Scaffold(
        backgroundColor: context.colors.background,
        body: SafeArea(
          child: Center(
            child: _error == null
                ? const AppListSkeleton(items: 2)
                : Padding(padding: const EdgeInsets.all(AppSpace.md), child: AppEmpty(icon: Icons.assignment_late_outlined, title: _error!)),
          ),
        ),
      );
}
