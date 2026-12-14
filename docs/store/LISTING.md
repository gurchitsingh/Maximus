# Maximus: Play Store listing (copy-ready)

Built from `docs/APP_DETAILS.md` (status 25 Nov 2026) and `docs/store/` (STORE_LISTING, DATA_SAFETY, PRIVACY_POLICY,
LAUNCH_CHECKLIST). It supersedes the draft in `STORE_LISTING.md` for the app name "Maximus".

**Read first.** The text below describes the app as it must be at launch. Section 9 lists every claim that depends on
something not built yet (quiz and feed content, people titles, onboarding, 9 missing posters). Do not paste a line into
the Console until its row in section 9 is true in the release build. Play limits quoted here (80 / 4,000 / 500 / 30
characters, image sizes) are from memory of the Play Console and are UNVERIFIED, as in `STORE_LISTING.md`. Re-check them
in the Console.

## 1. App name

`Maximus` (7 characters). Package id `com.gurchit.maximus.maximus` is permanent once uploaded (LAUNCH_CHECKLIST).

## 2. Short description (limit 80)

```
Learn history in short lessons. Quiz yourself, scroll facts, ask the chat.
```

74 characters. Every part is a shipped feature (reader, quiz, feed, chat). Alternative if the quiz is still hidden at
launch: `Learn history in short lessons. Scroll facts and ask the chat about a title.` (78)

## 3. Full description (limit 4,000)

```
Maximus is a history study app. Browse a library of posters, add the ones you want to your study list, and learn them as short lessons. It is not a news app, and it does not replace a teacher or a textbook.

WHAT YOU CAN DO
- Browse 28 history topics in a poster library, from the ancient world and India to revolutions, wars, the space race and money crashes.
- Meet great leaders and thinkers in "Think Like...": 40 leaders and 11 thinkers, each with a short profile.
- Add titles to your study list and track your progress on each one.
- Read lessons of about 400 words, with images and credit lines. Have a lesson read aloud with your device's voice.
- Test yourself with a 6-question quiz per title and see what you missed.
- Scroll a feed of short facts drawn from the topics on your study list. Save or like the ones you want, and tap "Go deeper" to open the lesson.
- Ask the chat about the title you are reading. It answers from that title's lessons and says which lesson it used. If you ask something off-topic, it politely declines.
- Rate titles with a thumbs up, okay or thumbs down. Your match percentage, "You'll like this: 87%", is worked out on your phone from your interests, ratings and progress.
- Start your day with a fact of the day, and see what happened on this day in history.
- Choose a dark or light theme and your text size.

WORKS OFFLINE
Reading, quizzes, the feed and your study list keep working without a connection. Signing in, syncing and chat need the internet.

YOUR ACCOUNT
You sign in with Google, or with an email and a password. Your study list, ratings, progress, quiz scores, saved facts and settings are backed up to our server, so they follow you to a new phone. Chat messages are kept for 5 days and then deleted. You can delete your account and its data inside the app (Settings, Delete my account) or on our web page. There are no ads and no purchases, and we do not sell your data.

ABOUT THE CHAT
Chat answers are written by AI and can be wrong. Check anything important against the lesson or another source.

ABOUT THE CONTENT
History includes war, plague, slavery, persecution and mass killing. Lessons describe these events as their sources do. Lesson text and images come mainly from Wikipedia and Wikimedia Commons under open licences such as CC BY-SA. Credits are in the app under Settings.

Maximus is a solo project. Feedback is welcome at the contact address on this page.
```

2,432 characters (limit 4,000).

## 4. What's new (limit 500), first release

```
First release of Maximus. Browse 28 history topics as posters, build a study list, read short lessons with read-aloud, take quizzes, scroll a feed of facts and ask the chat about the title you are reading. Sign in with Google or email. Works offline for reading, quizzes and your feed.
```

## 5. Category and tags

