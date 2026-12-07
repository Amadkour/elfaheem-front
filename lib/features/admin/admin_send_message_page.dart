// features/admin/admin_send_message_page.dart
//
// Admin / super-admin broadcast: choose WHO (all students · all teachers · a course's students · one student · one
// teacher) and HOW it appears (e-mail · notification · dialog · dialog with a button that opens a module).
// Layout (redesign SupAds 095 "message to all users"): the hero's figures (reach, messages sent, the last one), WHO as
// choice cards with the size of each whole-role audience, the message, and at the end the reach card with Send and
// the last messages (GET /admin/messages); Send asks in the reference's confirm sheet (096).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:provider/provider.dart' show ProviderNotFoundException;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';

import '../../config/app_config.dart';
import 'admin_common.dart';
import 'admin_message_parts.dart';
import 'admin_page.dart';
import 'adm_frame.dart';
import 'adm_kit.dart' show AdmPage;
import 'sup/sup_kit.dart' show SupPage;
import 'sup/sup_parts_e.dart';
import 'sup/sup_parts_e_ads.dart' show SupOption;
import 'sup/sup_parts_f.dart' show supGrid;
import 'package:flutter_education_app/config/theme/kit_palette.dart' show AppAccent;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_fold_head.dart' show AppFieldPaint;
import 'package:flutter_education_app/design/app_username.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;

class AdminSendMessagePage extends StatefulWidget {
  const AdminSendMessagePage({super.key, this.student, this.teacher});

  /// Opens addressed to this one student (`{id, name}`), e.g. from their detail.
  final Map<String, dynamic>? student;

  /// Opens already addressed to this teacher (`{id, name}`, the Message action of a teacher's detail).
  final Map<String, dynamic>? teacher;

  @override
  State<AdminSendMessagePage> createState() => _AdminSendMessagePageState();
}

class _AdminSendMessagePageState extends State<AdminSendMessagePage> {
  final _api = ApiClient();
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _label = TextEditingController();
  final _customModule = TextEditingController();

  late String _audience = widget.student == null ? 'all_students' : 'student'; // all_students | course | student | all_teachers | teacher
  String _display = 'notification'; //  email | notification | dialog | dialog_action
  String _module = 'course'; // profile | course | notifications | my_courses | subscription | __custom__
  Map<String, dynamic>? _course; //      audience = course, or the course a button opens
  late Map<String, dynamic>? _student = widget.student;
  Map<String, dynamic>? _teacher;
  bool _sending = false;

  /// "Will reach N people": the total of the audience, null while unknown / loading (never blocks sending).
  int? _reach;
  int _reachReq = 0;

  /// The sizes of the whole-role audiences (null while unknown) and the last messages.
  Map<String, int?> _counts = const {'all_students': null, 'all_teachers': null};
  List<Map<String, dynamic>> _history = const [];
  int? _historyTotal;

  /// OPTIONAL `totals {month, read_pct, scheduled}` of GET /admin/messages (need_adm.md).
  Map<String, dynamic> _totals = const {};
  bool _all = false;

  @override
  void initState() {
    super.initState();
    if (widget.teacher != null) {
      _audience = 'teacher';
      _teacher = widget.teacher;
    }
    _refreshReach();
    _loadSide();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _label.dispose();
    _customModule.dispose();
    super.dispose();
  }

  bool get _toTeachers => _audience == 'all_teachers' || _audience == 'teacher';

  /// Teachers have no "course page / my courses / subscription" button targets (student concepts).
  static const _teacherModules = ['profile', 'notifications'];
  static const _customModuleValue = '__custom__';

  bool get _isCustomModule => _module == _customModuleValue;

  bool get _needsCourseForButton => !_toTeachers && _display == 'dialog_action' && _module == 'course';

  bool get _dirty => _title.text.trim().isNotEmpty || _body.text.trim().isNotEmpty;

  /// The size of the audience from data the existing lists already return (the users list's `total`, the picked
  /// course's `students_count`): no extra server route.
  Future<void> _refreshReach() async {
    final my = ++_reachReq;
    int? n;
    switch (_audience) {
      case 'student':
        n = _student == null ? null : 1;
      case 'teacher':
        n = _teacher == null ? null : 1;
      case 'course':
        n = _course == null ? null : (_course!['students'] as num?)?.toInt();
      default:
        setState(() => _reach = null);
        try {
          final r = await _api.get('/api/v1/admin/users',
              queryParams: {'role': _audience == 'all_teachers' ? 'teacher' : 'student', 'size': 1});
          n = r is Map ? (r['total'] as num?)?.toInt() : null;
        } catch (_) {
          n = null;
        }
    }
    if (mounted && my == _reachReq) setState(() => _reach = n);
  }

