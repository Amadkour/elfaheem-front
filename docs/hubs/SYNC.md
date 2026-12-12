# Learning hubs: what the sync to the sister product must do

Nothing of the sister product is in this repository: no name, logo, colour or config. Country differences are data (`country`
EG / SA), so both countries ship in the shared code and the deployment's platform country picks one. This is the checklist for
whoever syncs the sister product after the hubs job is merged. Back references are in `../back` (the back repository).

## 0. Order

1. Copy the front and back code of the hubs job (same files, no edits).
2. Back: run the migrations up to 0224 (0216-0224 are this job: content, Quran text, Quran hub, private values, Nahw, games and
   packages, question alerts, the notification default, the help pages), then ONE seed run (§7).
3. Apply the wording overrides (§5), the identity step (§6), then the checks (§9).

## 1. Country data (nothing to write, check it)

| What | Where | Check |
|---|---|---|
| Platform country | the platform settings of the deployment | `SA` on the sister product. Every country-keyed read below follows it; a country other than EG or SA gets EG |
| Stages, grades, VAT | `data/edu_seed/EG.json`, `SA.json` | exists in both |
| Regions / areas for in-person packages | `data/games_seed/datasets/regions_eg.json`, `regions_sa.json` | check the SA regions are in the database after the seed (§7); open the area picker of the teachers page and of the package wizard and check it lists the SA areas |
| Currency of a package and of "from price" | the package's own `currency` (SAR for SA) and the platform's markets | a teacher's package is created in the platform's currency; check one package end to end |
| School stage names in the Nahw hub | front keys `nh_band_*` | kindergarten, primary, middle, secondary, university; the middle stage reads `nh_band_middle_eg` (preparatory) or `nh_band_middle_gulf` (intermediate) by country; nothing to change |
| Culture bank | `data/games_seed/banks/culture_eg.json`, `culture_sa.json`, `general.json` (`game_items.country`) | the draw takes general items plus the platform country's; confirm the SA bank is loaded and the EG one is not drawn |
| Consent text of the religion field | `data/legal/consent_religion.json` (`countries`), served by `GET /api/v1/legal/consents/religion` | the SA text is a draft until the owner approves the wording (`status`); the app shows it either way |

## 2. Kill switches (data, not code)

New keys, all in `features/platform/feature_catalog.py`: `games.hub_mix`, `games.adaptive`, `games.question_reports`,
`quran.memorize`, `quran.learn`, `quran.reminders`, `profile.religion`, `nahw.review`, `nahw.tests`, `packages.phone`,
`admin.content_manager`. The snapshots `test/contract/feature_keys.json` and `api_paths.json` are regenerated from the back
(`scripts/contract/export_api_paths.py --front <front>`) and must be copied unchanged.

- `profile.religion` and `packages.phone` are the super admin's call: decide them with the owner of the sister product before
  the first day (the catalog marks both as the super admin's call: a sensitive field and a phone number).
- The student tabs `student_tab_quran`, `student_tab_nahw`, `student_tab_games` already exist; the new "hub switches" page of
  the admin (Module switches > Learning hubs) only flips existing keys on every platform at once.

## 3. Strings

New strings are in `docs/hubs/strings/new_<task>.json` as `{key: {ar, en}}` and are folded into `assets/translation.json` by
the lead at merge. Every Arabic text is polite فصحى. The sync must not edit them in the shared files.

## 4. Help and the features guide

- `data/help_seed.json` holds 15 new pages (student: `quran.reader`, `quran.plans`, `quran.today`, `quran.test`, `quran.review`,
  `quran.learn`, `quran.settings`, `nahw.test`, `nahw.review`; super admin: `admin.reminders`, `admin.quran_notes`,
  `admin.nahw_bank`, `admin.content_import`, `admin.content_history`, `admin.hidden_questions`). A database that already has
  help gets them from migration 0224; an empty one from the seed.
- `data/app_features_guide.json` holds 24 new entries; the guide syncs from the file on every read, so no step is needed. A
  row the sister product's super admin edited is kept.
- Regenerate `assets/help/help_index.json` (`dart run tool/gen_help_index.dart ../back/data/help_seed.json`) and
  `test/fixtures/help_page_ids.json` if the sister product adds help pages of its own.

## 5. Wording overrides (Saudi dialect)

Add overrides in the sister product's translation overrides file, after `seed_translation_overrides.py`. None is required
for the product to work; these are the places where a dialect reading is likely wanted:

- the daily reminder and the memorising texts (`hub_q_*`, `hub_qs_*`, `hub_rem_*` in `new_u3a.json`, `new_u3b.json`,
  `new_u4.json`);
- the grammar hub (`nh_*` in `new_u5.json`), where the school stage and level words differ;
- the teachers and packages texts (`u6_*` in `new_u6.json`): "area", "agree with the teacher", the in-person wording;
- the admin texts (`cm_*` in `new_u7.json`) stay as they are: they are for staff.

Never reword the consent text or the "hide a question" reasons without the owner: the first is a legal text.

## 6. Colours, logo, game art

No hex in the new code: every colour is a theme token (`context.colors`, on-hero roles, `AppAccent`). The sister product's
palette is applied by its identity step (`apply_identity.py`); `check_identity.py` must print 0 problems. The five hub game
templates and the hub tiles take their colours from the same tokens, so no per-product edit is needed.

## 7. Seed step (once per database)

- `tools/content/seed.py`, or `POST /admin/games/v4/seed/run {"learn": true}` as a super admin. It loads the games banks, the
  Quran text (114 surahs, 6236 ayat or it aborts), the Quran paths, the learn seed and the reminders
  (`data/games_seed/reminders/*.json`); `--no-levels`, `--no-paths` and `--only` leave parts out. It is idempotent: a row an admin edited, reviewed or deleted is kept.
- A hadith reminder and a tajweed note load as waiting for review: a qualified person approves them in the admin's Reminders
  and Quran notes pages before students see them. The sister product's reviewer must do this.
- Never re-run any backfill that is not part of the seed.

## 8. What stays shared

The reader, plans, tests and review (Quran), the grammar path and tests, the game hubs and mixes, "hide a question", the
package area / in-person / seats fields, and every admin page are the same screens and the same routes in both products.

## 9. Checks after the sync

- Back: `alembic heads` prints 0224 alone; `GET /api/v1/legal/consents/religion` answers for SA; `GET /api/v1/games/hubs`
  answers with `"country": "SA"`.
- Front: `flutter analyze --no-fatal-infos --fatal-warnings`; `test/contract/`, `test/ui/help_ids_test.dart` and
  `test/ui/help_index_test.dart`.
- By hand, one student account: the Quran section on and off, a memorising plan, a game mix in each hub, a level test in the
  grammar hub, "hide a question"; one teacher account: an in-person package with an SA area; one super admin: the hub switches,
  the Reminders page, the hidden-questions page.
