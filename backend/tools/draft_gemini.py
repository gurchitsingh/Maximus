"""Draft quiz questions and feed facts with Gemini, from a title's stored lesson text only (llm/gemini.md).

    python tools/draft_gemini.py <id> [<id> ...] | --all   [--model M] [--min-interval S] [--titles DIR] [--drafts DIR]

Reads GEMINI_API_KEY from the environment (sent as a header; never printed or stored).
Writes data/drafts/<id>.quiz.json (50 items: 20 easy, 20 medium, 10 hard) and <id>.feed.json (25 items) in the
shape `python -m ingest.cli merge` takes. It never edits a title file.

- Every item is checked with the merge tool's own rules (schema, lesson id, distinct options). It must also carry a
  quote that appears word for word in its lesson; the quote is checked and then dropped. This catches invented
  support, not a wrong answer: a person still has to review every item.
- Items that fail are dropped and asked for again, at most --max-rounds requests per file.
- Resumable: accepted items are saved to <id>.<kind>.partial.json after every request, and a finished file is never
  drafted again (delete it to redo it). A set that is still short stays partial.
- Free tier: requests are spaced, 429 waits as long as the API says, a spent daily quota stops the run (exit 3).
Exit 0 done, 1 some set is short or failed, 2 cannot start, 3 daily quota spent (run again later).
"""
import argparse
import json
import os
import random
import re
import sys
import time
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

import httpx  # noqa: E402

from ingest import merge  # noqa: E402
from ingest.titlefile import UsageError, load_title, write_json  # noqa: E402

URL = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
DEFAULT_MODEL = "gemini-3.8-flash"
TARGETS = {"quiz": {"easy": 20, "medium": 20, "hard": 10}, "feed_facts": 25}  # gemini.md: ~50 (40/40/20), 25
SPARE = 3  # ask for a few extra: some items always fail a check
ATTEMPTS = 5  # HTTP tries per request
SOURCE_TALK = re.compile(r"\b(according to|the (text|lesson|passage|article|excerpt))\b", re.I)


class ModelError(RuntimeError):
    """A request failed for good."""


class QuotaExhausted(ModelError):
    """The free tier's daily quota is spent: stop, run again later."""


class Gemini:
    """Callable: (prompt, response schema) -> reply text."""

    def __init__(self, key: str, model: str = DEFAULT_MODEL, *, min_interval: float = 13.0, http=None,
                 sleep=time.sleep, clock=time.monotonic):
        self.key, self.model, self.min_interval = key, model, min_interval
        self.http = http or httpx.Client(timeout=300)
        self.sleep, self.clock = sleep, clock
        self.last = None

    def _pace(self) -> None:
        if self.last is not None:
            wait = self.min_interval - (self.clock() - self.last)
            if wait > 0:
                self.sleep(wait)
        self.last = self.clock()

    def _safe(self, text: str) -> str:
        return text.replace(self.key, "***")[:300]

    def __call__(self, prompt: str, schema: dict) -> str:
        body = {"contents": [{"role": "user", "parts": [{"text": prompt}]}],
                "generationConfig": {"temperature": 0.4, "maxOutputTokens": 65536,
                                     "responseMimeType": "application/json", "responseSchema": schema}}
        why = ""
        for attempt in range(ATTEMPTS):
            self._pace()
            wait = 15 * 2 ** attempt
            try:
                r = self.http.post(URL.format(model=self.model), headers={"x-goog-api-key": self.key}, json=body)
            except httpx.HTTPError as e:
                why = type(e).__name__
            else:
                if r.status_code == 200:
                    return self._text(r.json())
                error = _error_of(r)
                why = f"HTTP {r.status_code}: {self._safe(str(error.get('message', '')))}"
                if r.status_code == 429:
                    quota, told = _limit_info(error)
                    if "perday" in quota.lower():
                        raise QuotaExhausted(why)
                    wait = told + 1 if told is not None else 60
                elif r.status_code < 500:
                    raise ModelError(why)
            if attempt < ATTEMPTS - 1:
                print(f"      retrying in {wait:.0f}s ({why})", flush=True)
                self.sleep(wait)
        raise ModelError(f"gave up after {ATTEMPTS} tries: {why}")

    @staticmethod
    def _text(data: dict) -> str:
        try:
            parts = data["candidates"][0]["content"]["parts"]
            return "".join(p.get("text", "") for p in parts if not p.get("thought"))
        except (KeyError, IndexError, TypeError):
            raise ModelError("the reply had no text (blocked or cut off)")


