# Rewrite progress (lesson format v2)

Branch `content/rewrite`. Prompt: Plan `prompts/rewrite.txt`. roman-history is the approved pilot and is not redone.
Resume from the first title below that is not `done`.

## Notes for every title

- Lessons follow docs/LESSON_FORMAT_RULES.md. Every title passes `tools/validate_lessons.py` with 0 FAIL and the publish gate.
- Status stays `draft`. Quiz items stay `needs_check`.
- Each title holds a picked quiz: 5 mini questions per lesson pair and a 12-question final, chosen from the Gemini bank.
- The full Gemini bank (about 9 questions per pair plus a final pool of about 25) and 25 feed facts are in
  `backend/data/drafts/<id>.quiz.json` and `<id>.feed.json`. These are gitignored (backend/.gitignore), so they exist
  only in this worktree. `check_quiz_grounding.py` reports 0 FAIL on each bank.
- Open for the owner, all titles: `backend/data/characters.json` only has Roman characters and is outside this session's
  edit scope. Image briefs therefore list `characters: []` and describe people in the brief. Add character ids later.
- Open for the owner, all titles: no `backend/data/source_text/<id>.json` exists outside roman-history (also outside edit
  scope), so the validator WARNs that grounding is not checked. Facts were checked by hand against the stored text
  and the live Wikipedia article.
- `check_quiz_grounding.py` reads `lesson["body"]`, which v2 title files do not store. It was run on a copy of the
  title expanded with `ingest.lesson_format.expand_title`.

## Titles

| # | Title | State | Open issues |
|---|---|---|---|
| 1 | ancient-greece | done | Review docs/review/ancient-greece.md risky claims. 9 key blocks have no quiz question. |
| 2 | ancient-egypt | done | Review docs/review/ancient-egypt.md risky claims. Unification date: Wikipedia c. 3150 BC vs Britannica c. 2900 BC. |
| 3 | ancient-india | done | Review docs/review/ancient-india.md risky claims. Maurya end: 185 BCE (lead) vs 180 BCE (body). Scope stays Maurya to Gupta; owner research on the Indus Valley was not used. |
| 4 | vikings | done | Review docs/review/vikings.md risky claims (Polotsk and Turov in Belarus is general knowledge). |
| 5 | mongol-empire | done | Review docs/review/mongol-empire.md risky claims. Draft quiz #72 explanation edited by hand (1300s to early 14th century). |
| 6 | renaissance | done | Review docs/review/renaissance.md risky claims (Pazzi plot, Black Death theories, 1516 image date). |
| 7 | ottoman-empire | done | Review docs/review/ottoman-empire.md risky claims, esp. the Armenian genocide wording (L11) and Ankara date (s11 28 July vs owner research 20 July). |
| 8 | black-death | done | Feed facts NOT drafted: Gemini daily quota hit (HTTP 429). Rerun quiz step for feed. Review risky claims, esp. Jewish persecution figures (L4). |
| 9 | sikh-history | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Title quiz is empty, so validator and gate FAIL on quiz only. Rerun finish.sh. Text needs owner review with Sikh sources: Guru execution accounts, Ghallughara dates, image briefs (no Gurus shown). |
| 10 | maratha-empire | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Title quiz empty; validator and gate FAIL on quiz only. Rerun finish.sh. Review risky claims (Afzal Khan meeting, Agra escape hedge). |
| 11 | rajput-history | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. 11 lessons. Review risky claims (jauhar wording, Padmavati legend hedge, Haldighati). |
| 12 | indian-independence | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Review risky claims (death tolls as ranges, two-nation framing, INA impact). |
| 13 | green-revolution | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. 11 lessons. Review Bengal famine toll range and Gaud quote. |
| 14 | industrial-revolution | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Bessemer lesson is post-1840 by design. |
| 15 | american-revolution | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. 11 lessons. Who fired first at Lexington left open. |
| 16 | french-revolution | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Terror toll uses s09 figures; higher 40,000 estimate avoided. |
| 17 | napoleon | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Russia losses hedged as uncertain; Waterloo credit shared. |
| 18 | russian-revolution | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Old Style and New Style dates explained in L4 context block; Romanov order hedged. |
| 19 | british-empire | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Opium War framed from both sides; Bengal famine figure avoided. |

