"""tools/draft_gemini.py: drafting quiz and feed items with Gemini. No network: the model is a fake."""
import json

import httpx
import pytest

from tools import draft_gemini as dg

TID = "demo-title"
BODY = {
    "demo-title.l01": "The city was founded beside the river. Its first wall was built of **brick**.\n\n![](demo-title.i01)\n",
    "demo-title.l02": "The navy sailed in spring and reached the island after nine days.",
}
QUOTE = {"demo-title.l01": "The city was founded beside the river.",
         "demo-title.l02": "reached the island after nine days"}
SMALL = {"quiz": {"easy": 2, "medium": 2, "hard": 1}, "feed_facts": 3}


def title():
    return {"id": TID, "name": "Demo",
            "lessons": [{"id": k, "heading": "H", "body": v} for k, v in BODY.items()], "images": []}


def q(n, difficulty="easy", lesson="demo-title.l01", **over):
    item = {"lesson_id": lesson, "prompt": f"Question number {n}?", "options": ["Right", "Two", "Three", "Four"],
            "correct_index": 0, "explanation": "Because.", "difficulty": difficulty, "evidence": QUOTE[lesson]}
    return {**item, **over}


def f(n, lesson="demo-title.l02", **over):
    return {**{"lesson_id": lesson, "text": f"Fact number {n} about the voyage.", "evidence": QUOTE[lesson]}, **over}


class Model:
    """Replies in order; remembers the prompts it was sent."""

    def __init__(self, *replies):
        self.replies, self.prompts = list(replies), []

    def __call__(self, prompt, schema):
        self.prompts.append(prompt)
        reply = self.replies.pop(0)
        if isinstance(reply, Exception):
            raise reply
        return reply if isinstance(reply, str) else json.dumps(reply)


@pytest.fixture
def dirs(tmp_path):
    titles, drafts = tmp_path / "titles", tmp_path / "drafts"
    titles.mkdir()
    (titles / f"{TID}.json").write_text(json.dumps(title()), "utf-8")
    return titles, drafts


FULL_QUIZ = {"quiz": [q(1), q(2), q(3, "medium"), q(4, "medium"), q(5, "hard")]}
FULL_FEED = {"feed_facts": [f(1), f(2), f(3)]}


def run(dirs, model, **kw):
    return dg.draft_title(TID, *dirs, model, targets=SMALL, **kw)


def read(dirs, name):
    return json.loads((dirs[1] / name).read_text("utf-8"))


def test_writes_both_drafts_in_the_merge_shape(dirs):
    res = run(dirs, Model(FULL_QUIZ, FULL_FEED))
    assert res.complete
    quiz = read(dirs, f"{TID}.quiz.json")["quiz"]
    feed = read(dirs, f"{TID}.feed.json")["feed_facts"]
    assert len(quiz) == 5 and len(feed) == 3
    assert set(quiz[0]) == {"lesson_id", "prompt", "options", "correct_index", "explanation", "difficulty"}
    assert feed[0] == {"lesson_id": "demo-title.l02", "text": "Fact number 1 about the voyage.", "image_id": None}


def test_prompt_holds_the_lesson_text_and_ids_without_image_marks(dirs):
    model = Model(FULL_QUIZ, FULL_FEED)
    run(dirs, model)
    assert "demo-title.l02" in model.prompts[0] and "after nine days" in model.prompts[0]
    assert "![](" not in model.prompts[0]


def test_shuffling_keeps_the_right_answer_marked(dirs):
    run(dirs, Model(FULL_QUIZ, FULL_FEED))
    quiz = read(dirs, f"{TID}.quiz.json")["quiz"]
    assert all(x["options"][x["correct_index"]] == "Right" for x in quiz)
    assert len({x["correct_index"] for x in quiz}) > 1


@pytest.mark.parametrize("bad", [
    q(9, evidence="The city was founded on a mountain."),        # quote is not in the lesson
    q(9, evidence="reached the island after nine days"),         # quote is from another lesson
    q(9, lesson_id="demo-title.l07"),                            # no such lesson
    q(9, options=["a", "A", "b", "c"]),                          # same option twice
    q(9, prompt="x" * 201 + "?"),                                # too long
    q(9, prompt="According to the text, what was built?"),       # refers to the source
    q(9, status="reviewed"),                                     # a model cannot mark its own work
])
def test_bad_quiz_items_are_dropped_and_asked_again(dirs, bad):
    first = {"quiz": [bad, q(1), q(2), q(3, "medium"), q(4, "medium")]}
    model = Model(first, {"quiz": [q(5, "hard")]}, FULL_FEED)
    assert run(dirs, model).complete
    prompts = [x["prompt"] for x in read(dirs, f"{TID}.quiz.json")["quiz"]]
    assert sorted(prompts) == [f"Question number {n}?" for n in range(1, 6)]
    assert "Question number 1?" in model.prompts[1]  # told not to repeat what it already has


def test_difficulty_surplus_and_duplicates_are_not_kept(dirs):
    first = {"quiz": [q(1), q(2), q(8), q(1), q(3, "medium"), q(4, "medium"), q(5, "hard")]}
    run(dirs, Model(first, FULL_FEED))
    quiz = read(dirs, f"{TID}.quiz.json")["quiz"]
    assert [x["difficulty"] for x in quiz].count("easy") == 2 and len(quiz) == 5


