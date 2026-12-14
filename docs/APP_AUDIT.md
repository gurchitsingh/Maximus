# App audit: accessibility, performance, offline, states, back button

Scope: `app/` at `origin/main`. Read-only static review of source; no code changed.
Not run on a device or emulator, so anything that depends on measured frame
times or real TalkBack output is marked **needs device check**. Contrast ratios
are computed from the hex values in `app/lib/core/theme/tokens.dart` (WCAG 2.x
relative luminance).

Severity: **High** blocks a user group or loses data. **Medium** clearly degrades
a core flow. **Low** polish or hardening.

## Summary

| # | Area | Finding | Sev |
|---|------|---------|-----|
| A1 | Text scaling | OS font scale clamped to 1.3, so 200% fails | High |
| A2 | Text scaling | Fixed-height controls and bars would clip past the clamp | Medium |
| A3 | Text scaling | Empty and error states are not scrollable | Medium |
| A4 | Contrast | Gold (`#C8933A`) as borders and fills on light is 2.43:1 | Medium |
| A5 | Tap targets | Source chip 28 dp, suggestion chip and compact segment 44 dp | Medium |
| A6 | Reduce motion | Library scroll animation ignores the OS setting | Low |
| A7 | TalkBack | Confirm feed toggle state is announced | Check |
| P1 | Performance | Feed builds sequentially, parses every study title on the main isolate | Medium |
| P2 | Performance | Network images decode at full size | Medium |
| P3 | Performance | Chat list is not lazy | Low |
| P4 | Performance | JSON parsing on the main isolate | Low |
| O1 | Offline | Feed try-pool failure is cached for the whole session | Low |
| O2 | Offline | No offline indicator outside chat; `OfflineBanner` is unused | Low |
| E1 | Error states | Reader says "Not available offline" for every error | Low |
| B1 | Back button | Back from Library, Feed or Settings exits the app | Medium |
| B2 | Back button | No guard on a quiz in progress | Low |

What is already good (so it is not "fixed" by mistake): reduce motion is
honoured in nav bar, sheets, rating, answer, feed page turn and skeleton
(15 call sites of `MxMotion.reduced`, including confetti); light and sepia use a darker
`accentText` (5.26 and 5.38 on bg); dark gold text is 7.11:1; `MxPressable`
gives every button its own semantics node; most icon buttons carry a label.

---

## Accessibility

### A1. Text scale clamped to 1.3 (High)
`app/lib/app/app.dart:26-29`
`MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, ...)` wraps the whole
app. A user with the OS font at 200% gets 130%. WCAG 1.4.4 requires text to
reach 200% without loss of content.
Smallest fix: raise `maxScaleFactor` to `2.0`. Do this together with A2 and A3,
otherwise it trades the failure for clipping.

### A2. Fixed-height controls (Medium)
Text sits inside fixed `SizedBox(height: ...)`, so raising the clamp (A1) clips:
- `app/lib/core/widgets/buttons.dart:147, 224, 288, 329, 420` (heights 56, 52, 48, 56, 48)
- `app/lib/core/widgets/chips.dart:90` (28), `:117` (30), `SuggestionChip` (44)
- `app/lib/core/widgets/segmented_choice.dart:33` (44 or 48, `maxLines: 1`)
- `app/lib/core/widgets/top_bars.dart:26` (`topBarHeight` 64, title `maxLines: 1` with ellipsis)

Smallest fix: change `height:` to `constraints: BoxConstraints(minHeight: ...)`
(or `ConstrainedBox(minHeight)`), and allow two lines where `maxLines: 1` is set
on button and segment labels. Leave decorative artwork text on
`TextScaler.noScaling` (`match_badge.dart:54`, `title_lettering.dart:115`,
`title_surfaces.dart:85`); that is intentional.

### A3. Empty and error states do not scroll (Medium)
`app/lib/core/widgets/states.dart:168-197` (`EmptyState`) and `:222-250`
(`ErrorState`) are a `Column(mainAxisSize.min)` with 36 dp side padding and
no scroll view. The feed centres them (`feed_screen.dart:227-252`). At large
text on a short phone the retry button is pushed off screen or overflows, so
the one recovery action is unreachable.
Smallest fix: wrap the `Padding` in `SingleChildScrollView` inside
`LayoutBuilder` + `ConstrainedBox(minHeight: constraints.maxHeight)` +
`Center`. One edit per class.

### A4. Gold on light backgrounds fails non-text contrast (Medium)
`app/lib/core/theme/tokens.dart:84` (light `accent`), `:103` (sepia `accent`).
Computed ratios:

