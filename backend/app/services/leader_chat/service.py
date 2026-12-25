"""POST /v1/leaders/{id}/chat (docs/LEADERS_CONTRACT.md 3). The topic chat's pipeline (services/chat/service.py) with a
leader's life instead of a title: same body, limiters, counters, providers and stored history, so the two chats share
one allowance. Never logged: message text, replies, install ids, keys.
"""
import logging
import re
import time
import uuid

from sqlalchemy.orm import Session

from app.config import settings
from app.errors import ApiError
from app.services import leaders, store
from app.services.chat import history, usage
from app.services.chat.guard import looks_like_injection, normalise
from app.services.chat.prompt import CANARY, build_turns
from app.services.chat.providers import Provider, ProviderError
from app.services.chat.service import (PROVIDERS_DOWN_RETRY_S, account_limiter, install_limiter, ip_daily, ip_limiter,
                                       parse_body)
from app.services.leader_chat.guard import check_reply
from app.services.leader_chat.prompt import build_context, is_max, lesson_keys, system_prompt
from app.services.leader_chat.safety import help_text, in_danger, reply_needs_help

log = logging.getLogger("maximus.leader_chat")
_ASKS_IF_AI = re.compile(r"\b(are|r) (you|u) (really |actually |just |even )?(an? |the )?(real|ai|bot|robot|human|chatbot|chatgpt|"
                         r"computer|machine|program|person|actual)\b|\b(am i|is this) (talking|chatting|speaking|an ai|a bot|real)\b")


def history_id(leader_id: str) -> str:
    return f"leader-{leader_id}"


def refusal_text(leader: dict) -> str:
    """Fixed, server-built wording. Never model text."""
    source = f"the life of {leader['name']}" if is_max(leader) else "my own life"
    return f"I can only answer from {source}. Tell me more: is this about people, about work, or about a loss?"


def ai_text(leader: dict) -> str:
    """An honest answer to "are you real?", outside the character."""
    return f"This is an AI, based on the real life of {leader['name']}. It is not a real person. What is on your mind?"


def _lessons(db: Session, leader: dict) -> dict[tuple[str, int], dict]:
    keys = lesson_keys(leader)
    out = {}
    for title_id in dict.fromkeys(t for t, _ in keys):
        title = store.get_title(db, title_id)  # None when the title is not served: its lessons stay out
        for lesson in title["lessons"] if title else ():
            if (title_id, lesson["index"]) in keys:
                out[(title_id, lesson["index"])] = lesson
    return out


