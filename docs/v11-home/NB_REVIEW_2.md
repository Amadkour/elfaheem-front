# NextBrain vs the reference design: Review 2 and fix plan

Design lead review, 2026-12-06, after the owner called the deployed result "very, very bad".
Scope: the whole app, not only the student home. This file reprioritises `ALL_SCREENS.md` (waves 1–8); it does not
replace its tables. Task ids such as K1, S2, B1 are that file's; ids starting with `R2-` are new here.

## 0. What was looked at, and what was not

| Source | How | Where the evidence is |
|---|---|---|
| Live production, signed out | Playwright (Chromium) on `https://nextbrain.site/app/`, 1360×900 and 390×844: login, register, guest home, guest "my courses" | `screenshots/review2/live/*.png` (git-ignored folder; scripts `shot.py`, `guest.py` beside them) |
| Live production theme and identity | `GET /api/api/v1/theme/web`, `GET /api/api/v1/app-content/identity` | quoted in §1.1 and §1.4 |
| Current code, fake data | 132 golden scenes re-rendered from this worktree today (auth, discover, account, subject, schedule, exams, teacher home / courses, parent today, admin home, super home, admin students, role shells), paired with their refs. The tree was restored afterwards: no golden is changed | `screenshots/review2/pairs/p_*.png` (ref on the left, NextBrain on the right) |
| Student home | the committed goldens `stu_home_full_{1360,390}_ar.png` vs `ref/student/001_*` | `test/visual/redesign/sa/goldens/` |

Not done, say so to the owner:
- **No signed-in real-data session.** Docker Desktop was not running, so the local stack could not start, and there
  are no production credentials. Everything behind login was judged on goldens (fake data). The guest pages show how
  much real data changes the picture (§1.5), so a signed-in pass is a gate before the next deploy (task R2-X).
- **Dark mode was not looked at.** Almost no redesign golden has a dark scene. Dark values are given in §2 by rule,
  and task X2 must render them before they ship.
- `stu_my_courses_*` and `stu_games_*` goldens on disk are stale (flat hero, old sidebar); they were not re-rendered.
  Their layout findings come from `ALL_SCREENS.md`.

**The short verdict**: the student home itself is close to the design. The product looks bad because (a) production
runs two colour systems at once, (b) the petrol / orange mapping removed the design's light and replaced its
functional colours with browns, (c) only one screen got the v11 treatment, and (d) real data and real text expose
empty heroes, legacy cards and a mix of three Arabic registers.

## 1. Top 10 problems, by visual impact

### 1.1 Production draws two palettes at once: the old green theme under the petrol kit
The live theme response still carries the old preset in every legacy colour: `primary #0F7B5F` (green),
`accent2 #D46A4C` (terracotta), `background #F1F4F0`, `divider #E4EBE5`, `input_bg #F5F8F5`, `success #43B85A`,
`updated_at 2026-11-13`. Only the nested `colors.kit` block is petrol. `colors.primary` / `c.primary` is read in
**1,966 places** in `lib/`; the kit in 199 files. So on the live site the same page has petrol heroes and buttons,
green links ("نسيتها؟", "مشاهدة الكل", "تصفية"), a grey-green page, green-grey inputs and a green check mark.
Goldens never show this: they use the built-in defaults, which are petrol.
Evidence: `screenshots/review2/live/start_web.png`, `guest_web.png`.

### 1.2 The petrol mapping has no light in it: heroes and the sidebar read as murky dark green
The design's hero is `radial(acc #1979C1 → #093F81 → #001440)`: a bright corner (L 43 %), a saturated middle, a deep
end, plus a vivid cyan circle `#07B8EE`. NextBrain mapped these to `#13707E → #0A4652 → #052A33` and `#5FB3C0`: the
start is only one step lighter than the middle (L 28 % vs 18 %) and the "cyan" is grey. The result is a dark slab
with no glow; on the login panel and the guest hero it is nearly black-green. Page, line and tint (`#F4F8F8`,
`#DDE8EA`) are grey where the design's are clean and cool.
Evidence: `pairs/p_login.png`, `live/guest_web.png`, `stu_home_full_1360_ar.png` vs `ref/student/001_StuHome_screen-home.web.png`.

