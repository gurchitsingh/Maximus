"""Tests for tools/make_image_prompts.py.

Run from the repo root: python -m pytest tools/tests/test_make_image_prompts.py
"""

import copy
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import make_image_prompts as mip  # noqa: E402

REPO = Path(__file__).resolve().parent.parent.parent
STYLE = REPO / "docs" / "IMAGE_STYLE.md"
REAL_CHARS = REPO / "docs" / "design" / "characters.json"


def fig(cid, **over):
    f = {"id": cid, "display_name": cid.title(), "role": "a role", "costume_notes": "a tunic",
         "head_covering": "a hat", "distinguishing_prop": "a staff", "sikh_guru": False}
    f.update(over)
    return f


def title(images):
    """images: list of (lesson_index, page_n, image-dict or None)."""
    lessons = {}
    for li, pn, img in images:
        page = {"n": pn, "body": "x"}
        if img is not None:
            page["image"] = img
        lessons.setdefault(li, []).append(page)
    return {"id": "demo", "lesson_format": 2,
            "lessons": [{"index": i, "pages": p} for i, p in sorted(lessons.items())]}


def img(chars=("a",), brief="A scene of a man by a wall at dawn", setting="Rome, 100 BCE"):
    return {"scene_brief": brief, "characters": list(chars), "setting": setting}


@pytest.fixture
def template():
    return mip.load_template(STYLE)


@pytest.fixture
def env(tmp_path):
    """Write a demo title and characters file; return a runner."""
    tdir, odir = tmp_path / "titles", tmp_path / "out"
    tdir.mkdir()

    def go(title_data, figures, title_id="demo"):
        (tdir / f"{title_id}.json").write_text(json.dumps(title_data), encoding="utf-8")
        chars = tmp_path / "characters.json"
        chars.write_text(json.dumps({"titles": [{"title_id": title_id, "figures": figures}]}), encoding="utf-8")
        return mip.run(title_id, tdir, chars, STYLE, odir)

    go.out = odir
    return go


def test_template_comes_from_style_doc_and_has_placeholders(template):
    for p in mip.PLACEHOLDERS:
        assert template.count(p) == 1
    assert "bean figure" in template
    assert "45%" in template
    assert "paper-puppet" not in template.lower()


def test_style_doc_has_no_old_paper_puppet_wording():
    assert "puppet" not in STYLE.read_text(encoding="utf-8").lower()


def test_style_doc_keeps_sikh_guru_ban():
    text = STYLE.read_text(encoding="utf-8")
    assert "No Sikh Guru is ever depicted" in text
    assert "Sikh Guru" in mip.load_template(STYLE)


def test_character_line_format():
    line = mip.character_line(fig("a", display_name="Ann", role="queen", costume_notes="a gown",
                                  head_covering="a crown", distinguishing_prop="a sceptre"))
    assert line == "Ann, queen. Wears a gown. Head: a crown. Holds: a sceptre."


def test_builds_one_prompt_per_image_with_file_names(template):
    t = title([(1, 1, img()), (1, 2, None), (4, 2, img(brief="Another scene by a river at noon"))])
    prompts = mip.build_prompts(t, {"a": fig("a")}, template)
    assert [n for n, _ in prompts] == ["demo_01_01.png", "demo_04_02.png"]
    first = prompts[0][1]
    assert "A scene of a man by a wall at dawn" in first
    assert "Rome, 100 BCE" in first
    assert "A, a role. Wears a tunic. Head: a hat. Holds: a staff." in first
    assert "{{" not in first


def test_one_line_per_character(template):
    t = title([(1, 1, img(chars=("a", "b")))])
    prompt = mip.build_prompts(t, {"a": fig("a"), "b": fig("b", costume_notes="a cloak")}, template)[0][1]
    assert "A, a role. Wears a tunic." in prompt and "B, a role. Wears a cloak." in prompt


def test_missing_character_fails_clearly(template):
    t = title([(2, 1, img(chars=("a", "ghost")))])
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {"a": fig("a")}, template)
    assert "lesson 2 page 1" in str(e.value) and "'ghost' is not in characters.json" in str(e.value)


@pytest.mark.parametrize("field", ["costume_notes", "head_covering", "distinguishing_prop", "role"])
def test_unknown_field_fails(template, field):
    t = title([(1, 1, img())])
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {"a": fig("a", **{field: "unknown"})}, template)
    assert field in str(e.value)


def test_empty_field_fails(template):
    t = title([(1, 1, img())])
    with pytest.raises(mip.PromptError):
        mip.build_prompts(t, {"a": fig("a", costume_notes="  ")}, template)


def test_sikh_guru_figure_fails(template):
    t = title([(1, 1, img())])
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {"a": fig("a", sikh_guru=True)}, template)
    assert "Sikh Guru" in str(e.value)


def test_all_problems_reported_together(template):
    t = title([(1, 1, img(chars=("x",))), (1, 2, img(chars=("y",)))])
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {}, template)
    assert len(e.value.problems) == 2


def test_missing_brief_or_setting_fails(template):
    t = title([(1, 1, img(brief="")), (1, 2, img(setting=None))])
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {"a": fig("a")}, template)
    assert len(e.value.problems) == 2


def test_rejects_lesson_format_1(template):
    t = title([(1, 1, img())])
    t["lesson_format"] = 1
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {"a": fig("a")}, template)
    assert "lesson_format" in str(e.value)


def test_run_writes_markdown_file(env):
    path, n = env(title([(1, 1, img()), (2, 2, img())]), [fig("a")])
    assert n == 2 and path == env.out / "demo.md"
    text = path.read_text(encoding="utf-8")
    assert "## demo_01_01.png" in text and "## demo_02_02.png" in text
    assert text.count("Create one image, portrait 3:4.") == 2


