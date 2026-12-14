"""check_quiz_grounding.py flags quiz items whose answer is not in the cited lesson."""
import json
import sys
from pathlib import Path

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
