// The kit's line icons (design `I = {...}` maps: StuHome, Tea1Home, Pa2*, AdmHome, Stu1Public): 24x24 viewBox, stroke
// 1.9, round caps and joins, no fill. Direction-neutral glyphs only, so nothing here mirrors. Use
// `KitLineIcon('home', size:, color:)`; a name outside [kitLineGlyphs] draws nothing (check with [hasKitLineGlyph]).
// [kitLineGlyphForIcon] maps the Material / Cupertino icons the shells and their tools pass to the glyph the design
// draws for them, so a tab or tool that names no glyph of its own still draws the line icon.
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// Glyph name -> SVG path data (24x24).
const Map<String, String> kitLineGlyphs = {
  // the certificate studio and its wizard (Tea2Certs)
  'studioundo': 'M9 14L4 9l5-5M4 9h11a5 5 0 0 1 0 10h-3',
  'studioredo': 'M15 14l5-5-5-5M20 9H9a5 5 0 0 0 0 10h3',
  'studiomove': 'M12 3v18M3 12h18M12 3l-3 3M12 3l3 3M12 21l-3-3M12 21l3-3M3 12l3-3M3 12l3 3M21 12l-3-3M21 12l-3 3',
  'studioswap': 'M17 2l4 4-4 4M3 11V9a3 3 0 0 1 3-3h15M7 22l-4-4 4-4M21 13v2a3 3 0 0 1-3 3H3',
  'zoomout': 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM21 21l-4.3-4.3M8 11h6',
  'zoomin': 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM21 21l-4.3-4.3M8 11h6M11 8v6',
  'grip': 'M9 5h.01M15 5h.01M9 12h.01M15 12h.01M9 19h.01M15 19h.01',
  'addline': 'M12 5v14M5 12h14',
  'tick': 'M5 12.5l4.5 4.5L19 7.5',
  'picture': 'M4 4h16v16H4zM4 16l5-5 4 4 3-3 4 4M9 9h.01',
  'texttool': 'M5 6V4h14v2M12 4v16M9 20h6',
  'signing': 'M3 17c3 0 4-8 6-8s1 6 3 6 2-4 4-4 2 3 5 3',
  'uploadup': 'M12 15V3M7 8l5-5 5 5M4 21h16',
  'blankpage': 'M14 3H6v18h12V7zM14 3v4h4M9 13h6M9 17h4',
  'magic': 'M12 3l1.8 4.7L18.5 9.5l-4.7 1.8L12 16l-1.8-4.7L5.5 9.5l4.7-1.8zM19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z',
  // the teacher's account, money and certificates (Tea2*); `send` points up and right in both directions, as drawn
  'edit': 'M4 20h4L19 9l-4-4L4 16zM14 6l4 4',
  'send': 'M22 2L11 13M22 2l-7 20-4-9-9-4z',
  'cert': 'M12 15a6 6 0 1 0 0-12 6 6 0 0 0 0 12zM8.5 13.5L7 22l5-3 5 3-1.5-8.5',
  'flag': 'M5 21V4h11l-2 4 2 4H5',
  'clock': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7v5l3 2',
  'history': 'M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5M12 7v5l3 2',
  'doc': 'M14 3H6v18h12V7zM14 3v4h4M9 13h6M9 17h4',
  'money': 'M3 6h18v12H3zM12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM6 9v.01M18 15v.01',
  'bank': 'M3 10l9-6 9 6zM5 10v8M10 10v8M14 10v8M19 10v8M3 21h18',
  'mega': 'M3 10v4h4l6 4V6L7 10zM16 9a4 4 0 0 1 0 6M19 6a8 8 0 0 1 0 12',
  'clip': 'M20 11l-8.5 8.5a5 5 0 0 1-7-7L13 4a3.5 3.5 0 0 1 5 5l-8.5 8.5a2 2 0 0 1-3-3L14 7',
  'qr': 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM18 18h2v2h-2zM14 18h2M18 14h2',
  'camera': 'M4 7h3l2-3h6l2 3h3v13H4zM12 10a4 4 0 1 0 0 8 4 4 0 0 0 0-8z',
  'home': 'M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1z',
  'courses': 'M4 19V5a2 2 0 0 1 2-2h14v16H6a2 2 0 0 0-2 2 2 2 0 0 0 2 2h14',
  'book': 'M4 19V5a2 2 0 0 1 2-2h14v16H6a2 2 0 0 0-2 2 2 2 0 0 0 2 2h14',
  'play': 'M6 9h12a4 4 0 0 1 0 8c-2 0-3-2-6-2s-4 2-6 2a4 4 0 0 1 0-8zM8 11v4M6 13h4M16 12h.01M18 14h.01',
  'schedule': 'M3 5h18v16H3zM3 10h18M8 3v4M16 3v4',
  'profile': 'M12 12a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9zM3 21a9 9 0 0 1 18 0',
  'chat': 'M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z',
  'ai': 'M12 3l1.8 4.7L18.5 9.5l-4.7 1.8L12 16l-1.8-4.7L5.5 9.5l4.7-1.8z',
  'bell': 'M6 8a6 6 0 1 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a1.94 1.94 0 0 0 3.4 0',
  'exam': 'M9 11l3 3 8-8M20 12v7a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h9',
  'task': 'M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01',
  'math': 'M5 5h14v14H5zM9 9h2M10 8v2M13 9h2M9 15h2M13 14h2M13 16h2',
  'atom': 'M12 10.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zM12 3c2.5 0 4.5 4 4.5 9s-2 9-4.5 9-4.5-4-4.5-9 2-9 4.5-9z',
  'en': 'M4 6h9M8.5 4v2M6 6c0 4 3 7 6 8M11 6c0 3-3 7-7 8M13 20l4-9 4 9M14.5 17h5',
  'live': 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM5.6 5.6a9 9 0 0 0 0 12.8M18.4 5.6a9 9 0 0 1 0 12.8',
  'chart': 'M4 20V10M10 20V4M16 20v-7M22 20H2',
  'flame': 'M12 3c1 4 5 5.5 5 10a5 5 0 0 1-10 0c0-2.5 1.5-4 2.5-5 .3 1.6 1 2.5 2 3 .5-3-.5-5.5.5-8z',
  // the other roles' shells (Pa2Today, Tea1Home, AdmHome) and the guest's locks (Stu1Public)
  'today': 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2'
      'M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4',
  'kids': 'M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM2 21v-1a7 7 0 0 1 14 0v1M17 11a3 3 0 1 0 0-6M22 21v-1a5 5 0 0 0-4-4.9',
  'users': 'M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM2 21v-1a7 7 0 0 1 14 0v1M16 3.5a4 4 0 0 1 0 7.5M22 21v-1a7 7 0 0 0-4-6.3',
  'teacher': 'M2 9l10-5 10 5-10 5zM6 11v5c3 2 9 2 12 0v-5M22 9v6',
  'learn': 'M2 9l10-5 10 5-10 5zM6 11v5c3 2 9 2 12 0v-5',
  'people': 'M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12zM8 12h.01M12 12h.01M16 12h.01',
  'layers': 'M12 2l10 5-10 5L2 7zM2 12l10 5 10-5M2 17l10 5 10-5',
  'shield': 'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM9 12l2 2 4-4',
  // without the tick: something to agree to (Pa2Kids consent) or a note about protection (Pa2Shared chats)
  'shieldplain': 'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z',
  'link': 'M10 14a5 5 0 0 0 7 0l3-3a5 5 0 0 0-7-7l-1 1M14 10a5 5 0 0 0-7 0l-3 3a5 5 0 0 0 7 7l1-1',
  'grid': 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z',
  'receipt': 'M6 2h12v20l-3-2-3 2-3-2-3 2zM9 7h6M9 11h6M9 15h4',
  'inbox': 'M3 13l3-8h12l3 8v6H3zM3 13h5l1 3h6l1-3h5',
  'search': 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM21 21l-4.3-4.3',
  'lock': 'M6 11h12v10H6zM8 11V7a4 4 0 0 1 8 0v4',
  'wallet': 'M3 7a2 2 0 0 1 2-2h13v4M3 7v10a2 2 0 0 0 2 2h15V9H5a2 2 0 0 1-2-2zM16 14h.01',
  'eye': 'M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z',
  'video': 'M3 7a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM16 10l5-3v10l-5-3',
  'help': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .9-1 1.7M12 17h.01',
  'refresh': 'M20 11a8 8 0 0 0-14.8-4M4 4v4h4M4 13a8 8 0 0 0 14.8 4M20 20v-4h-4',
  'moreh': 'M4.6 12a1.4 1.4 0 1 0 2.8 0 1.4 1.4 0 0 0-2.8 0zM10.6 12a1.4 1.4 0 1 0 2.8 0 1.4 1.4 0 0 0-2.8 0z'
      'M16.6 12a1.4 1.4 0 1 0 2.8 0 1.4 1.4 0 0 0-2.8 0z',
  'sliders': 'M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M14 4v4M8 10v4M16 16v4',
  'quran': 'M12 6c-2-1.5-5-2-8-1v14c3-1 6-.5 8 1 2-1.5 5-2 8-1V5c-3-1-6-.5-8 1zM12 6v14',
  'nahw': 'M4 6h16M4 12h10M4 18h7',
  'store': 'M4 7h16l-1.5 12h-13zM9 7V5a3 3 0 0 1 6 0v2',
  'pin': 'M9 4h6l-1 6 4 4H6l4-4zM12 14v7',
  // the settings rows (Stu2Profile `.pf-it`)
  'globe': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM3 12h18M12 3c2.5 2.5 3.8 5.5 3.8 9s-1.3 6.5-3.8 9c-2.5-2.5-3.8-5.5-3.8-9S9.5 5.5 12 3z',
  'download': 'M12 4v11M7 11l5 5 5-5M5 20h14',
  'gift': 'M4 11h16v9H4zM3 7h18v4H3zM12 7v13M12 7c-2-4-6-3-5 0M12 7c2-4 6-3 5 0',
  'type': 'M5 7V5h14v2M12 5v14M9 19h6',
  'trash': 'M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v6M14 11v6',
  'share': 'M18 8a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM6 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM18 22a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM8.6 13.5l6.8 4M15.4 6.5l-6.8 4',
  'phone': 'M7 2h10a1 1 0 0 1 1 1v18a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1V3a1 1 0 0 1 1-1zM11 18h2',
  'laptop': 'M4 5h16v11H4zM2 20h20',
  'fingerprint': 'M12 11v3c0 3-1 5-2 7M8 9a4 4 0 0 1 8 0v3c0 2 0 4-1 6M5 12a7 7 0 0 1 14 0M5 12v2c0 2 0 4-1 6',
  'chevron': 'M9 6l6 6-6 6',
  'copy': 'M9 9h11v11H9zM5 15V4h11',
  // Pa2Gate `I.wa`: the code sent on WhatsApp (AppButton(glyph: 'whatsapp'))
  'whatsapp': 'M3 21l1.6-4.6A9 9 0 1 1 8 19.6zM9 9c0 3 3 6 6 6l1.5-1.5-2-1-1 1c-1 0-2.5-1.5-2.5-2.5l1-1-1-2z',
  // the games (Stu2Games) and the refunds (Stu2Store, Pa2Pay); `undo` points left in both directions, as drawn
  'coin': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7v10M9 9.5h4.5a1.5 1.5 0 0 1 0 3h-3a1.5 1.5 0 0 0 0 3H15',
  'trophy': 'M8 4h8v5a4 4 0 0 1-8 0zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M8 21h8M9 17h6',
  'star': 'M12 3l2.8 5.7 6.2.9-4.5 4.4 1.1 6.2L12 17.3 6.4 20.2l1.1-6.2L3 9.6l6.2-.9z',
  'crown': 'M3 8l4 4 5-7 5 7 4-4-2 11H5z',
  'shirt': 'M8 3L3 6l2 4 3-1v12h8V9l3 1 2-4-5-3c0 2-2 3-4 3S8 5 8 3z',
  'rocket': 'M5 15c-1.5 1.5-2 5-2 5s3.5-.5 5-2M9 15l-3-3c1-4 4-8 10-9 0 6-4 9-8 10zM14 9a1 1 0 1 0 0-2 1 1 0 0 0 0 2',
  'sparkle': 'M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5L18 18M6 18l2.5-2.5M15.5 8.5L18 6',
  'bolt': 'M13 2L4 14h7l-1 8 9-12h-7z',
  'repeat': 'M17 2l4 4-4 4M3 11V9a3 3 0 0 1 3-3h15M7 22l-4-4 4-4M21 13v2a3 3 0 0 1-3 3H3',
  'target': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10zM12 11a1 1 0 1 0 0 2 1 1 0 0 0 0-2z',
  'gear': 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM12 2v3M12 19v3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M2 12h3M19 12h3M4.9 19.1L7 17M17 7l2.1-2.1',
  'sound': 'M4 9h4l5-4v14l-5-4H4zM17 9a4 4 0 0 1 0 6M19.5 6.5a8 8 0 0 1 0 11',
  'playtri': 'M7 4l13 8-13 8z',
  'pause': 'M8 5v14M16 5v14',
  'x': 'M6 6l12 12M18 6L6 18',
  'undo': 'M9 14L4 9l5-5M4 9h11a5 5 0 0 1 0 10h-3',
};

