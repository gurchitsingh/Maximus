"""Lesson format v2 (docs/LESSON_FORMAT.md, owner rules in docs/LESSON_FORMAT_RULES.md).

`expand_title(t)` fills defaults and builds the v1 fields of every v2 lesson (body, reading_minutes, image_ids,
source_ids) so the rest of the pipeline and the current app read v2 titles unchanged.
`check(t, characters, source_text)` runs the rules section 9 checks and returns FAILs and WARNs.

Standard library only: tools/validate_lessons.py imports it without the backend's settings.
"""
import json
import math
import re
import unicodedata
from dataclasses import dataclass, field
from pathlib import Path

MAX_LESSONS = 12
HEADING_MAX_WORDS = 6
PAGE_WORDS = (80, 170)       # FAIL outside
PAGE_TARGET = (100, 120)     # WARN outside
SENTENCE_MAX_WORDS = 20
PARAGRAPHS = (1, 2)
KEY_MAX_WORDS, KEY_SENTENCES = 30, (1, 2)
CONTEXT_MAX_WORDS, CONTEXT_SENTENCES = 60, (2, 3)
NAMES_PER_PAGE, TAG_MAX_WORDS = 3, 8
BRIEF_WORDS = (8, 25)
MINI_BANK = (4, 8)
FINAL_BANK = (10, 12)
ROLE_PAIRS = {"before_and_cause": "event_and_result", "situation_and_drive": "deeds_and_result"}
FIRST_ROLE = {"topic": "before_and_cause", "leader": "situation_and_drive", "thinker": "situation_and_drive"}
LEGEND_IDS = {"romulus", "sun-tzu", "chanakya"}
LEGEND_WORD = re.compile(r"\blegends?\b|\blegendary\b", re.I)
PERSON_TEXT = {"traits": ("name", "text"), "changes": ("text",), "odds_beaten": ("event", "why_impossible", "outcome"),
               "core_ideas": ("name", "text"), "use_today": ("text",)}
BLOCK_LABEL = {"key": "Key point", "context": "Behind the story"}
ACCORDING = "according to the lesson"
BANNED = [(re.compile(r"[()\[\]{}]"), "parentheses"), (re.compile(";"), "a semicolon"),
          (re.compile(r"\bhowever\b", re.I), '"however"'), (re.compile(r"\bnotably\b", re.I), '"notably"')]
MARKDOWN = re.compile(r"^\s*(#|>|- |\* |!\[)|\*\*|`|\]\(")
TEXT_IN_IMAGE = re.compile(r"\b(text|texts|words?|letters?|lettering|labels?|labelled|captions?|signs?|signage|"
                           r"writing|written|inscriptions?|inscribed|numbers?|numerals?|banner text)\b", re.I)
SLUG = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")


# ---------- text helpers ----------

def words(text: str) -> int:
    return len(text.split())


def paragraphs(body: str) -> list[str]:
    return [p.strip() for p in re.split(r"\n\s*\n", body.strip()) if p.strip()]


_SENT_END = re.compile(r"(?<!\bc)[.!?][\"”’']?\s+(?=[\"“‘']?[A-Z0-9])")


def sentences(text: str) -> list[str]:
    """Split on . ! ? followed by a capital or digit. "c. 753" stays whole; "in 31 BCE. Octavian" splits."""
    out, start = [], 0
    for m in _SENT_END.finditer(text):
        out.append(text[start:m.end()].strip())
        start = m.end()
    tail = text[start:].strip()
    return out + ([tail] if tail else [])


def fold(s: str) -> str:
    s = unicodedata.normalize("NFKD", s)
    return "".join(c for c in s if not unicodedata.combining(c)).lower()


def norm(s: str) -> str:
    """For quote matching: accent-folded, lower case, letters and digits only, single spaces."""
    return " ".join(re.sub(r"[^a-z0-9]+", " ", fold(s).replace("’", "'").replace("'", "")).split())


# Same method as the quiz grounding checker (backend/tools/check_quiz_grounding.py on content/quiz-drafts).
GENERIC = {"united", "states", "allied", "allies", "german", "germany", "british", "britain", "world", "war", "empire",
           "roman", "rome", "bce", "ce", "bc", "ad"}


