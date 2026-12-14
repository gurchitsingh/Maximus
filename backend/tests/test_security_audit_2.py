"""Fixes from docs/SECURITY_AUDIT_2.md (M5, M6, L13, L14, L15, L16). Addresses are RFC 2606 / RFC 3849 / RFC 5737."""
from datetime import timedelta

import pytest

from app.config import settings
from app.services.auth import limits, tokens
from tests.auth_helpers import PASSWORD, bearer, signup
from tests.test_chat import chat  # noqa: F401 (the chat fixture, used through chat_h)


def err(r, status, code):
    assert r.status_code == status, r.text
    assert r.json()["error"]["code"] == code, r.text
    return r.json()["error"]


@pytest.fixture
def hops(monkeypatch):
    """Render-shaped proxy chain: the client IP is the last X-Forwarded-For entry."""
    monkeypatch.setattr(settings, "trusted_proxy_hops", 1)


def ip(addr: str) -> dict:
    return {"X-Forwarded-For": addr}


@pytest.fixture
def at(monkeypatch):
    """Freeze the server clock; at(seconds) moves it forward from the frozen start."""
    base = tokens.utcnow()
    shift = {"s": 0}
    monkeypatch.setattr(tokens, "utcnow", lambda: base + timedelta(seconds=shift["s"]))

    def move(seconds):
        shift["s"] = seconds
    return move


@pytest.fixture
def no_ip_limit(monkeypatch):
    monkeypatch.setattr(limits.auth_ip, "limit", 10_000)


def signup_from(client, email, addr):
    r = client.post("/v1/auth/signup", json={"email": email, "password": PASSWORD}, headers=ip(addr))
    assert r.status_code == 201, r.text
    return r.json()


# ---------- M5: one client cannot use up the global mail budget ----------

def test_m5_one_ip_cannot_drain_the_daily_mail_budget(client, outbox, monkeypatch, hops):
    """The audit's run: 16 accounts, 3 deletion-form and 2 forgot-password requests each, all from one IP, with the
    real budget (80) and per-address cap (5). The per-minute limits are lifted: the attack spreads over minutes."""
    monkeypatch.setattr(limits.auth_ip, "limit", 10_000)
    monkeypatch.setattr(limits.web_form_ip, "limit", 10_000)
    assert limits.mail_budget.limit == 80 and limits.mail_email_daily.limit == 5
    for i in range(16):
        signup_from(client, f"user{i}@example.com", f"198.51.100.{i}")
    signup_from(client, "victim@example.org", "198.51.100.200")
    attacker = ip("203.0.113.66")
    for i in range(16):
        for _ in range(3):
            client.post("/account/delete/request", data={"email": f"user{i}@example.com"}, headers=attacker)
        for _ in range(2):
            client.post("/v1/auth/forgot-password", json={"email": f"user{i}@example.com"}, headers=attacker)
    assert len(outbox.mails) == 10  # MAIL_IP_DAILY
    e = err(client.post("/v1/auth/forgot-password", json={"email": "user0@example.com"}, headers=attacker),
            429, "rate_limited")
    assert e["details"] == {"scope": "ip"}
    r = client.post("/account/delete/request", data={"email": "user15@example.com"}, headers=attacker)
    assert r.status_code == 429 and "Too many requests" in r.text
    # a real user on another IP still gets the mail
    assert client.post("/v1/auth/forgot-password", json={"email": "victim@example.org"},
                       headers=ip("198.51.100.201")).status_code == 202
    assert outbox.last("reset").to == "victim@example.org"


# ---------- M6: per-IP limits key IPv6 clients on their /64 ----------

def test_m6_addresses_in_one_ipv6_64_share_the_signup_count(client, monkeypatch, hops):
    monkeypatch.setattr(limits.auth_ip, "limit", 10_000)
    for i in range(1, 6):
        signup_from(client, f"v6user{i}@example.com", f"2001:db8:1:2::{i}")
    e = err(client.post("/v1/auth/signup", json={"email": "v6user6@example.com", "password": PASSWORD},
                        headers=ip("2001:db8:1:2:ffff:ffff:ffff:ffff")), 429, "rate_limited")
    assert e["details"] == {"scope": "ip"}
    signup_from(client, "other64@example.com", "2001:db8:1:3::1")  # the next /64 is another client


