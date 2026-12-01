# V5 progress (tracker — resume from the first task not done)

Plan: docs/v5/PLAN.md. Job branch feature/v5-games-teachers (front _wt/v5-front, back _wt/v5-back).
Each task runs in a sub-worktree _wt/v5-{f,b}-<task> on branch v5/<task>; the lead merges into the job branch.

| Task | State | Commit | Notes |
|---|---|---|---|
| P0 plan | done | | |
| M1 schema 0194–0199 | done | back 1ac8dca1 (merged 911a4c14) | games.stage int 1-based; nahw stage_reached string; specialty keys ≤10 chars (packages.subject String(10)) |
| B1+E3 bookmark + milestones (back) | running | | |
| E2 nudges (back) | running | | |
| T1 specialties (back) | running | | |
| T2 package review (back) | running | | |
| G6 game paths (back) | running | | |
| C1–C3 colours (+0193) | running | | |
| G0 game review | done | | 18 findings in docs/v5/GAME_REVIEW.md; G0-5, G0-13, G0-18 sent to G1; rest = task G11 (wave 2) |
| G1 shared game module | running | | |
| E1 remove play break | running | | |

## Registry needs (for the R gate)
