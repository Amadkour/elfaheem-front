// No overflow (layout_harness: 320x640 and 1400x900, ar / en, text x1.3) for the releases pages of group A2x-e: the
// versions overview, the update prompt editor with its phone preview and history, the confirm sheet (force, password,
// rollback), the build form with its readiness and latest-releases cards, and the build page's steps.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_app_versions_page.dart';
import 'package:flutter_education_app/features/admin/app_releases/app_release_detail.dart';
import 'package:flutter_education_app/features/admin/app_releases/app_release_form.dart';
import 'package:flutter_education_app/features/admin/app_releases/app_releases_models.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/app_releases_samples.dart';
import '../../support/redesign/a2x_e_rel_fakes.dart';
import '../layout_harness.dart';

late StorageService _storage;

Widget _auth(Widget child) => ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: _storage), child: child);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    _storage = await StorageService.getInstance();
  });

  testWidgets('versions overview', (t) async {
    await expectNoLayoutErrors(t, () => UpdatePolicyOverview(items: a2eRelPolicies(), onEdit: (_) {}, onUseSuggestion: (_) {}));
  });

  testWidgets('update prompt editor', (t) async {
    await expectNoLayoutErrors(t, () => UpdatePolicyEditor(policy: a2eRelPolicies().first, onSave: (_) async => null, history: a2eRelHistory()));
  });

  testWidgets('confirm sheet with consequences and a password', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: SupConfirmView(
          icon: Icons.lock_outline_rounded,
          danger: true,
          title: 'تخلي 3.8.0 إصدار إجباري؟',
          message: 'كل من على أندرويد بإصدار أقدم بيتوقف التطبيق عنده لين يحدّث.',
          consequences: const [SupConseq('اللي على إصدار أقدم من 3.8.0 بيتحجبون', tone: AppTone.danger), SupConseq('ما يقدرون يأجلون')],
          password: TextEditingController(),
          confirmLabel: 'إيه، خله إجباري',
          onConfirm: () {},
          onCancel: () {},
        ),
      ),
    );
  });

  testWidgets('build form with readiness and latest releases', (t) async {
    final recent = sampleReleases();
    await expectNoLayoutErrors(
      t,
      () => _auth(NewAppReleasePage(
        latest: {for (final r in recent) if (r.isLive) r.platform: r},
        config: ReleaseConfig.fromJson(releaseConfigJson(notReady: const {}, runner: true, runners: [runnerJson()])),
        recent: recent.take(4).toList(),
        onNewToken: () {},
        askPassword: (_) async => null,
      )),
      scaffold: false,
    );
  });

  testWidgets('build steps and detail', (t) async {
    final r = AppRelease.fromJson(releaseJson(status: 'building', progress: 62, log: sampleLog(6)));
    await expectNoLayoutErrors(t, () => ReleaseDetailView(release: r, onCancel: () {}, onDownload: (_) {}));
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: ReleaseStepsCard(release: r)));
  });
}
