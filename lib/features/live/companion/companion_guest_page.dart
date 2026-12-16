// lib/features/live/companion/companion_guest_page.dart — a phone that is not signed in lends its camera / mic
// (plan §3.2 step 2, §4.2): straight from the QR (`/s/companion/<secret>`) or the typed code (`alfheemacademy.com/k` →
// `/app/k`), in the phone's browser, with no app and no sign-in.
//
//   claim (secret or code) → the phone shows a two-digit number → the asking device picks the same one → join
//   (polled every 2 s while `scanned`) → CompanionPage with a GuestPhoneBackend (public resume / beat / leave).
//
// Only public routes (`auth: false`, CompanionApi C13–C17); the page and the phone page hold GuestLinkVisit, so a
// stray 401 of anything else never sends the phone to the login page. A tab reload resumes by itself: the link's id
// and its latest resume token are kept (8 h at most, cleared on any end) and tried before anything else.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:developer' show log;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/guest_link_visit.dart';
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_phone_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_screen.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';

/// The URL of the guest phone's pages: the code page, the waiting steps AND the running phone page. A tab reload must
/// land back here, where the kept link resumes. (The phone page was named `/live/companion` before, so the browser's
/// address became `/app/live/companion` and a reload opened the guest LIVE page for the token "companion": the link
/// was never resumed, the sitting counted a `companion_lost`.)
const String kCompanionPhoneRoute = '/k';

/// `/k` (the bare page: type the code), `/k?c=604213` or `/k/604213` (the code filled in): '' for the bare page, the
/// six digits for a code, null for any other route. `/live/companion` and `/live/companion/guest` (the names an older
/// phone page put in the address bar) are the bare page too, so a tab still on them resumes its kept link.
String? companionCodeFromRoute(String? name) {
  if (name == null) return null;
  final u = Uri.tryParse(name);
  if (u == null) return null;
  var p = u.path;
  if (p.length > 1 && p.endsWith('/')) p = p.substring(0, p.length - 1);
  if (p.startsWith('/app/')) p = p.substring(4);
  if (p == '/live/companion' || p == '/live/companion/guest') return '';
  final six = RegExp(r'^\d{6}$');
  if (p == kCompanionPhoneRoute) {
    final c = u.queryParameters['c'] ?? u.queryParameters['code'] ?? '';
    return six.hasMatch(c) ? c : '';
  }
  final m = RegExp(r'^/k/(\d{6})$').firstMatch(p);
  return m?.group(1);
}

/// "Safari · iPhone" from a browser name and the platform (the asking device shows it next to the numbers).
String companionPhoneLabel(String browser, TargetPlatform platform, {bool web = true}) {
  final b = browser.trim();
  final name = b.isEmpty || b == 'unknown' ? '' : '${b[0].toUpperCase()}${b.substring(1)}';
  final os = switch (platform) {
    TargetPlatform.iOS => 'iPhone',
    TargetPlatform.android => 'Android',
    TargetPlatform.macOS => 'Mac',
    TargetPlatform.windows => 'Windows',
    _ => '',
  };
  if (!web) return name.isEmpty ? os : name;
  return [if (name.isNotEmpty) name, if (os.isNotEmpty) os].join(' · ');
}

// ── what survives a tab reload ────────────────────────────────────────────────────────────────────────────────

class CompanionPhoneSaved {
  const CompanionPhoneSaved({
    required this.id,
    required this.resumeToken,
    this.context = 'live',
    this.originLabel,
    this.photos,
    this.deviceId,
    required this.savedAt,
  });
  final int id;
  final String resumeToken;

  /// The device id the link was claimed with: the server binds the resume token to it, so a reload resumes with this
  /// one even when the browser's own id could not be read again (a fresh fallback id would be refused).
  final String? deviceId;
  final String context;
  final String? originLabel;

  /// The exam's capture note (`photos`), when the join carried one.
  final bool? photos;
  final DateTime savedAt;

  /// A row lives 8 h at most (`hard_expires_at`): an older entry is never tried.
  static const Duration maxAge = Duration(hours: 8);

