// lib/features/subscription/subscription_screen.dart
//
// The student paywall. Opened at '/subscription' — automatically by ApiClient
// when the server answers 402 SUBSCRIPTION_REQUIRED, and from the profile page.
//
// It tells the truth about WHO asks for the subscription (`reason`: the person's
// organization's fee policy, with its name and contact, or the platform) and
// never loops: "Continue" is offered only while the server says the person has
// access, and a Continue that lands straight back here (an older server whose
// status ignores the organization rule, QA H1) shows "access isn't open yet"
// with refresh + log out instead of the "app is free" page again.
library;

import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_area.dart' show AppArea;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'dart:math' as math;

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase, AppPressScale, AppReveal;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart';
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart'
    show EnrollColumns, EnrollFactRow, EnrollFacts, EnrollNote, EnrollStateMark, EnrollTotalRow, ReceiptReviewSteps, enrollMoney, enrollWide;
import 'package:flutter_education_app/features/payments/subscription/subscription_provider.dart';

class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => SubscriptionProvider()..load(),
    // the money area of the redesign (S-D)
    child: const SdArea(area: AppArea.money, child: _View()),
  );
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  String? planCode;
  String method = 'bank_transfer';
  final _sender = TextEditingController();
  final _phone = TextEditingController();
  final _ref = TextEditingController();
  XFile? _proof;
  bool busy = false;

  @override
  void dispose() {
    _sender.dispose();
    _phone.dispose();
    _ref.dispose();
    super.dispose();
  }

  SubPlan? _plan(SubscriptionProvider p) {
    for (final x in p.plans) {
      if (x.code == planCode) return x;
    }
    return null;
  }

  /// When "Continue" was last pressed (static: a 402 rebuilds this page from scratch).
  static DateTime? _continuedAt;

  /// The server answered 402 again right after "Continue": its status and its guard disagree.
  bool get _bouncedBack => _continuedAt != null && DateTime.now().difference(_continuedAt!) < const Duration(seconds: 30);

  void _goHome() {
    _continuedAt = DateTime.now();
    Navigator.of(context).pushNamedAndRemoveUntil('/dashboard', (r) => false);
  }

  Widget _refreshAndLogout(SubscriptionProvider p) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AppButton.primary(
        label: 'sub_refresh_status'.tr,
        onPressed: () {
          _continuedAt = null;
          p.load();
        },
      ),
      const SizedBox(height: AppSpace.xs),
      ParentComponent(
        featureKey: 'subscription.logout',
        child: AppButton.ghost(label: 'sub_logout'.tr, onPressed: () => context.read<ProfileProvider>().logout(context)),
      ),
    ]);
  }

  /// "{organization} · contact: …" under an organization's request ('' when the server named none).
  String _orgLine(SubscriptionProvider p, bool isAr) {
    final name = p.orgName(isAr), contact = p.orgContact();
    return [
      if (name.isNotEmpty) name,
      if (contact.isNotEmpty) '${'sub_org_contact'.tr} $contact',
    ].join('\n');
  }

  Future<void> _submit(SubscriptionProvider p) async {
    final plan = _plan(p);
    if (plan == null) {
      toast('sub_choose_plan'.tr, error: true);
      return;
    }
    if (!plan.isFree) {
      if (_sender.text.trim().isEmpty) {
        toast('sub_enter_sender'.tr, error: true);
        return;
      }
      if (_proof == null) {
        toast('sub_attach_receipt_error'.tr, error: true);
        return;
      }
    }
    setState(() => busy = true);
    final bytes = _proof == null ? null : await _proof!.readAsBytes();
    final err = await p.subscribe(
      planCode: plan.code,
      method: plan.isFree ? null : method,
      senderName: _sender.text.trim().isEmpty ? null : _sender.text.trim(),
      senderPhone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      reference: _ref.text.trim().isEmpty ? null : _ref.text.trim(),
      proofBytes: bytes,
      proofName: _proof?.name,
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (err != null) {
      toast(err, error: true);
    } else if (p.hasAccess) {
      toast('sub_activated_toast'.tr);
      _goHome();
    } else {
      toast('sub_request_sent'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<SubscriptionProvider>();
    final c = context.colors;
    final plan = _plan(p);
    final isAr = AppConfig.lang == 'ar';

    Widget body;
    var heroTitle = 'sub_title'.tr, heroSub = 'sd_sub_sub'.tr;
    var framed = true; // loading and a failed load stand alone; every other state is a card under the hero
    if (!p.loaded) {
      body = const AppListSkeleton(withAvatar: false);
      framed = false;
    } else if (p.error != null && p.plans.isEmpty) {
      body = AppErrorState(message: p.error!, onRetry: p.load);
      framed = false;
    } else if (p.hasAccess && p.required && p.active != null) {
      final end = DateTime.tryParse('${p.active!['ends_at']}Z') ?? DateTime.tryParse('${p.active!['ends_at']}');
      heroTitle = 'sub_active_title'.tr;
      heroSub = 'c1_sb_active_d'.tr;
      body = AppCard(
        child: AppSuccess(
          title: 'sub_active_title'.tr,
          message: end == null ? null : '${'sub_ends_on'.tr} ${AppTime.date(end)}',
          actionLabel: 'sub_continue'.tr,
          onAction: _goHome,
        ),
      );
    } else if (p.pending != null) {
      heroTitle = 'c1_sb_review'.tr;
      heroSub = 'c1_sb_review_d'.tr;
      body = _Status(
        icon: Icons.schedule_rounded,
        tone: c.kit.warn,
        title: 'c1_en_got_receipt'.tr,
        subtitle: 'sub_review_subtitle'.tr,
        steps: ReceiptReviewSteps(last: 'c1_sb_step3'.tr),
        action: AppButton.primary(label: 'sub_refresh_status'.tr, onPressed: p.load),
      );
    } else if (p.hasAccess && _bouncedBack) {
      // the status says "free" but every other call still answers 402 (an older server): never loop
      heroTitle = 'sub_access_paused'.tr;
      heroSub = 'c1_sb_paused_d'.tr;
      body = _Status(
        icon: Icons.lock_outline_rounded,
        tone: KitTone(c.kit.lock, c.kit.track, c.kit.lockInk),
        title: 'sub_access_paused'.tr,
        subtitle: 'sub_access_paused_hint'.tr,
        action: _refreshAndLogout(p),
      );
    } else if (p.hasAccess) {
      body = _Status(
        icon: Icons.check_rounded,
        tone: c.kit.ok,
        title: p.platformRequired ? 'sub_covered_title'.tr : 'sub_app_free'.tr,
        subtitle: 'sub_no_subscription_needed'.tr,
        action: AppButton.primary(label: 'sub_continue'.tr, onPressed: _goHome),
      );
    } else if (p.plans.isEmpty) {
      // a subscription is needed but none can be bought here: say who to ask
      final org = p.reason == 'organization';
      final line = _orgLine(p, isAr);
      body = _Status(
        icon: org ? Icons.apartment_rounded : Icons.lock_outline_rounded,
        tone: KitTone(c.kit.lock, c.kit.track, c.kit.lockInk),
        title: org ? 'sub_org_requires_title'.tr : 'sub_subscribe_to_continue'.tr,
        subtitle: [org ? 'sub_org_no_plans'.tr : 'sub_no_plans'.tr, if (org && line.isNotEmpty) line].join('\n\n'),
        action: _refreshAndLogout(p),
      );
    } else {
      final transferEnabled = p.transfer['bank_transfer_enabled'] == true || p.transfer['instapay_enabled'] == true;
      final methods = <String, String>{
        if (p.transfer['bank_transfer_enabled'] == true) 'bank_transfer': 'sub_bank_transfer'.tr,
        if (p.transfer['instapay_enabled'] == true) 'instapay': 'InstaPay',
      };
      final shownMethod = method == 'instapay' && p.transfer['instapay_enabled'] != true
          ? 'bank_transfer'
          : (method == 'bank_transfer' && p.transfer['bank_transfer_enabled'] != true ? 'instapay' : method);
      final rejected = p.last != null && '${p.last!['status']}' == 'rejected';
      // ONE entrance (system.md §6): the intro block leads, the plans follow it once; the payment part answers a
      // choice, so it is simply there
      Widget enter(int i, Widget w) => AppReveal(index: i, group: 'subscription', child: w);
      final wide = enrollWide(context);
      final start = AppTime.date(DateTime.now().toUtc(), pattern: 'd MMMM');
      void choose(SubPlan x) {
        setState(() => planCode = x.code);
        p.loadTransferDetails(x.code);
      }

      final cards = [
        for (var i = 0; i < p.plans.length; i++)
          ParentComponent(
            featureKey: 'subscription.plans',
            child: enter(1 + i, _PlanCard(plan: p.plans[i], isAr: isAr, stacked: wide, selected: p.plans[i].code == planCode, onTap: () => choose(p.plans[i]))),
          ),
      ];
      final summary = plan == null
          ? null
          : EnrollFacts(children: [
              EnrollFactRow(first: true, label: 'c1_sb_plan'.tr, value: isAr ? plan.nameAr : plan.nameEn),
              EnrollFactRow(label: 'c1_sb_starts'.tr, value: '${'today'.tr}${isAr ? '، ' : ', '}$start'),
              EnrollTotalRow(label: 'sub_amount'.tr, value: plan.isFree ? 'sub_free'.tr : enrollMoney(plan.price.toDouble(), currencySymbolFor(plan.currency))),
            ]);
      final pay = plan == null || plan.isFree
          ? null
          : Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(
                color: c.kit.well,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: c.kit.line, width: AppBorder.hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('sub_payment_method'.tr, style: AppType.bodyStrong(context)),
                const SizedBox(height: AppSpace.sm),
                if (!transferEnabled)
                  Text('sub_no_payment_methods'.tr, style: AppType.body(context).copyWith(color: c.blockAccentInk(c.danger, c.kit.well)))
                else ...[
                  ParentComponent(
                    featureKey: 'subscription.payment_method',
                    child: AppTabs(
                      expand: true,
                      items: [for (final v in methods.values) AppTabItem(v)],
                      index: math.max(0, methods.keys.toList().indexOf(shownMethod)),
                      onChanged: (i) => setState(() => method = methods.keys.elementAt(i)),
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  ParentComponent(
                    featureKey: 'subscription.transfer_details',
                    child: AppCard(
                      variant: AppCardVariant.flat,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (shownMethod == 'bank_transfer') ...[
                            _Detail('sub_bank'.tr, '${p.transfer['bank_name'] ?? ''}'),
                            _Detail('sub_account'.tr, '${p.transfer['account_name'] ?? ''}'),
                            _Detail('IBAN', '${p.transfer['iban'] ?? ''}', ltr: true),
                            if (p.transfer['bank_instructions'] != null)
                              _Detail('sub_notes'.tr, '${p.transfer['bank_instructions']}'),
                          ] else ...[
                            _Detail('InstaPay', '${p.transfer['instapay_id'] ?? ''}', ltr: true),
                            if (p.transfer['instapay_instructions'] != null)
                              _Detail('sub_notes'.tr, '${p.transfer['instapay_instructions']}'),
                          ],
                      ]),
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  ParentComponent(
                    featureKey: 'subscription.sender_info',
                    child: AppField(controller: _sender, label: 'sub_sender_name'.tr, icon: Icons.person_rounded),
                  ),
                  const SizedBox(height: AppSpace.md),
                  ParentComponent(
                    featureKey: 'subscription.sender_info',
                    child: AppField(
                        controller: _phone,
                        label: 'sub_sender_phone'.tr,
                        icon: Icons.phone_rounded,
                        keyboard: TextInputType.phone,
                        ltr: true),
                  ),
                  const SizedBox(height: AppSpace.md),
                  ParentComponent(
                    featureKey: 'subscription.sender_info',
                    child: AppField(controller: _ref, label: 'sub_reference'.tr, icon: Icons.tag_rounded, ltr: true),
                  ),
                  const SizedBox(height: AppSpace.md),
                  ParentComponent(
                    featureKey: 'subscription.receipt',
                    child: AppButton.secondary(
                      expand: true,
                      label: _proof == null ? 'sub_attach_receipt'.tr : _proof!.name,
                      icon: _proof == null ? Icons.upload_file_rounded : Icons.check_circle_rounded,
                      onPressed: () async {
                        final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
                        if (f != null) setState(() => _proof = f);
                      },
                    ),
                  ),
                ],
              ]),
            );
      body = AppCard(
        padding: AppSpace.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (p.reason == 'organization') ...[
            enter(0, _Intro(title: 'sub_org_requires_title'.tr, hint: ['sub_org_requires_hint'.tr, if (_orgLine(p, isAr).isNotEmpty) _orgLine(p, isAr)].join('\n'))),
            const SizedBox(height: AppSpace.md),
          ],
          if (rejected) ...[
            EnrollNote(
              icon: Icons.warning_amber_rounded,
              tone: c.kit.error,
              title: 'sub_prev_rejected'.tr,
              message: [if (p.last!['rejection_reason'] != null) '${p.last!['rejection_reason']}', 'c1_sb_again'.tr].join(' '),
            ),
            const SizedBox(height: AppSpace.md),
          ],
          Text('sd2_sub_choose'.tr, style: AppType.pageTitle(context)),
          const SizedBox(height: AppSpace.md),
          if (wide && cards.length < 5)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, w) in cards.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: w)],
              ]),
            )
          else
            for (final w in cards) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: w),
          if (summary != null) ...[
            SizedBox(height: wide ? AppSpace.md : AppSpace.xxs),
            if (pay == null) summary else EnrollColumns(main: summary, side: pay),
          ],
          const SizedBox(height: AppSpace.lg),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.hot(
              expand: !wide,
              size: AppButtonSize.lg,
              label: plan == null ? 'sub_choose_plan'.tr : (plan.isFree ? 'sub_activate_free'.tr : 'sub_send_request'.tr),
              busy: busy,
              onPressed: plan == null ? null : () => _submit(p),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
              ParentComponent(
                featureKey: 'subscription.logout',
                child: Center(
                  child: AppButton.ghost(
                    label: 'sub_logout'.tr,
                    onPressed: () => context.read<ProfileProvider>().logout(context),
                  ),
                ),
              ),
        ]),
      );
    }

    return Directionality(
      textDirection: dir,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppHeader(
          title: 'sub_title'.tr,
          showBack: Navigator.of(context).canPop(),
          actions: [AppRefreshAction(onRefresh: p.load), const HelpInfoButton(pageId: 'account.subscription')],
        ),
        // redesign S-D (Stu2Money `screen=subscribe`): the money hero, the plans or the request's state in one card
        // riding up over it
        body: SdArea(
          area: AppArea.money,
          child: framed ? _framed(context, body, title: heroTitle, subtitle: heroSub, refresh: p.load) : body,
        ),
      ),
    );
  }
}

