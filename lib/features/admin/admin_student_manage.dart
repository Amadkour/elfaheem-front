// lib/features/admin/admin_student_manage.dart — managing a student from their detail (D-290, phase 4).
//
// Everything the old management sheet held lives here, for those whose `can.manage` is true, in whichever host shows
// the detail (the Students list's panel, a panel over another list, the full page):
//
//   the header's quick actions   Edit · Message · View as (super admins)
//   the courses section          Enrol; on a course: Remove (with the reason it is recorded under) · Allow resubscribe
//   the sections under the data  Subscription & payments (Grant) · Account & devices · Controls (verify, reset MFA,
//                                deactivate, delete in the dashed danger box) — redesign A2 (AdmStudents)
//
// Loaded on demand through loadStudentManage (design/master_detail/student_detail.dart): `deferred`, so learners and
// teachers never download it. Reads and writes `/api/v1/admin/users/{id}` through AdminUsersProvider.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart';
import 'package:flutter_education_app/design/master_detail/student_detail.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart' show MyAuthProvider;
import 'admin_common.dart';
import 'admin_labels.dart';
import 'admin_mfa_page.dart' show confirmResetUserMfa, mfaResetLabel;
import 'admin_models.dart';
import 'admin_providers.dart';
import 'admin_send_message_page.dart';
import 'admin_users_page.dart' show openAdminUserForm;
import 'admin_view_as_page.dart' show startViewAs;
import 'sup/sup_parts_g.dart';

/// See [loadStudentManage].
StudentManage createStudentManage(EntityRef student, {required VoidCallback onChanged, required VoidCallback onDeleted}) =>
    _AdminStudentManage(student, onChanged: onChanged, onDeleted: onDeleted);

/// The provider's calls without its list: the detail has no rows of users to refresh.
class _UserCalls extends AdminUsersProvider {
  _UserCalls() : super('student');

  @override
  Future<void> refresh() async {}
}

/// A super admin on screen (a host without the auth provider above it: no).
bool _isSuper(BuildContext context) {
  try {
    return isSuperNow(context);
  } on ProviderNotFoundException {
    return false;
  }
}

/// The reasons a manager can record when taking a student out of a course (the server's WITHDRAWAL_CODES without the
/// ones only the system writes).
const _reasonCodes = ['admin', 'price', 'time', 'content_mismatch', 'quality', 'technical', 'personal', 'not_passed', 'other'];

class _AdminStudentManage extends StudentManage {
  _AdminStudentManage(this.student, {required this.onChanged, required this.onDeleted}) {
    _load();
  }

  final EntityRef student;
  final VoidCallback onChanged;
  final VoidCallback onDeleted;
  final _p = _UserCalls();

  UserDetail? _detail;
  bool _loading = true;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _load() async {
    final d = await _p.detail(student.id);
    if (_disposed) return;
    _detail = d ?? _detail;
    _loading = false;
    notifyListeners();
  }

  Future<void> _retry() async {
    _loading = true;
    notifyListeners();
    await _load();
  }

  /// After a change on the server: this part and the rest of the detail load again.
  Future<void> _changed() async {
    await _load();
    if (!_disposed) onChanged();
  }

  // ── quick actions ──────────────────────────────────────────────────────────

