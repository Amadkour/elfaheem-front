// lib/features/org/govorg/go_activation.dart — how a nominated applicant reaches activation (Q-27, STU-R1).
// The nomination letter / message carries a signed code and its link `https://alfheemacademy.com/app/gov/activate/<code>`
// (the web base `/app/` is stripped by the start-URL parsers). Opening the link signed out remembers the code and asks
// for a sign-in or a new account; after it, `_Guard` in main.dart reopens the link. The login screen also carries a
// quiet «تفعيل حساب طالب مرشّح» entry that asks for the code by hand. The code only names the organization and the
// nomination; the activation itself still matches national ID + seat number + total (GoSaActivateBody).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show asMap, askText;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_models.dart';
import 'go_sa_api.dart';
import 'go_sa_pages.dart' show GoSaActivateBody, GoSaJourneyPage;

/// `XX-YY-ABCDEF12`: organization, nomination and an 8-character signature (back `parse_activation_code`).
final RegExp _codeShape = RegExp(r'^\d{1,9}-\d{1,12}-[0-9A-Fa-f]{8}$');

/// A typed code with spaces removed, or null when it cannot be a code.
String? goCleanActivationCode(String? raw) {
  final s = (raw ?? '').replaceAll(RegExp(r'\s'), '');
  return _codeShape.hasMatch(s) ? s.toUpperCase() : null;
}

/// The code of an activation link route (`/gov/activate/<code>`, also under `/app/` and with a query), '' for the bare
/// `/gov/activate` (the page then asks for the code), or null when the route is something else.
String? goActivationCodeFromRoute(String? name) {
  final u = Uri.tryParse(name ?? '');
  if (u == null) return null;
  var p = u.path;
  if (p.startsWith('/app/')) p = p.substring(4);
  if (p.length > 1 && p.endsWith('/')) p = p.substring(0, p.length - 1);
  if (p == '/gov/activate') return '';
  final m = RegExp(r'^/gov/activate/([^/]+)$').firstMatch(p);
  if (m == null) return null;
  return goCleanActivationCode(Uri.decodeComponent(m.group(1)!)) ?? '';
}

/// An activation link opened while signed out: kept until the first signed-in screen (`_Guard`) reopens it, as
/// `ExportLinkPending` does for export links.
class GoActivationPending {
  GoActivationPending._();

  static String? _code;
  static int? _join;

  static String? get code => _code;

  static void set(String code) => _code = code;

  /// The faculty's public admission page asked for a sign-in first (F1-04).
  static void setJoin(int orgId) => _join = orgId;

  /// Opens the remembered link on [nav], once. True when there was one.
  static bool consume(NavigatorState nav) {
    final c = _code, j = _join;
    if (c == null && j == null) return false;
    _code = _join = null;
    nav.pushNamed(c != null ? '/gov/activate/$c' : '/gov/join/$j');
    return true;
  }
}

/// Where a code leads: `{org_id, org_name, status: open | used}` (signed out; 404 `activation_code_unknown`).
Future<Map<String, dynamic>> goLookupActivation(String code) async =>
    asMap(await ApiClient().get('/api/v1/public/govorg/activation/${Uri.encodeComponent(code)}', auth: false));

/// The login screen's quiet entry: asks for the code, checks it, remembers it and leaves the person on the sign-in
/// card with one sentence on what happens next.
Future<void> goAskActivationCode(BuildContext context) async {
  final raw = await askText(context, title: gs('act_entry'), hint: gs('act_code_hint'));
  if (raw == null || raw.trim().isEmpty) return;
  final code = goCleanActivationCode(raw);
  if (code == null) {
    showAppNotice(gs('act_code_bad'), error: true);
    return;
  }
  final r = await orgCall(() => goLookupActivation(code));
  if (!r.ok) return;
  if (r.map['status'] == 'used') {
    showAppNotice(gs('act_code_used'), error: true);
    return;
  }
  GoActivationPending.set(code);
  showAppNotice(gs('act_sign_in_first').replaceAll('{org}', '${r.map['org_name'] ?? ''}'));
}

/// `/gov/activate/<code>` signed in: resolves the code, then the activation form of that organization.
class GoActivationLinkPage extends StatefulWidget {
  const GoActivationLinkPage({super.key, required this.code});