/// [body] riding up over the subscription hero, in one scroll (pull to refresh once loaded).
Widget _framed(BuildContext context, Widget body, {required String title, required String subtitle, Future<void> Function()? refresh}) {
  final list = SdHeroList(hero: AppHero(title: title, subtitle: subtitle, wipe: false), width: AppWidth.wide, children: [body]);
  return refresh == null ? list : AppRefresh(onRefresh: refresh, child: list);
}

/// The paywall's opening block: the one tinted surface of the page (peach), the editorial title, who asks for the
/// subscription and, after a rejection, why — in the danger tone made legible on the block.
class _Intro extends StatelessWidget {
  const _Intro({required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppBlock(
      tone: AppBlockTone.peach,
      child: Builder(builder: (context) {
        final b = AppBlock.colorsOf(context);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.workspace_premium_rounded, size: AppIconSize.xl, color: b.accentInk(c.primary)),
          const SizedBox(height: AppSpace.sm),
          Semantics(header: true, child: Text(title, style: AppType.headline(context).copyWith(color: b.ink))),
          if (hint != null && hint!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(hint!, style: AppType.body(context).copyWith(color: b.muted)),
          ],
        ]);
      }),
    );
  }
}

/// One plan as a radio card (Stu2Money `.mn-plan`): the name over the length with the price at the end, or on the wide
/// layout ([stacked]) the name, the large price and the length; the chosen one is ringed.
class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.isAr, required this.selected, required this.onTap, this.stacked = false});

  final SubPlan plan;
  final bool isAr, selected, stacked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final name = Text(isAr ? plan.nameAr : plan.nameEn, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context));
    final days = Text(
        plan.savingPercent == null ? '${appNumber(plan.durationDays)} ${'sub_days'.tr}' : 'w3_save_n'.tr.replaceAll('{p}', appPercent(plan.savingPercent!)),
        style: AppType.meta(context));
    final price = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: stacked ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Text(plan.isFree ? 'sub_free'.tr : enrollMoney(plan.price.toDouble(), currencySymbolFor(plan.currency)), maxLines: 1, style: AppType.figure(context)),
    );
    final card = Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: AppPressScale(
        child: AnimatedContainer(
          duration: motion.fast,
          curve: AppEase.out,
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: radius,
            border: Border.all(color: selected ? c.primaryFill : c.kit.line, width: AppBorder.focus),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.primary + AppSpace.md),
                child: Padding(
                  padding: AppSpace.card,
                  child: stacked
                      ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          name,
                          const SizedBox(height: AppSpace.xxs),
                          price,
                          const SizedBox(height: AppSpace.xxs),
                          days,
                        ])
                      : Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [name, days])),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(child: price),
                        ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!plan.mostChosen) return card;
    // `.mn-plan .bdg`: on the card's top edge, at its end
    return Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
      card,
      PositionedDirectional(
        top: -AppSpace.sm,
        end: AppSpace.md,
        child: ExcludeSemantics(
          child: AppStatusBadge(label: 'w3_most_chosen'.tr, tone: AppTone.warning, dense: true),
        ),
      ),
    ]);
  }
}