  @override
  List<EntityPanelAction> headerActions(BuildContext context) {
    final d = _detail;
    if (d == null) return const [];
    final u = d.user;
    return [
      EntityPanelAction(
        key: const ValueKey('admin.user_edit'),
        icon: Icons.edit_rounded,
        label: 'btn_edit'.tr,
        onPressed: () async {
          await openAdminUserForm(context, _p, existing: u);
          await _changed();
        },
      ),
      EntityPanelAction(
        key: const ValueKey('md.student.message'),
        icon: Icons.send_rounded,
        label: 'md_p4_message'.tr,
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => AdminSendMessagePage(student: {'id': u.id, 'name': u.name}))),
      ),
      if (_isSuper(context))
        EntityPanelAction(
          key: const ValueKey('admin.user_view_as'),
          icon: Icons.visibility_rounded,
          label: 'view_as_user'.tr,
          onPressed: () =>
              startViewAs(Navigator.of(context, rootNavigator: true), id: u.id, name: u.name, role: u.role),
        ),
    ];
  }

  // ── courses ────────────────────────────────────────────────────────────────

  @override
  Widget? coursesAction(BuildContext context) => _detail == null
      ? null
      : AppButton.tonal(
          key: const ValueKey('md.student.enrol'),
          label: 'admin_enrol'.tr,
          icon: Icons.add_rounded,
          size: AppButtonSize.sm,
          onPressed: () async {
            final course = await _pickCourse(context, _p, student.name);
            if (course != null && await _p.enroll(student.id, course.id)) await _changed();
          },
        );

  /// The server's own answer when the detail has loaded, else the row's state.
  bool _canResubscribe(EnrollmentRow row) {
    for (final e in _detail?.enrollments ?? const <Map<String, dynamic>>[]) {
      if (asInt(e['course_id']) == row.subject.id) return e['can_resubscribe'] == true;
    }
    return row.enrollment.state == 'withdrawn' || row.enrollment.state == 'expired';
  }

  @override
  List<EntityPanelAction> courseActions(BuildContext context, EnrollmentRow row) {
    final courseId = row.subject.id;
    return [
      if (_canResubscribe(row))
        EntityPanelAction(
          key: ValueKey('md.student.resubscribe.$courseId'),
          icon: Icons.autorenew_rounded,
          label: 'admin_allow_resubscribe'.tr,
          onPressed: () async {
            final mode = await _resubscribeDialog(context);
            if (mode != null && await _p.allowResubscribe(student.id, courseId, mode: mode)) await _changed();
          },
        ),
      if (row.enrollment.state != 'withdrawn')
        EntityPanelAction(
          key: ValueKey('md.student.remove.$courseId'),
          icon: Icons.remove_circle_outline_rounded,
          label: 'admin_remove'.tr,
          danger: true,
          onPressed: () async {
            final why = await _removeSheet(context, student.name, row.subject.name);
            if (why == null) return;
            if (await _p.unenroll(student.id, courseId, reasonCode: why.$1, reason: why.$2)) await _changed();
          },
        ),
    ];
  }

  // ── sections ───────────────────────────────────────────────────────────────

  @override
  List<Widget> sections(BuildContext context) {
    final d = _detail;
    Widget card(String key, String title, IconData icon, Widget child, {Widget? trailing}) => EntitySectionCard(
          spec: EntitySectionSpec(key, icon: icon, titleKey: title, shape: EntitySectionShape.block),
          trailing: trailing,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs), child: child),
        );
    if (d == null) {
      return [
        card(
          'admin_controls',
          'a2g_controls',
          Icons.admin_panel_settings_outlined,
          _loading
              ? const AppListSkeleton(items: 2, padding: EdgeInsets.zero)
              : AppErrorState(message: 'admin_could_not_load_data'.tr, onRetry: _retry, compact: true),
        ),
      ];
    }
    final u = d.user;
    // redesign A2 (AdmStudents, the reference's tabs folded into the detail's one scroll): Subscription & payments,
    // Account & devices, then the controls with the danger zone
    return [
      card('admin_subscription', 'a2g_sub_pay', Icons.card_membership_rounded, _subscription(context, d, u)),
      card('admin_devices', 'a2g_account_devices', Icons.devices_rounded, _account(context, d, u)),
      card('admin_controls', 'a2g_controls', Icons.admin_panel_settings_outlined, _controls(context, u)),
    ];
  }

  Widget _subscription(BuildContext context, UserDetail d, AdminUser u) {
    final sub = d.subscriptions.isEmpty ? null : d.subscriptions.first;
    final left = _daysLeft(sub);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdmSubHero(
        title: 'a2g_sub_title'.tr,
        badge: sub == null ? null : _subBadge(sub.status),
        empty: 'admin_no_subscription'.tr,
        facts: sub == null
            ? const []
            : [
                ('a2g_plan'.tr, planLabel(sub.planCode)),
                ('a2g_from'.tr, _day(sub.startsAt)),
                ('a2g_until'.tr, _day(sub.endsAt)),
                ('a2g_amount'.tr, sub.grantedByAdmin ? 'a2g_admin_grant'.tr : money(sub.amount, sub.currency)),
                ('a2g_method'.tr, _method(sub)),
                if (left != null) ('a2g_left'.tr, daysText(left)),
              ],
        actions: [
          AdmHeroSolidButton(
            key: const ValueKey('md.student.grant'),
            label: 'a2g_grant_sub'.tr,
            icon: Icons.add_rounded,
            onTap: () async {
              if (await _grantSheet(context, _p, u, sub) && !_disposed) await _changed();
            },
          ),
        ],
      ),
      // the history is the detail's own Subscriptions section (lib/design), not repeated here
    ]);
  }

  Widget _account(BuildContext context, UserDetail d, AdminUser u) {
    String verified(String key) => !u.j.containsKey(key)
        ? '—'
        : (u.j[key] == true ? 'a2g_verified'.tr : 'a2g_not_verified'.tr);
    final switched = d.lastDeviceSwitchAt;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdmFactGrid(facts: [
        AdmFact(label: 'a2g_country'.tr, value: u.country),
        AdmFact(label: 'a2g_birth'.tr, value: _day(u.dob)),
        AdmFact(label: 'a2g_logins'.tr, value: '${u.loginTimes}'),
        AdmFact(label: 'a2g_col_joined'.tr, value: _day(u.createdAt)),
        AdmFact(label: 'a2g_email_fact'.tr, value: verified('email_verified')),
        AdmFact(label: 'a2g_phone_fact'.tr, value: verified('phone_verified')),
      ]),
      const SizedBox(height: AppSpace.md),
      AdmSecHeading(
        title: 'a2g_devices'.tr,
        note: switched == null ? null : mdText('a2g_last_switch', {'d': _ago(switched)}),
      ),
      if (d.devices.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Text('admin_no_registered_devices'.tr, style: AppType.body(context)),
        ),
      for (var i = 0; i < d.devices.length; i++)
        AdmListLine(
          icon: _deviceIcon(d.devices[i].deviceName),
          title: d.devices[i].deviceName,
          line: [
            mdText('a2g_since', {'d': _day(d.devices[i].boundAt, pattern: 'd MMMM')}),
            if (d.devices[i].lastSeenAt != null) mdText('a2g_last_used', {'d': _ago(d.devices[i].lastSeenAt)}),
          ].join(t('، ', ', ')),
          last: i == d.devices.length - 1,
          trailing: AppIconButton(
            key: ValueKey('md.student.device.${d.devices[i].id}'),
            icon: Icons.delete_outline_rounded,
            tooltip: 'delete'.tr,
            onPressed: () async {
              if (await _p.removeDevice(u.id, d.devices[i].id)) await _changed();
            },
          ),
        ),
      if (d.devices.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        AppButton.secondary(
          key: const ValueKey('md.student.reset_devices'),
          label: 'a2g_reset_devices'.tr,
          icon: Icons.sync_rounded,
          expand: true,
          onPressed: () async {
            final ok = await confirm(context, message: 'admin_remove_all_devices_and_reset_the'.tr, danger: true);
            if (ok && await _p.resetDevices(u.id)) await _changed();
          },
        ),
      ],
    ]);
  }

  Widget _controls(BuildContext context, AdminUser u) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // account state: verify / unverify, Activate (not a danger action), a lost authenticator
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
        if (!u.isActive)
          AppButton.tonal(
            key: const ValueKey('admin.user_activate'),
            label: 'admin_activate_account'.tr,
            icon: Icons.check_circle_rounded,
            onPressed: () async {
              final ok = await confirm(context, message: 'admin_activate_this_account'.tr);
              if (ok && await _p.setActive(u.id, true)) await _changed();
            },
          ),
        AppButton.secondary(
          key: const ValueKey('admin.user_verify'),
          // an ACTION label ("Remove verification" / "Verify"), not the current state
          label: u.isVerified ? 'admin_unverify_account'.tr : 'admin_verify_account'.tr,
          icon: u.isVerified ? Icons.gpp_bad_rounded : Icons.verified_rounded,
          onPressed: () async {
            final ok = await confirm(
              context,
              message: u.isVerified ? 'admin_unverified_this_account'.tr : 'admin_verified_this_account'.tr,
              danger: u.isVerified,
            );
            if (ok && await _p.setVerified(u.id, !u.isVerified)) await _changed();
          },
        ),
        // super admin: a user who lost both the phone and the recovery codes (the server answers mfa_not_enabled when
        // there is nothing to remove)
        if (_isSuper(context) && context.read<MyAuthProvider>().currentUser?.id != u.id)
          AppButton.ghost(
            key: const ValueKey('admin.user_mfa_reset'),
            label: mfaResetLabel(),
            icon: Icons.phonelink_erase_rounded,
            onPressed: () => confirmResetUserMfa(context, userId: u.id, name: u.name),
          ),
      ]),
      const SizedBox(height: AppSpace.md),
      // the reference's dashed danger box: only Deactivate and Delete are red
      AdmDangerZone(
        title: 'a2g_danger'.tr,
        line: 'a2g_danger_line'.tr,
        actions: [
          if (u.isActive)
            AppButton.danger(
              key: const ValueKey('admin.user_deactivate'),
              dangerOutline: true,
              label: 'admin_deactivate_account'.tr,
              icon: Icons.block_rounded,
              onPressed: () async {
                final ok = await confirm(context, message: '${u.name}\n${'admin_deactivate_this_account'.tr}', danger: true);
                if (ok && await _p.setActive(u.id, false)) await _changed();
              },
            ),
          AppButton.danger(
            key: const ValueKey('admin.user_delete'),
            dangerOutline: true,
            label: 'delete'.tr,
            icon: Icons.delete_outline_rounded,
            onPressed: () async {
              final ok = await confirm(context,
                  message: '${u.name}\n${'admin_permanently_delete_this_user_this'.tr}', danger: true);
              if (ok && await _p.remove(u.id)) onDeleted();
            },
          ),
        ],
      ),
    ]);
  }
}

