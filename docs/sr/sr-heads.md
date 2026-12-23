### D-2860 — every student tab opens on the home's hero (S1, pages part)

The owner (2026-12-23): "every page has the same head as the home". The colour was already one (D-2210); what
differed was whether a tab's first block is a full-bleed `AppHero`, which is what makes the bar above wear the hero's
colour (v11 P5). Now:

- **My courses** keeps its hero in every state: while loading and with no course it is the hero with the page's
  name (a glass bone under it while loading); once the list scrolls it shrinks to the hero's title row
  (`MyCoursesHead(compact: true)`) instead of folding to nothing, so the bar never flips back to the light one.
- **Exams** draws `StuExamsHero` (kicker «بالتوفيق يا …», the sentence of the day, the refresh at the end of the title
  row, the page's name while loading) on phones and wide windows alike; the light headline inside `StuExamsView`
  (`headline` / `kicker` / `headAction`) is gone. The Upcoming / Finished tabs stay in the body, under the hero.
- **Games, classic list** (a guest, the hub off or refused) opens on `gamesClassicHero`: the hub's title «العب وتعلّم»
  under the Learn switch, the list under it.
- **Games hub (v4)** wears no grape or pink chrome: the continue card is the page's ONE hot card (the forward
  button's gradient, `kit.hotButton` / `hotFg`); the champions band is the page's hero colours; the board's "me" row
  and the map wash use the area's tint; the wardrobe shortcut is mint. In-game art is untouched.
- **Nahw** already opened on its hero in every state (`NahwLevelsView(hero: true)` is the only call); its plain
  branch is the read-only view with no hero by design.

Narrowing of D-2041 for student tabs (the shell's safety net for a tab with no hero) is the `sr-chrome` package's.
