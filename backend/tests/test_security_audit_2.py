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
