# Leaders, weekly test and Meanwhile: the shared contract

25 December 2026. The owner approved these screens. Pictures: `docs/design/leaders/screens-1.webp`, `screens-2.webp`, `screens-3.webp` (numbered 1 to 24). Exact sizes, words and behaviour: `helpers.template.txt`, `screens.template.txt` and `state.template.txt` beside them. They are the source of the design canvas, for reading only.

This file and everything already on `leaders/base` is fixed. A session that needs a change to it says so in its report and works around it.

## 1. Rules for everyone
- **Never fake data.** Every line of history comes from a lesson in `backend/data/titles` and carries its `lesson`. No invented quotes, numbers, votes, streaks or scores. Advice is ours and is labelled "Our take" or "Try today". The scores and progress in the pictures are samples: the app shows real ones or nothing.
- Pictures must match the event. No picture: use the leader's portrait. Never a different place or an old man for a young one.
- Look: calm and minimal, picture first, one theme (dark and light), Lexend, rounded boxes, no all-caps labels. Use `context.mx`, `MxText`, `MxSpace` and the widgets in `core/widgets`. New shared widgets go in your own folder.
- A section with nothing true to show hides itself. Loading, error with "Try again", and empty states on every page.
- Text size, screen reader labels and reduce motion as in the rest of the app. 48 px touch targets.
- Words: short, plain, British spelling as in the app.

## 2. API (built)
| Path | Body |
|---|---|
| `GET /v1/leaders` | `leaders[]` (`id, name, voice, ready, hook, chapter_count`), `problems[]`, `pairs[]` |
| `GET /v1/leaders/{id}` | `id, name, voice, title_id, hook, chapters[], sources[]`; 404 `leader_not_found` when not ready |
| `GET /v1/meanwhile` | `years[]` (`year, places[]` with `place, text, image, lesson`) |

The data is the JSON in `backend/data/leaders` and `backend/data/meanwhile.json`. A leader is ready when `<id>.json` exists. Leader ids are the onboarding keys (`shivaji-maharaj`, `ranjit-singh`), not title ids.

**Chapters**, always these five in this order: `who` Who he was, `rise` How he won power, `keep` How he kept it, `overcome` What he overcame, `yours` Make it yours ("she" where right).

**Cards**: `id, type, image, title, body, big?, take?, options?, did?, lesson`. Types: `story`; `choice` (what would you do: 3 options, `did` = what the leader really did) always followed by a `reveal`; `cost` (what not to copy); `try` (one habit for today, in `take`). `take` is advice, everything else is history.

**Images**: `leader:<id>`, `scene:<file in app/assets/leader_scenes>`, `topic:<title id>`. Show them with `StoryImage` (`features/shared/story_image.dart`).

In the app: `leadersIndexProvider`, `leaderProvider(id)`, `meanwhileProvider` (`data/repositories/story_repository.dart`), `pickedLeaderIdsProvider` (`features/shared/picked_leaders.dart`). Tests override `storySourceProvider` with `FakeStorySource` (`test/fakes/fake_story_source.dart`).

## 3. Leader chat
`POST /v1/leaders/{id}/chat`, signed in, body `{message, install_id?}` as the topic chat (CONTRACTS 16).
200: `{kind: "answer"|"out_of_scope"|"help", text, chapter_refs: ["keep"], remaining_today, message_id}`. Errors, limits and daily caps are the topic chat's, and the two share one allowance.
History is stored in the same table with title id `leader-<id>`, so `GET` and `DELETE /v1/me/chat/leader-<id>` already work and the 5 day retention applies. No migration. Stored `lesson_refs` of a leader turn hold `{"chapter": "keep"}`.

