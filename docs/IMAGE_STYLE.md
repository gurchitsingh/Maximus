# IMAGE STYLE: lesson images

Status: owner rules, 14 Dec 2026. `docs/LESSON_FORMAT_RULES.md` section 11 is not on main yet, so the rules below stand in for it. If that section lands later and differs, it wins and this file gets updated.

Companion file: `docs/design/characters.json` (recurring figures per title, costume notes, who must never be drawn).

Three image families exist. Only the first is covered by the style spec in section 1.

| Family | What it is | Covered here |
|---|---|---|
| Lesson image | Paper-puppet scene inside a lesson page | Yes |
| Topic poster | Flat landmark SVG, no people | No (see `docs/POSTER_SPEC.md`) |
| Onboarding leader | Realistic portrait | No (separate prompt, separate set) |

## 1. Style spec (lesson images)

### Where images go
- An image is optional on any page.
- Maximum one image per page.
- Aim for about one image per lesson, not one per page.
- Portrait, 3:4 (for example 1536 x 2048).
- Exported as `.webp`.

### Characters
- Flat 2D paper puppets, like cut-out card figures.
- Round heads. Simple dot eyes. Thin eyebrows. No nose detail, no mouth detail beyond one small line.
- Tiny bodies, about two to three heads tall.
- Accurate period costume for the place and date (take it from `characters.json`; if a field says `unknown`, ask before generating).
- A soft drop shadow under each figure, as if the card is lifted a little off the page.
- The same character design in every image in the whole app. A king in the Vikings title and a king in the Ottoman title have the same head, eyes and proportions. Only costume, colours and props change.

### Scene
- A simple flat scene: a ground band, a sky or wall band, and at most three to five props or landmarks.
- Flat colour fills only.
- No gradients. No glow. No lens flare. No texture overlays. No photo or 3D look.
- Muted, warm palette. One accent colour per image.
- Leave the top and bottom edges calm. The app crops and overlays UI there.

### Hard bans
- No text, letters, numbers, dates, signs, banners with writing, or fake script anywhere in the image. Flags and banners are plain colour shapes only.
- No Sikh Guru is ever depicted. Not as a figure, silhouette, shadow, hand or face. Scenes about the Gurus show places, objects or other people (see section 2).
- No gore, no violence close-up, no weapons pointed at a figure.
- No real-person photographic likeness. Figures are puppets in costume, not portraits.
- No logos or brand marks.

## 2. Writing a scene_brief

A `scene_brief` is the one-line description stored with a lesson page that wants an image. A human or a script turns it into the master prompt in section 3.

### Rules
1. 8 to 25 words. Count them.
2. Say who, where, and what moment, in that order.
3. Name figures by their `characters.json` id or display name, so costume stays consistent.
4. One moment only. A single frozen action, not a sequence.
5. At most three figures. Crowds are written as "a small group", never a number.
6. Name concrete visible things (a wall, a boat, a table). No abstract nouns such as "freedom", "power" or "tension".
7. No text or numbers in the scene. Do not write "a sign reading X" or "the year 1789".
8. Never name a Sikh Guru as a figure. Use the place, an object, or a non-Guru figure.
9. No claims the research file marks as disputed. Keep to the moment as stated in `docs/research/<title>.md`.
10. No camera jargon or style words. Style comes from the master prompt, not the brief.

### 10 good examples
1. `Johannes Gutenberg beside a wooden printing press in a small workshop, pulling a printed page from the type.`
2. `Alexander the Great on horseback on a rocky shore, looking across a narrow sea toward the lands of Persia.`
3. `Three Viking raiders pull a longship onto a pebble beach beside a small stone monastery.`
4. `Abraham Lincoln stands on a small wooden platform at a cemetery, speaking to a quiet crowd in dark coats.`
5. `Chhatrapati Shivaji Maharaj sits crowned on a throne inside Raigad fort while a small group watches.`
6. `Yuri Gagarin in a space suit waves beside a small round capsule on a flat grassland.`
7. `Galileo Galilei holds a long telescope toward the night sky from a stone balcony.`
8. `Ashoka stands alone at dusk on the quiet Kalinga battlefield, looking over the empty ground.`
9. `Mahatma Gandhi and a small group of walkers cross a salt flat toward the sea at Dandi.`
10. `Women from a Paris market walk along a muddy road toward the palace at Versailles, carrying bread baskets.`

Check each brief against `characters.json` before generating. A brief can be valid while its figure still has `unknown` costume fields; the image waits until those are filled in.

### 10 bad examples (and why)
1. `The French Revolution.` Not a scene; 3 words; no who or where.
2. `Napoleon after he conquered half of Europe and changed law, trade and war for ever, shown as a great leader.` Abstract, many moments, over the word limit and judgement not a moment.
3. `A sign above the gate reads "Liberty, Equality, Fraternity" in gold letters.` Text in the image is banned.
4. `The year 1914 written on a calendar beside Archduke Franz Ferdinand and Sophie in their car.` Numbers and text banned.
5. `Guru Nanak teaching a group of villagers under a tree.` A Sikh Guru is depicted. Never allowed.
6. `A glowing golden Taj-style palace with sunbeams and a dramatic gradient sunset behind Akbar.` Glow and gradient banned; also style words belong in the master prompt.
7. `Hundreds of soldiers charging across a field at Waterloo with cannons firing and smoke everywhere.` A crowd of "hundreds", a violent mass scene, and more than three props.
8. `Cleopatra looks exactly like her famous bust, smiling at Caesar.` Claims a likeness. The research says no reliable portrait is named for her.
9. `Shivaji, then later Aurangzeb, then the Treaty of Purandar being signed.` Several moments in one image.
10. `A photorealistic cinematic close-up of a plague victim in a street, 4K, moody lighting.` Wrong style, gore risk, and camera jargon.

