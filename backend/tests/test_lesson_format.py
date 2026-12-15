"""Lesson format v2 (docs/LESSON_FORMAT.md): schema, built fields, validator checks, gate G11, import and API."""
import copy
import json

import pytest

from app.models import Lesson, QuizQuestion, Title
from ingest import gate, lesson_format as lf
from ingest.cli import main as cli_main
from ingest.import_title import ImportRefused, import_title
from tests.conftest import SAMPLES, schema_errors

TID = "pilot-test"
SRC = f"{TID}.s01"
CHARACTERS = {"hannibal": {"id": "hannibal", "name": "Hannibal", "kind": "person", "look": "general"}}


def body(topic: str, n: int = 8) -> str:
    """n sentences of 13 words, as two paragraphs."""
    s = [f"Sentence number {i} tells the reader one plain fact about the {topic} story." for i in range(1, n + 1)]
    return " ".join(s[: n // 2]) + "\n\n" + " ".join(s[n // 2:])


def page(n: int, topic: str, blocks=None, names=None, image=None) -> dict:
    return {"n": n, "role": "before_and_cause" if n == 1 else "event_and_result", "body": body(topic),
            "blocks": blocks or [], "names": names or [], "image": image, "source_ids": [SRC]}


def lesson(i: int) -> dict:
    p1 = page(1, f"city{i}", blocks=[{"type": "context", "text": "The founders feared their neighbours. That fear "
                                      "shaped every later choice they made.", "source_ids": [SRC]}],
              names=[{"name": "Sentence", "tag": "a test word", "source_ids": [SRC]}],
              image={"scene_brief": "Hannibal stands on a snowy mountain pass with his tired soldiers",
                     "characters": ["hannibal"], "setting": "Alpine pass", "image_id": None})
    p2 = page(2, f"city{i}", blocks=[{"type": "key", "text": "The key fact was that the city stood on a river ford.",
                                      "source_ids": [SRC]}])
    return {"id": f"{TID}.l{i:02d}", "title_id": TID, "index": i, "heading": f"The city grows {i}",
            "read_aloud_text": None, "pages": [p1, p2]}


def question(k: int, lesson_n: int, quiz_set: str, page_n: int = 1, quote: str = "Sentence number 1 tells the reader",
             prompt: str = "Which fact does the lesson give?") -> dict:
    return {"id": f"{TID}.q{k:03d}", "title_id": TID, "lesson_id": f"{TID}.l{lesson_n:02d}",
            "prompt": f"{prompt} {k}", "options": ["One plain fact", "Two", "Three", "Four"], "correct_index": 0,
            "explanation": "The lesson says so.", "difficulty": "easy", "status": "needs_check", "review_note": None,
            "quiz_set": quiz_set, "page": page_n, "quote": quote}


def make_title() -> dict:
    """A valid v2 title: 2 lessons (1 pair), 5 mini questions, 10 final ones."""
    roman = json.loads((SAMPLES / "roman-history.json").read_text("utf-8"))
    t = {k: roman[k] for k in ("kind", "name", "subtitle", "poster_lines", "group", "era", "region", "period_start",
                               "period_end", "themes", "bg", "tint", "lettering", "brief", "linked_title_ids", "rank")}
    quiz = [question(k, 1 + k % 2, "mini") for k in range(1, 5)]
    quiz.append(question(5, 2, "mini", page_n=2, quote="the city stood on a river ford"))
    quiz += [question(k, 1 + k % 2, "final") for k in range(6, 16)]
    t.update(id=TID, status="draft", brief="A test title for the lesson format.", poster_image_id=None, hero_image_id=None, lesson_format=2,
             lessons=[lesson(1), lesson(2)], images=[], quiz=quiz, feed_facts=[], person=None,
             sources=[{"id": SRC, "title": "Test (Wikipedia)", "url": "https://en.wikipedia.org/wiki/Test",
                       "publisher": "Wikipedia", "role": "text", "license": "CC BY-SA 4.0", "confidence": None}])
    return t


def fails(t: dict, characters=CHARACTERS, source_text=None) -> list[str]:
    return lf.check(t, characters, source_text).fails


# ---------- valid fixture ----------

def test_fixture_is_valid_import_and_passes_every_check():
    t = make_title()
    assert schema_errors(t, "title-import.schema.json") == []
    assert gate.g1_errors(t) == []
    res = lf.check(t, CHARACTERS, None)
    assert res.fails == []
    assert any("no stored source text" in w for w in res.warns)


def test_build_lesson_fields():
    x = lf.expand_title(make_title())
    l1 = x["lessons"][0]
    assert l1["body"].count("\n\n") == 5  # 2 paragraphs + block, twice
    assert "> **Behind the story.** The founders feared" in l1["body"]
    assert "> **Key point.** The key fact was" in l1["body"]
    assert l1["image_ids"] == [] and l1["source_ids"] == [SRC]
    assert l1["reading_minutes"] == lf.reading_minutes(l1["body"]) == 2
    assert x["lesson_format"] == 2
    assert gate.BAD_LINE.search(l1["body"]) is None  # the built body stays inside the CONTRACTS 2.2 subset


def test_built_body_places_second_page_image_inline():
    t = make_title()
    t["images"] = [copy.deepcopy(json.loads((SAMPLES / "roman-history.json").read_text("utf-8"))["images"][0])]
    t["images"][0].update(id=f"{TID}.i01", title_id=TID)
    t["images"].append({**t["images"][0], "id": f"{TID}.i02"})
    t["lessons"][0]["pages"][0]["image"]["image_id"] = f"{TID}.i01"
    t["lessons"][0]["pages"][1]["image"] = {**t["lessons"][0]["pages"][0]["image"], "image_id": f"{TID}.i02"}
    l1 = lf.expand_title(t)["lessons"][0]
    assert l1["image_ids"] == [f"{TID}.i01", f"{TID}.i02"]
    assert f"![]({TID}.i02)" in l1["body"]
    assert gate.g1_errors(t) == []


def test_v1_titles_get_defaults_and_keep_their_body():
    roman = json.loads((SAMPLES / "roman-history.json").read_text("utf-8"))
    del roman["lesson_format"]
    for l in roman["lessons"]:
        del l["pages"]
    for q in roman["quiz"]:
        del q["quiz_set"], q["page"], q["quote"]
    assert schema_errors(roman, "title-import.schema.json") == []  # old files stay valid
    x = lf.expand_title(roman)
    assert x["lesson_format"] == 1 and all(l["pages"] == [] for l in x["lessons"])
    assert all(q["quote"] is None for q in x["quiz"])
    assert [l["body"] for l in x["lessons"]] == [l["body"] for l in roman["lessons"]]
    assert lf.check(roman).ok and lf.check(roman).warns == []  # v1: nothing to check


# ---------- schema ----------

@pytest.mark.parametrize("field,value", [("body", "text"), ("reading_minutes", 1), ("image_ids", []),
                                         ("source_ids", [SRC])])
def test_v2_lesson_file_must_not_carry_built_fields(field, value):
    t = make_title()
    t["lessons"][0][field] = value
    assert schema_errors(t, "title-import.schema.json")


def test_v1_title_cannot_hold_pages():
    roman = json.loads((SAMPLES / "roman-history.json").read_text("utf-8"))
    roman["lessons"][0]["pages"] = make_title()["lessons"][0]["pages"]
    assert schema_errors(roman, "title-import.schema.json")


def test_schema_caps_blocks_names_and_pages():
    for mutate in (lambda t: t["lessons"][0]["pages"][0]["blocks"].append(
                       {"type": "key", "text": "x", "source_ids": [SRC]}),
                   lambda t: t["lessons"][0]["pages"][0]["names"].extend(
                       [{"name": "Sentence", "tag": "x", "source_ids": [SRC]}] * 3),
                   lambda t: t["lessons"][0]["pages"].pop(),
                   lambda t: t["lessons"][0]["pages"][0]["blocks"][0].update(type="note"),
                   lambda t: t["lessons"][0]["pages"][0]["blocks"][0].update(source_ids=[]),
                   lambda t: t["quiz"][0].update(quiz_set="weekly")):
        t = make_title()
        mutate(t)
        assert schema_errors(t, "title-import.schema.json"), mutate


# ---------- validator FAIL checks (rules 9) ----------

def _p(t, l=0, n=0):
    return t["lessons"][l]["pages"][n]


CASES = {
    "13 lessons": (lambda t: t["lessons"].extend(
        {**lesson(i), "index": i} for i in range(3, 14)), "13 lessons"),
    "heading": (lambda t: t["lessons"][0].update(heading="One two three four five six seven"), "heading of 7"),
    "roles": (lambda t: _p(t, 0, 1).update(role="deeds_and_result"), "not a pair"),
    "short page": (lambda t: _p(t).update(body=body("x", 4)), "words (needs 80 to 170)"),
    "long page": (lambda t: _p(t).update(body=body("x", 14)), "words (needs 80 to 170)"),
    "long sentence": (lambda t: _p(t).update(body=_p(t)["body"] + " Then " + "word " * 19 + "end."), "sentence of 21"),
    "parentheses": (lambda t: _p(t).update(body=_p(t)["body"].replace("plain fact", "fact (plain)", 1)),
                    "parentheses"),
    "semicolon": (lambda t: _p(t).update(body=_p(t)["body"].replace("reader one", "reader; one", 1)), "semicolon"),
    "however": (lambda t: _p(t).update(body=_p(t)["body"].replace("tells", "however tells", 1)), '"however"'),
    "notably": (lambda t: _p(t, 0, 1)["blocks"][0].update(text="Notably the city stood on a ford."), '"notably"'),
    "3 paragraphs": (lambda t: _p(t).update(body=_p(t)["body"].replace(". Sentence number 2", ".\n\nSentence number 2")),
                     "3 paragraphs"),
    "markdown": (lambda t: _p(t).update(body="**Bold** " + _p(t)["body"]), "markdown"),
    "context on page 2": (lambda t: _p(t, 0, 1).update(blocks=copy.deepcopy(_p(t)["blocks"])), "context block on page 2"),
    "key too long": (lambda t: _p(t, 0, 1)["blocks"][0].update(text="The key fact " + "was big " * 14 + "indeed."),
                     "key block"),
    "context one sentence": (lambda t: _p(t)["blocks"][0].update(text="The founders feared their neighbours."),
                             "context block"),
    "block repeats body": (lambda t: _p(t)["blocks"][0].update(
        text="Sentence number 1 tells the reader one plain fact about the city1 story. Then more came."),
        "repeated in the body"),
    "chip not in body": (lambda t: _p(t)["names"][0].update(name="Carthage"), "not in the page body"),
    "chip tag": (lambda t: _p(t)["names"][0].update(tag="one two three four five six seven eight nine"), "tag of 9"),
    "unknown source": (lambda t: _p(t).update(source_ids=[f"{TID}.s09"]), "not a source"),
    "brief short": (lambda t: _p(t)["image"].update(scene_brief="Hannibal on a pass"), "scene_brief of 4"),
    "brief text": (lambda t: _p(t)["image"].update(scene_brief="Hannibal holds a scroll with clear writing on it "
                                                               "in the snow"), "asks for text"),
    "unknown character": (lambda t: _p(t)["image"].update(characters=["scipio"]), "not in characters.json"),
    "missing image": (lambda t: _p(t)["image"].update(image_id=f"{TID}.i07"), "not an image"),
    "no quote": (lambda t: t["quiz"][0].update(quote=None), "without quote"),
    "quote not on page": (lambda t: t["quiz"][0].update(quote="Hannibal crossed the Alps"), "quote not found"),
    "context quote": (lambda t: t["quiz"][0].update(quote="The founders feared their neighbours"), "according to"),
    "small mini bank": (lambda t: (t["quiz"].pop(0), t["quiz"].pop(0)), "mini bank has 3"),
    "small final bank": (lambda t: t["quiz"].pop(), "final bank has 9"),
    "final misses a pair": (lambda t: (t["lessons"].extend([{**lesson(3)}]),
                                       t["quiz"].extend(question(20 + k, 3, "mini") for k in range(4))),
                            "no final question from pair 2"),
}


@pytest.mark.parametrize("name", sorted(CASES))
def test_validator_fails(name):
    mutate, expect = CASES[name]
    t = make_title()
    mutate(t)
    got = fails(t)
    assert any(expect in f for f in got), got


def test_context_question_is_allowed_with_according_to_the_lesson():
    t = make_title()
    t["quiz"][0].update(quote="The founders feared their neighbours",
                        prompt="According to the lesson, what did the founders fear?")
    assert fails(t) == []


def test_guru_character_fails():
    chars = {**CHARACTERS, "guru-nanak": {"id": "guru-nanak", "name": "Guru Nanak", "kind": "person", "look": "x"}}
    assert any("Sikh Guru" in f for f in fails(make_title(), chars))


def test_brief_without_characters_file_fails():
    assert any("characters.json" in f for f in fails(make_title(), None))


# ---------- WARN checks ----------

def test_page_off_target_is_a_warning_not_a_failure():
    t = make_title()
    _p(t).update(body=body("x", 6), blocks=[])  # 78 words: below the hard floor
    assert any("78 words" in f for f in fails(t))
    _p(t).update(body=body("x", 7))  # 91 words
    res = lf.check(t, CHARACTERS)
    assert res.fails == [] and any("91 words (target 100 to 120)" in w for w in res.warns)


def test_grounding_warns_on_names_and_numbers_missing_from_the_source():
    t = make_title()
    _p(t)["body"] = _p(t)["body"].replace("plain fact", "fact from Carthage in 264", 1)
    text = {SRC: " ".join(body(f"city{i}") for i in (1, 2)) + " The founders feared their neighbours. That fear "
                 "shaped every later choice they made. The key fact was that the city stood on a river ford. Sentence"}
    res = lf.check(t, CHARACTERS, text)
    assert res.fails == []
    assert [w for w in res.warns if "not in the cited source text" in w] == \
        [w for w in res.warns if "['264', 'carthage']" in w]
    assert len([w for w in res.warns if "not in the cited source text" in w]) == 1


def test_unused_key_block_warns():
    t = make_title()
    t["quiz"][4]["quote"] = "Sentence number 1 tells the reader"
    assert any("key block has no question" in w for w in lf.check(t, CHARACTERS).warns)


# ---------- gate, import, API ----------

def test_gate_g11_blocks_publish(monkeypatch, tmp_path):
    monkeypatch.setattr(gate, "DATA_DIR", tmp_path)
    (tmp_path / "characters.json").write_text(json.dumps({"characters": list(CHARACTERS.values())}), "utf-8")
    t = make_title()
    assert gate.check(t).ok
    t["lessons"][0]["heading"] = "One two three four five six seven"
    rep = gate.check(t)
    assert rep.rules() == {"G11"}
    t["status"] = "published"
    with pytest.raises(ImportRefused):
        import_title(None, t)  # refused before touching the DB


def test_import_and_serve_v2(client, seeded):
    t = make_title()
    with seeded() as db:
        assert import_title(db, t) == "created"
        row = db.get(Title, TID)
        assert row.lesson_format == 2
        assert db.get(Lesson, f"{TID}.l01").pages[0]["image"]["scene_brief"].startswith("Hannibal")
        assert db.get(QuizQuestion, f"{TID}.q001").quote == "Sentence number 1 tells the reader"
        assert import_title(db, t) == "unchanged"
    r = client.get(f"/v1/titles/{TID}")
    assert r.status_code == 200
    d = r.json()
    assert schema_errors(d, "title.schema.json") == []
    assert d["lesson_format"] == 2 and d["lesson_count"] == 2
    p1 = d["lessons"][0]["pages"][0]
    assert set(p1) == {"n", "role", "body", "blocks", "names", "image_id", "source_ids"}  # no brief on the wire
    assert p1["image_id"] is None
    assert d["lessons"][0]["body"] == lf.expand_title(t)["lessons"][0]["body"]
    assert {(q["quiz_set"], q["page"]) for q in d["quiz"]} >= {("mini", 1), ("final", 1), ("mini", 2)}


def test_v1_title_serves_empty_pages_and_null_quiz_fields(client):
    d = client.get("/v1/titles/roman-history").json()
    assert d["lesson_format"] == 1
    assert all(l["pages"] == [] for l in d["lessons"])
    assert all(q["quiz_set"] is None and q["quote"] is None for q in d["quiz"])


# ---------- CLI ----------

def test_keep_source_text(tmp_path, capsys):
    titles = tmp_path / "titles"
    titles.mkdir()
    roman = json.loads((SAMPLES / "roman-history.json").read_text("utf-8"))
    (titles / "roman-history.json").write_text(json.dumps(roman), "utf-8")
    assert cli_main(["keep-source-text", "roman-history", "--titles", str(titles)]) == 0
    out = json.loads((tmp_path / "source_text" / "roman-history.json").read_text("utf-8"))
    assert set(out["sources"]) == {s for l in roman["lessons"] for s in l["source_ids"]}
    assert all("![](" not in text for text in out["sources"].values())
    assert cli_main(["keep-source-text", "roman-history", "--titles", str(titles)]) == 1  # never overwrites
    v2 = make_title()
    (titles / f"{TID}.json").write_text(json.dumps(v2), "utf-8")
    assert cli_main(["keep-source-text", TID, "--titles", str(titles)]) == 1
    assert "already lesson_format 2" in capsys.readouterr().out


def test_wiki_refuses_to_overwrite_a_v2_rewrite(tmp_path, monkeypatch, capsys):
    out = tmp_path / "titles"
    out.mkdir()
    seed = tmp_path / "seed.json"
    seed.write_text(json.dumps({"titles": [{"id": TID}]}), "utf-8")
    (out / f"{TID}.json").write_text(json.dumps(make_title()), "utf-8")
    monkeypatch.setattr("ingest.cli.build", lambda *a, **k: pytest.fail("must not rebuild a v2 title"))
    assert cli_main(["wiki", TID, "--seed", str(seed), "--out", str(out), "--no-download"]) == 1
    assert "lesson_format 2 rewrite" in capsys.readouterr().out


def test_merge_accepts_v2_quiz_fields_in_drafts():
    from ingest import merge
    item = {k: v for k, v in question(1, 1, "mini").items() if k not in merge.SERVER_FIELDS}
    clean, probs = merge._item_problems("quiz", item, TID, {f"{TID}.l01"}, set())
    assert probs == [] and clean["quote"] == "Sentence number 1 tells the reader"


def test_committed_pilot_passes_every_check():
    """backend/data/titles/roman-history.json is the v2 pilot: no FAIL, no WARN, publish gate passes."""
    from app.config import BACKEND_DIR
    data = BACKEND_DIR / "data"
    t = json.loads((data / "titles" / "roman-history.json").read_text("utf-8"))
    assert t["lesson_format"] == 2 and len(t["lessons"]) <= lf.MAX_LESSONS
    res = lf.check(t, lf.load_characters(data), lf.load_source_text(data, "roman-history"))
    assert res.fails == [] and res.warns == []
    assert gate.check(t).ok


# ---------- people titles (D64, rules 3 "People") ----------

def person_block(src=SRC) -> dict:
    named = lambda n: {"name": f"Trait {n}", "text": f"Sentence number {n} shows a steady temper.", "source_ids": [src]}
    return {"role": "Test ruler", "born": {"year": 121, "display": "121 CE"}, "died": None, "region": "Rome",
            "headline": "A test ruler", "traits": [named(1), named(2), named(3)],
            "changes": [{"text": "He changed one plain fact.", "source_ids": [src]}],
            "odds_beaten": [{"event": "A hard war", "year_display": "170 CE", "why_impossible": "The enemy was many.",
                             "outcome": "He held the river.", "outcome_kind": "survived", "source_ids": [src]}],
            "core_ideas": [], "use_today": [{"text": "Keep calm.", "source_ids": [src]}], "legend_note": None}


def people_title(kind: str = "leader") -> dict:
    t = make_title()
    t.update(kind=kind, group="leaders-rome" if kind == "leader" else "thinkers", person=person_block())
    if kind == "thinker":
        t["person"]["core_ideas"] = [{"name": "Idea", "text": "One plain fact.", "source_ids": [SRC]}]
    for l in t["lessons"]:
        l["pages"][0]["role"], l["pages"][1]["role"] = "situation_and_drive", "deeds_and_result"
    return t


@pytest.mark.parametrize("kind", ["leader", "thinker"])
def test_people_title_is_valid_and_passes(kind):
    t = people_title(kind)
    assert schema_errors(t, "title-import.schema.json") == []
    assert gate.g1_errors(t) == []
    assert fails(t) == []


def test_people_title_must_use_people_roles():
    t = people_title()
    for l in t["lessons"]:
        l["pages"][0]["role"], l["pages"][1]["role"] = "before_and_cause", "event_and_result"
    assert any("situation_and_drive" in f for f in fails(t))


def test_topic_must_use_topic_roles():
    t = make_title()
    t["lessons"][0]["pages"][0]["role"], t["lessons"][0]["pages"][1]["role"] = "situation_and_drive", "deeds_and_result"
    assert any("before_and_cause" in f for f in fails(t))


def test_people_title_without_person_block_fails_but_imports_as_draft():
    t = people_title()
    t["person"] = None
    assert gate.g1_errors(t) == []
    assert any("no person block" in f for f in fails(t))
    rep = gate.check(t)
    assert {"G7", "G11"} <= rep.rules()


def test_person_claims_are_grounded_against_stored_text():
    t = people_title()
    t["person"]["changes"][0]["text"] = "He beat Vologases in 166 CE."
    res = lf.check(t, CHARACTERS, {SRC: "Sentence number 1 tells the reader one plain fact."})
    assert any(w.startswith("person changes 1") and "vologases" in w and "166" in w for w in res.warns), res.warns


def test_person_claims_citing_other_pages_are_not_grounded():
    t = people_title()
    t["sources"].append({"id": f"{TID}.s02", "title": "A book", "url": "https://example.org/book",
                         "publisher": None, "role": "citation", "license": None, "confidence": "high"})
    t["person"]["changes"][0] = {"text": "He beat Vologases in 166 CE.", "source_ids": [f"{TID}.s02"]}
    res = lf.check(t, CHARACTERS, {SRC: "Sentence number 1 tells the reader one plain fact."})
    assert not any(w.startswith("person changes") for w in res.warns)


def test_legend_note_needs_a_lesson_that_says_legend():
    t = people_title()
    t["person"]["legend_note"] = "Parts of this life are legend."
    assert any("legend" in w for w in lf.check(t, CHARACTERS, None).warns)
    t["lessons"][0]["pages"][0]["body"] = t["lessons"][0]["pages"][0]["body"].replace(
        "Sentence number 1 tells", "Legend says sentence number 1 tells")
    assert not any("labels the legend" in w for w in lf.check(t, CHARACTERS, None).warns)
