# v11 wave 0: the student home to the design, in both apps

Planner output, 2026-12-05. Nothing here is implemented. `ALL_SCREENS.md` (same folder) plans the later waves and
expects this file to deliver the foundation (hero gradient, type, digits, shell, cards).

- **Design (source of truth)**: `D:/platform/redesign-ref/design/StuHome.dc.html` + `kit.css`. Rendered:
  `D:/platform/redesign-ref/ref/student/001_StuHome_screen-home.web.png` (1360x900) and `.phone.png` (780 wide = 390 @2x).
- **NextBrain**: `D:/platform/nextbrain/nextbrain-front/_wt/v11-home` (`feature/v11-home-figma`).
- **Alfaheem**: `D:/platform/elfaheem/_wt/sync1205b-front` (`sync/nextbrain-20261205b`).
- **Goldens**: `test/visual/redesign/sa/goldens/stu_home_full_{1360,390}_ar.png`, rendered by
  `flutter test test/visual/redesign/sa/stu_home_full_golden_test.dart --update-goldens`.

## 0. Findings that shape the plan

1. The home is already built to the design's structure (`home_hero.dart`, `home_sections.dart`, `AppLiveBanner`,
   the shell). Most of the gap comes from six later decisions and two bugs, not from missing widgets:
   D-1920 (flat heroes), D-1900 (one "field" + carved S edge), D-1931 (shapes moved off the title), D-1910 / D-1935 /
   D-1940 (NextBrain colour rules written into shared code), D-611 (Amiri headings), KIT_SPEC 3.6 (Latin digits).
2. **Bug, both apps**: `sa_home_live_squiggle_now` is "شغّالة دلوقتي" but the title says "شغّالة الحين", so the
   squiggle word is not found and no squiggle is drawn in Alfaheem.
3. **Bug, Alfaheem**: `sync/kit_palette_alfaheem.py` takes `status.live` from upstream (`U.LIVE`, NextBrain's
   orange `#C94F14`), so the live banner is brown. The design's live is coral `#F2545B`.
4. Alfaheem's palette script "fixes" design values for contrast (hero start `#1979C1` to `#135E97`, kicker
   `#FF9F5A` to `#FFC79F`, tints clamped). The owner's order is identity with the design, so these fixes are
   switched off for the listed keys (section 3).
5. `assets/translation.json` is identical in both apps apart from 21 name keys, and the `sa_*` strings mix Saudi and
   Egyptian words. `sync/apply_identity.py` renames names only; it has no per-product string override.
6. The server sends the kit palette at run time (`theme.kit`); a key the server does not send is null. The new
   look therefore needs a backend change in each product before production shows it (task B1). Goldens use the
   app's defaults and do not need the server.
7. The reference palette (`tool/redesign/kit_palette_ref.json`) exists only in Alfaheem. Pixel comparison against
   the PNGs is therefore done in the Alfaheem worktree; NextBrain is checked for layout and its own colours.

## 1. Element diff: design vs the current Alfaheem render

All values are CSS px = Flutter logical px. "Now" is what the Alfaheem golden shows. RTL: "start" = right.

### 1.1 Global

| Element | Design | Now |
|---|---|---|
| Text font | Noto Naskh Arabic 400/500/600/700 everywhere | IBM Plex Sans Arabic body, Amiri headings x1.3 |
| Greeting font | Aref Ruqaa 400 | Amiri |
| Bold weight | 700 for titles, figures, links, tags; 600 for nav rows | w600 cap (D-102) |
| Digits | Arabic-Indic (٠-٩), percent sign `٪` after the number ("٦٢٪") | Latin, "62%" |
| Times | agenda "٤:٠٠" (no AM/PM); prose "٩ المساء" | "4:43 م", "9:43 م" |
| Page background | flat `#F3F8FD`, no pattern | tint with a dot pattern |
| Card | white, radius 24 (phone 20), padding 20 (phone 16), inner gap 14, shadow `0 20 44 -20 rgba(0,20,64,.28)`, no border | radius and shadow match; title in Amiri; padding 16-20 |
| Card head | title 18/700 lh 1.4; link 13.5/700 in area ink `#135F9A` | Amiri title, link 13 |
| Tag (`.k-tag`) | h 24, pad 0 10, radius 12, 11.5/700 | pill, 11, different padding |
| Icons | line icons, 24 viewBox, stroke 1.9 (2 inside boxes), round caps (paths in the HTML script block, `I = {...}`) | Material filled / rounded |

### 1.2 Sidebar (web, 260 wide)

| Element | Design | Now |
|---|---|---|
| Fill | `radial-gradient(140% 70% at 100% 0%, #1979C1 0, #00205E 45%, #001440 100%)`; own gradient, not shared with the hero | flat `#135F9A` field |
| Glow | 260 circle, `#07B8EE` at 18 %, blur 60, bottom -120, inner side -80 | present, colour from the area set |
| Padding / gap | 20 14 / 6 between rows | 4 between rows |
| Head | logo image 34 wide, bare (no disc), gap 10, name 19/700, row padding 0 8 14; role chip h 24 radius 12 pad 0 10, white 12 %, 11.5/700 | logo on a white disc, name in Playfair |
| Wordmark | "ALFaheem" | "Alfaheem" (admin-set name; see Q3) |
| Nav row | h 44, pad 0 12, radius 14, gap 12, 14.5/600, white 78 %; icon 20 at 85 % | h 48, radius control, filled icons |
| Active row | white 14 % + 1 px inset white 12 %, text white, icon `#07B8EE` | glass tile matches; icon colour differs |
| Edge bar | 4 wide on the window edge (14 outside the row), inset 10 top/bottom, radius 2 on the inner corners, vertical `#07B8EE` to `#FF9F5A` | present |
| Count badge | min 22x22, radius 11, pad 0 6, `#F2545B`, white 11.5/700, rests tilted -3 deg; home shows "٣" | no badge on Home; colour `#C94F14` |
| Group chevron | none | chevron on "العب وتعلّم" |
| User card | bottom, pad 10, radius 16, white 8 %, gap 10; avatar 34 (13/700); name 14/700; line 2 = the grade ("الصف الثاني الثانوي") 11.5 at 70 % | line 2 = role "طالب" |

### 1.3 Top bar

| Element | Design (web) | Now |
|---|---|---|
| Bar | h 68, pad 0 28, gap 14, page colour at 88 % + blur 12, bottom border 1 `#E2EAF4` | h 68, opaque, pad 24 |
| Title | small 12/600 muted ("صباح الخير") over h1 20/700 lh 1.3 | Amiri 22 optical |
| Search | 300x42, radius 21, white, border 1.5 line, pad 0 14, gap 8, placeholder `#8A97AE` 13.5, icon 16; kbd 11, pad 2 6, radius 6, page fill, border 1 | close; icon 20 filled |
| Tool buttons | 42 circle, white, border 1.5 line, icon 19 in text colour; order from the search: chat, assistant, bell, avatar | filled icons |
| Dot | min 18x18, radius 9, at top -3 / end -3, `#F2545B`, white 10.5/700, 2 px white ring | `#C94F14` |
| Avatar | 42 circle, `linear-gradient(150deg, #FFB37A, #F2545B)`, white 16/700 | flat orange-brown |

| Element | Design (phone) | Now |
|---|---|---|
| Bar | h 58, pad 0 14, gap 10, `rgba(0,26,78,.94)` + blur 12 (brand `top_bar` `#001A4E`) | flat blue field, part of the fold head |
| Content | logo 28 wide, title 17/700, then exactly 2 buttons: chat, bell (38 circle, white 10 %, border 1.5 white 20 %, icon 18 white) | no logo drawn, Amiri title, 3 items (chat, bell, avatar) |

### 1.4 Hero