- Speaks as the leader ("I") when `voice` is `leader`. When `voice` is `max`, Max answers about them; the AI never speaks as Guru Gobind Singh Ji.
- Uses only that leader's chapters and the lessons they point to. No invented quotes or events; a question outside them gets an honest "I can only answer from my own life" and a follow-up question.
- Practical advice for the person's problem, tied to one thing the leader did. Never advises violence, revenge, manipulation or breaking the law, even when the leader did it.
- If someone may be in danger or wants to hurt themselves or others: `kind: "help"`, a fixed, server-written, kind text outside the character that asks them to reach a person they trust or local emergency services. Checked before the model and again on its answer.
- The screen always shows "AI, based on his real life" (or "her"), and opens after all 5 chapters are done.

## 4. Records
What the person did, through `recordStoreProvider` and `recordsProvider(kind)` (`data/records/record_store.dart`). Never read or write the settings table for this.

| Kind | Key | Data |
|---|---|---|
| `chapter` | `napoleon.who` | `{}` |
| `habit` | `napoleon.yours-1` | `{status: new, worked or not_yet, note: text, at most 500 characters}` |
| `pairChoice` | pair id | `{leader_id}` |
| `weeklyTest` | the Monday, `2026-12-21` | `{score, total, parts: [{id, right, total}], wrong_ids: [question ids]}` |
| `recall` | question id | `{box: 1 to 4, due: "2026-12-28"}` |

A chapter is done when its last card has been reached. Notes are private: they are never logged and never sent to the chat.

## 5. Weekly test and ideas that come back
- Only from lessons finished and leader chapters done since Monday, local time. Questions are the titles' own quiz questions for those lessons; a leader chapter counts through the lessons its cards point to. 15 questions, 20 in a week with over 10 lessons, fewer when there are fewer true questions, no test under 5.
- Opens on Sunday, and stays open until the next Sunday. Result: score, one bar per topic or leader, "Read these again" links.
- A question missed in any quiz comes back after 3 days, then 7, then 21, then it is done. Right moves it on, wrong starts it again. At most one a day on Home.
- `TodaySection` on Home shows the idea that is due and the open test, and hides when there is neither.

## 6. Fix round, 25 December 2026
Set 1 is joined on `leaders/joined`. The owner's decisions: everyone picks 2 or 3 leaders in onboarding (no skipping); Cleopatra's card about her sister, the Surat card, "Chats are kept for 5 days" and "Clear this chat" stay as they are.

Edit only your own paths. Everything else is read only.

| Session | Paths |
|---|---|
| Leader picks | `app/lib/features/onboarding/**`, `app/lib/features/shared/picked_leaders.dart`, `app/lib/app/router.dart`, `app/lib/data/db/tables/user_tables.dart`, `app/lib/data/db/daos/settings_dao.dart`, `backend/app/services/sync.py`, `backend/tests/test_sync.py`, `docs/CONTRACTS.md` section 15, `app/test/features/onboarding_flow_test.dart`, `app/test/features/first_run_flow_test.dart`, `app/test/features/onboarding/**`, `app/test/data/db/**`, `app/test/data/sync/**` |
| Meanwhile fixes | `backend/data/meanwhile.json`, `backend/tests/test_meanwhile_content.py`, `app/lib/features/meanwhile/**`, `app/test/features/meanwhile/**` |
| Leader fixes | `app/lib/features/leaders/**`, `app/lib/features/playbook/**`, `app/lib/features/leader_problems/**`, `app/lib/data/models/leader.dart`, `backend/data/leaders/**`, `tools/validate_leaders.py`, `backend/tests/test_leader_content.py`, `docs/review/leaders/**`, `app/test/features/leaders/**`, `app/test/features/playbook/**` |
| Reminder and privacy | `app/lib/app/app.dart`, `app/lib/features/reminder/**`, `app/android/**`, `app/test/features/reminder/**`, `app/test/app_harness.dart`, `backend/app/templates/privacy.html`, `docs/store/PRIVACY_POLICY.md`, `docs/CONTRACTS.md` section 16 |
| Chat with the real AI | `backend/app/services/leader_chat/**`, `backend/tests/test_leader_chat.py`, `docs/review/leader-chat-real.md` |