def _error_of(r) -> dict:
    try:
        return r.json().get("error") or {}
    except (ValueError, AttributeError):
        return {}


def _limit_info(error: dict) -> tuple[str, float | None]:
    quota, delay = "", None
    for d in error.get("details", []):
        quota += " ".join(v.get("quotaId", "") for v in d.get("violations", []))
        m = re.fullmatch(r"(\d+(?:\.\d+)?)s", d.get("retryDelay", ""))
        if m:
            delay = float(m.group(1))
    return quota, delay


# ---- prompts ----------------------------------------------------------------------------------------------------

def plain_body(body: str) -> str:
    return re.sub(r"^!\[\]\([^)]*\)\s*$", "", body, flags=re.M).strip()


def _lessons_block(title: dict) -> str:
    return "\n\n".join(f"=== LESSON {l['id']}: {l['heading']}\n{plain_body(l['body'])}" for l in title["lessons"])


RULES = """You write study material for a history app. Use ONLY the lesson text below. No outside facts, even true ones.
Neutral tone, no modern political framing, no invented dates or quotes. If unsure of a claim, leave the item out.
Never mention "the text", "the lesson" or "the passage": each item must read on its own, so name people, places and
events clearly. Spread items across all the lessons.
Every item needs "lesson_id" (the one lesson it comes from) and "evidence": a short passage copied character for
character from that lesson that by itself proves the item. Do not join separate passages or use "..."."""

QUIZ_RULES = """Write multiple-choice questions: exactly 4 distinct options, exactly 1 correct, the other 3 clearly wrong
according to the lessons but plausible and of similar length and style. "correct_index" is 0 to 3. One-line
"explanation" that states the fact (do not refer to options by letter or position).
Limits: prompt <= 200 characters, each option <= 80, explanation <= 240.
"difficulty": easy = a headline fact; medium = a specific detail; hard = needs careful reading or links two facts."""

FEED_RULES = """Write feed facts: one surprising, self-contained fact each, at most 40 words AND at most 280 characters.
No two facts about the same point. Keep the hedges the lesson uses (legend, "according to tradition", estimates)."""


