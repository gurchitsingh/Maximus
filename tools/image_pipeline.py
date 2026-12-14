"""Turn a folder of PNG/JPG images into optimised WebP files plus a manifest.json.

    python tools/image_pipeline.py FOLDER --kind lesson|leader [--out DIR]
        [--dry-run] [--allow-transparency] [--quality N] [--max-kb N]
        [--width N] [--height N] [--min-width N] [--min-height N]

Needs Pillow (with WebP support), which is not in tools/requirements.txt.
See docs/IMAGE_PIPELINE.md.

Exit code: 0 all good, 1 at least one file failed (nothing is written),
2 usage error or no images found.
"""

import argparse
import hashlib
import io
import json
import os
import re
import sys
from dataclasses import dataclass, replace
from pathlib import Path

try:
    from PIL import Image, ImageOps
except ImportError:  # pragma: no cover - exercised by hand
    sys.exit("image_pipeline needs Pillow: pip install Pillow")

SOURCE_SUFFIXES = {".png", ".jpg", ".jpeg"}
ASPECT_TOLERANCE = 0.02
QUALITY_STEP = 5
MANIFEST_NAME = "manifest.json"
STATE_NAME = ".image_pipeline_state.json"
PIPELINE_VERSION = 1  # bump to force a re-encode of every file

SLUG = r"[a-z0-9]+(?:-[a-z0-9]+)*"
NAME_PATTERNS = {
    "lesson": re.compile(rf"^(?P<title>{SLUG})_(?P<lesson>\d+)_(?P<page>\d+)$"),
    "leader": re.compile(rf"^(?P<leader>{SLUG})$"),
}
NAME_HINTS = {
    "lesson": "<title-id>_<lesson>_<page>, e.g. ancient-greece_2_5",
    "leader": "<leader-id>, e.g. julius-caesar",
}


@dataclass(frozen=True)
class Settings:
    kind: str
    width: int
    height: int
    quality: int
    min_quality: int
    max_bytes: int
    min_width: int
    min_height: int
    allow_transparency: bool = False

    def fingerprint(self):
        """Everything that changes the encoded bytes or the pass/fail result."""
        data = {k: v for k, v in self.__dict__.items()}
        data["version"] = PIPELINE_VERSION
        return json.dumps(data, sort_keys=True)


DEFAULTS = {
    "lesson": Settings("lesson", 900, 1200, 80, 40, 150 * 1024, 450, 600),
    "leader": Settings("leader", 800, 1200, 80, 40, 120 * 1024, 400, 600),
}


@dataclass
class Result:
    file: str
    status: str = "FAIL"  # CONVERT | UNCHANGED | FAIL
    problems: list = None
    entry: dict = None
    data: bytes = None  # encoded bytes still to be written
    quality: int = None
    sha256: str = None

    def __post_init__(self):
        if self.problems is None:
            self.problems = []


def check_name(kind, stem):
    """A problem string, or None when the file name stem is valid for the kind."""
    if NAME_PATTERNS[kind].match(stem):
        return None
    return f"name '{stem}' does not match {NAME_HINTS[kind]}"


def has_transparency(img):
    """True when the image really uses transparency (an opaque alpha band does not count)."""
    if img.mode in ("RGBA", "LA", "PA", "La", "RGBa"):
        return img.getchannel("A").getextrema()[0] < 255
    if "transparency" in img.info:
        if img.mode == "P":
            return img.convert("RGBA").getchannel("A").getextrema()[0] < 255
        return True
    return False


def check_geometry(size, s):
    """Problems with the source size and aspect ratio."""
    w, h = size
    problems = []
    if w < s.min_width or h < s.min_height:
        problems.append(f"too small: {w}x{h}, minimum {s.min_width}x{s.min_height}")
    target = s.width / s.height
    off = abs((w / h) / target - 1)
    if off > ASPECT_TOLERANCE + 1e-9:
        problems.append(
            f"aspect {w / h:.3f} is {off:.1%} from {s.width}:{s.height} "
            f"({target:.3f}); limit {ASPECT_TOLERANCE:.0%}"
        )
    return problems


def prepare(img, s):
    """Crop to the exact ratio, shrink to the target size (never enlarge), fix the mode."""
    w, h = img.size
    target = s.width / s.height
    if w / h > target:
        new_w = round(h * target)
        left = (w - new_w) // 2
        img = img.crop((left, 0, left + new_w, h))
    else:
        new_h = round(w / target)
        top = (h - new_h) // 2
        img = img.crop((0, top, w, top + new_h))
    if img.width > s.width:
        img = img.resize((s.width, s.height), Image.LANCZOS)
    keep_alpha = s.allow_transparency and has_transparency(img)
    return img.convert("RGBA" if keep_alpha else "RGB")


