"""Check the leader chapters, problems and pairs against docs/LEADERS_CONTRACT.md.

    python tools/validate_leaders.py [LEADERS_DIR]

Exit code: 0 no problems, 1 something failed. Standard library only.
"""

import json
import re
import sys
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEADERS = ROOT / "backend" / "data" / "leaders"
TITLES = ROOT / "backend" / "data" / "titles"
ASSETS = ROOT / "app" / "assets"
REVIEW = ROOT / "docs" / "review" / "leaders"

CHAPTERS = {
    "who": "Who {p} was",
    "rise": "How {p} won power",
    "keep": "How {p} kept it",
    "overcome": "What {p} overcame",
    "yours": "Make it yours",
}
TYPES = {"story", "choice", "reveal", "cost", "try"}
FIELDS = {"id", "type", "image", "title", "body", "big", "take", "options", "did", "lesson", "also"}
MAX_TITLE, MAX_BODY_WORDS, MAX_HOOK, MAX_BIG = 60, 45, 60, 24
MAX_TAKE_WORDS, MAX_OPTION, MAX_LINE, MAX_CELL = 25, 45, 90, 60
# In the owner's approved pictures, so its words stay.
APPROVED_LONG_TITLES = {"You hold the high ground at Austerlitz. Two armies are coming. What do you do?"}
QUOTES = re.compile("[\"\u201c\u201d\u201e\u00ab\u00bb]")
NUMBER = re.compile(r"\d+(?:,\d{3})*")
WORD_NUMBERS = {"4": "four", "5": "five", "10": "ten"}


def _squash(text):
    return " ".join(text.split())


@lru_cache(maxsize=None)
def title(title_id):
    path = TITLES / f"{title_id}.json"
    return json.loads(path.read_text("utf-8")) if path.is_file() else None


def lesson_text(ref):
    """The words of the lesson a reference names, or None when there is no such lesson."""
    if not isinstance(ref, dict) or set(ref) != {"title_id", "index"}:
        return None
    doc = title(ref["title_id"]) if isinstance(ref["title_id"], str) else None
    lessons = [l for l in doc["lessons"] if l["index"] == ref["index"]] if doc else []
    if not lessons:
        return None
    parts = [lessons[0]["heading"]]
    for page in lessons[0]["pages"]:
        parts.append(page["body"])
        parts += [b.get("text", "") for b in page["blocks"]]
    return _squash(" ".join(parts))


def _history(where, texts, ref, title_id=None, also=None):
    """The lessons exist, are about this leader, and hold every number the history uses."""
    out, sources = [], []
    for one in [ref] if also is None else [ref, also]:
        source = lesson_text(one)
        if source is None:
            return [f"{where}: lesson {one} does not exist"]
        if title_id and one["title_id"] != title_id:
            out.append(f"{where}: lesson is from {one['title_id']}, not {title_id}")
        sources.append(source)
    if also == ref:
        out.append(f"{where}: also names the same lesson")
    source = " ".join(sources)
    known = set(NUMBER.findall(source))
    for number in NUMBER.findall(" ".join(texts)):
        word = WORD_NUMBERS.get(number)
        if number not in known and not (word and re.search(rf"\b{word}\b", source)):
            named = " or ".join(str(r["index"]) for r in (ref, also) if r)
            out.append(f"{where}: {number} is not in lesson {named} of {ref['title_id']}")
    return out


def _plain(where, text):
    out = []
    if QUOTES.search(text):
        out.append(f"{where}: quotation marks")
    if "\u2014" in text or "\u2013" in text:
        out.append(f"{where}: long dash")
    if re.search(r"Shivaji(?! Maharaj)", text):
        out.append(f"{where}: write Shivaji Maharaj")
    if text != _squash(text):
        out.append(f"{where}: stray spaces")
    return out


def _image(where, image):
    kind, _, name = image.partition(":")
    folder = {"leader": "leaders", "scene": "leader_scenes"}.get(kind)
    if folder is None:
        return [f"{where}: image {image} is not leader: or scene:"]
    if not re.fullmatch(r"[a-z0-9-]+", name) or not (ASSETS / folder / f"{name}.webp").is_file():
        return [f"{where}: image {image} has no file"]
    return []


