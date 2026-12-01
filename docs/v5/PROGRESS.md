# V5 progress (tracker — resume from the first task not done)

Plan: docs/v5/PLAN.md. Job branch feature/v5-games-teachers (front _wt/v5-front, back _wt/v5-back).
Each task runs in a sub-worktree _wt/v5-{f,b}-<task> on branch v5/<task>; the lead merges into the job branch.

| Task | State | Commit | Notes |
|---|---|---|---|
| P0 plan | done | | |
| M1 schema 0194–0199 | done | back 1ac8dca1 (merged 911a4c14) | games.stage int 1-based; nahw stage_reached string; specialty keys ≤10 chars (packages.subject String(10)) |
| B1+E3 bookmark + milestones (back) | done | back 8bd15be5 | milestone rule created lazily inactive (seed_key v5_milestone_share); settings milestones = string "50,100" |
| E2 nudges (back) | done | back 1544c3c9 | AppNavigator needs case games (E4); kill key engage.nudges |
| T1 specialties (back) | done | back e0457346 + 8f0c39fa badge text | front needs AppNavigator teacher_review + error texts |
| T2 package review (back) | done | back dea62b90, merge 7fbd8467 | commission = platform_fee_percent (10 %); no ledger posting for packages; old cover not deleted |
| G6 game paths (back) | done | back fba13816 | 100 Quran paths, 400 stage games, 570 items (seed via /admin/games/v4/seed/run {subjects:[quran], paths:true}); stage 3 verse_builder (next_word), stage 4 car_race (next_ayah + identify_surah mcq with body.quote.text); front grader needs back docs/games_v5/reference_grader_v5.py + vectors |
| C1–C3 colours (+0193) | done | front 9546b0e5, back 607a0b28 | nav_sel #FFAC68 (3.11:1 on #13707E), fg #052A33; Alfaheem sync must write null for the 5 keys |
| G0 game review | done | | 18 findings in docs/v5/GAME_REVIEW.md; G0-5, G0-13, G0-18 sent to G1; rest = task G11 (wave 2) |
| G1 shared game module | done | front f2de9d5d, 900b71b9 | API in docs/v5/GAME_MODULE.md; new Flame games use GuardedFlame step/paint; MemoryCardTile red in calm left; editor sacred flag write left |
| E1 remove play break | done | front 4997502a, back 0726c8ea | parent_summary admin toggle lost its page → add to E5 engagement page; test/games/admin_v4_hub_layout_test.dart fails (LayoutBuilder intrinsic in admin_grid.dart) — check on base at R |

| B2 course book front | done | front f54cc7a0 + wiring | R: drop knownMissing bookmark + notInCatalog course.book after snapshot regen |

| G8 Nahw stages (back) | done | back 03ed36e1 | POST /nahw/lessons/{id}/stages/example/done; attempts take stage + answers (server grades); kinds case_ending {index|text}, fix {wrong_index, correct}|{sentence} |

| G2 lane runner + car race | done | front 912b6c41 + garage reset on sign-out | guide entry for the car showroom (R) |
| G3 rocket shooter | done | front 2c3185c0; back select_all accepted | core follow-up (G1b): GameSettings.bossEvery, shell showLives:false / session.loseLife(), GameFxLayer origin/off switch; no hint button |

| G9+G10 back | done | back 1a5f8593 | item_source mode course; GET /games/daily; isl_* badges (icons book, school, flame need gameBadgeIcon); suggest ?course_id&arcade=true |

| T3+T5 teacher front | done | front bc034038 | strings via t(ar,en) like the rest of teachers/; hub entry uses packages key until packages.review is cataloged |
| T4 package wizard + teacher dashboard | done | front e3968a54 | R: drop stale knownMissing bookmark; full snapshot regen; dashboard currency = majority |
| G4 soldier | done | front c9b3e3ba | boss_every constant 5 until G1b; guide entry (R) |
| G1b+G5+G11 games fixes | done | front 5067d614..bc38ea80; back same_typed | 424 games tests green; admin hub layout bug fixed |
| G7 Quran path UI | done | front 5a27d1d3 (+ basmala header follow-up) | record 7.2.0 added (no downgrades); mic tested only with fakes |
| G8 Nahw front | done | front 9800843a | strings via t(ar,en) |
| E4/E5/B3/G9-G10 front | done | front d4c18571..0b68e615 | next lesson opens the lessons list (not the exact lesson) |
| Final review (Fable, back + front) | done | | back: 1 high (nudge signals) + 12; front: 5 high + 17 |
| Fix round | back fixb + sync kind merged; front fixt, fixe merged; fixg running | | Postgres (nb-pg): alembic 0192↔0199 + nudges 98, nahw 217, milestone 44, package review 219, paths 9689 all pass |

## Registry needs (for the R gate)
- games.daily (G10), games.paths (G6), engage.nudges (E2), course.book + engage.share_reward (B1/E3), packages.review (T2)
- routes: /teachers/specialties, /admin/teachers/specialties[/{key}], /admin/teachers/{id}/history (T1); package review/cover/dashboard (T2); bookmark, course-bookmarks, milestones share (B1/E3); /me/engagement, /admin/engagement/settings (E2)
- features guide entries: specialties + verified badge, package review, nudges, milestone share, course book
- lint-imports: features.org.governance.councils_setup → org_council_router (pre-existing)
- pre-existing async_routes --strict finding: features/games/api/admin_items_router.py:129 import_items — fix in R