- 2026-12-15 session paused (usage limit): 19 of 27 done. Next: american-civil-war (facts pulled for 1860 to Gettysburg, no spec written yet), then ww1, ww2, cold-war, space-history, great-depression, dotcom-bubble, housing-crisis. Quiz still NOT drafted for sikh-history onward: Gemini daily quota (HTTP 429); rerun scratchpad finish.sh per title when quota resets, plus black-death feed facts.
| 20 | american-civil-war | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. 11 lessons. Death toll given as 700,000 with higher newer estimates noted. |
| 21 | ww1 | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Causes left plural; Versailles link to WWII hedged. |
| 22 | ww2 | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Holocaust lesson needs owner read. Death toll and bomb toll given as ranges. |
| 23 | cold-war | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Start and end dates hedged; USSR collapse causes left plural. |
| 24 | space-history | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. No dated as-of figures used; Armstrong quote paraphrased. |
| 25 | great-depression | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. Causes left plural; crash hedged as trigger; New Deal effect hedged. 11 lessons. |
| 26 | dotcom-bubble | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. 9 lessons. Gemini file facts from blogs/forex not used unless on Wikipedia. No single burst cause stated. |
| 27 | housing-crisis | done | QUIZ NOT DRAFTED: Gemini daily quota (HTTP 429). Rerun finish.sh. 10 lessons. Blame left plural; TARP cost given as CBO estimate only. |

## Quiz fill (branch content/quiz-fill)

Prompt: Plan `prompts/quizfill.txt`. Questions hand-written from the stored lesson text (no Gemini). Each title gets
6 mini questions per lesson pair and 12 final questions in the title file. The full final pool (about 25) is in the
gitignored `backend/data/drafts/<id>.quiz.json`. Every question has a lesson id, page and a quote under 15 words
found word for word on that page. All `needs_check`. Status stays `draft`.
Wrong page roles (people roles on a topic title) were corrected where the validator FAILed; lesson text untouched.
State: all 11 titles done (american-civil-war, british-empire, cold-war, dotcom-bubble, great-depression,
housing-crisis, napoleon, russian-revolution, space-history, ww1, ww2). Open: 38 key blocks across these titles have no
question quoting them (validator WARN only); the pool files in backend/data/drafts exist only in the wt_quizfill worktree.

