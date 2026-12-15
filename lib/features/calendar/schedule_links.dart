// lib/features/calendar/schedule_links.dart — the links inside «جدولي» (D-2325): the kill switch of the Links view,
// the member link of a schedule row (no request: `AppLink.meeting` / `AppLink.session`, D-307) and the row's
// copy-link button. The Links view itself is meeting_links_view.dart; schedule_page.dart wires both in.
//
// Kill switches: `schedule.links_tab` off brings back the separate `/meeting-links` page and its entries;
// `live.meeting_links` off hides the Links tab and every row button.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;

/// The kill switch of the Links view inside the schedule.
const kScheduleLinksFeatureKey = 'schedule.links_tab';

/// The Links view and the row buttons show: neither this switch nor `live.meeting_links` is off.
bool get scheduleLinksOn =>
    !AppConfig.disableList.contains(kScheduleLinksFeatureKey) && !AppConfig.disableList.contains('live.meeting_links');

/// The member link of a schedule row: a meeting's `/s/meeting/<id>`, a course live session's `/s/session/<id>`;
/// null for everything else (a timetable slot, a weekly course time, a series date with no meeting yet).
AppLink? calEventLink(CalEvent e) {
  final meeting = e.meetingId;
  if (meeting != null && meeting > 0) return AppLink.meeting(meeting);
  final session = e.sessionId;
  if (session != null && session > 0) return AppLink.session(session);
  return null;
}

/// Puts the row's member link on the clipboard and says so. Does nothing for a row with no link.
Future<void> copyCalEventLink(BuildContext context, CalEvent e) async {
  final link = calEventLink(e);
  if (link == null) return;
  await Clipboard.setData(ClipboardData(text: link.url(appLinkOrigin())));
  showAppNotice('sch_link_copied'.tr);
}

/// The row's link button: a 48 px target with the link glyph; a tap copies, a long press shares ([onShare]).
/// [onHero] draws it in the on-hero ink (a live band on the petrol hero).
class SchLinkButton extends StatelessWidget {
  const SchLinkButton({super.key, required this.onCopy, this.onShare, this.onHero = false});

  final VoidCallback onCopy;
  final VoidCallback? onShare;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = 'sch_link_copy'.tr;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        onLongPressHint: onShare == null ? null : 'sch_link_share'.tr,
        child: InkResponse(
          onTap: onCopy,
          onLongPress: onShare,
          radius: AppTouch.min / 2,
          child: SizedBox.square(
            dimension: AppTouch.min,
            child: Center(
              child: Icon(Icons.link_rounded, size: AppIconSize.md, color: onHero ? c.onHero : c.textMedium),
            ),
          ),
        ),
      ),
    );
  }
}