def check_card(where, card, title_id):
    missing = {"id", "type", "image", "title", "body", "lesson"} - set(card)
    if missing:
        return [f"{where}: missing {sorted(missing)}"]
    out = []
    if set(card) - FIELDS:
        out.append(f"{where}: unknown fields {sorted(set(card) - FIELDS)}")
    kind = card["type"]
    if kind not in TYPES:
        return out + [f"{where}: unknown type {kind}"]
    if not card["title"]:
        out.append(f"{where}: no title")
    if len(card["title"]) > MAX_TITLE and card["title"] not in APPROVED_LONG_TITLES:
        out.append(f"{where}: title over {MAX_TITLE} characters")
    if len(card["body"].split()) > MAX_BODY_WORDS:
        out.append(f"{where}: body over {MAX_BODY_WORDS} words")
    if not card["body"] and kind != "choice":
        out.append(f"{where}: no body")
    if len(card.get("big", "")) > MAX_BIG:
        out.append(f"{where}: big over {MAX_BIG} characters")
    if len(card.get("take", "").split()) > MAX_TAKE_WORDS:
        out.append(f"{where}: take over {MAX_TAKE_WORDS} words")
    if kind in ("reveal", "cost", "try") and not card.get("take"):
        out.append(f"{where}: a {kind} card needs a take")
    options = card.get("options", [])
    if kind == "choice":
        if len(options) != 3 or len(set(options)) != 3:
            out.append(f"{where}: a choice needs 3 different options")
        if any(not o or len(o) > MAX_OPTION for o in options):
            out.append(f"{where}: an option is empty or over {MAX_OPTION} characters")
        if type(card.get("did")) is not int or not 0 <= card["did"] < 3:
            out.append(f"{where}: did must be 0, 1 or 2")
        if card.get("take"):
            out.append(f"{where}: a choice gives no advice before the answer")
    elif "options" in card or "did" in card:
        out.append(f"{where}: only a choice has options and did")
    for text in (card["title"], card["body"], card.get("big", ""), card.get("take", ""), *options):
        out += _plain(where, text)
    out += _image(where, card["image"])
    out += _history(where, [card["title"], card["body"], card.get("big", "")], card["lesson"], title_id, card.get("also"))
    return out


def check_leader(leader_id, doc):
    missing = {"id", "title_id", "hook", "chapters", "sources"} - set(doc)
    if missing:
        return [f"{leader_id}: missing {sorted(missing)}"]
    out = []
    if doc["id"] != leader_id:
        out.append(f"{leader_id}: id is {doc['id']}")
    source_title = title(doc["title_id"])
    if source_title is None:
        return out + [f"{leader_id}: no title {doc['title_id']}"]
    if not 0 < len(doc["hook"]) <= MAX_HOOK:
        out.append(f"{leader_id}: hook empty or over {MAX_HOOK} characters")
    out += _plain(f"{leader_id} hook", doc["hook"])
    if [c["id"] for c in doc["chapters"]] != list(CHAPTERS):
        return out + [f"{leader_id}: chapters must be {', '.join(CHAPTERS)}"]
    names = [c["name"] for c in doc["chapters"]]
    if names not in [[n.format(p=p) for n in CHAPTERS.values()] for p in ("he", "she")]:
        out.append(f"{leader_id}: chapter names are not the fixed ones")
    count = dict.fromkeys(TYPES, 0)
    for chapter in doc["chapters"]:
        cards = chapter["cards"]
        where = f"{leader_id}.{chapter['id']}"
        if not 2 <= len(cards) <= 3:
            out.append(f"{where}: {len(cards)} cards, needs 2 or 3")
        if [c.get("id") for c in cards] != [f"{chapter['id']}-{n + 1}" for n in range(len(cards))]:
            out.append(f"{where}: card ids must be {chapter['id']}-1, -2, -3")
        for n, card in enumerate(cards):
            out += check_card(f"{leader_id}.{card.get('id')}", card, doc["title_id"])
            kind = card.get("type")
            if kind in count:
                count[kind] += 1
            before = cards[n - 1].get("type") if n else None
            after = cards[n + 1].get("type") if n + 1 < len(cards) else None
            if kind == "choice" and after != "reveal":
                out.append(f"{leader_id}.{card.get('id')}: a choice must be followed by its reveal")
            if kind == "reveal" and before != "choice":
                out.append(f"{leader_id}.{card.get('id')}: a reveal must follow a choice")
            if (kind == "try") and chapter["id"] != "yours":
                out.append(f"{leader_id}.{card.get('id')}: try cards belong in yours")
    if count["choice"] != 1 or count["cost"] != 1 or not 1 <= count["try"] <= 2:
        out.append(f"{leader_id}: needs 1 choice, 1 cost and 1 or 2 try cards")
    urls = {s["url"] for s in source_title["sources"]}
    if not doc["sources"]:
        out.append(f"{leader_id}: no sources")
    for s in doc["sources"]:
        if not s.get("name") or s.get("url") not in urls:
            out.append(f"{leader_id}: source {s} is not a source of {doc['title_id']}")
    return out