// ── small readers ────────────────────────────────────────────────────────────

DateTime? _utc(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? null : (d.isUtc ? d : d.toUtc());
}

/// "26 August 2026" on the platform's calendar; "—" without a date.
String _day(String? iso, {String pattern = 'd MMMM y'}) {
  final d = _utc(iso);
  return d == null ? '—' : AppTime.date(d, pattern: pattern);
}

String _ago(String? iso) {
  final d = _utc(iso);
  return d == null ? '—' : mdAgo(d);
}

/// The days an active subscription still has; null when it is not running.
int? _daysLeft(SubInfo? s) {
  final end = _utc(s?.endsAt);
  if (s == null || s.status != 'active' || end == null) return null;
  final left = end.difference(DateTime.now().toUtc()).inDays;
  return left < 0 ? 0 : left;
}

String _method(SubInfo s) {
  final m = s.paymentMethod;
  if (s.grantedByAdmin || m == 'admin') return 'a2g_admin_grant'.tr;
  return m == null || m.isEmpty ? '—' : paymentMethodLabel(m);
}

Widget _subBadge(String status) => AppStatusBadge(
      label: subscriptionStatusLabel(status),
      dense: true,
      tone: switch (status) {
        'active' => AppTone.success,
        'pending' => AppTone.warning,
        'rejected' => AppTone.danger,
        _ => AppTone.neutral,
      },
    );

