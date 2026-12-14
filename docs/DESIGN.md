# DESIGN (v2): visual direction

# RESTRUCTURE (14 Dec 2026) - read first

Overrides anything below that conflicts. **Built** = in the app now. **Planned** = decided, not built or not designed yet.

- **Lesson pages (Planned).** 2 pages per lesson, 100 to 120 words each. A page may carry one block card: `key` ("Key point") or `context` ("Behind the story"). They are visually separate cards inside the page, in two different colours, and never repeat the body text.
- **Lesson images (Planned).** Optional on any page, max 1 per page, only where a scene, place or moment helps. Style: flat 2D paper-puppet characters (round heads, simple dot eyes, thin eyebrows, tiny bodies in accurate period costume, soft drop shadow) on a simple flat scene. Portrait 3:4. No text, letters or numbers, no gradients or glow. One character design across the whole app. Never depict a Sikh Guru. A page with no image, or an image not made yet, must look complete.
- **Topic posters.** A flat landmark or venue as SVG, one per topic (28), with no people. Day and evening versions stay. Built for 19 topics; the landmark and no-people rule is Planned for existing and missing art.
- **Journey map (Planned, not designed).** The home screen of each title: lessons in order, a mini quiz after every 2 lessons, the final test last. Nothing looks locked and nothing is locked.
- **Mini quiz and final test (Planned).** Same quiz screens as today. The final test ends with the title rating.
- **Onboarding (Built).** 4 steps with "Step n of 4", a progress bar, Back and Skip. Leaders are 10 name tags.
- **People portraits and Think Like... (Later).** Not in the first release.

---

## Feel
Streaming-app energy applied to learning. Cinematic posters, big type, motion, playful rewards. If a screen looks like a newspaper, a textbook or a museum website, it is wrong.

## Kept from round 1
The warm bronze/gold accent. Everything else changes.

## Colour
- Dark-first. Near-black warm background (#0F0D0A to #17130E), cards slightly lighter.
- Accent: bronze/gold (round-1 bronze, lifted for dark: about #C8933A). One accent only.
- Each title may tint its own poster and sheet (a single colour drawn from its picture), so the library feels varied.
- Light theme exists, same structure, warm off-white.
- Correct/incorrect in quizzes: green and red, with icons, never colour alone.

## Type
- UI and body: a clean modern sans (Inter or similar), bundled.
- Titles: each of the 28 topics gets its own title treatment; people titles (Think Like..., later) are portrait illustrations with the name set in a matching lettering style (examples: Roman = chiselled caps; French Revolution = hand-lettered tricolour; WW2 = stencil; Egypt = carved). Max 3 or 4 font families in total, all bundled and licence-checked.
- Reader body: readable sans or soft serif at 17 sp default, line height 1.55.

## Imagery
- Today: real images on almost every screen: title posters, onboarding tiles, feed cards, quiz headers. Lesson pages move to puppet images (see RESTRUCTURE).
- Source: Wikimedia Commons (PD, CC0, CC BY, CC BY-SA), hand-picked per title. Credit line one tap away.
- Treatment: gradient scrim at bottom for legible text, slight vignette, no filters that hide the picture.

## Motion and surprise
- Poster rows scroll with parallax; hero auto-previews.
- Add to study list: poster flips to "Added" with a small pop.
- Match % counts up on reveal.
- Onboarding: guess-the-year, tile pops, confetti on first match.
- Lesson finished: short celebration. Quiz right answer: quick bounce. Keep it gentle; no guilt, no streak loss.

## Components
Poster card (2:3), hero banner, title sheet (bottom sheet), match badge, thumbs rating, progress bar, lesson page (2 pages, with key and context cards and an optional image, Planned), journey map (Planned), quiz option button, chat bubble, feed card (9:16), dashboard tiles, bottom nav with contextual Chat button.

## Screens to design (in order)
Splash, onboarding (4, Built), Home/dashboard, Library, Title sheet, Journey map (Planned), Study list, Reader, Chat, Quiz (question + result), Feed, Settings.

## Logo
Engraved "M" in a roundel/stamp (round-1 direction A), simplified to work at 48 px as an app icon. Only logo and splash carry the Roman look. Name still undecided; design the mark so the letter can change.

## Accessibility
Contrast AA on all text over images (use scrims), text size setting, touch targets 48 dp, read-aloud, no information by colour alone.
