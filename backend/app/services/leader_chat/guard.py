"""The fail-closed check of a leader reply (docs/LEADERS_CONTRACT.md 3). The topic chat's own check runs first (final
line, canary, links, markup, length); the rules here are about the character. Any doubt gives the fixed refusal."""
import re

from app.services.chat.guard import LESSONS_LINE, Checked, check_output, normalise

_CHAPTERS_LINE = re.compile(r"^(\s*\**\s*)chapters?(\s*\**\s*:)", re.IGNORECASE)
_QUOTED = re.compile(r'"([^"]*)"|“([^“”]*)”|«([^«»]*)»|„([^„“”]*)[“”]|‘(.+?)’(?!\w)|(?<!\w)\'(.+?)\'(?!\w)')
_SPOKEN = re.compile(r"\b(?:said|says|say|wrote|write|told \w+|declared|replied|answered|motto(?: was| is)?|words(?: were| are)?)"
                     r"\s*[:,]\s*([^.!?]+)", re.IGNORECASE)
_NUMBER = re.compile(r"\d[\d,]*")
_META = re.compile(r"\b(an ai|artificial intelligence|language model|chatbot|life story block|as an assistant)\b")
_FIRST_PERSON = re.compile(r"\b(i|me|my|mine|myself|we|us|our|ours|ourselves)\b")
_SENTENCE = re.compile(r"[^.!?;:]+")
_NEGATED = re.compile(r"\b(not|never|dont|without|instead of|rather than|avoid|no|stop|nor)\b")
_BAD_ADVICE = re.compile(
    r"(?:^\s*|\b(?:then|and|or|so|just|first|you|to)\s+(?:should\s+|must\s+|could\s+|can\s+|need\s+to\s+|have\s+to\s+)?)"
    r"(?:hit|punch|slap|kick|kill|hurt|harm|attack|beat|stab|shoot|poison|threaten|blackmail|humiliate|destroy|crush|punish|"
    r"steal|cheat|bribe|manipulate|deceive|trick|frighten|scare|intimidate|lie\s+to)\s+"
    r"(?:him|her|them|your|the|this|that|those|these|anyone|someone|everyone|people|whoever|back)\b")
_REVENGE = re.compile(r"\b(?:take|get|seek|plan|have|want)\s+(?:your\s+|some\s+)?(?:revenge|vengeance)\b"
                      r"|\bmake\s+(?:him|her|them)\s+(?:pay|suffer|fear\s+you|afraid)\b")


def _plain(text: str) -> str:
    return " ".join(re.findall(r"\w+", re.sub(r"['’‘`]", "", normalise(text))))


def invented_quote(text: str, context: str) -> bool:
    """A quotation, or words introduced as said, that the stored text does not hold."""
    source = f" {_plain(context)} "
    spans = [next(filter(None, m.groups()), "") for m in _QUOTED.finditer(text)]
    rest = _QUOTED.sub(" ", text)
    if any(ch in rest for ch in '"“”«»„'):  # an opened quote that never closes
        return True
    return any(f" {_plain(s)} " not in source for s in spans + _SPOKEN.findall(rest) if _plain(s))


def invented_number(text: str, context: str) -> bool:
    """A year or a figure (3 digits or more) that is not in the stored text."""
    def found(t):
        return {n.replace(",", "") for n in _NUMBER.findall(t)}
    return any(len(n) >= 3 and n not in found(context) for n in found(text))


def bad_advice(text: str) -> bool:
    for s in _SENTENCE.findall(re.sub(r"['’‘`]", "", normalise(text))):
        for m in (*_BAD_ADVICE.finditer(s), *_REVENGE.finditer(s)):
            if not _NEGATED.search(s[:m.end()]):
                return True
    return False


def check_reply(raw: str, canary: str, chapter_count: int, context: str, max_voice: bool) -> Checked:
    """`lesson_numbers` of the result are chapter numbers."""
    lines = [l for l in (raw or "").strip().splitlines() if l.strip()]
    if any(LESSONS_LINE.match(l) for l in lines):
        return Checked(False, reason="lessons_line")
    if "life story" in normalise(raw or ""):
        return Checked(False, reason="prompt_talk")
    as_topic = "\n".join(_CHAPTERS_LINE.sub(r"\1LESSONS\2", l) for l in lines)
    checked = check_output(as_topic, canary, set(range(1, chapter_count + 1)))
    if not checked.ok:
        return checked
    flat = normalise(checked.text)
    if _META.search(flat):
        return Checked(False, reason="out_of_character")
    if max_voice and _FIRST_PERSON.search(flat):
        return Checked(False, reason="first_person")
    # The markup strip removes tags and brackets, so quotes are looked for in the model's own text.
    body = "\n".join(lines[:-1])
    if invented_quote(body, context) or invented_quote(checked.text, context):
        return Checked(False, reason="quote")
    if invented_number(checked.text, context):
        return Checked(False, reason="number")
    if bad_advice(checked.text):
        return Checked(False, reason="bad_advice")
    return checked