## 3. Master prompt template (ChatGPT image creation)

Use one template for every lesson image. Fill the three placeholders and paste the whole block. Do not edit the fixed lines. Generate in a fresh chat each time or paste the "style lock" block again, so the style does not drift.

```
Create one image, portrait 3:4.

STYLE (fixed, do not change):
Flat 2D paper-puppet illustration. Cut-out card figures with round heads,
simple solid dot eyes, thin eyebrows, one tiny line for a mouth, no nose
detail, and tiny bodies about two to three heads tall. Each figure has a
soft, small drop shadow as if lifted slightly off the page. Flat colour
fills only. No gradients, no glow, no texture, no 3D, no photo look.
Muted warm palette with one accent colour. Simple flat scene: a ground band,
a sky or wall band, and at most four props. Calm top and bottom edges.
There must be NO text, letters, numbers, signs, or writing of any kind
anywhere in the image. Flags and banners are plain colour shapes.

SCENE:
{{SCENE}}

CHARACTERS (same design in every image, only costume and props change):
{{CHARACTERS}}

SETTING:
{{SETTING}}

Do not add any extra people. Do not add any text. Do not show any religious
founder or Sikh Guru.
```

### How to fill the placeholders
- `{{SCENE}}`: the `scene_brief`, copied word for word.
- `{{CHARACTERS}}`: one line per figure, in this form: `<display name>, <role>. Wears <costume_notes>. Head: <head_covering>. Holds: <distinguishing_prop>.` All four values come from `characters.json`. Never invent them. If any value is `unknown`, stop and fix the file first.
- `{{SETTING}}`: place, period and time of day in one or two lines, for example `Northumbria coast, 793, early morning, grey sea, pale sand.` No dates as visible text; the date is only a hint for costume and architecture.

### Filled example
```
SCENE:
Three Viking raiders pull a longship onto a pebble beach beside a small stone monastery.

CHARACTERS:
Viking raider, ship crew. Wears <costume from characters.json>. Head: <head covering>. Holds: <prop>.

SETTING:
Northumbria coast, 793, early morning, pale sand, grey sea.
```
(The placeholders in angle brackets show where `characters.json` values go. The Vikings entries are still `unknown` in some fields, so this example is not ready to generate until they are filled.)

## 4. Consistency checklist (review every generated image)

Reject the image if any box fails. Note the failing line in the review log and regenerate.

Format
- [ ] Portrait 3:4, not square or landscape.
- [ ] One image, not a collage or a comic strip.

No text
- [ ] No letters, numbers, dates, fake script or signs anywhere (zoom into banners, books, walls and shields).
- [ ] No logos or watermarks.

Characters
- [ ] Round heads, dot eyes, thin eyebrows, tiny mouth line. No realistic faces, no shaded noses.
- [ ] Tiny bodies, about two to three heads tall.
- [ ] Flat paper-puppet look with a soft drop shadow under each figure.
- [ ] Same character design as the other approved images (compare with one approved image side by side).
- [ ] Costume and head covering match the `characters.json` entry.
- [ ] Prop matches the entry and is held plainly.
- [ ] Figure count matches the brief (three at most).

Scene
- [ ] Flat fills only. No gradient, glow, lens flare or texture overlay.
- [ ] Muted warm palette with one accent.
- [ ] No more than four or five props. Top and bottom edges calm.
- [ ] The scene shows the single moment in the brief, nothing else.

Content
- [ ] No Sikh Guru shown in any form.
- [ ] No gore, no weapon pointed at a figure.
- [ ] Nothing anachronistic for the date (no beaked plague mask before the 17th century, no modern clothes, no wrong flags).
- [ ] Nothing the research file marks as disputed is presented as settled.

File
- [ ] Saved as `.webp` with the correct name (section 5).
- [ ] File size is reasonable for a phone app (target well under 300 KB; confirm the real budget with the app owner).

## 5. File naming

```
<title-id>_<lesson-number>_<page>.webp
```

- `title-id`: the stored title id, kebab-case, as in `backend/data/titles/<title-id>.json` (for example `napoleon`, `ancient-greece`, `american-revolution`).
- `lesson-number`: the lesson number as in the stored data, two digits (`01`, `07`, `11`).
- `page`: the page number inside the lesson, two digits (`01`, `02`).
- All lowercase. Underscores between the three parts. Hyphens only inside the title id.

Examples:
- `napoleon_07_02.webp`
- `ancient-greece_11_01.webp`
- `sikh-history_05_03.webp` (a place or object scene only; never a Guru)

Related assets keep their own naming and are not covered here: topic posters (`docs/POSTER_SPEC.md`) and onboarding leader portraits.