def key_tokens(s: str) -> set[str]:
    """Numbers and capitalised names (not sentence-initial), accent-folded, possessives removed."""
    s = re.sub(r"[’']s\b", "", s)
    nums = re.findall(r"\d[\d,\.]*\d|\d", s)
    names = re.findall(r"(?<!^)(?<![.!?]\s)\b[A-Z][\w\-]{2,}", s)
    out = {fold(t).strip(".,") for t in nums + names}
    return {t for t in out if t not in GENERIC and "-" not in t}


def has(tok: str, text: str) -> bool:
    """Whole token, or its stem (Numidians matches Numidian)."""
    return tok in text or (not tok[0].isdigit() and len(tok) > 5 and tok[:-2] in text)


def reading_minutes(body: str) -> int:
    """CONTRACTS 2.2: max(1, ceil(words / 200)), image lines removed, `* # > -` treated as spaces."""
    text = "\n".join(l for l in body.split("\n") if not l.startswith("!["))
    return max(1, math.ceil(len(re.sub(r"[*#>\-]", " ", text).split()) / 200))


# ---------- building the v1 fields ----------

def is_v2(t: dict) -> bool:
    return t.get("lesson_format") == 2


def page_image_id(page: dict):
    img = page.get("image")
    return img.get("image_id") if isinstance(img, dict) else page.get("image_id")


def build_lesson(lesson: dict) -> dict:
    """A v2 lesson with body, reading_minutes, image_ids and source_ids built from its pages (LESSON_FORMAT 2.4)."""
    pages = lesson["pages"]
    image_ids = [i for i in (page_image_id(p) for p in pages) if i]
    parts = []
    for n, p in enumerate(pages):
        if n == 1 and len(image_ids) == 2:
            parts.append(f"![]({image_ids[1]})")
        parts += paragraphs(p["body"])
        parts += [f"> **{BLOCK_LABEL[b['type']]}.** {b['text']}" for b in p["blocks"]]
    body = "\n\n".join(parts)
    ids = {s for p in pages for s in p["source_ids"]}
    ids |= {s for p in pages for x in p["blocks"] + p["names"] for s in x["source_ids"]}
    return {**lesson, "body": body, "reading_minutes": reading_minutes(body), "image_ids": image_ids,
            "read_aloud_text": lesson.get("read_aloud_text"), "source_ids": sorted(ids)}


QUIZ_DEFAULTS = {"quiz_set": None, "page": None, "quote": None}


def expand_title(t: dict) -> dict:
    """Copy with lesson_format, lesson pages and quiz fields filled; v2 lessons built. Input is not changed."""
    v2 = is_v2(t)
    lessons = [build_lesson(l) if v2 else {**l, "pages": l.get("pages", [])} for l in t.get("lessons", [])]
    quiz = [{**QUIZ_DEFAULTS, **q} for q in t.get("quiz", [])]
    return {**t, "lesson_format": t.get("lesson_format", 1), "lessons": lessons, "quiz": quiz}


def wire_page(p: dict) -> dict:
    """The page as the API sends it: the image brief stays on the server (LESSON_FORMAT 3)."""
    return {"n": p["n"], "role": p["role"], "body": p["body"], "blocks": p["blocks"], "names": p["names"],
            "image_id": page_image_id(p), "source_ids": p["source_ids"]}


# ---------- inputs from data/ ----------

def load_characters(data_dir: Path) -> dict | None:
    f = Path(data_dir) / "characters.json"
    if not f.is_file():
        return None
    return {c["id"]: c for c in json.loads(f.read_text("utf-8-sig"))["characters"]}


def load_source_text(data_dir: Path, title_id: str) -> dict | None:
    f = Path(data_dir) / "source_text" / f"{title_id}.json"
    if not f.is_file():
        return None
    return json.loads(f.read_text("utf-8-sig"))["sources"]


def source_text_from_v1(t: dict) -> dict:
    """{source id: text} from a v1 title's lessons: image lines dropped, sub-headings kept as plain lines."""
    out: dict[str, list[str]] = {}
    for l in sorted(t["lessons"], key=lambda l: l["index"]):
        text = "\n".join(re.sub(r"^#+\s*", "", line) for line in l["body"].splitlines()
                         if not line.startswith("!["))
        for sid in l["source_ids"]:
            out.setdefault(sid, []).append(text.strip())
    return {sid: "\n\n".join(parts) for sid, parts in sorted(out.items())}


# ---------- checks ----------