def _unique(where, ids):
    return [f"{where}: ids are not unique"] if len(set(ids)) != len(ids) else []


def check_problems(problems, ready):
    """`ready` maps the id of each written leader to its title id."""
    out = _unique("problems", [p["id"] for p in problems])
    for p in problems:
        where = f"problem {p['id']}"
        out += _plain(where, p["text"])
        if not 0 < len(p["text"]) <= MAX_TITLE:
            out.append(f"{where}: text empty or over {MAX_TITLE} characters")
        leaders = [m["leader_id"] for m in p["matches"]]
        if not 2 <= len(leaders) <= 3 or len(set(leaders)) != len(leaders):
            out.append(f"{where}: needs 2 or 3 different leaders")
        for m in p["matches"]:
            at = f"{where}, {m['leader_id']}"
            if m["leader_id"] not in ready:
                out.append(f"{at}: leader is not ready")
                continue
            if not 0 < len(m["line"]) <= MAX_LINE:
                out.append(f"{at}: line empty or over {MAX_LINE} characters")
            out += _plain(at, m["line"])
            out += _history(at, [m["line"]], m.get("lesson"), ready[m["leader_id"]], m.get("also"))
    return out


def check_pairs(pairs, known):
    out = _unique("pairs", [p["id"] for p in pairs])
    for p in pairs:
        where = f"pair {p['id']}"
        out += _plain(where, p["question"])
        if not 0 < len(p["question"]) <= MAX_TITLE:
            out.append(f"{where}: question empty or over {MAX_TITLE} characters")
        if p["a"] == p["b"] or not {p["a"], p["b"]} <= set(known):
            out.append(f"{where}: needs two known leaders")
        if not p["rows"]:
            out.append(f"{where}: no rows")
        for row in p["rows"]:
            for side in "ab":
                at = f"{where}, {row['label']}, {side}"
                if not 0 < len(row[side]) <= MAX_CELL:
                    out.append(f"{at}: empty or over {MAX_CELL} characters")
                out += _plain(at, row[side])
                out += _history(at, [row[side]], row.get(f"lesson_{side}"))
    return out


def check_review(leader_id, doc, text):
    """Every card is in the owner's review page as it is in the data, each with proof copied from its lesson."""
    out = []
    parts = re.split(r"^### `([a-z]+-\d)` ", text, flags=re.M)
    sections = dict(zip(parts[1::2], parts[2::2]))
    cards = {c["id"]: c for ch in doc["chapters"] for c in ch["cards"]}
    if list(sections) != list(cards):
        return [f"{leader_id} review: its cards are not the cards in the data"]
    for card_id, card in cards.items():
        where = f"{leader_id} review, {card_id}"
        for words in (card["title"], card["body"], card.get("take", ""), *card.get("options", [])):
            if words not in sections[card_id]:
                out.append(f"{where}: does not show: {words}")
        proof = re.findall(r"^> (.+)$", sections[card_id], flags=re.M)
        if not proof:
            out.append(f"{where}: no proving sentence")
        source = " ".join(lesson_text(card[k]) or "" for k in ("lesson", "also") if k in card)
        out += [f"{where}: not in the lesson: {p}" for p in proof if p not in source]
    return out


def check_all(folder=LEADERS, review=REVIEW):
    def read(name):
        return json.loads((folder / name).read_text("utf-8"))

    known = [l["id"] for l in read("_index.json")["leaders"]]
    out, ready = [], {}
    for path in sorted(folder.glob("[!_]*.json")):
        doc = read(path.name)
        if path.stem not in known:
            out.append(f"{path.stem}: not in _index.json")
        ready[path.stem] = doc.get("title_id")
        problems = check_leader(path.stem, doc)
        out += problems
        page = review / f"{path.stem}.md"
        if not page.is_file():
            out.append(f"{path.stem}: no review page")
        elif not problems:
            out += check_review(path.stem, doc, page.read_text("utf-8"))
    out += check_problems(read("_problems.json")["problems"], ready)
    out += check_pairs(read("_pairs.json")["pairs"], known)
    return out


def main(argv=None):
    args = sys.argv[1:] if argv is None else argv
    problems = check_all(Path(args[0]) if args else LEADERS)
    for p in problems:
        print("FAIL", p)
    print(f"{len(problems)} problems" if problems else "Leaders: all checks pass")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
