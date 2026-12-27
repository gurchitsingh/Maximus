"""backend/data/meanwhile.json: every line is a dated event from a lesson (docs/LEADERS_CONTRACT.md)."""
import json
import re

from app.config import BACKEND_DIR

DATA = BACKEND_DIR / "data"
ASSETS = BACKEND_DIR.parent / "app" / "assets"
YEARS = json.loads((DATA / "meanwhile.json").read_text("utf-8"))["years"]
TITLES = {p.stem: json.loads(p.read_text("utf-8")) for p in (DATA / "titles").glob("*.json")}
PLACES = [(y["year"], p) for y in YEARS for p in y["places"]]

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
            # A portrait only where that person is in the event.
            assert any(n in p["text"] for n in PEOPLE[name]), (year, p["image"])
            assert any(n in lesson_text(p["lesson"]) for n in PEOPLE[name]), (year, p["image"])
        elif kind == "scene":
            assert (ASSETS / "leader_scenes" / f"{name}.webp").is_file(), p["image"]
            assert name == "napoleon-egypt" and p["place"] == "Egypt", (year, p["image"])
        else:
            assert kind == "topic" and name in TITLES, p["image"]
            assert (ASSETS / "posters" / f"{name}.day.webp").is_file(), p["image"]
            # The small cover on the card is the topic the link reads.
            assert name == p["lesson"]["title_id"], (year, p["place"], p["image"])


def test_each_place_tells_its_own_event():
    # One lesson twice in a year is likely one event from two sides. In 48 BCE
    # the same lesson tells a battle and, later, a meeting.
    for y in YEARS:
        refs = [(p["lesson"]["title_id"], p["lesson"]["index"]) for p in y["places"]]
        assert y["year"] == -48 or len(refs) == len(set(refs)), y["year"]
    # Their only other line was the same event seen from elsewhere.
    assert not {1453, 1858} & {y["year"] for y in YEARS}
    assert [p["place"] for y in YEARS if y["year"] == 1947 for p in y["places"]] == [
        "India",
        "United States",
    ]


def test_apollo_7_was_the_first_apollo_crew_not_the_first_crew():
    (line,) = [p["text"] for _, p in PLACES if "Apollo 7" in p["text"]]
    assert "crewed Apollo flight" in line
