"""GET /v1/leaders, /v1/leaders/{id}, /v1/meanwhile, and the data behind them (docs/LEADERS_CONTRACT.md)."""
import json

import pytest

from app.services.leaders import DATA

TITLES = {p.stem: len(json.loads(p.read_text("utf-8"))["lessons"]) for p in (DATA / "titles").glob("*.json")}


def lesson_refs(node):
    if isinstance(node, dict):
        if isinstance(node.get("lesson"), dict):
            yield node["lesson"]
        for v in node.values():
            yield from lesson_refs(v)
    elif isinstance(node, list):
        for v in node:
            yield from lesson_refs(v)


def test_index(client):
    r = client.get("/v1/leaders")
    assert r.status_code == 200 and r.headers["etag"]
    body = r.json()
    leaders = {l["id"]: l for l in body["leaders"]}
    assert len(leaders) == 12
    assert leaders["napoleon"]["ready"] and leaders["napoleon"]["chapter_count"] == 5
    assert leaders["guru-gobind-singh-ji"]["voice"] == "max"
    for p in body["problems"]:
        assert all(leaders[m["leader_id"]]["ready"] for m in p["matches"])
    for p in body["pairs"]:
        assert {p["a"], p["b"]} <= set(leaders)
    assert client.get("/v1/leaders", headers={"If-None-Match": r.headers["etag"]}).status_code == 304


def test_one_leader(client):
    r = client.get("/v1/leaders/napoleon")
    assert r.status_code == 200
    assert [c["id"] for c in r.json()["chapters"]] == ["who", "rise", "keep", "overcome", "yours"]


@pytest.mark.parametrize("bad", ["nobody", "_index", "..%2F_index"])
def test_unknown_leader(client, bad):
    assert client.get(f"/v1/leaders/{bad}").status_code == 404


def test_meanwhile(client):
    r = client.get("/v1/meanwhile")
    assert r.status_code == 200
    years = [y["year"] for y in r.json()["years"]]
    assert years == sorted(set(years))


def test_every_line_points_at_a_real_lesson(client):
    docs = [json.loads(p.read_text("utf-8")) for p in (DATA / "leaders").glob("*.json")]
    docs.append(client.get("/v1/meanwhile").json())
    for ref in lesson_refs(docs):
        assert 1 <= ref["index"] <= TITLES[ref["title_id"]], ref