def test_m6_the_auth_limit_is_per_64_too(client, hops):
    for i in range(10):
        r = client.post("/v1/auth/signin", json={"email": f"spray{i}@example.com", "password": PASSWORD},
                        headers=ip(f"198.51.100.1, 2001:db8:aa:bb:{i:x}::1"))
        assert r.status_code == 401, r.text
    err(client.post("/v1/auth/signin", json={"email": "spray10@example.com", "password": PASSWORD},
                    headers=ip("2001:db8:aa:bb:cafe::99")), 429, "rate_limited")


@pytest.mark.parametrize("entry, key", [
    ("2001:db8:1:2:3:4:5:6", "2001:db8:1:2::/64"),
    ("2001:DB8:1:2::1", "2001:db8:1:2::/64"),
    ("fe80::1%eth0", "fe80::/64"),
    ("::ffff:203.0.113.9", "203.0.113.9"),  # IPv4-mapped: the IPv4 client, not a /64
    ("203.0.113.9", "203.0.113.9"),
    ("not-an-ip", "192.0.2.10"),            # unparsable: the TCP peer
    ("", "192.0.2.10"),
])
def test_m6_client_ip_normalises_the_chosen_entry(monkeypatch, entry, key):
    from starlette.requests import Request

    from app.services.auth.deps import client_ip
    monkeypatch.setattr(settings, "trusted_proxy_hops", 1)
    scope = {"type": "http", "headers": [(b"x-forwarded-for", entry.encode())], "client": ("192.0.2.10", 5000)}
    assert client_ip(Request(scope)) == key


def test_m6_an_ipv6_peer_is_grouped_without_proxy_hops(monkeypatch):
    from starlette.requests import Request

    from app.services.auth.deps import client_ip
    monkeypatch.setattr(settings, "trusted_proxy_hops", 0)
    scope = {"type": "http", "headers": [], "client": ("2001:db8:5:6::7", 5000)}
    assert client_ip(Request(scope)) == "2001:db8:5:6::/64"


# ---------- L13: replaying a revoked refresh token cannot sign the owner out again and again ----------

def refresh(client, d):
    return client.post("/v1/auth/refresh", json={"refresh_token": d["refresh_token"]})


def test_l13_pre_registrant_replay_after_a_google_link_leaves_the_owner_signed_in(client, google, at, no_ip_limit):
    attacker = signup(client)  # D48: anyone can sign up with someone else's address
    at(60)
    victim = client.post("/v1/auth/google", json={"id_token": google.token(hd="example.com")}).json()
    for minute in range(2, 5):
        at(60 * minute)
        err(refresh(client, attacker), 401, "token_reused")
    assert client.get("/v1/me", headers=bearer(victim)).status_code == 200
    assert refresh(client, victim).status_code == 200


def test_l13_replay_after_a_password_reset_leaves_the_new_session(client, outbox, at, no_ip_limit):
    stolen = signup(client)
    client.post("/v1/auth/forgot-password", json={"email": "ada@example.com"})
    at(30)
    client.post("/v1/auth/reset-password", json={"token": outbox.token("reset"), "new_password": "a new long password"})
    owner = client.post("/v1/auth/signin", json={"email": "ada@example.com", "password": "a new long password"}).json()
    at(90)
    err(refresh(client, stolen), 401, "token_reused")
    assert client.get("/v1/me", headers=bearer(owner)).status_code == 200
    assert refresh(client, owner).status_code == 200


def test_l13_replay_of_a_signed_out_token_ends_no_other_session(client, at, no_ip_limit):
    phone = signup(client)
    tablet = client.post("/v1/auth/signin", json={"email": "ada@example.com", "password": PASSWORD}).json()
    assert client.post("/v1/auth/signout", json={"refresh_token": phone["refresh_token"]}).status_code == 204
    at(30)
    err(refresh(client, phone), 401, "token_reused")
    assert client.get("/v1/me", headers=bearer(tablet)).status_code == 200
    assert refresh(client, tablet).status_code == 200


