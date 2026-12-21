# FLOW: screens and what each button does (v3)

# RESTRUCTURE (14 Dec 2026) - read first

Overrides anything below that conflicts. Rules for the lessons are in `LESSON_FORMAT_RULES.md`. Labels: **Built** = in the app now. **Planned** = decided, not built.

- **Title shape (Planned).** Max 12 lessons per title. Each lesson has 2 pages of 100 to 120 words. A page can carry a `key` card ("Key point") or a `context` card ("Behind the story"), at most one block per page.
- **Journey map is each title's home (Planned).** Start / Continue on the title sheet opens the journey map: the lessons in order, a mini quiz after every 2 lessons, and the final test at the end. It replaces the flat lesson list.
- **Never hard-lock (Planned).** Nothing on the map is locked. Any lesson, mini quiz or the final test can be opened at any time, in any order.
- **Quizzes (Planned).** Mini quiz after every 2 lessons (4 to 5 questions, only from those 2 lessons). Final test at the end (10 to 12 questions from all lessons), with the title rating.
- **Images (Planned).** A lesson page may have one image (flat paper-puppet style, no text). A page works fine without it, and a page whose image is not made yet shows no gap.
- **Posters.** Topic posters are flat landmark SVGs with no people. The poster flow itself is Built; redrawing to the landmark rule is Planned.
- **First-run order (21 Dec 2026, Built).** Welcome, onboarding (5 steps, no account needed), Sign up, Home. See sections 1 to 2. This replaces every "sign in first" order in this file and in CONTRACTS.
- **Onboarding is 5 steps (Built).** See section 2. The 10 leaders there are tags only.
- **People titles (Think Like...) come later (Planned, not in the first release).** No person sheet and no people row in V1.

---

# V3 CHANGES (24 Nov 2026) - read first

These override anything below that conflicts. Source: Claude Design export (Maximus v3 All Pages and v4).

- **Accounts required.** No guest mode: Home and everything after it need sign-in. Onboarding comes before the account (21 Dec 2026, sections 1 to 2).
- **Bottom nav: Home, Library, Feed, Settings.** The **study list is inside Library**, the first section under the hero. No separate Study tab. Chat button still appears only inside an open title.
- **Onboarding order (replaces the old five screens):** theme and text size, interests by era or region (3 to 5 topics), favourite leaders (1 to 3), your first matches, how did you find us (21 Dec 2026), Sign up, Home. Skippable parts per design.
- **Home for a new user:** "Your picks" replaces Continue studying; a full-width quiz tile sits over the poster of a topic with Begin and Pick another topic.
- **Fact of the day:** compact Home card above On This Day, with thumbnail, date and one fact under 25 words, from a bundled list by date. Works offline.
- **Posters:** day version in light theme, evening version in dark. Roman Empire and Ancient Egypt are redrawn pairs; others use one drawing with a day wash or an evening dusk wash; WW1, WW2, Cold War and American Civil War are fixed.
- **Settings:** profile, taste, theme, text size, voice, clear my data, sign out, delete my account, credits, privacy policy.
- **Chat history** is saved to the account.

---

## 1. Splash / Welcome
Logo (split-disc mark). Signed in: straight on to Home. Signed out, two buttons, and it waits for a choice:
- **Get started:** onboarding (section 2). If the app was closed midway it resumes on the step it was closed on, with the picks kept. If onboarding was already finished it goes to Create account.
- **I already have an account:** Sign in, then Home.

## 1b. Sign in and Create account
Google button, or email and password. Create account asks email, password and confirm password (no name field); the button is enabled when the email looks valid, the password is 10 to 128 characters and the two passwords match, and the account is then created and the user signed in at once (no email verification, D48, D54). Sign in takes email and password; every rejected attempt says "Wrong email or password". Offline, rate limits and server faults say so instead. Forgot password. If a password account exists and the person later signs in with Google using the same address, the account is linked and the password is removed (D45).

Required before Home and everything after it. Create account comes after onboarding and links to Sign in. The picks made on the phone are attached to the new account. If the person signs in to an account that already has picks, the account's interests, leaders, theme and text size replace the ones on the phone; titles added to the study list are kept. Creating an account without onboarding (I already have an account, then Create an account) shows onboarding after it, then Home.

## 2. Onboarding (first run only, before the account, Built)
5 steps. Every step shows "Step n of 5" and a progress bar, with Back. Steps 1 to 3 and 5 also have Skip, so there is no dead end. Every tap is saved on the phone.
1. **How do you like to read?** Theme (dark default, or light) and text size.
2. **What are you into?** Interests by era, then by region; pick 3 to 5 topics. Seeds match %. If topics cannot load, skip and pick later.
3. **Who do you admire?** Pick 1 to 3 of 10 leader tags (names only, no person pages). Each tag seeds the match % of the topic that tells that leader's story.
4. **Your first matches:** 3 posters with match % counting up, plus "Add to study list".
5. **How did you find us?** One of Friend, Instagram, YouTube, Play Store, Other. Stored on the phone only.
Then Create account, or Home if already signed in (after "Clear my data").

An account that has finished onboarding never sees it again. Signing out goes to Welcome.

