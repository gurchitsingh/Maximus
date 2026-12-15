# Lesson format v2 (14 Dec 2026)

How the owner's rules in `docs/LESSON_FORMAT_RULES.md` become data, API, tools and a migration. **The rules file wins** over this file and over CONTRACTS where they disagree. Decision: DECISIONS D63. Pilot: `backend/data/titles/roman-history.json`.

Old lessons are 200 to 560 words of raw Wikipedia text in one `body`. A v2 title has at most 12 lessons, each exactly 2 short pages, with quizzes tied to lesson pairs.

---

## 1. What changes, in one table

| Part | v1 (today) | v2 |
|---|---|---|
| Title | no marker | `lesson_format: 2` (import default 1) |
| Lesson | `body` = markdown, about 400 words | `pages[2]`, each 100 to 120 words with at most one block. `body` still sent, built from the pages |
| Quiz | one bank, app picks 6 at random | a mini quiz bank per lesson pair and a final test, every question with `lesson_id`, `page` and a proving `quote` |
| Images | Commons images per lesson (`image_ids`) | optional puppet image per page: a brief now, `image_id` when the file exists |
| Source text | the lesson body itself | kept in `backend/data/source_text/<id>.json`, so rewritten pages can be checked against it |

Old titles keep working unchanged. A title is all v1 or all v2, never mixed.

---

## 2. Data: the import file (`backend/data/titles/<id>.json`)

### 2.1 Title

One new optional field: `lesson_format` (`1` or `2`, default `1`). With `2`, every lesson must be a v2 lesson and the quiz rules in section 4 apply.

### 2.2 Lesson (v2)

```json
{
  "id": "roman-history.l04",
  "title_id": "roman-history",
  "index": 4,
  "heading": "Hannibal crosses the Alps",
  "read_aloud_text": null,
  "pages": [
    {
      "n": 1,
      "role": "before_and_cause",
      "body": "Plain text. One or two paragraphs, split by a blank line.",
      "blocks": [
        { "type": "context", "text": "...", "source_ids": ["roman-history.s03"] }
      ],
      "names": [
        { "name": "Hannibal", "tag": "Carthaginian general who invaded Italy", "source_ids": ["roman-history.s03"] }
      ],
      "image": {
        "scene_brief": "Hannibal leads soldiers and elephants along a narrow snowy mountain pass",
        "characters": ["hannibal", "carthaginian-soldier"],
        "setting": "Alpine pass in winter, 218 BCE",
        "image_id": null
      },
      "source_ids": ["roman-history.s03"]
    },
    { "n": 2, "role": "event_and_result", "body": "...", "blocks": [], "names": [], "image": null, "source_ids": ["roman-history.s03"] }
  ]
}
```

| Field | Rule |
|---|---|
| `heading` | Names the moment, at most 6 words |
| `pages` | Exactly 2. `n` is 1 then 2 |
| `role` | Page 1 / page 2 pairs: `before_and_cause` / `event_and_result` (events, eras and modern incidents), `situation_and_drive` / `deeds_and_result` (people) |
| `body` | Plain text, no markdown. 1 or 2 paragraphs split by one blank line |
| `blocks` | 0 or 1 item. `key` (1 or 2 sentences, at most 30 words) on the page where the fact happens. `context` (2 or 3 sentences, at most 60 words) on page 1 only, at most 1 per lesson. The app shows the labels "Key point" and "Behind the story", so blocks carry no title |
| `names` | Name chips, at most 3 per page. `name` must appear in that page's `body`. `tag` at most 8 words |
| `image` | `null` or one brief. `scene_brief` 8 to 25 words, asks for no text. `characters` are ids from `backend/data/characters.json`. `image_id` is `null` until the puppet image exists, then an id in the title's `images` (licence `OWN`) |
| `source_ids` | On every page, block and name chip, at least 1, each in the title's `sources` |

**Not in a v2 lesson file:** `body`, `reading_minutes`, `image_ids` and `source_ids` at lesson level. The importer builds them (2.4), so the file has one copy of the text.

**Word count of a page** = words in `body` + words in its block. Name-chip tags do not count (they are a tap-to-see line, not reading text).

### 2.3 Quiz question (both formats)

Three new fields. Optional in the file (default `null`), always present on the wire.