  /// '' = no code in the link: the page asks for it.
  final String code;

  @override
  State<GoActivationLinkPage> createState() => _GoActivationLinkPageState();
}

class _GoActivationLinkPageState extends State<GoActivationLinkPage> {
  late String _code = widget.code;
  Future<Map<String, dynamic>>? _load;

  @override
  void initState() {
    super.initState();
    if (_code.isNotEmpty) _load = goLookupActivation(_code);
  }

  Future<void> _ask() async {
    final raw = await askText(context, title: gs('act_entry'), hint: gs('act_code_hint'));
    final code = goCleanActivationCode(raw);
    if (code == null) {
      if (raw != null && raw.trim().isNotEmpty) showAppNotice(gs('act_code_bad'), error: true);
      return;
    }
    setState(() {
      _code = code;
      _load = goLookupActivation(code);
    });
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('act_entry'),
      child: _load == null
          ? GoActivationState(kind: GoActivationKind.noCode, onAsk: _ask)
          : FutureBuilder<Map<String, dynamic>>(
              future: _load,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const AppListSkeleton();
                if (snap.hasError) {
                  final e = ApiException.from(snap.error!);
                  return GoActivationState(
                    kind: e.code == 'activation_code_unknown' ? GoActivationKind.unknown : GoActivationKind.error,
                    message: e.message,
                    onAsk: _ask,
                  );
                }
                final m = snap.data ?? const {};
                if (m['status'] == 'used') return GoActivationState(kind: GoActivationKind.used, onAsk: _ask);
                final orgId = (m['org_id'] as num?)?.toInt() ?? 0;
                return GoActivationForm(
                  orgName: '${m['org_name'] ?? ''}',
                  onSendCode: (nid, seat, total, mobile) async {
                    final r = await orgCall(
                        () => GoSaApi(orgId).activationCode(nationalId: nid, seatNo: seat, total: total, mobile: mobile, code: _code));
                    return r.ok ? r.map : null;
                  },
                  onSubmit: (nid, seat, total, mobile, otp) async {
                    final r = await orgCall(
                        () => GoSaApi(orgId).activate(nationalId: nid, seatNo: seat, total: total, mobile: mobile, otp: otp, code: _code),
                        ok: gs('sa_activated'));
                    if (r.ok && context.mounted) {
                      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GoSaJourneyPage(orgId: orgId)));
                    }
                  },
                );
              },
            ),
    );
  }
}

enum GoActivationKind { noCode, unknown, used, error }

/// The page's states other than the form (plain values, for the layout harness).
class GoActivationState extends StatelessWidget {
  const GoActivationState({super.key, required this.kind, this.message, this.onAsk});

  final GoActivationKind kind;
  final String? message;
  final VoidCallback? onAsk;

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (kind) {
      GoActivationKind.noCode => (gs('act_no_code_title'), gs('act_no_code_body')),
      GoActivationKind.unknown => (gs('act_code_unknown_title'), gs('act_code_bad')),
      GoActivationKind.used => (gs('act_used_title'), gs('act_code_used')),
      GoActivationKind.error => (gs('act_error_title'), message ?? ''),
    };
    return AppEmpty(
      icon: kind == GoActivationKind.used ? Icons.verified_user_outlined : Icons.key_rounded,
      title: title,
      message: body,
      actionLabel: onAsk == null ? null : gs('act_enter_code'),
      onAction: onAsk,
    );
  }
}

/// The organization's name above the matching form of Phase 4.
class GoActivationForm extends StatelessWidget {
  const GoActivationForm({super.key, required this.orgName, this.onSendCode, this.onSubmit});

  final String orgName;
  final Future<Map<String, dynamic>?> Function(String nid, String seat, String total, String mobile)? onSendCode;
  final Future<void> Function(String nid, String seat, String total, String mobile, String otp)? onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (orgName.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
          child: Text(gs('act_for_org').replaceAll('{org}', orgName), style: AppType.section(context)),
        ),
      Expanded(child: GoSaActivateBody(onSendCode: onSendCode, onSubmit: onSubmit)),
    ]);
  }
}