| Element | Design | Now |
|---|---|---|
| Fill | `radial-gradient(120% 160% at 85% -30%, #1979C1 0, #093F81 45%, #001440 100%)` over the hero's own box | flat `#135F9A` |
| Bottom edge | straight; the body overlaps it by 66 (phone 54) | carved S edge with a gold line and a rounded join into the sidebar |
| Padding | web 28 28 96; phone 14 16 72 | 24 / 16 + carve room |
| Shape 1 | circle 240, `#07B8EE` 20 %, top -110, physical left 6 % (phone: 150, top -70, left -20) | present |
| Shape 2 | rounded square 120, radius 38, 3 px border `#FFC53D` at 40 %, top -54, physical right 44 % (phone: 72, radius 24, top -54, right 44 %) | white 16 % outline at another place; hidden on phone |
| Shape 3 | plus 64, white 14 %, bars 18, radius 6, top 22, physical left 52 % (phone: 40, bars 11, top 14, left 44 %) | at another place; hidden on phone |
| Greeting | Aref Ruqaa 20 (phone 17), `#FFD9A8` | Amiri, `#FFC79F` |
| Headline | 32/700 lh 1.4 white (phone 22), gap 4 under the greeting | Amiri ~42 |
| Squiggle | under "شغّالة الحين": path `M2 6 Q17 0 32 6 T62 6 T92 6 T118 5` in a 120x10 box stretched to the word's width, 6 below the text box, stroke 4 round, `#FFC53D` | missing (finding 2) |
| Sub line | 15.5, white 80 %, lh 1.7, margin-top 4; web only | 14 |
| Countdown (web) | bottom-aligned with the text block, gap 24 from it; label 12.5/700 white 80 %, gap 6; boxes min-width 58, pad 8 6, radius 14, white 12 %, border 1 white 16 %, gap 8; figure 22/700 two digits; unit 11.5/700 at 80 %; order from the start: ساعة، دقيقة، ثانية | top-aligned, Latin digits |
| Stats (web) | margin-top 20, 4 equal columns, gap 18; tile radius 18, pad 14, white 8 %, border 1 white 14 %; icon box 40 radius 12 white 12 %, icon 20; gap 12; figure 26/700 lh 1.3; label 12.5 at 75 % | gap 20, figure 28 |
| Stat icon inks | courses `#7CD3F7`, today `#FF9AA0`, progress `#FFD66B`, streak `#B7EB6A` | the plain accents (sky, pink, sun, lime) |
| Phone | no sub line, no countdown, no stats | same |

### 1.5 Live banner

| Element | Design | Now |
|---|---|---|
| Box | pad 14 16 (phone 14), radius 22, gap 14 (phone 12), `linear-gradient(120deg, #C81E4A, #F2545B 70%, #FF7A59)`, shadow `0 18 36 -14 rgba(242,84,91,.7)` | flat `#C84E14`, radius 24, pad 20 |
| Host | 42 circle, white 22 %, border 2 white 50 %, initial white 16/700 | 44 |
| Tag | h 24, pad 0 10, radius 12, white, text `#B23A2E` 12/700, dot 7 `#F2545B`, gap 6, rests tilted -3 deg | present, colours orange |
| Title / sub | 17/700 lh 1.45 (phone 16) / 13 at 88 %; column gap 2 | Amiri title |
| Button | h 50, pad 0 24, radius 25, white, text `#B23A2E` 15.5/700, play icon 16, gap 8, shadow `0 10 22 -8 rgba(80,0,20,.5)`; phone: full width on its own row | h 48 / 56 |
| Halo | two rings 4 outside the button, 2 px white, opacity .55 to 0 while scaling 1 to 1.35, 2.4 s, second ring 1.2 s later; button scales to 1.03 | ring not visible in the golden |

### 1.6 Body layout

| Element | Design | Now |
|---|---|---|
| Body | margin-top -66 (phone -54); pad 0 28 40 (phone 0 12 24); gap 18 (phone 14) | inset 20, gap 16 |
| Web grid | `1fr | 340` (the side column is fixed), gap 18; left column: continue, library; side: needs attention, today | flex 2:1, gap 20 |
| Phone order | live, continue (+ chips), needs attention, today, library | same |

### 1.7 "كمّل من وين وقفت"

| Element | Design | Now |
|---|---|---|
| Grid | web 3 columns gap 14; phone 1 column gap 10 | gap 12 |
| Tile (web) | pad 16, radius 20, gap 10, border 1.5 subject tint, `linear-gradient(165deg, tint 0, #FFFFFF 62%)` | radius 18, vertical gradient |
| Tile (phone) | row, pad 12 14, `linear-gradient(110deg, #FFFFFF 40%, tint)`; order: glyph, text, ring | gradient from the other side |
| Glyph | 42, radius 13, subject colour, icon 20, shadow `0 8 16 -8 subject` | shadow larger |
| Ring | 52 (phone 46), stroke 5 on a 44 viewBox (5.9 at 52, 5.2 at 46), round cap, track = tint, label 13/700 in subject ink, "٣٨٪" | 44, Latin |
| Text | title 16/700 lh 1.45; next lesson 13/700 in subject ink, filled triangle 14 pointing to the end, gap 6; gap 2 | 15/600; 12 |
| Chips (phone) | row gap 8 under the tiles: "٤ دورات" (blue tag), "٦٢٪ تقدّمك" (yellow tag), "٥ أيام ورا بعض" (green tag) | "٪62 تقدّمك" (sign on the wrong side) |

### 1.8 "يحتاج انتباهك" and "اليوم"

| Element | Design | Now |
|---|---|---|
| Count | tag `#FFE8D6` / `#A3480A`, tilted -3 deg | yellow |
| Todo row | pad 10 0, gap 12, dashed 1 px `#E2EAF4` rule between rows; glyph 40 radius 12, icon 18; title 14.5/700; meta 12.5 muted lh 1.5 | glyph ok; 15/600; 12 |
| Glyph tints | exam `#ECE5FF` / `#4A28B8`; task `#FFE8D6` / `#A3480A`; message `#FFE3EF` / `#A81E5E` | task is yellow |
| Verb button | h 38, pad 0 16, radius 19, min-width 64, white, border 1.5 line, text area ink 13.5/700 | close |
| Agenda row | pad 10 0, gap 12, dashed rule; time column 48 wide: time 15/700 navy `#00205E`, under it 11.5/700 muted (the length "٥٠ د", or "المساء" for a moment such as an exam closing), lh 1.3; bar 4 wide full height radius 2 in the subject colour; title 14/700; sub 12 muted lh 1.45; tag at the end | "4:43 م" inline |
| Tags | خلصت: `#E2EFFA` / `#135F9A`; مباشر: `#FFE3E0` / `#B23A2E`; اختبار: `#FFF3C4` / `#855700` | orange live tint |

### 1.9 "مكتبتي"

| Element | Design | Now |
|---|---|---|
| Shelf | h 140 (phone 116), pad 0 16 (phone 0 10), gap 10 (phone 5), spines stand on the bottom; `linear-gradient(#FBF3E8, #F3E4D0)`; bottom border 12 `#B98A57`; inner top shadow `inset 0 12 18 rgba(90,55,20,.12)`; radius 14 14 4 4 | pale warm tint, no wood edge, no inner shadow |
| Spine | 44 wide (phone 28), radius 4 4 2 2, pad 8 0 6, subject colour, shadow `0 3 6 rgba(40,25,10,.18)` + a 3 px strip `rgba(0,0,0,.12)` on its end edge; heights by order 118, 104, 124, 98, 112, 120, 106, 94, 110 (phone: x 116/140) | flat blocks, no strip |
| Spine title | vertical (reads top to bottom), 13/700 (phone 10), one line, clipped | present |
| Spine progress | bar 4 high, radius 2, 5 from each side, 6 from the bottom, white 40 %, fill white at the book's percent | missing |

### 1.10 Phone bottom bar

h 70, pad 8 8 12, gap 4, white 96 % + blur 12, top border 1 line. Item: icon 22 over label 11/700, gap 3, muted
`#4A5878`. Active: label navy `#00205E`, icon area ink `#135F9A`, behind it a blob `#E2EFFA` radius 16 (8 from the
top, 12 from the bottom). Count: min 18, h 18, 10/700, top 2, 22 % from the end. Now: close, filled icons, Plex.

## 2. Architecture decisions (read before any task)

