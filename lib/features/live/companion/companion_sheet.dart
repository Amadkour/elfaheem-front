// lib/features/live/companion/companion_sheet.dart — the "Your phone" sheet of the room and the pre-join page (D-520).
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/share/app_links.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_link.dart';
import 'package:flutter_education_app/features/live/companion/companion_pair_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';
import 'package:flutter_education_app/utils/web_base_path.dart';

/// The site a phone opens for the QR and the typed code (pure, tested). On the web: the running app's origin plus its
/// base path, so a copy under `/app-test/` sends the phone to `/app-test/s/companion/…` and `/app-test/k`; the
/// production app under `/app/` (or a site root) uses the bare origin, because nginx maps `/k` and `/s/…` there.
/// A mobile / desktop app: the host of [apiBaseUrl] (no `/api` path).
String companionSiteBase({required bool web, required String origin, required String basePath, required String apiBaseUrl}) {
  String trim(String s) => s.endsWith('/') ? s.substring(0, s.length - 1) : s;
  if (web && origin.isNotEmpty) {
    final b = basePath == '/' || basePath == '/app/' || basePath.isEmpty ? '' : trim(basePath.startsWith('/') ? basePath : '/$basePath');
    return '${trim(origin)}$b';
  }
  final u = Uri.tryParse(apiBaseUrl);
  if (u == null || u.host.isEmpty) return AppLink.site;
  return u.hasPort ? '${u.scheme}://${u.host}:${u.port}' : '${u.scheme}://${u.host}';
}

/// The typed address shown beside the code: [base] without its scheme, plus `/k` (`alfheemacademy.com/k`).
String companionTypedAddressOf(String base) => '${base.replaceFirst(RegExp(r'^[a-z]+://'), '')}/k';

String _siteBase() =>
    companionSiteBase(web: kIsWeb, origin: kIsWeb ? Uri.base.origin : '', basePath: webBasePath, apiBaseUrl: AppConfig.baseUrl);

/// The link the QR carries: the same site as [companionTypedAddress].
String companionQrUrl(String secret) => AppLink.companion(secret).url(_siteBase());

/// "alfheemacademy.com/k" on production, "alfheemacademy.com/app-test/k" on the test copy.
String companionTypedAddress() => companionTypedAddressOf(_siteBase());

Future<void> showCompanionSheet(BuildContext context, CompanionLink link) => showAppSheet<void>(context, (ctx) => _CompanionSheet(link: link));

class _CompanionSheet extends StatefulWidget {
  const _CompanionSheet({required this.link});
  final CompanionLink link;

  @override
  State<_CompanionSheet> createState() => _CompanionSheetState();
}

class _CompanionSheetState extends State<_CompanionSheet> {
  bool _showQr = false;

  @override
  void dispose() {
    widget.link.clearEnded(); // the next open starts from the chooser
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.link,
      builder: (context, _) {
        final l = widget.link;
        final running = l.stage != CompanionStage.idle;
        final sources = l.request?.sources ?? l.wanted;
        final r = l.request;
        // While the link waits the sheet is the pairing view: QR, code, the number match. Once the phone is in, the
        // chooser comes back (it carries the per-source switches and Stop).
        if (r != null && (l.stage == CompanionStage.ringing || l.stage == CompanionStage.connecting)) {
          return PairSheetBody(
            state: l.stage == CompanionStage.connecting ? PairState.approved : (r.scanned ? PairState.scanned : PairState.waiting),
            qrUrl: l.secret == null ? null : companionQrUrl(l.secret!),
            code: l.code ?? r.code,
            address: companionTypedAddress(),
            codeExpiresAt: l.codeExpiresAt,
            phoneLabel: r.phoneLabel,
            choices: r.choices,
            handoff: r.isHandoff,
            busy: l.busy,
            error: l.error,
            onPick: l.approve,
            onRing: l.noPhoneToPush ? null : l.ask,
            onCancel: l.cancel,
          );
        }
        // The phone dropped: it may come back by itself; another phone is one tap away.
        if (l.stage == CompanionStage.lost) {
          return PairSheetBody(
            state: PairState.lost,
            handoff: r?.isHandoff ?? false,
            busy: l.busy,
            error: l.error,
            lostDetail: pairLostGiveBackLine(l.gaveBack),
            onNewLink: l.ask,
            onStop: () {
              l.stop();
              Navigator.of(context).maybePop();
            },
          );
        }
        // The link ended on its own (a wrong number, a timeout, the host): why, and a new code.
        if (l.stage == CompanionStage.idle && l.endReason != null) {
          return PairSheetBody(
            state: PairState.ended,
            busy: l.busy,
            error: l.error,
            endReason: companionEndReasonText(l.endReason),
            onNewLink: l.ask,
          );
        }
        return CompanionChooserBody(
          stage: l.stage,
          sources: running ? sources : l.wanted,
          busy: l.busy,
          error: l.error,
          noPhone: l.noPhoneToPush,
          qrUrl: l.secret == null ? null : companionQrUrl(l.secret!),
          showQr: _showQr,
          onShowQr: () => setState(() => _showQr = true),
          onToggle: (s) {
            final next = {...(running ? sources : l.wanted)};
            next.contains(s) ? next.remove(s) : next.add(s);
            if (l.stage == CompanionStage.active) {
              if (next.isNotEmpty) l.setSources(next);
            } else {
              l.setWanted(next);
            }
          },
          onAsk: l.ask,
          onCancel: l.cancel,
          onStop: () {
            l.stop();
            Navigator.of(context).maybePop();
          },
        );
      },
    );
  }
}

/// The pre-join page's picker: returns the sources to ask for at Join (empty: none).
Future<Set<CompanionSource>?> pickCompanionSources(BuildContext context, Set<CompanionSource> current) {
  return showAppSheet<Set<CompanionSource>>(context, (ctx) => _PreJoinPicker(initial: current));
}

class _PreJoinPicker extends StatefulWidget {
  const _PreJoinPicker({required this.initial});
  final Set<CompanionSource> initial;

  @override
  State<_PreJoinPicker> createState() => _PreJoinPickerState();
}

class _PreJoinPickerState extends State<_PreJoinPicker> {
  late final Set<CompanionSource> _picked = widget.initial.isEmpty ? {CompanionSource.camera} : {...widget.initial};

  @override
  Widget build(BuildContext context) => CompanionChooserBody(
        stage: CompanionStage.idle,
        sources: _picked,
        onToggle: (s) => setState(() => _picked.contains(s) ? _picked.remove(s) : _picked.add(s)),
        onAsk: () => Navigator.of(context).pop({..._picked}),
        onCancel: () => Navigator.of(context).pop(),
        onStop: () {},
      );
}
