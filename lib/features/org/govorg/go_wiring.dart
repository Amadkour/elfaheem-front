// lib/features/org/govorg/go_wiring.dart — where gov-org plugs into the org dashboard: one entry, «الكلية»
// (UX-R2: nothing else moves), shown only while the organization has gov-org on (`gov_org` in the organization
// dict) and the platform kill switch `org.gov_org` is not set.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';

import '../org_providers.dart' show OrgSession;
import 'go_home_page.dart';
import 'go_models.dart';

bool goSwitchedOn() => !AppConfig.disableList.contains('org.gov_org');

/// Whether the organization [org] (an organization dict) has the faculty structure on.
bool goOrgOn(Map<String, dynamic>? org) => goSwitchedOn() && org?['gov_org'] == true;

/// The org dashboard's «الكلية» entry: (key, label, icon, page).
List<(String, String, IconData, Widget)> goServiceSubs(OrgSession s) {
  final id = s.currentId;
  if (id == null || !goOrgOn(s.current)) return const [];
  return [('govorg', gs('area'), Icons.account_balance_rounded, GoHomePage(orgId: id))];
}
