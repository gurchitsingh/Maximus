"""Fixes from docs/SECURITY_AUDIT_2.md (M5, M6, L13, L14, L15, L16). Addresses are RFC 2606 / RFC 3849 / RFC 5737."""
import pytest

from app.config import settings
from app.services.auth import limits
from tests.auth_helpers import PASSWORD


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
