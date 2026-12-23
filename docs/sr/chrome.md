### D-2860 (S1 shell net) and D-2862 (X8 refresh kit)

**D-2860 (shell part).** On a student tab whose first page claims no full-bleed hero (loading, empty, a plain list) the
wide top bar wears the home's hero bar (`AppHeroBarFill`, `kit.area(AppArea.home)`) instead of the light `ChromeGhost`
bar, so the bar never flips petrol / paper between tabs. This narrows D-2041 for student tabs only; other roles keep it.

**D-2862 (refresh kit).** One colour role `refreshInk(context)` (`design/app_refresh.dart`): `accent2` on paper, the warm
on-hero ink (`kit.warmOnDark`) inside a `ChromeBar`, each through `ensureContrast(min: 3)`. `AppRefreshAction` uses it and
is visible on phones (`always` now defaults to true; `always: false` hides it). A page passes ONE parameter:
`onRefresh: Future<void> Function()` to `AppHeader`, `ScreenAppBar` (and `T2HeroPage`'s header); `AppPageHeader` keeps
its `VoidCallback? onRefresh`. The bar draws the button first among the actions; on the phone bar it is the first of the
two inline actions and never folds into "more". `DashboardItem.onRefresh` is now a visible bar button (wide) and
`ShellPhoneTools(onRefresh:)` (phone) instead of a menu entry; `ChromeIconButton(tone:)` colours an icon on its plate.