def handle(db: Session, leader_id: str, raw_body: bytes, client_ip: str, providers: list[Provider],
           user_id: uuid.UUID) -> dict:
    started = time.monotonic()
    req = parse_body(raw_body)
    leader = leaders.leader(leader_id)
    if leader is None:
        raise ApiError(404, "leader_not_found", "No such leader.", details={"leader_id": leader_id[:100]})
    # Burst limits, shared with the topic chat
    ihash = usage.install_hash(req.install_id) if req.install_id else None
    account_limiter.check(str(user_id))
    if ihash:
        install_limiter.check(ihash)
    ip_limiter.check(client_ip)
    danger = in_danger(req.message, leader["name"])

    # Daily caps
    now = usage.utcnow()
    if usage.purge_old(db, now):
        history.purge_expired(db, now)
        db.commit()
    account_cap, install_cap = settings.chat_account_daily_cap, settings.chat_daily_cap
    account_used = usage.used_by_account(db, user_id, now)
    install_used = usage.used_by_install(db, ihash, now) if ihash else 0
    try:
        ip_daily.ensure_open(client_ip)
        _check_caps(db, now, account_used, account_cap, install_used if ihash else None, install_cap)
    except ApiError:
        if not danger:
            raise
        # Someone in danger is never told to come back tomorrow. The text is fixed and costs no model call, so it is
        # answered past a daily cap too, but then not counted or stored: the cap still bounds what an account can write.
        log.info("leader chat reply leader=%s kind=help reason=over_cap", leader_id)
        return _reply("help", help_text(), [], 0, uuid.uuid4())

    kind, text, numbers, provider_used, reason = "out_of_scope", refusal_text(leader), (), None, ""
    if danger:
        kind, text, reason = "help", help_text(), "message"
    elif not req.message.strip() or looks_like_injection(req.message):
        reason = "prefilter"
    elif _ASKS_IF_AI.search(normalise(req.message)):
        text, reason = ai_text(leader), "asks_if_ai"
    else:
        context = build_context(leader, _lessons(db, leader), req.message, settings.chat_context_chars)
        system = system_prompt(leader, context, CANARY)
        turns = build_turns(history.recent(db, user_id, history_id(leader_id), now), req.message)
        db.commit()  # SECURITY_AUDIT L4: no pooled connection is held during the provider calls
        raw, provider_used = _ask(providers, system, turns, leader_id)
        if reply_needs_help(raw):
            kind, text, reason = "help", help_text(), "reply"
        else:
            checked = check_reply(raw, CANARY, len(leader["chapters"]), context, is_max(leader))
            if checked.ok:
                kind, text, numbers = "answer", checked.text, checked.lesson_numbers
            else:
                reason = checked.reason

    # Every 200 up to here counts, and both turns are stored (CONTRACTS 16)
    chapters = [leader["chapters"][n - 1]["id"] for n in numbers]
    usage.add_one(db, user_id, ihash, now)
    message_id = history.save_exchange(db, user_id, history_id(leader_id), req.message, kind, text,
                                       [{"chapter": c} for c in chapters], now)
    db.commit()
    ip_daily.add(client_ip)
    remaining = max(0, account_cap - account_used - 1)
    if ihash:
        remaining = min(remaining, max(0, install_cap - install_used - 1))
    log.info("leader chat reply leader=%s kind=%s reason=%s provider=%s ms=%d in_len=%d out_len=%d", leader_id, kind,
             reason or "-", provider_used or "-", (time.monotonic() - started) * 1000, len(req.message), len(text))
    return _reply(kind, text, chapters, remaining, message_id)


def _reply(kind: str, text: str, chapters: list[str], remaining: int, message_id: uuid.UUID) -> dict:
    return {"kind": kind, "text": text, "chapter_refs": chapters, "remaining_today": remaining,
            "message_id": str(message_id)}


def _check_caps(db: Session, now, account_used: int, account_cap: int, install_used: int | None, install_cap: int) -> None:
    retry = usage.seconds_to_midnight(now)
    if account_used >= account_cap:
        raise ApiError(429, "chat_daily_cap", "Daily chat limit reached for this account.", retry_after_s=retry,
                       details={"cap": account_cap})
    if install_used is not None and install_used >= install_cap:
        raise ApiError(429, "chat_daily_cap", "Daily chat limit reached for this install.", retry_after_s=retry,
                       details={"cap": install_cap})
    if usage.used_today_all(db, now) >= settings.chat_global_daily_cap:
        raise ApiError(503, "chat_resting", "The server-wide daily chat limit is reached.", retry_after_s=retry,
                       details={"reason": "global_cap"})


def _ask(providers: list[Provider], system: str, turns: list, leader_id: str) -> tuple[str, str]:
    for p in providers:
        try:
            return p.complete(system, turns), p.name
        except ProviderError as e:
            log.warning("chat provider failed provider=%s reason=%s", p.name, e.reason)
        except Exception:  # a provider bug must not become a 500 or skip the fallback
            log.exception("chat provider crashed provider=%s", p.name)
    log.warning("chat resting reason=providers_down leader=%s", leader_id)
    raise ApiError(503, "chat_resting", "All chat providers are unavailable.", retry_after_s=PROVIDERS_DOWN_RETRY_S,
                   details={"reason": "providers_down"})
