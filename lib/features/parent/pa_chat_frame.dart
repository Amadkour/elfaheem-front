// lib/features/parent/pa_chat_frame.dart — the parent's Messages frame (Pa2Shared `screen=chats|chat`): the parent's
// hero ("Your chats with your children's teachers", one line on privacy) with the chat list and the open chat riding
// up over it in one card. Messages itself (ChatHomePage) stays the one chat design for every role; it only wraps its
// body in this frame for a parent, as it wears T2bChatHero for a teacher.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'pa_kit.dart';

class PaChatFrame extends StatelessWidget {
  const PaChatFrame({super.key, required this.child});

  /// The list, or the list and the open chat side by side.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = paWide(context);
    final overlap = AppHeroOverlap.defaultOverlap(context);
    final gutter = wide ? AppSpace.lg : AppSpace.md;
    return paRole(Builder(builder: (context) {
      final c = context.colors;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PaHero(kicker: 'pa_msgs_kicker'.tr, title: 'pa_msgs_title'.tr, subtitle: 'pa_msgs_sub'.tr),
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
