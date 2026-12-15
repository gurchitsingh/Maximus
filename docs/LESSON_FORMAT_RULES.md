# Maximus Lesson Format Rules (v2, owner-approved numbers)

Purpose: fixed rules for turning Wikipedia (and other source) text into lessons. Every lesson in every title follows this. A validator in the ingest pipeline enforces the numbers.

## 1. Title shape

- Max **12 lessons** per title. Pick the most important moments, cut the rest.
- Each lesson has exactly **2 pages**.
- Mini quiz (4-5 questions) after every 2 lessons. Final test (10-12 questions) at the end.
- Lesson heading: max 6 words, names the moment, not the topic ("Hannibal crosses the Alps", not "The Second Punic War").

## 2. Page rules

| Rule | Value |
|---|---|
| Words per page | **100-120** target (blocks included) |
| Hard cap | **170 words** |
| Sentence length | max 20 words |
| Paragraphs per page | 1-2 short body paragraphs (+ at most 1 block) |
| Tense | past tense, plain words |
| Dates | year or "in 1453", always with the event, never alone |
| Parentheses, "however", "notably", semicolons | not allowed |
| Image | optional on any page, max 1 per page, only where it helps (a scene, a place, a moment). Puppet style, 3:4, no text |

## 3. What each page does

**Events and eras** (wars, bubbles, pandemics, empires)
- Page 1 = before and cause: what the world was like, what pressure built up.
- Page 2 = what happened and the result: the turning point, the outcome, what changed.

**People** (leaders, thinkers)
- Page 1 = their situation and drive: where they stood, what they wanted, what shaped them.
- Page 2 = what they did and what it led to.

**Modern incidents** (COVID, dot-com bubble)
- Page 1 = what was going on and who the key names were.
- Page 2 = how it unfolded and how it ended.

## 4. Blocks (the highlighted parts)

A page body is plain text plus **at most one block**. Blocks are visually separated cards inside the page.

| Block | Use | Limit |
|---|---|---|
| `key` ("Key point") | The single fact the lesson cannot be understood without. A turning point, a cause, a number that matters. | 1-2 sentences, max 30 words |
| `context` ("Behind the story") | Off-to-the-side fact that is not the main event but explains why someone acted. Motives, a past humiliation, a family event, what the world believed then. | 2-3 sentences, max 60 words, max **1 per lesson** |
| `name` (name chip) | First mention of a person, place or term that matters later. Shows a one-line tag. | max 3 per page, tag max 8 words |

Rules for blocks:
- A block replaces body words, it does not add to them. Page total stays inside the word rule.
- `key` goes on the page where the fact happens. `context` goes on page 1 only, since it explains the setup.
- Do not repeat the block's sentence in the body.
- Every block carries its own `source_ids`.

### The context block, with an invented example

Illustration only. This story is made up to show the format, never ships.

> **Behind the story**
> Alexander's father was mocked by neighbouring kings for ruling a poor, weak kingdom. Alexander watched this as a boy and grew determined that no one would ever look down on him.

Why it earns a block: it is not part of the battle story, but it explains why every later campaign happens. Without it the reader sees conquest with no reason.

Use a `context` block only when the text proves the motive. Interpretation by historians is allowed only if worded "Historians such as X argue...".

## 5. How Wikipedia text becomes a lesson

1. **Pick the beats.** From the source article list the turning points. Rank by importance. Keep the top 12 at most, in time order.
2. **Group into pairs.** Each lesson = one cause side + one outcome side.
3. **Extract facts, not sentences.** Write each page from facts (who, what, when, why, result). Never trim a Wikipedia paragraph, rewrite it.
4. **Strip:** citations, parenthetical dates and pronunciations, trivia, long lists of names, quotations over 15 words, disputed side details.
5. **Keep:** the cause, the decision, the number that shows scale, the result.
6. **Pick the block.** Ask: is there one fact that is critical (`key`)? Is there one motive or background that is outside the main story but makes it make sense (`context`)? If neither is clearly true, use none. No filler blocks.
7. **Attach sources** to each page and each block.
8. **Credit.** Keep CC BY-SA attribution for Wikipedia-derived text on the title's sources screen.

## 6. Truth rules

