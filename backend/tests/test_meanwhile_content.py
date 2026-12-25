"""backend/data/meanwhile.json: every line is a dated event from a lesson (docs/LEADERS_CONTRACT.md)."""
import json
import re

from app.config import BACKEND_DIR

DATA = BACKEND_DIR / "data"
ASSETS = BACKEND_DIR.parent / "app" / "assets"
YEARS = json.loads((DATA / "meanwhile.json").read_text("utf-8"))["years"]
TITLES = {p.stem: json.loads(p.read_text("utf-8")) for p in (DATA / "titles").glob("*.json")}
PLACES = [(y["year"], p) for y in YEARS for p in y["places"]]

# What each topic poster shows. A poster may only stand for these places.
POSTERS = {
    "american-revolution": {"United States"},
    "ancient-egypt": {"Egypt"},
    "ancient-india": {"India"},
    "black-death": {"Italy", "England", "London", "Marseille"},
    "british-empire": {"Britain", "London"},
    "cold-war": {"Berlin"},
    "french-revolution": {"Paris"},
    "great-depression": {"New York"},
    "green-revolution": {"India"},
    "indian-independence": {"India"},
    "industrial-revolution": {"England", "England and Wales"},
    "maratha-empire": {"India"},
    "ottoman-empire": {"Constantinople"},
    "renaissance": {"Italy"},
    "russian-revolution": {"Russia"},
    "sikh-history": {"Amritsar"},
    "space-history": {"United States"},
    "ww1": {"France"},
}
# How a lesson names the person in a portrait.
PEOPLE = {
    "cleopatra-vii": ("Cleopatra",),
    "julius-caesar": ("Julius Caesar",),
    "napoleon": ("Napoleon",),
    "ranjit-singh": ("Ranjit Singh",),
    "shivaji-maharaj": ("Shivaji",),
}


def strings(node):
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for v in node.values():
            yield from strings(v)
    elif isinstance(node, list):
        for v in node:
            yield from strings(v)


def lesson_text(ref):
    lesson = next(l for l in TITLES[ref["title_id"]]["lessons"] if l["index"] == ref["index"])
    return " ".join(strings(lesson["pages"]))


def mentions(year, text):
    """Every place the text states this year, each with whether it is an "around" date."""
    n = abs(year)
    if year < 0:  # "305 BCE", "48 BC", "305 to 303 BCE"
        pattern = rf"(?<![\d,]){n}(?=(?:\s*(?:to|and|or)\s*\d+)?\s*BCE?\b)"
    else:
        pattern = rf"(?<![\d,]){n}(?![\d,]*\d|\s*BC)"
    return [text[max(0, m.start() - 8):m.start()].lower().endswith("around ") for m in re.finditer(pattern, text)]


def test_years_are_in_order_and_there_are_enough():
    years = [y["year"] for y in YEARS]
    assert years == sorted(set(years))
    assert 15 <= len(years) <= 25


def test_each_year_has_two_to_four_different_places():
    for y in YEARS:
        names = [p["place"] for p in y["places"]]
        assert 2 <= len(names) <= 4 and len(set(names)) == len(names), y["year"]


def test_lines_are_short():
    for year, p in PLACES:
        assert 0 < len(p["text"]) <= 60, (year, p["text"])
        assert 0 < len(p["place"]) <= 20, (year, p["place"])


def test_the_lesson_exists_and_states_the_year():
    for year, p in PLACES:
        ref = p["lesson"]
        assert ref["title_id"] in TITLES, (year, ref)
        found = mentions(year, lesson_text(ref))
        assert found, (year, ref)
        # "Around" only when the lesson says so, and always when it only ever says so.
        says_around = "around" in p["text"].lower()
        assert (any(found) if says_around else not all(found)), (year, p["text"])


def test_pictures_match():
    for year, p in PLACES:
        kind, name = p["image"].split(":", 1)
        if kind == "leader":
            assert (ASSETS / "leaders" / f"{name}.webp").is_file(), p["image"]
            assert any(n in lesson_text(p["lesson"]) for n in PEOPLE[name]), (year, p["image"])
        elif kind == "scene":
            assert (ASSETS / "leader_scenes" / f"{name}.webp").is_file(), p["image"]
            assert name == "napoleon-egypt" and p["place"] == "Egypt", (year, p["image"])
        else:
            assert kind == "topic" and name in TITLES, p["image"]
            assert (ASSETS / "posters" / f"{name}.day.webp").is_file(), p["image"]
            assert p["place"] in POSTERS.get(name, set()), (year, p["place"], p["image"])
