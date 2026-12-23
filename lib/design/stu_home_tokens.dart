// The student home's measures, taken from the design (StuHome.dc.html + kit.css, docs/v11-home/PLAN.md section 1).
// Every number of that screen lives here, so no widget writes a raw one (D-103). All values are logical px; "Wide" is
// the web / tablet layout, "Phone" the 390 px one. Colours are never set here: the caller picks them from
// `context.colors`.
import 'package:flutter/widgets.dart';

import 'package:flutter_education_app/core/display/app_fonts.dart';

import 'app_tokens.dart';

abstract final class StuHome {
  // Hero
  static const heroPadWide = EdgeInsets.fromLTRB(28, 28, 28, 96);
  static const heroPadPhone = EdgeInsets.fromLTRB(16, 14, 16, 72);
  static const overlapWide = 66.0;
  static const overlapPhone = 54.0;
  static const heroGreetGap = 4.0;
  static const heroSubGap = 4.0;
  static const heroCircleWide = 240.0, heroCirclePhone = 150.0;
  static const heroSquareWide = 120.0, heroSquarePhone = 72.0;
  static const heroSquareRadiusWide = 38.0, heroSquareRadiusPhone = 24.0, heroSquareBorder = 3.0;
  static const heroPlusWide = 64.0, heroPlusPhone = 40.0;
  static const heroPlusBarWide = 18.0, heroPlusBarPhone = 11.0, heroPlusRadius = 6.0;
  static const squiggleW = 120.0, squiggleH = 10.0, squiggleStroke = 4.0, squiggleGap = 6.0;

  // Body
  static const bodyInsetWide = 28.0, bodyInsetPhone = 12.0;
  static const bodyBottomWide = 40.0, bodyBottomPhone = 24.0;
  static const gapWide = 18.0, gapPhone = 14.0;
  static const sideColumn = 340.0;

  // Top bar
  static const topBarWide = 68.0, topBarPhone = 58.0;
  static const topBarPadWide = 28.0, topBarPadPhone = 14.0;
  static const topBarGapWide = 14.0, topBarGapPhone = 10.0;
  static const searchW = 300.0, searchH = 42.0, searchPad = 14.0, searchGap = 8.0, searchIcon = 16.0;
  static const toolButton = 42.0, toolButtonPhone = 38.0, toolIcon = 19.0, toolIconPhone = 18.0;
  static const toolBorder = 1.5, dotMin = 18.0, dotRing = 2.0, avatarWide = 42.0;
  static const phoneLogoW = 28.0;

  // Sidebar
  static const sidebarW = 260.0;
  static const sidebarPadV = 20.0, sidebarPadH = 14.0, sidebarRowGap = 6.0;
  static const sidebarLogoW = 34.0, sidebarHeadGap = 10.0;
  static const roleChipH = 24.0, navRowH = 44.0, navRowRadius = 14.0, navRowPadH = 12.0, navRowGap = 12.0, navIcon = 20.0;
  static const edgeBarW = 4.0, edgeBarInset = 10.0;
  static const countBadgeMin = 22.0, userCardPad = 10.0, userCardRadius = 16.0, userAvatar = 34.0;

  // Stats (web hero)
  static const statGap = 18.0, statTopGap = 20.0, statTileRadius = 18.0, statTilePad = 14.0;
  static const statIconBox = 40.0, statIconRadius = 12.0, statIcon = 20.0, statInnerGap = 12.0;

  // Countdown (web hero)
  static const countBoxMin = 58.0, countBoxRadius = 14.0, countGap = 8.0, countFromText = 24.0, countLabelGap = 6.0;
  static const countPad = EdgeInsets.symmetric(horizontal: 6, vertical: 8);

  // Live banner
  static const livePadWide = EdgeInsets.symmetric(horizontal: 16, vertical: 14);
  static const livePadPhone = EdgeInsets.all(14);
  static const liveRadius = 22.0;
  static const liveGapWide = 14.0, liveGapPhone = 12.0;
  static const liveHost = 42.0, liveHostBorder = 2.0;
  static const liveTagH = 24.0, liveTagDot = 7.0, liveTagGap = 6.0;
  static const liveButtonH = 50.0, liveButtonPadH = 24.0, liveButtonRadius = 25.0, liveButtonIcon = 16.0, liveButtonGap = 8.0;
  static const liveHaloOutset = 4.0, liveHaloStroke = 2.0, liveHaloScale = 1.35, liveButtonScale = 1.03;