- **A1 Gradient kit.** New optional palette keys (section 3). When `brand.field_a` and `brand.field_mid` are set,
  `KitColors.gradient` is true and: the sidebar and every hero draw real radial gradients, heroes have a straight
  bottom edge (no carve, no gold line, no join), the wide top bar is the light bar, the phone top bar is
  `top_bar` at 94 %. A palette without the keys draws exactly what it draws today. Both products set the keys, so
  this supersedes D-1920 and the carve of D-1900 for them. It is kit-wide (every role's hero and sidebar): the
  design kit is one, and a sidebar cannot differ per page. Only the student home and shell are verified here.
- **A2 No loops return.** D-1931 / D-1936 stay: shapes rest at the CSS positions at t = 0 (plus not rotated). The
  live button's halo (`AppBreathe`) is the screen's one loop. Entry moves that already exist stay (wipe, slap,
  deal, ink, odometer, wobble).
- **A3 Type.** Noto Naskh Arabic becomes the Arabic text AND heading family at CSS sizes (scale 1.0, w700);
  Aref Ruqaa is the kicker family. English keeps Inter / Playfair. Latin inside Arabic falls back to the
  editorial Latin serif (the PNG's Latin is the browser's default serif, not a design choice).
- **A4 Digits** follow the existing `AppDigits` (server `platform_settings.digits`); the code default when the
  server sends nothing becomes a product constant, `arabic_indic` in both (Q1).
- **A5 Measures.** Every StuHome number lives in ONE new file, `lib/design/stu_home_tokens.dart` (task F2), so
  no widget writes a raw number (D-103) and tasks do not edit `app_tokens.dart` concurrently.
- **A6 Strings.** `assets/translation.json` holds NextBrain's polished Arabic. Alfaheem keeps the design's Saudi
  strings in `sync/translation_alfaheem.json`, merged by `apply_identity.py` (task S2).
- **A7 Order.** Build in NextBrain with the hooks; after each wave the lead merges the branch into the Alfaheem
  worktree with `sync/sync.sh feature/v11-home-figma`, renders Alfaheem's goldens and runs `ref_diff` (F2). Pixel
  fixes go back to NextBrain, never into Alfaheem's shared files. Alfaheem-only work (I1, S2) touches only `sync/`.
- **A8 Decisions.** One NextBrain entry (next free D-number after D-2010; check `ALL_SCREENS.md` for reserved
  ones) listing what it supersedes: D-1920, the D-1900 carve under a gradient kit, D-1935's filled nav tile,
  D-102's weight cap for the listed roles, D-611 / D-631 Amiri in Arabic, KIT_SPEC 3.6 digits, D-1910's "squiggle
  takes the kicker ink". One Alfaheem entry in `docs/DECISIONS_ALFAHEEM.md`: fidelity exemptions, string overrides.

## 3. Palette mapping

Existing keys keep their names. "new" = optional key added by F1 (snake_case in JSON / Python, camelCase in Dart).

| Design colour | Role / key | Alfaheem | NextBrain |
|---|---|---|---|
| `#1979C1` sidebar start | `brand.field_a` new | `#1979C1` | `#13707E` |
| `#00205E` sidebar mid | `brand.field_mid` new | `#00205E` | `#0A4652` |
| `#001440` end stop | `brand.deep` | `#001440` | `#052A33` |
| `#1979C1` hero start | `areas.home.hero_a` | `#1979C1` (was `#135E97`) | a brand set uses `field_a`: `#13707E` |
| `#093F81` hero mid | `areas.home.hero_mid` | `#093F81` | `#0A4652` |
| `#07B8EE` circle, glow, edge bar top, active nav icon | `brand.deco_a` new | `#07B8EE` | `#5FB3C0` |
| `#FFC53D` squiggle, square outline | `brand.deco_b` new | `#FFC53D` | `#FF8A2B` |
| `#FF9F5A` edge bar bottom | `brand.warm` | `#FF9F5A` | `#FF8A2B` |
| `#FFD9A8` greeting | `brand.warm_on_dark` | `#FFD9A8` (was `#FFC79F`) | `#FFBD7A` |
| `#FFB37A` to `#F2545B` avatar | `brand.avatar_a` new (null: `hot_a`) to `brand.hot_b` | `#FFB37A` to `#F2545B` | `#FFA45A` to `#FF8A2B` |
| `#C81E4A`, `#F2545B`, `#FF7A59` live gradient | `status.live_a/b/c` new | same three | `#9A3A0F`, `#C94F14`, `#E8641A` |
| `#F2545B` badges, dots | `status.live` | `#F2545B` (was `#C94F14`) | `#C94F14` |
| `#B23A2E` live tag / button text; `#FFE3E0` live tag tint | `status.live_ink`, `live_tint` | `#B23A2E`, `#FFE3E0` | `#B14612`, `#F7E6DE` |
| `#7CD3F7`, `#FF9AA0`, `#FFD66B`, `#B7EB6A` stat icons | `hero_inks.{courses,today,progress,streak}` new | same four | same four |
| `#FBF3E8`, `#F3E4D0`, `#B98A57` shelf | `brand.wood_a/wood_b/wood_edge` new | same three | same three |
| `#F3F8FD` page | `brand.page` | `#F3F8FD` | `#F4F8F8` |
| `#0E2350` text, `#4A5878` muted, `#E2EAF4` line | `brand.text/muted/line` | same | `#0D2328`, `#4F6468`, `#DDE8EA` |
| `#00205E` navy (agenda time, active tab label) | `brand.ink` | `#00205E` | `#0A4652` |
| `#001A4E` phone top bar | `brand.top_bar` | `#001A4E` | `#0A4652` |
| `#E2EFFA` / `#135F9A` area tint / ink, blue tag, links | `areas.home.tint/ink` | same | `#DDE8EA` / `#0E5E6B` |
| `#FFE8D6` / `#A3480A` orange tag, task glyph | `brand.warm_tint/warm_ink` | `#FFE8D6` (was `#FCE8D9`) / `#A3480A` | `#FFEFE1` / `#A4591C` |
| `#FFF3C4` / `#855700` yellow tag | accent `sun` tint / ink (`#FFF4CC` / `#7A5200`, accepted: not visible by eye) | sun | sun |
| `#DDF5E9` / `#1D7A50` green tag | `status.ok_tint/ok_ink` (`#D9F7EE` / `#0C6B55`, accepted) | ok | ok |
| `#ECE5FF` / `#4A28B8`, `#FFE3EF` / `#A81E5E` | accents `grape`, `pink` | same | same |
| subject colours `--sub-*` (+ tint, ink, fg) | `subjects.*` | must equal `kit.css` lines 19-28 (I1 checks) | unchanged |
| card shadow `rgba(0,20,64,.28)` | `brand.deep` at 28 % | navy | petrol |
| `#8A97AE` placeholder | theme `textLight` | derived (accepted) | derived |

NextBrain values for the new keys were chosen here to mirror the design's relations (bright corner, ink middle,
deep end; a light cool accent and the brand orange). They are the planner's choice: see Q2.

## 4. Tasks

Rules for every implementer: read the worktree's `CLAUDE.md`; colours only through `context.colors` / the kit,
measures only through `StuHome.*` (F2) or existing tokens, fonts only through `AppFonts` / `AppType` / `appText`;
no `dart format`; do not commit; run only your own tests plus
`flutter analyze --no-fatal-infos --fatal-warnings <your files>`. Each task lists its files; touch no others.
"Verify" = render the two goldens, open them next to the reference PNGs, and report the anchors named.

### Wave F (foundation, serial: F1, then F2 and F3 in parallel)

**F1 Palette hooks** (NextBrain, sonnet). Files: `lib/config/theme/kit_palette.dart`,
`kit_palette_defaults.dart`, `tool/redesign/kit_palette.py`, `tool/redesign/kit_palette.json`,
`test/ui/redesign/kit_palette_defaults_test.dart`.
- Add the optional keys of section 3, parsed like `nav_sel` (`_optional`): brand `field_a`, `field_mid`, `deco_a`,
  `deco_b`, `avatar_a`, `wood_a`, `wood_b`, `wood_edge`; status `live_a`, `live_b`, `live_c`; top-level map
  `hero_inks` (four keys). NextBrain defaults from section 3.
