"""Lesson format v2 validator (docs/LESSON_FORMAT_RULES.md section 9, docs/LESSON_FORMAT.md section 6).

Run from the repo root:
    backend\\.venv\\Scripts\\python tools\\validate_lessons.py                 every lesson_format 2 title
    backend\\.venv\\Scripts\\python tools\\validate_lessons.py roman-history   one or more ids
    ... --quiet                                                        FAILs only, no WARN lines

Reads backend/data/titles/<id>.json, backend/data/characters.json and backend/data/source_text/<id>.json.
Exit 1 if any FAIL (a FAIL blocks merge, and publish gate G11), 2 if a named title is missing or not v2.
The checks live in backend/ingest/lesson_format.py so the publish gate runs the same code.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "backend" / "data"
sys.path.insert(0, str(ROOT / "backend"))
from ingest import lesson_format  # noqa: E402


def run(ids: list[str], quiet: bool = False) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    titles = DATA / "titles"
    if ids:
        paths = [titles / f"{i}.json" for i in ids]
        missing = [p.name for p in paths if not p.is_file()]
        if missing:
            print(f"no title file: {', '.join(missing)}")
            return 2
    else:
        paths = sorted(titles.glob("*.json"))
    characters = lesson_format.load_characters(DATA)
    fails, checked = 0, 0
    for path in paths:
        t = json.loads(path.read_text("utf-8-sig"))
        if not lesson_format.is_v2(t):
            if ids:
                print(f"== {t.get('id', path.stem)}: not lesson_format 2, nothing to check")
                return 2
            continue
        checked += 1
        res = lesson_format.check(t, characters, lesson_format.load_source_text(DATA, t["id"]))
        fails += len(res.fails)
        print(f"== {res.title_id}: {len(res.fails)} FAIL, {len(res.warns)} WARN")
        for m in res.fails:
            print(f"  FAIL {m}")
        if not quiet:
            for m in res.warns:
                print(f"  WARN {m}")
    if not checked:
        print("no lesson_format 2 titles yet")
    return 1 if fails else 0


if __name__ == "__main__":
    args = sys.argv[1:]
    sys.exit(run([a for a in args if not a.startswith("--")], quiet="--quiet" in args))
