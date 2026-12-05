"""Compare a student-home golden with the design's reference PNG (docs/v11-home/PLAN.md, task F2).

  py -3.12 tool/redesign/ref_diff.py <golden.png> <ref.png> [--scale 2] [--colors] [--out file.png] [--window 30]

  golden  test/visual/redesign/sa/goldens/stu_home_full_{1360,390}_ar.png
  ref     D:/platform/redesign-ref/ref/student/001_StuHome_screen-home.{web,phone}.png
  --scale how many times larger the reference is than the golden (the phone PNG is 780 wide = 2, the web one 1).
          Default: ref width / golden width, rounded.

Measures every anchor (box edges, in the golden's px) on BOTH images by the strongest 1-px colour change near the
expected edge (median over sample lines), prints expected / ref / golden, and writes a side-by-side PNG (golden left,
reference right, expected boxes green, measured golden boxes red). Exit 1 when a golden edge differs from the
reference's by more than 2 px (or the edge exists in only one), and with --colors when a probe differs by more than 6
per channel (probes are for Alfaheem: NextBrain has its own palette). The page is chosen by width (web >= 1000).
Needs Pillow only. Text rasterisers differ, so a clean exit is the gate, not a pixel-equal image.
"""
import argparse
import statistics
import sys
from pathlib import Path

from PIL import Image, ImageDraw

# Web probes (x, y, hex) and anchors. box = (left, top, right, bottom); hline = (name, y, x0, x1) a horizontal edge.
WEB_PROBES = [("hero", 600, 200, "083B7A"), ("sidebar top", 1300, 30, "0F579B"), ("sidebar bottom", 1300, 500, "00184A"),
              ("live", 600, 400, "E94857"), ("page", 700, 452, "F3F8FD")]
WEB_BOXES = [("countdown", (28, 149, 218, 210)), ("stat first", (825, 230, 1072, 310)), ("stat last", (28, 230, 276, 310)),
             ("live", (28, 340, 1072, 442)), ("continue card", (386, 461, 1072, 683)), ("needs card", (28, 461, 368, 722))]
WEB_HLINES = [("top bar bottom", 68, 300, 800), ("hero bottom", 406, 4, 24), ("library top", 701, 420, 1040), ("today top", 740, 60, 340),
              ("sidebar active top", 78, 1130, 1320), ("sidebar active bottom", 122, 1130, 1320),
              ("user card top", 826, 1130, 1320), ("user card bottom", 880, 1130, 1320),
              ("countdown top", 149, 40, 200), ("countdown bottom", 210, 40, 200)]
PHONE_BOXES = [("live", (12, 152, 378, 314))]
PHONE_HLINES = [("top bar bottom", 58, 100, 300), ("hero bottom", 206, 3, 9), ("continue top", 329, 60, 330),
                ("continue bottom", 678, 60, 330), ("needs top", 696, 60, 330)]


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def edge(px, size, horizontal, pos, lo, hi, window, samples=7):
    """Boundary coordinate of the strongest colour change within +-window of `pos`, median over sample lines
    spread over [lo, hi) (along the edge). `horizontal`: the edge is a row boundary (scan down a column)."""
    w, h = size
    found = []
    for k in range(samples):
        t = lo + (hi - lo) * (k + 0.5) / samples
        best, at = 0, None
        for p in range(max(1, int(pos) - window), min((h if horizontal else w) - 1, int(pos) + window + 1)):
            a = px[int(t), p - 1] if horizontal else px[p - 1, int(t)]
            b = px[int(t), p] if horizontal else px[p, int(t)]
            d = sum(abs(a[i] - b[i]) for i in range(3))
            if d > best:
                best, at = d, p
        if at is not None and best >= 9:  # weaker than that is a gradient or noise, not an edge
            found.append(at)
    return statistics.median(found) if len(found) >= samples // 2 + 1 else None