@dataclass
class Result:
    title_id: str
    fails: list[str] = field(default_factory=list)
    warns: list[str] = field(default_factory=list)

    @property
    def ok(self) -> bool:
        return not self.fails

    def fail(self, where: str, msg: str):
        self.fails.append(f"{where}: {msg}")

    def warn(self, where: str, msg: str):
        self.warns.append(f"{where}: {msg}")


def check_characters(characters: dict, res: Result):
    for cid, c in characters.items():
        if not SLUG.match(cid):
            res.fail("characters.json", f"{cid!r} is not a slug")
        if "guru" in (c.get("name", "") + " " + cid).lower():
            res.fail("characters.json", f"{cid}: never depict a Sikh Guru (rules 11)")


def _banned(text: str) -> list[str]:
    return [label for rx, label in BANNED if rx.search(text)]


def _sentence_checks(where: str, text: str, res: Result):
    for s in sentences(text):
        if words(s) > SENTENCE_MAX_WORDS:
            res.fail(where, f"sentence of {words(s)} words (max {SENTENCE_MAX_WORDS}): {s[:60]}")


def _grounding(where: str, text: str, sids: list[str], source_text: dict | None, res: Result):
    if source_text is None:
        return
    cited = fold(" ".join(source_text.get(s, "") for s in sids))
    for s in sentences(text):
        miss = sorted(t for t in key_tokens(s) if not has(t, cited))
        if miss:
            res.warn(where, f"not in the cited source text: {miss} | {s[:60]}")


def _page_checks(lid: str, p: dict, t: dict, src_ids: set, image_ids: set, characters: dict | None,
                 source_text: dict | None, chipped: dict, res: Result):
    where = f"{lid} p{p['n']}"
    body, blocks, names = p["body"], p["blocks"], p["names"]

    paras = paragraphs(body)
    if not PARAGRAPHS[0] <= len(paras) <= PARAGRAPHS[1]:
        res.fail(where, f"{len(paras)} paragraphs (needs {PARAGRAPHS[0]} to {PARAGRAPHS[1]})")
    if any(MARKDOWN.search(line) for line in body.splitlines()):
        res.fail(where, "markdown in the body (plain text only)")

    n = words(body) + sum(words(b["text"]) for b in blocks)
    if not PAGE_WORDS[0] <= n <= PAGE_WORDS[1]:
        res.fail(where, f"{n} words (needs {PAGE_WORDS[0]} to {PAGE_WORDS[1]})")
    elif not PAGE_TARGET[0] <= n <= PAGE_TARGET[1]:
        res.warn(where, f"{n} words (target {PAGE_TARGET[0]} to {PAGE_TARGET[1]})")

    _sentence_checks(where, body, res)
    for label in _banned(body):
        res.fail(where, f"{label} in the body")

    if len(blocks) > 1:
        res.fail(where, f"{len(blocks)} blocks (max 1)")
    body_norm = norm(body)
    for b in blocks:
        bw, bs = words(b["text"]), len(sentences(b["text"]))
        if b["type"] == "key":
            if bw > KEY_MAX_WORDS or not KEY_SENTENCES[0] <= bs <= KEY_SENTENCES[1]:
                res.fail(where, f"key block {bw} words, {bs} sentences (max {KEY_MAX_WORDS} words, 1 to 2 sentences)")
        else:
            if p["n"] != 1:
                res.fail(where, "context block on page 2 (page 1 only)")
            if bw > CONTEXT_MAX_WORDS or not CONTEXT_SENTENCES[0] <= bs <= CONTEXT_SENTENCES[1]:
                res.fail(where, f"context block {bw} words, {bs} sentences (max {CONTEXT_MAX_WORDS} words, "
                                "2 to 3 sentences)")
        _sentence_checks(f"{where} {b['type']}", b["text"], res)
        for label in _banned(b["text"]):
            res.fail(where, f"{label} in the {b['type']} block")
        for s in sentences(b["text"]):
            if len(norm(s).split()) >= 4 and norm(s) in body_norm:
                res.fail(where, f"block sentence repeated in the body: {s[:60]}")

    if len(names) > NAMES_PER_PAGE:
        res.fail(where, f"{len(names)} name chips (max {NAMES_PER_PAGE})")
    for c in names:
        if words(c["tag"]) > TAG_MAX_WORDS:
            res.fail(where, f"name chip {c['name']!r}: tag of {words(c['tag'])} words (max {TAG_MAX_WORDS})")
        if c["name"] not in body:
            res.fail(where, f"name chip {c['name']!r} is not in the page body")
        for label in _banned(c["tag"]):
            res.fail(where, f"{label} in the name chip {c['name']!r}")
        if c["name"] in chipped:
            res.warn(where, f"name chip {c['name']!r} already chipped in {chipped[c['name']]}")
        chipped.setdefault(c["name"], where)

    for owner, ids in [("page", p["source_ids"])] + [(f"{b['type']} block", b["source_ids"]) for b in blocks] + \
                      [(f"chip {c['name']!r}", c["source_ids"]) for c in names]:
        if not ids:
            res.fail(where, f"{owner} has no source_ids")
        for s in ids:
            if s not in src_ids:
                res.fail(where, f"{owner} cites {s}, not a source of {t['id']}")

    img = p.get("image")
    if img:
        bw = words(img["scene_brief"])
        if not BRIEF_WORDS[0] <= bw <= BRIEF_WORDS[1]:
            res.fail(where, f"scene_brief of {bw} words (needs {BRIEF_WORDS[0]} to {BRIEF_WORDS[1]})")
        if TEXT_IN_IMAGE.search(img["scene_brief"] + " " + img["setting"]):
            res.fail(where, "image brief asks for text, letters or numbers (no text in images)")
        if characters is None:
            res.fail(where, "image brief but no backend/data/characters.json")
        else:
            for cid in img["characters"]:
                if cid not in characters:
                    res.fail(where, f"image character {cid!r} is not in characters.json")
                elif "guru" in (characters[cid].get("name", "") + " " + cid).lower():
                    res.fail(where, f"image character {cid!r}: never depict a Sikh Guru")
        if img["image_id"] and img["image_id"] not in image_ids:
            res.fail(where, f"image_id {img['image_id']} is not an image of {t['id']}")

    _grounding(where, body, p["source_ids"], source_text, res)
    for b in blocks:
        _grounding(f"{where} {b['type']}", b["text"], b["source_ids"], source_text, res)
    if source_text is not None:
        for c in names:
            cited = fold(" ".join(source_text.get(s, "") for s in c["source_ids"]))
            if fold(c["name"]) not in cited:
                res.warn(where, f"name chip {c['name']!r} not in its cited source text")


