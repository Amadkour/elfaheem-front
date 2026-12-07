// live_room_ended.dart — what the room says when LiveKit closed it for a reason other than "you left" or "the
// session ended" (D9, liveDisconnectAction in live_room_rules.dart):
//
//   lost         the connection dropped — "Rejoin" runs the pre-join page's join again (a fresh token, then
//                connect) with the same microphone / camera choices; "Close" leaves.
//   removed      the host removed this person.
//   otherDevice  the same account joined from another device: never by itself (the two devices would push each other
//                out in turn), only when the person asks to move the class here.
//
// LiveRoomEndedCard takes plain values (test/ui/live_room_ended_layout_test.dart); room.dart shows it in a
// Dialog and reads the answer: true = Rejoin.

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/live_room.dart' show LiveRoomKind;
import 'package:flutter_education_app/features/live/live_room_words.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart';

enum LiveEndedKind { lost, removed, otherDevice }

class LiveRoomEndedCard extends StatelessWidget {
  const LiveRoomEndedCard(
      {super.key, required this.kind, this.onRejoin, required this.onClose, this.roomKind = LiveRoomKind.session});

  final LiveEndedKind kind;

  /// A course session («الجلسة») or a calendar meeting («الاجتماع», D-106).
  final LiveRoomKind roomKind;

  /// Null hides Rejoin (always for [LiveEndedKind.removed]; otherwise
  /// when the room was not opened from a pre-join page that can join again).
  final VoidCallback? onRejoin;
  final VoidCallback onClose;

  String get _title => switch (kind) {
        LiveEndedKind.lost => t('انقطع الاتصال', 'Connection lost'),
        LiveEndedKind.removed => liveT(roomKind,
            ar: 'أخرجك المضيف من الجلسة',
            en: 'You were removed by the host',
            meetingAr: 'أخرجك المضيف من الاجتماع',
            meetingEn: 'You were removed by the host'),
        LiveEndedKind.otherDevice => t('دخلت من جهاز آخر', 'This account joined from another device'),
      };

  String get _body => switch (kind) {
        LiveEndedKind.lost => onRejoin != null
            ? liveT(roomKind,
                ar: 'انقطع اتصالك بالجلسة المباشرة. اضغط «إعادة الانضمام» للعودة بنفس إعدادات الميكروفون والكاميرا.',
                en: 'Your connection to the live session dropped. Tap Rejoin to come back with the same microphone and camera settings.',
                meetingAr: 'انقطع اتصالك بالاجتماع. اضغط «إعادة الانضمام» للعودة بنفس إعدادات الميكروفون والكاميرا.',
                meetingEn: 'Your connection to the meeting dropped. Tap Rejoin to come back with the same microphone and camera settings.')
            : liveT(roomKind,
                ar: 'لم نتمكن من إبقائك في الجلسة. تحقق من الإنترنت وادخل مجدداً.',
                en: "We couldn't keep you in the session. Check your internet and join again.",
                meetingAr: 'لم نتمكن من إبقائك في الاجتماع. تحقق من الإنترنت وادخل مجدداً.',
                meetingEn: "We couldn't keep you in the meeting. Check your internet and join again."),
        LiveEndedKind.removed => liveT(roomKind,
            ar: 'أخرجك المضيف من هذه الجلسة المباشرة. تواصل معه إن كنت تظن أن هذا خطأ.',
            en: 'The host removed you from this live session. Contact them if you think this is a mistake.',
            meetingAr: 'أخرجك المضيف من هذا الاجتماع. تواصل معه إن كنت تظن أن هذا خطأ.',
            meetingEn: 'The host removed you from this meeting. Contact them if you think this is a mistake.'),
        LiveEndedKind.otherDevice => t(
            'يمكن للحساب الواحد أن يكون في الغرفة من جهاز واحد فقط. أكمل من الجهاز الآخر، أو انتقل إلى هنا.',
            'One account can be in the room from one device at a time. Carry on on the other device, or move it here.'),
      };

  IconData get _icon => switch (kind) {
        LiveEndedKind.lost => Icons.wifi_off_rounded,
        LiveEndedKind.removed => Icons.person_remove_rounded,
        LiveEndedKind.otherDevice => Icons.devices_other_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final tone = kind == LiveEndedKind.lost ? LivePalette.warning : LivePalette.textHigh;
    final rejoin = kind == LiveEndedKind.removed ? null : onRejoin;
    return Material(
        type: MaterialType.transparency,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.ml),
          decoration: BoxDecoration(
            color: LivePalette.surfaceHi,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: LivePalette.ink(.12), width: AppBorder.hairline),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: AppDashSize.ringSm,
                height: AppDashSize.ringSm,
                decoration: BoxDecoration(color: tone.withValues(alpha: .16), borderRadius: BorderRadius.circular(AppRadius.control)),
                child: Icon(_icon, color: tone, size: AppIconSize.md),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(_title, style: AppType.section(context).copyWith(color: LivePalette.textHigh))),
            ]),
            const SizedBox(height: AppSpace.sm),
            Text(_body, style: AppType.meta(context).copyWith(color: LivePalette.textMid, height: 1.6)),
            const SizedBox(height: AppSpace.md),
            if (rejoin != null) ...[
              AppButton.primary(
                key: const ValueKey('live_room.rejoin'),
                label: kind == LiveEndedKind.lost ? t('إعادة الانضمام', 'Rejoin') : t('انقل إلى هنا', 'Move it here'),
                expand: true,
                onPressed: rejoin,
              ),
              const SizedBox(height: AppSpace.xs),
              TextButton(
                key: const ValueKey('live_room.ended_close'),
                style: TextButton.styleFrom(
                  foregroundColor: LivePalette.textHigh,
                  minimumSize: const Size(AppTouch.min, AppTouch.min),
                ),
                onPressed: onClose,
                child: Text(t('إغلاق', 'Close')),
              ),
            ] else
              AppButton.primary(
                key: const ValueKey('live_room.ended_close'),
                label: t('حسنًا', 'OK'),
                expand: true,
                onPressed: onClose,
              ),
          ]),
        ),
    );
  }
}
