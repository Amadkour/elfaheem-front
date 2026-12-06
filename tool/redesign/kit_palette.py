"""tool/redesign/kit_palette.py - the redesign kit's palette, derived from the two logo seeds (KIT_SPEC.md section 1).

    py -3.12 tool/redesign/kit_palette.py            # the markdown tables of KIT_SPEC.md section 1
    py -3.12 tool/redesign/kit_palette.py --json     # the `kit` map (theme field names) -> tool/redesign/kit_palette.json
    py -3.12 tool/redesign/kit_palette.py --check    # exit 1 when a pair is under its contrast floor
    py -3.12 tool/redesign/kit_palette.py --ref <json>   # adds a comparison column from a palette kept outside this repo

Everything is computed: change a seed or a rule here, run it again, and copy the JSON into
lib/config/theme/kit_palette_defaults.dart and (back) features/platform/theme_kit_defaults.py. The functional colours
(the six accents, subjects, status) are shared by every product that uses this code; the brand block is this product's.
"""
from __future__ import annotations

import colorsys
import json
import os
import sys

WHITE = "#FFFFFF"
AA = 4.5

# ── seeds: the owner's palette "P1 Petrol + orange" (D-1910, 2026-11-29; the logo is redrawn in these two) ──
GREEN = "#0E5E6B"   # the primary (petrol); the name is kept from the green seed so the derivations read the same
GOLD = "#FF8A2B"    # the warm accent (orange)
# the roles the owner set by hand (D-1910); everything else is derived from the two seeds
FIXED_BRAND = {"ink": "#0A4652", "deep": "#052A33", "partner": "#0A4652", "page": "#F3F8FA", "text": "#0D2328",
               "muted": "#4F6468", "primary_ink_dark": "#64CDD8",
               "hero_flat": "#13707E",   # D-1920: the field and the brand heroes are flat (owner, 2026-11-30)
               # v11 review 2 (D-2027): the design's clean, cool surfaces instead of the grey petrol mixes
               "primary_tint": "#DDF1F4", "line": "#DDEBEE", "well": "#F8FBFC", "track": "#E6F0F2",
               "field_edge": "#C6DDE1"}
KICKER_SEED = "#FFB870"   # the kicker and squiggle on a hero; lifted only as far as AA on every stop needs
# D-1935: the selected tab on the petrol side panel is orange, lifted from the seed until it keeps 3:1 (a UI
# component) on every side / hero surface; its text is the deep petrol. The hover wash is the seed at NAV_HOVER_ALPHA
# (the app draws it at that alpha; the on-hero ink keeps AA over it). glow_a -> glow_b: the 1-2 px ring of a selected
# card and the hover / focus glow (D-1920 keeps the heroes flat).
NAV_SEL_FLOOR = 3.1
NAV_HOVER_ALPHA = 0.14
# dark mode: the field / hero stops (135 deg) and the dark surfaces
HERO_DARK = ("#0D6573", "#083A43", "#042228")   # D-2027: a lighter dark corner

# ── shared functional colours (DESIGN_SYSTEM 1.4) ───────────────────────────
ACCENTS = {"sun": "#FFC53D", "mint": "#19C29B", "grape": "#7A4DF0", "pink": "#FF5FA2", "lime": "#9BD728",
           "sky": "#3DA5FF"}
# (tint, ink) as the design gives them; an ink under the floor is darkened by the script and reported
ACCENT_GIVEN = {"sun": ("#FFF4CC", "#7A5200"), "mint": ("#D9F7EE", "#0C6B55"), "grape": ("#ECE5FF", "#4A28B8"),
                "pink": ("#FFE3EF", "#A81E5E"), "lime": ("#EEF9D2", "#4C6B05"), "sky": ("#E0F0FF", "#0F5CA8")}
SUBJECTS = {"math": "#FF7A59", "physics": "#7A4DF0", "chem": "#19C29B", "bio": "#2FB5A8", "english": "#07B8EE",
            "arabic": "#0F6E6D", "qudurat": "#FFB020", "code": "#1979C1", "quran": "#1D9A63", "islamic": "#B7791F",
            "other": "#64748B"}
SUBJECT_GIVEN = {"math": ("#FFEAE4", "#A8381C"), "physics": ("#EAE3FD", "#4A28B8"), "chem": ("#DAF5EF", "#0C6B55"),
                 "bio": ("#DEF3F1", "#126B63"), "english": ("#D7F4FC", "#06678A"), "arabic": ("#D9E8E8", "#0F6E6D"),
                 "qudurat": ("#FFF2DB", "#7A5200"), "code": ("#DAEAF5", "#135F9A"), "quran": ("#DBEFE6", "#11633F"),
                 "islamic": ("#F3EADB", "#7A4F10")}