def quality_ladder(s):
    """Qualities to try, best first, stepping down to min_quality."""
    ladder = list(range(s.quality, s.min_quality - 1, -QUALITY_STEP)) or [s.quality]
    if ladder[-1] > s.min_quality:
        ladder.append(s.min_quality)
    return ladder


def encode(img, s):
    """(bytes, quality) for the first quality that fits, else (smallest bytes, None)."""
    smallest = None
    for q in quality_ladder(s):
        buf = io.BytesIO()
        img.save(buf, "WEBP", quality=q, method=6)
        data = buf.getvalue()
        if len(data) <= s.max_bytes:
            return data, q
        smallest = data
    return smallest, None


def file_sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def read_json(path, default):
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return default


def write_if_changed(path, data):
    """Write bytes atomically unless the file already holds exactly them."""
    path = Path(path)
    if path.exists() and path.read_bytes() == data:
        return False
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_bytes(data)
    os.replace(tmp, path)
    return True


def dump_json(obj):
    return (json.dumps(obj, indent=2, sort_keys=True) + "\n").encode("utf-8")


def find_sources(folder):
    return sorted(
        (p for p in Path(folder).iterdir() if p.is_file() and p.suffix.lower() in SOURCE_SUFFIXES),
        key=lambda p: p.name,
    )


def process(path, s, out_dir, state):
    """Validate one source and, when needed, encode it. Writes nothing."""
    res = Result(file=path.name)
    name_problem = check_name(s.kind, path.stem)
    if name_problem:
        res.problems.append(name_problem)
    try:
        with Image.open(path) as opened:
            opened.load()
            img = ImageOps.exif_transpose(opened)
            res.problems += check_geometry(img.size, s)
            if has_transparency(img) and not s.allow_transparency:
                res.problems.append("has transparency (use --allow-transparency to keep it)")
            if res.problems:
                return res
            res.sha256 = file_sha256(path)
            out_name = path.stem + ".webp"
            out_path = out_dir / out_name
            prev = state.get(path.stem)
            if (
                prev
                and prev.get("kind") == s.kind
                and prev.get("source_sha256") == res.sha256
                and prev.get("settings") == s.fingerprint()
                and out_path.is_file()
                and out_path.stat().st_size == prev.get("bytes")
            ):
                with Image.open(out_path) as done:
                    width, height = done.size
                res.status = "UNCHANGED"
                res.quality = prev.get("quality")
                res.entry = entry_for(path, s.kind, out_name, prev["bytes"], width, height)
                return res
            prepared = prepare(img, s)
    except Exception as exc:  # Pillow raises many types for bad files
        res.problems.append(f"cannot read image: {exc}")
        return res

    data, quality = encode(prepared, s)
    if quality is None:
        res.problems.append(
            f"{s.max_bytes / 1024:.0f} KB limit not met: {len(data) / 1024:.1f} KB "
            f"at quality {s.min_quality}"
        )
        return res
    res.status = "CONVERT"
    res.data = data
    res.quality = quality
    res.entry = entry_for(path, s.kind, path.stem + ".webp", len(data), *prepared.size)
    return res


def entry_for(path, kind, out_name, nbytes, width, height):
    return {
        "id": path.stem,
        "kind": kind,
        "path": out_name,
        "bytes": nbytes,
        "width": width,
        "height": height,
        "source": path.name,
    }


def format_table(rows):
    """Plain-text table of (file, problem) rows."""
    head = ("FILE", "PROBLEM")
    width = max([len(head[0])] + [len(r[0]) for r in rows])
    lines = [f"{head[0]:<{width}}  {head[1]}", f"{'-' * width}  {'-' * 7}"]
    lines += [f"{f:<{width}}  {p}" for f, p in rows]
    return "\n".join(lines)


def build_settings(args):
    s = DEFAULTS[args.kind]
    overrides = {
        "width": args.width,
        "height": args.height,
        "quality": args.quality,
        "min_width": args.min_width,
        "min_height": args.min_height,
    }
    if args.max_kb is not None:
        overrides["max_bytes"] = round(args.max_kb * 1024)
    s = replace(s, allow_transparency=args.allow_transparency,
                **{k: v for k, v in overrides.items() if v is not None})
    base = DEFAULTS[args.kind]
    if abs((s.width / s.height) / (base.width / base.height) - 1) > 1e-3:
        raise ValueError(
            f"--width/--height {s.width}x{s.height} breaks the {args.kind} ratio "
            f"{base.width}:{base.height}"
        )
    if not 1 <= s.quality <= 100 or not 1 <= s.min_quality <= s.quality:
        raise ValueError("quality must be 1-100 and at least the minimum quality (40)")
    if min(s.width, s.height, s.min_width, s.min_height, s.max_bytes) <= 0:
        raise ValueError("sizes and --max-kb must be positive")
    return s