| Pair | Ratio | Needs |
|------|-------|-------|
| Gold `#C8933A` on dark bg `#0F0D0A` | 7.11 | OK |
| Gold on dark surface / raised | 6.59 / 5.91 | OK |
| Gold on light bg `#F7F1E6` | **2.43** | 3:1 (non-text) |
| Gold on white surface | **2.73** | 3:1 |
| Light `accentText` `#8A5A0C` on bg / white | 5.26 / 5.92 | OK (4.5) |
| Sepia `accentText` `#7E520B` on bg / raised | 5.38 / 4.70 | OK |
| `onAccent` on gold fill | 6.78 | OK |

Text is safe because it uses `accentText`. The raw `accent` is used as a
border or indicator on light and sepia, where it fails 1.4.11:
- `segmented_choice.dart:38` selected segment border
- `rating_buttons.dart:99` selected rating border
- `progress_bars.dart:44, 72` bar fill and step dots (`c.accent` vs `surfaceRaised`)
- `buttons.dart:85, 88` focus ring
- `reader_screen.dart:370` lesson-done circle

Smallest fix: in those five widgets use `c.accentText` for borders, rings and
progress fill (they are strokes, not fills carrying `onAccent` text). Keep
`accent` for filled buttons, which pass with `onAccent`.

### A5. Tap targets below 48 dp (Medium)
- `app/lib/core/widgets/chips.dart:90` `SourceChip` is 28 dp. The code comment
  already says "S15 should pad the hit area".
- `chips.dart` `SuggestionChip` is 44 dp; `segmented_choice.dart:33` compact is 44 dp.
- `reader_screen.dart:365` lesson number circle is 32 dp, but the whole row is
  `minHeight: 60`, so this one is fine.

Smallest fix: wrap the chip in `ConstrainedBox(minHeight: MxSpace.minTouch)`
with `Center`, keeping the visual 28 dp pill inside. No visual change.
The 30 dp `TopicTag` (`chips.dart:117`) is not interactive; no action.

### A6. Reduce motion gaps (Low)
Reduce motion is handled almost everywhere: confetti is skipped
(`reader_widgets.dart:157`, `quiz_result_screen.dart:121`), feed page turn,
sheets, nav pill, rating and answer motion all check `MxMotion.reduced`.
Remaining gaps:
- `app/lib/app/router.dart:82-88` page fades use a fixed 150 ms. Harmless.
- `app/lib/features/library/library_screen.dart:34` `ensureVisible` uses a
  150 ms animation without the check.

Smallest fix: `duration: MxMotion.reduced(context) ? Duration.zero : MxMotion.fade`
at the library call site.

### A7. TalkBack on feed actions (needs device check)
`feed_card.dart:171-190` passes `active` to `FeedActionButton`, which sets
`toggled: active` (`buttons.dart:533`). That should announce selected state;
confirm on a device that "Save" reads as "selected" once saved. No code change
expected.

---

## Performance

### P1. Feed deck loads study titles one by one on the main isolate (Medium, needs device check)
`app/lib/data/repositories/feed_repository.dart:50-75` loops
`await content.title(id)` serially. Each call reads the cached payload from
Drift and runs `jsonDecode` plus `TitleDetail.fromJson`
(`content_repository.dart:42, 96`). If a title is not cached the loop also
waits on the network for each one in turn. `feed_screen.dart:95-96` waits for
all of this before `_ready`, so the Feed tab shows `LoadingState`
(`feed_screen.dart:240`) until the slowest title finishes.
Smallest fix: `await Future.wait([for (final id in studyIds) ...])` with the
existing per-title try/catch, preserving order by index. Lower risk
alternative: add the first loaded titles to the deck as they arrive.

### P2. Network images decode at full resolution (Medium)
`app/lib/core/widgets/poster_card.dart:157` and `title_art.dart:52` use
`CachedNetworkImage` with no `memCacheWidth` or `maxWidthDiskCache`. A feed
card or 430 dp hero decodes the original bitmap; the feed's
`allowImplicitScrolling: true` (`feed_screen.dart:258`) keeps neighbours
decoded too. Large source images cost memory and first-frame jank.
Smallest fix: pass `memCacheWidth: (logicalWidth * devicePixelRatio).round()`
at both call sites (width from `LayoutBuilder` or `MediaQuery.sizeOf`). The
cache manager at `core/util/image_cache.dart:9-14` is fine (365 days, 3000 objects).

### P3. Chat messages are built eagerly (Low)
`app/lib/features/chat/chat_screen.dart:279` is `ListView(children: [... for
(final m in state.messages) ...])`. The server holds the full history
(`chat_controller.dart` header), so a long thread builds every bubble on open.
Smallest fix: `ListView.builder` over the message list with the greeting,
typing bubble and notice as extra items.

