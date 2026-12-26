// lib/features/teachers/teachers_hub_parts.dart — the plain-values pieces of the student's teacher screens (Stu2Teachers,
// S11): the seat squares, a package's facts table, the state box beside it, a package row on a teacher's page, a
// teacher on "My teachers". Every widget takes plain values, reads no provider, and sits on the kit tokens.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/share/external_link.dart' show openExternalLink;
import 'package:flutter_education_app/features/hubs/packages_hub.dart' show PackageContact;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuFramed;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// `.tc-seats`: one small square per seat, the taken ones filled (Stu2Teachers). More than [kMax] seats are shown in
/// proportion, so a class of 200 never fills the screen.
class TeacherSeatDots extends StatelessWidget {
  const TeacherSeatDots({super.key, required this.taken, required this.max, this.color});

  final int taken, max;

  /// The taken seats' colour; default the kit's warm orange.
  final Color? color;

  static const int kMax = 20;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final shown = max.clamp(0, kMax);
    final filled = max <= 0 ? 0 : (shown * (taken / max)).round().clamp(0, shown);
    final fill = color ?? k.warm;
    return ExcludeSemantics(
      child: Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
        for (var i = 0; i < shown; i++)
          Container(
            width: AppSpace.sm,
            height: AppSpace.sm,
            decoration: BoxDecoration(color: i < filled ? fill : k.line, borderRadius: BorderRadius.circular(AppSpace.xxs)),
          ),
      ]),
    );
  }
}

/// `.tc-sum`: label at the start, value at the end, a hairline between rows; [rows] first, then the schedule block.
class PackageFactsTable extends StatelessWidget {
  const PackageFactsTable({super.key, required this.rows, this.scheduleTitle, this.scheduleNote, this.schedule, this.classes = const []});

  /// The first classes: the day, what it is about, the time. Drawn in place of the [schedule] sentence.
  final List<(String, String, String)> classes;

  final List<(String, String)> rows;