# live: functional again (D-2028 reverses D-1910's orange live): NextBrain's coral, its end shifted toward orange
LIVE, ERROR, LOCK = "#F0524A", "#C2410C", "#C9D6E6"
LIVE_FILL_SEED = "#E5443C"   # the solid live fill; darkened by the script only as far as white needs AA
LIVE_GIVEN = ("#FFE3E0", "#B23A2E")
LIVE_DARK = ("#3A1F1E", "#FF8F86")   # live tint / ink in dark mode (set, not derived)
# v11 (the student home to the design): the gradient kit. field_a -> field_mid -> deep is the sidebar, the field and the
# brand heroes (real gradients, straight bottom edge); deco_a the light accent (circle, glow, edge bar, active nav icon),
# deco_b the squiggle / outline accent; the live banner is three stops at 120 deg; the shelf is wood; hero_inks the stat
# icons on a hero. All optional in the app: a palette without them draws the flat kit of D-1920.
# D-2027 (review 2): the design's lightness relations, a bright corner, a saturated middle, a deep end, a vivid cyan
# field_a: the review's #0F8799 darkened (hue kept) only until the sidebar's inks keep AA on it: white under the open
# item's thinnest glass, white and the 90 % muted ink on the orange hover wash (side_surfaces): 4.25 -> 5.38:1 bare
FIELD_A, FIELD_MID = "#0D7585", "#0B5460"
DECO_A, DECO_B = "#25D1E4", "#FF8A2B"
AVATAR_A = "#FFB067"
LIVE_STOPS = ("#C9283E", "#F0524A", "#FF8A4C")
# D-2029: the forward ("hot") button is a real gradient hot_a -> hot_b -> hot_a; the primary button btn_a -> btn_b
HOT_STOPS = ("#FF9F45", "#F26A1B")
BRAND_BTN = ("#0E6C7A", "#1294A5")
# D-2030: the student areas' own hero stops (functional, the design's second stop per area, never a petrol mix).
# area: (hero_a, hero_mid, hero_end or None = brand.deep, btn_a, btn_b, btn_fg "w" white | "d" deep petrol)
AREA_V11 = {
    "home": (FIELD_A, FIELD_MID, None, *BRAND_BTN, "w"),
    "me": ("#2A86B8", "#12466E", None, *BRAND_BTN, "w"),
    "learn": ("#FF8A2B", "#7A2E5E", "#2A1026", *HOT_STOPS, "d"),
    "exam": ("#7A4DF0", "#2B3091", "#10143F", "#7A4DF0", "#0F8799", "w"),
    "games": ("#8E4DF0", "#3A1F8F", "#160B3D", "#7A4DF0", "#E8478C", "w"),
    "store": ("#FF9F5A", "#8C2F5A", "#2E0F22", "#FFC53D", "#FF9F45", "d"),
    "quran": ("#19C29B", "#0A5C6E", None, "#0F8F78", "#0F6E6D", "w"),
    "nahw": ("#8BCB1E", "#1F6B55", "#0A2A22", "#9BD728", "#19C29B", "d"),
    "sched": ("#3DA5FF", "#154F96", "#081F40", "#2A8EF0", "#25D1E4", "w"),
    "chat": ("#FF5FA2", "#6A2E7E", "#250F2E", "#E8478C", "#FF7A59", "w"),
    "money": ("#FFB020", "#A0442A", "#34150C", "#FFC53D", "#19C29B", "d"),
}
# D-2031: every role hero is the brand field with the role accent as the corner light: [hero_a, field_mid, deep].
# role: (a, b, hero_a, btn_a, btn_b, btn_fg, (tint, ink, tint_dark, ink_dark) or None = derived)
ROLE_V11 = {
    "teacher": ("#5F3DC4", "#8B6CF0", "#5F3DC4", "#5F3DC4", "#8B6CF0", "w", None),
    "parent": ("#0B8FB8", "#2FB5A8", "#0B8FB8", "#0B7FA3", "#2FB5A8", "w", ("#DDF1F6", "#0A6E8E", "#0F2E38", "#5FC3DE")),
    "admin": (GREEN, GOLD, FIELD_A, *BRAND_BTN, "w", None),
    "super": ("#B7791F", "#F6C453", FIELD_A, "#B7791F", "#F6C453", "d", ("#F3EADB", "#7A4F10", "#34291A", "#E0B25C")),
}
# a gradient button's label sits across all three stops, so every stop keeps AA (the 15 px label is not large text;
# test/ui/a11y_guidelines_test.dart measures it); a seed under the floor is darkened (white label) / lightened (deep
# label) by the script, hue kept, and reported
BTN_MID_FLOOR = AA
HERO_INKS = {"courses": "#7CD3F7", "today": "#FF9AA0", "progress": "#FFD66B", "streak": "#B7EB6A"}
WOOD = ("#FBF3E8", "#F3E4D0", "#B98A57")
WOOD_LIGHT, WOOD_DARK = "#E6CFAA", "#5A3418"
QURAN_DEEP = "#0F6E6D"