### 1.3 Functional colours were re-tinted with the brand and went brown
- Live banner: design crimson → coral → apricot; NextBrain `#9A3A0F → #C94F14 → #E8641A` (rust). Next to petrol it
  looks dirty, and "live" no longer differs from a brand button.
- Area heroes: every non-brand `hero_mid` is the accent mixed 30 % with petrol ink: learn `#855020`, store and money
  `#6D5C23`, super `#855020`, nahw `#396027`. The subject page hero is orange fading to olive-black; the super admin
  home is brown from edge to edge. The design uses its own second stop per area (`--hero-b`, e.g. plum `#7A2E5E`).
- Role heroes: the design is brand navy with the role accent only as the corner light. NextBrain's teacher hero is
  purple end to end beside a teal sidebar; the parent hero is a blue (`#2F6FD0`) that belongs to neither palette.
Evidence: `pairs/p_subject.png`, `pairs/p_sup.png`, `pairs/p_tea.png`, `pairs/p_pa.png`.

### 1.4 Wrong logo, wrong name, and the phone login header collides
Production identity is the old one: name "مركز NEXTBRAIN", tagline "تعلّم بلا حدود", and an infinity mark in a white
box (server `app-content/identity`), not the petrol / orange "nb" mark and "NextBrain". The guest sidebar shows the
right mark with the wrong name. On a 390 px phone the name runs under the language chip and the hero cross shape.
Evidence: `live/start_phone.png`, `live/start_web.png`, `live/guest_web.png`.

### 1.5 Real data: the guest home is an empty hero, a strip above the shell, and legacy cards
Live guest home vs `ref/student/026_Stu1Public_screen-guesthome.web.png`:
- a grey "أنت تتصفح كضيف" strip with its own orange button sits **above** the shell, so there are two top bars;
- the hero has a greeting and 110 px of nothing (no book trio, no "create your account" banner under it);
- subjects are large solid-colour slabs (two identical blues, one grey, one orphan on a second row) instead of the
  design's six tint tiles with a 40 px icon box;
- below, the old photo course cards, a green "مشاهدة الكل" and a green filter button on a dotted grey-green page;
- the sidebar has no guest locks and no user card, and shows a stray collapse button.
Evidence: `live/guest_web.png`, `live/guest_web_2.png`, `live/guest_nav1.png`.

### 1.6 One screen is new, the rest is the previous style
Wave 0 changed the student home and the shell. Everything else still has: flat petrol buttons (design: 3-stop
gradient, coloured shadow), grey filled inputs (design: white, 1.5 px edge), bordered cards on a dotted page (design:
plain page, shadow only), inner pages with their own coloured title band and back arrow under the top bar
(`pairs/p_stu.png`: admin students), the old table and bulk bar, Material filled icons in the teacher / parent /
admin sidebars and top bars where the student shell has the design's line icons.
Evidence: `pairs/p_stu.png`, `pairs/p_tea.png`, `pairs/p_login.png`, `pairs/p_nb2.png`.

### 1.7 Three Arabic registers in one product
`assets/translation.json` (10,583 keys) has about 630 Arabic values with Saudi words ("الحين" 52, "وش" 26,
"شغّالة" 12, "جوال" 21, "هلا بعودتك", "حيّاك الله") **and** Egyptian colloquial ("دلوقتي" 30, "لسه" 26, "عشان" 20,
"مفيش حاجة مستنية قرارك دلوقتي", "كده بيشوفها الطالب", "ريم عامل إيه؟"), plus about 160 such literals in `.dart`
files. The login float card says "مباشر دولقتي" (also misspelt). NextBrain's rule is polished, polite فصحى.
Evidence: `live/start_web.png`, `pairs/p_sup.png`, `pairs/p_pa.png`, `pairs/p_stu.png`.

### 1.8 Two digit systems on the same screen
The top bar date is "٦ ديسمبر" while the login floats say "5 أيام" and "90%"; admin heroes show "٢٤٬٨١٠ طلاب،
8,430 منهم"; hero stat tiles mix "٣١٨" with "25K" and "184". Numbers built with string interpolation or literals
skip `AppDigits`. Evidence: `pairs/p_adm.png`, `pairs/p_stu.png`, `live/start_web.png`.