def test_a_surplus_is_cut_evenly_across_lessons_not_from_the_last_ones(dirs):
    # the model writes in lesson order: first come, first kept would leave the last lesson with nothing
    feed = [f(1, "demo-title.l01"), f(2, "demo-title.l01"), f(3, "demo-title.l01"), f(4), f(5)]
    quiz = [q(1), q(2), q(6, lesson="demo-title.l02"), q(3, "medium"), q(4, "medium"), q(5, "hard")]
    run(dirs, Model({"quiz": quiz}, {"feed_facts": feed}))
    lessons = [x["lesson_id"] for x in read(dirs, f"{TID}.feed.json")["feed_facts"]]
    assert set(lessons) == {"demo-title.l01", "demo-title.l02"}  # not three from the first lesson
    easy = [x["lesson_id"] for x in read(dirs, f"{TID}.quiz.json")["quiz"] if x["difficulty"] == "easy"]
    assert sorted(easy) == ["demo-title.l01", "demo-title.l02"]


def test_prompt_says_how_many_items_each_lesson_should_get(dirs):
    model = Model(FULL_QUIZ, FULL_FEED)
    run(dirs, model)
    assert "at least 2 for every lesson" in model.prompts[0] and "at least 1 for every lesson" in model.prompts[1]


def test_markdown_marks_and_curly_quotes_do_not_fail_the_quote_check(dirs):
    item = f(1, "demo-title.l01", evidence="Its first wall was built of brick.")
    assert run(dirs, Model(FULL_QUIZ, {"feed_facts": [item, f(2), f(3)]})).complete


def test_feed_over_40_words_is_dropped(dirs):
    long = f(9, text="word " * 41)
    model = Model(FULL_QUIZ, {"feed_facts": [long, f(1), f(2)]}, {"feed_facts": [f(3)]})
    run(dirs, model)
    assert len(read(dirs, f"{TID}.feed.json")["feed_facts"]) == 3


def test_retries_are_bounded_and_a_short_set_stays_partial(dirs):
    model = Model({"quiz": [q(1)]}, "not json", {"quiz": []}, {"quiz": []}, FULL_FEED)
    res = run(dirs, model, max_rounds=4)
    assert not res.complete and len(model.prompts) == 5
    assert not (dirs[1] / f"{TID}.quiz.json").exists()
    assert (dirs[1] / f"{TID}.quiz.partial.json").exists()
    assert (dirs[1] / f"{TID}.feed.json").exists()


def test_resumes_from_partial_and_skips_finished_files(dirs):
    stop = Model({"quiz": [q(1), q(2), q(3, "medium"), q(4, "medium")]}, dg.QuotaExhausted("daily"))
    with pytest.raises(dg.QuotaExhausted):
        run(dirs, stop)
    model = Model({"quiz": [q(5, "hard")]}, FULL_FEED)
    assert run(dirs, model).complete
    assert len(read(dirs, f"{TID}.quiz.json")["quiz"]) == 5
    assert not (dirs[1] / f"{TID}.quiz.partial.json").exists()
    again = Model()
    assert run(dirs, again).complete and again.prompts == []


# ---- the Gemini client ------------------------------------------------------------------------------------------

KEY = "test-key-not-real"
OK = {"candidates": [{"finishReason": "STOP", "content": {"parts": [{"text": "{}"}]}}]}


def client(*responses, **kw):
    seen, naps, queue = [], [], list(responses)

    def handler(request):
        seen.append(request)
        return queue.pop(0)

    now = [0.0]

    def sleep(s):
        naps.append(s)
        now[0] += s

    c = dg.Gemini(KEY, "m", http=httpx.Client(transport=httpx.MockTransport(handler)),
                  sleep=sleep, clock=lambda: now[0], **kw)
    return c, seen, naps


def limited(quota_id, delay="7s"):
    return httpx.Response(429, json={"error": {"message": "quota", "details": [
        {"@type": "type.googleapis.com/google.rpc.QuotaFailure", "violations": [{"quotaId": quota_id}]},
        {"@type": "type.googleapis.com/google.rpc.RetryInfo", "retryDelay": delay}]}})


def test_key_goes_in_a_header_never_in_the_url():
    c, seen, _ = client(httpx.Response(200, json=OK))
    assert c("p", {}) == "{}"
    assert seen[0].headers["x-goog-api-key"] == KEY and KEY not in str(seen[0].url)


def test_requests_are_spaced():
    c, _, naps = client(httpx.Response(200, json=OK), httpx.Response(200, json=OK), min_interval=12)
    c("p", {})
    c("p", {})
    assert naps == [12]


def test_a_per_minute_429_waits_as_told_then_retries():
    c, seen, naps = client(limited("GenerateRequestsPerMinute"), httpx.Response(200, json=OK), min_interval=0)
    assert c("p", {}) == "{}"
    assert len(seen) == 2 and naps == [8]


def test_a_daily_429_stops_at_once():
    c, seen, _ = client(limited("GenerateRequestsPerDayPerProjectPerModel-FreeTier"))
    with pytest.raises(dg.QuotaExhausted):
        c("p", {})
    assert len(seen) == 1


def test_server_errors_are_retried_a_bounded_number_of_times():
    c, seen, _ = client(*[httpx.Response(503, json={})] * 5, min_interval=0)
    with pytest.raises(dg.ModelError):
        c("p", {})
    assert len(seen) == 5


def test_error_text_never_carries_the_key():
    c, _, _ = client(httpx.Response(400, json={"error": {"message": f"bad key {KEY}"}}))
    with pytest.raises(dg.ModelError) as e:
        c("p", {})
    assert KEY not in str(e.value)


def test_missing_key_stops_before_anything(monkeypatch, capsys):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    assert dg.main(["roman-history"]) == 2
    assert "GEMINI_API_KEY" in capsys.readouterr().out