- `KitColors`: `bool get gradient` (both field keys set). `field`: gradient ? `[fieldA, fieldMid, deep]` (dark:
  `[heroDarkA, heroDarkMid, deepDark]`) : today's flat list. `_set`: gradient ? `heroA = (s.heroA == primary ?
  fieldA : s.heroA)`, `heroMid = s.heroMid` (no flattening) : today's code. `KitSet.heroStops`: add a `bool
  gradient` to `KitSet`; gradient ? `[heroA, heroMid, heroEnd]` : today's list.
- New getters: `decoA` (fallback `partner`), `decoB` (fallback accent sun), `avatar` (`LinearGradient` 150 deg,
  begin `Alignment(-0.5, -0.87)`, end `Alignment(0.5, 0.87)`, `[avatarA ?? hotA, hotB]`), `liveBanner`
  (`LinearGradient` 120 deg using the file's `_from120` / `_to120`, stops `[0, .7, 1]`; null without the keys),
  `liveShadow` (`liveB ?? live` at .7), `heroInk(String key)` (fallback: sky / pink / sun / lime accent),
  `wood` (record of three colours; fallback constants in this file).
- `navSel` stays parsed but returns null when `gradient` is true (the active row is the design's glass tile);
  `navSelFg` follows. New `navIconOn` = `decoA`.
- Verify: the defaults test passes; `py -3.12 tool/redesign/kit_palette.py --check` prints 0 failures (add the
  new keys to its optional list).

**F2 Tokens, deterministic goldens, diff tool** (NextBrain, sonnet). Files: new
`lib/design/stu_home_tokens.dart`, `test/visual/redesign/sa/stu_home_full_golden_test.dart`,
`test/visual/redesign/kit_golden_harness.dart`, new `tool/redesign/ref_diff.py`.
- `abstract final class StuHome`: one named constant per number in section 1 (e.g. `heroPadWide =
  EdgeInsets.fromLTRB(28, 28, 28, 96)`, `heroPadPhone = (16, 14, 16, 72)`, `overlapWide = 66`, `overlapPhone = 54`,
  `bodyInsetWide = 28`, `bodyInsetPhone = 12`, `gapWide = 18`, `gapPhone = 14`, `sideColumn = 340`, `statGap = 18`,
  `statIconBox = 40`, `countBoxMin = 58`, `liveRadius = 22`, `liveButtonH = 50`, `ccRadius = 20`, `ringWide = 52`,
  `ringPhone = 46`, `shelfH = 140`, `shelfHPhone = 116`, `spineW = 44`, `spineWPhone = 28`, `spineHeights`, ...).
  `abstract final class StuHomeType`: one method per text role in section 1, each
  `AppType.body(context).copyWith(fontSize:, fontWeight:, height:)` (e.g. `cardTitle` 18/700/1.4, `link`
  13.5/700, `tileTitle` 16/700/1.45, `tileNext` 13/700, `todoTitle` 14.5/700, `meta` 12.5/1.5, `agendaTime`
  15/700, `agendaLen` 11.5/700, `agendaTitle` 14/700, `agendaSub` 12/1.45, `tag` 11.5/700, `statFigure`
  26/700/1.3, `statLabel` 12.5, `countFigure` 22/700, `countUnit` 11.5/700, `heroTitleWide` 32/700/1.4,
  `heroTitlePhone` 22/700/1.4, `heroSub` 15.5/1.7, `liveTitle` 17/700/1.45, `liveSub` 13, `liveButton` 15.5/700,
  `navRow` 14.5/600, `spine` 13/700, `spinePhone` 10/700). Colours are set by the caller.
- Golden test: a fixed clock (07:18 in the payload's zone, so the greeting is "صباح الخير", the class started 12
  minutes ago, the exam closes in 01:17:40 at 9:00; the physics class at 4:00 for 50 minutes; 2 events counted
  today as in the design or state the difference), `AppDigits.mode = 'arabic_indic'` in `setUp` (reset in
  `tearDown`), the user's grade "الصف الثاني الثانوي", the home tab's attention count 3, nine library books with
  the design's titles and percents. Load the new font files in the harness (F3 adds them; guard with exists).
- `ref_diff.py <golden> <ref> [--scale 2]`: writes a side-by-side PNG and prints the colour at the probe points
  and the bounding boxes of the anchors below; exit 1 when a probe differs by more than 6 per channel or a box
  edge by more than 2 px. Web probes (x, y): hero (600, 200) `#083B7A`; sidebar (1300, 30) `#0F579B`, (1300, 500)
  `#00184A`; live (600, 400) `#E94857`; page (700, 452) `#F3F8FD`. Web boxes (left, top, right, bottom): top bar
  0-68; hero bottom 406; countdown boxes 28, 149, 218, 210; stat tiles top 230, bottom 310, first 825-1072, last
  28-276; live 28, 340, 1072, 442; continue card 386, 461, 1072, 683; needs card 28, 461, 368, 722; library card
  top 701; today card top 740. Phone boxes (1x): top bar 0-58; hero bottom 206; live 12, 152, 378, 314; continue
  card top 329, bottom 678; needs card top 696. Colour probes apply to Alfaheem only.

**F3 Fonts and type roles** (NextBrain, sonnet). Files: `pubspec.yaml`, new
`assets/fonts/ui/noto_naskh/NotoNaskhArabic-{400,500,600,700}.ttf` (+ `OFL.txt`; static instances of Google's
Noto Naskh Arabic), `lib/core/display/app_fonts.dart`, `lib/design/app_tokens.dart` (the `AppType` class only),
`scripts/web/prune_font_manifest.dart` if it lists families.
- Catalog entry `noto_naskh` (family `uiNotoNaskh`, bundled, weights 400-700); `arabicDefault = 'noto_naskh'`.
  Plex stays in the catalog and pubspec. Check `display_settings.dart`: a stored choice must survive; a profile
  that only ever had the old default must move to the new one (report how it is stored before changing).
- `editorialArabicFamily = 'uiNotoNaskh'`; `editorialScale('ar') = 1.0`; `AppType.heading`: Arabic headings
  w700, height 1.4; optical sizes display 32, headline 24, pageTitle 20, section 18. Latin unchanged.
- Kicker: pubspec family `uiRuqaa` from the existing `assets/fonts/cert/ArefRuqaa-{Regular,Bold}.ttf`, loaded the
  way `uiQuran` is (`LazyFonts`, ensured in `AppFonts.start('ar')`); `AppType.kicker`: Arabic = `uiRuqaa` 20
  (17 under 700 px) w400 height 1.3; Latin unchanged.
- Arabic fallback list: `[uiNotoNaskh, uiEditorialLatin, other.family]`.
- Verify: `flutter test test/ui/ --plain-name font` (or the display tests that exist), pubspec.lock unchanged,
  the web manifest still lists only first-frame families. Expect layout tests elsewhere to move: report, do not fix.

### Wave 1 (parallel after F; disjoint files)

**W1 Field, hero, carve** (NextBrain, opus: shared by every page). Files: `lib/design/app_fold_head.dart`,
`lib/design/app_hero.dart`, `lib/design/motion/motion_drift.dart`, `lib/design/motion/motion_ink.dart`.
- Make `_FieldEllipse` a public `AppEllipseTransform(center, fx, fy)` (scales the unit circle to `fx * width` by
  `fy * height` about `center`).
- `AppHeroSurface.gradientOf`: gradient kit: `RadialGradient(center: Alignment(dir * 0.7, -1.6), radius: 1,
  colors: set.heroStops, stops: [0, .45, 1], transform: AppEllipseTransform(center, 1.2, 1.6))`; and the
  full-bleed (`field`) branch paints this gradient over the hero's own box instead of `AppFieldPaint`.
- `AppCarvedHead`: gradient kit: return `child` unchanged; `roomOf`, `depthOf`, `joinOf` return 0. `AppFoldHead`
  (phone): gradient kit: the toolbar band paints `kit.topBar` at 94 % (no field, no carve, no ears); the folded
  state keeps working. `AppFieldEars` draws nothing under a gradient kit.
- `AppHero`: padding from `StuHome.heroPad*` when `AppAreaScope.playful`; title style `StuHomeType.heroTitle*`;
  sub line `heroSub` at `onHero` 80 %; kicker gap 4; squiggle colour `kit.decoB`; `trailing` aligned to the
  bottom of the text block (`CrossAxisAlignment.end`), gap 24; `bottom` gap 20.
- `AppSquiggle`: path as in 1.4 (viewBox 120x10 stretched, 6 below the text box, stroke 4, round caps).
- `AppDriftShapes`: positions, sizes and colours of 1.4 for wide and compact (all three shapes on both); circle
  `kit.decoA` at 20 %, square border `kit.decoB` at 40 %, plus `onHero` at 14 %; "physical left" = the end side
  in RTL (mirror in LTR). Rest pose only.
- Verify: web anchors hero bottom 406 and probe (600, 200); phone hero bottom 206; the squiggle is under the
  two words. Also run `test/ui/` tests that name fold head / hero and report failures.

**W2 Shell** (NextBrain, sonnet). File: `lib/design/app_shell.dart` only.
- `_SidePanel`: gradient kit: own `RadialGradient(center: AlignmentDirectional.topStart, radius: 1, colors:
  kit.field, stops: [0, .45, 1], transform: AppEllipseTransform(center, 1.4, 0.7))` instead of `AppFieldPaint`;
  `_SideGlow` colour `kit.decoA`. Padding 20 14, row gap 6.
