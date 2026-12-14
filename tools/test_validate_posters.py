"""Tests for validate_posters.py.

Run from the repo root: python -m unittest discover -s tools -p "test_*.py"
"""

import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path

import validate_posters as vp

NS = 'xmlns="http://www.w3.org/2000/svg"'


def svg(body="", attrs='viewBox="0 0 200 300"', size=20 * 1024):
    """An SVG padded with a comment to exactly `size` bytes."""
    head, tail = f"<svg {NS} {attrs}>{body}<!--", "--></svg>"
    return head + "x" * max(0, size - len(head) - len(tail)) + tail


class PosterTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.posters = self.root / "posters"
        self.titles = self.root / "titles"
        self.posters.mkdir()
        self.titles.mkdir()
        self.put("manifest.json", '{"ww1": {"mode": "pair"}}')
        (self.titles / "ww1.json").write_text('{"id": "ww1"}', encoding="utf-8")

    def put(self, name, content):
        (self.posters / name).write_text(content, encoding="utf-8")

    def pair(self, content, stem="ww1"):
        self.put(f"{stem}.day.svg", content)
        self.put(f"{stem}.evening.svg", content)

    def rows(self, **kw):
        return {r.file: r for r in vp.check_folder(self.posters, self.titles, **kw)}

    def day(self, content):
        self.pair(content)
        return self.rows()["ww1.day.svg"]

    def assertProblem(self, content, text):
        row = self.day(content)
        self.assertEqual("FAIL", row.status, row.notes)
        self.assertIn(text, "; ".join(row.notes))

    def test_clean_pair_passes(self):
        self.pair(svg('<rect width="1" height="1" style="fill:#000"/>'))
        self.assertEqual(
            ["PASS", "PASS"], [r.status for r in self.rows().values()]
        )

    def test_missing_evening_fails(self):
        self.put("ww1.day.svg", svg())
        row = self.rows()["ww1.evening.svg"]
        self.assertEqual(("FAIL", ["missing"]), (row.status, row.notes))

    def test_single_file_needs_both_variants(self):
        self.put("ww1.svg", svg())
        rows = self.rows()
        self.assertEqual("FAIL", rows["ww1.svg"].status)
        self.assertEqual("FAIL", rows["ww1.day.svg"].status)
        self.assertEqual("FAIL", rows["ww1.evening.svg"].status)

    def test_manifest_modes_accept_single_file(self):
        self.put("ww1.svg", svg())
        self.put("manifest.json", json.dumps({"ww1": {"mode": "single"}}))
        rows = self.rows(manifest_modes=True)
        self.assertEqual(["ww1.svg"], list(rows))
        self.assertEqual("PASS", rows["ww1.svg"].status)

    def test_manifest_pair_still_needs_both(self):
        self.put("ww1.day.svg", svg())
        self.put("manifest.json", json.dumps({"ww1": {"mode": "pair"}}))
        rows = self.rows(manifest_modes=True)
        self.assertEqual("FAIL", rows["ww1.evening.svg"].status)

    def test_unknown_title_id_fails(self):
        self.pair(svg(), stem="roman")
        row = self.rows()["roman.day.svg"]
        self.assertEqual("FAIL", row.status)
        self.assertIn("no title id 'roman'", row.notes)

    def test_small_file_passes(self):
        self.pair(svg(size=300))
        self.assertEqual(
            ["PASS", "PASS"], [r.status for r in self.rows().values()]
        )

    def test_not_in_manifest_fails(self):
        self.put("manifest.json", "{}")
        self.assertProblem(svg(), "not in manifest.json")

    def test_size_limits_are_inclusive(self):
        self.put("ww1.day.svg", svg(size=300))
        self.put("ww1.evening.svg", svg(size=40 * 1024))
        self.assertEqual(
            ["PASS", "PASS"], [r.status for r in self.rows().values()]
        )

    def test_over_40_kb_warns(self):
        row = self.day(svg(size=40 * 1024 + 1))
        self.assertEqual("WARN", row.status)
        self.assertIn("over 40 KB", row.notes)

    def test_invalid_xml_fails(self):
        self.assertProblem("<svg><rect></svg>", "invalid XML")

    def test_doctype_fails(self):
        self.assertProblem('<!DOCTYPE svg [<!ENTITY a "b">]>' + svg(), "DOCTYPE")

    def test_non_svg_root_fails(self):
        self.assertProblem('<html viewBox="0 0 1 1"/>', "root is not <svg>")

    def test_missing_viewbox_fails(self):
        self.assertProblem(svg(attrs=""), "no viewBox")

    def test_malformed_viewbox_fails(self):
        self.assertProblem(svg(attrs='viewBox="0 0 200"'), "bad viewBox")

    def test_banned_features_fail(self):
        cases = {
            '<image href="a.png"/>': "raster image",
            '<path style="fill:url(data:image/png;base64,AA==)"/>': "raster image",
            '<filter id="f"/>': "filter",
            '<g filter="url(#f)"/>': "filter",
            '<g style="filter: blur(2px)"/>': "filter",
            '<mask id="m"/>': "mask",
            '<g mask="url(#m)"/>': "mask",
            '<g style="mask:url(#m)"/>': "mask",
            '<g style="mix-blend-mode:multiply"/>': "blend mode",
            '<g class="a"/>': "CSS class",
            "<style>.a{fill:red}</style>": "<style> element",
            "<text>WW1</text>": "text element",
            "<g><tspan>1</tspan></g>": "text element",
            '<g font-family="Cinzel"/>': "font",
            '<g style="font-family:Cinzel"/>': "font",
            "<style>@import url(https://x/f.css);</style>": "font",
        }
        for body, expected in cases.items():
            with self.subTest(body=body):
                self.assertProblem(svg(body), expected)

    def test_app_test_rules_fail(self):
        cases = {
            "<defs/>": "<defs>",
            "<linearGradient/>": "<linearGradient>",
            '<clipPath id="c"/>': "<clipPath>",
            '<use href="#a"/>': "<use>",
            '<path fill="url(#g)"/>': "url()/href",
        }
        for body, expected in cases.items():
            with self.subTest(body=body):
                self.assertProblem(svg(body), expected)

    def test_other_artboard_fails(self):
        row = self.day(svg(attrs='viewBox="0 0 100 150"'))
        self.assertEqual("FAIL", row.status)
        self.assertIn('app test: viewBox is not "0 0 200 300"', row.notes)

    def test_main_exit_code_and_table(self):
        self.pair(svg(size=41 * 1024))
        argv = [str(self.posters), "--titles", str(self.titles)]
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(0, vp.main(argv))  # warnings do not fail
        self.assertIn("ww1.day.svg", out.getvalue())
        self.assertIn("WARN", out.getvalue())
        self.put("ww1.day.svg", "<svg>")
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(1, vp.main(argv))

    def test_empty_or_missing_folder_is_an_error(self):
        for folder in (self.posters, self.root / "nope"):
            with self.subTest(folder=folder.name):
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(
                        2, vp.main([str(folder), "--titles", str(self.titles)])
                    )


if __name__ == "__main__":
    unittest.main()