| Title | Mini | Final in title | Final pool | Grounding | Validator |
|---|---|---|---|---|---|
| ww1 | 36 (6 x 6 pairs) | 12 | 26 | 0 FAIL 0 WARN | 0 FAIL (3 lessons' page roles fixed) |
| ww2 | 36 (6 x 6 pairs) | 12 | 27 | 0 FAIL 0 WARN | 0 FAIL (L7 page roles fixed) |
| cold-war | 36 (6 x 6 pairs) | 12 | 26 | 0 FAIL 0 WARN | 0 FAIL (5 lessons' page roles fixed) |
| napoleon | 36 (6 x 6 pairs) | 12 | 27 | 0 FAIL 0 WARN | 0 FAIL (7 lessons' page roles fixed) |
| russian-revolution | 36 (6 x 6 pairs) | 12 | 26 | 0 FAIL 0 WARN | 0 FAIL (page roles fixed) |
| british-empire | 36 (6 x 6 pairs) | 12 | 26 | 0 FAIL 0 WARN | 0 FAIL |
| american-civil-war | 36 (6 x 6 pairs; pair 6 is L11 alone) | 12 | 24 | 0 FAIL 0 WARN | 0 FAIL |
| space-history | 36 (6 x 6 pairs) | 12 | 26 | 0 FAIL 0 WARN | 0 FAIL |
| great-depression | 36 (6 x 6 pairs; pair 6 is L11 alone) | 12 | 24 | 0 FAIL 0 WARN | 0 FAIL |
| dotcom-bubble | 30 (6 x 5 pairs; pair 5 is L9 alone) | 12 | 24 | 0 FAIL 0 WARN | 0 FAIL |
| housing-crisis | 30 (6 x 5 pairs) | 12 | 23 | 0 FAIL 0 WARN | 0 FAIL |

## Lengthen pages (branch content/lengthen-c)

- napoleon: 8 pages lengthened to 107-114 words, insert-only, validator and grounding 0 FAIL.
- rajput-history: 5 pages lengthened to 108-114 words, insert-only, validator and grounding 0 FAIL.
- russian-revolution: 4 pages lengthened to 107-113 words, insert-only, validator and grounding 0 FAIL.
- marcus-aurelius: no pages under 90 words; 1 quiz quote cut under 15 words; validator and grounding 0 FAIL.
- mongol-empire: no pages under 90 words; 12 quiz quotes cut under 15 words; validator and grounding 0 FAIL.
- ottoman-empire: no pages under 90 words; 20 quiz quotes cut under 15 words; validator and grounding 0 FAIL.
- renaissance: no pages under 90 words; 2 proving sentences added for quiz #23 and #32, 15 quotes cut under 15 words; validator and grounding 0 FAIL.
## Lengthen A (branch content/lengthen-a)

- american-revolution: 1 page lengthened (l06 p1), facts from stored s01.
- black-death: 1 page lengthened (l03 p2). Quote shortening taken from content/quote-fix 8c244eb (incl. feed f017). Quiz #12 and #16 got one new proving sentence each (l05 p2, l07 p1).
- ancient-greece: no page under 90 words. Fixed "They they" in l12 p1.
- ancient-india: no page under 90 words. Kalinga now around 261 BCE, some say 260 (l03 p2). Maurya end around 185 BCE, some say 180 (l04 p2). Two sentences each because semicolons are banned.
- ancient-egypt: no page under 90 words, no change. Validator and grounding 0 FAIL.
- american-civil-war: 10 pages lengthened to 100-115 words from the live Wikipedia articles already cited on each page. No stored source text for this title.
- british-empire: 11 pages lengthened to 100-115 words from the live Wikipedia articles already cited on each page. No stored source text for this title.
- cold-war: 13 pages lengthened to 100-115 words from the live Wikipedia articles already cited on each page. No stored source text for this title.
## Lengthen D (branch content/lengthen-d)

Pages under 90 words lengthened to 100-115 by inserted sentences only; no existing sentence edited.

- sikh-history: 2 pages lengthened (L4 p1 from the PunjabSaga Sikh source, L9 p2 from Sikh Confederacy); 9 pages remain at 90-99; validator 0 FAIL, grounding 0 FAIL.
- space-history: 16 pages lengthened from the Wikipedia articles already in its sources; 8 pages remain at 90-99; validator 0 FAIL, grounding 0 FAIL.
- vikings: no changes, all 18 pages already have 100+ words; validator 0 FAIL, grounding 0 FAIL.
- ww1: 11 pages lengthened from the Wikipedia articles already in its sources; 8 pages remain at 90-99; validator 0 FAIL, grounding 0 FAIL.
- ww2: 13 pages lengthened from the Wikipedia articles already in its sources; 6 pages remain at 90-99; validator 0 FAIL, grounding 0 FAIL.
## Lengthen B (branch content/lengthen-b)

- chhatrapati-shivaji-maharaj: no pages under 90 words, nothing changed
- cleopatra-vii: no pages under 90 words, nothing changed
- french-revolution: 1 page lengthened (L7p2), from stored s07; L8 vote claim untouched
- maratha-empire: 3 pages lengthened (L8p1, L8p2, L11p1), facts from the pages' cited live Wikipedia articles
- indian-independence: 4 pages lengthened (L2p1, L3p1, L6p2, L7p1), facts from the pages' cited live Wikipedia articles
- green-revolution: 4 pages lengthened (L4p1, L4p2, L6p1, L6p2), all from stored source text
- industrial-revolution: 6 pages lengthened (L2p2, L3p1, L4p2, L6p1, L6p2, L7p1), all from stored source text
- housing-crisis: 9 pages lengthened, facts from live Wikipedia articles already in the title's sources; L3p1 adds s01
- dotcom-bubble: 11 pages lengthened, facts from live Wikipedia articles already in the title's sources; L9p2 adds s01
- great-depression: 15 pages lengthened, facts from live Wikipedia articles already in the title's sources; L4p2 adds s07