def test_run_writes_nothing_on_failure(env):
    with pytest.raises(mip.PromptError):
        env(title([(1, 1, img(chars=("ghost",)))]), [fig("a")])
    assert not (env.out / "demo.md").exists()


def test_run_fails_when_no_images(env):
    with pytest.raises(mip.PromptError) as e:
        env(title([(1, 1, None)]), [fig("a")])
    assert "no pages with an image" in str(e.value)


def test_run_fails_when_title_file_missing(tmp_path):
    with pytest.raises(mip.PromptError):
        mip.run("nope", tmp_path, REAL_CHARS, STYLE, tmp_path / "o")


def test_main_exit_codes(tmp_path, capsys):
    argv = ["nope", "--titles-dir", str(tmp_path), "--out-dir", str(tmp_path / "o")]
    assert mip.main(argv) == 1
    assert "no title file" in capsys.readouterr().err


def test_title_figures_win_over_other_titles(tmp_path):
    p = tmp_path / "c.json"
    p.write_text(json.dumps({"titles": [
        {"title_id": "t1", "figures": [fig("k", role="one")]},
        {"title_id": "t2", "figures": [fig("k", role="two")]}]}), encoding="utf-8")
    assert mip.load_figures(p, "t2")["k"]["role"] == "two"
    assert mip.load_figures(p, "t1")["k"]["role"] == "one"


ROMAN_IDS = ["julius-caesar", "augustus", "roman-senator", "roman-legionary",
             "hannibal", "aurelian", "odoacer", "romulus-augustulus",
             "roman-citizen", "carthaginian-soldier", "germanic-warrior"]


def test_real_roman_figures_are_complete():
    figs = mip.load_figures(REAL_CHARS, "roman-history")
    for cid in ROMAN_IDS:
        f = figs[cid]
        assert not [k for k in mip.COSTUME_FIELDS if mip._blank(f.get(k))], cid
        assert f["sikh_guru"] is False
    assert figs["julius-caesar"]["head_covering"] == "laurel wreath of gold leaves, worn from 46 BCE onward"
    assert "thin gold" in figs["augustus"]["head_covering"]
    sen = figs["roman-senator"]["costume_notes"]
    assert "white toga" in sen and "broad purple stripe" in sen and "red" in sen
    leg = figs["roman-legionary"]
    assert "mail" in leg["costume_notes"] and "bronze helmet" in leg["head_covering"]
    assert "short crest" in leg["head_covering"] and "plain red curved" in leg["distinguishing_prop"]


def test_real_roman_figures_make_a_prompt(template):
    figs = mip.load_figures(REAL_CHARS, "roman-history")
    t = title([(6, 2, img(chars=("julius-caesar", "roman-senator"),
                          brief="Julius Caesar in a purple-bordered toga stands among senators in white togas in a stone hall",
                          setting="Rome, the last years of the Republic, around 44 BCE"))])
    t["id"] = "roman-history"
    (name, prompt), = mip.build_prompts(t, figs, template)
    assert name == "roman-history_06_02.png"
    assert "Julius Caesar, Roman general" in prompt and "Roman senator" in prompt
    assert "unknown" not in prompt.lower()


def test_empty_characters_has_no_costume_section(template):
    t = title([(1, 2, img(chars=(), brief="Steamships crowding a busy harbour", setting="Hong Kong harbour, 1894"))])
    (name, prompt), = mip.build_prompts(t, {}, template)
    assert name == "demo_01_02.png"
    assert "SCENE:\nSteamships crowding a busy harbour\n\nSETTING:\nHong Kong harbour, 1894" in prompt
    for absent in ("CHARACTERS", "Wears", "Head:", "Holds:", "{{"):
        assert absent not in prompt
    assert "Sikh Guru" in prompt


def test_missing_characters_key_is_treated_as_empty(template):
    image = img()
    del image["characters"]
    (_, prompt), = mip.build_prompts(title([(1, 1, image)]), {}, template)
    assert "CHARACTERS" not in prompt


@pytest.mark.parametrize("key", ["brief", "setting"])
def test_empty_characters_still_needs_brief_and_setting(template, key):
    t = title([(1, 1, img(chars=(), **{key: ""}))])
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {}, template)
    assert len(e.value.problems) == 1


@pytest.mark.parametrize("over", [{"brief": "Guru Nanak sitting under a tree"},
                                  {"setting": "A village, with guru nanak teaching"}])
def test_empty_characters_cannot_name_a_sikh_guru(template, over):
    t = title([(1, 1, img(chars=(), **over))])
    guru = fig("guru-nanak", display_name="Guru Nanak", sikh_guru=True)
    with pytest.raises(mip.PromptError) as e:
        mip.build_prompts(t, {"guru-nanak": guru}, template)
    assert "Sikh Guru" in str(e.value)


@pytest.mark.parametrize("title_id", [
    "black-death", "indian-independence", "maratha-empire", "mongol-empire", "ottoman-empire",
    "rajput-history", "renaissance", "sikh-history", "chhatrapati-shivaji-maharaj",
    "cleopatra-vii", "marcus-aurelius", "roman-history"])
def test_real_title_generates(tmp_path, title_id):
    _, n = mip.run(title_id, REPO / "backend" / "data" / "titles", REAL_CHARS, STYLE, tmp_path)
    assert n > 0


def test_marcus_uses_imperial_legionary():
    f = mip.load_figures(REAL_CHARS, "marcus-aurelius")["roman-legionary"]
    assert "segmented iron armour" in f["costume_notes"]
    assert "mail" in mip.load_figures(REAL_CHARS, "roman-history")["roman-legionary"]["costume_notes"]
