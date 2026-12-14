"""Turn a 2:3 PNG or JPG into a poster SVG that passes docs/POSTER_SPEC.md.

    python tools/png_to_poster_svg.py IMAGE [-o OUT.svg] [--colors 10] [--max-kb 40]
    python tools/png_to_poster_svg.py --pair DAY.png EVENING.png [-o STEM]

Needs: pip install vtracer pillow numpy   (Python 3.12+)

Steps: crop and resize to 2:3, quantize to N colours, trace each colour with
vtracer, merge tiny shapes, round coordinates to the 200 x 300 artboard, then
shrink (coarser rounding, bigger speckle filter, fewer colours) until the file
is under --max-kb. The output is checked with validate_posters.py and the tool
exits 1 if a rule breaks.

--pair traces the day image once and reuses the same shapes for the evening
file. Each palette slot gets the mean evening colour found under it, so both
SVGs have identical geometry and the same slot order, and differ only in fills.
The two images should be roughly aligned (same composition).

Exit code: 0 ok, 1 validation failed or could not shrink, 2 bad input.
"""

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_posters as vp  # noqa: E402

ART_W, ART_H = 200, 300
WORK_W, WORK_H = 400, 600  # raster size used for quantizing and tracing
# (decimals, speckle filter in work pixels, min bbox area in artboard units)
LADDER = [
    (1, 4, 0.3),
    (1, 6, 1.0),
    (0, 6, 1.0),
    (0, 8, 2.0),
    (0, 12, 4.0),
    (0, 16, 8.0),
    (0, 24, 16.0),
    (0, 32, 30.0),
    (0, 48, 60.0),
]
MIN_COLORS = 2

NUM = re.compile(r"-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?")
TOKEN = re.compile(r"[A-Za-z]|" + NUM.pattern)
ARGS = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "Z": 0}


class PosterError(Exception):
    pass


def _imaging():
    try:
        import numpy as np
        import vtracer
        from PIL import Image
    except ImportError as e:
        raise PosterError(f"{e}. Run: pip install vtracer pillow numpy") from e
    return np, vtracer, Image


# ---------------------------------------------------------------- raster side


def load_2x3(path):
    """RGB image centre-cropped to 2:3 and resized to the work size."""
    _, _, Image = _imaging()
    from PIL import ImageFilter

    try:
        im = Image.open(path)
        im = im.convert("RGBA")
    except OSError as e:
        raise PosterError(f"cannot read {path}: {e}") from e
    flat = Image.new("RGBA", im.size, (255, 255, 255, 255))
    im = Image.alpha_composite(flat, im).convert("RGB")
    w, h = im.size
    if abs(w / h - 2 / 3) > 0.15:
        print(f"warning: {path} is {w}x{h}, not close to 2:3; cropping", file=sys.stderr)
    if w * 3 > h * 2:  # too wide
        nw = round(h * 2 / 3)
        im = im.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
    else:  # too tall
        nh = round(w * 3 / 2)
        im = im.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
    im = im.resize((WORK_W, WORK_H), Image.LANCZOS)
    return im.filter(ImageFilter.MedianFilter(5))  # grain from image models


def quantize(im, colors):
    """(labels HxW int array, palette Nx3 uint8), slots sorted dark to light.

    PIL median cut gives the start; a few k-means passes keep small accents
    (a sun, a lit window) from being absorbed into big areas."""
    np, _, Image = _imaging()
    q = im.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    px = np.asarray(im, dtype=np.float64).reshape(-1, 3)
    start = np.asarray(q.getpalette()[: 3 * colors], dtype=np.float64).reshape(-1, 3)
    used = np.unique(np.asarray(q))
    pal = start[used]

    def assign(centres):
        d = ((px[:, None, :] - centres[None, :, :]) ** 2).sum(axis=2)
        return d.argmin(axis=1)

    for _ in range(6):
        lab = assign(pal)
        for k in range(len(pal)):
            m = lab == k
            if m.any():
                pal[k] = px[m].mean(axis=0)
    lab = assign(pal)
    present = np.unique(lab)
    pal = pal[present]
    remap = np.zeros(len(start) + 1, dtype=np.int64)
    remap[present] = np.arange(len(present))
    lab = remap[lab]
    order = np.argsort(pal @ np.array([0.299, 0.587, 0.114]), kind="stable")
    inverse = np.empty_like(order)
    inverse[order] = np.arange(len(order))
    labels = inverse[lab].reshape(np.asarray(im).shape[:2])
    return labels, pal[order].round().astype(np.uint8)