### 1.9 The subject (course) page is far from the design
Design: top bar with the subject name, a tilted 3D spiral notebook with the brand mark, coral → plum hero, a live
card with a gradient button. NextBrain: no top bar, a flat upright rectangle twice the size with no depth, the muddy
hero of 1.3, a flat orange bar as the live button. This is the page a student lives in. Evidence: `pairs/p_subject.png`.

### 1.10 Screens whose layout is still a different design
Games hub (design: mascot hero, continue card, champions band, three tiles; today: the map adventure,
`pairs/p_nb3.png`), login card (extra rows, not centred, no Apple / parent-code block decisions made), schedule
(home petrol hero instead of the schedule area colour, a "عرض" filter card where the design has invitations),
admin lists. These are `ALL_SCREENS.md` S8, S1, S12, A2; they stay there but move up (§3).

## 2. Colour decision: the NextBrain role mapping

Principles:
1. **Brand roles** (navy, blue, cyan, apricot of the design) map to petrol and orange, keeping the design's
   *lightness relations*: a bright corner, a saturated middle, a deep end, one vivid cool accent, one warm accent.
2. **Functional colours are not brand**: live, ok, warn, error, the six student accents, subject colours and the
   non-brand area gradients keep the design's relations. They are the same in any product built on this kit, the
   way `sun / mint / grape / pink / lime / sky` already are. Live gets NextBrain's own coral, shifted toward orange
   at its end so it sits beside the brand without being mistaken for a brand button.
3. **Orange is rationed**: the one "forward" button of a screen, the selected-nav edge bar, the hero kicker and
   squiggle, the avatar fallback. Never live, never tags, never whole heroes outside the learn area.
4. Role heroes (teacher, parent, admin, super) are the **brand field** with the role accent as the corner light,
   exactly like the design's base `.k-hero`; the role accent also colours that role's buttons, chips and nav mark.

Values. "Now" is `tool/redesign/kit_palette.json` today. Dark values marked "rule" are derived by the existing
functions in `kit_palette.py` from the new light value; check them in task X2.

### 2.1 Brand

| Design role (Alfaheem value) | Key | Now | New light | New dark |
|---|---|---|---|---|
| Hero / sidebar bright corner (`#1979C1`) | `brand.field_a`, `areas.home.hero_a`, `roles.admin.hero_a` | `#13707E` | **`#0F8799`** | `hero_dark_a` `#0D6573` |
| Hero / sidebar middle (`#093F81`, `#00205E`) | `brand.field_mid`, `areas.home.hero_mid` | `#0A4652` | **`#0B5460`** | `hero_dark_mid` `#083A43` (keep) |
| Deep end (`#001440`) | `brand.deep` | `#052A33` | keep | `deep_dark` `#042228` (keep) |
| Ink: titles on white, agenda time, chip-on (`#00205E`) | `brand.ink`, `partner` | `#0A4652` | keep | `partner_ink_dark` keep |
| Primary action colour (`#1979C1` as `--k-acc`) | `brand.primary`, `primary_ink` | `#0E5E6B` | keep | `primary_ink_dark` `#5FB3C0` → **`#64CDD8`** |
| Vivid cool accent: hero circle, active nav icon, edge bar top, button light stop (`#07B8EE`) | `brand.deco_a` | `#5FB3C0` | **`#25D1E4`** | same |
| Brand tint / its ink (`#E2EFFA` / `#135F9A`) | `brand.primary_tint`, `areas.home.tint`, `areas.me.tint`, `roles.admin.tint` | `#DDE8EA` | **`#DDF1F4`** | `primary_tint_dark` `#0F2D32` (keep) |
| Page (`#F3F8FD`) | `brand.page` | `#F4F8F8` | **`#F3F8FA`** | theme dark background (unchanged) |
| Line (`#E2EAF4`) | `brand.line` | `#DDE8EA` | **`#DDEBEE`** | theme dark divider |
| Well / track / field edge | `brand.well`, `track`, `field_edge` | `#F9FBFB`, `#E7EFF0`, `#CADCDE` | `#F8FBFC`, `#E6F0F2`, `#C6DDE1` | theme dark surfaces |
| Text / muted (`#0E2350` / `#4A5878`) | `brand.text`, `muted` | `#0D2328`, `#4F6468` | keep | theme dark text |
| Phone top bar (`#001A4E`) | `brand.top_bar` | `#0A4652` | keep | keep |
| Warm accent (`#FF9F5A`) | `brand.warm`, `deco_b`, `nav_hover`, `glow_b` | `#FF8A2B` | keep | keep |
| Kicker on a hero (`#FFD9A8`) | `brand.warm_on_dark` | `#FFBD7A` | keep | keep |
| Primary button, 3 stops a → b → a (`#1979C1 → #07B8EE`) | `areas.home.btn_a / btn_b`, same for `me`, `roles.admin` | `#0E5E6B → #0A4652` (reads flat and dark) | **`#0E6C7A → #1294A5`**, text `#FFFFFF`, shadow `#1294A5` at 45 % | same |
| Forward ("hot") button (`#FF8A4C → #F2545B`, white text) | `brand.hot_a / hot_b / hot_fg`, `cta`, `cta_hover`, `cta_fg` | `#FFA45A / #FF8A2B / #052A33` (drawn flat: `hotButton` uses `hot_b` twice) | **`#FF9F45 → #F26A1B`**, text stays `#052A33` (white fails AA on orange: 2.0–3.1; deep petrol is 7.4–4.9), shadow `#F26A1B` at 45 %. `cta` `#FF8A2B`, `cta_hover` `#FF9F45` | same |
| Avatar fallback (`#FFB37A → #F2545B`) | `brand.avatar_a` → `hot_b` | `#FFA45A → #FF8A2B` | `#FFB067 → #F26A1B` | same |
| Selected nav (glass tile + edge bar) | `brand.nav_sel`, `nav_sel_fg` | `#FFAC68`, `#052A33` | keep (the home golden already matches the design here) | keep |
| Wood (shelf) | `brand.wood_*` | design values | keep | keep |