| Field | Value |
|---|---|
| App or game | App |
| Category | Education |
| Tags (pick only those the Console offers and that are true) | History, Education, Study, Quiz, Reference |
| Ads | No ads (true per code) |
| In-app purchases | None |
| Contact email | TODO owner (public) |
| Privacy policy URL | `https://maximus-api.onrender.com/privacy`: TODO final, backend is not deployed yet (LAUNCH_CHECKLIST) |
| Account deletion URL | `https://maximus-api.onrender.com/account/delete`: TODO final |
| Target audience | Owner decision. Not designed for children (DATA_SAFETY: no Families commitment). Suggest 13+ only after the Gemini 18+ API term is resolved (DATA_SAFETY, "Gemini terms") |

## 6. Content rating answers (IARC questionnaire)

Answer by the facts. Honest answers may raise the rating. The Console's exact wording was not read, so re-read each
question before answering.

| Question area | Answer | Why |
|---|---|---|
| Violence | Yes, realistic, of real historical events | Lessons cover wars, battles, executions, massacres, the plague. Some Wikimedia images may show weapons or the dead |
| Mass atrocity, genocide | Declare it as real violence | World War lessons may cover the Holocaust and other mass killings. Educational text. Do not answer No because it is history |
| Blood and gore | Possible in some historical images | Check the shipped images first |
| Sexual content, nudity | None in our text. Classical art on Wikimedia may include nudity | Check the shipped images first |
| Profanity | None written by us. Quotations may contain historical slurs | Scan lesson text first |
| Drugs, alcohol, tobacco | Historical mentions only (for example the opium trade) | Answer per the form's wording |
| Gambling | No | Money crashes are discussed. No gambling feature |
| Fear, horror | No intent. War and disease are told factually | |
| Discrimination, hate | Described historically (racism, slavery, persecution) | Re-read the form's wording |
| User-generated content, user interaction | Users cannot message or share with other users. The only free text is the chat with an AI | Declare that answers are AI-generated and can be wrong. The server blocks off-topic and unsafe output, but that is not a guarantee |
| Shares location | No | Manifest has `INTERNET` only |
| Digital purchases | No | |
| Unrestricted web access | No | Links to the privacy page open in the system browser |

Expected result: a rating above the lowest because of real historical violence. Record the rating the Console assigns
here: TODO.

## 7. Screenshot plan (8 phone shots)

Format (UNVERIFIED, check Console): PNG or JPEG, 1080 x 1920 or higher, 9:16 portrait. Use a test account with
sample data, no real email visible, a mix of dark theme (shots 1, 2, 4, 6) and light theme (shots 3, 5, 7, 8) to show
both. Captions are the text overlay in the frame, kept to 6 words or fewer.

| # | Screen | What to show | Caption |
|---|---|---|---|
| 1 | Home | Continue studying, study-list progress, Fact of the day card | Pick up where you left off |
| 2 | Library | Poster rows, study list directly under the hero | History, shelved like a library |
| 3 | Title sheet | Brief, match percentage, rate control, "Add to study list" | See what suits you |
| 4 | Reader | One lesson with an image and its credit line | Short lessons, about 400 words |
| 5 | Quiz | A question, then the feedback after answering | Test yourself, no timers |
| 6 | Feed | One card with a fact and "Go deeper" | Scroll facts, not noise |
| 7 | Chat | A question, an answer citing a lesson, then one polite off-topic refusal | Ask about the title you are reading |
| 8 | Think Like... (if built; else Settings) | A person's profile with traits and what they changed. Fallback: Settings showing sign out, Delete my account, "Chats are kept 5 days" | Learn from great minds |

Rules: shots 5 and 6 need quiz and feed content, which was 0 at the last status. Do not capture them from empty
states. If the Think Like... person sheet is not built, use the Settings fallback and change the caption to
`You control your data`. Check the licence of every image on screen and keep its credit visible.

## 8. Graphic assets

### 8.1 Feature graphic brief (1024 x 500, JPEG or 24-bit PNG, no alpha)

- **Background:** the app's dark base `#0F0D0A`, with a soft warm gold glow (`#C8933A` at low opacity) behind the logo.
- **Left third:** the splash disc logo (see 8.2) at about 220 px, gold `#C8933A`.
- **Wordmark:** "Maximus" in Figtree 700, off-white `#F4EDE0`, to the right of the logo, about 96 px.
- **Tagline under it** (Figtree, `#B5A998`, about 36 px): `History, in short lessons.`
- **Right half:** a fan of 3 tilted poster cards taken from the shipped bundled SVG posters. Pick 3 of the 19 that exist.
  Only use posters we made. No Wikimedia photos, no real people's portraits.