### P4. JSON parsing on the main isolate (Low)
`jsonDecode` runs on the UI isolate in `content_repository.dart:20, 29, 96`,
`feed_repository.dart:88`, `credits_repository.dart:47-66`,
`sync_dao.dart:556-557`. Current payloads are small (largest dev sample 28 KB,
`facts.json` 16 KB, catalogue 7 KB), so this is not a measurable problem today.
It becomes one as real titles grow or on the first sync pull.
Smallest fix when needed: `compute(jsonDecode, body)` in
`ContentRepository._parse` and `FeedRepository.tryEntries` only; leave the rest.

Startup: `main.dart:28-31` opens Drift and reads settings before `runApp`,
which is deliberate (no theme flash) and cheap. `registerFontLicenses`
(`font_licenses.dart:13`) is lazy. No finding.

---

## Offline behaviour

Works well: catalogue falls back to the cached copy (`content_repository.dart:25-31`),
titles fall back to an older cached copy (`:53-56`), images cache for a year,
sync listens to connectivity (`sync_providers.dart:31`), chat has its own
connectivity handling (`chat_controller.dart:125-133`).

### O1. A failed try-pool fetch is kept for the whole session (Low)
`app/lib/features/feed/feed_screen.dart:91` uses `_tries ??= repo.tryEntries(...)`.
`tryEntries` swallows every error and returns `[]` (`feed_repository.dart:100-102`),
so one offline open leaves the feed without try cards until the app restarts.
Smallest fix: in `_reload`, if `allTries.isEmpty` and `inputs.catalogue` is
non-empty, set `_tries = null` after use so the next input change retries.

### O2. No offline indicator outside chat (Low)
`OfflineBanner` (`core/widgets/states.dart:255`) is defined but not used by any
screen. Home, Library and Settings show cached data with no hint that it may
be stale or that sync is paused.
Smallest fix: show `OfflineBanner(message: 'You are offline. Showing saved content.')`
at the top of `HomeScreen` when `connectivityProvider` reports offline.

---

## Error and empty states

Covered: catalogue (`catalogue_states.dart:12-34`, offline vs server wording,
retry), feed error and empty (`feed_screen.dart:226-252`), quiz load and save
failure (`quiz_screen.dart:71-73, 126-132`), quiz result, credits, reader,
empty catalogue.

### E1. Reader error always says offline (Low)
`app/lib/features/reader/reader_screen.dart:130-137` shows "Not available
offline / needs a connection the first time" for any error, including a 5xx or a
parse failure. The catalogue screens already branch with `isOfflineError`.
Smallest fix: reuse `isOfflineError(error)` here; otherwise show the generic
`ErrorState` copy.

Empty and error layouts also have the scroll problem in A3.

---

## Android back button

### B1. Back on a non-Home tab exits the app (Medium, needs device check)
`app/lib/app/router.dart:146-165` builds `StatefulShellRoute.indexedStack` with
four branches, and the app has no `PopScope` anywhere. Each branch has one
route, so Back on Library, Feed or Settings has nothing to pop and Android
closes the app, rather than returning to Home as Material guidance and
most users expect.
Smallest fix: in `app/lib/app/shell.dart:15`, wrap the `Scaffold` in
`PopScope(canPop: shell.currentIndex == 0, onPopInvokedWithResult: (didPop, _) { if (!didPop) shell.goBranch(0); })`.

Not verified: sheet and pushed-screen back behaviour on a device. Auth
screens are reached by redirect (`router.dart:109-125`), so check that Back
from Home does not return to Welcome or Sign in.

### B2. Quiz in progress has no back guard (Low)
`app/lib/features/quiz/quiz_screen.dart:135-140`. System Back, or the top bar
back, abandons the attempt silently; answers so far are not saved
(`saveResult` runs only at the end, `:116-122`). Five questions is short, so
this is a product choice more than a bug.
Smallest fix if wanted: a `PopScope(canPop: false, ...)` that shows a "Leave quiz?" dialog
once at least one answer is recorded. Skip if losing a partial attempt is acceptable.

---

## Suggested order

1. A1 + A2 + A3 together (one PR): raise the clamp, make controls grow, make states scroll.
2. A4 (five one-line colour swaps) and A5 (pad chips).
3. B1 (one `PopScope` in `shell.dart`).
4. P1 and P2.
5. Everything Low.

## Not covered

Screen-reader reading order and the exact TalkBack output on a device;
frame timing (needs `flutter run --profile` with DevTools); real image sizes
served by the backend; the gallery screen (debug only); tests.