  Future<void> _pick({required bool course, bool teacher = false}) async {
    final picked = await showAppSheet<Map<String, dynamic>>(
      context,
      (_) => _PickerSheet(
        api: _api,
        title: course
            ? 'admin_choose_a_course'.tr
            : teacher
                ? 'admin_choose_a_teacher'.tr
                : 'admin_choose_a_student'.tr,
        path: course ? '/api/v1/admin/courses' : '/api/v1/admin/users',
        extra: course ? const {} : {'role': teacher ? 'teacher' : 'student'},
        subtitleKey: course ? null : 'gmail',
      ),
    );
    if (picked != null) {
      setState(() {
        if (course) {
          _course = picked;
        } else if (teacher) {
          _teacher = picked;
        } else {
          _student = picked;
        }
      });
      _refreshReach();
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      return _snack('admin_enter_a_title_and_a_message'.tr);
    }
    if (_audience == 'course' && _course == null) {
      return _snack('admin_choose_a_course'.tr);
    }
    if (_audience == 'student' && _student == null) {
      return _snack('admin_choose_a_student'.tr);
    }
    if (_audience == 'teacher' && _teacher == null) {
      return _snack('admin_choose_a_teacher'.tr);
    }
    if (_needsCourseForButton && _course == null) {
      return _snack('admin_choose_the_course_the_button_opens'.tr);
    }

    if (_isCustomModule && _customModule.text.trim().isEmpty) {
      return _snack('admin_enter_custom_module_name'.tr);
    }

    if (!await _confirmSend()) return;

    setState(() => _sending = true);
    try {
      final r = await _api.post(
        '/api/v1/admin/messages',
        body: {
          'audience': _audience,
          if (_audience == 'course') 'course_id': _course!['id'],
          if (_audience == 'student') 'student_id': _student!['id'],
          if (_audience == 'teacher') 'teacher_id': _teacher!['id'],
          'title': _title.text.trim(),
          'body': _body.text.trim(),
          'display_type': _display,
          if (_display == 'dialog_action') ...{
            'action_module': _isCustomModule ? _customModule.text.trim() : _module,
            if (_module == 'course') 'action_target_id': _course!['id'],
            if (_label.text.trim().isNotEmpty) 'action_label': _label.text.trim(),
          },
        },
      );
      final recipients = r is Map ? (r['recipients'] as num?)?.toInt() ?? 0 : 0;
      if (recipients == 0) {
        // nothing was delivered (empty course / no matching students) — do not pretend it worked
        _snack('admin_msg_no_recipients'.tr);
        return;
      }
      _snack(trp('admin_sent_to_users', {'recipients': recipients}));
      _title.clear();
      _body.clear();
      _label.clear();
      _customModule.clear();
    } on ApiException catch (e) {
      _snack(e.message, error: true);
    } catch (_) {
      _snack('admin_send_failed'.tr, error: true); // network error etc. — used to leave the button silently idle
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _setAudience(String v) {
    setState(() {
      _audience = v;
      if (_toTeachers) {
        // teachers cannot open a course / my-courses / subscription → fall back to a valid target
        _course = null;
        if (!_teacherModules.contains(_module)) _module = 'profile';
      } else if (v == 'student') {
        // the course picked for a "student" / "all" message must not silently become the audience
        if (!(_display == 'dialog_action' && _module == 'course')) {
          _course = null;
        }
      }
    });
    _refreshReach();
  }

  void _changed([VoidCallback? f]) => setState(f ?? () {});

  void _snack(String m, {bool error = false}) {
    if (!mounted) return;
    showAppNotice(m, error: error);
  }

  String _reachText(int n) => t(
        'ستصل إلى ${countText(n, ar1: 'شخص واحد', ar2: 'شخصين', arFew: '{n} أشخاص', arMany: '{n} شخصًا', en1: '1 person', en: '{n} people')}',
        'Will reach ${countText(n, ar1: '', arFew: '', en1: '1 person', en: '{n} people')}',
      );

  /// The send-confirm sheet (SupAds 096): who and how many, what cannot be taken back.
  Future<bool> _confirmSend() async {
    final n = _reach;
    final display = _displayLabel(_display);
    final r = await showSupConfirm(
      context,
      icon: Icons.send_rounded,
      title: n == null ? 'a2e_ads_bc_send_q0'.tr : 'a2e_ads_bc_send_q'.tr.replaceAll('{n}', appNumber(n)),
      message: '«${_title.text.trim()}»${'a2e_ads_comma'.tr}$display',
      consequences: [
        if (_display != 'dialog' && _display != 'dialog_action') SupConseq('a2e_ads_bc_c_final'.tr),
        if (_display == 'dialog' || _display == 'dialog_action') SupConseq('a2e_ads_bc_c_dialog'.tr, tone: AppTone.info),
        SupConseq('a2e_ads_bc_c_background'.tr, tone: AppTone.info),
      ],
      confirmLabel: n == null ? 'lk_send_btn'.tr : 'a2e_ads_bc_send_n'.tr.replaceAll('{n}', appNumber(n)),
    );
    return r != null;
  }

  String _displayLabel(String d) => switch (d) {
        'email' => 'admin_e_mail'.tr,
        'dialog' => 'admin_dialog'.tr,
        'dialog_action' => 'admin_dialog_button'.tr,
        _ => 'admin_notification'.tr,
      };

  /// The totals of the whole-role audiences and the last messages: shown on the audience cards, the hero and the
  /// "last messages" card (the users list's `total`, GET /admin/messages; no extra server route).
  Future<void> _loadSide() async {
    Future<int?> total(String role) async {
      try {
        final r = await _api.get('/api/v1/admin/users', queryParams: {'role': role, 'size': 1});
        return r is Map ? (r['total'] as num?)?.toInt() : null;
      } catch (_) {
        return null;
      }
    }

    final f = await Future.wait<Object?>([
      total('student'),
      total('teacher'),
      _api.get('/api/v1/admin/messages', queryParams: {'size': _all ? 50 : 4}).then<Object?>((r) => r, onError: (_) => null),
    ]);
    if (!mounted) return;
    final h = f[2];
    setState(() {
      _counts = {'all_students': f[0] as int?, 'all_teachers': f[1] as int?};
      if (h is Map) {
        _history = ((h['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _historyTotal = (h['total'] as num?)?.toInt();
        if (h['totals'] is Map) _totals = Map<String, dynamic>.from(h['totals'] as Map);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_superHere(context)) return _adminPage(context);
    final c = context.colors;

    Widget pickerBtn(String text, IconData icon, VoidCallback on) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.secondary(label: text, icon: icon, onPressed: on),
        );

    final reach = _reach;
    final last = _history.isEmpty ? null : _history.first;
    final lastAt = last == null ? null : DateTime.tryParse('${last['created_at'] ?? ''}');

    // who: the audiences as choice cards, the whole-role ones with their size
    final opts = [
      ('all_students', 'admin_all_students'.tr, Icons.groups_rounded),
      ('course', 'a1_course_students'.tr, Icons.menu_book_rounded),
      ('student', 'admin_one_student'.tr, Icons.person_rounded),
      ('all_teachers', 'admin_all_teachers'.tr, Icons.school_rounded),
      ('teacher', 'admin_one_teacher'.tr, Icons.person_pin_rounded),
    ];
    final who = SupBox(step: 1, title: 'a1_msg_who'.tr, children: [
      LayoutBuilder(
        builder: (context, box) => supGridOf(
          box.maxWidth,
          [
            for (final o in opts)
              SupOption(
                key: ValueKey('admin.msg.audience.${o.$1}'),
                title: o.$2,
                icon: o.$3,
                figure: _counts[o.$1] == null ? null : appNumber(_counts[o.$1]!),
                figureUnit: _counts[o.$1] == null ? null : 'a2e_ads_bc_people'.tr,
                subtitle: _counts.containsKey(o.$1) ? null : 'a2e_ads_bc_pick'.tr,
                selected: _audience == o.$1,
                onTap: () => _setAudience(o.$1),
              ),
          ],
          min: AppWidth.chip * .7,
          max: 5,
          gap: AppSpace.xs,
        ),
      ),
      if (_audience == 'course') ...[
        AppSpace.gapSm,
        pickerBtn(_course?['name']?.toString() ?? 'admin_choose_a_course'.tr, Icons.menu_book_rounded, () => _pick(course: true)),
      ],
      if (_audience == 'student') ...[
        AppSpace.gapSm,
        pickerBtn(_student?['name']?.toString() ?? 'admin_choose_a_student'.tr, Icons.person_search_rounded, () => _pick(course: false)),
      ],
      if (_audience == 'teacher') ...[
        AppSpace.gapSm,
        pickerBtn(_teacher?['name']?.toString() ?? 'admin_choose_a_teacher'.tr, Icons.person_pin_rounded, () => _pick(course: false, teacher: true)),
      ],
    ]);

    // how: the four ways as choice cards with their glyph
    final how = SupBox(step: 2, title: 'a2j_msg_how'.tr, children: [
      LayoutBuilder(
        builder: (context, box) => supGridOf(
          box.maxWidth,
          [
            for (final o in [
              ('email', 'admin_e_mail'.tr, Icons.mail_outline_rounded),
              ('notification', 'admin_notification'.tr, Icons.notifications_none_rounded),
              ('dialog', 'admin_dialog'.tr, Icons.web_asset_rounded),
              ('dialog_action', 'admin_dialog_button'.tr, Icons.ads_click_rounded),
            ])
              SupOption(
                key: ValueKey('admin.msg.display.${o.$1}'),
                title: o.$2,
                icon: o.$3,
                selected: _display == o.$1,
                onTap: () => setState(() => _display = o.$1),
              ),
          ],
          min: AppWidth.chip * .7,
          max: 4,
          gap: AppSpace.xs,
        ),
      ),
    ]);

    final message = SupBox(step: 3, title: 'admin_message_2'.tr, children: [
      AppField(
        controller: _title,
        label: t('العنوان', 'Title'),
        maxLength: 255,
        onChanged: (_) => setState(() {}),
      ),
      AppSpace.gapSm,
      AppField(
        controller: _body,
        label: 'admin_message'.tr,
        maxLines: 5,
        maxLength: 4000,
        onChanged: (_) => setState(() {}),
      ),
      if (_display == 'dialog_action') ...[
        AppSpace.gapSm,
        _buttonFields(context),
      ],
    ]);

    // the reach: the one dark card, the figure, how it arrives, Send
    final gold = AppHero.kickerInk(context, AppAreaScope.of(context));
    final reachCard = ClipRRect(
      key: const ValueKey('admin.msg.reach'),
      borderRadius: BorderRadius.circular(AppRadius.block),
      child: AppFieldPaint(
      child: Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('a2e_ads_bc_reaches'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        const SizedBox(height: AppSpace.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            reach == null ? '—' : '${appNumber(reach)} ${'a2e_ads_bc_people'.tr}',
            style: AppType.display(context).copyWith(color: gold),
          ),
        ),
        const SizedBox(height: AppSpace.xxs),
        Text(
          reach == null ? 'a2e_ads_bc_reach_unknown'.tr : '${_reachText(reach)} · ${_displayLabel(_display)}',
          style: AppType.meta(context).copyWith(color: c.onHeroMuted, height: 1.6),
        ),
        AppSpace.gapMd,
        AppButton.primary(
          key: const ValueKey('admin.msg.send'),
          label: 'lk_send_btn'.tr,
          icon: Icons.send_rounded,
          busy: _sending,
          expand: true,
          onPressed: _sending ? null : _send,
        ),
      ]),
      ),
      ),
    );

    final lastCard = SupBox(title: 'a2e_ads_bc_last'.tr, children: [
      if (_history.isEmpty)
        Text('a2e_ads_bc_none_yet'.tr, style: AppType.meta(context))
      else
        for (var i = 0; i < _history.length; i++)
          SupRow(last: i == _history.length - 1, children: [
            SizedBox(
              width: AppWidth.chip / 2,
              child: Text(shortDate('${_history[i]['created_at'] ?? ''}'), style: AppType.meta(context)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('${_history[i]['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                Text(
                  'a2e_ads_bc_got'.tr.replaceAll('{n}', appNumber((_history[i]['recipients'] as num?) ?? 0)),
                  style: AppType.meta(context),
                ),
              ]),
            ),
          ]),
    ]);

    return AdmPage(
      kicker: 'a2e_ads_bc_kicker'.tr,
      width: AppWidth.wide,
      refreshable: false,
      title: 'send_message'.tr,
      headline: 'a2e_ads_bc_head'.tr,
      subtitle: 'a2e_ads_bc_line'.tr,
      icon: Icons.mark_email_unread_rounded,
      dirty: _dirty && !_sending,
      stats: [
        AppHeroStat(value: reach == null ? '—' : appNumber(reach), label: 'a2e_ads_bc_s_reach'.tr),
        AppHeroStat(value: appNumber(_historyTotal ?? 0), label: 'a2e_ads_bc_s_sent'.tr),
        AppHeroStat(value: last == null ? '—' : appNumber((last['recipients'] as num?) ?? 0), label: 'a2e_ads_bc_s_last_got'.tr),
        AppHeroStat(value: lastAt == null ? '—' : shortDate(lastAt.toIso8601String()), label: 'a2e_ads_bc_s_last'.tr),
      ],
      body: ListView(
        padding: AdminPage.bodyPadding(context),
        children: [
          SupSplit(main: [who, how, message], side: [_preview(context), reachCard, lastCard]),
        ],
      ),
    );
  }
}

/// The button of a window (what it opens, its text, the course) and the admin's page.
extension on _AdminSendMessagePageState {
  Widget _buttonFields(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        LayoutBuilder(builder: (context, box) {
          final module = AppDropdown<String>(
            key: ValueKey('module_$_toTeachers'),
            initialValue: _module,
            decoration: InputDecoration(labelText: 'admin_button_opens'.tr),
            items: [
              if (!_toTeachers) DropdownMenuItem(value: 'course', child: Text('admin_course_profile'.tr)),
              DropdownMenuItem(value: 'profile', child: Text('admin_profile'.tr)),
              if (!_toTeachers) DropdownMenuItem(value: 'my_courses', child: Text('admin_my_courses'.tr)),
              DropdownMenuItem(value: 'notifications', child: Text('admin_notifications'.tr)),
              if (!_toTeachers) DropdownMenuItem(value: 'subscription', child: Text('admin_subscription'.tr)),
              DropdownMenuItem(value: _AdminSendMessagePageState._customModuleValue, child: Text('admin_custom_module'.tr)),
            ],
            onChanged: (v) => _changed(() {
              _module = v ?? 'course';
              if (!_isCustomModule) _customModule.clear();
            }),
          );
          final label = AppField(controller: _label, label: 'admin_button_text_optional'.tr, inputFormatters: [LengthLimitingTextInputFormatter(80)], onChanged: (_) => _changed());
          if (box.maxWidth < AppWidth.control * 1.4) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [module, AppSpace.gapSm, label]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: module),
            AppSpace.gapSm,
            Expanded(child: label),
          ]);
        }),
        if (_isCustomModule) ...[
          AppSpace.gapSm,
          AppField(
            controller: _customModule,
            maxLength: 255,
            label: 'admin_custom_module_name'.tr,
            hint: 'admin_custom_module_name_hint'.tr,
          ),
        ],
        if (_needsCourseForButton && _audience != 'course') ...[
          AppSpace.gapXs,
          AdmPickedRow(
            icon: Icons.menu_book_rounded,
            hint: 'admin_choose_the_course_it_opens'.tr,
            value: _course?['name']?.toString(),
            onTap: () => _pick(course: true),
          ),
        ],
      ]);

  String _audienceLabel(String a) => switch (a) {
        'course' => 'a1_course_students'.tr,
        'student' => 'admin_one_student'.tr,
        'teacher' => 'admin_one_teacher'.tr,
        'all_teachers' => 'admin_all_teachers'.tr,
        _ => 'admin_all_students'.tr,
      };

  /// "3 days ago" of a naive UTC server time.
  String _when(Object? at) {
    final d = DateTime.tryParse('${at ?? ''}');
    return d == null ? '—' : mdAgo(d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second));
  }

  IconData _displayIcon(String d) => switch (d) {
        'email' => Icons.mail_outline_rounded,
        'dialog' => Icons.web_asset_rounded,
        'dialog_action' => Icons.link_rounded,
        _ => Icons.notifications_none_rounded,
      };

  /// AdmPeople 030: the three steps in one card, the preview and the reach beside it, what was sent before under both.
  Widget _adminPage(BuildContext context) {
    final kit = context.colors.kit;
    final reach = _reach;
    final last = _history.isEmpty ? null : _history.first;
    num? total(String k) => _totals[k] is num ? _totals[k] as num : null;
    final who = [
      ('all_students', Icons.groups_outlined, kit.primaryTone),
      ('course', Icons.menu_book_rounded, kit.warmTone),
      ('student', Icons.person_outline_rounded, kit.accent(AppAccent.mint)),
      ('all_teachers', Icons.school_outlined, kit.accent(AppAccent.grape)),
      ('teacher', Icons.school_outlined, kit.accent(AppAccent.pink)),
    ];
    String line(String a) => switch (a) {
          'course' => 'admin_choose_a_course'.tr,
          'student' || 'teacher' => 'ad6_msg_search'.tr,
          _ => _counts[a] == null ? '—' : appNumber(_counts[a]!),
        };
    final person = _audience == 'teacher' ? _teacher : _student;
    double cell(double w) => w < AppWidth.strip ? w / 2 : AppWidth.chip * .7;
    final form = AdmListCard(children: [
      AdmStep(1, 'a1_msg_who'.tr),
      LayoutBuilder(
        builder: (context, box) => supGrid(
          box.maxWidth,
          [
            for (final o in who)
              AdmOptionTile(
                key: ValueKey('admin.msg.audience.${o.$1}'),
                icon: o.$2,
                tone: o.$3,
                title: _audienceLabel(o.$1),
                line: line(o.$1),
                selected: _audience == o.$1,
                onTap: () => _setAudience(o.$1),
              ),
          ],
          cell: cell(box.maxWidth),
          max: 5,
        ),
      ),
      if (_audience == 'course')
        AdmPickedRow(
          icon: Icons.menu_book_rounded,
          hint: 'admin_choose_a_course'.tr,
          value: _course?['name']?.toString(),
          onTap: () => _pick(course: true),
        ),
      if (_audience == 'student' || _audience == 'teacher')
        AdmPickedRow(
          icon: Icons.person_outline_rounded,
          hint: _audience == 'teacher' ? 'admin_choose_a_teacher'.tr : 'admin_choose_a_student'.tr,
          value: person?['name']?.toString(),
          onTap: () => _pick(course: false, teacher: _audience == 'teacher'),
        ),
      AdmStep(2, 'a2j_msg_how'.tr),
      LayoutBuilder(
        builder: (context, box) => supGrid(
          box.maxWidth,
          [
            for (final d in const ['email', 'notification', 'dialog', 'dialog_action'])
              AdmOptionTile(
                key: ValueKey('admin.msg.display.$d'),
                icon: _displayIcon(d),
                title: _displayLabel(d),
                selected: _display == d,
                onTap: () => _changed(() => _display = d),
              ),
          ],
          cell: cell(box.maxWidth),
          max: 4,
        ),
      ),
      if (_display == 'dialog_action') _buttonFields(context),
      AdmStep(3, 'admin_message_2'.tr),
      AppField(controller: _title, label: t('العنوان', 'Title'), inputFormatters: [LengthLimitingTextInputFormatter(255)], onChanged: (_) => _changed()),
      AppField(controller: _body, label: 'admin_message'.tr, maxLines: 4, inputFormatters: [LengthLimitingTextInputFormatter(4000)], onChanged: (_) => _changed()),
    ]);
    final preview = AppCard(
      key: const ValueKey('admin.msg.preview'),
      variant: AppCardVariant.tint,
      title: 'a2j_msg_preview'.tr,
      action: admEnd(AppStatusBadge(label: _displayLabel(_display), tone: AppTone.info, dense: true)),
      child: AdmPhonePreview(
        display: _display,
        title: _title.text.trim().isEmpty ? 'a2j_msg_preview_title'.tr : _title.text.trim(),
        body: _body.text.trim().isEmpty ? 'a2j_msg_preview_body'.tr : _body.text.trim(),
        button: _display != 'dialog_action' ? null : (_label.text.trim().isEmpty ? 'a2j_msg_preview_open'.tr : _label.text.trim()),
      ),
    );
    final send = AdmListCard(key: const ValueKey('admin.msg.reach'), children: [
      AdmReachBox(
        value: reach == null ? '—' : '${appNumber(reach)} ${'a2e_ads_bc_people'.tr}',
        line: reach == null ? 'a2e_ads_bc_reach_unknown'.tr : 'ad6_msg_reach'.tr,
      ),
      AppButton.hot(
        key: const ValueKey('admin.msg.send'),
        label: 'ad6_msg_send'.tr,
        icon: Icons.send_rounded,
        busy: _sending,
        expand: true,
        onPressed: _sending ? null : _send,
      ),
      Text('ad6_msg_confirm_note'.tr, textAlign: TextAlign.center, style: AppType.meta(context)),
    ]);
    final tones = [kit.warmTone, kit.primaryTone, kit.accent(AppAccent.grape), kit.accent(AppAccent.mint)];
    final sent = AppCard(
      title: 'ad6_msg_before'.tr,
      action: _all || (_historyTotal ?? 0) <= _history.length
          ? null
          : admEnd(AdmLink(
              key: const ValueKey('admin.msg.log'),
              label: 'ad6_msg_log'.tr,
              onTap: () {
                _all = true;
                _loadSide();
              },
            )),
      child: _history.isEmpty
          ? Text('a2e_ads_bc_none_yet'.tr, style: AppType.meta(context))
          : Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, m) in _history.indexed)
                AdmSentRow(
                  icon: _displayIcon('${m['display_type']}'),
                  tone: tones[i % tones.length],
                  title: '${m['title'] ?? ''}',
                  line: '${_audienceLabel('${m['audience']}')} · ${_displayLabel('${m['display_type']}')}',
                  count: '${appNumber((m['recipients'] as num?) ?? 0)} ${'a2e_ads_bc_people'.tr}',
                  when: _when(m['created_at']),
                  last: i == _history.length - 1,
                ),
            ]),
    );
    const gap = SizedBox(height: AdmSplit.gap);
    return AdmPage(
      kicker: 'send_message'.tr,
      width: AppWidth.full,
      ride: true,
      refreshable: false,
      title: 'send_message'.tr,
      headline: 'a1_msg_head'.tr,
      subtitle: 'a1_msg_line'.tr,
      icon: Icons.mark_email_unread_rounded,
      dirty: _dirty && !_sending,
      stats: [
        if (total('month') != null)
          AppHeroStat(value: appNumber(total('month')!), label: 'ad6_msg_s_month'.tr)
        else
          AppHeroStat(value: appNumber(_historyTotal ?? 0), label: 'a2e_ads_bc_s_sent'.tr),
        if (total('read_pct') != null)
          AppHeroStat(value: appPercent(total('read_pct')!), label: 'ad6_msg_s_read'.tr)
        else
          AppHeroStat(value: reach == null ? '—' : appNumber(reach), label: 'a2e_ads_bc_s_reach'.tr),
        AppHeroStat(value: last == null ? '—' : appNumber((last['recipients'] as num?) ?? 0), label: 'ad6_msg_s_last'.tr),
        if (total('scheduled') != null)
          AppHeroStat(value: appNumber(total('scheduled')!), label: 'ad6_msg_s_sched'.tr)
        else
          AppHeroStat(value: last == null ? '—' : _when(last['created_at']), label: 'a2e_ads_bc_s_last'.tr),
      ],
      body: LayoutBuilder(builder: (context, box) {
        final pad = SupPage.bodyPadding(context);
        final split = box.maxWidth - pad.resolve(Directionality.of(context)).horizontal >= AdmSplit.minWidth;
        return ListView(padding: pad, children: [
          if (split)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: form),
              const SizedBox(width: AdmSplit.gap),
              SizedBox(width: AppWidth.control + AppSpace.ml, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [preview, gap, send])),
            ])
          else ...[form, gap, preview, gap, send],
          gap,
          sent,
        ]);
      }),
    );
  }
}