### 2.2 Status (functional: no longer derived from the brand orange)

| Design role | Key | Now | New light | New dark |
|---|---|---|---|---|
| Live banner gradient (`#C81E4A, #F2545B, #FF7A59`) | `status.live_a / live_b / live_c` | `#9A3A0F, #C94F14, #E8641A` | **`#C9283E, #F0524A, #FF8A4C`** (white text; the title sits on the `live_a`–`live_b` half, 5.4–3.5) | same |
| Live dot, badge, count (`#F2545B`) | `status.live` | `#C94F14` | **`#F0524A`** | same |
| Live solid fill (button "enter", go-live) | `status.live_fill` | `#C74E14` | **`#E5443C`** | same |
| Live tag tint / ink (`#FFE3E0 / #B23A2E`) | `status.live_tint`, `live_ink` | `#F7E6DE`, `#B14612` | **`#FFE3E0`, `#B23A2E`** (4.9 : 1) | `live_tint_dark` `#3A1F1E`, `live_ink_dark` `#FF8F86` |
| Error | `status.error*` | `#C2410C` family | keep (design value) | keep |
| ok / warn / lock | `status.ok*`, `warn*`, `lock*` | design values | keep | keep |

`ThemeConfigProvider.liveBase` (D-1910 QA: "everything live is the kit's live orange") keeps reading
`status.live_fill`; only the value changes. Write the reversal as a new decision in `docs/DECISIONS.md`.

### 2.3 Areas (student)

`a`, `b`, `tint`, `ink`, `*_dark` stay unless listed. The fix is `hero_a`, `hero_mid`, a new optional `hero_end`,
and the button stops. Non-brand areas take the design's own second stop instead of a petrol mix.