  // Cards
  static const cardRadiusWide = 24.0, cardRadiusPhone = 20.0;
  static const cardPadWide = 20.0, cardPadPhone = 16.0;
  static const cardInnerGap = 14.0;
  /// A card head with a link keeps the link's 48 target but not its height: the design's head is 25 high.
  static const headSlack = 11.5;
  static const tagH = 24.0, tagPadH = 10.0, tagRadius = 12.0;

  // Continue tiles ("كمّل من وين وقفت")
  static const ccGapWide = 14.0, ccGapPhone = 10.0;
  static const ccRadius = 20.0, ccPadWide = 16.0, ccPadPhone = EdgeInsets.symmetric(horizontal: 14, vertical: 12);
  static const ccBorder = 1.5, ccInnerGap = 10.0, ccTextGap = 2.0;
  static const ccGlyph = 42.0, ccGlyphRadius = 13.0, ccGlyphIcon = 20.0;
  static const ringWide = 52.0, ringPhone = 46.0, ringStroke = 5.0, ringViewBox = 44.0, ringRadius = 18.0; // the ring's r in its 44 viewBox
  static const ccNextIcon = 14.0, ccNextGap = 6.0, chipGap = 8.0;

  // Needs attention and today
  static const rowPadV = 10.0, rowGap = 12.0, ruleDash = 1.0;
  static const todoGlyph = 40.0, todoGlyphRadius = 12.0, todoGlyphIcon = 18.0;
  static const verbH = 38.0, verbPadH = 16.0, verbRadius = 19.0, verbMinW = 64.0;
  static const agendaTimeW = 48.0, agendaBarW = 4.0, agendaBarRadius = 2.0;

  // Library shelf
  static const shelfHWide = 140.0, shelfHPhone = 116.0;
  static const shelfPadWide = 16.0, shelfPadPhone = 10.0, shelfGapWide = 10.0, shelfGapPhone = 8.0;
  static const shelfEdge = 12.0;
  static const shelfRadius = BorderRadius.only(
      topLeft: Radius.circular(14), topRight: Radius.circular(14), bottomLeft: Radius.circular(4), bottomRight: Radius.circular(4));
  static const spineW = 44.0;

  /// With [shelfGapPhone] before it a phone spine is one 48 px touch target (D-2251; the design draws 28 + 5).
  static const spineWPhone = 40.0;
  static const spineRadius = BorderRadius.only(
      topLeft: Radius.circular(4), topRight: Radius.circular(4), bottomLeft: Radius.circular(2), bottomRight: Radius.circular(2));
  static const spinePad = EdgeInsets.fromLTRB(0, 8, 0, 6);
  static const spineStrip = 3.0;
  static const spineHeights = <double>[118, 104, 124, 98, 112, 120, 106, 94, 110];

  /// A spine's height on the phone: the wide height scaled 116 / 140.
  static double spineHeightPhone(int i) => spineHeights[i % spineHeights.length] * shelfHPhone / shelfHWide;
  static const spineBarH = 4.0, spineBarRadius = 2.0, spineBarSide = 5.0, spineBarBottom = 6.0;

  // Bookcase (home v2): the shelf row, the base board with "Show all", the spine's dress, the wave and the lift
  static const caseRowWide = 150.0, caseRowPhone = 124.0;
  static const caseHeadroomWide = 14.0, caseHeadroomPhone = 12.0;
  static const caseBaseWide = 56.0, caseBasePhone = 52.0;
  static const caseButtonH = 36.0;
  static const spineBand = 7.0, spineBandLine = 1.5;
  static const spineTitlePad = 4.0;
  static const spineTitleMin = 7.0, spineTitleMax = 15.0, spineTitleMaxPhone = 13.0;
  static const spineFootGap = 2.0;
  static const waveRise = 7.0, hoverRise = 9.0;
  static const waveLag = .15;
  static const wavePeriod = Duration(milliseconds: 2800);
  // the cabinet behind "Show all": its doors swing open over the page
  static const cabinetOpen = Duration(milliseconds: 620), cabinetClose = Duration(milliseconds: 260);
  static const dayTagMax = 96.0; // a line's "Start" / "Done" tag never takes the title's room
  static const cabinetPerspective = .0012, cabinetDoorEdge = 3.0, cabinetKnob = 14.0;
  static const gameSlotH = 66.0, gameSlotRadius = 8.0;