  CompanionPhoneSaved withToken(String token) =>
      CompanionPhoneSaved(
          id: id, resumeToken: token, context: context, originLabel: originLabel, photos: photos, deviceId: deviceId, savedAt: savedAt);

  Map<String, Object?> toJson() => {
        'id': id,
        'resume_token': resumeToken,
        'context': context,
        'origin_label': originLabel,
        'photos': photos,
        'device_id': deviceId,
        'saved_at': savedAt.toIso8601String(),
      };

  static CompanionPhoneSaved? fromJson(Object? j, {DateTime? now}) {
    if (j is! Map) return null;
    final id = j['id'];
    final tok = '${j['resume_token'] ?? ''}';
    final at = DateTime.tryParse('${j['saved_at'] ?? ''}');
    if (id is! num || tok.isEmpty || at == null) return null;
    if ((now ?? DateTime.now()).difference(at) > maxAge) return null;
    return CompanionPhoneSaved(
      id: id.toInt(),
      resumeToken: tok,
      context: '${j['context'] ?? 'live'}',
      originLabel: j['origin_label'] is String ? j['origin_label'] as String : null,
      photos: j['photos'] is bool ? j['photos'] as bool : null,
      deviceId: j['device_id'] is String && (j['device_id'] as String).isNotEmpty ? j['device_id'] as String : null,
      savedAt: at,
    );
  }
}

abstract class CompanionPhoneStore {
  Future<CompanionPhoneSaved?> read();
  Future<void> write(CompanionPhoneSaved s);
  Future<void> clear();
}

/// The browser's storage of this origin (localStorage on the web). The token is bound to this device's id on the
/// server, so a copy is useless elsewhere; it is cleared on every end.
class PrefsCompanionPhoneStore implements CompanionPhoneStore {
  const PrefsCompanionPhoneStore();
  static const _key = 'companion_phone_v1';

  @override
  Future<CompanionPhoneSaved?> read() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      return raw == null ? null : CompanionPhoneSaved.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(CompanionPhoneSaved s) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(s.toJson()));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (_) {}
  }
}

// ── the page ──────────────────────────────────────────────────────────────────────────────────────────────────

class CompanionGuestPage extends StatefulWidget {
  const CompanionGuestPage({super.key, this.secret, this.code, this.api, this.store = const PrefsCompanionPhoneStore()});

  /// From the QR link; else [code] (typed at `/k`), else the page asks for the code.
  final String? secret;
  final String? code;
  final CompanionApi? api;
  final CompanionPhoneStore store;

  @override
  State<CompanionGuestPage> createState() => _CompanionGuestPageState();
}

class _CompanionGuestPageState extends State<CompanionGuestPage> {
  late final CompanionApi _api = widget.api ?? CompanionApi();
  final TextEditingController _code = TextEditingController();
  CompanionGuestStep _step = CompanionGuestStep.claiming;
  CompanionClaim? _claim;
  String? _error;
  String? _codeError;
  int _left = 0;
  Timer? _poll;
  Timer? _countdown;
  bool _polling = false;
  bool _done = false;
  String _deviceId = '';
  String _label = '';

  @override
  void initState() {
    super.initState();
    GuestLinkVisit.enter(this);
    if (widget.code != null) _code.text = widget.code!;
    unawaited(_start());
  }

  @override
  void dispose() {
    _done = true;
    _poll?.cancel();
    _countdown?.cancel();
    _code.dispose();
    GuestLinkVisit.leave(this);
    super.dispose();
  }

  void _set(VoidCallback fn) {
    if (mounted && !_done) setState(fn);
  }

  Future<void> _identity() async {
    if (_deviceId.isNotEmpty) return;
    try {
      _deviceId = await DeviceIdService.instance.id();
      _label = companionPhoneLabel(await DeviceIdService.instance.name(), defaultTargetPlatform, web: kIsWeb);
    } catch (e) {
      log('[LIVE] companion guest identity: $e');
    }
    if (_deviceId.isEmpty) _deviceId = 'web-${DateTime.now().microsecondsSinceEpoch}';
    if (_label.isEmpty) _label = companionPhoneLabel('', defaultTargetPlatform, web: kIsWeb);
  }