def measure(img, boxes, hlines, window):
    px = img.load()
    out = {}
    for name, (l, t, r, b) in boxes:
        out[name + " left"] = edge(px, img.size, False, l, t + (b - t) * .2, t + (b - t) * .8, window)
        out[name + " top"] = edge(px, img.size, True, t, l + (r - l) * .2, l + (r - l) * .8, window)
        out[name + " right"] = edge(px, img.size, False, r, t + (b - t) * .2, t + (b - t) * .8, window)
        out[name + " bottom"] = edge(px, img.size, True, b, l + (r - l) * .2, l + (r - l) * .8, window)
    for name, y, x0, x1 in hlines:
        out[name] = edge(px, img.size, True, y, x0, x1, window)
    return out


def expected_of(boxes, hlines):
    e = {}
    for name, (l, t, r, b) in boxes:
        e.update({name + " left": l, name + " top": t, name + " right": r, name + " bottom": b})
    for name, y, _, _ in hlines:
        e[name] = y
    return e


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("golden")
    ap.add_argument("ref")
    ap.add_argument("--scale", type=float)
    ap.add_argument("--colors", action="store_true", help="fail on colour probes too (Alfaheem only)")
    ap.add_argument("--out")
    ap.add_argument("--window", type=int, default=30)
    ap.add_argument("--tol", type=float, default=2, help="edge tolerance in px")
    a = ap.parse_args()

    gold = Image.open(a.golden).convert("RGB")
    ref0 = Image.open(a.ref).convert("RGB")
    scale = a.scale or max(1, round(ref0.width / gold.width))
    ref = ref0 if scale == 1 else ref0.resize((round(ref0.width / scale), round(ref0.height / scale)), Image.LANCZOS)
    web = gold.width >= 1000
    boxes, hlines = (WEB_BOXES, WEB_HLINES) if web else (PHONE_BOXES, PHONE_HLINES)
    print(f"{'web' if web else 'phone'}: golden {gold.size}, ref {ref0.size} / {scale:g} = {ref.size}")

    fails = 0
    if web:
        print("colour probes (x, y): expected / ref / golden" + ("" if a.colors else "  [info only, use --colors to gate]"))
        for name, x, y, hx in WEB_PROBES:
            e, r, g = hexrgb(hx), ref.getpixel((x, y)), gold.getpixel((x, y))
            bad = max(abs(r[i] - g[i]) for i in range(3)) > 6
            fails += bool(bad and a.colors)
            print(f"  {name:15s} ({x},{y}) #{hx} / #{'%02X%02X%02X' % r} / #{'%02X%02X%02X' % g}  {'DIFF' if bad else 'ok'}")

    exp = expected_of(boxes, hlines)
    mr, mg = measure(ref, boxes, hlines, a.window), measure(gold, boxes, hlines, a.window)
    print("edges (px): expected / ref / golden")
    for k, e in exp.items():
        r, g = mr[k], mg[k]
        if r is None and g is None:
            note = "no edge in either"
        elif r is None or g is None:
            note = "DIFF (edge in one image only)"
            fails += 1
        else:
            d = g - r
            note = f"DIFF {d:+g}" if abs(d) > a.tol else "ok"
            if abs(g - e) >= a.window or abs(r - e) >= a.window:
                note += "  (at window limit)"
            fails += abs(d) > a.tol
            if abs(r - e) > a.tol:
                note += f"  (ref is {r - e:+g} off the plan)"
        print(f"  {k:24s} {e:>6} / {str(r):>6} / {str(g):>6}  {note}")

    H = max(gold.height, ref.height)
    sheet = Image.new("RGB", (gold.width + ref.width + 8, H), (255, 0, 255))
    sheet.paste(gold, (0, 0))
    sheet.paste(ref, (gold.width + 8, 0))
    d = ImageDraw.Draw(sheet)
    for name, (l, t, r, b) in boxes:
        d.rectangle((l, t, r, b), outline=(0, 200, 0))
        d.rectangle((gold.width + 8 + l, t, gold.width + 8 + r, b), outline=(0, 200, 0))
    for name, y, x0, x1 in hlines:
        d.line((x0, y, x1, y), fill=(0, 200, 0))
        d.line((gold.width + 8 + x0, y, gold.width + 8 + x1, y), fill=(0, 200, 0))
    out = Path(a.out) if a.out else Path("build/ref_diff") / (Path(a.golden).stem + "_vs_ref.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"side by side: {out}\n{'FAIL' if fails else 'OK'}: {fails} difference(s)")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
