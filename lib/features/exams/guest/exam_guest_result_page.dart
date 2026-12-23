// An invited guest's result (D-2785, kill switch `exam.answer_key_send` + `exam.guest_invites`): the e-mailed link
// `{site}/app/exam-result#<token>` opens this page with no account. It calls only the public route (auth: false, the
// token in the body, never in a URL) and then reads the question images with that token as its own bearer, also
// auth: false, so a refused call can never touch the account's tokens or send the visitor to the sign-in page.
//
//   POST /api/v1/exam/public/invites/result {token} → {attempt_id, exam: {id, title}, result}
//        404 result_link_invalid · 410 result_link_expired · 429
//   GET  /api/v1/exam/attempts/{attempt_id}/media/{mid}   (Authorization: Bearer <token>)
//
// The result is drawn by the student's own [ExamResultBody], so the «نموذج الإجابة» section is the same one.
library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_identity.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, t;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi, keyCodeText;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show ExamResultBody;

/// The token of a guest result link: `/exam-result#<token>` (also under the web folder `/app/`). The browser keeps the
/// part after `#` to itself, so on the web it is read from the address bar. null = not a guest result link, also when
/// there is no token at all: a signed-in student's own result page carries the same name, and a reload of it must fall
/// through to the normal routes rather than land here.
String? examResultTokenFromRoute(String? name, {String? webFragment}) {
  if (name == null || name.isEmpty) return null;
  final hash = name.indexOf('#');
  final path = hash < 0 ? name : name.substring(0, hash);
  final seg = (Uri.tryParse(path)?.pathSegments ?? const <String>[]).where((s) => s.isNotEmpty).toList();
  final ok = (seg.length == 1 && seg[0] == 'exam-result') || (seg.length == 2 && seg[0] == 'app' && seg[1] == 'exam-result');
  if (!ok) return null;
  final token = hash >= 0 ? name.substring(hash + 1).trim() : (webFragment ?? (kIsWeb ? Uri.base.fragment : '')).trim();
  return token.isEmpty ? null : token;
}

/// What the public result call answered, as the page draws it.
class GuestResult {
  const GuestResult({required this.attemptId, required this.title, required this.result, this.guest = true});

  /// false = the link of a student who has an account (back D-2895): the same page without the «ضيف مدعو» badge.
  final bool guest;
  final int attemptId;
  final String title;
  final Map<String, dynamic> result;

  factory GuestResult.fromJson(Map<String, dynamic> j) =>
      GuestResult(attemptId: asInt(j['attempt_id']), title: '${asMap(j['exam'])['title'] ?? ''}', result: asMap(j['result']), guest: j['guest'] != false);
}

/// The guest page's two calls; both public (auth: false).
class GuestResultApi {
  GuestResultApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  Future<EngineResult> open(String token) => ExamAnswerKeyApi(_api).guestResult(token);

  /// A question image of the guest's attempt, the result token as the bearer.
  Future<Uint8List> image(String token, int attemptId, String mediaId) => _api.getBytes(
      '${ExamEngineApi.base}/attempts/$attemptId/media/$mediaId', headers: {'Authorization': 'Bearer $token'}, auth: false);
}

class ExamGuestResultPage extends StatefulWidget {
  const ExamGuestResultPage({super.key, required this.token, this.api});
  final String token;
  final GuestResultApi? api;

  @override
  State<ExamGuestResultPage> createState() => _ExamGuestResultPageState();
}

class _ExamGuestResultPageState extends State<ExamGuestResultPage> {
  late final _api = widget.api ?? GuestResultApi();
  GuestResult? _data;
  String? _fatal;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    if (widget.token.length < 16) {
      setState(() {
        _loading = false;
        _fatal = keyCodeText(EngineResult.fail(404, 'result_link_invalid', ''));
      });
      return;
    }
    final r = await _api.open(widget.token);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!r.ok) {
        _fatal = keyCodeText(r);
        return;
      }
      _data = GuestResult.fromJson(r.map);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return ExamGuestResultView(
      loading: _loading,
      error: _fatal,
      title: d?.title ?? '',
      result: d?.result,
      guest: d?.guest ?? false,
      imageLoader: d == null ? null : (id) => _api.image(widget.token, d.attemptId, id),
    );
  }
}

/// The page's frame: the platform's name as a quiet brand bar, an «ضيف مدعو» badge, then the loading list, the reason
/// the link does not open, or the result. Plain values (pumped by the layout harness).
class ExamGuestResultView extends StatelessWidget {
  const ExamGuestResultView({super.key, required this.loading, this.error, this.title = '', this.result, this.imageLoader, this.guest = true});
  final bool loading;
  final bool guest;
  final String? error;
  final String title;
  final Map<String, dynamic>? result;
  final Future<Uint8List> Function(String id)? imageLoader;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = result;
    final Widget body;
    if (loading) {
      body = const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 3, padding: EdgeInsets.zero));
    } else if (error != null || r == null) {
      body = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: AppEmpty(icon: Icons.link_off_rounded, title: error ?? t('رابط النتيجة غير صحيح', 'This result link is not valid')),
        ),
      );
    } else {
      body = ExamResultBody(result: r, examTitle: title.isEmpty ? t('نتيجة الاختبار', 'Exam result') : title, imageLoader: imageLoader);
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _BrandBar(guest: guest),
          Expanded(child: body),
        ]),
      ),
    );
  }
}

/// The platform's identity at the top of a public page: its name (or the generic "Exam result") and the guest badge.
class _BrandBar extends StatelessWidget {
  const _BrandBar({required this.guest});
  final bool guest;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: AppIdentity.instance,
      builder: (context, _) {
        final name = AppIdentity.instance.name;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
          child: Row(children: [
            const AppIconBox(icon: Icons.school_rounded),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(name.isEmpty ? t('نتيجة الاختبار', 'Exam result') : name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            ),
            if (guest) ...[
              const SizedBox(width: AppSpace.xs),
              Flexible(child: AppStatusBadge(label: t('ضيف مدعو', 'Invited guest'), tone: AppTone.brand, dense: true)),
            ],
          ]),
        );
      },
    );
  }
}
