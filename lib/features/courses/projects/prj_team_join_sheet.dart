// lib/features/courses/projects/prj_team_join_sheet.dart — a group project with self-formed teams (`team_formation: self`):
// «انضم بالرمز» (the 6-character code a teammate shares) and «أنشئ فريقًا». Each sheet takes the call as a callback and
// shows the server's refusal (`join_code_invalid`, `team_full`, `team_locked`, `too_many_attempts`) inside, staying open.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/app_kit.dart';

import 'prj_submit_sheet.dart' show prjFailText;

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// Resolves true when the call succeeded.
Future<bool?> showPrjTeamJoinSheet(BuildContext context, {required Future<void> Function(String code) join}) =>
    showAppSheet<bool>(context, (_) => PrjTeamJoinSheet(join: join));

Future<bool?> showPrjTeamCreateSheet(BuildContext context, {required Future<void> Function(String name) create}) =>
    showAppSheet<bool>(context, (_) => PrjTeamCreateSheet(create: create));

/// «انضم بالرمز».
class PrjTeamJoinSheet extends StatefulWidget {
  const PrjTeamJoinSheet({super.key, required this.join});
  final Future<void> Function(String code) join;

  @override
  State<PrjTeamJoinSheet> createState() => _PrjTeamJoinSheetState();
}

class _PrjTeamJoinSheetState extends State<PrjTeamJoinSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length < 6) {
      setState(() => _error = _t('الرمز من ٦ خانات', 'The code has 6 characters'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.join(code);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = prjFailText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: _t('انضم بالرمز', 'Join with a code'),
        icon: Icons.group_add_rounded,
        footer: AppButton.primary(label: _t('انضم', 'Join'), icon: DirIcons.login, busy: _busy, expand: true, onPressed: _busy ? null : _go),
        children: [
          Text(_t('اطلب من زميلك رمز فريقه (٦ خانات) وأدخله هنا.', 'Ask your teammate for the team\'s 6-character code and type it here.'), style: AppType.body(context)),
          const SizedBox(height: AppSpace.md),
          AppField(
            controller: _code,
            label: _t('رمز الفريق', 'Team code'),
            hint: 'K7Q2MX',
            ltr: true,
            autofocus: true,
            maxLength: 6,
            enabled: !_busy,
            errorText: _error,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]'))],
            onSubmitted: (_) => _busy ? null : _go(),
          ),
        ],
      );
}

/// «أنشئ فريقًا».
class PrjTeamCreateSheet extends StatefulWidget {
  const PrjTeamCreateSheet({super.key, required this.create});
  final Future<void> Function(String name) create;

  @override
  State<PrjTeamCreateSheet> createState() => _PrjTeamCreateSheetState();
}

class _PrjTeamCreateSheetState extends State<PrjTeamCreateSheet> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = _t('اكتب اسمًا للفريق', 'Give the team a name'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.create(name);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = prjFailText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: _t('أنشئ فريقًا', 'Create a team'),
        icon: Icons.groups_rounded,
        footer: AppButton.primary(label: _t('أنشئ الفريق', 'Create the team'), icon: Icons.add_rounded, busy: _busy, expand: true, onPressed: _busy ? null : _go),
        children: [
          Text(_t('تصير قائد الفريق، ثم تشارك رمزه مع زملائك ليضمّوا أنفسهم.', 'You lead the team, then share its code so your teammates can join.'), style: AppType.body(context)),
          const SizedBox(height: AppSpace.md),
          AppField(
            controller: _name,
            label: _t('اسم الفريق', 'Team name'),
            autofocus: true,
            maxLength: 60,
            enabled: !_busy,
            errorText: _error,
            onSubmitted: (_) => _busy ? null : _go(),
          ),
        ],
      );
}
