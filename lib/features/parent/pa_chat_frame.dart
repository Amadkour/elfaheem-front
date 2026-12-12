// lib/features/parent/pa_chat_frame.dart — the parent's frame around a page the roles share (Pa2Shared): the parent's
// hero with the page riding up over it in one card.
//   PaChatFrame    Messages (`screen=chats|chat`): the chat list and the open chat. ChatHomePage stays the one chat design
//                  for every role and only wraps its body in this frame for a parent, as it wears T2bChatHero for a teacher
//   PaInboxFrame   the inbox (`screen=inbox|notifs`): how many wait for an answer, or how many notifications are new
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';

import 'pa_kit.dart';

class PaChatFrame extends StatelessWidget {
  const PaChatFrame({super.key, required this.child, this.onBack});

  /// The page was opened over another one: the bar with Back over the switcher.
  final VoidCallback? onBack;

  /// The list, or the list and the open chat side by side.
  final Widget child;

  @override
  Widget build(BuildContext context) => _PaFrame(
        bar: onBack == null ? null : ScreenAppBar(title: 'chat_title'.tr),
        kicker: 'pa_msgs_kicker'.tr,
        title: 'pa_msgs_title'.tr,
        subtitle: 'pa_msgs_sub'.tr,
        child: child,
      );
}

class PaInboxFrame extends StatelessWidget {
  const PaInboxFrame({super.key, required this.notifications, required this.waiting, required this.unread, required this.child});

  /// The open tab is the notifications' one.
  final bool notifications;
  final int waiting, unread;
  final Widget child;

  @override
  Widget build(BuildContext context) => notifications
      ? _PaFrame(
          kicker: paT('الإشعارات', 'Notifications'),
          title: appDigits(countText(unread,
              ar0: 'لا إشعارات جديدة', ar1: 'إشعار جديد واحد', ar2: 'إشعاران جديدان', arFew: '{n} إشعارات جديدة', arMany: '{n} إشعارًا جديدًا',
              en0: 'No new notifications', en1: '1 new notification', en: '{n} new notifications')),
          subtitle: paT('آخر ما حدث مع أبنائك ومعلميهم ومدفوعاتك.', 'The latest from your children, their teachers and your payments.'),
          child: child,
        )
      : _PaFrame(
          kicker: paT('الوارد', 'Inbox'),
          title: appDigits(countText(waiting,
              ar0: 'لا شيء ينتظر ردّك', ar1: 'أمر واحد ينتظر ردّك', ar2: 'أمران ينتظران ردّك', arFew: '{n} أمور تنتظر ردّك', arMany: '{n} أمرًا ينتظر ردّك',
              en0: 'Nothing waits for you', en1: '1 thing waits for your answer', en: '{n} things wait for your answer')),
          subtitle: paT('المطلوب منك والإشعارات والعروض، كلها هنا.', 'What is asked of you, notifications and offers, all here.'),
          child: child,
        );
}

class _PaFrame extends StatelessWidget {
  const _PaFrame({required this.kicker, required this.title, required this.subtitle, required this.child, this.bar});

  final Widget? bar;
  final String kicker, title, subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = paWide(context);
    final overlap = AppHeroOverlap.defaultOverlap(context);
    final gutter = wide ? AppSpace.lg : AppSpace.md;
    // the children (Pa2Shared): a picked child leaves what is about the others out of the list
    final band = (PaKids.maybeOf(context)?.kids.length ?? 0) > 1;
    return paRole(Builder(builder: (context) {
      final c = context.colors;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?bar,
        if (band) const PaSwitcherBand(),
        PaHero(kicker: kicker, title: title, subtitle: subtitle),
        Expanded(
          // the card rides up over the hero's carved bottom, as every parent page's body does
          child: Transform.translate(
            offset: Offset(0, -overlap),
            child: Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, gutter - overlap > 0 ? gutter - overlap : 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: AppWidth.content.max),
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.cardWide)),
                    // the edge over the content, so the list and the chat never paint over it
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.cardWide),
                      border: Border.all(color: c.kit.line, width: AppBorder.hairline),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ]);
    }));
  }
}