def parse_args(argv):
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    p.add_argument("folder", help="folder holding the PNG/JPG sources (not searched recursively)")
    p.add_argument("--kind", choices=sorted(DEFAULTS), required=True)
    p.add_argument("--out", help="output folder (default: FOLDER/webp)")
    p.add_argument("--dry-run", action="store_true", help="validate and report, write nothing")
    p.add_argument("--allow-transparency", action="store_true", help="keep alpha instead of failing")
    p.add_argument("--quality", type=int, help="starting WebP quality (default 80)")
    p.add_argument("--max-kb", type=float, help="size limit in KB (lesson 150, leader 120)")
    p.add_argument("--width", type=int, help="output width (lesson 900, leader 800)")
    p.add_argument("--height", type=int, help="output height (lesson 1200, leader 1200)")
    p.add_argument("--min-width", type=int, help="smallest accepted source width")
    p.add_argument("--min-height", type=int, help="smallest accepted source height")
    return p.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    try:
        s = build_settings(args)
    except ValueError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    folder = Path(args.folder)
    if not folder.is_dir():
        print(f"error: {folder} is not a folder", file=sys.stderr)
        return 2
    sources = find_sources(folder)
    if not sources:
        print(f"No PNG/JPG files in {folder}")
        return 2

    out_dir = Path(args.out) if args.out else folder / "webp"
    state_path = out_dir / STATE_NAME
    manifest_path = out_dir / MANIFEST_NAME
    state = read_json(state_path, {})

    results = [process(p, s, out_dir, state) for p in sources]
    seen = {}
    for r in results:  # a.png and a.jpg would both want a.webp
        stem = Path(r.file).stem
        if stem in seen:
            r.problems.append(f"same id as {seen[stem]}")
            r.status = "FAIL"
        else:
            seen[stem] = r.file

    failed = [r for r in results if r.problems or r.status == "FAIL"]
    prefix = "DRY RUN: " if args.dry_run else ""
    print(f"{prefix}{s.kind} images from {folder} -> {out_dir}")
    for r in results:
        if r in failed:
            continue
        note = "unchanged" if r.status == "UNCHANGED" else f"quality {r.quality}"
        verb = {"CONVERT": "would convert" if args.dry_run else "converted",
                "UNCHANGED": "skipped"}[r.status]
        e = r.entry
        print(f"  {verb:<13} {r.file} -> {e['path']}  {e['width']}x{e['height']}  "
              f"{e['bytes'] / 1024:.1f} KB  ({note})")

    if failed:
        rows = [(r.file, problem) for r in failed for problem in r.problems]
        print("\n" + format_table(rows))

    converted = sum(r.status == "CONVERT" and r not in failed for r in results)
    unchanged = sum(r.status == "UNCHANGED" and r not in failed for r in results)
    ok = [r for r in results if r not in failed]
    total = sum(r.entry["bytes"] for r in ok)

    if not failed and not args.dry_run:
        out_dir.mkdir(parents=True, exist_ok=True)
        for r in ok:
            if r.status == "CONVERT":
                tmp = out_dir / (r.entry["path"] + ".tmp")
                tmp.write_bytes(r.data)
                os.replace(tmp, out_dir / r.entry["path"])
        keep_state = {k: v for k, v in state.items() if v.get("kind") != s.kind}
        for r in ok:
            keep_state[r.entry["id"]] = {
                "kind": s.kind,
                "source_sha256": r.sha256 or state[r.entry["id"]]["source_sha256"],
                "settings": s.fingerprint(),
                "bytes": r.entry["bytes"],
                "quality": r.quality,
            }
        old = read_json(manifest_path, [])
        others = [e for e in old if isinstance(e, dict) and e.get("kind") != s.kind]
        entries = sorted(others + [r.entry for r in ok], key=lambda e: (e["kind"], e["id"]))
        write_if_changed(manifest_path, (json.dumps(entries, indent=2) + "\n").encode("utf-8"))
        write_if_changed(state_path, dump_json(keep_state))

    print(f"\n{prefix}Summary: {len(results)} found, {converted} "
          f"{'to convert' if args.dry_run else 'converted'}, {unchanged} unchanged, "
          f"{len(failed)} failed; {total / 1024:.1f} KB of WebP")
    if failed:
        print("FAILED: nothing was written. Fix the files above and run again.")
        return 1
    if args.dry_run:
        print("Dry run: nothing was written.")
    else:
        print(f"Manifest: {manifest_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
