// Exam Hub, Deliver: "What will be printed" (D-663), shown in the Print step before the button. Every document with its
// count (question paper, answer booklet, bubble sheet) and per what (named students, versions, blank sets), plus the
// booklet switch where a booklet can go with the paper. Plain values: the layout harness pumps it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/hub/deliver/deliver_logic.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';

class DeliverSummaryCard extends StatelessWidget {
  const DeliverSummaryCard({
    super.key,
    required this.summary,
    this.bookletOffered = false,
    this.booklet = false,
    this.onBooklet,
    this.pages,
  });

  /// Pages of the whole file; null while the sample copy is not read.
  final int? pages;

  final DeliverPrintSummary summary;
  final bool bookletOffered, booklet;
  final ValueChanged<bool>? onBooklet;

  static const double _pad = 14;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final separate = summary.lines.any((l) => l.separate);
    return Container(
      key: const ValueKey('deliver.summary'),
      padding: const EdgeInsets.all(_pad),
      decoration: BoxDecoration(
        color: Color.lerp(c.cardBg, c.kit.well, .5),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('ما الذي سيُطبع', 'What will be printed'), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        for (final (i, l) in summary.lines.indexed)
          TeaKv(key: ValueKey('deliver.summary.${l.doc.name}'), label: printDocLabel(l.doc), value: appNumber(l.count), last: pages == null && i == summary.lines.length - 1),
        if (pages != null) TeaKv(label: t('الصفحات', 'Pages'), value: appNumber(pages!), last: true),
        Text(appDigits(summary.per), style: AppType.meta(context).copyWith(height: 1.5)),
        if (separate)
          Text(t('أوراق التظليل تُطبع من بطاقتها أدناه.', 'The bubble sheets print from their own card below.'), style: AppType.meta(context).copyWith(height: 1.5)),
        if (summary.together)
          Text(t('كل ورقة أسئلة يليها دفترها في الملف نفسه.', 'Each question paper is followed by its booklet in the same file.'), style: AppType.meta(context).copyWith(height: 1.5)),
        if (bookletOffered) ...[
          const SizedBox(height: AppSpace.xs),
          AppSwitchTile(
            key: const ValueKey('deliver.booklet'),
            icon: Icons.menu_book_outlined,
            title: t('دفتر إجابة منفصل', 'A separate answer booklet'),
            subtitle: booklet
                ? t('يكتب الطلاب كل الإجابات في الدفتر، وورقة الأسئلة بلا مساحات للإجابة.', 'Students write every answer in the booklet; the question paper has no answer space.')
                : t('يجيب الطلاب على ورقة الأسئلة نفسها.', 'Students answer on the question paper itself.'),
            value: booklet,
            dense: true,
            onChanged: onBooklet,
          ),
        ],
      ]),
    );
  }
}