- **Safe area:** keep all text and the logo inside the centre 924 x 400. Play may crop the edges.
- **No** badges, store buttons, ratings, prices, "free" or "new", and no phone mock-ups with unshipped screens.
- Roman look stays in the logo only (APP_DETAILS section 3). Do not add columns, laurels or legionaries.

### 8.2 Store icon brief (512 x 512, 32-bit PNG with alpha, up to 1,024 KB)

Use the existing splash logo, "the disc" (`app/lib/core/widgets/mx_logo.dart`, `_DiscPainter`, spec DESIGN_SPEC 10.1).
Do not redraw it.

- **Geometry** (100 x 100 design grid, scale by 5.12): a ring, centre (50, 50), radius 42, stroke 8; inside it a solid
  left half disc, centre (50, 50), radius 32, filled on the left side only (path `M50 18 A32 32 0 0 0 50 82 Z`).
- **Colours:** logo `#C8933A`; background solid `#0F0D0A`. The logo sits on the dark square, which matches the splash.
- **Size:** the full ring is 84 of 100 units across. For the 512 canvas, scale the logo so the ring spans about
  70 % of the width (about 360 px) and centre it. This keeps it inside the adaptive-icon safe zone.
- **No** text, no badges, no rounded corners baked in (Play rounds the icon itself), no drop shadow.
- Export from the Dart painter or redraw the same SVG path, so the icon, splash and in-app logo stay identical.
- The Android launcher icon in the app is a separate asset. Check it uses the same disc.

Owner TODO: confirm there is no licence problem using Claude Design posters and logo as store graphics
(`STORE_LISTING.md`).

## 9. Claim check: do not publish a line until its row is true

| Claim in the listing | Depends on | Status at 25 Nov 2026 | Action |
|---|---|---|---|
| 28 topics | All 28 titles published, posters for all | 28 ingested as `draft`, 19 posters. 9 posters missing | Publish titles, finish posters, or lower the number |
| Think Like...: 40 leaders and 11 thinkers | 51 people titles, person sheet | Not built | Delete that bullet, and shot 8's Think Like... frame, until built |
| 6-question quiz | Quiz content (bank of about 50 per title) | 0 questions, Quiz tab hidden | Keep only when quizzes ship. Also drop shot 5 and the short-description quiz line |
| Feed with Go deeper, save and like | Feed items | 0 items | Same as quiz |
| Read-aloud | `flutter_tts` | Built | OK, depends on the device voice |
| Fact of the day | Fact list | Built, 12 facts (target about 100) | OK, but facts repeat until more are written |
| On this day | Live endpoint | Built, needs the backend | Needs deployment |
| Chat names the lesson it used, declines off-topic | Chat endpoint | Built | Test with off-topic questions before shooting shot 7 |
| Match percentage on the phone | Ratings and match logic | Built | OK |
| Works offline (reading, quizzes, feed, study list) | Cache behaviour | UNVERIFIED for lessons you have not opened | Test in airplane mode on the release build. "Lessons you have opened" is the safe wording |
| Dark and light theme, text size | Settings | Built | OK |
| Google and email sign-in | Backend deployed | Backend never deployed | Needs deployment and Google OAuth for the release key |
| Chat kept 5 days, delete in app and on web | D46, Settings, web page | Built | Web URL needs deployment |
| No ads, no purchases, no sale of data | Code and policy | True per code | Re-check after any new SDK |
| Credits under Settings | Credits screen | Built | OK |
| Onboarding (interests and favourite leaders) | Onboarding screen | Not built | Not mentioned in the text. Keep it out until built |

## 10. Pre-submit checks

1. Short description is 80 characters or fewer, full description 4,000 or fewer (counted: 74, 2,432).
2. Every row in section 9 is true in the release build.
3. The listing matches `PRIVACY_POLICY.md` and `DATA_SAFETY.md` (accounts, chat kept 5 days, AI answers can be wrong).
4. The Gemini 18+ and EEA terms are resolved, or the audience and countries are set to match (DATA_SAFETY).
5. Release build is signed with the real key, not the debug key (LAUNCH_CHECKLIST section 0).
