// Review renders: the organization pages that used to draw only a plain top bar now carry the hero under it (title
// and one short line, OrgHeroPage). Real pages over a FakeApi that answers every route with 404, so each page shows
// its hero over its own error / empty state. 390x844 and 1360x900, Arabic, light. Not a CI suite.
//
//   flutter test test/visual/redesign/org_plainbar_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/org/governance/gov_link_pages.dart';
import 'package:flutter_education_app/features/org/governance/gov_member_pages.dart';
import 'package:flutter_education_app/features/org/org_announcements.dart';
import 'package:flutter_education_app/features/org/org_invitations_pages.dart';
import 'package:flutter_education_app/features/org/org_reports/report_page.dart';
import 'package:flutter_education_app/features/org/needs_my_action_page.dart';
import 'package:flutter_education_app/features/org/onboarding/onboarding_applicant.dart';
import 'package:flutter_education_app/features/org/org_application_screen.dart';
import 'package:flutter_education_app/features/org/org_inst_notify.dart';
import 'package:flutter_education_app/features/org/org_must_ack.dart';
import 'package:flutter_education_app/features/org/students/my_ask_page.dart';
import 'package:flutter_education_app/features/org/students/my_requests.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/t2_fakes.dart' show t2SetUp;
import 'kit_golden_harness.dart';

final _pages = <String, Widget Function()>{
  'needs_my_action': () => const NeedsMyActionPage(),
  'notify_prefs': () => const OrgNotifyPrefsPage(orgId: 1),
  'application': () => const OrgApplicationScreen(),
  'my_messages': () => const OrgMyMessagesPage(orgId: 1),
  'my_ask': () => const MyAskPage(askId: 1),
  'my_requests': () => const MyRequestsPage(orgId: 1),
  'applicant': () => const OnbApplicantPage(caseId: 1, orgId: 1),
  'linked_delegation': () => const GovLinkedDelegationPage(1),
  'linked_form': () => const GovLinkedAssignmentPage(1),
  'submit_request': () => const GovSubmitPage(1),
  'my_items': () => const GovMyItemsPage(orgId: 1),
  'my_assignments': () => const GovMyAssignmentsPage(),
  'invitee': () => const OrgInviteePage(token: 'abc', signedIn: false),
  'received_reports': () => const OrgReceivedReportsPage(),
  'announcements_feed': () => const OrgAnnouncementsFeedScreen(orgId: 1),
  'intake_landing': () => const OnbIntakeLandingPage(code: 'x', signedIn: false),
};

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  for (final entry in _pages.entries) {
    testWidgets('org plain bar ${entry.key}', (tester) async {
      await t2SetUp(FakeApi(const {}, latency: Duration.zero));
      await kitRender(
        tester,
        'org_plainbar_${entry.key}',
        entry.value,
        storage: storage,
        langs: const ['ar'],
        modes: const [false],
        grow: false,
      );
    });
  }
}
