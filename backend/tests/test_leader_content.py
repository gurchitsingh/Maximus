"""The written leader chapters pass tools/validate_leaders.py, and the validator catches what it should."""
import copy
import importlib.util
import json
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("validate_leaders", ROOT / "tools" / "validate_leaders.py")
v = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(v)

WRITTEN = ["cleopatra-vii", "marcus-aurelius", "napoleon", "shivaji-maharaj"]


def load(name):
    return json.loads((v.LEADERS / f"{name}.json").read_text("utf-8"))


def card(doc, card_id):
    return next(c for ch in doc["chapters"] for c in ch["cards"] if c["id"] == card_id)


def test_all_content_passes():
    assert v.check_all() == []


@pytest.mark.parametrize("leader_id", WRITTEN)
def test_leader_is_served_with_five_chapters(client, leader_id):
    r = client.get(f"/v1/leaders/{leader_id}")
    assert r.status_code == 200
    assert len(r.json()["chapters"]) == 5


def test_problems_and_pairs_are_complete():
    problems = {p["id"] for p in load("_problems")["problems"]}
    assert len(problems) == 7 and {"speaking", "disrespected", "failed", "outsider"} <= problems
    assert len(load("_pairs")["pairs"]) == 3


@pytest.mark.parametrize("card_id, change, message", [
    ("who-1", {"title": "x" * 61}, "title over"),
    ("who-1", {"body": "word " * 45 + "word"}, "body over"),
    ("who-1", {"body": "He said \u201cno\u201d."}, "quotation marks"),
    ("who-1", {"body": "He was born in 1234."}, "1234 is not in lesson"),
    ("who-1", {"lesson": {"title_id": "napoleon", "index": 99}}, "does not exist"),
    ("who-1", {"lesson": {"title_id": "ww1", "index": 1}}, "lesson is from ww1"),
    ("who-1", {"image": "scene:nowhere"}, "has no file"),
    ("who-1", {"image": "topic:napoleon"}, "is not leader: or scene:"),
    ("who-1", {"type": "poem"}, "unknown type"),
    ("keep-1", {"options": ["One", "Two"]}, "3 different options"),
    ("keep-1", {"did": 3}, "did must be"),
    ("keep-2", {"type": "story"}, "followed by its reveal"),
    ("keep-3", {"type": "story"}, "1 cost"),
    ("yours-1", {"take": ""}, "needs a take"),
])
def test_validator_catches_a_bad_card(card_id, change, message):
    doc = copy.deepcopy(load("napoleon"))
    card(doc, card_id).update(change)
    assert any(message in p for p in v.check_leader("napoleon", doc))


def test_a_second_lesson_proves_what_the_first_does_not():
    doc = load("napoleon")
    two = card(doc, "overcome-1")
    assert two["also"] == {"title_id": "napoleon", "index": 5}
    match = next(m for p in load("_problems")["problems"] if p["id"] == "failed"
                 for m in p["matches"] if m["leader_id"] == "napoleon")
    assert match["also"] == two["also"]
    two["big"] = "13 December"
    assert v.check_leader("napoleon", doc) == []
    del two["also"]
    assert any("13 is not in lesson 4" in p for p in v.check_leader("napoleon", doc))


@pytest.mark.parametrize("also, message", [
    ({"title_id": "napoleon", "index": 99}, "does not exist"),
    ({"title_id": "ww1", "index": 1}, "lesson is from ww1"),
    ({"title_id": "napoleon", "index": 4}, "same lesson"),
])
def test_validator_catches_a_bad_second_lesson(also, message):
    doc = load("napoleon")
    card(doc, "overcome-1")["also"] = also
    assert any(message in p for p in v.check_leader("napoleon", doc))


def test_validator_catches_a_short_chapter_and_a_wrong_order():
    doc = load("napoleon")
    doc["chapters"][0]["cards"].pop()
    assert any("needs 2 or 3" in p for p in v.check_leader("napoleon", doc))
    doc["chapters"].reverse()
    assert any("chapters must be" in p for p in v.check_leader("napoleon", doc))


def test_validator_keeps_the_respectful_name():
    doc = load("shivaji-maharaj")
    card(doc, "who-1")["body"] = "Shivaji was born in a hill fort."
    assert any("write Shivaji Maharaj" in p for p in v.check_leader("shivaji-maharaj", doc))


def test_validator_catches_bad_problems_and_pairs():
    problems = load("_problems")["problems"]
    problems[0]["matches"] = [{**problems[0]["matches"][0], "leader_id": "ashoka"}]
    found = v.check_problems(problems, {i: load(i)["title_id"] for i in WRITTEN})
    assert any("2 or 3 different leaders" in p for p in found) and any("not ready" in p for p in found)
    pairs = load("_pairs")["pairs"]
    del pairs[0]["rows"][0]["lesson_a"]
    assert any("does not exist" in p for p in v.check_pairs(pairs, ["ashoka", *WRITTEN]))


def test_review_page_must_match_the_data():
    doc, page = load("napoleon"), (v.REVIEW / "napoleon.md").read_text("utf-8")
    assert v.check_review("napoleon", doc, page) == []
    assert v.check_review("napoleon", doc, page.replace("> He was 26 years old.", "> He was 27 years old."))
    card(doc, "who-2")["body"] = "Changed later."
    assert v.check_review("napoleon", doc, page)