| Area | `hero_a` now → new | `hero_mid` now → new | `hero_end` (new key) | `btn_a → btn_b`, `btn_fg` new |
|---|---|---|---|---|
| home | `#0E5E6B` → `#0F8799` | `#0A4652` → `#0B5460` | `brand.deep` | `#0E6C7A → #1294A5`, `#FFFFFF` |
| me | `#0E5E6B` → `#2A86B8` | `#0A4652` → `#12466E` | `brand.deep` | as home (`b` stays grape `#7A4DF0` for the avatar ring) |
| learn | `#FF8A2B` keep | `#855020` → **`#7A2E5E`** | `#2A1026` | `#FF9F45 → #F26A1B`, `#052A33` (the hot button) |
| exam | `#7A4DF0` keep | `#4F45AF` → `#2B3091` | `#10143F` | `#7A4DF0 → #0F8799`, `#FFFFFF` |
| games | `#7A4DF0` → `#8E4DF0` | `#4F45AF` → `#3A1F8F` | `#160B3D` | `#7A4DF0 → #E8478C`, `#FFFFFF` |
| store | `#FFC53D` → `#FF9F5A` | `#6D5C23` → **`#8C2F5A`** | `#2E0F22` | `#FFC53D → #FF9F45`, `#052A33` |
| quran | `#19C29B` keep | `#0D6357` → `#0A5C6E` | `brand.deep` | `#0F8F78 → #0F6E6D`, `#FFFFFF` |
| nahw | `#9BD728` → `#8BCB1E` | `#396027` → `#1F6B55` | `#0A2A22` | `#9BD728 → #19C29B`, `#052A33` |
| sched | `#3DA5FF` keep | `#1E5C87` → `#154F96` | `#081F40` | `#2A8EF0 → #25D1E4`, `#FFFFFF` |
| chat | `#FF5FA2` keep | `#764061` → `#6A2E7E` | `#250F2E` | `#E8478C → #FF7A59`, `#FFFFFF` |
| money | `#FFC53D` → `#FFB020` | `#6D5C23` → **`#A0442A`** | `#34150C` | `#FFC53D → #19C29B`, `#052A33` |

`hero_end` rule when the key is absent: `brand.deep`. In dark mode a non-brand area keeps the same three stops (they
are already dark at the end); brand areas use `hero_dark_a / hero_dark_mid / deep_dark` as today.

### 2.4 Roles