  /// Home v2, round 4: the game is an ornament on the shelf (a pad on a small stand), the case opens by a round
  /// knob on its base board, and a spine wears a band across its head that names its kind.
  static const gameOrnamentW = 48.0, gameOrnamentH = 58.0, caseKnob = 30.0, spineTypeBand = 13.0;
  static const addDot = 20.0;
  static const ribbonW = 66.0, ribbonTop = -10.0, ribbonStart = -12.0, ribbonTurn = -.14;

  /// Teacher round 2 (A3 – A5): the teacher's bookcase stands wider, taller spines ([StudentShelfCard.large]) with
  /// bigger titles, and about one book in five leans [leanTurn] (a face-out cover [grandLeanTurn]); each book keeps
  /// [leanRoom] for it. A status is a sticker over the head, tilted [stickerTurn] and half outside the book (the case's
  /// headroom grows by [stickerHeadroom]); the kind is a bookmark ribbon hanging from the head, its tail cut
  /// [kindRibbonNotch] deep.
  static const spineWLarge = 60.0, spineWLargePhone = 52.0;
  static const shelfHLarge = 184.0, shelfHLargePhone = 156.0;
  static const spineTitleMinLarge = 8.0, spineTitleMaxLarge = 20.0, spineTitleMaxLargePhone = 17.0;
  static const leanTurn = .052, grandLeanTurn = .026, leanShare = .22;
  static const leanRoom = 8.0, leanRoomPhone = 6.0;

  /// How much of the spines' height spread the large case keeps (1 = all of it).
  static const largeSpread = .5;
  static const stickerH = 22.0, stickerHCover = 24.0, stickerHPhone = 20.0, stickerTurn = .14;
  static const stickerBorder = 1.5, stickerOverhang = 10.0, stickerCoverTop = -10.0, stickerCoverStart = -8.0;
  static const stickerHeadroom = 6.0;
  static const kindRibbonW = 16.0, kindRibbonL = 44.0, kindRibbonWPhone = 14.0, kindRibbonLPhone = 38.0;

  /// The large case's ribbon is longer, so «دورة مسجّلة» reads without a magnifier (the plan's 44 shrank it to 6 px).
  static const kindRibbonWLarge = 18.0, kindRibbonLLarge = 56.0, kindRibbonLLargePhone = 48.0;
  static const kindRibbonCoverW = 26.0, kindRibbonCoverL = 72.0, kindRibbonCoverWPhone = 22.0, kindRibbonCoverLPhone = 60.0;
  static const kindRibbonNotch = 8.0, kindRibbonNotchPhone = 6.0, kindRibbonCoverEnd = 14.0, kindRibbonFold = 1.0;

  /// The teacher's upright spine: the kind hangs as the same bookmark flag as the lying book's at the spine's physical left, [flagStripW]
  /// wide, the title running the spine's whole height beside it. An unpublished book's status is its twin at the physical right, and the book wears faint pencil hatching ([draftHatchGap] apart, the ink at
  /// [draftHatchAlpha]); a face-out cover carries the status as a flat paper tab ([statusTabH]) at its head.
  static const flagStripW = 16.0, flagStripWPhone = 14.0, flagStripWLarge = 18.0, flagInset = 3.0;
  static const draftHatchGap = 7.0, draftHatchAlpha = .12, draftPaperTint = .2;
  static const statusTabH = 22.0, statusTabHPhone = 20.0;

  /// The grand cabinet (the teacher's library page): the books stand face-out, the cover to the reader and the
  /// title horizontal. A shelf holds as many covers as fit at [grandCoverMin] and stretches them to fill it, never
  /// past [grandCoverMax]; the height is the width over [grandCoverAspect]. A status rides a band across the head
  /// ([grandTagBand]), the kind a band across the foot ([grandTypeBand]).
  /// The parent home's bookcase (StudentLabelledCase): a brass name plaque hangs under the board above each child's
  /// shelf, its words [plaqueText] high (scaled with the reader's text size), [plaquePad] around them, the avatar
  /// [plaqueAvatar] wide; the plaque takes at most [plaqueShare] of the shelf's width.
  static const plaqueText = 12.5, plaquePad = 4.0, plaqueAvatar = 18.0, plaqueShare = .7, plaqueRadius = 6.0;

