"""GET /v1/leaders, /v1/leaders/{id} and /v1/meanwhile (docs/LEADERS_CONTRACT.md)."""
from fastapi import APIRouter, Request

from app.errors import ApiError
from app.services import leaders as data
from app.services.etag import etag_response

router = APIRouter()


@router.get("/leaders")
def leaders(request: Request):
    return etag_response(request, data.index())


@router.get("/leaders/{leader_id}")
def leader(leader_id: str, request: Request):
    found = data.leader(leader_id)
    if found is None:
        raise ApiError(404, "leader_not_found", "No such leader.", details={"leader_id": leader_id[:100]})
    return etag_response(request, found)


@router.get("/meanwhile")
def meanwhile(request: Request):
    return etag_response(request, data.meanwhile())