- `_SideHead` / `_AppMark`: the mark image bare (no disc) 34 wide, gap 10, name 19/700, chip per 1.2.
- `_SidebarTile`: h 44, radius 14, pad 0 12, gap 12, `StuHomeType.navRow`, idle ink `onHero` 78 %, icon 20; active
  icon `kit.navIconOn`; no chevron while a group is closed. `_EdgeBar` colours `[kit.decoA, kit.warm]`, flush
  with the window edge. `_CountPill`: sizes of 1.2, `kit.live.color`, resting tilt -3 deg; make sure the Home tab
  shows its attention count on the sidebar.
- `_SidebarUser`: pad 10, radius 16, white 8 %, avatar 34 with `kit.avatar`, name 14/700, second line = the
  person's grade / level when the user model has one, else the role label (report which field).
- `_TopBar`: pad 0 28, gap 14, fill `c.background` at 88 % over a `BackdropFilter` blur 12 (keep opaque when the
  platform has no blur budget: report), kicker 12/600, title 20/700; tool order chat, assistant, bell, avatar;
  dots per 1.3; avatar `kit.avatar`. `_TopSearch` per 1.3.
- Phone: `ShellPhoneTools` for a student = chat and bell only (38 glass circles). List what the removed avatar
  menu held and where each entry is reachable from the "حسابي" tab; anything unreachable is reported, not dropped.
- `_BottomNav` / `_BottomTab`: gradient kit: the flat bar of 1.10 (no arch, no field).
- Verify: web sidebar probes, top bar 0-68; phone top bar 0-58; `test/ui/` shell tests.

**W3 Hero content and continue card** (NextBrain, sonnet). Files: `lib/features/home/student/home_hero.dart`,
`lib/design/app_progress.dart`.
- `_HeroStatTile` per 1.4 (inks `kit.heroInk(...)`, figure `statFigure`, label at 75 %); row gap `statGap`.
- Countdown head label 12.5/700 at 80 %, gap 6; `AppCountdown(onHero: true)` boxes per 1.4, two-digit values,
  order hours, minutes, seconds from the start.
- `StudentHomeTopBar`: per 1.3 phone (logo 28, title 17/700, pad 0 14, gap 10).
- `StudentContinueCard` / `_CourseTile` per 1.7 (grid gap 14 / 10; gradients 165 deg = begin `Alignment(-0.26,
  -1)` end `Alignment(0.26, 1)` stops `[0, .62]` colours `[tint, card]`; phone 110 deg = begin `Alignment(-1,
  -0.36)` end `Alignment(1, 0.36)` colours `[card, tint]` stops `[.4, 1]`, mirrored for LTR); ring `ringWide` /
  `ringPhone` with the scaled stroke; triangle icon 14; chips as `.k-tag` in the order courses, progress, streak
  with tones info, sun, ok; every number through `appDigits`.
- `AppProgressRing`: label style parameter; percent rendered as digits then the sign (`٪` under Arabic-Indic).
- Verify: countdown and stat boxes; continue tiles 406-612, 626-832, 846-1052 by 520-662 on web.

**W4 Live banner** (NextBrain, sonnet). Files: `lib/design/app_live.dart`,
`lib/features/home/student/home_live.dart`, `lib/design/motion/motion_live.dart`.
- Per 1.5: `kit.liveBanner ?? today's fill`, shadow `0 18 36 -14 kit.liveShadow`, radius `liveRadius`, padding
  14 16 / 14; host 42 with the 22 % / 50 % glass; tag per 1.5 (ink `kit.live.ink`, dot `kit.live.color`, tilt -3
  deg at rest); title / sub styles; button h 50, radius 25, pad 0 24, text and icon `kit.live.ink`, shadow
  `0 10 22 -8` of `liveA` mixed 60 % toward black at 50 %; phone: button on its own full-width row, gap 12.
- `AppBreathe`: two rings as in 1.5; under reduced motion one ring at rest is not drawn.
- Verify: web live box 28, 340, 1072, 442 and probe; phone 12, 152, 378, 314.

**W5 Side cards and shelf** (NextBrain, sonnet). File: `lib/features/home/student/home_sections.dart`.
- Card heads (`_Head`, `_Link`) `cardTitle` / `link`; count tag warm tone, tilt -3 deg.
- `_TodoRow` per 1.8 (task glyph = `kit.warmTone`); verb button per 1.8.
- `_AgendaRow` per 1.8: time column from `AppTime.clock` (T1), second line = length, or the day-part word for an
  event without a length; tags info / live / sun tones as `.k-tag`.
- `StudentShelfCard` / `_Spine` per 1.9 with `kit.wood`; add `percent` to `StudentShelfBook` (0 when unknown) and
  draw the progress bar; phone scale.
- Verify: needs card 28, 461, 368, 722; shelf top edge and wood edge visible; phone needs card top 696.

**W6 Page layout** (NextBrain, sonnet). Files: `lib/features/home/student/home_screen.dart`,
`lib/features/home/student/home_continue.dart` (only `kStudentHomeInset`), `lib/design/app_kit.dart` (`AppCard`).
- Insets `bodyInset*`, gaps `gap*`, overlap `overlap*`; web grid: main `Expanded`, gap 18, side `SizedBox(width:
  StuHome.sideColumn)`; no max-width cap narrower than the window at 1360 (state what `kHomeWideMax` does at
  1920 and keep it if it only centres wider windows).
- The student home's page is the flat page colour (no pattern) under a gradient kit.
- `AppCard`: playful scope: padding 20 / 16, inner gap 14, no border in light mode.
- Pass each book's percent to the shelf (from `/me/home` `library`; 0 when the payload has none: report).
- Verify: all web and phone boxes of F2.

**T1 Digits and time** (NextBrain, sonnet). Files: `lib/core/app_digits.dart`, `lib/core/app_time.dart`,
`lib/core/plural.dart`, their tests.
- `AppDigits.productDefault = 'arabic_indic'`; `configure(null or unknown)` = the product default; under
  Arabic-Indic `appDigits` also maps `%` to `٪`.
