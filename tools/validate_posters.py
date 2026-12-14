"""Check a folder of poster SVGs against docs/POSTER_SPEC.md.

    python tools/validate_posters.py [FOLDER] [--titles DIR] [--manifest-modes]

Exit code: 0 no failures (warnings allowed), 1 a file failed, 2 nothing to check.
"""

import argparse
import json
import re
import sys
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_BYTES = 40 * 1024
VARIANTS = ("day", "evening")
APP_BANNED = (
    "script",
    "foreignObject",
    "use",
    "defs",
    "linearGradient",
    "radialGradient",
    "pattern",
    "clipPath",
)
NAME = re.compile(r"^(?P<stem>.+?)(?:\.(?P<variant>day|evening))?\.svg$")


@dataclass
class Row:
    file: str
    size: int | None
    status: str  # PASS | WARN | FAIL
    notes: list[str]


def _css_problems(css):
    """Banned features written as CSS, in a style attribute or <style> text."""
    css = css.lower()
    found = []
    for pattern, problem in (
        (r"(?<![\w-])filter\s*:", "filter"),
        (r"(?<![\w-])mask(-image)?\s*:", "mask"),
        (r"blend-mode\s*:", "blend mode"),
        (r"font(-family)?\s*:|@import|@font-face", "font"),
        (r"data:image", "raster image"),
    ):
        if re.search(pattern, css):
            found.append(problem)
    return found


def check_svg(data):
    """Problems in one SVG's bytes; an empty list means clean."""
    if b"<!DOCTYPE" in data:
        return ["DOCTYPE not allowed"]
    try:
        root = ET.fromstring(data)
    except ET.ParseError as e:
        return [f"invalid XML (line {e.position[0]})"]

    found = []
    if root.tag.rsplit("}", 1)[-1] != "svg":
        found.append("root is not <svg>")
    box = root.get("viewBox")
    if box is None:
        found.append("no viewBox")
    else:
        try:
            _, _, w, h = (float(n) for n in re.split(r"[\s,]+", box.strip()))
            if w <= 0 or h <= 0:
                raise ValueError
        except ValueError:
            found.append("bad viewBox")

    for el in root.iter():
        tag = el.tag.rsplit("}", 1)[-1]
        if tag in ("image", "feImage"):
            found.append("raster image")
        elif tag == "filter":
            found.append("filter")
        elif tag == "mask":
            found.append("mask")
        elif tag in ("text", "tspan", "textPath"):
            found.append("text element")
        elif tag in ("font", "font-face"):
            found.append("font")
        elif tag == "style":
            found.append("<style> element")
            found += _css_problems(el.text or "")
        for key, value in el.attrib.items():
            key = key.rsplit("}", 1)[-1]
            if key == "class":
                found.append("CSS class")
            elif key in ("filter", "mask"):
                found.append(key)
            elif key == "font-family":
                found.append("font")
            elif key == "style":
                found += _css_problems(value)
            elif "data:image" in value.lower():
                found.append("raster image")
    return list(dict.fromkeys(found))


def app_test_problems(data):
    """Extra rules of app/test/core/widgets/poster_assets_test.dart."""
    try:
        root = ET.fromstring(data)
    except ET.ParseError:
        return []
    found = []
    if root.get("viewBox") not in (None, "0 0 200 300"):
        found.append('viewBox is not "0 0 200 300"')
    for el in root.iter():
        tag = el.tag.rsplit("}", 1)[-1]
        if tag in APP_BANNED:
            found.append(f"<{tag}>")
        for key, value in el.attrib.items():
            if key.rsplit("}", 1)[-1] == "href" or "url(" in value:
                found.append("url()/href")
    return [f"app test: {p}" for p in dict.fromkeys(found)]


def title_ids(titles_dir):
    return {
        json.loads(p.read_text(encoding="utf-8"))["id"]
        for p in Path(titles_dir).glob("*.json")
    }


def _one_file_modes(folder):
    """Ids the folder's manifest.json draws from a single <id>.svg."""
    path = folder / "manifest.json"
    if not path.exists():
        return set()
    manifest = json.loads(path.read_text(encoding="utf-8"))
    return {k for k, v in manifest.items() if v.get("mode") in ("wash", "single")}


def _manifest_ids(folder):
    path = folder / "manifest.json"
    if not path.exists():
        return set()
    return set(json.loads(path.read_text(encoding="utf-8")))


def check_folder(folder, titles_dir, manifest_modes=False):
    """One Row per SVG file, plus one per missing day or evening file."""
    folder = Path(folder)
    ids = title_ids(titles_dir)
    manifest_ids = _manifest_ids(folder)
    one_file = _one_file_modes(folder) if manifest_modes else set()
    files = {p.name: p for p in folder.glob("*.svg")}
    rows = []
    wanted = set()

    for name, path in files.items():
        match = NAME.match(name)
        stem, variant = match["stem"], match["variant"]
        data = path.read_bytes()
        problems = check_svg(data)
        if stem not in ids:
            problems.append(f"no title id '{stem}'")
        if stem not in one_file:
            wanted.update(f"{stem}.{v}.svg" for v in VARIANTS)
            if variant is None:
                problems.append("not a .day or .evening file")
        problems += app_test_problems(data)
        if stem not in manifest_ids:
            problems.append("not in manifest.json")
        warnings = []
        if len(data) > MAX_BYTES:
            warnings.append("over 40 KB")
        status = "FAIL" if problems else "WARN" if warnings else "PASS"
        problems = list(dict.fromkeys(problems)) + warnings
        rows.append(Row(name, len(data), status, problems))

    rows += [Row(n, None, "FAIL", ["missing"]) for n in wanted - files.keys()]
    return sorted(rows, key=lambda r: r.file)


def format_table(rows):
    width = max(len("file"), *(len(r.file) for r in rows))
    lines = [f"{'file':<{width}}  {'KB':>6}  result  notes"]
    for r in rows:
        size = "-" if r.size is None else f"{r.size / 1024:.1f}"
        line = f"{r.file:<{width}}  {size:>6}  {r.status:<6}  {', '.join(r.notes)}"
        lines.append(line.rstrip())
    counts = {s: sum(r.status == s for r in rows) for s in ("PASS", "WARN", "FAIL")}
    lines.append("")
    lines.append(", ".join(f"{n} {s}" for s, n in counts.items()))
    return "\n".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("folder", nargs="?", default=ROOT / "app/assets/posters")
    parser.add_argument("--titles", default=ROOT / "backend/data/titles")
    parser.add_argument(
        "--manifest-modes",
        action="store_true",
        help="accept <id>.svg for ids manifest.json marks wash or single",
    )
    args = parser.parse_args(argv)
    rows = check_folder(args.folder, args.titles, args.manifest_modes)
    if not rows:
        print(f"No SVG files in {args.folder}")
        return 2
    print(format_table(rows))
    return 1 if any(r.status == "FAIL" for r in rows) else 0


if __name__ == "__main__":
    sys.exit(main())
