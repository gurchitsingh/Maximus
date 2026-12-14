"""Tests for png_to_poster_svg.py.

Run from the repo root: python -m unittest discover -s tools -p "test_*.py"
Needs vtracer, pillow and numpy; the image tests are skipped without them.
"""

import contextlib
import io
import re
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

import png_to_poster_svg as ps
import validate_posters as vp

try:
    import numpy as np
    import vtracer  # noqa: F401
    from PIL import Image, ImageDraw

    HAVE_IMAGING = True
except ImportError:
    HAVE_IMAGING = False

BANNED = ("<defs", "Gradient", "clipPath", "<use", "<pattern", "<filter", "<mask", "<text", "<image")


def sample(evening=False, size=(800, 1200), noise=True):
    """A made-up poster scene: sky bands, sun or moon, hills, a tower."""
    w, h = size
    sky = [(250, 214, 150), (240, 170, 110), (200, 110, 90)]
    if evening:
        sky = [(40, 40, 90), (60, 50, 110), (90, 60, 120)]
    im = Image.new("RGB", size)
    d = ImageDraw.Draw(im)
    for i, c in enumerate(sky):
        d.rectangle((0, h * i // 3, w, h * (i + 1) // 3), fill=c)
    d.ellipse((w * 0.55, h * 0.12, w * 0.85, h * 0.12 + w * 0.3), fill=(250, 245, 220) if evening else (255, 120, 40))
    d.polygon([(0, h * 0.7), (w * 0.4, h * 0.5), (w * 0.8, h * 0.68), (w, h * 0.6), (w, h), (0, h)], fill=(60, 80, 60) if not evening else (15, 25, 30))
    d.rectangle((w * 0.3, h * 0.42, w * 0.4, h * 0.62), fill=(110, 70, 50) if not evening else (10, 10, 15))
    d.polygon([(w * 0.28, h * 0.42), (w * 0.35, h * 0.34), (w * 0.42, h * 0.42)], fill=(150, 40, 40))
    arr = np.asarray(im).astype(int)
    if noise:  # image models leave grain
        rng = np.random.default_rng(1)
        arr = (arr + rng.integers(-6, 7, arr.shape)).clip(0, 255)
    return Image.fromarray(arr.astype("uint8"))


class PathTest(unittest.TestCase):
    def test_parse_relative_and_compact_numbers(self):
        sp = ps.parse_path("M24,10c3,1.8,5.4,3.9,7,7c.7,5.9.7,5.9-1,8.8Z")
        (m, c1, c2, z) = sp[0]
        self.assertEqual(m, ("M", [(24.0, 10.0)]))
        self.assertEqual(c1[1][2], (31.0, 17.0))
        self.assertAlmostEqual(c2[1][2][0], 30.0)
        self.assertAlmostEqual(c2[1][2][1], 25.8)
        self.assertEqual(z[0], "Z")

    def test_rejects_arcs(self):
        with self.assertRaises(ps.PosterError):
            ps.parse_path("M0 0A5 5 0 0 1 10 10Z")

    def test_number_format(self):
        self.assertEqual(ps._num(0.5, 1), ".5")
        self.assertEqual(ps._num(12.0, 1), "12")
        self.assertEqual(ps._num(-0.04, 1), "0")
        self.assertEqual(ps._num(7.6, 0), "8")

    def test_emit_round_trips(self):
        sp = ps.parse_path("M0,0L10,0L10,10Z")
        self.assertEqual(ps.emit_path(sp, 1, 0), "M0 0L10 0L10 10Z")

    def test_tiny_shapes_dropped_and_neighbours_merged(self):
        sq = lambda x, s: ps.parse_path(f"M{x},0L{x + s},0L{x + s},{s}L{x},{s}Z")
        shapes = [(0, sq(0, 100)), (1, sq(10, 1)), (1, sq(30, 40)), (1, sq(50, 40))]
        svg = ps.build_svg(shapes, ["#000000", "#ffffff"], 1, 1.0)
        self.assertEqual(svg.count("<path"), 2)  # background + one merged path


@unittest.skipUnless(HAVE_IMAGING, "vtracer, pillow, numpy not installed")
class ConvertTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.day = self.dir / "scene.day.png"
        self.eve = self.dir / "scene.evening.png"
        sample().save(self.day)
        sample(evening=True).save(self.eve)

    def run_main(self, *argv):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = ps.main([str(a) for a in argv])
        return code, out.getvalue(), err.getvalue()

    def assert_poster(self, path, max_kb=40):
        text = Path(path).read_text(encoding="utf-8")
        self.assertLessEqual(len(text.encode()), max_kb * 1024)
        root = ET.fromstring(text)
        self.assertEqual(root.get("viewBox"), "0 0 200 300")
        for word in BANNED:
            self.assertNotIn(word, text)
        self.assertNotIn("url(", text)
        self.assertNotIn("transform", text)
        self.assertEqual(vp.check_svg(text.encode()), [])
        self.assertEqual(vp.app_test_warnings(text.encode()), [])
        return text

    def test_single(self):
        out = self.dir / "out.svg"
        code, stdout, _ = self.run_main(self.day, "-o", out)
        self.assertEqual(code, 0, stdout)
        text = self.assert_poster(out)
        self.assertLessEqual(len(set(re.findall(r'fill="(#\w+)"', text))), 10)
        self.assertGreater(text.count("<path"), 3)

    def test_colors_option(self):
        out = self.dir / "c4.svg"
        self.assertEqual(self.run_main(self.day, "-o", out, "--colors", 4)[0], 0)
        text = self.assert_poster(out)
        self.assertLessEqual(len(set(re.findall(r'fill="(#\w+)"', text))), 4)

    def test_max_kb_shrinks(self):
        big, small = self.dir / "big.svg", self.dir / "small.svg"
        self.run_main(self.day, "-o", big)
        code, _, _ = self.run_main(self.day, "-o", small, "--max-kb", 3)
        self.assertEqual(code, 0)
        self.assert_poster(small, max_kb=3)
        self.assertLess(small.stat().st_size, big.stat().st_size)

    def test_impossible_limit_fails(self):
        code, _, err = self.run_main(self.day, "-o", self.dir / "x.svg", "--max-kb", 0.05)
        self.assertEqual(code, 1)
        self.assertIn("cannot get under", err)

    def test_pair_same_geometry_and_slots(self):
        stem = self.dir / "pair"
        code, stdout, _ = self.run_main("--pair", self.day, self.eve, "-o", stem)
        self.assertEqual(code, 0, stdout)
        day = self.assert_poster(self.dir / "pair.day.svg")
        eve = self.assert_poster(self.dir / "pair.evening.svg")
        paths = lambda t: re.findall(r'd="([^"]+)"', t)
        fills = lambda t: re.findall(r'fill="(#\w+)"', t)
        self.assertEqual(paths(day), paths(eve))
        self.assertEqual(len(fills(day)), len(fills(eve)))
        self.assertNotEqual(fills(day), fills(eve))
        # evening is darker overall: first (bottom) layer luminance drops
        lum = lambda h: sum(int(h[i : i + 2], 16) for i in (1, 3, 5))
        self.assertLess(sum(map(lum, fills(eve))), sum(map(lum, fills(day))))

    def test_jpg_and_wrong_aspect_input(self):
        jpg = self.dir / "wide.jpg"
        sample(size=(900, 900)).save(jpg)
        code, _, err = self.run_main(jpg, "-o", self.dir / "w.svg")
        self.assertEqual(code, 0)
        self.assertIn("not close to 2:3", err)

    def test_bad_file_exits_2(self):
        bad = self.dir / "bad.png"
        bad.write_bytes(b"not an image")
        self.assertEqual(self.run_main(bad)[0], 2)

    def test_validation_failure_is_loud(self):
        problems, _ = ps.check('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 300"><text>x</text></svg>', 40)
        self.assertTrue(problems)


if __name__ == "__main__":
    unittest.main()