- Every `AppTime` formatter and `countText` return through `appDigits`.
- New `AppTime.clock(d)` ("٤:٠٠", no AM/PM in 12 h mode; 24 h mode unchanged) and `AppTime.friendly(d)` ("٩
  المساء", minutes only when not :00; before noon "الصباح"; English "9 PM"; 24 h mode = `time`). The two words
  are translation keys (S1 adds them). `studentHeroSubline` uses `friendly` (W3 wires it: one line).
- Verify: unit tests for both modes and both languages; Latin mode output is byte-identical to today's.

**S1 NextBrain strings** (NextBrain, haiku; lead reviews wording). File: `assets/translation.json` (`ar` only;
keep every `{placeholder}`). Table in section 5. Also: `sa_home_chip_progress` = "{n}٪ تقدّمك" form; two new
keys for the day parts.

### Wave 2 (after wave 1)

**W7 Line icons** (NextBrain, sonnet). Files: `pubspec.yaml` (add `path_parsing`, already in the lock file as a
transitive package: the lock must gain nothing), new `lib/design/kit_line_icons.dart`, then the icon call sites
in `app_shell.dart`, `home_hero.dart`, `home_sections.dart`, `course_list_card.dart` (`courseSubjectIcon` gains a
line-icon twin). `KitLineIcon(glyph, size:, color:, stroke: 1.9)` paints the path data copied from the HTML's
`I = {...}` (home, courses / book, play, schedule, profile, chat, ai, bell, exam, task, math, atom, en, live,
chart, flame, search); direction-neutral glyphs only. Tabs without a design glyph keep their Material icon.
Verify: `test/ui/rtl_icons_test.dart`, both goldens.

**S2 Alfaheem string overrides** (Alfaheem only, sonnet). Files: `sync/apply_identity.py`, new
`sync/translation_alfaheem.json`, `sync/check_identity.py`, `sync/README.md`, new
`sync/seed_translation_overrides.py`.
- `translation_alfaheem.json`: `{ "<key>": { "ar": "..." } }` (an `en` is allowed). `apply_identity.py` gains
  `translation_overrides()` after `generic_pass()`: writes each override into `assets/translation.json`,
  idempotent, counted in `--check`. `check_identity.py` fails on an override whose key no longer exists upstream.
- `seed_translation_overrides.py <old-ref> <new-ref>`: for every key whose `ar` changed between the two commits
  of `assets/translation.json` and that has no override, writes the OLD value into the override file and prints
  the list for review. Run it in every sync before `apply_identity`, so a NextBrain rewrite never silently
  replaces Saudi wording.
- Seed the file with the Alfaheem column of section 5.

**I1 Alfaheem palette to the design** (Alfaheem only, sonnet). Files: `sync/kit_palette_alfaheem.py`,
`tool/redesign/kit_palette_ref.json`, `docs/redesign/KIT_PALETTE_DOWNSTREAM.md`, `docs/DECISIONS_ALFAHEEM.md`,
`sync/gen_brand_assets.py` / `brand_assets.txt` if the mark changes.
- Add the new keys with section 3's Alfaheem values. A `FIDELITY` set of keys that skip the contrast fixes and
  keep the reference value: `areas.home.hero_a`, `brand.warm_on_dark` (set to `#FFD9A8`), `brand.warm_tint`,
  `brand.hot_tint`, `brand.partner_tint`. Status: live = `#F2545B`, tint `#FFE3E0`, ink `#B23A2E` (not `U.LIVE`).
  Each exemption is listed in the script's report with its contrast ratio.
- Check every `--sub-*` value against `kit.css`.
- `assets/images/logo_mark_on_dark.png` = the colour logo as the design shows it on the navy (34 wide in the
  sidebar, 28 on the phone bar), not a white mark.
- Verify: `py -3.12 sync/kit_palette_alfaheem.py --check` (the exemptions reported, nothing else under its
  floor), then `sync/sync.sh`, the goldens, `ref_diff.py` on both: zero probe or box failures.

**B1 Backend, both products** (sonnet). In `../back` of each product: add the new keys to the kit defaults and
`merge_kit`'s optional list, a migration that adds them only where the stored kit still equals the previous
default (the pattern of 0193 / 0201), `platform_settings.digits` default `arabic_indic`, the contrast unit's
exemption list, and Alfaheem's `sync/kit_palette_alfaheem.json` via `--write-back`. Record the contract change in
`FLUTTER_API_CHANGES.md`. Until this is deployed, production draws today's look.

### Wave 3 (review, opus)

**R1** Merge order: F, wave 1, sync to Alfaheem, `ref_diff`, fixes, wave 2, sync, `ref_diff`. Then once per
repo: `flutter analyze --no-fatal-infos --fatal-warnings`, `flutter test test/ui/ test/perf/ test/contract/`,
the layout harness on every changed widget (320x640 and 1400x900, ar / en, text scale 1.3), English goldens
looked at by eye, dark mode looked at by eye. Known expected failures to triage, not hide:
`test/ui/a11y_guidelines_test.dart` (white on the live gradient's light end is about 3:1 in the design itself;
goes in `_blocked` with the decision number), contrast pairs in `kit_palette.py --check`. Write the two decision
entries (A8), update `docs/redesign/KIT_SPEC.md` 3.3 / 3.6 / 5.2 / 6.2 and `docs/guides/home-screens.md`.
Confirm no string, colour, file or name of Alfaheem entered the NextBrain tree (`git diff` grep for `1979C1`,
`00205E`, `ALFaheem`, `الفهيم`).

## 5. Strings (student home + shell)

Alfaheem = the design's Saudi wording (goes in `sync/translation_alfaheem.json`). NextBrain = base file.
"same" = one wording serves both, no override.

| Key | Alfaheem | NextBrain |
|---|---|---|
| `sa_greet_morning` / `sa_greet_evening` | صباح الخير يا {name} / مساء الخير يا {name} | same |
| `sa_greet_guest` | هلا والله يا ضيف | أهلًا بك |
| `sa_home_live_title` | حصة {subject} شغّالة الحين | حصة {subject} مباشرة الآن |
| `sa_home_live_squiggle_now` | شغّالة الحين | مباشرة الآن |
| `sa_home_sub_then` | بعدها {title}، {time} | يليها {title}، {time} |
| `sa_home_sub_then_exam` | بعدها {title}، يقفل {time} | يليها {title}، ويُغلق {time} |
| `sa_home_sub_next` | التالي: {title}، {time} | same |
| `sa_home_sub_next_exam` | التالي: {title}، يقفل {time} | التالي: {title}، ويُغلق {time} |
| `sa_home_exam_closes_in` | الاختبار يقفل بعد | يُغلق الاختبار بعد |
| `sa_home_next_in` | حصتك الجاية بعد | حصتك القادمة بعد |
| `sa_home_featured_title` / `_squiggle` | جاهز تكمّل {course}؟ / تكمّل | هل أنت مستعد لمتابعة {course}؟ / مستعد |
| `sa_home_free_title` / `_squiggle` | وش تبي تتعلّم اليوم؟ / اليوم | ماذا تودّ أن تتعلّم اليوم؟ / اليوم |
| `sa_home_guest_title` / `_squiggle` | وش ودّك تتعلّم اليوم؟ / تتعلّم | ماذا تودّ أن تتعلّم اليوم؟ / تتعلّم |
| `sa_stat_courses`, `sa_stat_today`, `sa_stat_progress` | دوراتي، حصص اليوم، تقدّمك | same |
| `sa_stat_streak` | أيام ورا بعض | أيام متتالية |
| `sa_stat_done` | دورات خلّصتها | دورات أتممتها |
| `sa_live_since` | مباشر، من {t} | مباشر منذ {t} |
| `sa_live_join_class` / `sa_live_join_meeting` | ادخل الحصة / ادخل الاجتماع | same |
| `home_live_with` | مع {name} | same |
| `sa_home_cont_card` | كمّل من وين وقفت | تابع من حيث توقفت |
| `sa_home_all_courses` | كل دوراتي | same |
| `sa_home_chip_progress` | {n}٪ تقدّمك | same |
| `sa_home_chip_streak` | {n} أيام ورا بعض | {n} أيام متتالية |
| `sa_home_chip_done` | خلّصت {n} | أتممت {n} |
| `home_needs_you` | يحتاج انتباهك | same (check the current value) |
| `sa_home_todo_start` / `_hand_in` / `_read` / `_open` | ابدأ / سلّم / اقرأ / افتح | same |
| `sa_home_todo_more` | و{n} غيرها تنتظرك | و{n} أخرى بانتظارك |
| `home_today`, `my_schedule`, `sd_h_library`, `sa_home_store` | اليوم، جدولي، مكتبتي، المتجر | same |
| `sa_home_tag_done` | خلصت | انتهت |
| `sa_home_tag_live` / `sa_home_tag_exam` | مباشر / اختبار | same |
| `sa_home_mode_online` / `_in_person` | عن بعد / حضوري | عن بُعد / حضوري |
| `sa_home_minutes` | {n} د | same |
| `sa_home_shelf_empty` | مكتبتك للحين فاضية | مكتبتك فارغة حتى الآن |
| `sa_home_shelf_browse` | تصفّح المتجر | same |
| `sa_guest_signin` | دخول | تسجيل الدخول |
| new `time_part_am` / `time_part_pm` | الصباح / المساء | same |
| shell: `home`, `my_courses`, `my_schedule`, the games group's label, `my_profile`, `student`, `shell_search_hint_student` | الرئيسية، دوراتي، جدولي، العب وتعلّم، حسابي، طالب، ابحث عن دورة أو معلم أو درس | same; the top bar's greeting above the title is "صباح الخير" / "مساء الخير" in both (NextBrain now shows "طاب يومك") |

Egyptian words found in the shared file today ("دلوقتي", "لسه", "مستنياك") are wrong for both products and are
replaced in both columns.

**The rest of the app, later**: a script `tool/i18n/dialect_audit.py` lists keys whose `ar` holds dialect markers
(وش، ودّك، تبي، الحين، كمّل، خلّص، ورا، لسه، دلوقتي، مستني، ليش، شلون، زين ...), grouped by key prefix. Per
group: rewrite the base to polished Arabic (haiku, reviewed by the lead), and S2's seed script keeps the old
wording in Alfaheem's override file at the next sync. English is not touched.

## 6. Risks, open questions, and what data hides

**Sections that depend on data** (the golden's fixture fills all of them; a real account may not):
- Live banner: only while a room I am invited to is live (and `live_sessions` is on). Without it the hero says
  the course to continue or the free-day line, and the first card rides up over the hero instead.
- Countdown: only when a class or exam starts within two days.
- Stats: each tile hides with its tab's kill switch (`student_tab_my_courses`, `_my_schedule`, `_analysis`); the
  flame tile needs `streak_days` in `/me/home`, otherwise it is "courses finished" with a trophy.
- Continue card: hidden with no course; a "browse courses" card takes its place (not in the design; restyle it
  as the kit's empty state).
- Needs attention: always drawn; empty shows the caught-up line. Today: always drawn; a free day is one line.
- Library: hidden when the store is off and there are no books; empty shelf with "تصفّح المتجر" otherwise. A
  book's percent may not be in the payload (bar at 0).
- Sidebar: the Home badge needs attention counts; the grade line needs a grade on the user.
- Cards the design does not show stay where they are with the new card style (nothing is deleted): inbox entry,
  champion line, journey card or invite, study prompt, application card, organization asks, ads slider,
  organization mix, the guest's course feeds, categories and teachers under the fold.

**Risks**
- A1 changes every page's hero and the sidebar in both products (gradient, no carve). Other screens are not
  verified in this wave; their goldens will move. `ALL_SCREENS.md` assumes exactly this.
- F3 changes the Arabic font app-wide. Naskh is narrower and lower than Plex: expect layout-test and golden
  churn outside the home. People with a saved font choice keep it.
- Contrast: the design puts white on `#F2545B` / `#FF7A59` (about 3:1) and the greeting on `#1979C1` (about
  3.5:1). Identity with the design means accepting these; they are recorded as exemptions.
- Blur on the top bars costs frames on low phones; fall back to the opaque colour if the perf test moves.
- Production keeps the old look until B1 is deployed in each product; a super admin who edited the palette keeps
  their own values and gets no gradient until they add the keys.
- The golden compares a browser's text rasteriser with Flutter's: glyph edges never match exactly. Acceptance is
  the probes and boxes of F2 plus a look by eye, not a pixel-equal image.
- The phone PNG does not show the bottom bar (the capture is a tall page); 1.10 comes from the CSS alone.

**Questions for the owner** (each has the default the plan uses)
- Q1 NextBrain digits: Arabic-Indic like the design (default), or Latin as today?
- Q2 NextBrain's values for the new keys (section 3): approve or adjust; in particular the active nav row
  becomes the design's glass tile, with orange kept for the icon, edge bar, squiggle and badges, instead of
  D-1935's solid orange row.
- Q3 Alfaheem's wordmark: the design writes "ALFaheem"; the product name everywhere is "Alfaheem" and the
  sidebar shows the admin-set name. Default: no code change; the owner sets the name in the admin page if wanted.
- Q4 The carve (D-1900) disappears on all pages under A1. Default: yes, as the design has none anywhere.
- Q5 The phone top bar loses the avatar button (the design allows two icons). Default: yes, once W2 confirms
  every menu entry is reachable from "حسابي".


## Review 1

Reviewer pass, 2026-12-05, on NextBrain `6c2a4296` and the Alfaheem sync worktree. Nothing implemented. Compared by
eye, by crops (Pillow) and with `ref_diff.py`. "Both" = fix in NextBrain shared code, it reaches Alfaheem by sync.

**Match estimate**: Alfaheem about 86 %, NextBrain about 87 % (same layout; no logo-disc issue; colours are its own).
Colour probes pass in Alfaheem (5 of 5). Structure, gradients, fonts, live banner, stat row and grid are right.
The gaps are vertical rhythm (line heights, card heads), a few wrong inks, mirrored details, Latin digits, filled
icons, and a fixture that is not deterministic.

**The tool under-reports.** `ref_diff.py` searches only +-10 px, so it locks onto a neighbouring edge. Real offsets,
measured by column scans (ref / golden, same in both apps):

| Edge | ref | golden | real diff | tool said |
|---|---|---|---|---|
| web continue card bottom | 683 | 705 | +22 | ok (685) |
| web library top | 701 | 723 | +22 | +4 |
| web needs card bottom | 722 | 730 | +8 | +8 |
| web today top | 740 | 748 | +8 | -10 |
| web countdown box | 149-210 (61 high) | 135-208 (73 high) | top -14, bottom -2 | "one image only" |
| web stat tiles | 230-310 (80) | 228-310 (82) | top -2 | -2 |
| web sidebar active row | 78-122 | 68-112 | -10 | not probed |
| web sidebar user card | 826-880 (54) | 821-880 (59) | +5 high | not probed |
| phone continue card bottom | 678 | 699 | +21 | -3 / ok |
| phone needs top | 696 | 714 | +18 | +4 |

### Fix list

Batch A: shell (sonnet). Files: `lib/design/app_shell.dart`, `lib/design/chrome_button.dart`,
`lib/design/home_kit.dart`, `lib/features/messaging/inbox/unified_inbox.dart`. Both apps.

1. **Latin digits in every count badge** (bell "2", inbox "7", "2 مطلوب منك · 5 غير مقروء · 2 قريب الموعد").
   `chromeBadgeText` (`chrome_button.dart:103`) and `_badgeText` (`app_shell.dart:274`) return `appDigits(...)`
   (covers their 6 call sites); `home_kit.dart:2137` and the two sibling lines of that summary, plus the row's
   count chip, and `unified_inbox.dart:1001` (+ its siblings): `replaceAll('{n}', appDigits('$n'))`.
2. **Sidebar head 10 px short** (rows start at 68, design 78). `_SideHead`: the Row gets `SizedBox(height: 38)`
   (the design's 34x38 logo box) and bottom padding 14; `_AppMark`: width 34, height 38, `BoxFit.contain`.
3. **Sidebar user card 59 high, design 54.** `_SidebarUser`: name 14/700 and second line 11.5 both with
   `height: 1.35`; card padding stays 10.
4. **Home row has no count** (design: coral "٣" at the row's end, tilted). The golden seed does not reach the
   sidebar: check `_SidebarTile` draws `ShellBadge` for `AttentionTabs.home` under a gradient kit; if the widget is
   right, it is fixture data (item 24).
5. **Top bar tools too tight**: centres at 52 / 104 / 152 / 200, design 49 / 105 / 161 / 217 (42 px buttons, gap
   14); search starts at 229, design 252. In `_TopBar` under a gradient kit: `SizedBox(width: 8)` between tools
   (48 px targets, so 8 + 6 = 14 visual), 14 visual between search and the first tool (replace `AppSpace.xxs`), and
   the avatar's 48 target overhangs the 28 inset by 3 (end padding 25) so the avatar disc sits at 28-70.
6. **Avatar initial is dark** (`#001440`), design white 16/700. `_ShellAvatar` (line ~1414): under a gradient kit
   the ink is `c.onHero`, size 16, w700.
7. **Count dot**: fill is `#CB474C` in Alfaheem, design `#F2545B`; no white ring. `ChromeIconButton` overlay
   (`chrome_button.dart:261-275`): gradient kit: fill `kit.live.color`, 2 px ring `c.cardBg` (on the phone bar the
   ring is the bar colour), min 18x18, text 10.5/700 `height: 1.1`, anchored top -3 / physical left -3.
8. **Search pill**: key cap is a pill, design radius 6 with padding 2 6, 11 px; hint and icon are `textMedium`,
   design `#8A97AE`. `_TopSearch`: gradient kit: cap `BorderRadius.circular(6)`, hint + icon `c.textLight`.
9. **Phone bar tools float in the middle** (bell at x=178, chat at 226; design chat 62-100, bell 14-52 from the
   left edge). Cause: `StudentHomeTopBar` gives the title `Expanded` and the tools `Flexible(flex: 3)`, so the
   title gets a quarter of the row. This widget is in `home_hero.dart`: fix is item 16 (batch B).

Batch B: hero, continue card, tokens (sonnet). Files: `lib/design/stu_home_tokens.dart`,
`lib/features/home/student/home_hero.dart`, `lib/design/app_hero.dart`, `lib/design/motion/motion_drift.dart`,
`lib/design/motion/motion_ink.dart`, `lib/design/app_progress.dart`, `lib/design/motion/motion_live.dart`. Both apps.

10. **Line heights missing: the root cause of most offsets.** Naskh's natural line is about 1.7; the design sets
    1.3 / 1.45. In `StuHomeType` give every role a height: `countFigure` 1.3, `countUnit` 1.3 (box becomes 61,
    fixes countdown top), `statFigure` 1.3 and `statLabel` 1.3 and delete `StuHome.statFigureLine` (tile becomes
    80), `todoTitle` 1.45 (row 64 -> 61, fixes needs card +8 and today top), `agendaTime` 1.3, `agendaTitle` 1.45,
    `link` 1.4, `tileNext` 1.45, `liveSub` 1.45, `navRow` 1.3, `tag` 1.1, `verb` 1.3, `ringLabel` 1.0,
    `countLabel` 1.3, `spine` 1.2. Batch C relies on these values and edits no token.
11. **Greeting is white, design `#FFD9A8`** (NextBrain: its `warmOnDark`). `AppHero.kickerInk`
    (`app_hero.dart:304`) falls back to `onHero` when the gold fails 4.5:1. Under a gradient kit return
    `kit.warmOnDark` always (20 px display line; record the exemption in the decision entry).
12. **Hero shapes rest at t = 0; the PNG is the frame at about 3.5 s** (this is the "+" vs "x"). Keep no loop, but
    rest at that frame in `motion_drift.dart`: `pa = .72` (circle +16, -13), `pb = .46` (square; note the sign of
    the square's translate must be +22 * pb, -18 * pb: CSS `reverse` reverses time, not direction), `pc = pi / 4`
    (the plus becomes the x). Named constants `_restA`, `_restB`, `_restC` used when `!moving`.
13. **Continue card title and tile titles are muted grey** (`#4A5878`, design `#0E2350`).
    `StudentContinueCard` head and `_CourseTile` title: `.copyWith(color: c.textDark)`.
14. **Card head with a link is 48 high, design 25** (continue card +22; also library and today, batch C). The link
    is a `TextButton` with a 48 minimum and default padding (its text sits 16 in from the card's edge, design 0).
    Keep the 48 target, remove it from the rhythm: link `padding: EdgeInsets.zero`, `alignment:
    AlignmentDirectional.centerEnd`; the card gets `padding: fromLTRB(pad, pad - 11.5, pad, pad)` and the gap
    under the head is `cardInnerGap - 11.5` (two new tokens: `headSlack = 11.5`). Do not use OverflowBox (a tap
    outside the parent's box is not hit-tested).
15. **Ring**: (a) drawn 52 across, design 48.5 (SVG r = 18 of 44); (b) the arc runs anticlockwise in RTL, the
    design is clockwise in both directions; (c) the label reads "38%"-order (sign on the right), design has the
    sign on the left in Arabic. `AppInkRing` painter (`motion_ink.dart:165`): optional `radiusFactor` (18 / 44)
    so `r = size * 18 / 44`, stroke `5 * size / 44`; new `mirror` flag, `_CourseTile` passes `mirror: false`;
    `AppProgressRing` (`app_progress.dart:70`): `textDirection` = the ambient one when `AppDigits` is
    Arabic-Indic. New tokens `ringRadius = 18`.
16. **Next-lesson triangle points right in RTL**, design points to the end (left), sharp not rounded.
    `_CourseTile`: replace `Icons.play_arrow_rounded` with the kit play path (`M8 5v14l11-7z`) flipped under RTL
    (`Transform.flip(flipX: rtl)`). **Phone tile gradient is mirrored**: tint on the ring side, design tint on the
    glyph side (CSS angles are physical): always `begin: Alignment(-1, -.36), end: Alignment(1, .36)`, drop the
    `rtl` switch. **Phone bar** (item 9): tools become a non-flex `ConstrainedBox(maxWidth: 60 % of the row)`,
    the title stays `Expanded`.
17. **Live button halo not drawn at rest**; the PNG shows it (ring at about 46 % of its run: scale 1.16, opacity
    .3). `AppBreathe` (`motion_live.dart`): the rest pose draws ring A at that frame. Low priority.
18. **Hero text block**: headline 2 px low, block bottom 2 px high. Re-measure after 10; if it remains, trim the
    kicker's natural-height box by 2 in `AppHero._naturalHeight` and check `heroSub` is 15.5 x 1.7.

Batch C: side cards and the bookcase (opus). File: `lib/features/home/student/home_sections.dart`. Both apps.

19. **Latin digits**: line 168 `_Tag(label: appDigits('$count'))`; line 185 `appDigits('$rest')`.
20. **Heads of "اليوم" and "مكتبتي"**: same fix as 14 in `_Head` / `_Link` (uses B's `headSlack` token; until B
    lands write the same number as a local const and swap after merge).
21. **Bookcase (owner-approved deviation, judged for quality).** Good: frame, grain, two shelves, legs. Not yet
    premium:
    - web: the case is 478 wide, centred in a 646 slot with empty margins, and each shelf is 55 % empty. Span
      the card's width; place books from the start; close each row with a small wood bookend and let the last
      book lean 7 degrees on it, so the empty part reads as intended;
    - flat: add inner side-wall shade (8 px gradient inside each post), a contact shadow under every book
      (`0 2 3` brown 25 %), a soft ground shadow ellipse under the legs, a 2 px lighter cap on each spine and the
      design's 3 px end strip (black 12 %);
    - post edges are wavy at 1x and read as blur: keep the grain inside, make the outer edge straight;
    - spine inks are mixed (dark on coral / teal / yellow, white on the rest) and progress bars are black on
      three spines: one rule, the design's: title `subject.fg`, bar track white 40 % and fill white always;
    - a library of 1-3 or 20+ books is undefined: state the rule (min one shelf filled, "+N" spine at the end).
22. **Agenda and todo rows** need nothing but item 10's heights; re-measure rows at 61 / 59 after B.

Batch D: fixture, tool, Alfaheem identity, strings (haiku for strings, sonnet for the rest). Files:
`test/visual/redesign/sa/stu_home_full_golden_test.dart`, `tool/redesign/ref_diff.py`,
`assets/translation.json` (NextBrain), Alfaheem `sync/` only. Data gaps, not UI bugs, unless marked.

23. **Fixture is not deterministic** (data gap): the two apps show different clocks ("٩:١٤" vs "٨:٤٦", seconds 35
    vs 34, agenda "٤:١٥" vs "٣:٤٦"). Pin `AppTime.nowOverride = () => DateTime.utc(2026, 11, 25, 16, 42, 20)`
    (19:42:20 Riyadh) and derive the payload from it: physics 16:00, maths 19:30, exam closes 21:00, so the page
    reads "٤:٠٠", "٧:٣٠", "٩:٠٠ / المساء", "يقفل ٩ المساء", 01:17:40. `homeNow()` (`home_kit.dart:86`, batch A)
    must read `AppTime.now()`. The design's "صباح الخير" contradicts its own 7:42 pm: keep the greeting pinned to
    morning with a test-only hour override, or accept "مساء الخير" (owner's call; default: pin).
24. **Fixture counts** (data gap): "حصص اليوم" 3 -> 2; chat unread 2 (dot on chat, web and phone); bell 5 (the
    golden shows 2); Home attention 3 on the sidebar and bottom bar.
25. **`ref_diff.py`**: default `--window` 30; print "at window limit" when the best edge is at the limit; add
    anchors: sidebar active row 78-122, user card 826-880, countdown as two hlines, phone continue bottom 678.
26. **Alfaheem only**: the logo sits on a white disc (sidebar and phone bar); design is the bare colour logo.
    `assets/images/logo_mark_on_dark.png` via `sync/gen_brand_assets.py` (task I1's last bullet, not done).
    Wordmark "Alfaheem" vs "ALFaheem" stays Q3 (admin-set name).
27. **NextBrain wording** (haiku, lead reviews): "اطّلع على كورسات مؤسستك" -> "دورات"; fixture meta "يقفل الليلة
    ٩ المساء" is server text in Saudi wording: NextBrain's fixture should say "يُغلق الليلة ٩ مساءً". The rest of
    the NextBrain strings on the screen read as clean فصحى.
28. **Goldens are from mixed commits** (NextBrain's tall phone shows line icons, its other three and all of
    Alfaheem's show filled ones). After A-D and W7: re-render all four in both apps from one commit.

Not in a batch: **W7 line icons** is still the largest visible gap (sidebar, top bar, stat tiles, todo glyphs,
bottom bar): run it after A-C merge, since it touches their files.

### Order

A, B, C, D run in parallel (disjoint files; C's one shared number is noted in 20). Then the lead merges, runs W7,
syncs Alfaheem, re-renders, and runs `ref_diff.py --window 30` on both. Expected after this round: about 96 %,
the rest being glyph rasterisation and the approved bookcase.
