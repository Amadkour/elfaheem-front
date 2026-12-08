// lib/features/admin/admin_message_log_page.dart
//
// The codes and test messages the platform sent in the last 30 days, newest first (super admin): time, channel, the
// masked receiver and whether the provider took it. Opened from "Sign-in and notifications" while the settings say
// `message_log: true`.
//   GET /api/v1/admin/settings/message-log?channel&page&size -> {items: [{id, at, channel, to, kind, ok, ms}], total}
//
// MessageLogTable is the plain-values part (layout harness).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';

import 'admin_common.dart' show asInt, asMapList, asStr, t;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart' show SupPanel, SupSegment, SupStatusDot;
import 'sup/sup_parts_fin.dart' show FinCol, FinTable, finAgo;

class MessageLogRow {
  const MessageLogRow({required this.id, required this.at, required this.channel, required this.to, required this.test, required this.ok, this.ms});

  factory MessageLogRow.fromJson(Map<String, dynamic> j) => MessageLogRow(
        id: asInt(j['id']),
        at: asStr(j['at']),
        channel: asStr(j['channel']),
        to: asStr(j['to']),
        test: j['kind'] == 'test',
        ok: j['ok'] == true,
        ms: (j['ms'] as num?)?.toInt(),
      );

  final int id;
  final String at, channel, to;

  /// A test message, else a sign-in code.
  final bool test;
  final bool ok;

  /// How long the provider took to answer.
  final int? ms;
}

String messageChannelName(String c) => switch (c) {
      'email' => t('البريد', 'E-mail'),
      'sms' => t('رسالة نصية', 'SMS'),
      'whatsapp' => t('واتساب', 'WhatsApp'),
      'telegram' => t('تيليجرام', 'Telegram'),
      _ => c,
    };

/// The rows as the design's table (cards on a phone).
class MessageLogTable extends StatelessWidget {
  const MessageLogTable({super.key, required this.rows});

  final List<MessageLogRow> rows;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    return FinTable(
      columns: [
        FinCol(t('المستلم', 'Receiver'), flex: 14, primary: true),
        FinCol(t('القناة', 'Channel')),
        FinCol(t('النوع', 'Kind')),
        FinCol(t('الوقت', 'Time'), flex: 12),
        FinCol(t('النتيجة', 'Result'), flex: 14),
      ],
      rows: rows.length,
      cell: (context, r, col) {
        final m = rows[r];
        return switch (col) {
          0 => Text(m.to, textDirection: TextDirection.ltr),
          1 => Text(messageChannelName(m.channel)),
          2 => Text(m.test ? t('رسالة تجريبية', 'Test message') : t('رمز تحقق', 'Sign-in code')),
          3 => Text(finAgo(m.at)),
          _ => SupStatusDot(
              label: !m.ok
                  ? t('لم تُرسل', 'Not sent')
                  : m.ms == null
                      ? t('أُرسلت', 'Sent')
                      : t('أُرسلت خلال ${appNumber(m.ms! / 1000, decimals: 1)} ث', 'Sent in ${appNumber(m.ms! / 1000, decimals: 1)} s'),
              tone: m.ok ? k.ok : k.error,
            ),
        };
      },
    );
  }
}

class AdminMessageLogPage extends StatefulWidget {
  const AdminMessageLogPage({super.key});

  @override
  State<AdminMessageLogPage> createState() => _AdminMessageLogPageState();
}

class _AdminMessageLogPageState extends State<AdminMessageLogPage> {
  static const _size = 50;
  List<MessageLogRow>? _rows;
  Object? _error;
  String _channel = '';
  int _page = 1, _total = 0, _gen = 0;
  bool _more = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    final gen = more ? _gen : ++_gen;
    final page = more ? _page + 1 : 1;
    if (more) setState(() => _more = true);
    try {
      final r = await ApiClient.instance.get('/api/v1/admin/settings/message-log',
          queryParams: {'page': page, 'size': _size, if (_channel.isNotEmpty) 'channel': _channel});
      if (!mounted || gen != _gen) return;
      final got = r is Map ? [for (final m in asMapList(r['items'])) MessageLogRow.fromJson(m)] : <MessageLogRow>[];
      setState(() {
        _error = null;
        _page = page;
        _total = r is Map ? asInt(r['total']) : got.length;
        _rows = [if (more) ...?_rows, ...got];
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      if (more) {
        showAppNotice(appErrorMessage(e), error: true);
      } else {
        setState(() => _error = e);
      }
    } finally {
      if (mounted && more) setState(() => _more = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return SupPage(
      title: t('سجل الرسائل', 'Message log'),
      kicker: 'auth_settings_title'.tr,
      headline: t('ما أُرسل من رموز ورسائل تجريبية', 'The codes and test messages that were sent'),
      line: t('آخر ٣٠ يومًا، وجزء من رقم المستلم أو بريده مخفي', 'The last 30 days; part of the receiver is hidden'),
      width: AppWidth.content,
      onRefresh: _load,
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        SupSegment<String>(
          options: {'': t('الكل', 'All'), for (final c in const ['email', 'sms', 'whatsapp', 'telegram']) c: messageChannelName(c)},
          value: _channel,
          onChanged: (v) {
            setState(() {
              _channel = v;
              _rows = null;
              _error = null;
            });
            _load();
          },
        ),
        AppSpace.gapMd,
        if (_error != null)
          AppErrorState(message: appErrorMessage(_error), onRetry: _load)
        else if (rows == null)
          const AppLoadingState(shape: AppLoadingShape.list)
        else if (rows.isEmpty)
          AppEmpty(icon: Icons.mark_email_read_outlined, title: t('لا رسائل في هذه المدة', 'No messages in this period'))
        else
          SupPanel(title: t('الرسائل (${appNumber(_total)})', 'Messages (${appNumber(_total)})'), children: [
            MessageLogTable(rows: rows),
            if (rows.length < _total) ...[
              AppSpace.gapMd,
              AppButton.secondary(label: t('عرض المزيد', 'Show more'), busy: _more, onPressed: _more ? null : () => _load(more: true)),
            ],
          ]),
      ]),
    );
  }
}
