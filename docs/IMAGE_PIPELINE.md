# Image pipeline

`tools/image_pipeline.py` turns a folder of PNG/JPG images into optimised WebP files plus a `manifest.json`. It checks every file first and writes nothing unless all of them pass.

## Setup

It needs **Pillow with WebP support** (and **pytest** for the tests). Neither is in `tools/requirements.txt` or the backend requirements, and this branch does not edit them. Install them yourself:

```
py -m venv tools\.venv-img
tools\.venv-img\Scripts\python -m pip install pillow pytest
```

Without Pillow the script exits with `image_pipeline needs Pillow`. The existing `tools\.venv` has no Pillow.

## Usage

```
python tools/image_pipeline.py FOLDER --kind lesson|leader [options]
```

| Option | Meaning |
|---|---|
| `--kind` | Required. `lesson` or `leader`. |
| `--out DIR` | Output folder. Default `FOLDER/webp`. |
| `--dry-run` | Validate, encode in memory, report, write nothing. |
| `--allow-transparency` | Keep alpha (RGBA WebP) instead of failing. |
| `--quality N` | Starting WebP quality. Default 80. |
| `--max-kb N` | Size limit in KB (1 KB = 1024 bytes). |
| `--width N` `--height N` | Output size. Must keep the kind's ratio. |
| `--min-width N` `--min-height N` | Smallest accepted source. |

Only `.png`, `.jpg` and `.jpeg` directly inside `FOLDER` are read (no sub-folders). Other files are ignored.

### Kinds

| | lesson | leader |
|---|---|---|
| Ratio | 3:4 | 2:3 |
| Default size | 900x1200 | 800x1200 |
| Start quality | 80 | 80 |
| Size limit | 150 KB | 120 KB |
| Minimum source | 450x600 | 400x600 |
| File name | `<title-id>_<lesson>_<page>` | `<leader-id>` |

Quality steps down by 5 from the start value (80, 75, ... 40) until the file fits. If it still does not fit at 40, the file fails.

## Validation

Every source is checked. All failures are listed in one table, then the run exits `1` and **writes nothing** (no WebP, no manifest).

- **Aspect ratio** within 2 percent of the kind's ratio (after applying the EXIF rotation).
- **Minimum size** (see the table above).
- **No transparency**, unless `--allow-transparency`. An alpha channel that is fully opaque is fine.
- **File name** (without extension) matches the kind. Ids are lowercase letters, digits and hyphens, e.g. `ancient-greece_2_5` (lesson 2, page 5) or `julius-caesar`. Underscores split lesson names, so they are not allowed inside an id.
- **Unreadable files** and two sources with the same id (`a.png` and `a.jpg`) also fail.
- **Size limit** reached at the lowest quality.

## What it produces

For each valid source: `<out>/<id>.webp`. The image is centre-cropped to the exact ratio (this removes at most the 2 percent slack), then shrunk to the target size. It is **never enlarged**: a 450x600 lesson source stays 450x600.

`<out>/manifest.json` is a list sorted by kind then id:

```json
[
  {
    "id": "ancient-greece_2_5",
    "kind": "lesson",
    "path": "ancient-greece_2_5.webp",
    "bytes": 48210,
    "width": 900,
    "height": 1200,
    "source": "ancient-greece_2_5.png"
  }
]
```

`path` is relative to the output folder. Entries of the *other* kind already in the manifest are kept, so lessons and leaders can share one output folder.

A hidden `<out>/.image_pipeline_state.json` records each source's SHA-256 and the settings used. Do not edit it; delete it to force a full rebuild.

## Idempotent

A file is skipped (`unchanged`) when its source hash, the settings, and the WebP already on disk (present, same size) all match. Re-running with no changes rewrites nothing, not even the manifest. Changing a source or any option (`--quality`, `--max-kb`, size, `--allow-transparency`) re-encodes it. A deleted WebP is rebuilt.

Outputs of sources you deleted are **not removed** from disk. They just leave the manifest.

## Examples

Lesson pages, check first:

```
python tools/image_pipeline.py art/lessons --kind lesson --out app/assets/lessons --dry-run
python tools/image_pipeline.py art/lessons --kind lesson --out app/assets/lessons
```

Leader portraits with a tighter budget:

```
python tools/image_pipeline.py art/leaders --kind leader --out app/assets/leaders --max-kb 100
```

Sample output with one bad file:

```
lesson images from art/lessons -> art/lessons/webp
  converted     ancient-greece_1_1.png -> ancient-greece_1_1.webp  900x1200  61.2 KB  (quality 80)

FILE                    PROBLEM
----------------------  -------
Greece 1.png            name 'Greece 1' does not match <title-id>_<lesson>_<page>, e.g. ancient-greece_2_5
ancient-greece_1_2.png  aspect 1.000 is 33.3% from 900:1200 (0.750); limit 2%

Summary: 3 found, 1 converted, 0 unchanged, 2 failed; 61.2 KB of WebP
FAILED: nothing was written. Fix the files above and run again.
```

## Exit codes

| Code | Meaning |
|---|---|
| 0 | Every file passed (or dry run passed). |
| 1 | At least one file failed. Nothing written. |
| 2 | Bad option, missing folder, or no PNG/JPG files. |

## Tests

```
python -m pytest tools/tests/test_image_pipeline.py
```

They generate small images in a temp folder. Takes about 25 seconds (WebP method 6 is slow on noisy test images).
