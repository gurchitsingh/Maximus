"""POST /v1/leaders/{id}/chat (docs/LEADERS_CONTRACT.md 3). Its history is under /v1/me/chat/leader-<id> (routers/chat.py)."""
from fastapi import APIRouter, Depends, Request
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool

from app.db import get_db
from app.models import User
from app.routers.chat import NO_STORE, get_providers
from app.services.auth.deps import client_ip, current_user
from app.services.chat.providers import Provider
from app.services.chat.service import MAX_BODY_BYTES
from app.services.leader_chat import service

router = APIRouter()


@router.post("/leaders/{leader_id}/chat")
async def chat(leader_id: str, request: Request, user: User = Depends(current_user), db: Session = Depends(get_db),
               providers: list[Provider] = Depends(get_providers)):
    declared = request.headers.get("content-length")
    if declared and declared.isdigit() and int(declared) > MAX_BODY_BYTES:
        raw = b"x" * (MAX_BODY_BYTES + 1)  # refuse without reading a large body
    else:
        raw = await request.body()
    reply = await run_in_threadpool(service.handle, db, leader_id, raw, client_ip(request), providers, user.id)
    return JSONResponse(reply, headers=NO_STORE)