def test_l13_theft_still_ends_the_stolen_chain_and_its_access_tokens(client, at, no_ip_limit):
    phone = signup(client)
    tablet = client.post("/v1/auth/signin", json={"email": "ada@example.com", "password": PASSWORD}).json()
    at(10)
    thief = refresh(client, phone).json()  # the thief rotated the phone's token first
    at(20)
    err(refresh(client, phone), 401, "token_reused")  # the phone presents its (now revoked) token
    err(refresh(client, thief), 401, "token_reused")   # the thief's live chain is dead
    err(client.get("/v1/me", headers=bearer(thief)), 401, "unauthorized")
    # another device's chain survives: its access token is refused once, its refresh token still works
    err(client.get("/v1/me", headers=bearer(tablet)), 401, "unauthorized")
    again = refresh(client, tablet)
    assert again.status_code == 200, again.text
    assert client.get("/v1/me", headers=bearer(again.json())).status_code == 200


# ---------- L14: DELETE /v1/me is no side door around the sign-in failure limits ----------

def delete_me(client, d, password, addr="203.0.113.70"):
    return client.request("DELETE", "/v1/me", json={"password": password}, headers={**bearer(d), **ip(addr)})


def test_l14_sixth_wrong_delete_password_from_one_ip_is_429(client, seeded, hops, no_ip_limit):
    d = signup(client)
    for _ in range(5):
        err(delete_me(client, d, "wrong guess 123"), 401, "invalid_credentials")
    e = err(delete_me(client, d, PASSWORD), 429, "rate_limited")  # even the right password waits
    assert e["details"] == {"scope": "account"}
    assert client.get("/v1/me", headers=bearer(d)).status_code == 200  # nothing deleted
    # the failures are the sign-in ones: that IP is locked out of password sign-in too
    err(client.post("/v1/auth/signin", json={"email": "ada@example.com", "password": PASSWORD},
                    headers=ip("203.0.113.70")), 429, "rate_limited")


def test_l14_delete_failures_count_toward_the_per_email_cap(client, monkeypatch, hops, no_ip_limit):
    monkeypatch.setattr(limits.signin_email_failures, "limit", 3)
    d = signup(client)
    for i in range(3):
        err(delete_me(client, d, "wrong guess 123", addr=f"198.51.100.{i}"), 401, "invalid_credentials")
    err(delete_me(client, d, "wrong guess 123", addr="198.51.100.9"), 429, "rate_limited")


def test_l14_right_password_still_deletes_after_a_few_mistakes(client, hops, no_ip_limit):
    d = signup(client)
    for _ in range(4):
        err(delete_me(client, d, "wrong guess 123"), 401, "invalid_credentials")
    assert delete_me(client, d, PASSWORD).status_code == 204


# ---------- L15: deleting an account does not give back the day's global chat count ----------

@pytest.fixture
def chat_h(request):
    """test_chat's harness (a signed-in account, fake providers, a frozen chat clock)."""
    return request.getfixturevalue("chat")


def test_l15_deleting_the_account_keeps_the_global_count(chat_h, seeded):
    from app.services.chat import usage
    for _ in range(3):
        assert chat_h.post(install_id=None).status_code == 200
    assert chat_h.client.request("DELETE", "/v1/me", json={"password": PASSWORD},
                                 headers=chat_h.headers).status_code == 204
    with seeded() as db:
        assert usage.used_today_all(db, chat_h.now) == 3


def test_l15_delete_and_sign_up_again_cannot_skip_the_global_cap(chat_h, monkeypatch, no_ip_limit):
    monkeypatch.setattr(settings, "chat_global_daily_cap", 3)
    for _ in range(3):
        assert chat_h.post(install_id=None).status_code == 200
    assert chat_h.client.request("DELETE", "/v1/me", json={"password": PASSWORD},
                                 headers=chat_h.headers).status_code == 204
    again = bearer(signup(chat_h.client, email="again@example.com"))
    e = err(chat_h.post(install_id=None, headers=again), 503, "chat_resting")
    assert e["details"] == {"reason": "global_cap"}