  /// The schedule block: its title and note (one header row) and the sentence of days and times under it.
  final String? scheduleTitle, scheduleNote, schedule;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    Widget row(Widget a, Widget b, {Color? fill}) => Container(
          color: fill,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 2, child: a),
            const SizedBox(width: AppSpace.sm),
            Expanded(flex: 3, child: Align(alignment: AlignmentDirectional.centerEnd, child: b)),
          ]),
        );
    final line = Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: k.line);
    final children = <Widget>[];
    for (final (i, r) in rows.indexed) {
      if (i > 0) children.add(line);
      children.add(row(
        Text(r.$1, style: AppType.body(context).copyWith(color: c.textMedium)),
        Text(r.$2, textAlign: TextAlign.end, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
      ));
    }
    if (scheduleTitle != null) {
      children.add(line);
      children.add(row(
        Text(scheduleTitle!, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
        Text(scheduleNote ?? '', textAlign: TextAlign.end, style: AppType.meta(context).copyWith(color: c.textMedium)),
        fill: c.background,
      ));
      for (final (day, what, time) in classes) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          child: Row(children: [
            Expanded(flex: 3, child: Text(day, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
            const SizedBox(width: AppSpace.xs),
            Expanded(flex: 5, child: Text(what, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textMedium))),
            if (time.isNotEmpty) ...[const SizedBox(width: AppSpace.xs), AppStatusBadge(label: time, tone: AppTone.neutral, dense: true)],
          ]),
        ));
      }
      if (schedule != null) {
        children.add(line);
        children.add(Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Text(schedule!, style: AppType.body(context).copyWith(color: c.textDark)),
        ));
      }
    }
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        border: Border.all(color: k.line, width: AppBorder.strong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// The look of the state box (`.tc-box`): `on` the warm one (a seat to take or to pay for), `plain` full, `ok` mine,
/// `wait` on the waiting list.
enum PackageBoxTone { on, plain, ok, wait }

/// `.tc-box`: the seats, the state in a line, a message, the hold's countdown, the total and ONE button (Stu2Teachers
/// `screen=pack`, in every join state). Plain values.
class PackageStateBox extends StatelessWidget {
  const PackageStateBox({
    super.key,
    required this.seatsTaken,
    required this.seatsMax,
    required this.tone,
    required this.headline,
    this.headlineIcon,
    this.headlineColor,
    this.onCountDone,
    this.message,
    this.countUntil,
    this.countLabel,
    this.total,
    this.totalNote,
    this.primary,
    this.link,
  });

  /// Null: the server did not say (many seats, or no limit): no seats row.
  final int? seatsTaken;
  final int seatsMax;
  final PackageBoxTone tone;
  final String headline;
  final IconData? headlineIcon;

  /// The headline's ink; default the box tone's ink.
  final Color? headlineColor;

  /// The hold or the offer ran out (the page reads the package again).
  final Future<void> Function()? onCountDone;
  final String? message;

  /// A hold or an offer that ends at this UTC instant, with the line before the boxes.
  final DateTime? countUntil;
  final String? countLabel;

  /// The amount to pay and the line under its label ("85 per class, tax included").
  final String? total, totalNote;
  final Widget? primary, link;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final KitTone accent = switch (tone) {
      PackageBoxTone.on => k.warmTone,
      PackageBoxTone.ok => k.ok,
      PackageBoxTone.wait => k.accent(AppAccent.sky),
      PackageBoxTone.plain => KitTone(c.textMedium, c.background, c.textMedium),
    };
    final tinted = tone != PackageBoxTone.plain;
    final seatColor = tone == PackageBoxTone.ok ? k.ok.color : null;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        border: Border.all(color: tinted ? accent.color.withValues(alpha: .35) : k.line, width: AppBorder.strong),
        gradient: tinted
            ? LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [c.cardBg, accent.tint])
            : null,
        color: tinted ? null : c.background,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (seatsTaken != null) ...[Row(children: [
          Text(packageSeatsLabel(), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Align(alignment: AlignmentDirectional.centerEnd, child: TeacherSeatDots(taken: seatsTaken!, max: seatsMax, color: seatColor)),
          ),
        ]),
        const SizedBox(height: AppSpace.sm)],
        Row(children: [
          if (headlineIcon != null) ...[Icon(headlineIcon, size: AppIconSize.md, color: headlineColor ?? accent.ink), const SizedBox(width: AppSpace.xs)],
          Expanded(child: Text(headline, style: AppType.section(context).copyWith(color: headlineColor ?? accent.ink))),
        ]),
        if (message != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(message!, style: AppType.body(context).copyWith(color: c.textMedium)),
        ],
        if (countUntil != null) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (countLabel != null) Text(countLabel!, style: AppType.label(context).copyWith(color: c.textMedium)),
            AppCountdown(until: countUntil!, onDone: onCountDone == null ? null : () => onCountDone!()),
          ]),
        ],
        if (total != null) ...[
          const SizedBox(height: AppSpace.md),
          Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: k.line),
          const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(packageAmountLabel(), style: AppType.body(context).copyWith(color: c.textMedium)),
                if (totalNote != null) Text(totalNote!, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(total!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.headline(context).copyWith(color: c.textDark)),
              ),
            ),
          ]),
        ],
        // the amount itself is on the phone's pay bar: only what it comes to per class
        if (total == null && totalNote != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(totalNote!, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        if (primary != null) ...[const SizedBox(height: AppSpace.md), primary!],
        if (link != null) ...[const SizedBox(height: AppSpace.xs), Align(alignment: AlignmentDirectional.centerStart, child: link!)],
      ]),
    );
  }
}

/// "An in-person class: agree the place and the time with the teacher" and its button, under the state box.
class PackageContactBox extends StatelessWidget {
  const PackageContactBox({super.key, required this.icon, required this.title, required this.message, required this.label, this.busy = false, this.onTap});

  final IconData icon;
  final String title, message, label;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppIconBox(icon: icon, tone: AppAreaScope.of(context).tone),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              Text(message, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        AppButton.secondary(
            key: const ValueKey('package.contact'), label: label, icon: Icons.chat_bubble_outline_rounded, expand: true, busy: busy, onPressed: busy ? null : onTap),
      ]),
    );
  }
}

/// What the server answered to "Agree with the teacher": the chat when it is open, the phone ONLY when it was sent, and
/// why there is no chat. The number lives in this sheet and nowhere else.
class PackageContactSheet extends StatelessWidget {
  const PackageContactSheet({super.key, required this.contact, this.teacher = '', this.onChat});