bool hasKitLineGlyph(String? name) => name != null && kitLineGlyphs.containsKey(name);

/// The course subject key (`courseSubjectKeyOf`) -> a line glyph, null = keep the Material icon.
String? kitLineGlyphForSubject(String key) => switch (key) {
      'math' => 'math',
      'physics' => 'atom',
      'english' => 'en',
      _ => null,
    };

/// The glyph the design draws for a Material / Cupertino icon the shells pass (tabs, groups, top-bar tools); null =
/// none, keep the icon.
String? kitLineGlyphForIcon(IconData icon) => _iconGlyphs[icon];

final Map<IconData, String> _iconGlyphs = {
  Icons.bolt_rounded: 'bolt',
  for (final i in [Icons.emoji_events_rounded, Icons.emoji_events_outlined]) i: 'trophy',
  for (final i in [CupertinoIcons.home, CupertinoIcons.house_fill, Icons.home_outlined, Icons.home_rounded,
    Icons.dashboard_outlined, Icons.dashboard_rounded, Icons.space_dashboard_outlined, Icons.space_dashboard_rounded])
    i: 'home',
  for (final i in [CupertinoIcons.book, CupertinoIcons.book_fill, Icons.auto_stories_outlined, Icons.auto_stories_rounded])
    i: 'courses',
  for (final i in [Icons.calendar_month_outlined, Icons.calendar_month_rounded, Icons.event_outlined, Icons.event_rounded])
    i: 'schedule',
  for (final i in [CupertinoIcons.person, CupertinoIcons.person_alt, Icons.person_outline_rounded, Icons.person_rounded])
    i: 'profile',
  for (final i in [Icons.analytics_outlined, Icons.analytics, Icons.insights_outlined, Icons.insights_rounded]) i: 'chart',
  for (final i in [Icons.forum_outlined, Icons.forum_rounded]) i: 'chat',
  for (final i in [Icons.notifications_none_rounded, Icons.notifications_outlined, Icons.notifications_rounded]) i: 'bell',
  for (final i in [Icons.auto_awesome_outlined, Icons.auto_awesome_rounded]) i: 'ai',
  for (final i in [Icons.wb_sunny_outlined, Icons.wb_sunny_rounded]) i: 'today',
  for (final i in [Icons.family_restroom_outlined, Icons.family_restroom_rounded]) i: 'kids',
  for (final i in [Icons.groups_outlined, Icons.groups_rounded]) i: 'users',
  for (final i in [Icons.school_outlined, Icons.school_rounded]) i: 'learn',
  for (final i in [Icons.co_present_outlined, Icons.co_present_rounded, Icons.person_search_outlined, Icons.person_search_rounded])
    i: 'teacher',
  for (final i in [Icons.link_outlined, Icons.link_rounded]) i: 'link',
  for (final i in [Icons.grid_view_outlined, Icons.grid_view_rounded]) i: 'grid',
  for (final i in [Icons.fact_check_outlined, Icons.fact_check_rounded]) i: 'exam',
  for (final i in [Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded]) i: 'wallet',
  for (final i in [Icons.support_agent_outlined, Icons.support_agent_rounded]) i: 'shield',
  for (final i in [Icons.tune_outlined, Icons.tune_rounded, Icons.settings_suggest_outlined, Icons.settings_suggest_rounded])
    i: 'sliders',
  for (final i in [Icons.local_mall_outlined, Icons.local_mall_rounded]) i: 'store',
  for (final i in [Icons.extension_outlined, Icons.extension_rounded]) i: 'play',
  for (final i in [Icons.menu_book_outlined, Icons.menu_book_rounded]) i: 'quran',
  for (final i in [Icons.translate_outlined, Icons.translate_rounded]) i: 'nahw',
  for (final i in [Icons.push_pin_outlined, Icons.push_pin_rounded]) i: 'pin',
  for (final i in [Icons.inbox_outlined, Icons.inbox_rounded]) i: 'inbox',
  for (final i in [Icons.public_rounded, Icons.public_outlined, Icons.language_rounded]) i: 'globe',
  for (final i in [Icons.download_rounded, Icons.download_outlined, Icons.file_download_outlined]) i: 'download',
  for (final i in [Icons.card_giftcard_rounded, Icons.card_giftcard_outlined, Icons.redeem_rounded]) i: 'gift',
  for (final i in [Icons.text_fields_rounded, Icons.text_fields_outlined]) i: 'type',
  for (final i in [Icons.verified_user_outlined, Icons.verified_user_rounded, Icons.security_rounded]) i: 'shield',
  for (final i in [Icons.delete_outline_rounded, Icons.delete_outline]) i: 'trash',
  for (final i in [Icons.fingerprint_rounded, Icons.fingerprint]) i: 'fingerprint',
  for (final i in [Icons.phone_iphone_rounded, Icons.smartphone_rounded, Icons.phone_android_rounded]) i: 'phone',
  for (final i in [Icons.laptop_rounded, Icons.laptop_mac_rounded]) i: 'laptop',
  for (final i in [Icons.ios_share_rounded, Icons.share_outlined, Icons.share_rounded]) i: 'share',
  for (final i in [Icons.content_copy_rounded, Icons.copy_rounded]) i: 'copy',
  Icons.visibility_outlined: 'eye',
  Icons.search_rounded: 'search',
  Icons.video_call_outlined: 'video',
  Icons.help_outline_rounded: 'help',
  Icons.refresh_rounded: 'refresh',
  Icons.more_horiz_rounded: 'moreh',
};