IconData _deviceIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('mac') || n.contains('windows') || n.contains('laptop') || n.contains('لابتوب')) {
    return Icons.laptop_rounded;
  }
  if (n.contains('ipad') || n.contains('tab')) return Icons.tablet_android_rounded;
  return Icons.phone_iphone_rounded;
}

// ── sheets ───────────────────────────────────────────────────────────────────

/// The sheet's pinned footer: the one filled button, Cancel beside it.
Widget _footer(BuildContext context, Widget primary) => DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.colors.divider, width: AppBorder.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(children: [
          Expanded(child: primary),
          AppSpace.gapSm,
          AppButton.secondary(label: 'cancel'.tr, onPressed: () => Navigator.pop(context)),
        ]),
      ),
    );

/// Grant a subscription (the reference's `منح اشتراك`): monthly / yearly / custom days as radio cards, each with the
/// day it ends (a running subscription is extended from its end, as the server does), the reason, then Grant.
/// True when the server granted it.
Future<bool> _grantSheet(BuildContext context, AdminUsersProvider p, AdminUser u, SubInfo? current) async {
  final granted = await showAppSheet<bool>(
    context,
    (ctx) => AdminGrantSheet(provider: p, user: u, current: current),
  );
  return granted == true;
}

/// The grant sheet's body; public for the layout harness.
class AdminGrantSheet extends StatefulWidget {
  const AdminGrantSheet({super.key, required this.provider, required this.user, this.current});

