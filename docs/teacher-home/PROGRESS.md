# Teacher home job (2026-12-13)
Done and committed on feature/teacher-home (front + back): A1/A2 palette, B1-B4 back, C1-C5 front, D1 integration, E1 sweep. Decisions D-2311..D-2316.
Owed: chat hero plum stop (D-2311), a fresh e2e_teacher_todo (fails on production too), query-budget digest rows that drift with the date (calendar, student home, busy).

## Round 2 (2026-12-13, feature/teacher-home-2)
- H1 d372a0003 (D-2320): hero count chips + two side panels, kill switch teacher_home.hero_chips.
- S1 20b18b54a, S2 650fea871 (D-2321/D-2322): Studio export destinations (controller, picker, result, sheet) wired into the Export panel, kill switch materials.export_options.
- B1 (back 4d4cecfa): catalog keys + guide entries.
- D1: strings folded (H1, S1; no S2 sidecar), contract snapshots regenerated, decisions D-2320..D-2322 written.

## Round 3 (2026-12-14, feature/teacher-home-2): space menu, «جدولي» + links, «المزيد» as boxes, guest video, shared videos
- A1 14bf08990 (D-2324): «مساحتك» in the avatar menu, kill switch shell.space_in_menu; the teacher home's two switchers go through homeContextSwitcher() (Z1).
- C1 6869ec832, C2 7a6114f3b (D-2325): links inside «جدولي», kill switch schedule.links_tab; Z1: the countdown in the person's digits, the card's icon tile petrol / orange (no pink).
- K1 3db5c2b5d, M1 f539c8233 + 2b051edde, M2 78643b915 + 5929230eb, M3 6e0fd9b59 (D-2326/D-2327): «المزيد» as boxes, kill switch more.tiles; Z1: the workspace profile card drops its own Sign out while the boxes are on.
- CP1 a6dd8c55f, d409270a0: the staff course header draws the student's book. «تعديل الدورة» truncates at 900 wide, but the action column (w × 0.22) is the same on production: not new, left.
- G1 ff235c9a9 + e8d313802, G2 88271fb4e (D-2328..D-2330, D-2333 gate): the guest video page, kill switch materials.guest_recommend.
- G3 e66935fbe + b9320b19c, G4 2e9a547d1 (D-2331..D-2333): «فيديوهات مُشاركة», share-only drafts, access codes, kill switches materials.shared_videos / materials.guest_code; Z1: the entry moved into CtSessionsCard beside Merge (onShared), the guest-links sheet's foot row wired from the material grid (onManage).
- Z1: strings folded (A1, C1, CP1, G1, G3, G4, K1; M1 empty, no C2 / M2 / M3 / G2 sidecars), contract snapshots regenerated (six keys, seven routes), D-2324..D-2333 written.
