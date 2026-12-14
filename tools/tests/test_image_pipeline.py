"""Tests for tools/image_pipeline.py, using small generated images.

Run from the repo root: python -m pytest tools/tests/test_image_pipeline.py
Needs Pillow and pytest (neither is in the repo's requirements files).
"""

import io
import json
import os
import sys
from pathlib import Path

import pytest

pytest.importorskip("PIL")
from PIL import Image  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import image_pipeline as ip  # noqa: E402


def make(path, size=(450, 600), mode="RGB", noise=False, color=(200, 80, 40)):
    """Write a small test image; noise=True makes it hard to compress."""
    if noise:
        img = Image.frombytes("RGB", size, os.urandom(size[0] * size[1] * 3))
    else:
        img = Image.new("RGB", size, color)
        for x in range(0, size[0], 40):  # a few stripes so it is not one flat colour
            img.paste((20, 120, 200), (x, 0, x + 10, size[1]))
    if mode != "RGB":
        img = img.convert(mode)
    img.save(path)
    return path


@pytest.fixture
def src(tmp_path):
    d = tmp_path / "src"
    d.mkdir()
    return d


def run(src, out, *extra, kind="lesson"):
    return ip.main([str(src), "--kind", kind, "--out", str(out), *extra])


def manifest(out):
    return json.loads((out / "manifest.json").read_text(encoding="utf-8"))


# ---- name rules -------------------------------------------------------------

@pytest.mark.parametrize("stem", ["ancient-greece_1_1", "ww2_12_30", "a_0_0"])
def test_lesson_names_ok(stem):
    assert ip.check_name("lesson", stem) is None


@pytest.mark.parametrize(
    "stem", ["ancient-greece", "ancient-greece_1", "Ancient_1_1", "ancient greece_1_1",
             "ancient-greece_one_1", "ancient-greece_1_1_x", "_1_1"],
)
def test_lesson_names_bad(stem):
    assert "does not match" in ip.check_name("lesson", stem)


@pytest.mark.parametrize("stem,ok", [("julius-caesar", True), ("napoleon", True),
                                     ("Julius", False), ("a_b", False), ("ancient-greece_1_1", False)])
def test_leader_names(stem, ok):
    assert (ip.check_name("leader", stem) is None) is ok


# ---- aspect, size, transparency --------------------------------------------

def test_aspect_tolerance_is_two_percent():
    s = ip.DEFAULTS["lesson"]
    assert ip.check_geometry((900, 1200), s) == []
    assert ip.check_geometry((910, 1200), s) == []        # about 1.1% off
    assert ip.check_geometry((900, 1200 + 22), s) == []   # just under 2%
    bad = ip.check_geometry((900, 1200 + 26), s)          # about 2.2%
    assert len(bad) == 1 and "aspect" in bad[0]
    assert any("aspect" in p for p in ip.check_geometry((1200, 900), s))


def test_minimum_size():
    s = ip.DEFAULTS["lesson"]
    assert any("too small" in p for p in ip.check_geometry((300, 400), s))


def test_has_transparency():
    assert not ip.has_transparency(Image.new("RGB", (4, 4)))
    assert not ip.has_transparency(Image.new("RGBA", (4, 4), (1, 2, 3, 255)))
    assert ip.has_transparency(Image.new("RGBA", (4, 4), (1, 2, 3, 100)))


# ---- end to end -------------------------------------------------------------

def test_lesson_converts_and_writes_manifest(src, tmp_path, capsys):
    make(src / "ancient-greece_1_1.png")
    make(src / "ancient-greece_1_2.jpg", size=(1000, 1330))  # 0.7519: ok, larger than target
    out = tmp_path / "out"
    assert run(src, out) == 0
    entries = manifest(out)
    assert [e["id"] for e in entries] == ["ancient-greece_1_1", "ancient-greece_1_2"]
    for e in entries:
        assert set(e) == {"id", "kind", "path", "bytes", "width", "height", "source"}
        assert e["kind"] == "lesson"
        webp = out / e["path"]
        assert webp.stat().st_size == e["bytes"] <= 150 * 1024
        with Image.open(webp) as im:
            assert im.format == "WEBP" and im.size == (e["width"], e["height"])
    first, second = entries
    assert (first["width"], first["height"]) == (450, 600)      # never enlarged
    assert (second["width"], second["height"]) == (900, 1200)   # shrunk, exact 3:4
    assert second["source"] == "ancient-greece_1_2.jpg"
    text = capsys.readouterr().out
    assert "Summary: 2 found, 2 converted, 0 unchanged, 0 failed" in text


def test_leader_defaults(src, tmp_path):
    make(src / "julius-caesar.png", size=(1000, 1500))
    out = tmp_path / "out"
    assert run(src, out, kind="leader") == 0
    (e,) = manifest(out)
    assert (e["kind"], e["width"], e["height"]) == ("leader", 800, 1200)
    assert e["bytes"] <= 120 * 1024


def test_quality_steps_down_until_it_fits(src, tmp_path):
    img = make(src / "greece_1_1.png", noise=True)
    with Image.open(img) as im:
        sizes = {}
        for q in (80, 40):
            buf = io.BytesIO()
            im.save(buf, "WEBP", quality=q, method=6)
            sizes[q] = len(buf.getvalue())
    limit_kb = (sizes[80] + sizes[40]) / 2 / 1024
    assert sizes[40] < limit_kb * 1024 < sizes[80]
    out = tmp_path / "out"
    assert run(src, out, "--max-kb", str(limit_kb)) == 0
    (e,) = manifest(out)
    assert e["bytes"] <= limit_kb * 1024
    assert e["bytes"] < sizes[80]