  final AdminUsersProvider provider;
  final AdminUser user;
  final SubInfo? current;

  @override
  State<AdminGrantSheet> createState() => _AdminGrantSheetState();
}

class _AdminGrantSheetState extends State<AdminGrantSheet> {
  final _days = TextEditingController();
  final _note = TextEditingController();
  String _plan = 'monthly';
  bool _busy = false;

  @override
  void dispose() {
    _days.dispose();
    _note.dispose();
    super.dispose();
  }

  /// "30 days, ends 12 December" / "…, extends the current one to 2 August 2028".
  String _line(int days) {
    final cur = widget.current;
    final curEnd = cur != null && cur.status == 'active' ? _utc(cur.endsAt) : null;
    final now = DateTime.now().toUtc();
    final from = curEnd != null && curEnd.isAfter(now) ? curEnd : now;
    final n = daysText(days);
    final end = AppTime.date(from.add(Duration(days: days)), pattern: 'd MMMM y');
    return mdText(from == now ? 'a2g_grant_ends' : 'a2g_grant_extends', {'n': n, 'd': end});
  }

  Future<void> _submit() async {
    final days = int.tryParse(_days.text.trim());
    if (_plan == 'custom' && (days == null || days < 1)) {
      toast('admin_enter_a_valid_number_of_days'.tr, error: true);
      return;
    }
    final note = _note.text.trim();
    setState(() => _busy = true);
    final ok = await widget.provider.grant(
      widget.user.id,
      planCode: _plan == 'custom' ? null : _plan,
      days: _plan == 'custom' ? days : null,
      note: note.isEmpty ? null : note,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdmSheetHead(
        icon: Icons.workspace_premium_outlined,
        tone: c.kit.accent(AppAccent.sun),
        title: mdText('a2g_grant_title', {'name': widget.user.name}),
      ),
      Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('a2g_grant_line'.tr, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.sm),
            for (final (k, title, line) in [
              ('monthly', 'a2g_monthly'.tr, _line(30)),
              ('yearly', 'a2g_yearly'.tr, _line(365)),
              ('custom', 'a2g_custom'.tr, 'a2g_custom_line'.tr),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AdmOption(
                  key: ValueKey('md.student.grant.$k'),
                  title: title,
                  line: line,
                  selected: _plan == k,
                  onTap: () => setState(() => _plan = k),
                ),
              ),
            if (_plan == 'custom')
              AppNumberField(controller: _days, label: 'admin_days_2'.tr, min: 1),
            const SizedBox(height: AppSpace.xs),
            AppField(controller: _note, label: 'a2g_reason'.tr, hint: 'a2g_reason_hint'.tr, maxLines: 3),
          ]),
        ),
      ),
      _footer(
        context,
        AppButton.primary(
          key: const ValueKey('md.student.grant_confirm'),
          label: 'a2g_grant_cta'.tr,
          busy: _busy,
          expand: true,
          onPressed: _submit,
        ),
      ),
    ]);
  }
}

/// Returns 'allow_payment' (student pays again) | 'reopen' (re-activate, no payment) | null.
Future<String?> _resubscribeDialog(BuildContext context) => showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: dir,
        child: AppAlertDialog(
          title: Text('admin_allow_resubscribe'.tr),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppButton.secondary(label: 'admin_resubscribe_allow_payment'.tr, expand: true, onPressed: () => Navigator.pop(ctx, 'allow_payment')),
            AppSpace.gapXs,
            AppButton.secondary(label: 'admin_resubscribe_reopen'.tr, expand: true, onPressed: () => Navigator.pop(ctx, 'reopen')),
          ]),
          actions: [AppButton.ghost(label: 'cancel'.tr, onPressed: () => Navigator.pop(ctx))],
        ),
      ),
    );

