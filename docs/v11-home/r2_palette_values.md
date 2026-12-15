# Review 2 palette values (R2-A1, 2026-12-06)

Every key of `colors.kit` whose value changed. Keys ending in `_dark` (and `hero_dark_*`, `deep_dark`) are the dark-mode
values; a key without a dark twin is used in both modes. Source of truth: `tool/redesign/kit_palette.py` (`--json` writes
`tool/redesign/kit_palette.json`; copy that whole file into `features/platform/theme_kit_defaults.py`). Decisions
D-2027 .. D-2032 in `docs/DECISIONS.md`.

## Values that differ from NB_REVIEW_2 §2 on purpose

- `brand.field_a` / `areas.home.hero_a` / `roles.admin.hero_a` / `roles.super.hero_a` `#0D7585` (review `#0F8799`): white is 4.25:1 on the review value; the sidebar's inks must keep AA on it under the open item's glass and the orange hover wash (D-2027).
- `brand.warm_on_dark` `#FFD8B0` (review: keep `#FFBD7A`): lifted so the greeting keeps 3:1 on the bright corners of home (`field_a`) and me (`#2A86B8`) (D-2024). The design's own kicker is `#FFD9A8`.
- `status.live_fill` `#D33F37` (review `#E5443C`, 4.0:1 under white): darkened to AA (D-2028).
- Button stops darkened to AA under their label (every stop, hue kept, D-2029): home / me / admin `btn_b #108291`, exam `btn_b #0E8294`, games `btn_b #CE3F7D`, quran `btn_a #0E8670`, sched `#2378CB / #17828D`, chat `#CE3F7D / #BB5A41`, teacher `btn_b #7E62DA`, parent `btn_b #22847B`, super `btn_a #BB812C`.
- `areas.<area>.hero_end` is written for every area (`brand.deep` where the review says so); the app reads `hero_end == brand.deep` as the mode's deep end. Roles have no `hero_end`.
- `areas.home/me.ink_dark` and `roles.admin.ink_dark` follow `brand.primary_ink_dark` (`#64CDD8`), as before (D-1910).

## Legacy theme keys

When `colors.kit` is present the app derives the legacy keys from it (D-2032, `ThemeConfigModel.kitLegacyRoles`), so
stale legacy colours in a theme row no longer show. The `kit_default` preset should still carry the same values:
primary = `brand.primary`, primary_dark = `ink`, primary_light = `primary_ink_dark` (not `field_a`), text_action =
`primary_ink`, background = `page`, divider = `line`, input_bg / text_field_background = `well`, accent2 = `warm`,
accent = `warm_tint`, accent3 = `primary_tint`, success / danger / warning = `status.ok / error / warn`, charcoal /
text_dark = `text`, charcoal_light / text_medium / text_light / second_text = `muted`, charcoal_dark / card_shadow_color
= `deep`.

## Changed kit keys

