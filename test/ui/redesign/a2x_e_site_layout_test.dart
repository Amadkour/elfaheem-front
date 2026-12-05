// No overflow at 320x640 and 1400x900, ar / en, text scale 1.3: the new pieces of the super admin's website pages
// (group A2x-e): the home page's sections card and live preview, a featured-review row, the protection tab, the
// legal document card with its points, a team tile and the confirm sheet.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_legal_page.dart' show LegalDocCard;
import 'package:flutter_education_app/features/admin/landing/landing_admin_api.dart';
import 'package:flutter_education_app/features/admin/landing/landing_admin_widgets.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e_site.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';

const _long = 'نص طويل جداً يختبر الالتفاف في المساحات الضيقة على الهاتف وعلى الشاشات الواسعة A long line of text';

void main() {
  testWidgets('a2e site pieces', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SupSplit(
            main: [SupSiteSectionsCard(reviews: 0, onOpen: (_) {})],
            side: [SupSitePreviewCard(name: 'Alfaheem $_long', tagline: _long, host: 'alfheemacademy.com', onOpen: () {})],
          ),
          ReorderableListView(
            shrinkWrap: true,
            onReorderItem: (_, _) {},
            children: [
              LandingReviewRow(
                key: const ValueKey(1),
                index: 0,
                onRemove: () {},
                review: const LandingReview(
                  id: 1,
                  studentName: _long,
                  displayName: _long,
                  stars: 5,
                  text: '$_long $_long',
                  kind: 'course',
                  course: _long,
                ),
              ),
            ],
          ),
          LandingProtectionTab(
            rate: const LandingRateLimit(enabled: true, perMinute: 600),
            minPerMinute: 10,
            maxPerMinute: 600,
            dirty: true,
            saving: false,
            onChanged: (_) {},
            onSave: () {},
          ),
          LegalDocCard(
            privacy: true,
            title: _long,
            version: '12.0.3',
            effectiveDate: '2026-11-08',
            sections: 17,
            customized: true,
            points: const [_long, 'Short', _long],
            onEdit: () {},
            onPreview: () {},
            onRestore: () {},
          ),
          SizedBox(
            width: AppWidth.chip,
            child: SupPersonTile(name: _long, role: _long, menu: const Icon(Icons.more_vert_rounded), onTap: () {}),
          ),
          SupConfirmView(
            icon: Icons.publish_rounded,
            title: _long,
            message: _long,
            consequences: const [SupConseq(_long), SupConseq(_long, tone: AppTone.info)],
            confirmLabel: 'نشر الإصدار 4',
            onConfirm: () {},
            onCancel: () {},
          ),
        ]),
      ),
    );
  });
}
