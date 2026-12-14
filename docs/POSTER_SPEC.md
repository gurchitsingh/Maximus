# POSTER_SPEC: poster SVG rules and title lettering

Checked by `tools/validate_posters.py`. Background: CONTRACTS 21 (assets, day and evening), DESIGN_SPEC 2.4 (lettering).

```
python tools/validate_posters.py [FOLDER] [--titles DIR] [--manifest-modes]
python -m unittest discover -s tools -p "test_*.py"
```

Defaults: `app/assets/posters` and `backend/data/titles`. Python 3.12+, standard library only.
Exit code: `0` no failures (warnings allowed), `1` a file failed, `2` no SVG found. CI does not run either command yet.

## 1. Rules (a break is FAIL)

| Rule | Detail |
|---|---|
| Names | Every subject has `<id>.day.svg` **and** `<id>.evening.svg`. Light theme shows day, dark theme shows evening |
| Ids | `<id>` (the file stem) is the `id` of a file in `backend/data/titles`. XML `id` attributes inside a drawing are not checked |
| Size | At least 15 KB (1 KB = 1024 bytes). Over 40 KB is only a warning |
| XML | Parses, root is `<svg>`, no `DOCTYPE` |
| `viewBox` | Present, four numbers, positive width and height |
| Raster | No `<image>`, `<feImage>` or `data:image` |
| Effects | No filters, masks or blend modes (element, attribute or CSS) |
| CSS | No `class` attributes, no `<style>` element. Inline `style="..."` is allowed |
| Text and fonts | No `<text>`, `<tspan>`, `<textPath>`, `<font>`, `font-family`, `@font-face` or `@import`. The app draws the lettering |

A missing day or evening file gets its own `missing` row. Titles with no file at all are not listed.

## 2. Warnings: rules the app's own test enforces

`app/test/core/widgets/poster_assets_test.dart` runs on `app/assets/posters` and **fails** on these, so fix them before a file goes into the app:

| Rule | Detail |
|---|---|
| Artboard | `viewBox="0 0 200 300"` exactly |
| Elements | No `defs`, `linearGradient`, `radialGradient`, `pattern`, `clipPath`, `use`, `script`, `foreignObject` |
| References | No `url(...)`, `href`, `http:` or `data:` |
| Size | At most 40 KB (a hard limit there and in CONTRACTS 21) |
| Manifest | Every file is listed in `manifest.json` with its `mode`, and the other way round |

Also from CONTRACTS 21, not machine-checked: flat fills only, and keep the lower 30% calm (the title scrim covers it).

## 3. Where this differs from what ships today (24 Nov 2026 contract)

* CONTRACTS 21 allows three modes: `pair` (day and evening files), `wash` (one `<id>.svg`, the app adds a theme overlay) and `single` (one file, same in both themes). Section 1 asks for two files for **every** subject. `--manifest-modes` accepts `<id>.svg` for ids that the folder's `manifest.json` marks `wash` or `single`.
* No current poster reaches 15 KB (they are about 0.4 to 2.4 KB), so every shipped file fails the minimum.

Until the owner updates CONTRACTS 21, the app keeps accepting all three modes.

## 4. Lettering categories the app supports

Set per title by `lettering` in the title JSON and copied into `manifest.json`. Two lines (`poster_lines`), each at most 24 characters.

| `lettering` | Font (weight) | Poster style | Title sheet |
|---|---|---|---|
| `roman` | Cinzel 700 | Tracking 0.12em, `#F7E6C4`, hard shadow | 28 |
| `brush` | Caveat Brush 400 | Tilted -4°, `#F7F0E0`, soft shadow | 40 |
| `stencil` | Big Shoulders Stencil Display 900 | Tracking 0.04em, `#ECE9CC` | 38, uppercase |
| `carved` | Figtree 900 | Tracking 0.26em, `#FBE2AE`, incised shadow | 22, uppercase |

An unknown value draws as `carved` (`MxLettering.parse`). The categories are **styles, not regions**: `region` and `lettering` are independent.

## 5. Adding regional title lettering (a font-bundling session)

**Nothing here is done yet.** All title lines today are plain Latin (ASCII).

Decide first:

1. **Latin letters in a regional style, or a regional script** (Devanagari, Gurmukhi, Arabic, ...)? A script needs a font with those glyphs and translated `poster_lines`.
2. **Key on style or region?** Recommended: new `lettering` values (one enum, no new field).
3. **Which titles get them,** and one OFL 1.1 font per new value (check the licence and Reserved Font Name).

Then change:

| # | File | Change |
|---|---|---|
| 1 | `app/assets/fonts/<Dir>/` | Static TTF at the one weight used, plus `OFL.txt` |
| 2 | `app/pubspec.yaml` | `fonts:` family and an `assets:` line for `OFL.txt` |
| 3 | `app/lib/core/theme/typography.dart`, `font_licenses.dart` | Family constant in `MxFonts`; licence registration |
| 4 | `app/assets/credits/fonts.json`, `backend/data/fonts.json`, `docs/examples/fonts.json`, `app/assets/fonts/LICENSES.md` | Credit entry |
| 5 | `app/lib/core/widgets/title_lettering.dart` | `MxLettering` value, `fontSizeFor`, `styleFor`, `SheetLettering` (all exhaustive switches) |
| 6 | `docs/schemas/common.schema.json` | Add the value to the `lettering` enum, or import rejects it |
| 7 | `backend/data/titles/*.json`, `app/assets/posters/manifest.json` | Set `lettering` (and `poster_lines`) |
| 8 | `docs/DESIGN_SPEC.md` 2.4, `docs/CONTRACTS.md` 2.1, this file | Document it |
| 9 | `app/test/`, gallery screen | Size and style tests; a sample of each new value |

Traps for non-Latin scripts:

* **Letter spacing breaks connected scripts** (it splits the Devanagari headline and Arabic joins). Use 0.
* `toUpperCase()` and the tight `height: 1.08` suit Latin. Scripts with marks above and below need more line height.
* The size formulas use `String.length`, which counts combining marks, so text comes out too small. Measure the text instead.
* The `lettering` enum has no per-language switch. If titles are to be translated later, that is a data model change, not a font change.
* Older app builds draw a new value as `carved`, in Figtree, which has no Indic or Arabic glyphs (system fallback font).
* Bundled fonts add to the APK size. Subset only if the licence's Reserved Font Name terms allow it.

## 6. Making a poster SVG from an image model's PNG

`tools/png_to_poster_svg.py` turns a 2:3 PNG or JPG into an SVG that follows sections 1 and 2. Needs `pip install vtracer pillow numpy` (the validator itself stays standard library only).

```
python tools/png_to_poster_svg.py art.png -o out.svg [--colors 10] [--max-kb 40]
python tools/png_to_poster_svg.py --pair day.png evening.png -o stem   # stem.day.svg + stem.evening.svg
```

* It crops to 2:3, quantizes to `--colors` flat colours, traces with vtracer, drops tiny shapes, rounds to the 200 x 300 artboard, and shrinks (coarser numbers, bigger speckle filter, fewer colours) until the file is at most `--max-kb` (limit 40).
* `--pair` traces the day image once and reuses the shapes, so both files have identical geometry and palette slots. The evening colour of each slot is the mean evening colour under it, so the two images should share a composition.
* It runs the validator's checks on every output. Exit `1` on a failed rule or a file it cannot shrink, `2` on an unreadable image. A file under 15 KB prints a WARN (simple art can be small; see section 3), not a failure.
* The lower 30% is not checked: keep it calm in the source image.