# dark surfaces: a petrol night (D-1910; the neutral grey of D-650 before)
DARK_BG, DARK_CARD, DARK_TEXT = "#071417", "#0F2125", "#EAF3F4"

# the heroes that carry the gold kicker; every other hero draws its kicker in the on-hero ink
# (D-1910: the teacher's purple start is 4.3:1 under the orange kicker, so its kicker is the on-hero ink)
GOLD_KICKER_HEROES = (("areas", "home"), ("areas", "me"), ("roles", "admin"))

FIXED = []   # (what, given ink, used ink): design inks the script had to darken


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def hx(t):
    return "#%02X%02X%02X" % tuple(max(0, min(255, round(v))) for v in t)


def mix(a, b, t):
    """a moved t of the way to b (sRGB)."""
    ra, rb = rgb(a), rgb(b)
    return hx(tuple(x + (y - x) * t for x, y in zip(ra, rb)))


def lum(h):
    def f(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = rgb(h)
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)


def cr(a, b):
    la, lb = lum(a), lum(b)
    if la < lb:
        la, lb = lb, la
    return (la + 0.05) / (lb + 0.05)


def hls(h):
    r, g, b = (v / 255 for v in rgb(h))
    return colorsys.rgb_to_hls(r, g, b)


def from_hls(h, l, s):
    return hx(tuple(v * 255 for v in colorsys.hls_to_rgb(h % 1.0, max(0, min(1, l)), max(0, min(1, s)))))


def hue(h):
    return round(hls(h)[0] * 360)


def darken_until(color, against, floor=AA + 0.1):
    """color scaled toward black (hue and saturation kept) until every colour of `against` reads on it at `floor`."""
    c, f = color, 1.0
    while min(cr(c, a) for a in against) < floor and f > 0.05:
        f -= 0.005
        c = hx(tuple(v * f for v in rgb(color)))
    return c


def lighten_until(color, against, floor=AA + 0.1):
    c, t = color, 0.0
    while min(cr(c, a) for a in against) < floor and t < 1:
        t += 0.01
        c = mix(color, WHITE, t)
    return c


def tint_of(color):
    return mix(color, WHITE, 0.86)


def tint_dark(color):
    """18 % of the colour over the dark card, then turned back to the colour's own hue (D-1910): a warm colour mixed
    straight into the petrol night read as olive mud (orange gave #3A3426). Lightness of the mix kept; saturation at
    most 42 % of the colour's own (or the mix's, when that is higher)."""
    m = mix(DARK_CARD, color, 0.18)
    h, _, s = hls(color)
    _, lm, sm = hls(m)
    r, g, b = colorsys.hls_to_rgb(h, lm, max(sm, min(s, 0.9) * 0.42))
    return hx((r * 255, g * 255, b * 255))


def triple(color, given=None, what=""):
    """colour + tint + ink (+ the dark pair). `given` = the design's own (tint, ink): kept when the ink reads."""
    if given:
        t, ink = given
        used = darken_until(ink, [t, WHITE], AA)
        if used != ink:
            FIXED.append((what, ink, used))
        ink = used
    else:
        t = tint_of(color)
        ink = darken_until(color, [t, WHITE])
    td = tint_dark(color)
    return {"c": color, "tint": t, "ink": ink, "tint_dark": td,
            "ink_dark": lighten_until(color, [td, DARK_CARD])}