  static const grandCoverMin = 168.0, grandCoverMinPhone = 112.0;
  static const grandCoverMax = 208.0, grandCoverMaxPhone = 168.0;
  static const grandCoverAspect = .72;
  static const grandGap = 16.0, grandGapPhone = 12.0;
  static const grandHeadroom = 20.0, grandHeadroomPhone = 16.0;
  static const grandPlank = 18.0, grandPlankPhone = 12.0;
  static const grandSide = 22.0, grandSidePhone = 12.0;
  static const grandInnerPad = 22.0, grandInnerPadPhone = 16.0;
  static const grandTagBand = 24.0, grandTagBandPhone = 20.0;
  static const grandTypeBand = 26.0, grandTypeBandPhone = 22.0;
  static const grandTitleMin = 15.0, grandTitleMax = 20.0, grandTitleMinPhone = 13.0, grandTitleMaxPhone = 17.0;
  /// The faint subject glyph in the free middle of a cover: its size and its opacity over the cover ink; the title may take [grandTitleLines].
  static const grandGlyph = 56.0, grandGlyphPhone = 40.0, grandGlyphAlpha = .18;
  static const grandTitleLines = 4;
  static const grandCoverPad = 10.0, grandCoverPadPhone = 8.0;
  static const grandFigureGap = 4.0;
  /// The ⋮ at the foot of a cover with a menu (the teacher's My courses): the disc, where its touch target sits
  /// (a little past the cover's corner, so the disc stays just inside it) and the room the figure leaves for it.
  static const coverMenuDisc = 28.0, coverMenuDiscPhone = 26.0, coverMenuInset = -4.0, coverMenuReserve = 38.0;

  // Today's plan (home v2)
  static const dayRing = 76.0, dayRingStroke = 8.0;
  static const dayBox = 24.0, dayLineEdge = 1.5;
  static const dayDotPeriod = Duration(milliseconds: 800);

  // Roadmap (home v2)
  static const roadHWide = 190.0, roadHPhone = 150.0;
  static const roadStrokeWide = 20.0, roadStrokePhone = 15.0;

  // Teachers, explore, subjects (home v2)
  static const figureH = 62.0, figureHead = 44.0, figureShoulders = 58.0, figureNameH = 18.0;

  /// The teacher card (home v2, round 3): an upright rectangle never wider than [teacherCardMax]; the portrait
  /// stands out of its top edge.
  static const teacherCardMax = 148.0, teacherFace = 72.0, teacherPhoto = 68.0;

  /// The portrait's box is [teacherFace] wide and this much taller (the drawn head rises over its disc), and this
  /// much of the box stands above the card's top edge.
  static const teacherPopH = 76.0, teacherLift = 40.0;
  static const handW = 14.0, handH = 10.0;
  static const posterMinH = 132.0, posterDot = 110.0, posterArrow = 28.0;

  /// Home v2, round 5: a course to explore is a paper card under a colour band; the books row holds leaning covers.
  static const ticketBand = 52.0, ticketSign = 36.0;
  static const bookCoverW = 132.0, bookCoverH = 184.0, bookLean = 14.0, bookFold = 12.0, bookMedal = 36.0;

  /// Home v2, round 6: every cover leans the same way; the writer's line is smaller than the kind's.
  static const bookTilt = -.055, bookByScale = .84;

  /// Rows that scroll sideways hold cards of a set width, and the row's last card is "More".
  static const teacherCardW = 112.0, ticketW = 164.0, ticketTop = 60.0, ticketSeal = 42.0, moreCardW = 96.0, moreKnob = 40.0;

  /// A grade's subject (a small tinted card) and a category (a row tile): the icon seals.
  static const levelCardW = 104.0, levelSeal = 44.0, catSeal = 40.0;

  /// Home v2, round 7: a study subject is a course; its card is wider (subject, course name, teacher, progress) and
  /// a saved spine wears a bookmark hanging from its head.
  static const subjectCardW = 156.0, subjectBar = 4.0, savedMarkW = 12.0, savedMarkH = 20.0, savedMarkEnd = 5.0;
  static const badge = 64.0, badgeNameH = 30.0;

  // Phone bottom bar
  static const bottomBarH = 70.0, bottomBarPad = EdgeInsets.fromLTRB(8, 8, 8, 12), bottomBarGap = 4.0;
  static const bottomIcon = 22.0, bottomLabelGap = 3.0, bottomBlobRadius = 16.0;
  static const bottomCountMin = 18.0;
}

/// Text roles of the student home. Colours are set by the caller (`copyWith(color: ...)`).
abstract final class StuHomeType {
  static TextStyle _t(BuildContext c, double size, FontWeight w, [double? height]) =>
      AppType.body(c).copyWith(fontSize: size, fontWeight: w, height: height);