  final PackageContact contact;
  final String teacher;
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = contact.phone;
    final why = switch (contact.chat) {
      'chat_off' => 'u6_contact_off',
      'blocked' => 'u6_contact_blocked',
      'request_sent' => 'u6_contact_sent',
      _ => 'u6_contact_none',
    };
    return AppSheetContent(
      title: 'u6_agree_action'.tr,
      subtitle: teacher.isEmpty ? null : teacher,
      icon: Icons.handshake_outlined,
      children: [
        if (!contact.canChat) ...[
          Text('${why.tr} ${(phone == null ? 'u6_contact_other' : 'u6_contact_by_phone').tr}',
              key: const ValueKey('contact.why'), style: AppType.body(context).copyWith(color: c.textDark)),
          AppSpace.gapMd,
        ],
        if (phone != null) ...[
          Container(
            key: const ValueKey('contact.phone'),
            padding: AppSpace.card,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.tile), border: Border.all(color: c.kit.line, width: AppBorder.strong)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                AppIconBox(icon: Icons.phone_outlined, tone: AppAreaScope.of(context).tone),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('u6_contact_phone'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
                    Text(phoneText(phone), style: AppType.section(context).copyWith(color: c.textDark)),
                  ]),
                ),
                IconButton(
                  key: const ValueKey('contact.copy'),
                  tooltip: 'u6_contact_copy'.tr,
                  constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                  icon: Icon(Icons.copy_rounded, size: AppIconSize.md, color: c.textMedium),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: phone));
                    showAppNotice('u6_contact_copied'.tr);
                  },
                ),
              ]),
              AppSpace.gapSm,
              AppButton.secondary(
                key: const ValueKey('contact.call'),
                label: 'u6_contact_call'.tr,
                icon: Icons.call_outlined,
                expand: true,
                onPressed: () => openExternalLink('tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}', allowTel: true),
              ),
            ]),
          ),
          AppSpace.gapXs,
          Text('u6_contact_tip'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
          AppSpace.gapMd,
        ],
        if (contact.canChat)
          AppButton.hot(
              key: const ValueKey('contact.chat'), label: 'u6_contact_chat'.tr, icon: Icons.chat_bubble_outline_rounded, expand: true, onPressed: onChat),
        AppSpace.gapMd,
      ],
    );
  }
}

/// The two fixed words of the state box.
String packageSeatsLabel() => t('المقاعد', 'Seats');
String packageAmountLabel() => t('المبلغ', 'Amount');

/// A package on a teacher's page (`.tc-pk`): the sessions count in a tinted box, the title, a line, the seat squares
/// with what is left, and the price at the end.
class TeacherPackageRow extends StatelessWidget {
  const TeacherPackageRow({
    super.key,
    required this.sessions,
    required this.sessionsWord,
    required this.title,
    required this.meta,
    required this.seatsTaken,
    required this.seatsMax,
    required this.leftLabel,
    required this.leftTone,
    required this.price,
    this.priceNote,
    this.onTap,
    this.tone,
  });

  /// The box of the sessions count; default the area's own tone.
  final KitTone? tone;

  final String sessions, sessionsWord, title, meta, leftLabel, price;
  final String? priceNote;

  /// Null: not said by the server, no squares; an empty [leftLabel] draws no words.
  final int? seatsTaken;
  final int seatsMax;
  final KitTone leftTone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final scope = tone ?? AppAreaScope.of(context).tone;
    return Material(
      color: c.cardBg,
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: k.line, width: AppBorder.strong),
          ),
          child: Row(children: [
            Container(
              width: AppDashSize.glyph + AppSpace.xs,
              height: AppDashSize.glyph + AppSpace.xs,
              decoration: BoxDecoration(color: scope.tint, borderRadius: BorderRadius.circular(AppRadius.nav)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(sessions, style: AppType.section(context).copyWith(color: scope.ink, height: 1.1)),
                Text(sessionsWord, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: scope.ink)),
              ]),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                if (seatsTaken != null || leftLabel.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xxs),
                  Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (seatsTaken != null) TeacherSeatDots(taken: seatsTaken!, max: seatsMax),
                    if (leftLabel.isNotEmpty) Text(leftLabel, style: AppType.label(context).copyWith(color: leftTone.ink, fontWeight: FontWeight.w700)),
                  ]),
                ],
              ]),
            ),
            const SizedBox(width: AppSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppDashSize.avatar + AppSpace.md),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(price, style: AppType.section(context).copyWith(color: c.textDark)),
                  if (priceNote != null) Text(priceNote!, style: AppType.meta(context).copyWith(color: c.textMedium)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One teacher on "My teachers" (`.tc-mine`): the initial on the subject colour, the name and subject, the package
/// title with its next class, and a "Message" button.
class MyTeacherCard extends StatelessWidget {
  const MyTeacherCard({
    super.key,
    required this.initial,
    required this.name,
    required this.subject,
    required this.tone,
    required this.packageTitle,
    this.nextText,
    this.usedText,
    this.progress,
    this.onTap,
    this.onMessage,
    this.messageLabel,
  });

  final String initial, name, subject, packageTitle;
  final KitTone tone;
  final String? nextText, usedText, messageLabel;

  /// 0..1 of the package's classes held, when the server says.
  final double? progress;
  final VoidCallback? onTap, onMessage;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = context.colors.onHero;
    final who = Row(children: [
      Container(
        width: AppDashSize.avatarSm,
        height: AppDashSize.avatarSm,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: tone.color, borderRadius: BorderRadius.circular(AppRadius.tile), boxShadow: AppShadow.button(context, tone.color)),
        child: Text(initial, style: AppType.section(context).copyWith(color: fg)),
      ),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
          Text(subject, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ]),
      ),
    ]);
    final pack = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(child: Text(packageTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
        if (usedText != null) Text(usedText!, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
      if (progress != null) ...[
        const SizedBox(height: AppSpace.xs),
        AppProgressBar(value: (progress! * 100).clamp(0, 100).toDouble(), color: tone.color),
      ],
      if (nextText != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(nextText!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ],
    ]);
    Widget? message(bool wide) => onMessage == null
        ? null
        : AppButton.secondary(
            label: messageLabel ?? '', size: AppButtonSize.sm, icon: Icons.chat_bubble_outline_rounded, expand: !wide, onPressed: onMessage);
    return AppCard(
      onTap: onTap,
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= 560) {
          return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(flex: 5, child: who),
            const SizedBox(width: AppSpace.md),
            Expanded(flex: 6, child: pack),
            if (message(true) case final m?) ...[const SizedBox(width: AppSpace.md), m],
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          who,
          const SizedBox(height: AppSpace.sm),
          pack,
          if (message(false) case final m?) ...[const SizedBox(height: AppSpace.sm), m],
        ]);
      }),
    );
  }
}