| Field | Values | Rule (v2 titles) |
|---|---|---|
| `quiz_set` | `"mini"` \| `"final"` \| `null` | Required. `null` only in v1 titles |
| `page` | `1` \| `2` \| `null` | Required. The page of `lesson_id` that proves the answer |
| `quote` | string ≤200 \| `null` | Required. Words copied from that page's body or block (case and spacing may differ) that prove the answer |

`lesson_id` is required in v2 (it is nullable in v1).

### 2.4 What the importer builds for a v2 lesson

| Field | Built as |
|---|---|
| `body` | Page 1 paragraphs, then its block as `> **Key point.** text` or `> **Behind the story.** text`, then `![](image id)` if page 2 has a made image and page 1 has one too, then page 2 the same way. Uses only the CONTRACTS 2.2 markdown subset, so the current Reader shows a v2 lesson as one readable page |
| `reading_minutes` | CONTRACTS 2.2 formula on that `body` |
| `image_ids` | Made page images in page order. `[0]` is the hero, as today |
| `source_ids` | Every source id used by the pages, blocks and chips, sorted |

### 2.5 Characters (`backend/data/characters.json`)

One list for the whole app, so a person looks the same in every title.

```json
{ "characters": [ { "id": "hannibal", "name": "Hannibal", "kind": "person", "look": "Carthaginian general, bronze helmet, red cloak" } ] }
```

`kind` is `person` (a named figure) or `type` (a generic figure such as `roman-senator`). Ids are slugs. The validator fails a character whose name contains "Guru" (rules 11: never depict a Sikh Guru).

### 2.6 Stored source text (`backend/data/source_text/<id>.json`)

```json
{ "title_id": "roman-history", "sources": { "roman-history.s03": "The Punic Wars were a series of wars ..." } }
```

The Wikipedia text the lessons were written from, keyed by source id. Not served. `python -m ingest.cli keep-source-text <id>` writes it from a v1 title before the rewrite (it refuses a v2 title and never overwrites). The validator checks each sentence against it (section 6, WARN).

---

## 3. API shape (`GET /v1/titles/{id}`)

All changes are additions, so the current app (tolerant reader, CONTRACTS P7) keeps working.

| Where | New field | v1 title | v2 title |
|---|---|---|---|
| Title detail | `lesson_format` | `1` | `2` |
| Lesson | `pages` | `[]` | 2 pages |
| Lesson | `body`, `reading_minutes`, `image_ids`, `source_ids` | as stored | built (2.4) |
| Page | `n, role, body, blocks, names, image_id, source_ids` | | `image_id` replaces the brief: the wire carries no `scene_brief`, `characters` or `setting` |
| Quiz question | `quiz_set`, `page`, `quote` | `null` | set |

Catalogue, feed, credits and sync are unchanged. `lesson_format` is a detail field, not a summary field, so the catalogue and its version do not move.

---

## 4. Quizzes

### 4.1 Lesson pairs

Pair *k* is lessons `2k-1` and `2k` (pair 1 = lessons 1 and 2). With an odd lesson count, the last lesson is a pair alone.

### 4.2 Banks

| Bank | Size | Questions come from |
|---|---|---|
| Mini bank, one per pair | 4 to 8 questions with `quiz_set: "mini"` | Only the lessons of that pair |
| Final bank, one per title | 10 to 12 questions with `quiz_set: "final"` | Any lesson, at least 1 per pair |

A question is in one bank only, so the final test never repeats a mini quiz question.
`key` blocks are the first choice for questions (WARN when a key block has no question). A question whose `quote` is in a `context` block must say "according to the lesson" in its prompt.

### 4.3 What the app shows

| Moment | Shows |
|---|---|
| After the 2nd lesson of a pair | Mini quiz: 5 questions from the pair's bank (all of them when the bank has 4). Unseen first, the same pick rule as CONTRACTS 7.1 with 5 in place of 6. Result: "N of 5" and "Review lessons you missed". Skippable |
| After the last lesson | Final test: the whole final bank, in lesson order. Result with a rating band (4.4) |
| Quiz tab | Final test, plus the mini quiz of every pair whose lessons are done |

No server state: attempts are `quiz_results` rows as today. The kind of attempt is known from its `question_ids` (each question carries `quiz_set` and `lesson_id`), so the sync record does not change.

