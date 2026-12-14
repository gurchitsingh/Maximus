"""Check that every quiz and feed item stays inside the story (the lesson text it cites).

Usage (from backend/):  python tools/check_quiz_grounding.py [<id> ...] | --all
Reads data/titles/<id>.json and data/drafts/<id>.quiz.json / .feed.json. Prints items to review. Exit 1 if any FAIL.

FAIL  the cited lesson does not exist, or the correct answer's numbers or names are missing from that lesson,
      or the correct answer fits a DIFFERENT lesson better than the cited one.
WARN  less than 65% of the explanation's content words appear in the cited lesson, or a distractor
      repeats the correct answer, or the prompt points outside the story ("today", "modern", "which of these is NOT").
"""
import json
import re
import sys
import unicodedata
from pathlib import Path

BACKEND = Path(__file__).resolve().parent.parent
STOP = set("the a an of in on at to for and or by with from as is was were be been it its this that these those which who whom what when where after before during into over under between about than then also their his her they he she them not no more most other such only one two".split())


def fold(s):
    s = unicodedata.normalize("NFKD", s)
    return "".join(c for c in s if not unicodedata.combining(c)).lower()


def words(s):
    return [w for w in re.findall(r"[a-z0-9][a-z0-9'\-]*", fold(s)) if w not in STOP]


GENERIC = {"united", "states", "allied", "allies", "german", "germany", "british", "britain", "world", "war", "empire", "roman", "rome"}


def key_tokens(s):
    """Numbers and capitalised names from the original text, accent-folded, possessives removed."""
    s = re.sub(r"[\u2019']s\b", "", s)
    nums = re.findall(r"\d[\d,\.]*\d|\d", s)
    names = re.findall(r"(?<!^)(?<![.!?]\s)\b[A-Z][\w\-]{2,}", s)
    out = {fold(t).strip(".,") for t in nums + names}
    return {t for t in out if t not in GENERIC and "-" not in t}


def has(tok, text):
    """Whole token, or its stem (Numidians matches Numidian)."""
    return tok in text or (not tok[0].isdigit() and len(tok) > 5 and tok[:-2] in text)


def supported(text, lesson_fold):
    return [t for t in key_tokens(text) if not has(t, lesson_fold)]


def check_title(tid):
    problems = []
    tfile = BACKEND / "data" / "titles" / f"{tid}.json"
    title = json.loads(tfile.read_text(encoding="utf-8"))
    bodies = {l["id"]: fold(l["body"]) for l in title["lessons"]}
    allfold = " ".join(bodies.values())
    qf = BACKEND / "data" / "drafts" / f"{tid}.quiz.json"
    if qf.exists():
        for i, q in enumerate(json.loads(qf.read_text(encoding="utf-8"))["quiz"]):
            tag = f"{tid} quiz #{i}"
            lid = q["lesson_id"]
            if lid not in bodies:
                problems.append(("FAIL", tag, "lesson id does not exist: " + lid))
                continue
            b = bodies[lid]
            ans = q["options"][q["correct_index"]]
            miss = supported(ans, b) + [n for n in key_tokens(q["explanation"]) if n[0].isdigit() and not has(n, b)]
            if miss:
                where = [l for l, t in bodies.items() if all(has(m, t) for m in miss)]
                if where and lid not in where:
                    problems.append(("FAIL", tag, f"answer facts are in {where[0]}, not the cited {lid}: {q['prompt'][:70]}"))
                elif not where:
                    problems.append(("FAIL", tag, f"not in any lesson: {sorted(miss)} | {q['prompt'][:70]}"))
                else:
                    problems.append(("WARN", tag, f"names or numbers not in cited lesson: {sorted(miss)}"))
            ew = words(q["explanation"])
            if ew:
                cov = sum(1 for w in ew if w in b) / len(ew)
                if cov < 0.65:
                    problems.append(("WARN", tag, f"only {cov:.0%} of the explanation is in the lesson: {q['prompt'][:70]}"))
            low = [o.lower() for o in q["options"]]
            if sum(1 for o in low if o in ans.lower() or ans.lower() in o) > 1:
                problems.append(("WARN", tag, "a distractor overlaps the correct answer"))
            if re.search(r"\b(today|nowadays|modern day|in your opinion)\b|which of (these|the following) is not", q["prompt"], re.I):
                problems.append(("WARN", tag, "prompt may point outside the story: " + q["prompt"][:80]))
    ff = BACKEND / "data" / "drafts" / f"{tid}.feed.json"
    if ff.exists():
        for j, f in enumerate(json.loads(ff.read_text(encoding="utf-8"))["feed_facts"]):
            tag = f"{tid} feed #{j}"
            lid = f["lesson_id"]
            if lid not in bodies:
                problems.append(("FAIL", tag, "lesson id does not exist: " + lid))
                continue
            miss = [t for t in key_tokens(f["text"]) if not has(t, bodies[lid])]
            if miss:
                problems.append(("FAIL" if not all(has(m, allfold) for m in miss) else "WARN", tag, f"names or numbers not in cited lesson: {sorted(miss)}"))
    return problems


def main(argv):
    drafts = BACKEND / "data" / "drafts"
    if "--all" in argv or not argv:
        ids = sorted({p.name.split(".")[0] for p in drafts.glob("*.quiz.json")})
    else:
        ids = argv
    fails = 0
    for tid in ids:
        probs = check_title(tid)
        f = sum(1 for p in probs if p[0] == "FAIL")
        fails += f
        print(f"== {tid}: {f} FAIL, {len(probs) - f} WARN")
        for sev, tag, msg in probs:
            print(f"  {sev} {tag}: {msg}")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
