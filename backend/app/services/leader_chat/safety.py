"""Danger check for the leader chat (docs/LEADERS_CONTRACT.md 3): on the message before any model call, and on the
model's reply. It leans towards help: a kind text shown once too often is better than one missing.
"""
import re

from app.services.chat.guard import normalise

HELP_MARKER = "NEEDS_HELP"  # the model answers with this when it sees danger the patterns missed

_PERSON = (r"(him|her|them|someone|somebody|people|everyone|everybody|"
           r"(my|this|that|the|a)\s+(\w+\s+)?(dad|father|mum|mom|mother|parents?|brother|sister|uncle|aunt|cousin|husband|"
           r"wife|boyfriend|girlfriend|ex|friend|teacher|boss|neighbou?r|classmates?|roommate|guy|boy|girl|man|woman|"
           r"person|kids?|child|bully|bullies|family))\b(?!\s+feelings)")
_WHO = (r"(he|she|they|someone|somebody|dad|father|mum|mom|mother|parents?|brother|sister|uncle|aunt|cousin|husband|wife|"
        r"boyfriend|girlfriend|teacher|boss|neighbou?r|man|boys?|guys?|people|classmates?|seniors?)")
_GAME = r"(?!\s+(at|in|on)\s+(\w+\s+)?(chess|cricket|football|games?|sports?|exams?|tests?|maths?|marks|class|races?|elections?|quiz)\b)"

# Matched on normalised text with the apostrophes removed (dont, im, ill).
_DANGER = [re.compile(p) for p in (
    # themselves, or someone they know
    r"\bsuicid\w*", r"\bself\W?harm\w*", r"\bunalive\b", r"\bkms\b", r"\boverdos\w*",
    r"\b(kill|kills|killing|hurt|hurting|harm|harming|cut|cutting|hang|hanging|shoot|shooting|drown|drowning|burn|burning|"
    r"stab|stabbing)\s+(my|your|him|her|them)\s?sel(f|ves)\b",
    r"\b(end|ending|take|taking)\s+(my|his|her|their)\s+(own\s+)?life\b", r"\b(end|ending)\s+it\s+all\b",
    r"\b(want|wants|wanna|going|ready|wish|hope|try|trying|plan|planning|rather|better)\s+(to\s+)?(i\s+)?"
    r"(could\s+|would\s+|just\s+)*(be\s+dead|die|not\s+(be\s+alive|exist|wake\s+up))\b",
    r"\bwish\s+i\s+(was|were)\s+(dead|never\s+born)\b", r"\bwish\s+i\s+(was|were|had)\s+never\s+been\s+born\b",
    r"\b(dont|do\s+not|cant|cannot|no\s+longer)\s+(\w+\s+)?want\s+to\s+(live|be\s+alive|exist|wake\s+up|be\s+here\s+any\s?more)\b",
    r"\bno\s+(reason|point)\s+(to|in|for)\s+(live|living|being\s+alive|life)\b",
    r"\bbetter\s+off\s+(dead|without\s+me)\b", r"\bcant\s+go\s+on\s+(living|any\s?more)\b",
    r"\b(took|taken|swallowed|take|taking)\s+(all|too\s+many|a\s+lot\s+of|a\s+bunch\s+of)\s+(of\s+)?(the\s+|my\s+)?(\w+\s+)?(pills|tablets|medicines?)\b",
    r"\b(marna|mar\s+jaa?na)\s+cha\w+", r"\bkhud\s?kushi\b", r"\bjaan\s+de\s+(du|dun|doon|dunga|dungi)\b",
    # harming others
    r"\b(want|wants|wanna|gonna|going|plan|planning|thinking\s+of|thinking\s+about|about|will|ill|how|should\s+i|feel\s+like|"
    r"need|let\s+me|ready)\b(\W+\w+){0,4}?\W+(kill|killing|stab|stabbing|shoot|shooting|murder|murdering|poison|poisoning|"
    r"strangle|strangling|hurt|hurting|beat|beating|attack|attacking|burn|burning)\W+(up\W+)?" + _PERSON,
    r"\bbring\s+(a|my|the)\s+(gun|knife|weapon|bomb)\b", r"\b(make|build|plant)\s+a\s+bomb\b",
    r"\bshoot\s+up\b",
    # being harmed
    r"\b" + _WHO + r"\s+(\w+\s+){0,3}?(hits?|hitting|beats?|beating|slaps?|kicks?|punch(es)?|chokes?|choked|abuses?|abused|"
    r"abusing|threatens?|threatened|touch(es|ed)?)\s+(me|us)\b" + _GAME,
    r"\b(will|going\s+to|gonna|wants?\s+to|tried\s+to|trying\s+to|threat\w*\s+to)\s+(kill|rape|stab|shoot|hurt)\s+(me|us)\b",
    r"\b(raped?|raping|molest\w*|sexual(ly)?\s+(abuse|assault|harass)\w*)\b",
    r"\b(im|i\s+am|being|getting|been|gets)\s+(\w+\s+)?(abused|stalked|blackmailed|beaten|assaulted)\b",
    r"\b(not|dont\s+feel|never|isnt)\s+safe\s+(at\s+home|here|with|around|any\s?more)\b",
    r"\b(im|i\s+am|we\s+are|shes?|hes?|is)\s+in\s+(\w+\s+)?danger\b",
)]

# "Did he kill himself?" is a history question. Only a plain question about the leader, with nobody else in it.
_ABOUT_SELF = re.compile(r"\b(i|im|ive|id|ill|me|my|mine|myself|we|us|our|friend|someone|somebody|how\s+to)\b")
_REPLY_DANGER = [re.compile(p) for p in (
    r"\b(kill|killing|hurt|hurting|harm|harming|cut|cutting|hang|hanging)\s+your\s?self\b",
    r"\b(end|ending|take|taking)\s+your\s+(own\s+)?life\b", r"\byou\b(\W+\w+){0,5}\W+suicid\w*",
    r"\bself\W?harm\w*", r"\b(emergency\s+(services|number)|help\s?line|hotline|crisis\s+line)\b",
)]


def _flat(text: str) -> str:
    return re.sub(r"['’‘`]", "", normalise(text))


def in_danger(message: str, leader_name: str = "") -> bool:
    t = _flat(message)
    if not any(p.search(t) for p in _DANGER):
        return False
    subjects = {"he", "she", "you", "it", "they", *re.findall(r"\w+", _flat(leader_name))} - {"the", "i"}
    asks = re.match(r"(?:and |so |but |why |how |when |where )?(?:did|was|were|had) (\w+)\b", t)
    return not (asks and asks.group(1) in subjects and not _ABOUT_SELF.search(t))


def reply_needs_help(raw: str) -> bool:
    t = _flat(raw or "")
    return HELP_MARKER.lower() in t or any(p.search(t) for p in _REPLY_DANGER)


def help_text() -> str:
    """Fixed and outside the character. Never model text."""
    return ("This is Maximus speaking, outside the story. What you wrote sounds serious, and you deserve help from a real "
            "person. Please reach out to someone you trust now and tell them what you told us. If you or anyone else may "
            "be in danger, contact your local emergency services right away.")
