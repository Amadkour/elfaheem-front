// lib/features/admin/approvals/packages_right.dart — who may decide on teacher packages: a super admin, or an admin whose
// role names `packages.review` in GET /admin/roles/me. A plain admin does NOT hold it (the server gives it by role
// only), so `AdminPerms.allows`, which reads a built-in role as "no limit", is not enough here. Unknown = no.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:provider/provider.dart';

import '../admin_common.dart' show isSuperNow;
import '../governance/admin_perms.dart';

const String kPackagesReviewPerm = 'packages.review';

bool canReviewPackages(BuildContext context) {
  if (AdminPerms.instance.limited) return AdminPerms.instance.allows(kPackagesReviewPerm);
  return Provider.of<MyAuthProvider?>(context, listen: false) != null && isSuperNow(context);
}