# ── brand roles ─────────────────────────────────────────────────────────────
def brand():
    gh, gl, gs = hls(GREEN)
    ink = FIXED_BRAND["ink"]               # text on light, hero middle stop, the phone top bar
    deep = FIXED_BRAND["deep"]             # darkest petrol: hero end, player chrome
    partner = FIXED_BRAND["partner"]       # gradients, focus ring
    hot = darken_until(GOLD, [WHITE])      # deep orange: white reads on it
    b = {"ink": ink, "deep": deep, "primary": GREEN, "partner": partner, "warm": GOLD, "hot": hot}
    for k in ("primary", "partner", "warm", "hot"):
        t = triple(b[k])
        b[k + "_tint"], b[k + "_ink"] = t["tint"], t["ink"]
        b[k + "_tint_dark"], b[k + "_ink_dark"] = t["tint_dark"], t["ink_dark"]
    b["primary_ink_dark"] = FIXED_BRAND["primary_ink_dark"]   # the lighter petrol of rings and marks on a dark card
    b["page"] = FIXED_BRAND["page"]
    b["text"] = FIXED_BRAND["text"]
    b["muted"] = FIXED_BRAND["muted"]
    for k in ("primary_tint", "line", "well", "track", "field_edge"):
        b[k] = FIXED_BRAND[k]
    b["top_bar"] = ink
    b["hero_flat"] = FIXED_BRAND["hero_flat"]
    # the warm kicker line / squiggle on a hero: 4.5 (small text) on every stop of the brand heroes that carry it,
    # light and dark
    b["warm_on_dark"] = lighten_until(KICKER_SEED, [GREEN, ink, deep, *HERO_DARK], AA)
    # ...and 3:1 (the large greeting, D-2024) on the gradient's bright corner
    b["warm_on_dark"] = lighten_until(b["warm_on_dark"], [FIELD_A, AREA_V11["me"][0]], 3.0)
    # the ONE forward button: orange with the deep petrol ink (D-2029: drawn hot_a -> hot_b -> hot_a)
    b["hot_a"], b["hot_b"], b["hot_fg"] = HOT_STOPS[0], HOT_STOPS[1], deep
    # dark mode: the field and the brand heroes (KitColors.field)
    b["hero_dark_a"], b["hero_dark_mid"], b["deep_dark"] = HERO_DARK
    # D-1935: orange on the petrol side panel (optional keys: a palette without them keeps the glass selection)
    sides = side_surfaces(b)
    # (the flat kit's surfaces only: a gradient kit draws the glass tile, never nav_sel, D-2023)
    b["nav_sel"] = lighten_until(GOLD, sides[:-2], NAV_SEL_FLOOR)
    b["nav_sel_fg"] = deep if cr(deep, b["nav_sel"]) >= AA + 0.1 else darken_until(deep, [b["nav_sel"]])
    b["nav_hover"] = GOLD
    b["glow_a"], b["glow_b"] = GREEN, GOLD
    # D-1940: orange primary buttons (optional keys): fill, hover, deep petrol ink
    b["cta"], b["cta_hover"], b["cta_fg"] = GOLD, HOT_STOPS[0], deep
    # v11: the gradient kit (optional keys)
    b["field_a"], b["field_mid"] = FIELD_A, FIELD_MID
    b["deco_a"], b["deco_b"], b["avatar_a"] = DECO_A, DECO_B, AVATAR_A
    b["wood_a"], b["wood_b"], b["wood_edge"] = WOOD
    b["wood_light"], b["wood_dark"] = WOOD_LIGHT, WOOD_DARK
    return b


def side_surfaces(b):
    """Every surface the side panel / phone bar / a brand hero is drawn on, light and dark (D-1920 flat field)."""
    return [b["hero_flat"], b["primary"], b["ink"], b["deep"], b["hero_dark_a"], b["hero_dark_mid"], b["deep_dark"],
            FIELD_A, FIELD_MID]   # v11: the gradient field's own stops


def mint_for(b):
    """The shared mint (D-1910: the hue-174 move made for the green brand now sat beside the petrol; the shared value
    is 25 degrees from it and reads apart)."""
    return ACCENTS["mint"]


def hero_mid(hero_a, br, yellow):
    """The hero's middle stop (45 %): the accent darkened until white reads on it at 6:1, then moved toward the deep
    green ink: 30 % for cool accents, 12 % for the yellow family (yellow + green at 30 % is olive mud; it stays a
    bronze, a grade of gold)."""
    return hero_mid_of(hero_a, br["ink"], yellow)


def hero_mid_of(hero_a, ink, yellow):
    return mix(darken_until(hero_a, [WHITE], 6.0), ink, 0.12 if yellow else 0.30)


def accent_set(a, b_, br, light_fg=False, hero_a=None, yellow=False, given=None, what=""):
    """One area / role: accent pair, hero stops, tint, ink, button stops and its text."""
    hero_a = hero_a or a
    mid = hero_mid(hero_a, br, yellow)
    tr = triple(a, given, what)
    if light_fg:
        fg = br["deep"]
        ba, bb = a, b_
        if cr(bb, fg) < AA:
            bb = lighten_until(bb, [fg])
        if cr(ba, fg) < AA:
            ba = lighten_until(ba, [fg])
    else:
        fg = WHITE
        ba, bb = darken_until(a, [WHITE]), darken_until(b_, [WHITE])
    return {"a": a, "b": b_, "hero_a": hero_a, "hero_mid": mid, "tint": tr["tint"], "ink": tr["ink"],
            "tint_dark": tr["tint_dark"], "ink_dark": tr["ink_dark"], "btn_a": ba, "btn_b": bb, "btn_fg": fg}