/// A line of the transfer details: the label in meta, the value in the row face (copyable; IBAN and ids LTR).
class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value, {this.ltr = false});

  final String label, value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: Text(label, style: AppType.meta(context))),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            flex: 5,
            child: ltr
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: SelectableText(value, maxLines: 1, textDirection: TextDirection.ltr, style: AppType.row(context)),
                  )
                : SelectableText(value, style: AppType.row(context)),
          ),
        ]),
      ),
      Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
    ]);
  }
}

/// A full-page state (under review, paused, nothing to buy): the round mark in the state's tone, the title, one line of
/// direction, the receipt's steps and ONE action.
class _Status extends StatelessWidget {
  const _Status({required this.icon, required this.tone, required this.title, required this.subtitle, required this.action, this.steps});

  final IconData icon;
  final KitTone tone;
  final String title, subtitle;
  final Widget action;
  final Widget? steps;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xl),
        child: Column(children: [
          EnrollStateMark(icon: icon, tone: tone),
          const SizedBox(height: AppSpace.md),
          Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: AppType.pageTitle(context))),
          const SizedBox(height: AppSpace.xs),
          Text(subtitle, textAlign: TextAlign.center, style: AppType.body(context)),
          if (steps != null) ...[
            const SizedBox(height: AppSpace.md),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppTouch.primary * 4), child: steps!),
          ],
          const SizedBox(height: AppSpace.md),
          action,
        ]),
      );
}