  static const _b = FontWeight.w700;

  static TextStyle cardTitle(BuildContext c) => _t(c, 18, _b, 1.4);
  static TextStyle link(BuildContext c) => _t(c, 13.5, _b, 1.4);
  static TextStyle tag(BuildContext c) => _t(c, 11.5, _b, 1.1);
  static TextStyle tileTitle(BuildContext c) => _t(c, 16, _b, 1.45);
  static TextStyle tileNext(BuildContext c) => _t(c, 13, _b, 1.45);
  static TextStyle ringLabel(BuildContext c) => _t(c, 13, _b, 1.0);
  static TextStyle todoTitle(BuildContext c) => _t(c, 14.5, _b, 1.45);
  static TextStyle meta(BuildContext c) => _t(c, 12.5, FontWeight.w400, 1.5);
  static TextStyle verb(BuildContext c) => _t(c, 13.5, _b, 1.3);
  static TextStyle agendaTime(BuildContext c) => _t(c, 15, _b, 1.3);
  static TextStyle agendaLen(BuildContext c) => _t(c, 11.5, _b, 1.3);
  static TextStyle agendaTitle(BuildContext c) => _t(c, 14, _b, 1.45);
  static TextStyle agendaSub(BuildContext c) => _t(c, 12, FontWeight.w400, 1.45);
  static TextStyle statFigure(BuildContext c) => _t(c, 26, _b, 1.3);
  static TextStyle statLabel(BuildContext c) => _t(c, 12.5, FontWeight.w400, 1.3);
  static TextStyle countLabel(BuildContext c) => _t(c, 12.5, _b, 1.3);
  static TextStyle countFigure(BuildContext c) => _t(c, 22, _b, 1.3);
  static TextStyle countUnit(BuildContext c) => _t(c, 11.5, _b, 1.3);
  static TextStyle heroTitleWide(BuildContext c) => _t(c, 32, _b, 1.4);
  static TextStyle heroTitlePhone(BuildContext c) => _t(c, 22, _b, 1.4);
  static TextStyle heroSub(BuildContext c) => _t(c, 15.5, FontWeight.w400, 1.7);
  static TextStyle liveTitle(BuildContext c) => _t(c, 17, _b, 1.45);
  static TextStyle liveTitlePhone(BuildContext c) => _t(c, 16, _b, 1.45);
  static TextStyle liveSub(BuildContext c) => _t(c, 13, FontWeight.w400, 1.45);
  static TextStyle liveButton(BuildContext c) => _t(c, 15.5, _b);
  static TextStyle navRow(BuildContext c) => _t(c, 14.5, FontWeight.w600, 1.3);
  static TextStyle topTitleWide(BuildContext c) => _t(c, 20, _b, 1.3);
  static TextStyle topTitlePhone(BuildContext c) => _t(c, 17, _b);
  static TextStyle topSmall(BuildContext c) => _t(c, 12, FontWeight.w600);
  static TextStyle search(BuildContext c) => _t(c, 13.5, FontWeight.w400);
  static TextStyle spine(BuildContext c) => _t(c, 13, _b, 1.2);
  static TextStyle spinePhone(BuildContext c) => _t(c, 10, _b);
  static TextStyle bottomLabel(BuildContext c) => _t(c, 11, _b);

  /// A spine's title in the bookcase's display face (the size is fitted to the spine by AppFitText).
  static TextStyle spineTitle(BuildContext c) => _t(c, 13, _b, 1.12)
      .copyWith(fontFamily: AppFonts.spineFamily, fontFamilyFallback: [?AppType.body(c).fontFamily, ...?AppType.body(c).fontFamilyFallback]);
  static TextStyle spinePercent(BuildContext c) => _t(c, 8.5, _b, 1.0);
  static TextStyle slotLabel(BuildContext c) => _t(c, 10, _b, 1.1);
  static TextStyle ribbon(BuildContext c) => _t(c, 8, _b, 1.2);

  /// The status sticker over a book's head and the word on the kind ribbon (both fitted down where they must).
  static TextStyle sticker(BuildContext c) => _t(c, 11.5, _b, 1.1);
  static TextStyle kindRibbon(BuildContext c) => _t(c, 10, _b, 1.0);

  /// The grand cabinet's bands (status at the head, kind at the foot) and the figure above the foot.
  static TextStyle grandBand(BuildContext c) => _t(c, 12, _b, 1.2);
  static TextStyle grandFigure(BuildContext c) => _t(c, 13, _b, 1.0);
}