def put_v11(d, br, hero_a, hero_mid, hero_end, btn_a, btn_b, fg, what):
    """The v11 hero stops and button of one area / role. A button stop under its floor (AA on btn_a, BTN_MID_FLOOR on
    btn_b) is darkened (white label) or lightened (deep label), hue kept, and listed in FIXED."""
    ink = WHITE if fg == "w" else br["deep"]
    out = []
    for stop, floor in ((btn_a, AA), (btn_b, BTN_MID_FLOOR)):
        used = stop
        if cr(stop, ink) < floor:
            used = darken_until(stop, [ink], floor) if fg == "w" else lighten_until(stop, [ink], floor)
            FIXED.append((f"{what} button stop", stop, used))
        out.append(used)
    d["hero_a"], d["hero_mid"] = hero_a, hero_mid
    d["btn_a"], d["btn_b"], d["btn_fg"] = out[0], out[1], ink
    if what.startswith("area"):   # every area names its end (brand.deep = the mode's deep end); roles have none
        d["hero_end"] = hero_end or br["deep"]


def build():
    FIXED.clear()
    br = brand()
    acc = dict(ACCENTS)
    acc["mint"] = mint_for(br)
    A = acc
    G = dict(ACCENT_GIVEN)

    accents = {k: triple(v, G[k], f"accent {k}") for k, v in acc.items()}
    P, PT, W, H = br["primary"], br["partner"], br["warm"], br["hot"]
    areas = {
        "home": accent_set(P, PT, br),   # starts on the logo green: the gold kicker reads on every stop
        "learn": accent_set(W, H, br, light_fg=True, yellow=True),
        "exam": accent_set(A["grape"], P, br, given=G["grape"]),
        "games": accent_set(A["grape"], A["pink"], br, given=G["grape"]),
        "store": accent_set(A["sun"], W, br, light_fg=True, yellow=True, given=G["sun"]),
        "quran": accent_set(A["mint"], QURAN_DEEP, br),
        "nahw": accent_set(A["lime"], A["mint"], br, light_fg=True, given=G["lime"]),
        "sched": accent_set(A["sky"], A["mint"], br, given=G["sky"]),
        "chat": accent_set(A["pink"], W, br, given=G["pink"]),
        "money": accent_set(A["sun"], A["mint"], br, light_fg=True, yellow=True, given=G["sun"]),
        "me": accent_set(P, A["grape"], br),
    }
    # D-2030: each area's own hero stops and button (learn's button IS the hot button)
    for n, (ha, hm, he, ba, bb, fg) in AREA_V11.items():
        put_v11(areas[n], br, ha, hm, he, ba, bb, fg, f"area {n}")
    # the brand areas take the brand tint and the light petrol ink in dark mode (D-1910)
    for n in ("home", "me"):
        areas[n]["tint"], areas[n]["ink_dark"] = br["primary_tint"], br["primary_ink_dark"]
    roles = {}
    for n, (a, b_, ha, ba, bb, fg, tones) in ROLE_V11.items():
        r = accent_set(a, b_, br)
        if tones:
            r["tint"], r["ink"], r["tint_dark"], r["ink_dark"] = tones
        # D-2031: the brand field with the role accent as the corner light
        put_v11(r, br, ha, br["field_mid"], None, ba, bb, fg, f"role {n}")
        roles[n] = r
    roles["admin"]["tint"], roles["admin"]["ink_dark"] = br["primary_tint"], br["primary_ink_dark"]
    subjects = {}
    for k, c in SUBJECTS.items():
        t = triple(c, SUBJECT_GIVEN.get(k), f"subject {k}")
        t["fg"] = WHITE if cr(c, WHITE) >= 3 else br["deep"]
        subjects[k] = t
    live_t = triple(LIVE, LIVE_GIVEN, "status live")
    live_t["tint_dark"], live_t["ink_dark"] = LIVE_DARK
    ok, warn = accents["mint"], accents["sun"]
    err = triple(ERROR)
    status = {
        "live": LIVE, "live_fill": darken_until(LIVE_FILL_SEED, [WHITE]), "live_tint": live_t["tint"], "live_ink": live_t["ink"],
        "live_tint_dark": live_t["tint_dark"], "live_ink_dark": live_t["ink_dark"],
        "ok": acc["mint"], "ok_tint": ok["tint"], "ok_ink": ok["ink"], "ok_tint_dark": ok["tint_dark"],
        "ok_ink_dark": ok["ink_dark"],
        "warn": acc["sun"], "warn_tint": warn["tint"], "warn_ink": warn["ink"], "warn_tint_dark": warn["tint_dark"],
        "warn_ink_dark": warn["ink_dark"],
        "lock": LOCK, "lock_ink": darken_until("#7C8CA3", [WHITE, mix(LOCK, WHITE, 0.6)]),
        "lock_dark": "#3A4046", "lock_ink_dark": "#A9B4C2",
        "error": ERROR, "error_ink": err["ink"], "error_tint": err["tint"], "error_tint_dark": err["tint_dark"],
        "error_ink_dark": err["ink_dark"],
        "live_a": LIVE_STOPS[0], "live_b": LIVE_STOPS[1], "live_c": LIVE_STOPS[2],
    }
    return {"v": 1, "brand": br, "accents": accents, "status": status, "areas": areas, "roles": roles,
            "subjects": subjects, "hero_inks": dict(HERO_INKS)}