/// The course to enrol the student in (the reference's `سجّل … في دورة`): a search, the courses as radio cards with
/// their cover, teacher and students, a note that this opens the course without payment, then "Enrol in the course".
Future<AdminCourse?> _pickCourse(BuildContext context, AdminUsersProvider p, String student) async {
  final courses = await p.courseChoices();
  if (!context.mounted) return null;
  if (courses.isEmpty) {
    toast('admin_no_courses'.tr, error: true);
    return null;
  }
  return showAppSheet<AdminCourse>(context, (ctx) => AdminEnrollSheet(courses: courses, student: student));
}

/// The enrol sheet's body; public for the layout harness.
class AdminEnrollSheet extends StatefulWidget {
  const AdminEnrollSheet({super.key, required this.courses, required this.student});

  final List<AdminCourse> courses;
  final String student;

  @override
  State<AdminEnrollSheet> createState() => _AdminEnrollSheetState();
}

class _AdminEnrollSheetState extends State<AdminEnrollSheet> {
  String _query = '';
  AdminCourse? _picked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? widget.courses
        : widget.courses.where((c) => '${c.name} ${c.teacherName}'.toLowerCase().contains(q)).toList();
    final first = widget.student.trim().split(RegExp(r'\s+')).first;
    final picked = _picked;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdmSheetHead(icon: Icons.menu_book_outlined, title: mdText('a2g_enroll_title', {'name': first})),
      Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppSearchField(hint: 'a2g_enroll_search'.tr, dense: true, onChanged: (v) => setState(() => _query = v)),
            const SizedBox(height: AppSpace.sm),
            for (final course in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AdmOption(
                  key: ValueKey('md.student.enrol.${course.id}'),
                  leading: AdmCourseCover(url: course.imageUrl, seed: course.id),
                  title: course.name,
                  line: [
                    if (course.teacherName.isNotEmpty) course.teacherName,
                    countText(course.studentsCount,
                        ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالب', en1: '1 student', en: '{n} students', ar0: 'لا طلاب بعد', en0: 'No students yet'),
                  ].join(t('، ', ', ')),
                  selected: picked?.id == course.id,
                  onTap: () => setState(() => _picked = course),
                ),
              ),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Text('md_no_results'.tr, textAlign: TextAlign.center, style: AppType.body(context)),
              ),
            const SizedBox(height: AppSpace.xs),
            AdmNoticeBanner(icon: Icons.help_outline_rounded, text: mdText('a2g_enroll_note', {'name': first})),
          ]),
        ),
      ),
      _footer(
        context,
        AppButton.primary(
          key: const ValueKey('md.student.enrol_confirm'),
          label: picked == null ? 'a2g_enroll_pick'.tr : mdText('a2g_enroll_cta', {'course': picked.name}),
          expand: true,
          onPressed: picked == null ? null : () => Navigator.pop(context, picked),
        ),
      ),
    ]);
  }
}

/// Why the student leaves the course: the reason it is recorded under and an optional note; null when cancelled.
Future<(String, String?)?> _removeSheet(BuildContext context, String student, String course) async {
  var code = _reasonCodes.first;
  final note = TextEditingController();
  final result = await showAppSheet<(String, String?)>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, set) => AppSheetContent(title: 'md_p4_remove_title'.tr, children: [
        Text(mdText('md_p4_remove_body', {'s': student, 'c': course}), style: AppType.body(ctx)),
        const SizedBox(height: AppSpace.md),
        Text('md_p4_remove_reason'.tr, style: AppType.label(ctx)),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          for (final r in _reasonCodes)
            AppChoiceChip(label: mdReasonLabel(r), selected: code == r, onTap: () => set(() => code = r)),
        ]),
        const SizedBox(height: AppSpace.sm),
        AppField(controller: note, label: 'md_p4_remove_note'.tr, maxLines: 3),
        const SizedBox(height: AppSpace.md),
        Row(children: [
          Expanded(child: AppButton.secondary(label: 'exam_cancel'.tr, onPressed: () => Navigator.pop(ctx))),
          AppSpace.gapSm,
          Expanded(
            child: AppButton.danger(
              key: const ValueKey('md.student.remove_confirm'),
              label: 'admin_remove'.tr,
              onPressed: () {
                final text = note.text.trim();
                Navigator.pop(ctx, (code, text.isEmpty ? null : text));
              },
            ),
          ),
        ]),
      ]),
    ),
  );
  disposeAfterRoute([note]);
  return result;
}