def _quiz_checks(t: dict, res: Result):
    lessons = {l["id"]: l for l in t["lessons"]}
    pair_of = {lid: (l["index"] - 1) // 2 for lid, l in lessons.items()}
    pairs = sorted(set(pair_of.values()))
    mini = {k: 0 for k in pairs}
    final_pairs, final_n = set(), 0
    key_used = {}
    for l in t["lessons"]:
        for p in l["pages"]:
            for n, b in enumerate(p["blocks"]):
                if b["type"] == "key":
                    key_used[(l["id"], p["n"], n)] = False

    for q in t["quiz"]:
        where = q["id"]
        missing = [k for k in ("quiz_set", "lesson_id", "page", "quote") if q.get(k) in (None, "")]
        if missing:
            res.fail(where, f"v2 question without {', '.join(missing)}")
            continue
        lesson = lessons.get(q["lesson_id"])
        if lesson is None:
            res.fail(where, f"lesson {q['lesson_id']} does not exist")
            continue
        page = next((p for p in lesson["pages"] if p["n"] == q["page"]), None)
        if page is None:
            res.fail(where, f"{q['lesson_id']} has no page {q['page']}")
            continue
        qn = norm(q["quote"])
        in_body = qn in norm(page["body"])
        in_blocks = [(n, b) for n, b in enumerate(page["blocks"]) if qn in norm(b["text"])]
        if not qn or not (in_body or in_blocks):
            res.fail(where, f"quote not found in {q['lesson_id']} page {q['page']}: {q['quote'][:60]}")
        for n, b in in_blocks:
            if b["type"] == "key":
                key_used[(lesson["id"], page["n"], n)] = True
            elif not in_body and ACCORDING not in q["prompt"].lower():
                res.fail(where, f'quotes the context block, so the prompt must say "{ACCORDING}"')
        page_text = fold(page["body"] + " " + " ".join(b["text"] for b in page["blocks"]))
        answer = q["options"][q["correct_index"]]
        miss = sorted(tok for tok in key_tokens(answer) if not has(tok, page_text))
        if miss:
            res.warn(where, f"correct answer names or numbers not on the cited page: {miss}")
        if q["quiz_set"] == "mini":
            mini[pair_of[lesson["id"]]] += 1
        else:
            final_n += 1
            final_pairs.add(pair_of[lesson["id"]])

    for k in pairs:
        if not MINI_BANK[0] <= mini[k] <= MINI_BANK[1]:
            res.fail(f"pair {k + 1}", f"mini bank has {mini[k]} questions (needs {MINI_BANK[0]} to {MINI_BANK[1]})")
    if not FINAL_BANK[0] <= final_n <= FINAL_BANK[1]:
        res.fail("final", f"final bank has {final_n} questions (needs {FINAL_BANK[0]} to {FINAL_BANK[1]})")
    for k in pairs:
        if k not in final_pairs:
            res.fail("final", f"no final question from pair {k + 1}")
    for (lid, n, _), used in key_used.items():
        if not used:
            res.warn(f"{lid} p{n}", "key block has no question quoting it")


def _person_checks(t: dict, source_text: dict | None, res: Result):
    """People titles (rules 3, TOPICS C): a person block, its claims grounded like lesson text when they cite the
    stored text, and a legendary or debated life says "legend" somewhere in its lessons."""
    p = t.get("person")
    if t["kind"] == "topic":
        return
    if not p:
        res.fail(t["id"], f"{t['kind']} title has no person block")
        return
    text_ids = {s["id"] for s in t["sources"] if s["role"] == "text"}
    for group, fields in PERSON_TEXT.items():
        for n, c in enumerate(p[group], 1):
            sids = [s for s in c["source_ids"] if s in text_ids]
            if sids:  # citations of other pages have no stored text to check against
                text = ". ".join(c[f] for f in fields if c.get(f))
                _grounding(f"person {group} {n}", text, sids, source_text, res)
    if t["id"] in LEGEND_IDS or p.get("legend_note"):
        said = any(LEGEND_WORD.search(pg["body"] + " " + " ".join(b["text"] for b in pg["blocks"]))
                   for l in t["lessons"] for pg in l["pages"])
        if not said:
            res.warn(t["id"], "legend_note is set but no lesson page labels the legend as legend")


def check(t: dict, characters: dict | None = None, source_text: dict | None = None) -> Result:
    """Rules section 9 on a v2 title in import form (the shape guaranteed by title-import.schema.json)."""
    res = Result(t.get("id", "?"))
    if not is_v2(t):
        return res
    if characters is not None:
        check_characters(characters, res)
    if source_text is None:
        res.warn(t["id"], "no stored source text (backend/data/source_text), grounding not checked")
    src_ids = {s["id"] for s in t["sources"]}
    image_ids = {i["id"] for i in t["images"]}
    if len(t["lessons"]) > MAX_LESSONS:
        res.fail(t["id"], f"{len(t['lessons'])} lessons (max {MAX_LESSONS})")
    chipped: dict = {}
    for l in t["lessons"]:
        lid = l["id"]
        if words(l["heading"]) > HEADING_MAX_WORDS:
            res.fail(lid, f"heading of {words(l['heading'])} words (max {HEADING_MAX_WORDS}): {l['heading']}")
        for label in _banned(l["heading"]):
            res.fail(lid, f"{label} in the heading")
        pages = l["pages"]
        if len(pages) != 2 or [p["n"] for p in pages] != [1, 2]:
            res.fail(lid, "needs exactly 2 pages, n 1 then 2")
            continue
        if ROLE_PAIRS.get(pages[0]["role"]) != pages[1]["role"]:
            res.fail(lid, f"page roles {pages[0]['role']} / {pages[1]['role']} are not a pair")
        elif pages[0]["role"] != FIRST_ROLE[t["kind"]]:
            first = FIRST_ROLE[t["kind"]]
            res.fail(lid, f"a {t['kind']} title uses page roles {first} / {ROLE_PAIRS[first]}, not {pages[0]['role']}")
        if sum(b["type"] == "context" for p in pages for b in p["blocks"]) > 1:
            res.fail(lid, "more than 1 context block")
        for p in pages:
            _page_checks(lid, p, t, src_ids, image_ids, characters, source_text, chipped, res)
    _person_checks(t, source_text, res)
    _quiz_checks(t, res)
    return res
