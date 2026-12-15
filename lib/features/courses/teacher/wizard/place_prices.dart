// features/courses/teacher/wizard/place_prices.dart — the price step's "price per place" rows (track F): when a course
// can be attended in more than one way (remote and in person, or the centre and home visits), each in-person place
// gets a row with "Same as the base price" (on = no row is sent, the place uses the base plans) and, when off, its own
// yearly price and the optional plans the base offers. The values live in the provider (`mode_prices`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzThree, WzUnitField;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:provider/provider.dart';

/// The row's title of a place.
String wizardPlacePriceTitle(String place) => place == 'home' ? 'r2_wz_price_home'.tr : 'r2_wz_price_center'.tr;

class CfPlacePrices extends StatefulWidget {
  const CfPlacePrices({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  State<CfPlacePrices> createState() => _CfPlacePricesState();
}

class _CfPlacePricesState extends State<CfPlacePrices> {
  /// Per place: yearly, six months, monthly.
  final Map<String, List<TextEditingController>> _ctrl = {
    for (final k in const ['center', 'home']) k: [TextEditingController(), TextEditingController(), TextEditingController()],
  };

  /// The places whose "Same as the base price" is off.
  final Set<String> _own = {};
  int _loads = -1;

  /// The fields are being filled from the provider: their listeners write nothing back.
  bool _loading = false;

  static String _n(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  @override
  void initState() {
    super.initState();
    for (final e in _ctrl.entries) {
      for (final c in e.value) {
        c.addListener(() => _push(e.key));
      }
    }
  }

  /// The provider's stored prices into the fields (the first build, and when the course's detail arrives).
  void _load(CourseFormProvider p) {
    _loads = p.deliveryLoads;
    _loading = true;
    for (final k in _ctrl.keys) {
      final v = p.modePrices[k];
      if (v == null) {
        _own.remove(k);
      } else {
        _own.add(k);
      }
      final c = _ctrl[k]!;
      final texts = [_n(v?.fees), _n(v?.priceSixMonths), _n(v?.priceMonthly)];
      for (var i = 0; i < 3; i++) {
        if (c[i].text != texts[i]) c[i].text = texts[i];
      }
    }
    _loading = false;
  }

  void _push(String place) {
    if (_loading || !_own.contains(place) || !mounted) return;
    final c = _ctrl[place]!;
    final price = PlacePrice(fees: double.tryParse(c[0].text), priceSixMonths: double.tryParse(c[1].text), priceMonthly: double.tryParse(c[2].text));
    context.read<CourseFormProvider>().setModePrice(place, price.isEmpty ? null : price);
  }

  void _setSame(String place, bool same) {
    final d = widget.draft;
    setState(() {
      if (same) {
        _own.remove(place);
      } else {
        _own.add(place);
        // start from the base plans, so the teacher changes only what differs
        final c = _ctrl[place]!;
        if (c.every((x) => x.text.isEmpty)) {
          c[0].text = d.price.text;
          c[1].text = d.priceSixMonths.text;
          c[2].text = d.priceMonthly.text;
        }
      }
    });
    if (same) {
      context.read<CourseFormProvider>().setModePrice(place, null);
    } else {
      _push(place);
    }
  }

  @override
  void dispose() {
    for (final l in _ctrl.values) {
      for (final c in l) {
        c.dispose();
      }
    }
    super.dispose();
  }

  Widget _row(BuildContext context, CourseFormProvider p, String place) {
    final c = context.colors;
    final d = widget.draft;
    final own = _own.contains(place);
    final sym = p.selectedCurrency.symbol;
    final ctrl = _ctrl[place]!;
    final fields = [
      ('price_yearly_label', ctrl[0], true),
      ('price_six_months_label', ctrl[1], d.priceSixMonths.text.trim().isNotEmpty || ctrl[1].text.isNotEmpty),
      ('price_monthly_label', ctrl[2], d.priceMonthly.text.trim().isNotEmpty || ctrl[2].text.isNotEmpty),
    ].where((f) => f.$3).toList();
    return Container(
      key: ValueKey('wizard.place_price.$place'),
      padding: AppSpace.card,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          ExcludeSemantics(
            child: Icon(place == 'home' ? Icons.directions_walk_rounded : Icons.storefront_outlined, size: AppIconSize.md, color: c.primary),
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(wizardPlacePriceTitle(place), style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
        ]),
        AppSwitchTile(
          key: ValueKey('wizard.place_price.$place.same'),
          title: 'r2_wz_same_price'.tr,
          value: !own,
          onChanged: (v) => _setSame(place, v),
        ),
        if (own) ...[
          const SizedBox(height: AppSpace.xs),
          WzThree(children: [
            for (final f in fields)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(f.$1.tr, style: AppType.meta(context)),
                const SizedBox(height: AppSpace.xxs),
                WzUnitField(controller: f.$2, label: '${wizardPlacePriceTitle(place)} ${f.$1.tr}', unit: sym, decimals: true),
              ]),
          ]),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    if (_loads != p.deliveryLoads) {
      _loads = p.deliveryLoads;
      // after the frame: the fields' own listeners rebuild them
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _load(p));
      });
    }
    final places = p.priceRowPlaces;
    if (places.isEmpty) return const SizedBox.shrink();
    return Column(key: const ValueKey('wizard.place_prices'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < places.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), _row(context, p, places[i])],
    ]);
  }
}
