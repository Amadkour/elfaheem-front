// lib/core/notify_me.dart — "tell me when it opens again" (GET / POST / DELETE /api/v1/me/notify-me): buying in the
// store, a full course, no Quran teacher yet. The server sends ONE notification when it opens, then the request is done.
//
//   NotifyMeApi      the three calls; notifyMeErrorText = their errors in both languages
//   NotifyMeButton   asks whether I already wait, then "Tell me …" / "We will tell you" (a tap stops it); nothing for
//                    a guest
library;

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../design/app_kit.dart';
import 'api_client.dart';
import 'api_error_text.dart';
import '../features/guest/guest_state.dart';

enum NotifyMeKind {
  storeBuying('store_buying'),
  courseSeat('course_seat'),
  quranTeachers('quran_teachers');

  const NotifyMeKind(this.key);
  final String key;
}

/// Is a request of [kind] (and [targetId]) among the open ones of GET /me/notify-me?
bool notifyMeWaiting(Object? raw, NotifyMeKind kind, [int? targetId]) {
  final items = raw is Map ? raw['items'] : null;
  return items is List && items.any((e) => e is Map && e['kind'] == kind.key && (targetId == null || e['target_id'] == targetId));
}

String notifyMeErrorText(Object error) {
  final e = ApiException.from(error);
  String t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;
  return switch (e.code) {
    'already_open' => t('أصبح متاحًا الآن. حدّث الصفحة.', 'It is open now. Refresh the page.'),
    'too_many' => t('لديك تنبيهات كثيرة قيد الانتظار. أوقف أحدها أولًا.', 'You already wait for many alerts. Stop one of them first.'),
    'course_not_found' => t('هذه الدورة لم تعد متاحة.', 'This course is no longer available.'),
    'bad_kind' => t('هذا التنبيه غير متاح في هذا الإصدار.', 'This alert is not available in this version.'),
    _ => apiErrorText(e),
  };
}

class NotifyMeApi {
  const NotifyMeApi();

  static const path = '/api/v1/me/notify-me';

  Future<bool> waiting(NotifyMeKind kind, [int? targetId]) async => notifyMeWaiting(await ApiClient().get(path), kind, targetId);

  Future<void> start(NotifyMeKind kind, [int? targetId]) => ApiClient().post(path, body: {'kind': kind.key, 'target_id': ?targetId});

  Future<void> stop(NotifyMeKind kind, [int? targetId]) =>
      ApiClient().delete(path, queryParams: {'kind': kind.key, 'target_id': ?targetId});
}

class NotifyMeButton extends StatefulWidget {
  const NotifyMeButton({super.key, required this.kind, this.targetId, required this.label, this.expand = false, this.api = const NotifyMeApi(), this.onOpen});

  final NotifyMeKind kind;
  final int? targetId;

  /// "Tell me when …", while nothing was asked.
  final String label;
  final bool expand;
  final NotifyMeApi api;


  /// It turned out to be open already: the page reloads itself.
  final VoidCallback? onOpen;

  @override
  State<NotifyMeButton> createState() => _NotifyMeButtonState();
}

class _NotifyMeButtonState extends State<NotifyMeButton> {
  /// Null until the server said whether I wait (the button is not drawn: it must not jump from one state to another).
  bool? _on;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (GuestState.active) return;
      final on = await widget.api.waiting(widget.kind, widget.targetId);
      if (mounted) setState(() => _on = on);
    } catch (_) {/* an older server, or offline: no button */}
  }

  Future<void> _toggle() async {
    final on = _on ?? false;
    setState(() => _busy = true);
    try {
      on ? await widget.api.stop(widget.kind, widget.targetId) : await widget.api.start(widget.kind, widget.targetId);
      if (!mounted) return;
      setState(() => _on = !on);
      showAppNotice(on ? 'w3_notify_stopped'.tr : 'w3_notify_on_note'.tr);
    } catch (e) {
      showAppNotice(notifyMeErrorText(e), error: true);
      if (ApiException.from(e).code == 'already_open') widget.onOpen?.call();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final on = _on;
    if (on == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: AppButton.secondary(
        key: ValueKey('notify_me.${widget.kind.key}'),
        label: on ? 'w3_notify_on'.tr : widget.label,
        icon: on ? Icons.notifications_active_outlined : Icons.notifications_none_rounded,
        tooltip: on ? 'w3_notify_stop'.tr : null,
        expand: widget.expand,
        busy: _busy,
        onPressed: _busy ? null : _toggle,
      ),
    );
  }
}
