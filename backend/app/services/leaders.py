"""Learn from a Leader and Meanwhile in the world: read-only JSON files under backend/data (docs/LEADERS_CONTRACT.md).
A leader is ready when its own file exists."""
import json
from functools import lru_cache
from pathlib import Path

from app.config import BACKEND_DIR

DATA = BACKEND_DIR / "data"


@lru_cache(maxsize=64)
def _load(path: Path, _mtime: int) -> dict:
    return json.loads(path.read_text("utf-8"))


def _read(path: Path) -> dict:
    return _load(path, path.stat().st_mtime_ns)


def _names() -> list[dict]:
    return _read(DATA / "leaders" / "_index.json")["leaders"]


def leader(leader_id: str) -> dict | None:
    """One leader's chapters, or None when the id is unknown or not ready. Only known ids ever reach a path."""
    entry = next((l for l in _names() if l["id"] == leader_id), None)
    path = DATA / "leaders" / f"{leader_id}.json"
    if entry is None or not path.is_file():
        return None
    return {**entry, **_read(path)}


def index() -> dict:
    out = []
    for l in _names():
        full = leader(l["id"])
        out.append({**l, "ready": full is not None, "hook": full["hook"] if full else "",
                    "chapter_count": len(full["chapters"]) if full else 0})
    return {"leaders": out, **_read(DATA / "leaders" / "_problems.json"), **_read(DATA / "leaders" / "_pairs.json")}


def meanwhile() -> dict:
    return _read(DATA / "meanwhile.json")