| Key | Before | Now |
|---|---|---|
| `kit.brand.primary_tint` | `#DDE8EA` | `#DDF1F4` |
| `kit.brand.primary_ink_dark` | `#5FB3C0` | `#64CDD8` |
| `kit.brand.page` | `#F4F8F8` | `#F3F8FA` |
| `kit.brand.line` | `#DDE8EA` | `#DDEBEE` |
| `kit.brand.well` | `#F9FBFB` | `#F8FBFC` |
| `kit.brand.track` | `#E7EFF0` | `#E6F0F2` |
| `kit.brand.field_edge` | `#CADCDE` | `#C6DDE1` |
| `kit.brand.warm_on_dark` | `#FFBD7A` | `#FFD8B0` |
| `kit.brand.hot_a` | `#FFA45A` | `#FF9F45` |
| `kit.brand.hot_b` | `#FF8A2B` | `#F26A1B` |
| `kit.brand.hero_dark_a` | `#0B4B56` | `#0D6573` |
| `kit.brand.cta_hover` | `#FFAC68` | `#FF9F45` |
| `kit.brand.field_a` | `#13707E` | `#0D7585` |
| `kit.brand.field_mid` | `#0A4652` | `#0B5460` |
| `kit.brand.deco_a` | `#5FB3C0` | `#25D1E4` |
| `kit.brand.avatar_a` | `#FFA45A` | `#FFB067` |
| `kit.status.live` | `#C94F14` | `#F0524A` |
| `kit.status.live_fill` | `#C74E14` | `#D33F37` |
| `kit.status.live_tint` | `#F7E6DE` | `#FFE3E0` |
| `kit.status.live_ink` | `#B14612` | `#B23A2E` |
| `kit.status.live_tint_dark` | `#37241B` | `#3A1F1E` |
| `kit.status.live_ink_dark` | `#D6794C` | `#FF8F86` |
| `kit.status.live_a` | `#9A3A0F` | `#C9283E` |
| `kit.status.live_b` | `#C94F14` | `#F0524A` |
| `kit.status.live_c` | `#E8641A` | `#FF8A4C` |
| `kit.areas.home.hero_a` | `#0E5E6B` | `#0D7585` |
| `kit.areas.home.hero_mid` | `#0A4652` | `#0B5460` |
| `kit.areas.home.tint` | `#DDE8EA` | `#DDF1F4` |
| `kit.areas.home.ink_dark` | `#5FB3C0` | `#64CDD8` |
| `kit.areas.home.btn_a` | `#0E5E6B` | `#0E6C7A` |
| `kit.areas.home.btn_b` | `#0A4652` | `#108291` |
| `kit.areas.home.hero_end` | `(new key)` | `#052A33` |
| `kit.areas.learn.hero_mid` | `#855020` | `#7A2E5E` |
| `kit.areas.learn.btn_a` | `#FFA45A` | `#FF9F45` |
| `kit.areas.learn.btn_b` | `#FF8A2B` | `#F26A1B` |
| `kit.areas.learn.hero_end` | `(new key)` | `#2A1026` |
| `kit.areas.exam.hero_mid` | `#4F45AF` | `#2B3091` |
| `kit.areas.exam.btn_b` | `#0E5E6B` | `#0E8294` |
| `kit.areas.exam.hero_end` | `(new key)` | `#10143F` |
| `kit.areas.games.hero_a` | `#7A4DF0` | `#8E4DF0` |
| `kit.areas.games.hero_mid` | `#4F45AF` | `#3A1F8F` |
| `kit.areas.games.btn_b` | `#C3497C` | `#CE3F7D` |
| `kit.areas.games.hero_end` | `(new key)` | `#160B3D` |
| `kit.areas.store.hero_a` | `#FFC53D` | `#FF9F5A` |
| `kit.areas.store.hero_mid` | `#6D5C23` | `#8C2F5A` |
| `kit.areas.store.btn_b` | `#FF8A2B` | `#FF9F45` |
| `kit.areas.store.hero_end` | `(new key)` | `#2E0F22` |
| `kit.areas.quran.hero_mid` | `#0D6357` | `#0A5C6E` |
| `kit.areas.quran.btn_a` | `#118469` | `#0E8670` |
| `kit.areas.quran.hero_end` | `(new key)` | `#052A33` |
| `kit.areas.nahw.hero_a` | `#9BD728` | `#8BCB1E` |
| `kit.areas.nahw.hero_mid` | `#396027` | `#1F6B55` |
| `kit.areas.nahw.hero_end` | `(new key)` | `#0A2A22` |
| `kit.areas.sched.hero_mid` | `#1E5C87` | `#154F96` |
| `kit.areas.sched.btn_a` | `#2D79BB` | `#2378CB` |
| `kit.areas.sched.btn_b` | `#118469` | `#17828D` |
| `kit.areas.sched.hero_end` | `(new key)` | `#081F40` |
| `kit.areas.chat.hero_mid` | `#764061` | `#6A2E7E` |
| `kit.areas.chat.btn_a` | `#C3497C` | `#CE3F7D` |
| `kit.areas.chat.btn_b` | `#B1601E` | `#BB5A41` |
| `kit.areas.chat.hero_end` | `(new key)` | `#250F2E` |
| `kit.areas.money.hero_a` | `#FFC53D` | `#FFB020` |
| `kit.areas.money.hero_mid` | `#6D5C23` | `#A0442A` |
| `kit.areas.money.hero_end` | `(new key)` | `#34150C` |
| `kit.areas.me.hero_a` | `#0E5E6B` | `#2A86B8` |
| `kit.areas.me.hero_mid` | `#0A4652` | `#12466E` |
| `kit.areas.me.tint` | `#DDE8EA` | `#DDF1F4` |
| `kit.areas.me.ink_dark` | `#5FB3C0` | `#64CDD8` |
| `kit.areas.me.btn_a` | `#0E5E6B` | `#0E6C7A` |
| `kit.areas.me.btn_b` | `#7A4DF0` | `#108291` |
| `kit.areas.me.hero_end` | `(new key)` | `#052A33` |
| `kit.roles.teacher.hero_mid` | `#4640A2` | `#0B5460` |
| `kit.roles.teacher.btn_b` | `#7C61D7` | `#7E62DA` |
| `kit.roles.parent.a` | `#2F6FD0` | `#0B8FB8` |
| `kit.roles.parent.b` | `#3DA5FF` | `#2FB5A8` |
| `kit.roles.parent.hero_a` | `#2F6FD0` | `#0B8FB8` |
| `kit.roles.parent.hero_mid` | `#205998` | `#0B5460` |
| `kit.roles.parent.tint` | `#E2EBF8` | `#DDF1F6` |
| `kit.roles.parent.ink` | `#2B66BF` | `#0A6E8E` |
| `kit.roles.parent.tint_dark` | `#152844` | `#0F2E38` |
| `kit.roles.parent.ink_dark` | `#6192DB` | `#5FC3DE` |
| `kit.roles.parent.btn_a` | `#2F6FD0` | `#0B7FA3` |
| `kit.roles.parent.btn_b` | `#2D79BB` | `#22847B` |
| `kit.roles.admin.hero_a` | `#0E5E6B` | `#0D7585` |
| `kit.roles.admin.hero_mid` | `#0A4652` | `#0B5460` |
| `kit.roles.admin.tint` | `#DDE8EA` | `#DDF1F4` |
| `kit.roles.admin.ink_dark` | `#5FB3C0` | `#64CDD8` |
| `kit.roles.admin.btn_a` | `#0E5E6B` | `#0E6C7A` |
| `kit.roles.admin.btn_b` | `#B1601E` | `#108291` |
| `kit.roles.super.a` | `#B1601E` | `#B7791F` |
| `kit.roles.super.b` | `#FF8A2B` | `#F6C453` |
| `kit.roles.super.hero_a` | `#B1601E` | `#0D7585` |
| `kit.roles.super.hero_mid` | `#855020` | `#0B5460` |
| `kit.roles.super.tint` | `#F4E9E0` | `#F3EADB` |
| `kit.roles.super.ink` | `#9F561B` | `#7A4F10` |
| `kit.roles.super.tint_dark` | `#34271C` | `#34291A` |
| `kit.roles.super.ink_dark` | `#C38552` | `#E0B25C` |
| `kit.roles.super.btn_a` | `#B1601E` | `#BB812C` |
| `kit.roles.super.btn_b` | `#B1601E` | `#F6C453` |
| `kit.roles.super.btn_fg` | `#FFFFFF` | `#052A33` |