final Map<String, Path> _parsed = {};

class _PathSink extends PathProxy {
  _PathSink(this.path);
  final Path path;
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

Path _pathOf(String name) => _parsed.putIfAbsent(name, () {
      final p = Path();
      writeSvgPathDataToPath(kitLineGlyphs[name]!, _PathSink(p));
      return p;
    });

/// The line drawing for an icon handed to a page's own widget, beyond the shells' [kitLineGlyphForIcon]; null = none.
String? kitGlyphOf(IconData icon) => _drawnFor[icon];

/// [icon] as the kit's line drawing when there is one, else the icon itself.
Widget kitIcon(IconData icon, {required double size, required Color color}) {
  final glyph = _drawnFor[icon];
  if (glyph == null) return Icon(icon, size: size, color: color);
  // keeps its size in a box that forces its own (as Icon does)
  return Center(widthFactor: 1, heightFactor: 1, child: KitLineIcon(glyph, size: size, color: color));
}

final Map<IconData, String> _drawnFor = {
  Icons.chat_bubble_outline_rounded: 'chat',
  Icons.bar_chart_rounded: 'chart',
  Icons.calendar_today_rounded: 'schedule',
  Icons.calendar_month_outlined: 'schedule',
  Icons.edit_calendar_outlined: 'schedule',
  Icons.link_rounded: 'link',
  Icons.receipt_long_outlined: 'receipt',
  Icons.lock_outline_rounded: 'lock',
  Icons.visibility_outlined: 'eye',
  Icons.shield_outlined: 'shield',
  Icons.people_outline_rounded: 'kids',
  Icons.notifications_none_rounded: 'bell',
  Icons.videocam_outlined: 'video',
  Icons.help_outline_rounded: 'help',
  Icons.menu_book_rounded: 'quran',
  Icons.menu_book_outlined: 'book',
  Icons.short_text_rounded: 'nahw',
  Icons.local_fire_department_outlined: 'flame',
  Icons.sports_esports_outlined: 'play',
  Icons.inbox_outlined: 'inbox',
  Icons.schedule_rounded: 'clock',
  Icons.description_outlined: 'doc',
  Icons.edit_outlined: 'edit',
  Icons.photo_camera_outlined: 'camera',
  Icons.image_outlined: 'picture',
  Icons.outlined_flag_rounded: 'flag',
  Icons.flag_outlined: 'flag',
  Icons.send_outlined: 'send',
  Icons.history_rounded: 'history',
  Icons.workspace_premium_outlined: 'cert',
  Icons.workspace_premium_rounded: 'cert',
  Icons.payments_outlined: 'money',
  Icons.account_balance_outlined: 'bank',
  Icons.campaign_outlined: 'mega',
  Icons.attach_file_rounded: 'clip',
  Icons.qr_code_rounded: 'qr',
  Icons.qr_code_2_rounded: 'qr',
  Icons.person_outline_rounded: 'profile',
  Icons.groups_outlined: 'users',
  Icons.groups_rounded: 'users',
  Icons.fact_check_outlined: 'exam',
  Icons.add_photo_alternate_outlined: 'picture',
  Icons.upload_file_outlined: 'uploadup',
  Icons.file_upload_outlined: 'uploadup',
  Icons.add_rounded: 'addline',
  Icons.check_rounded: 'tick',
  Icons.calculate_outlined: 'math',
  Icons.translate_rounded: 'en',
  Icons.school_outlined: 'learn',
};

class KitLineIcon extends StatelessWidget {
  const KitLineIcon(this.glyph, {super.key, required this.size, required this.color, this.stroke = 1.9, this.fill = false});

  /// Filled in the same colour too (a crown, a star).
  final bool fill;

  final String glyph;
  final double size;
  final Color color;

  /// In the 24-unit design space (scaled with [size]).
  final double stroke;

  @override
  Widget build(BuildContext context) {
    if (!hasKitLineGlyph(glyph)) return SizedBox(width: size, height: size);
    return ExcludeSemantics(
      child: SizedBox(width: size, height: size, child: CustomPaint(painter: _LinePainter(_pathOf(glyph), color, stroke, fill))),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.path, this.color, this.stroke, this.fill);
  final bool fill;
  final Path path;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.scale(k);
    if (fill) canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.path != path || o.color != color || o.stroke != stroke || o.fill != fill;
}