def load_ref():
    """An optional comparison palette: `--ref <json>` ({"brand": {role: hex}, "areas": {area: {a, b, hero_a,
    hero_mid}}}), kept OUTSIDE this repository (D-1810: no other product's colour value lives here)."""
    if "--ref" not in sys.argv:
        return None
    with open(sys.argv[sys.argv.index("--ref") + 1], encoding="utf-8") as f:
        return json.load(f)


def checks(k):
    """(label, fg, bg, floor) for every pair that carries text."""
    br, st = k["brand"], k["status"]
    rows = [("text on page", br["text"], br["page"], AA), ("text on white", br["text"], WHITE, AA),
            ("muted on page", br["muted"], br["page"], AA), ("muted on white", br["muted"], WHITE, AA),
            ("muted on well", br["muted"], br["well"], AA), ("muted on primary tint", br["muted"], br["primary_tint"], AA),
            ("ink (navy role) on white", br["ink"], WHITE, AA),
            ("white on primary", WHITE, br["primary"], AA), ("white on ink", WHITE, br["ink"], AA),
            ("white on deep", WHITE, br["deep"], AA), ("white on hot", WHITE, br["hot"], AA),
            ("white on hero_flat", WHITE, br["hero_flat"], AA),
            # D-2027: the bright corner of the radial field carries only the large greeting / title (3:1)
            ("white on field_a (gradient hero / sidebar bright corner)", WHITE, br["field_a"], AA),
            ("warm_on_dark on field_a (the greeting, large, D-2024)", br["warm_on_dark"], br["field_a"], 3.0),
            ("white on field_mid", WHITE, br["field_mid"], AA),
            ("white on live_a (banner start)", WHITE, st["live_a"], AA),
            ("white on live_b (banner middle)", WHITE, st["live_b"], 3.0),
            # live_c is the banner's far end (stop 1 of 0 / .7 / 1): no text sits on it (D-2028)
            ("hot_fg on hot_a", br["hot_fg"], br["hot_a"], AA), ("hot_fg on hot_b", br["hot_fg"], br["hot_b"], AA),
            ("warm_on_dark on ink (kicker on a hero)", br["warm_on_dark"], br["ink"], AA),
            ("warm_on_dark on primary", br["warm_on_dark"], br["primary"], AA),
            ("warm_on_dark on deep", br["warm_on_dark"], br["deep"], AA),
            ("white on live_fill (count badge)", WHITE, st["live_fill"], AA),
            ("error on white", st["error"], WHITE, AA),
            ("error_ink on error tint", st["error_ink"], st["error_tint"], AA),
            ("lock_ink on white", st["lock_ink"], WHITE, AA)]
    # the heroes that draw the gold kicker (AppHero.kickerInk: every stop passes; the rest use the on-hero ink)
    # the gradient kit's bright corner carries the large greeting only: 3:1 (D-2024)
    for grp, n in GOLD_KICKER_HEROES:
        a = k[grp][n]
        rows.append((f"{grp[:-1]} {n} hero: greeting on the bright corner (large)", br["warm_on_dark"], a["hero_a"], 3.0))
        for stop, v in (("hero_mid", a["hero_mid"]), ("end (deep)", br["deep"])):
            rows.append((f"{grp[:-1]} {n} hero: gold kicker on {stop}", br["warm_on_dark"], v, AA))
    for i, v in enumerate((br["hero_dark_a"], br["hero_dark_mid"], br["deep_dark"])):
        rows += [(f"dark hero stop {i}: white", WHITE, v, AA), (f"dark hero stop {i}: kicker", br["warm_on_dark"], v, AA)]
    # D-1935: the orange selection on the side panel and its hover wash
    for v in side_surfaces(br):
        rows += [(f"nav_sel fill on side surface {v} (3:1)", br["nav_sel"], v, 3.0)] if v not in (FIELD_A, FIELD_MID) else []
        rows += [(f"on-hero ink on the nav_hover wash over {v}", WHITE, mix(v, br["nav_hover"], NAV_HOVER_ALPHA), AA),
                 (f"on-hero muted (90 %) on the nav_hover wash over {v}",
                  mix(mix(v, br["nav_hover"], NAV_HOVER_ALPHA), WHITE, 0.9), mix(v, br["nav_hover"], NAV_HOVER_ALPHA), AA)]
    rows += [("nav_sel_fg on nav_sel", br["nav_sel_fg"], br["nav_sel"], AA),
             ("glow_a (ring) on white (3:1)", br["glow_a"], WHITE, 3.0),
             ("cta_fg on cta", br["cta_fg"], br["cta"], AA), ("cta_fg on cta_hover", br["cta_fg"], br["cta_hover"], AA)]
    rows += [("text on dark card", DARK_TEXT, DARK_CARD, 7.0), ("text on page (body 7:1)", br["text"], br["page"], 7.0),
             ("primary_ink_dark on dark card (rings)", br["primary_ink_dark"], DARK_CARD, AA),
             ("primary ink on white (petrol button text)", br["primary_ink"], WHITE, AA),
             ("white on primary (button)", WHITE, br["primary"], AA)]
    for n in ("primary", "partner", "warm", "hot"):
        rows += [(f"{n}_ink on white", br[n + "_ink"], WHITE, AA), (f"{n}_ink on {n}_tint", br[n + "_ink"], br[n + "_tint"], AA),
                 (f"{n}_ink_dark on {n}_tint_dark", br[n + "_ink_dark"], br[n + "_tint_dark"], AA)]
    for n in ("live", "ok", "warn"):
        rows += [(f"{n}_ink on white", st[n + "_ink"], WHITE, AA), (f"{n}_ink on {n}_tint", st[n + "_ink"], st[n + "_tint"], AA),
                 (f"{n}_ink_dark on {n}_tint_dark", st[n + "_ink_dark"], st[n + "_tint_dark"], AA)]
    for n, t in k["accents"].items():
        rows += [(f"{n} ink on white", t["ink"], WHITE, AA), (f"{n} ink on tint", t["ink"], t["tint"], AA),
                 (f"{n} ink_dark on tint_dark", t["ink_dark"], t["tint_dark"], AA)]
    for grp in ("areas", "roles"):
        for n, a in k[grp].items():
            rows += [(f"{grp[:-1]} {n}: white on hero_mid", WHITE, a["hero_mid"], AA),
                     (f"{grp[:-1]} {n}: btn_fg on btn_a", a["btn_fg"], a["btn_a"], AA),
                     (f"{grp[:-1]} {n}: btn_fg on btn_b (middle stop)", a["btn_fg"], a["btn_b"],
                      BTN_MID_FLOOR),
                     (f"{grp[:-1]} {n}: ink on tint", a["ink"], a["tint"], AA)]
    for n, t in k["subjects"].items():
        rows += [(f"subject {n}: ink on tint", t["ink"], t["tint"], AA), (f"subject {n}: ink on white", t["ink"], WHITE, AA),
                 (f"subject {n}: fg on colour (cover label, large)", t["fg"], t["c"], 3.0),
                 (f"subject {n}: ink_dark on tint_dark", t["ink_dark"], t["tint_dark"], AA)]
    return rows