  Future<void> _start() async {
    await _identity();
    final saved = await widget.store.read();
    final kept = saved?.deviceId;
    if (kept != null && kept.isNotEmpty) _deviceId = kept; // the id the resume token is bound to
    if (saved != null && await _resume(saved)) return;
    if (widget.secret != null && widget.secret!.isNotEmpty) return _doClaim(secret: widget.secret);
    if (widget.code != null && widget.code!.isNotEmpty) return _doClaim(code: widget.code);
    _set(() => _step = CompanionGuestStep.code);
  }

  /// A tab reload (or the phone came back to this page): the kept link, if the server still knows it. True when the
  /// phone page opened (or a network failure is on screen); false to start over.
  Future<bool> _resume(CompanionPhoneSaved saved) async {
    _set(() => _step = CompanionGuestStep.resuming);
    final backend = _backendFor(saved);
    try {
      final r = await backend.resume();
      if (!mounted || _done) return true;
      final join = CompanionJoin(
        request: CompanionRequest(
          id: saved.id,
          status: CompanionStatus.active,
          kind: 'session',
          refId: 0,
          sources: r.sources,
          originLabel: saved.originLabel,
          context: saved.context,
        ),
        token: r.token,
        url: r.url,
        identity: r.identity,
        resumeToken: backend.token,
        captureNote: saved.photos == null ? null : CompanionCaptureNote(photos: saved.photos!),
      );
      await _openPhone(join, backend, saved.context);
      return true;
    } on ApiException catch (e) {
      if (companionEndFromError(e) == null) {
        _fail(CompanionPhoneWords.network);
        return true;
      }
      await widget.store.clear();
      return false;
    } catch (e) {
      log('[LIVE] companion guest resume: $e');
      await widget.store.clear();
      return false;
    }
  }

  GuestPhoneBackend _backendFor(CompanionPhoneSaved saved) {
    var kept = saved;
    return GuestPhoneBackend(
      api: _api,
      id: saved.id,
      resumeToken: saved.resumeToken,
      deviceId: _deviceId,
      onToken: (tok) {
        kept = kept.withToken(tok);
        unawaited(widget.store.write(kept));
      },
      onEnd: () => unawaited(widget.store.clear()),
    );
  }