/// Searchable list for the admin endpoints that return `{items: [{id, name, ...}]}`; more pages load as it scrolls.
/// The preview card of the side column (reference AdmPeople message 030): the message as it will land, a
/// notification, an e-mail or a window with its button.
extension on _AdminSendMessagePageState {
  Widget _preview(BuildContext context) {
    final c = context.colors;
    final title = _title.text.trim().isEmpty ? 'a2j_msg_preview_title'.tr : _title.text.trim();
    final body = _body.text.trim().isEmpty ? 'a2j_msg_preview_body'.tr : _body.text.trim();
    final dialog = _display == 'dialog' || _display == 'dialog_action';
    final button = _label.text.trim().isEmpty ? 'a2j_msg_preview_open'.tr : _label.text.trim();
    return SupBox(
      key: const ValueKey('admin.msg.preview'),
      title: 'a2j_msg_preview'.tr,
      trailing: AppStatusBadge(label: _displayLabel(_display), tone: AppTone.info, dense: true),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(color: c.inputBg, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.control),
              boxShadow: AppElevation.of(context, 2),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Icon(
                  _display == 'email' ? Icons.mail_outline_rounded : (dialog ? Icons.web_asset_rounded : Icons.notifications_none_rounded),
                  size: AppIconSize.sm,
                  color: c.primary,
                ),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                ),
              ]),
              const SizedBox(height: AppSpace.xxs),
              Text(body, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (_display == 'dialog_action') ...[
                const SizedBox(height: AppSpace.sm),
                IgnorePointer(child: AppButton.primary(label: button, expand: true, onPressed: () {})),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({
    required this.api,
    required this.title,
    required this.path,
    required this.extra,
    this.subtitleKey,
  });

  final ApiClient api;
  final String title, path;
  final Map<String, dynamic> extra;
  final String? subtitleKey;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  static const _size = 30;
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _failed = false;
  int _page = 1;
  int _total = 0;
  int _req = 0;
  final _q = TextEditingController();
  final _scroll = ScrollController();
  final _debounce = Debouncer();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 200) _more();
    });
    _load();
  }

  @override
  void dispose() {
    _debounce.dispose();
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<Map?> _fetch(int page) async {
    final r = await widget.api.get(
      widget.path,
      queryParams: {
        ...widget.extra,
        if (_q.text.trim().isNotEmpty) 'search': _q.text.trim(),
        'page': page,
        'size': _size,
      },
    );
    return r is Map ? r : null;
  }

  Future<void> _load() async {
    final req = ++_req;
    setState(() {
      _loading = true;
      _failed = false;
      _page = 1;
    });
    try {
      final r = await _fetch(1);
      if (req != _req) return;
      _items
        ..clear()
        ..addAll(((r?['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
      _total = (r?['total'] as num?)?.toInt() ?? _items.length;
    } catch (_) {
      if (req != _req) return;
      _items.clear();
      _failed = true;
    }
    if (mounted && req == _req) setState(() => _loading = false);
  }

  Future<void> _more() async {
    if (_loading || _loadingMore || _failed || _items.length >= _total) return;
    final req = _req;
    setState(() => _loadingMore = true);
    try {
      final r = await _fetch(_page + 1);
      if (req != _req) return;
      final more = ((r?['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e));
      _page++;
      _items.addAll(more);
      if (more.isEmpty) _total = _items.length;
    } catch (_) {
      // the rows already loaded stay; scrolling again retries
    }
    if (mounted && req == _req) setState(() => _loadingMore = false);
  }

  @override
  Widget build(BuildContext context) {
    final isCourse = widget.subtitleKey == null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeader(widget.title),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.sm),
              child: AppSearchField(
                hint: 'search'.tr,
                onChanged: (_) => _debounce.run(_load),
                onSubmitted: (_) => _debounce.flush(_load),
              ),
            ),
            Expanded(
              child: _loading
                  ? const AppListSkeleton()
                  : _failed
                      ? Center(child: AppErrorState(message: 'admin_could_not_load_data'.tr, onRetry: _load))
                      : _items.isEmpty
                          ? AppEmpty(icon: Icons.search_off_rounded, title: 'admin_nothing_here_yet'.tr)
                          : ListView.builder(
                              controller: _scroll,
                              itemCount: _items.length + (_loadingMore ? 1 : 0),
                              itemBuilder: (_, i) {
                                if (i >= _items.length) {
                                  return const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 1));
                                }
                                final it = _items[i];
                                final uname = usernameFrom(it);
                                return ListTile(
                                  title: Text('${it['name'] ?? it['title'] ?? it['id']}'),
                                  subtitle: isCourse
                                      ? (uname == null ? null : AppUsernameLine(uname))
                                      : Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AppUsernameLine(uname),
                                            Text('${it[widget.subtitleKey] ?? ''}'),
                                          ],
                                        ),
                                  onTap: () => Navigator.pop(context, {
                                    'id': it['id'],
                                    'name': it['name'] ?? it['title'],
                                    if (isCourse) 'students': it['students_count'],
                                  }),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A super admin (not viewing as an admin); a host without the signed-in person (a test, a preview) reads as a plain
/// admin, as the page did before it asked.
bool _superHere(BuildContext context) {
  try {
    return isSuperNow(context);
  } on ProviderNotFoundException {
    return false;
  }
}