**Android Back:** each step goes to the one before; step 1 goes to Welcome; Welcome closes the app. Create account goes to step 5 (to Sign in if onboarding was not done); Sign in goes to Welcome; Forgot password goes to Sign in. Home closes the app and never returns to this flow.

## 3. Home (dashboard)
- Greeting + continue-studying card (resume last lesson), or "Your picks" and the quiz tile for a new user.
- Study list progress (small rows with bars).
- Quiz scores row (once quizzes exist).
- "For you" row: top match % titles you have not added.
- **Fact of the day** card.
- On This Day card (live, daily).
Tap anything: opens the title or lesson.

## 4. Library
Netflix-style: hero title at top, then **Your study list** (first section), then horizontal rows (For you, Ancient and medieval, India, Revolutions and empires, Wars and space, Money and crashes, Because you liked X). The **Think Like...** row of people comes later (Planned). Empty study list shows a picture and a link to browse.
Poster: topic picture + title in that topic's own style + match % badge.
Tap poster: **Title sheet**.

### Title sheet
Big picture, styled title, 2 to 3 line brief, match %, lesson count and read time, rate control (thumbs), **Add to study list** (toggles to "Added"), **Start / Continue**.
Start / Continue opens the **journey map** (Planned; today it opens the reader).
Rate: tap thumb, instant, updates match % across the app.

### Journey map (Planned)
The home of a title. Shows the lessons in order (max 12), a mini quiz after every 2 lessons, and the final test last. Shows which parts are done. Nothing is locked: tap any lesson, mini quiz or the final test at any time. Layout is not designed yet.

### Person sheet (Think Like... titles) - LATER, DESIGN NOT DONE YET
Portrait illustration, name in its own lettering, era and place, one-line headline, the 3 to 5 traits as tappable cards, "What they changed" and (leaders) "Odds they beat", or (thinkers) core ideas and "Use it today". Same match %, rating and Add to study list as topics.

## 5. Reader
**Built today:** lesson text of about 400 words, images with credit, read-aloud, previous/next lesson, progress bar. Finish all lessons: celebrate (gentle), offer the quiz. Bottom bar: Lessons (list), **Chat**, Quiz.

**Planned (restructure):**
- A lesson is 2 pages of 100 to 120 words. Page 1 is the before and the cause. Page 2 is what happened and the result.
- A page may show a `key` card ("Key point") or a `context` card ("Behind the story", page 1 only, max 1 per lesson), in two colours.
- A page may show one lesson image (flat paper-puppet style). No image, or an image not made yet: the page shows no gap.
- Read-aloud, previous/next and the progress bar stay.
- After every 2nd lesson the reader offers the mini quiz; after the last lesson it offers the final test. Both are offered, never forced.
- Back to the journey map from anywhere in the reader.

## 6. Chat (inside a title)
Chat bubbles, suggested questions. Header shows the title it is locked to. Off-topic: "I only know about <title>." Answers show a small "From lesson 4" tag that jumps to the lesson. Every refusal is a card with a picture and one action: offline ("Connect to the internet and ask again"), signed out ("Please sign in again"), daily cap ("Chat is resting, back tomorrow."), providers down ("It needs a short break. Try again in a few minutes."), rate limit ("One moment"), and other errors. A failed question goes back into the composer and "Try again" resends it; it is not left as a bubble. History is saved to your account (5 days) and can be deleted. On the phone it is held in memory for the session only and reloaded from the server each time the chat opens (D56).

## 7. Quiz
**Built today:** per title, 6 random questions from the bank. One question per screen, big option buttons, instant right/wrong with a one-line explanation (icon and word, not only colour), summary at the end with the score and the questions missed. No timer, no streak.

**Planned (restructure):** two kinds, same screen design.
- **Mini quiz:** 4 to 5 questions after every 2 lessons, only from those 2 lessons.
- **Final test:** 10 to 12 questions from all lessons, at least one per lesson pair, with the title rating.
- Each question points to its lesson and page. Never locked: a quiz or the test can be taken at any time and retaken.

## 8. Feed
Full-screen vertical cards: image, one short fact, title tag. Swipe up: next. Buttons: Go deeper (opens lesson), Save, thumbs. Only topics on your study list (plus a few "try this" cards from high-match titles).

## 9. Settings
Profile, taste, theme, text size, voice and speed, clear my data, sign out, delete my account, image and text credits (CC BY-SA 4.0 notice), privacy policy, version.

## 10. V2: Perspective mode (inside a title)
Pick country and period, then lens (rulers, middle/working, poor). Shows that group's story with an "interpretation" label.

## Rules
- Every screen works offline except Chat, On This Day and sign-in. Personal data syncs in the background when online: after sign-in and app start, on resume, when the network returns, 5 s after a change, every 15 minutes, and from "Sync now" in Settings (D53). Failures retry after 30 s, 2 min, then every 10 min and are never shown as errors.
- Sign out first pushes unsynced changes. If some cannot be pushed (offline) the confirm says "N changes not synced yet will be lost" and the button reads "Sign out anyway". The phone's personal data is then wiped; signing in again pulls it back (D51).
- After signing in, the app waits on Home until the first sync succeeds, even if it fails at first; a signed-in person is only sent to onboarding after that pull, and only if neither the account nor the phone has finished it.
- No notifications in V1.
- Empty states always have a picture and one action.