Hero for every role = `[hero_a, brand.field_mid, brand.deep]` at stops `0, .48, 1` (the design's base `.k-hero`),
so the hero and the sidebar end in the same petrol.

| Role | `a` / `b` now → new | `hero_a` new | `hero_mid` new | Buttons new | Tint / ink |
|---|---|---|---|---|---|
| teacher | `#5F3DC4 / #8B6CF0` keep | `#5F3DC4` | `#4640A2` → **`brand.field_mid`** | `#5F3DC4 → #8B6CF0`, white | keep |
| parent | `#2F6FD0 / #3DA5FF` → **`#0B8FB8 / #2FB5A8`** (the design's parent pair) | `#0B8FB8` | `#205998` → `brand.field_mid` | `#0B7FA3 → #2FB5A8`, white | tint `#DDF1F6`, ink `#0A6E8E`; dark `#0F2E38` / `#5FC3DE` |
| admin | `#0E5E6B / #FF8A2B` keep | `#0F8799` | `brand.field_mid` | as home | as brand |
| super | `#B1601E / #FF8A2B` → **`#B7791F / #F6C453`** (gold, for the role chip, kicker and buttons only) | **`#0F8799`** (brand: gold as a hero start turns olive against petrol) | `brand.field_mid` | `#B7791F → #F6C453`, `#052A33` | tint `#F3EADB`, ink `#7A4F10`; dark `#34291A` / `#E0B25C` |

### 2.5 Unchanged
The six accents, all subject colours and book colours, wood, ok / warn / lock / error: as in the design, as today.

### 2.6 Where the values live (all four must change together)
1. `tool/redesign/kit_palette.py`: the seeds and rules (`FIXED_BRAND`, `hero_mid_of`, the status block, the role
   table). Change the rules so the table above is the output; `--check` must pass; `--json` rewrites
   `kit_palette.json`.
2. `lib/config/theme/kit_palette_defaults.dart` (+ `kit_palette.dart` for the new `hero_end` key and the role stops).
3. Back: `features/platform/theme_kit_defaults.py` and `theme_presets.py` (`kit_default`), in `back/_wt/v11-kit`.
4. **The production theme row**: a data migration that writes the `kit_default` preset into the active theme for
   `web`, `android`, `ios`, legacy colours included (§1.1). Without this step production keeps today's colours.

## 3. Task list

Rules for every task: read the worktree `CLAUDE.md`; tokens and roles only, no hex in widgets; no `dart format`;
both `ar` and `en` for a new key; NextBrain Arabic is polite فصحى; never an Alfaheem name, logo, colour or config.
Verify = re-render the named golden with `--update-goldens`, pair it with the ref
(`py -3.12 screenshots/review2/pair.py <out.png> 620 <ref> <golden>`, or `tool/redesign/ref_diff.py <golden> <ref>`),
then the analyzer on the touched paths and the tests named in the row. Agents run only their own tests.

Colour-exact comparison against a ref PNG is not possible in NextBrain (the ref is another identity): acceptance on
colour is "the role in §2, and the same light / dark relation as the ref"; acceptance on layout, sizes, type and
shapes is the ref itself.

### Phase 0: stop the bleeding (5 owners in parallel, disjoint files)

| Task | Owner | Files (only these) | Exact change | Acceptance | Test |
|---|---|---|---|---|---|
| **R2-A1** palette | A (opus) | `tool/redesign/kit_palette.py`, `kit_palette.json`, `lib/config/theme/kit_palette_defaults.dart`, `kit_palette.dart` | §2.1–§2.4. Add optional `hero_end` per set and role stops `0/.48/1`; role `hero_mid` = `field_mid`; status block no longer derived from `GOLD`; `hotButton` draws `hot_a → hot_b → hot_a`. New decision numbers for: live coral (reverses the D-1910 QA line), gradient heroes (already reversed D-1920), hot button gradient | `stu_home_full_1360_ar.png` vs `ref/student/001_*.web.png`: bright corner, petrol middle, coral banner. `p_tea`, `p_pa`, `p_sup` re-paired: hero ends in the sidebar's petrol, no brown | `py -3.12 tool/redesign/kit_palette.py --check`; `flutter test test/visual/redesign/kit_hero_golden_test.dart test/visual/redesign/sa/stu_home_full_golden_test.dart test/visual/redesign/shell_roles_golden_test.dart --update-goldens`; `flutter test test/ui/a11y_guidelines_test.dart` |
| **R2-A2** one palette | A, after A1 | `lib/config/theme/theme_config_provider.dart`, `theme_config_model.dart`, `app_theme.dart`; `lib/design/app_canvas.dart` | When the theme has a `kit`, the legacy roles are **derived from it**, never read from the legacy keys: `primary` = `brand.primary`, `primaryDark` = `ink`, `primaryLight` = `field_a`, `textAction` = `primary_ink`, `background` = `page`, `divider` = `line`, `inputBg` = `well`, `accent2` = `warm`, `success` = `status.ok`, `danger` = `status.error`, `warning` = `status.warn`, gradients from the same. `AppCanvas`: no dot lattice when `kit.gradient` (the design's page is plain) | A unit test feeding today's production theme JSON (save it as `test/fixtures/payloads/theme_web_prod_2026_12_06.json`) gets `colors.primary == #0E5E6B` and `background == #F3F8FA` | new `test/ui/theme_kit_wins_test.dart`; `flutter test test/ui/` on theme tests; `flutter test test/visual/app_canvas_golden_test.dart --update-goldens` |
| **R2-A3** server palette + identity | B (sonnet, back repo `back/_wt/v11-kit`) | `features/platform/theme_kit_defaults.py`, `theme_presets.py`, a new Alembic data revision; `FLUTTER_API_CHANGES.md` | Copy §2 into the kit defaults; the revision sets every platform's active theme to `kit_default` (legacy colours too) and, only where the identity row still equals the old seed ("مركز NEXTBRAIN" / "NEXTBRAIN Center"), sets the name to "NextBrain" (the Arabic name is the owner's call, Q1) and clears `logo_url` so the app's built-in "nb" mark shows | `GET /api/v1/theme/web` in the e2e run returns `primary #0E5E6B`; identity returns the new name | back: the theme and app-content tests only (`PYTHONUTF8=1`, SQLite `DATABASE_URL`) |
| **R2-G** strings and digits | C (sonnet, then a haiku pass per 1,500 keys) | `assets/translation.json`, `lib/core/app_digits.dart`, `lib/core/plural.dart`; writes `docs/v11-home/strings/literals.md` | (1) Rewrite every Arabic value that is Saudi or Egyptian colloquial into polite فصحى; start from the word list in §1.7 and extend it. Examples: "هلا بعودتك" → "مرحبًا بعودتك"; "حيّاك الله" → "أهلًا بك"; "ادخل" (login button) → "تسجيل الدخول"; "كمّل كضيف" → "المتابعة كضيف"; "نسيتها؟" → "نسيت كلمة المرور؟"; "مباشر دولقتي / الحين" → "مباشر الآن"; "أيام ورا بعض" → "أيام متتالية"; "كمّل وخد نجمة" → "واصل واحصل على نجمة"; "وش تبي تتعلّم اليوم؟" → "ماذا تودّ أن تتعلّم اليوم؟"; "مفيش حاجة مستنية قرارك دلوقتي" → "لا شيء ينتظر قرارك الآن"; "لسه مفيش دروس" → "لا توجد دروس بعد"; "جوال" → "هاتف". (2) List every colloquial literal in `.dart` with file and line in `literals.md`; screen owners fix their own folders. (3) `AppDigits`: one helper that every count, percent, price and compact number ("25K") goes through; list call sites that bypass it in `literals.md` | grep of the word list over `translation.json` returns 0; `live/start_web.png` strings all in the new register after rebuild | `flutter test test/ui/` string and plural tests; a new `test/ui/dialect_words_test.dart` that fails on the word list (keeps it from coming back) |
| **K1–K4** controls (from `ALL_SCREENS.md` §2) | D (sonnet) | as listed there: `app_buttons.dart`, `chrome_button.dart`, `app_back_button.dart`, `app_tabs.dart`, `app_chips.dart`, `app_badges.dart`, `app_tiles.dart`, `app_kpi.dart`, `app_progress.dart`, `app_inputs.dart`, `app_search_field.dart`, `app_switch.dart` | as listed there. Add: inputs are **white** with a 1.5 px `fieldEdge`, focus = `primary` edge + 3 px `primary_tint` ring (ref login 008); primary button = 3-stop gradient of §2.1 | crops of `ref/student/008_*` (field, button), `ref/student/068_*` (tags, chips), `ref/super/001_*` (tiles) | the wave-1 verify line of `ALL_SCREENS.md` §2 |
| **K5–K8 + shell icons** | E (sonnet; opus for K8) | as listed there (`app_side_sheet.dart`, `app_overlays.dart`, `app_states.dart`, `app_live.dart`, `app_data_table.dart`, `master_detail/*`, `admin_list.dart`, `admin_bulk.dart`, `admin_filters.dart`, `app_page_header.dart`, `app_fold_head.dart`, `app_header.dart`) + `lib/design/app_shell.dart`, `app_shell_nav.dart`, `kit_line_icons.dart` and the four `*_dashboard_screen.dart` item lists | as listed there. Add: every role's sidebar, rail, phone bar and top-bar tools use `KitLineIcon` (today only the student's do); the guest shell shows the lock on gated tabs, the "ضيف" chip and the guest user card (ref 026), and loses the collapse button | `ref/teacher/001_*`, `ref/parent/001_*`, `ref/admin/005_*` (table, bulk bar, no title band), `ref/student/026_*` (guest sidebar) | `flutter test test/visual/redesign/kit_shell_golden_test.dart test/visual/redesign/shell_roles_golden_test.dart --update-goldens`; `flutter test test/ui/rtl_icons_test.dart test/org/` shell tests |

K9 (role kits) and K10 (pairing tool: `screenshots/review2/pair.py` can be moved to `tool/redesign/pair.py` as is)
follow as in `ALL_SCREENS.md`.

**Gate after phase 0**: the lead re-renders all `test/visual/redesign` goldens once, builds the web app, and runs
task R2-X below on the guest pages. Phase 1 starts only when 1.1–1.3 are gone on a real build.

### Phase 1: the screens people see first (5 owners in parallel)

Each row is the `ALL_SCREENS.md` task of the same id with the additions below; files and goldens are listed there.

| Order | Task | Owner | Additions from this review | Acceptance ref |
|---|---|---|---|---|
| 1 | **S1** auth and join | A (sonnet) | `auth_shell.dart`: phone header must not let the name run under the language chip (name ellipsis, chips on the other edge, test at 320 and 390 with a 20-character name); the card is centred in its half; float cards take digits through `AppDigits`; the extra NextBrain rows ("تحقق من شهادة", "تسجيل مؤسسة تعليمية") move into one quiet line under the card, like the design's last line; panel uses the brand field of §2 | `ref/student/008_*.{web,phone}.png`, 002–025 |
| 1 | **S2** guest and discover | B (sonnet) | `guest_state.dart`: remove the strip above the shell, put "تسجيل الدخول" in the top bar; hero gets the book trio and the "أنشئ حسابك" banner (the live-banner slot, learn gradient); subjects card = six tint tiles (subject tint + 40 px icon box), 3 columns web / 3 phone, more behind "عرض الكل"; unknown subjects cycle the six accents instead of repeating blue and grey; course cards = `CourseListCard` in the design's book-row form; "دورات لصفّك" card. Test with the **real** payload: save `/public` guest home JSON into `test/fixtures/payloads/` | `ref/student/026_*.web.png`, 033–041 |
| 1 | **B1** subject page and book | C (opus) | hero = the subject colour set through §2.3 (`hero_end`), top bar with name and state, the tilted spiral book (`lib/design/book/`), live card with the hot gradient button | `ref/subject/003_*`, `004_SubjWMain.web.png` |
| 1 | **T1** teacher home + **P1** parent today | D (opus for T1, sonnet for P1) | mostly skin after phase 0: hero button group as in the ref, stat tiles with the week strip, coral meeting banner, text from R2-G | `ref/teacher/001_*`, `ref/parent/001_*` |
| 1 | **A1** admin home + **A2** students | E (opus for A2) | page loses its own title band (K8), 4 hero stats, pending strip, filter chips, navy-role bulk bar (`brand.ink`), round gradient avatars, `…` row menu | `ref/admin/001_*`, `005_*` |
| 2 | **S12** schedule, **S14** profile, **S6** exams | A, B | schedule uses the `sched` area set; profile the `me` set | `ref/student/161_*`, `191_*`, `068_*` |
| 2 | **S8** games hub | C (opus) | unchanged from `ALL_SCREENS.md` (far: rebuild) | `ref/student/105_*` |
| 2 | **U1** super home, **T2** teacher courses | D, E | super hero per §2.4 | `ref/super/001_*`, `ref/teacher/011_*` |

Every phase-1 owner also clears its folders' entries in `docs/v11-home/strings/literals.md`.

### Phase 2: the rest
Waves 2–8 of `ALL_SCREENS.md` as written (S3–S5, S7, S9–S11, S13, B2–B4, T3–T9, P2, A3–A5, U2–U5, L1), then X1–X3.
X2 (dark and English) now also renders one dark scene per area hero and per role shell with the §2 values.

### R2-X: real-app gate (before any deploy; replaces X4's position at the end)
Owner: the lead. Start Docker Desktop, bring up the local stack (`../back/scripts/dev/setup.*`), build
`flutter build web --profile --base-href /app/ --dart-define=API_BASE_URL=http://localhost:18080/api`, and with
Playwright capture at 1360×900 and 390×844, light and dark: login, guest home, then signed in as
`market.student`, `uni.prof.cs`, a parent, an admin and the super admin: home, courses, one course, schedule,
games, account. Also one **new account with no courses** (the empty home was never looked at). Pair each with its
ref. Then push the branch to `test` and repeat the guest and student pass on `https://nextbrain.site/app-test/`.
Production is deployed only after the owner has seen `/app-test/`.

## 4. Questions for the owner

- **Q1 name and logo**: production still shows "مركز NEXTBRAIN" and the infinity mark set in the admin identity page.
  R2-A3 assumes "NextBrain" with the built-in petrol / orange "nb" mark. Confirm the Arabic name to show.
- **Q2 digits**: the design uses Arabic-Indic digits; production shows both systems. This plan makes Arabic-Indic the
  only system in the Arabic UI (Latin in English). Say so if NextBrain should be Latin everywhere instead: it is one
  setting, but it must be one.
- **Q3 live colour**: live becomes coral (`#F0524A`), not brand orange, so "live" and "the main button" are different
  things at a glance. This reverses the earlier "everything live is orange" call.
- **Q4 super admin**: gold stays the super admin's accent (chip, buttons), but the hero is brand petrol, because a
  gold hero turns olive against the petrol sidebar.
