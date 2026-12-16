"""check_quiz_grounding.py flags quiz items whose answer is not in the cited lesson."""
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import check_quiz_grounding as cqg  # noqa: E402


def make(tmp_path, monkeypatch, correct):
    (tmp_path / "data" / "titles").mkdir(parents=True)
    (tmp_path / "data" / "drafts").mkdir(parents=True)
    title = {"lessons": [{"id": "l1", "body": "Caesar crossed the Rubicon in 49 BC."}]}
    quiz = {"quiz": [{"lesson_id": "l1", "prompt": "When?", "options": [correct, "Never"],
                      "correct_index": 0, "explanation": "Caesar crossed the Rubicon."}]}
    (tmp_path / "data" / "titles" / "t.json").write_text(json.dumps(title), encoding="utf-8")
    (tmp_path / "data" / "drafts" / "t.quiz.json").write_text(json.dumps(quiz), encoding="utf-8")
    monkeypatch.setattr(cqg, "BACKEND", tmp_path)


def test_grounded_answer_passes(tmp_path, monkeypatch):
    make(tmp_path, monkeypatch, "49 BC")
    assert cqg.main(["t"]) == 0


def test_ungrounded_answer_fails(tmp_path, monkeypatch):
    make(tmp_path, monkeypatch, "44 BC")
    assert cqg.main(["t"]) == 1


# ---------- lesson format v2: lessons and questions come from the title file ----------

def v2_run(tmp_path, monkeypatch, key="quiz", title_extra=None, **changes):
    (tmp_path / "data" / "titles").mkdir(parents=True)
    q = {"lesson_id": "l1", "page": 1, "quote": "crossed the Rubicon in 49 BC", "quiz_set": "mini",
         "prompt": "When?", "options": ["49 BC", "Never"], "correct_index": 0,
         "explanation": "Caesar crossed the Rubicon.", **changes}
    pages = [{"n": 1, "body": "Caesar crossed the Rubicon in 49 BC.",
              "blocks": [{"type": "key", "text": "Pompey fled to Greece."}]},
             {"n": 2, "body": "He was killed in 44 BC.", "blocks": []}]
    bank = {"mini": [q]} if key == "quiz_banks" else [q]
    title = {"lesson_format": 2, "lessons": [{"id": "l1", "pages": pages}], key: bank, **(title_extra or {})}
    (tmp_path / "data" / "titles" / "t.json").write_text(json.dumps(title), encoding="utf-8")
    monkeypatch.setattr(cqg, "BACKEND", tmp_path)
    return cqg.check_title("t")


def fails(problems):
    return [p[2] for p in problems if p[0] == "FAIL"]


@pytest.mark.parametrize("key", ["quiz", "questions", "quiz_banks"])
def test_v2_grounded_question_passes(tmp_path, monkeypatch, key):
    assert v2_run(tmp_path, monkeypatch, key) == []


def test_v2_reads_the_title_file_not_drafts(tmp_path, monkeypatch):
    (tmp_path / "data" / "drafts").mkdir(parents=True)
    (tmp_path / "data" / "drafts" / "t.quiz.json").write_text('{"quiz": [{"lesson_id": "gone"}]}', encoding="utf-8")
    assert v2_run(tmp_path, monkeypatch) == []


def test_v2_quote_from_a_block(tmp_path, monkeypatch):
    assert not fails(v2_run(tmp_path, monkeypatch, quote="Pompey fled to Greece",
                            options=["Greece", "Spain"], explanation="Pompey fled."))


@pytest.mark.parametrize("changes, message", [
    ({"lesson_id": None}, "without lesson_id"),
    ({"page": None}, "without page"),
    ({"quote": ""}, "without quote"),
    ({"lesson_id": "nope"}, "lesson id does not exist"),
    ({"page": 3}, "has no page 3"),
    ({"page": 2}, "quote not found"),
    ({"quote": "crossed the Alps"}, "quote not found"),
    ({"quote": "..."}, "quote not found"),
    ({"quote": "word " * 15}, "under 15 words"),
    ({"options": ["31 BC", "Never"]}, "not in any lesson"),
    ({"options": ["49 BC", "49 BC"]}, "duplicate options"),
    ({"options": ["49 BC", " "]}, "empty option"),
    ({"correct_index": 7}, "correct_index"),
])
def test_v2_failures(tmp_path, monkeypatch, changes, message):
    found = fails(v2_run(tmp_path, monkeypatch, **changes))
    assert any(message in f for f in found), found


def test_v2_overlapping_distractor_warns(tmp_path, monkeypatch):
    probs = v2_run(tmp_path, monkeypatch, options=["49 BC", "About 49 BC"])
    assert [(p[0], p[2]) for p in probs] == [("WARN", "a distractor overlaps the correct answer")]


def test_v2_title_without_questions_fails(tmp_path, monkeypatch):
    assert fails(v2_run(tmp_path, monkeypatch, title_extra={"quiz": []})) == ["no questions in the title file"]


@pytest.mark.parametrize("lid, expected", [("l1", []), ("nope", ["lesson id does not exist: nope"])])
def test_v2_feed_facts_from_the_title_file(tmp_path, monkeypatch, lid, expected):
    feed = {"feed_facts": [{"lesson_id": lid, "text": "Then Caesar crossed the Rubicon."}]}
    assert fails(v2_run(tmp_path, monkeypatch, title_extra=feed)) == expected


def test_all_includes_v2_titles(tmp_path, monkeypatch, capsys):
    v2_run(tmp_path, monkeypatch)
    assert cqg.main(["--all"]) == 0
    assert "== t: 0 FAIL" in capsys.readouterr().out