### 4.4 Rating bands (final test)

Score = correct first answers ÷ questions shown, as a percent, rounded down.

| Percent | Band | Line under it |
|---|---|---|
| 90 to 100 | Master | You know this story inside out. |
| 70 to 89 | Strong | A few details to look at again. |
| 50 to 69 | Getting there | Reread the lessons you missed, then try again. |
| 0 to 49 | Just starting | Go through the lessons once more, then retry. |

Fixed app copy (no data field). The best band per title is shown on the Home quiz tile in place of the score.

---

## 5. App changes (list only, not built here)

1. Models: parse `lesson_format`, `Lesson.pages` (page, block, name chip, `image_id`) and `QuizQuestion.quizSet`, `page`, `quote`. Old payloads keep parsing (missing = `[]` / `null`).
2. Reader: for a lesson with `pages`, show 2 pages with page dots and swipe or Next. `key` and `context` as cards in two colours (rules open question 2). Name chips as tappable words that show the tag. The page image when `image_id` resolves, nothing (no gap, no placeholder) when it does not. Lessons without `pages` render `body` as today.
3. Progress: a lesson is complete when page 2 is reached. Store the open page locally so a reader resumes on it (not synced).
4. Mini quiz after the 2nd lesson of each pair, final test after the last lesson, rating band screen (4.3, 4.4). "Review lessons you missed" opens the lesson and page of the first missed question.
5. Quiz tab and Home tile for v2 titles (4.3). v1 titles keep the random 6.
6. Read aloud: speak page body then its block, page by page.
7. Show the proving `quote` under the explanation after an answer ("From the lesson: ...").
8. Tests: model parsing of a v2 sample, Reader with and without a page image, mini quiz pick, band boundaries (49, 50, 69, 70, 89, 90).

No drift schema bump and no sync change are needed.

---

## 6. Validator: `tools/validate_lessons.py`

Run from the repo root: `backend\.venv\Scripts\python tools\validate_lessons.py [<id> ...]` (no ids = every v2 title in `backend/data/titles`). Exit 1 on any FAIL. The same FAIL checks run in the publish gate as **G11**, so a v2 title that fails cannot be published. The logic lives in `backend/ingest/lesson_format.py` (standard library only).

| Check (rules 9 and 10) | Result |
|---|---|
| More than 12 lessons, or a lesson without exactly 2 pages, or `n` not 1 then 2 | FAIL |
| Heading over 6 words | FAIL |
| Page roles not a valid pair (2.2) | FAIL |
| Page words outside 80 to 170 | FAIL |
| Page words outside 100 to 120 | WARN |
| A sentence over 20 words | FAIL |
| More than 2 paragraphs in a page body, or markdown in it | FAIL |
| More than 1 block on a page, more than 1 `context` per lesson, `context` on page 2 | FAIL |
| `key` over 30 words or 3+ sentences, `context` over 60 words or outside 2 to 3 sentences | FAIL |
| Block sentence repeated in the body | FAIL |
| More than 3 name chips on a page, a tag over 8 words, a chip name not in the body | FAIL |
| A name chipped twice in the title | WARN |
| A page, block or chip with no `source_ids`, or an id not in the title's sources | FAIL |
| Image: `scene_brief` outside 8 to 25 words, asks for text (text, words, letters, label, caption, sign, writing, inscription, numbers), unknown character id, a Guru character, `image_id` not in `images` | FAIL |
| Parentheses, semicolons, "however", "notably" anywhere in a page or block | FAIL |
| A sentence whose numbers or names are not in the cited source text (quiz grounding method: numbers and capitalised names, accent-folded, stem match) | WARN |
| No stored source text for the title | WARN |
| Quiz: v2 question without `quiz_set`, `lesson_id`, `page` or `quote` | FAIL |
| Quiz: `quote` not found in that lesson page (body or block) | FAIL |
| Quiz: mini bank of a pair outside 4 to 8, or a mini question citing a lesson outside its pair | FAIL (by construction: the pair is read from `lesson_id`, so this is the bank size) |
| Quiz: final bank outside 10 to 12, or a pair with no final question | FAIL |
| Quiz: quote in a `context` block and the prompt lacks "according to the lesson" | FAIL |
| Quiz: a `key` block no question quotes | WARN |