def test_too_big_even_at_lowest_quality_fails(src, tmp_path, capsys):
    make(src / "greece_1_1.png", noise=True)
    out = tmp_path / "out"
    assert run(src, out, "--max-kb", "1") == 1
    assert "limit not met" in capsys.readouterr().out
    assert not out.exists()


def test_every_failure_is_reported_and_nothing_is_written(src, tmp_path, capsys):
    make(src / "greece_1_1.png")                      # good
    make(src / "BadName.png")                         # bad name
    make(src / "greece_1_2.png", size=(600, 600))     # bad ratio
    make(src / "greece_1_3.png", size=(100, 133))     # too small
    make(src / "greece_1_4.png", mode="RGBA")         # opaque alpha band: fine
    Image.new("RGBA", (450, 600), (0, 0, 0, 0)).save(src / "greece_1_5.png")  # transparent
    (src / "greece_1_6.png").write_bytes(b"not a png")
    out = tmp_path / "out"
    assert run(src, out) == 1
    text = capsys.readouterr().out
    assert "FILE" in text and "PROBLEM" in text
    for needle in ("BadName.png", "greece_1_2.png", "greece_1_3.png",
                   "greece_1_5.png", "greece_1_6.png"):
        assert needle in text
    for problem in ("does not match", "aspect", "too small", "transparency", "cannot read"):
        assert problem in text
    assert "greece_1_1.png" in text.split("FILE")[0]  # good file listed above the table
    assert not out.exists()


def test_transparency_allowed_by_flag(src, tmp_path):
    Image.new("RGBA", (450, 600), (10, 20, 30, 120)).save(src / "greece_1_1.png")
    out = tmp_path / "out"
    assert run(src, out) == 1
    assert run(src, out, "--allow-transparency") == 0
    with Image.open(out / "greece_1_1.webp") as im:
        assert im.mode == "RGBA"


def test_dry_run_writes_nothing(src, tmp_path, capsys):
    make(src / "greece_1_1.png")
    out = tmp_path / "out"
    assert run(src, out, "--dry-run") == 0
    assert not out.exists()
    text = capsys.readouterr().out
    assert "DRY RUN" in text and "would convert" in text


def test_dry_run_still_fails_on_bad_files(src, tmp_path):
    make(src / "nope.png")
    assert run(src, tmp_path / "out", "--dry-run") == 1


def test_second_run_is_idempotent(src, tmp_path, capsys):
    make(src / "greece_1_1.png")
    out = tmp_path / "out"
    assert run(src, out) == 0
    webp = out / "greece_1_1.webp"
    before = (webp.read_bytes(), (out / "manifest.json").read_bytes())
    os.utime(webp, (1_000_000_000, 1_000_000_000))
    capsys.readouterr()
    assert run(src, out) == 0
    assert "0 converted, 1 unchanged" in capsys.readouterr().out
    assert (webp.read_bytes(), (out / "manifest.json").read_bytes()) == before
    assert webp.stat().st_mtime == 1_000_000_000  # not rewritten


def test_changed_source_or_settings_reconverts(src, tmp_path, capsys):
    make(src / "greece_1_1.png")
    out = tmp_path / "out"
    run(src, out)
    make(src / "greece_1_1.png", color=(1, 2, 3))
    capsys.readouterr()
    run(src, out)
    assert "1 converted, 0 unchanged" in capsys.readouterr().out
    run(src, out, "--quality", "60")
    assert "1 converted, 0 unchanged" in capsys.readouterr().out


def test_deleted_output_is_rebuilt(src, tmp_path):
    make(src / "greece_1_1.png")
    out = tmp_path / "out"
    run(src, out)
    (out / "greece_1_1.webp").unlink()
    assert run(src, out) == 0
    assert (out / "greece_1_1.webp").is_file()


def test_other_kind_entries_survive(src, tmp_path):
    make(src / "greece_1_1.png")
    leaders = tmp_path / "leaders"
    leaders.mkdir()
    make(leaders / "caesar.png", size=(1000, 1500))
    out = tmp_path / "out"
    assert run(src, out) == 0
    assert run(leaders, out, kind="leader") == 0
    assert [(e["kind"], e["id"]) for e in manifest(out)] == [("leader", "caesar"), ("lesson", "greece_1_1")]
    assert run(src, out) == 0
    assert len(manifest(out)) == 2


def test_removed_source_leaves_the_manifest(src, tmp_path):
    make(src / "greece_1_1.png")
    make(src / "greece_1_2.png")
    out = tmp_path / "out"
    run(src, out)
    (src / "greece_1_2.png").unlink()
    run(src, out)
    assert [e["id"] for e in manifest(out)] == ["greece_1_1"]


def test_same_id_twice_fails(src, tmp_path, capsys):
    make(src / "greece_1_1.png")
    make(src / "greece_1_1.jpg")
    assert run(src, tmp_path / "out") == 1
    assert "same id" in capsys.readouterr().out


def test_exif_rotation_is_applied(src, tmp_path):
    img = Image.new("RGB", (600, 450), (9, 9, 9))  # sideways 4:3
    exif = Image.Exif()
    exif[0x0112] = 6  # rotate 90 clockwise to display
    img.save(src / "greece_1_1.jpg", exif=exif)
    out = tmp_path / "out"
    assert run(src, out) == 0
    (e,) = manifest(out)
    assert (e["width"], e["height"]) == (450, 600)


def test_no_images_exits_2(src, tmp_path):
    (src / "notes.txt").write_text("hi")
    assert run(src, tmp_path / "out") == 2


def test_bad_options_exit_2(src, tmp_path, capsys):
    make(src / "greece_1_1.png")
    assert run(src, tmp_path / "out", "--width", "1000", "--height", "1000") == 2
    assert run(src, tmp_path / "out", "--quality", "0") == 2
    assert ip.main([str(tmp_path / "missing"), "--kind", "lesson"]) == 2
