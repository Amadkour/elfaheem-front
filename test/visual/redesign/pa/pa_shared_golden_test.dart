// Review renders of the pages a parent shares with the other roles (Pa2Shared: calendar, inbox, notifications, support)
// with the CAST family, 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/parent/027_* … 030_*. The chat list
// is in pa_more_golden_test.dart. Not a CI suite.
//
//   flutter test test/visual/redesign/pa/pa_shared_golden_test.dart --update-goldens [--plain-name calendar]
@Tags(['visual'])
library;

import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_education_app/features/messaging/inbox/inbox_page.dart';
import 'package:flutter_education_app/features/parent/pa_calendar_page.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/pa_fakes.dart';
import '../../../support/redesign/t2b_fakes.dart';
import '../../../ui/inbox_page_samples.dart';
import '../kit_golden_harness.dart';
import 'pa_golden_harness.dart';

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  testWidgets('pa shared calendar', (t) => paRender(
        t,
        'calendar',
        () => PaCalendarPage(api: const _Cal(), store: CalendarStore(), now: t2bNow),
        storage: storage,
        pushed: true,
        langs: const ['ar'],
        api: paApi(extra: {
          'GET /api/v1/parent/calendar': (_) => {
                'items': [
                  for (var d = 1; d <= 30; d++)
                    for (final (kid, days, title, h) in const [(paReem, {0, 2, 3}, 'الرياضيات', 14), (paFaisal, {1, 2, 3}, 'الفيزياء', 18), (paSara, {4}, 'القرآن الكريم', 15)])
                      if (days.contains(DateTime(2026, 11, d).weekday % 7))
                        {
                          'id': 'session:$kid$d',
                          'child_id': kid,
                          'source': 'course_session',
                          'title': title,
                          'mode': 'online',
                          'starts_at': DateTime.utc(2026, 11, d, h).toIso8601String(),
                          'ends_at': DateTime.utc(2026, 11, d, h + 1).toIso8601String(),
                        },
                ],
              },
        }),
      ));
  for (final (name, tab) in [('inbox', InboxTab.todo), ('notifs', InboxTab.notifications)]) {
    testWidgets('pa shared $name', (t) => paRender(t, name, () => InboxPage(initial: tab), storage: storage, pushed: true, langs: const ['ar'], api: paApi(extra: {...inboxRoutes(), 'GET /api/v1/notifications': (_) => paNotifications()})));
  }
  testWidgets('pa shared complaints', (t) => paRender(
        t,
        'complaints',
        () => const ComplaintsHubPage(),
        storage: storage,
        pushed: true,
        langs: const ['ar'],
        api: paApi(extra: {
          'GET /api/v1/complaints': (_) => {
                'items': [
                  {'id': 241, 'user_id': 3, 'title': 'استرداد رسوم الأحياء لفيصل', 'description': 'أُلغيت الدورة ولم يصل المبلغ.', 'category': 'payment', 'status': 'in_progress', 'created_at': '2026-11-20T10:00:00', 'updated_at': '2026-11-21T10:00:00', 'replies_count': 0},
                  {'id': 218, 'user_id': 3, 'title': 'الحصة لم تُفتح عند سارة', 'description': 'ظهرت شاشة بيضاء.', 'category': 'technical', 'status': 'resolved', 'created_at': '2026-11-14T10:00:00', 'updated_at': '2026-11-15T10:00:00', 'replies_count': 1},
                ],
                'total': 2,
              },
        }),
      ));
}

/// The parent's own month: a meeting with the advisor, the parents' evening, a follow-up.
class _Cal extends T2bCalApi {
  const _Cal();

  @override
  Future<dynamic> feed(String start, String end, {int? orgId, int? deptId, bool detail = false}) async => {
        'items': [
          for (final (id, title, sub, at) in [
            (1, 'اجتماع مع المرشد', 'أ. كريم سمير', DateTime.utc(2026, 11, 18, 16)),
            (2, 'لقاء أولياء الأمور', 'أ. مريم عادل', DateTime.utc(2026, 11, 26, 17)),
            (3, 'متابعة مستوى فيصل', 'أ. ماجد الشهري', DateTime.utc(2026, 12, 3, 18)),
          ])
            {'id': 'meeting:$id', 'meeting_id': id, 'source': 'meeting', 'title': title, 'subtitle': sub, 'mode': 'online', 'starts_at': at.toIso8601String(), 'ends_at': at.add(const Duration(hours: 1)).toIso8601String()},
        ],
      };
}