/// "How would you like to study with him?" (Stu2Teachers `.tc-how`): with a group or one to one, each with the price of
/// its cheapest open package, then Book. Plain values; drawn when the teacher has packages of at least one kind.
class TeacherStudyChooser extends StatefulWidget {
  const TeacherStudyChooser({super.key, required this.options, required this.onBook, this.subject, this.bookLabel = '', this.title = ''});

  final List<TeacherStudyOption> options;
  final ValueChanged<int> onBook;
  final String? subject;
  final String title, bookLabel;

  @override
  State<TeacherStudyChooser> createState() => _TeacherStudyChooserState();
}

class TeacherStudyOption {
  const TeacherStudyOption({required this.icon, required this.title, required this.line, required this.price, this.priceNote = '', this.tag = ''});

  final IconData icon;
  final String title, line, price, priceNote, tag;
}

class _TeacherStudyChooserState extends State<TeacherStudyChooser> {
  int _at = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    Widget option(int i) {
      final o = widget.options[i];
      final on = i == _at;
      return Semantics(
        button: true,
        selected: on,
        child: StuFramed(
          key: ValueKey('teacher.study.$i'),
          padding: AppSpace.card,
          color: on ? k.warmTone.tint.withValues(alpha: .4) : null,
          edge: on ? k.warm : null,
          onTap: () => setState(() => _at = i),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              AppIconBox(icon: o.icon, tone: k.accent(i == 0 ? AppAccent.sky : AppAccent.grape)),
              const Spacer(),
              Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: on ? k.warm : k.line),
            ]),
            AppSpace.gapXs,
            Text(o.title, style: AppType.section(context)),
            Text(o.line, style: AppType.meta(context).copyWith(color: c.textMedium)),
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.end, children: [
              Text(o.price, style: AppType.headline(context)),
              if (o.priceNote.isNotEmpty) Text(o.priceNote, style: AppType.meta(context)),
            ]),
            if (o.tag.isNotEmpty) ...[AppSpace.gapXs, AppStatusBadge(label: o.tag, tone: AppTone.neutral, dense: true)],
          ]),
        ),
      );
    }

    return AppCard(
      title: widget.title,
      action: widget.subject == null
          ? null
          : Align(alignment: AlignmentDirectional.centerEnd, child: AppStatusBadge(label: widget.subject!, tone: AppTone.gold, dense: true)),
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 560;
        final n = widget.options.length;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (wide && n > 1)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < n; i++) ...[if (i > 0) const SizedBox(width: AppSpace.md), Expanded(child: option(i))],
              ]),
            )
          else
            for (var i = 0; i < n; i++) ...[if (i > 0) AppSpace.gapSm, option(i)],
          AppSpace.gapMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 260 : double.infinity),
              child: AppButton.hot(
                  key: const ValueKey('teacher.study.book'), label: widget.bookLabel, expand: true, onPressed: () => widget.onBook(_at)),
            ),
          ),
        ]);
      }),
    );
  }
}