- A lesson may only state facts present in its stored source text.
- Motives, revenge, "what he was thinking", and the world-before context are the risky parts. Wikipedia text is an accepted source for them (owner decision). Add an extra source only when a fact is important to the story and Wikipedia lacks it. Not every lesson needs one. Never invent or guess a motive.
- People titles: the old rule of 2 non-Wikipedia sources per claim is relaxed for lessons, context blocks and the person card (D63, D64). Wikipedia is accepted; a second source only where it matters.
- People titles: traits and wins against the odds are interpretation. Word them as such ("His letters suggest...", "Historians such as X argue..."), never as plain fact. Label legend as legend ("Legend says...", "A later story says...").
- If sources disagree, write "Sources differ" and state both, or leave the point out.
- Words like "probably" and "may have" stay as hedges. Do not turn them into facts.

## 7. Quiz link

- Every question points to a lesson id (and page) and carries the short quote that proves the answer.
- Mini quiz questions come only from the 2 lessons just finished.
- `key` blocks are the first choice for questions. `context` blocks may be asked about only when the question says "according to the lesson".
- Final test draws from all lessons, at least one question per pair.

## 8. Data shape (draft)

```json
{
  "id": "lesson-03",
  "heading": "Hannibal crosses the Alps",
  "pages": [
    {
      "n": 1,
      "role": "before_and_cause",
      "body": "...",
      "blocks": [
        { "type": "context", "title": "Behind the story", "text": "...", "source_ids": ["s2"] }
      ],
      "image": { "id": "img-03", "scene_brief": "Hannibal and one officer on a high pass, elephants below, snow", "characters": ["hannibal"], "setting": "alpine pass in winter" },
      "source_ids": ["s1"]
    },
    {
      "n": 2,
      "role": "event_and_result",
      "body": "...",
      "blocks": [
        { "type": "key", "text": "...", "source_ids": ["s1"] }
      ],
      "source_ids": ["s1"]
    }
  ]
}
```

`role` per kind: `before_and_cause` / `event_and_result` (events), `situation_and_drive` / `deeds_and_result` (people).

## 9. Validator checks (FAIL = blocked from merge)

- Lessons <= 12; pages per lesson == 2.
- Page words 80-170; sentences <= 20 words.
- Blocks per page <= 1; `context` per lesson <= 1; `context` only on page 1.
- Every page and block has `source_ids` that exist in the title.
- Image optional on any page, max 1 per page. If present: `scene_brief` 8-25 words, `characters` use only ids from the character list, no text in the image. The app must show a page fine without an image.
- Banned: parentheses, semicolons, "however", "notably".
- WARN: sentence not found in or near the cited source text (name/number check, same method as the quiz grounding checker).

## 10. Checklist before a lesson passes review

- [ ] Heading names a moment, 6 words or fewer.
- [ ] Page 1 gives the before and the cause. Page 2 gives the event and result.
- [ ] Reads in under 50 seconds per page.
- [ ] Every number and name is in the source.
- [ ] Any motive is in a stored source (Wikipedia is fine).
- [ ] Block, if present, is worth a card. Remove it if not.

## Open questions

1. Should the `key` block be a tap-to-reveal card or always shown? Always shown is the default.
2. Show `context` as a pull-out card in a different colour from `key`? Default: yes, two colours.
3. People titles follow the same rules (pilots: marcus-aurelius, cleopatra-vii, chhatrapati-shivaji-maharaj, D64).

## 11. Images (updated 14 Dec 2026)

- Style: flat 2D paper-puppet characters (round heads, simple dot eyes, thin eyebrows, tiny bodies in accurate period costume, soft drop shadow) on a simple flat scene. No aged map needed, no text, letters or numbers inside the image, no gradients or glow. Same character design across the whole app. Never depict a Sikh Guru.
- Where: any page that gains from seeing a scene, place or moment. Not decorative. Expect roughly one image per lesson on average, so a title has 8-14 images, not 24.
- The rewrite session writes `scene_brief`, `characters` and `setting` for every page that needs one. Images are produced later in batches, so a page with a brief and no file yet must render without a gap.
- Topic posters are separate: a flat landmark or venue as SVG (28). Onboarding leaders are separate: realistic portraits as raster (10).