def test_l15_migration_0005_creates_only_chat_usage_global(tmp_path):
    from alembic import command
    from alembic.config import Config
    from sqlalchemy import create_engine, inspect

    from app.config import BACKEND_DIR
    url = f"sqlite:///{(tmp_path / 'm.db').as_posix()}"
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.set_main_option("script_location", str(BACKEND_DIR / "alembic"))
    cfg.set_main_option("sqlalchemy.url", url)
    command.upgrade(cfg, "0004")
    before = set(inspect(create_engine(url)).get_table_names())
    command.upgrade(cfg, "0005")
    insp = inspect(create_engine(url))
    assert set(insp.get_table_names()) - before == {"chat_usage_global"}
    assert insp.get_pk_constraint("chat_usage_global")["constrained_columns"] == ["day"]
    command.downgrade(cfg, "0004")
    assert set(inspect(create_engine(url)).get_table_names()) == before


# ---------- L16: /v1/on-this-day holds no DB connection across Wikipedia, and failures are remembered ----------

from app.services import otd  # noqa: E402
from tests.test_api import WIKI  # noqa: E402


@pytest.mark.parametrize("date", ["02-30", "02-31", "04-31", "06-31", "09-31", "11-31"])
def test_l16_impossible_dates_are_422_without_a_fetch(client, monkeypatch, date):
    calls = []
    monkeypatch.setattr(otd, "fetch_wikipedia", lambda d: calls.append(d) or WIKI)
    r = client.get("/v1/on-this-day", params={"date": date})
    err(r, 422, "validation_error")
    assert calls == []


def test_l16_leap_day_is_a_real_date(client, monkeypatch):
    monkeypatch.setattr(otd, "fetch_wikipedia", lambda d: WIKI)
    assert client.get("/v1/on-this-day", params={"date": "02-29"}).status_code == 200


def test_l16_no_connection_is_held_during_the_wikipedia_call(client, monkeypatch, seeded):
    pool = seeded.kw["bind"].pool
    seen = []

    def fetch(d):
        seen.append(pool.checkedout())
        return WIKI
    monkeypatch.setattr(otd, "fetch_wikipedia", fetch)
    assert client.get("/v1/on-this-day", params={"date": "11-21"}).status_code == 200
    assert seen == [0]


def test_l16_a_failed_fetch_is_remembered_for_a_few_minutes(client, monkeypatch):
    calls = []

    def boom(d):
        calls.append(d)
        raise RuntimeError("wikipedia down")
    monkeypatch.setattr(otd, "fetch_wikipedia", boom)
    for _ in range(3):
        err(client.get("/v1/on-this-day", params={"date": "03-05"}), 503, "upstream_unavailable")
    assert calls == ["03-05"]
    clock = otd.time.monotonic() + otd.FAILED_FOR_S + 1
    monkeypatch.setattr(otd.time, "monotonic", lambda: clock)
    err(client.get("/v1/on-this-day", params={"date": "03-05"}), 503, "upstream_unavailable")
    assert calls == ["03-05", "03-05"]  # tried again once the window is over


# ---------- L18: sign-out ends the whole chain, even when a refresh rotated the token first ----------

def test_l18_signout_with_a_rotated_token_revokes_its_successor(client, at, no_ip_limit):
    phone = signup(client)
    tablet = client.post("/v1/auth/signin", json={"email": "ada@example.com", "password": PASSWORD}).json()
    at(10)
    successor = refresh(client, phone).json()  # the refresh won the race: phone's token is rotated
    at(20)
    assert client.post("/v1/auth/signout", json={"refresh_token": phone["refresh_token"]}).status_code == 204
    err(refresh(client, successor), 401, "token_reused")  # the successor died with its chain
    assert refresh(client, tablet).status_code == 200      # another session is untouched