Not checked by the tool (review checklist, rules 10): past tense, plain words, page 1 really gives the cause, the block is worth a card, a date never stands alone.

---

## 7. Gate and source rules

- **G11 (new):** a v2 title passes every FAIL check of section 6. WARNs are printed by `report` and `check`, never block.
- **G2:** for v2 lessons the 80 to 700 word check runs on the built `body` as before (2 pages always land inside it).
- **G7 relaxed for the person card too (D64).** Lessons and `context` blocks need only their stored source, and Wikipedia is accepted for motives (rules 6, D63). Each person claim (trait, change, odds beaten, core idea, use today) needs 1 source: the stored Wikipedia text, or a citation that is not only `low`. A second source is added only where it matters: a disputed fact, or a fact Wikipedia lacks. A leader or thinker with no person block fails G7.
- **People titles (D64).** Page roles are `situation_and_drive` / `deeds_and_result`, and a topic may not use them (or a person title the topic pair): FAIL. A person claim that cites the stored text is grounded like a lesson sentence: WARN. When `legend_note` is set, or the id is `romulus`, `sun-tzu` or `chanakya`, at least one page or block must say "legend": WARN. A draft leader or thinker may be stored with `person: null` (only a draft, never served).
- `ingest.cli wiki <id>` refuses to overwrite a v2 title without `--force` (it would replace the rewrite with raw Wikipedia text).

---

## 8. Migration of the 28 titles

All 28 are `draft` topics with 6 to 12 v1 lessons, about 107,000 words in total, no quiz and no feed facts yet. Each title moves alone; until it does, it stays v1 and keeps working.

Per title, in order:

1. `python -m ingest.cli keep-source-text <id>`: stores the current lesson text by source id. Commit.
2. Pick the beats: the research file `docs/research/<id>.md` already lists 12 turning points, Behind-the-story and Key-point candidates and hedges for 27 titles (roman-history, the pilot, has none). Keep at most 12, in time order, and merge beats whose stored text cannot fill 2 pages without padding.
3. Rewrite (section 9), set `lesson_format: 2`, keep `sources`, `images` and the title fields. Add any new characters to `backend/data/characters.json`.
4. Write the quiz banks (section 4) from the rewritten pages only.
5. `python tools/validate_lessons.py <id>` until 0 FAIL. Read every WARN.
6. `python -m ingest.cli check <id>`, then owner review with the rules 10 checklist, then the usual `review` and `publish`.

Lesson ids: v2 lessons are numbered again from `l01`. That is safe now because nothing is published and the stored progress of testers points at draft content (CONTRACTS 3.6: rows whose id no longer exists are ignored). After a title is published, its lesson ids follow P1 (never reused).

Images: the title's `hero_image_id` and its Commons images stay in `images`. A v2 lesson no longer points at the old lesson images, so the rewrite removes them from `images` and keeps only the hero (owner decision for the pilot, 14 Dec 2026). Page images come later as `OWN` puppet art (rules 11).

Order: roman-history (pilot, this branch), then the titles whose research is web-checked (`docs/research/web`), then the rest. One branch per batch of about 4 titles. Feed facts (Gemini step) are drafted after the rewrite, from the pages.

---

## 9. How a lesson gets rewritten

The writer (a Claude session) follows rules 5 and 6 exactly:

1. Read the stored source text for the beat (section 2.6), never the live article.
2. List the facts: who, what, when, why, result. Drop citations, parenthetical dates, pronunciations, trivia, long name lists, quotes over 15 words.
3. Page 1: the world before and the cause (or the person's situation and drive). Page 2: what happened and what changed.
4. Short sentences, past tense, a year always with its event, 100 to 120 words per page counting the block.
5. Block only when it earns a card: one `key` fact the lesson cannot be understood without, or one `context` motive that the stored text proves. Interpretation only as "Historians such as X argue ...". Hedges ("probably", "may have") stay hedges. Where sources disagree: "Sources differ" and both, or leave it out.
6. Source ids on every page, block and chip. Image brief only where a scene helps, about one per lesson.
7. Quiz questions from the pages, each with its lesson, page and the quote that proves it.
8. Run the validator, fix every FAIL, read every WARN.