def slot_colors(labels, im, n):
    """Mean colour of `im` under each label slot (the evening palette)."""
    np, _, _ = _imaging()
    px = np.asarray(im, dtype=np.float64)
    out = np.zeros((n, 3))
    for k in range(n):
        mask = labels == k
        out[k] = px[mask].mean(axis=0) if mask.any() else (0, 0, 0)
    return out.round().astype(np.uint8)


def hexcolor(rgb):
    return "#{:02x}{:02x}{:02x}".format(*(int(v) for v in rgb))


def trace(labels, palette, speckle):
    """vtracer shapes as [(slot, [subpaths])], bottom layer first.

    A subpath is a list of (command, [absolute points]) in work pixels."""
    np, vtracer, _ = _imaging()
    rgb = palette[labels]
    rgba = np.dstack([rgb, np.full(labels.shape, 255, dtype=np.uint8)])
    cfg = vtracer.Config(
        filter_speckle=speckle,
        color_precision=8,
        layer_difference=1,
        corner_threshold=60,
        length_threshold=4.0,
        path_precision=2,
    )
    svg = cfg.convert_pixels(rgba.tobytes(), labels.shape[1], labels.shape[0])
    lookup = {hexcolor(c).lower(): i for i, c in enumerate(palette)}
    pal = palette.astype(int)
    shapes = []
    for d, fill in re.findall(r'<path d="([^"]+)" fill="(#[0-9A-Fa-f]{6})"', svg):
        slot = lookup.get(fill.lower())
        if slot is None:  # nearest palette colour
            c = np.array([int(fill[i : i + 2], 16) for i in (1, 3, 5)])
            slot = int(((pal - c) ** 2).sum(axis=1).argmin())
        shapes.append((slot, parse_path(d)))
    return shapes


# ------------------------------------------------------------------ path side


def parse_path(d):
    """Path data to subpaths of absolute (cmd, points); M L H V C Z, either case."""
    tokens = TOKEN.findall(d)
    subpaths, cur = [], None
    x = y = sx = sy = 0.0
    i, cmd = 0, None
    while i < len(tokens):
        if tokens[i].isalpha():
            cmd = tokens[i]
            i += 1
            if cmd in "Zz":
                if cur is not None:
                    cur.append(("Z", []))
                    subpaths.append(cur)
                    cur = None
                x, y = sx, sy
                continue
        elif cmd is None:
            raise PosterError("path data starts with a number")
        up = cmd.upper()
        if up not in ARGS:
            raise PosterError(f"unsupported path command {cmd!r}")
        need = ARGS[up]
        vals = [float(t) for t in tokens[i : i + need]]
        if len(vals) < need:
            raise PosterError("truncated path data")
        i += need
        rel = cmd.islower()
        if up == "M":
            nx, ny = (x + vals[0], y + vals[1]) if rel else (vals[0], vals[1])
            if cur is not None:
                subpaths.append(cur)
            cur = [("M", [(nx, ny)])]
            x, y, sx, sy = nx, ny, nx, ny
            cmd = "l" if rel else "L"  # extra pairs after M are lines
        elif up in "LHV":
            if up == "H":
                nx, ny = (x + vals[0] if rel else vals[0]), y
            elif up == "V":
                nx, ny = x, (y + vals[0] if rel else vals[0])
            else:
                nx, ny = (x + vals[0], y + vals[1]) if rel else (vals[0], vals[1])
            cur.append(("L", [(nx, ny)]))
            x, y = nx, ny
        else:  # C
            pts = [
                ((x + vals[k], y + vals[k + 1]) if rel else (vals[k], vals[k + 1]))
                for k in (0, 2, 4)
            ]
            cur.append(("C", pts))
            x, y = pts[2]
    if cur is not None:
        subpaths.append(cur)
    return subpaths


def _num(v, decimals):
    s = f"{round(v, decimals):.{decimals}f}" if decimals else str(int(round(v)))
    if "." in s:
        s = s.rstrip("0").rstrip(".")
    if s.startswith("0."):
        s = s[1:]
    elif s.startswith("-0."):
        s = "-" + s[2:]
    return "0" if s in ("", "-0", "-") else s


def _bbox_area(subpaths):
    pts = [p for sp in subpaths for _, ps in sp for p in ps]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    return (max(xs) - min(xs)) * (max(ys) - min(ys))


def emit_path(subpaths, scale, decimals):
    out = []
    for sp in subpaths:
        last = None
        for cmd, pts in sp:
            nums = " ".join(
                f"{_num(px * scale, decimals)} {_num(py * scale, decimals)}" for px, py in pts
            )
            if cmd == "Z":
                out.append("Z")
            elif cmd == last == "C":
                out.append(" " + nums)
            else:
                out.append(cmd + nums)
            last = cmd
    return "".join(out)