def build_prompt(title: dict, kind: str, need, have: list[dict], rejected: list[str], total: int) -> str:
    if kind == "quiz":
        ask = "Write " + ", ".join(f"{n + SPARE if n else 0} {level}" for level, n in need.items()) + " questions."
        rules, key = QUIZ_RULES, "prompt"
    else:
        ask, rules, key = f"Write {need + SPARE} feed facts.", FEED_RULES, "text"
    each = max(1, total // len(title["lessons"]))
    ask += f" Over the whole set write at least {each} for every lesson, including the last ones."
    parts = [RULES, rules, f"Topic: {title['name']}.", ask]
    if have:
        parts.append("Already written, do not repeat or rephrase:\n" + "\n".join(f"- {x[key]}" for x in have))
    if rejected:
        parts.append("Your last reply had items rejected for these reasons, avoid them:\n"
                     + "\n".join(f"- {r}" for r in rejected[:8]))
    parts.append("LESSON TEXT\n\n" + _lessons_block(title))
    return "\n\n".join(parts)


def response_schema(kind: str, lesson_ids: list[str]) -> dict:
    s = {"type": "STRING"}
    props = {"lesson_id": {"type": "STRING", "enum": lesson_ids}, "evidence": s}
    if kind == "quiz":
        props.update(prompt=s, options={"type": "ARRAY", "items": s, "minItems": 4, "maxItems": 4},
                     correct_index={"type": "INTEGER"}, explanation=s,
                     difficulty={"type": "STRING", "enum": ["easy", "medium", "hard"]})
    else:
        props.update(text=s)
    item = {"type": "OBJECT", "properties": props, "required": list(props)}
    return {"type": "OBJECT", "properties": {kind: {"type": "ARRAY", "items": item}}, "required": [kind]}


# ---- checking ---------------------------------------------------------------------------------------------------

def _flat(text: str) -> str:
    """Words only, so markdown marks, curly quotes, dashes and spacing do not decide whether a quote matches."""
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", text)
    return " " + " ".join(re.findall(r"\w+", text.replace("_", " ").lower())) + " "


def check_item(kind: str, raw, title: dict) -> tuple[dict | None, str]:
    """(draft item ready for merge, "") or (None, why not)."""
    if not isinstance(raw, dict):
        return None, "item is not an object"
    quote = raw.get("evidence")
    raw = {k: v for k, v in raw.items() if k != "evidence"}
    lessons = {l["id"]: l["body"] for l in title["lessons"]}
    images = {i["id"] for i in title["images"]}
    item, problems = merge._item_problems(kind, raw, title["id"], set(lessons), images)
    if item is None:
        return None, problems[0][:160]
    if not isinstance(quote, str) or len(_flat(quote).split()) < 3:
        return None, "evidence: missing or shorter than 3 words"
    if _flat(quote) not in _flat(plain_body(lessons[item["lesson_id"]])):
        return None, "evidence: not copied word for word from that lesson"
    shown = [item["prompt"], item["explanation"]] if kind == "quiz" else [item["text"]]
    if any(SOURCE_TALK.search(t) for t in shown):
        return None, "refers to the text or lesson"
    return item, ""


def shuffled(item: dict) -> dict:
    """Models favour some positions for the right answer. Seeded by the prompt, so a rerun gives the same order."""
    order = list(range(4))
    random.Random(item["prompt"]).shuffle(order)
    return {**item, "options": [item["options"][i] for i in order],
            "correct_index": order.index(item["correct_index"])}


def shortfall(kind: str, items: list[dict], targets: dict):
    if kind == "quiz":
        return {level: n - sum(x["difficulty"] == level for x in items) for level, n in targets[kind].items()}
    return targets[kind] - len(items)


def _missing(need) -> int:
    return sum(need.values()) if isinstance(need, dict) else need


# ---- drafting ---------------------------------------------------------------------------------------------------

@dataclass
class DraftResult:
    title_id: str
    counts: dict = field(default_factory=dict)  # kind -> items kept
    dropped: dict = field(default_factory=dict)  # kind -> reasons
    short: dict = field(default_factory=dict)  # kind -> items still missing

    @property
    def complete(self) -> bool:
        return not self.short


def _keep(kind: str, good: list[dict], items: list[dict], seen: set, targets: dict) -> None:
    """Move good items into `items` up to the quota, always from the least covered lesson: the model writes in
    lesson order, so first come, first kept would cut every surplus item from the last lessons."""
    text_key = merge.KINDS[kind]["text"]
    while good:
        covered = Counter(x["lesson_id"] for x in items)
        item = good.pop(min(range(len(good)), key=lambda i: covered[good[i]["lesson_id"]]))
        key = merge._norm(item[text_key])
        room = shortfall(kind, items, targets)
        if key in seen or not (room.get(item["difficulty"], 0) if kind == "quiz" else room) > 0:
            continue  # duplicate or surplus, not a fault
        seen.add(key)
        items.append(shuffled(item) if kind == "quiz" else item)


def _draft_kind(title: dict, kind: str, drafts_dir: Path, ask, targets: dict, max_rounds: int,
                res: DraftResult) -> None:
    name = merge.KINDS[kind]["file"]
    text_key = merge.KINDS[kind]["text"]
    final = drafts_dir / f"{title['id']}.{name}.json"
    partial = drafts_dir / f"{title['id']}.{name}.partial.json"
    if final.is_file():
        res.counts[kind] = len(json.loads(final.read_text("utf-8-sig"))[kind])
        return
    items = json.loads(partial.read_text("utf-8"))[kind] if partial.is_file() else []
    schema = response_schema(kind, [l["id"] for l in title["lessons"]])
    seen = {merge._norm(x[text_key]) for x in items} | {merge._norm(x[text_key]) for x in title.get(kind, [])}
    dropped = res.dropped.setdefault(kind, [])
    last: list[str] = []
    for _ in range(max_rounds):
        need = shortfall(kind, items, targets)
        if not _missing(need):
            break
        try:
            total = _missing(targets[kind])
            reply = json.loads(ask(build_prompt(title, kind, need, items, last, total), schema))
            batch = reply[kind]
            assert isinstance(batch, list)
        except QuotaExhausted:
            raise
        except (ModelError, ValueError, KeyError, TypeError, AssertionError) as e:
            last = []
            dropped.append(f"whole reply: {e if isinstance(e, ModelError) else 'not the JSON asked for'}")
            continue
        last, good = [], []
        for raw in batch:
            item, why = check_item(kind, raw, title)
            if item is None:
                last.append(why)
            else:
                good.append(item)
        _keep(kind, good, items, seen, targets)
        dropped += last
        write_json(partial, {kind: items})
    res.counts[kind] = len(items)
    missing = _missing(shortfall(kind, items, targets))
    if missing:
        res.short[kind] = missing
        return
    write_json(final, {kind: sorted(items, key=lambda x: x["lesson_id"])})
    partial.unlink(missing_ok=True)


def draft_title(title_id: str, titles_dir: Path, drafts_dir: Path, ask, *, targets: dict = TARGETS,
                max_rounds: int = 4) -> DraftResult:
    _, title = load_title(title_id, Path(titles_dir))
    res = DraftResult(title_id)
    for kind in ("quiz", "feed_facts"):
        _draft_kind(title, kind, Path(drafts_dir), ask, targets, max_rounds, res)
    return res


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Draft quiz and feed items with Gemini")
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--model", default=DEFAULT_MODEL)
    ap.add_argument("--min-interval", type=float, default=13.0, help="seconds between requests")
    ap.add_argument("--max-rounds", type=int, default=4, help="requests per file before giving up")
    ap.add_argument("--titles", type=Path, default=BACKEND_DIR / "data" / "titles")
    ap.add_argument("--drafts", type=Path, default=BACKEND_DIR / "data" / "drafts")
    args = ap.parse_args(argv)
    key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not key:
        print("GEMINI_API_KEY is not set. Set it in the environment and run again.")
        return 2
    if bool(args.ids) == args.all:
        print("give title ids, or --all")
        return 2
    ids = sorted(p.stem for p in args.titles.glob("*.json")) if args.all else args.ids
    ask = Gemini(key, args.model, min_interval=args.min_interval)
    code = 0
    for tid in ids:
        print(f"== {tid}", flush=True)
        try:
            res = draft_title(tid, args.titles, args.drafts, ask, max_rounds=args.max_rounds)
        except QuotaExhausted as e:
            print(f"   daily quota spent, stopping: {e}\n   Run the same command again later; it resumes.")
            return 3
        except UsageError as e:
            print(f"   {e}")
            return 2
        for kind, n in res.counts.items():
            reasons = res.dropped.get(kind, [])
            print(f"   {kind}: {n} kept, {len(reasons)} dropped"
                  + (f", {res.short[kind]} SHORT (kept as partial)" if kind in res.short else ""))
            for why in sorted(set(reasons)):
                print(f"      - {reasons.count(why)} x {why}")
        if not res.complete:
            code = 1
    return code


if __name__ == "__main__":
    sys.exit(main())
