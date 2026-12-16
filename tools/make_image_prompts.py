"""Build ChatGPT image prompts for one title (docs/IMAGE_STYLE.md section 3).

Usage, from the repo root:
    python tools/make_image_prompts.py <title-id>

Reads backend/data/titles/<title-id>.json (lesson_format 2), takes every page that
has an `image` object (scene_brief, characters, setting), fills the master template
from docs/IMAGE_STYLE.md with costume lines from docs/design/characters.json, and
writes docs/images/prompts/<title-id>.md: one prompt per image, each headed by its
file name <title-id>_<LL>_<PP>.png.

An image with no characters (a crowd or object scene) gets the scene and setting
only: the CHARACTERS section is left out of its prompt.

It fails (exit 1, nothing written) if a character is missing from characters.json,
a costume field is `unknown` or empty, a Sikh Guru is listed, or an image lacks a
scene_brief or setting. All problems are listed in one run.
No third-party packages are needed.
"""

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLACEHOLDERS = ("{{SCENE}}", "{{CHARACTERS}}", "{{SETTING}}")
COSTUME_FIELDS = ("display_name", "role", "costume_notes", "head_covering", "distinguishing_prop")


class PromptError(Exception):
    """One or more problems that block generation. `problems` is a list of strings."""

    def __init__(self, problems):
        super().__init__("; ".join(problems))
        self.problems = list(problems)


def load_template(style_path):
    """Return the first fenced block under '## 3.' in IMAGE_STYLE.md."""
    lines = Path(style_path).read_text(encoding="utf-8").splitlines()
    in_section = False
    block = None
    for line in lines:
        if line.startswith("## "):
            if in_section:
                break
            in_section = line.startswith("## 3.")
            continue
        if not in_section:
            continue
        if line.strip().startswith("```"):
            if block is None:
                block = []
                continue
            break
        if block is not None:
            block.append(line)
    if not block:
        raise PromptError([f"no template block found in section 3 of {style_path}"])
    template = "\n".join(block)
    missing = [p for p in PLACEHOLDERS if template.count(p) != 1]
    if missing:
        raise PromptError([f"template must contain each of {', '.join(PLACEHOLDERS)} exactly once; check {', '.join(missing)}"])
    return template


def load_figures(characters_path, title_id):
    """Map figure id to entry. The title's own figures win over other titles'."""
    data = json.loads(Path(characters_path).read_text(encoding="utf-8"))
    figures = {}
    for title in data.get("titles", []):
        if title.get("title_id") != title_id:
            for fig in title.get("figures", []):
                figures.setdefault(fig["id"], fig)
    for title in data.get("titles", []):
        if title.get("title_id") == title_id:
            for fig in title.get("figures", []):
                figures[fig["id"]] = fig
    return figures


def character_line(fig):
    """One CHARACTERS line, in the form fixed by IMAGE_STYLE.md section 3."""
    return (
        f"{fig['display_name']}, {fig['role']}. Wears {fig['costume_notes']}. "
        f"Head: {fig['head_covering']}. Holds: {fig['distinguishing_prop']}."
    )


def without_characters(template):
    """The template minus its CHARACTERS heading and placeholder, for crowd or object scenes."""
    out, n = re.subn(r"CHARACTERS[^\n]*\n\{\{CHARACTERS\}\}\n\n", "", template)
    if n != 1:
        raise PromptError(["template needs a 'CHARACTERS' heading line directly above {{CHARACTERS}}"])
    return out


def _blank(value):
    return not isinstance(value, str) or not value.strip() or value.strip().lower() == "unknown"


def collect_images(title):
    """Yield (file_name, where, image) for every page with an image object."""
    if title.get("lesson_format") != 2:
        raise PromptError([f"title '{title.get('id')}' is lesson_format {title.get('lesson_format')!r}, expected 2"])
    for lesson in title.get("lessons", []):
        for page in lesson.get("pages", []):
            image = page.get("image")
            if not image:
                continue
            ll, pp = int(lesson["index"]), int(page["n"])
            yield f"{title['id']}_{ll:02d}_{pp:02d}.png", f"lesson {ll} page {pp}", image


def build_prompts(title, figures, template):
    """Return [(file_name, prompt)] or raise PromptError listing every problem."""
    problems, prompts = [], []
    for name, where, image in collect_images(title):
        before = len(problems)
        for key in ("scene_brief", "setting"):
            if _blank(image.get(key)):
                problems.append(f"{where}: image has no {key}")
        ids = image.get("characters") or []
        if not ids:
            text = f"{image.get('scene_brief') or ''} {image.get('setting') or ''}".casefold()
            for fig in figures.values():
                if fig.get("sikh_guru") and fig["display_name"].casefold() in text:
                    problems.append(f"{where}: image names '{fig['display_name']}', a Sikh Guru who must never be drawn")
        lines = []
        for cid in ids:
            fig = figures.get(cid)
            if fig is None:
                problems.append(f"{where}: character '{cid}' is not in characters.json")
                continue
            if fig.get("sikh_guru"):
                problems.append(f"{where}: character '{cid}' is a Sikh Guru and must never be drawn")
                continue
            bad = [f for f in COSTUME_FIELDS if _blank(fig.get(f))]
            if bad:
                problems.append(f"{where}: character '{cid}' has unknown or empty {', '.join(bad)}")
                continue
            lines.append(character_line(fig))
        if len(problems) > before:
            continue
        prompt = (
            (template if ids else without_characters(template)).replace("{{SCENE}}", image["scene_brief"].strip())
            .replace("{{CHARACTERS}}", "\n".join(lines))
            .replace("{{SETTING}}", image["setting"].strip())
        )
        prompts.append((name, prompt))
    if problems:
        raise PromptError(problems)
    return prompts


def render_markdown(title_id, prompts):
    out = [f"# Image prompts: {title_id}", "",
           f"{len(prompts)} images. Generated by tools/make_image_prompts.py. Do not edit by hand; "
           "change the title data or docs/design/characters.json and run it again.", ""]
    for name, prompt in prompts:
        out += [f"## {name}", "", "```", prompt, "```", ""]
    return "\n".join(out)


def run(title_id, titles_dir, characters_path, style_path, out_dir):
    title_path = Path(titles_dir) / f"{title_id}.json"
    if not title_path.is_file():
        raise PromptError([f"no title file at {title_path}"])
    title = json.loads(title_path.read_text(encoding="utf-8"))
    template = load_template(style_path)
    figures = load_figures(characters_path, title_id)
    prompts = build_prompts(title, figures, template)
    if not prompts:
        raise PromptError([f"title '{title_id}' has no pages with an image object"])
    out_path = Path(out_dir) / f"{title_id}.md"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(render_markdown(title_id, prompts), encoding="utf-8", newline="\n")
    return out_path, len(prompts)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("title_id")
    ap.add_argument("--titles-dir", default=ROOT / "backend" / "data" / "titles")
    ap.add_argument("--characters", default=ROOT / "docs" / "design" / "characters.json")
    ap.add_argument("--style", default=ROOT / "docs" / "IMAGE_STYLE.md")
    ap.add_argument("--out-dir", default=ROOT / "docs" / "images" / "prompts")
    args = ap.parse_args(argv)
    try:
        out_path, n = run(args.title_id, args.titles_dir, args.characters, args.style, args.out_dir)
    except PromptError as err:
        print(f"make_image_prompts: {len(err.problems)} problem(s), nothing written:", file=sys.stderr)
        for p in err.problems:
            print(f"  - {p}", file=sys.stderr)
        return 1
    print(f"wrote {n} prompts to {out_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