def build_svg(shapes, fills, decimals, min_area):
    """One SVG string. Tiny shapes are dropped (the layer below shows through)
    and neighbouring shapes of the same slot become one <path>."""
    scale = ART_W / WORK_W
    keep = [(s, sp) for s, sp in shapes if _bbox_area(sp) * scale * scale >= min_area]
    merged = []
    for slot, sp in keep:
        if merged and merged[-1][0] == slot:
            merged[-1][1].extend(sp)
        else:
            merged.append((slot, list(sp)))
    body = "".join(
        f'<path fill="{fills[slot]}" d="{emit_path(sp, scale, decimals)}"/>' for slot, sp in merged
    )
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {ART_W} {ART_H}">{body}</svg>\n'


# ------------------------------------------------------------------- pipeline


def convert(day_im, evening_im=None, colors=10, max_kb=40):
    """(day_svg, evening_svg or None, info). Raises PosterError if too big."""
    max_bytes = int(max_kb * 1024)
    for n in range(colors, MIN_COLORS - 1, -1):
        labels, pal = quantize(day_im, n)
        day_fills = [hexcolor(c) for c in pal]
        eve_fills = None
        if evening_im is not None:
            eve_fills = [hexcolor(c) for c in slot_colors(labels, evening_im, len(pal))]
        traces = {}
        for decimals, speckle, min_area in LADDER:
            if speckle not in traces:
                traces[speckle] = trace(labels, pal, speckle)
            day = build_svg(traces[speckle], day_fills, decimals, min_area)
            eve = build_svg(traces[speckle], eve_fills, decimals, min_area) if eve_fills else None
            if max(len(day.encode()), len(eve.encode()) if eve else 0) <= max_bytes:
                info = dict(colors=len(pal), decimals=decimals, speckle=speckle, min_area=min_area)
                return day, eve, info
    raise PosterError(f"cannot get under {max_kb} KB even with {MIN_COLORS} colours")


def check(svg, max_kb):
    """(problems, warnings) from validate_posters.py's rules for one SVG."""
    data = svg.encode()
    problems = vp.check_svg(data)
    warnings = vp.app_test_warnings(data)
    if len(data) > int(max_kb * 1024):
        problems.append(f"over {max_kb} KB")
    if len(data) < vp.MIN_BYTES:
        warnings.append(f"under 15 KB ({len(data) / 1024:.1f} KB), the validator's minimum")
    return problems, warnings


def report(path, svg, max_kb):
    problems, warnings = check(svg, max_kb)
    status = "FAIL" if problems else "WARN" if warnings else "PASS"
    print(f"{status}  {path}  {len(svg.encode()) / 1024:.1f} KB  {'; '.join(problems + warnings)}".rstrip())
    return not problems


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("image", nargs="?", help="PNG or JPG, 2:3")
    ap.add_argument("--pair", nargs=2, metavar=("DAY", "EVENING"), help="day and evening images")
    ap.add_argument("-o", "--out", help="output .svg (single) or file stem (--pair)")
    ap.add_argument("--colors", type=int, default=10, help="palette size, default 10")
    ap.add_argument("--max-kb", type=float, default=40, help="size limit in KB, default 40")
    args = ap.parse_args(argv)
    if bool(args.image) == bool(args.pair):
        ap.error("give IMAGE or --pair DAY EVENING, not both or neither")
    if not 2 <= args.colors <= 255:
        ap.error("--colors must be 2 to 255")
    if args.max_kb <= 0 or args.max_kb > 40:
        ap.error("--max-kb must be above 0 and at most 40 (the app's hard limit)")

    try:
        if args.pair:
            day_path, eve_path = map(Path, args.pair)
            day_im, eve_im = load_2x3(day_path), load_2x3(eve_path)
            stem = Path(args.out) if args.out else day_path.with_suffix("")
            if stem.suffix == ".day":
                stem = stem.with_suffix("")
            day, eve, info = convert(day_im, eve_im, args.colors, args.max_kb)
            outputs = [(stem.parent / f"{stem.name}.day.svg", day), (stem.parent / f"{stem.name}.evening.svg", eve)]
        else:
            src = Path(args.image)
            day, _, info = convert(load_2x3(src), None, args.colors, args.max_kb)
            out = Path(args.out) if args.out else src.with_suffix(".svg")
            outputs = [(out, day)]
    except PosterError as e:
        print(f"error: {e}", file=sys.stderr)
        return 2 if "cannot read" in str(e) or "pip install" in str(e) else 1

    ok = True
    for path, svg in outputs:
        path.write_text(svg, encoding="utf-8")
        ok &= report(path, svg, args.max_kb)
    print(f"{info['colors']} colours, {info['decimals']} decimals, speckle {info['speckle']}")
    if not ok:
        print("FAILED validation: see FAIL lines above", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