  void _submitCode() {
    final c = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(c)) {
      _set(() => _codeError = CompanionPhoneWords.codeWrong);
      return;
    }
    _codeError = null;
    unawaited(_doClaim(code: c));
  }

  Future<void> _doClaim({String? secret, String? code}) async {
    _set(() {
      _step = CompanionGuestStep.claiming;
      _error = null;
    });
    await _identity();
    try {
      final claim = await _api.claim(secret: secret, code: code, deviceId: _deviceId, deviceLabel: _label);
      if (!mounted || _done) return;
      if (claim.mode == 'handoff') {
        // choice A (open the exam / meeting here) comes with wave 3; end the claim so the other device knows
        unawaited(_api.leave(claim.id, claim.claimToken).then((_) {}, onError: (_) {}));
        return _fail(CompanionPhoneWords.handoffLater);
      }
      _claim = claim;
      _set(() {
        _step = CompanionGuestStep.matching;
        _left = claim.expiresIn;
      });
      _countdown?.cancel();
      _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_left > 0) _set(() => _left--);
      });
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => unawaited(_pollJoin()));
    } on ApiException catch (e) {
      _fail((e.code != null ? companionErrorText(e.code) : null) ?? e.message);
    } catch (e) {
      log('[LIVE] companion guest claim: $e');
      _fail(CompanionPhoneWords.network);
    }
  }

  Future<void> _pollJoin() async {
    final claim = _claim;
    if (_polling || claim == null || _done) return;
    _polling = true;
    try {
      final r = await _api.join(claim.id, claim.claimToken);
      if (r.waiting || _done || !mounted) return;
      _stopWaiting();
      final j = r.join!;
      if (j.token.isEmpty) return _fail(CompanionPhoneWords.handoffLater);
      _set(() => _step = CompanionGuestStep.approved);
      final allowed = await _permissions(j.request.sources);
      if (!mounted || _done) return;
      final saved = CompanionPhoneSaved(
        id: claim.id,
        resumeToken: j.resumeToken ?? '',
        context: claim.context,
        originLabel: claim.originLabel,
        photos: j.captureNote?.photos,
        deviceId: _deviceId,
        savedAt: DateTime.now(),
      );
      if (saved.resumeToken.isNotEmpty) await widget.store.write(saved);
      final join = CompanionJoin(
        request: CompanionRequest(
          id: claim.id,
          status: CompanionStatus.active,
          kind: 'session',
          refId: 0,
          sources: allowed.isEmpty ? (j.request.sources.isEmpty ? claim.sources : j.request.sources) : allowed,
          originLabel: claim.originLabel,
          context: claim.context,
        ),
        token: j.token,
        url: j.url,
        identity: j.identity,
        resumeToken: j.resumeToken,
        captureNote: j.captureNote,
      );
      await _openPhone(join, _backendFor(saved), claim.context);
    } on ApiException catch (e) {
      final reason = companionEndFromError(e);
      if (reason != null) {
        _stopWaiting();
        _fail(companionPhoneEndText(reason));
      }
    } catch (e) {
      log('[LIVE] companion guest join: $e'); // the network: the next tick asks again
    } finally {
      _polling = false;
    }
  }

  /// The phone app (not a browser) asks for the camera / microphone first; the browser asks when the track starts.
  Future<Set<CompanionSource>> _permissions(Set<CompanionSource> wanted) async {
    if (kIsWeb) return wanted;
    final out = {...wanted};
    try {
      final asks = <Permission>[
        if (wanted.contains(CompanionSource.camera)) Permission.camera,
        if (wanted.contains(CompanionSource.microphone)) Permission.microphone,
      ];
      if (asks.isEmpty) return out;
      final results = await asks.request();
      if (results[Permission.camera]?.isGranted == false) out.remove(CompanionSource.camera);
      if (results[Permission.microphone]?.isGranted == false) out.remove(CompanionSource.microphone);
    } catch (e) {
      log('[LIVE] companion guest permissions: $e');
    }
    return out;
  }

  Future<void> _openPhone(CompanionJoin join, GuestPhoneBackend backend, String ctx) async {
    if (!mounted || _done) return;
    _done = true;
    final n = join.captureNote;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      // the same URL as this page: a reload comes back here and resumes the kept link
      settings: const RouteSettings(name: kCompanionPhoneRoute),
      builder: (_) => CompanionPage(
        join: join,
        backend: backend,
        context: ctx,
        guest: true,
        closeOnEnd: false,
        captureFacts: ctx == 'exam' && n != null
            ? CaptureFacts.fromJson({'video_stored': n.videoStored, 'audio_stored': n.audioStored, 'photos': n.photos, 'camera_source': 'companion'})
            : null,
      ),
    ));
  }

  void _stopWaiting() {
    _poll?.cancel();
    _countdown?.cancel();
  }

  void _fail(String text) {
    _stopWaiting();
    _set(() {
      _step = CompanionGuestStep.failed;
      _error = text;
    });
  }

  Future<void> _cancel() async {
    final claim = _claim;
    _stopWaiting();
    _claim = null;
    if (claim != null) {
      unawaited(_api.leave(claim.id, claim.claimToken).then((_) {}, onError: (_) {}));
    }
    _set(() => _step = CompanionGuestStep.code);
  }

  void _retry() {
    _claim = null;
    _code.clear();
    _set(() {
      _error = null;
      _step = CompanionGuestStep.code;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: CompanionGuestView(
          step: _step,
          codeController: _code,
          onSubmitCode: _submitCode,
          onRetry: _retry,
          onCancel: _step == CompanionGuestStep.matching ? () => unawaited(_cancel()) : null,
          matchCode: _claim?.matchCode,
          originLabel: _claim?.originLabel,
          secondsLeft: _left,
          error: _error,
          codeError: _codeError,
        ),
      );
}