def md(k):
    br = k["brand"]
    ref = load_ref()
    out = []
    out.append("#### Brand roles\n")
    out.append("| Role (theme key `kit.brand.*`) | Value |" + (" Comparison |" if ref else "") + "\n|---|---|"
               + ("---|" if ref else ""))
    for key in ("ink", "deep", "primary", "primary_tint", "primary_ink", "partner", "partner_tint", "partner_ink", "warm",
                "warm_tint", "warm_ink", "hot", "hot_tint", "hot_ink", "hot_a", "hot_b", "hot_fg", "page", "text", "muted",
                "line", "well", "track", "field_edge", "top_bar", "warm_on_dark", "nav_sel", "nav_sel_fg", "nav_hover",
                "glow_a", "glow_b", "cta", "cta_hover", "cta_fg", "field_a", "field_mid", "deco_a", "deco_b",
                "avatar_a", "wood_a", "wood_b", "wood_edge", "wood_light", "wood_dark"):
        out.append(f"| `{key}` | `{br[key]}` |" + (f" `{ref['brand'].get(key, '')}` |" if ref else ""))
    out.append("\n#### Brand roles, dark mode\n")
    out.append("| Key | Value |\n|---|---|")
    for n in ("primary", "partner", "warm", "hot"):
        out.append(f"| `{n}_tint_dark` / `{n}_ink_dark` | `{br[n + '_tint_dark']}` / `{br[n + '_ink_dark']}` |")
    out.append("\n#### Accents (`kit.accents.<name>`)\n")
    out.append("| Accent | `c` | `tint` | `ink` | `tint_dark` | `ink_dark` | hue |\n|---|---|---|---|---|---|---|")
    for n, t in k["accents"].items():
        out.append(f"| {n} | `{t['c']}` | `{t['tint']}` | `{t['ink']}` | `{t['tint_dark']}` | `{t['ink_dark']}` | {hue(t['c'])} |")
    out.append("\n#### Status (`kit.status.*`)\n")
    out.append("| Key | Value |\n|---|---|")
    for key, v in k["status"].items():
        out.append(f"| `{key}` | `{v}` |")
    for grp, title in (("areas", "Areas (`kit.areas.<area>`), hero end stop = `hero_end`, else `kit.brand.deep`"),
                       ("roles", "Role accents (`kit.roles.<role>`)")):
        out.append(f"\n#### {title}\n")
        out.append("| | `a` | `b` | `hero_a` | `hero_mid` | `hero_end` | `tint` | `ink` | `btn_a` | `btn_b` | `btn_fg` |"
                   " `tint_dark` | `ink_dark` |\n|---|---|---|---|---|---|---|---|---|---|---|---|---|")
        for n, a in k[grp].items():
            out.append(f"| {n} | " + " | ".join(f"`{a.get(c, '-')}`" for c in (
                "a", "b", "hero_a", "hero_mid", "hero_end", "tint", "ink", "btn_a", "btn_b", "btn_fg", "tint_dark",
                "ink_dark")) + " |")
    if ref:
        out.append("\n#### Comparison areas\n")
        out.append("| | `a` | `b` | `hero_a` | `hero_mid` |\n|---|---|---|---|---|")
        for n, a in ref["areas"].items():
            out.append(f"| {n} | " + " | ".join(f"`{a[c]}`" for c in ("a", "b", "hero_a", "hero_mid")) + " |")
    out.append("\n#### Subjects (`kit.subjects.<key>`)\n")
    out.append("| Subject | `c` | `tint` | `ink` | `fg` | `tint_dark` | `ink_dark` |\n|---|---|---|---|---|---|---|")
    for n, t in k["subjects"].items():
        out.append(f"| {n} | `{t['c']}` | `{t['tint']}` | `{t['ink']}` | `{t['fg']}` | `{t['tint_dark']}` | `{t['ink_dark']}` |")
    out.append("\n#### Contrast (WCAG 2.1 ratio; floor 4.5 unless noted)\n")
    out.append("| Pair | fg | bg | ratio | floor | |\n|---|---|---|---|---|---|")
    for label, fg, bg, floor in checks(k):
        r = cr(fg, bg)
        out.append(f"| {label} | `{fg}` | `{bg}` | {r:.2f} | {floor} | {'ok' if r >= floor else 'FAIL'} |")
    if FIXED:
        out.append("\nDesign inks / button stops moved to reach their floor: "
                   + "; ".join(f"{w} `{a}` -> `{b}`" for w, a, b in FIXED) + ".")
    out.append(f"\nHues: brand green {hue(GREEN)}, partner {hue(br['partner'])}, mint (shared value) {hue(ACCENTS['mint'])}, "
               f"mint (this product) {hue(k['accents']['mint']['c'])}, lime {hue(ACCENTS['lime'])}, gold {hue(GOLD)}, "
               f"sun {hue(ACCENTS['sun'])}.")
    return "\n".join(out)


def main():
    k = build()
    if "--json" in sys.argv:
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "kit_palette.json")
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(k, f, indent=2)
            f.write("\n")
        print(path)
        return 0
    rows = checks(k)
    bad = [(l, fg, bg, cr(fg, bg), fl) for l, fg, bg, fl in rows if cr(fg, bg) < fl]
    if "--check" in sys.argv:
        for row in bad:
            print("FAIL %s: %s on %s = %.2f (< %s)" % row)
        print("%d pairs checked, %d under the floor" % (len(rows), len(bad)))
        return 1 if bad else 0
    sys.stdout.reconfigure(encoding="utf-8")
    print(md(k))
    return 0


if __name__ == "__main__":
    sys.exit(main())
