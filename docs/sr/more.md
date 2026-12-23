# D-2863 — More: every group as boxes, each group its own calm tone (X10); X6, X9

- `AppMoreSection` gains `tone` (a place in `AppMoreSection.tones`: petrol, sun, mint, sky, lime; null = the section's
  order on the page) and `AppMoreSection.tiles(...)`. The box's icon well, a faint wash of its card and a dot before the
  group title take the tone (via `context.colors.kit.accent`, so Alfaheem keeps its palette); never grape or pink.
- `AppSettingsBoxScope` (app_settings.dart): inside it `AppSettingsTile` and `AppSwitchTile` (with an icon) draw a box
  instead of a row; the whole box toggles a switch. Search and the old page (`more.tiles` off) keep rows.
- Student / teacher More: settings, account and help are tiles sections with their own tones; the admin's account part is
  boxes (`rows: false`). Sign out stays the one danger row.
- `SwitchAccountTile` and `PersonalAccountTile` say when they draw nothing (`AppSettingsVisibility`), so no box-sized hole.
- X6: «متجر الكتب» / "Book store" in the three inline places; the key `th_c1_my_store` changes value
  (`tool/sr_strings/overrides.json`, the lead's merge must apply it).
- X9: the info sheet has no «اسأل عن هذه الصفحة»; the tour is its one button.
