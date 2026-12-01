from uuid import UUID

from fastapi import APIRouter, status

from app.auth.dependencies import AdminUser
from app.core.db import DbSession
from app.vignettes import service
from app.vignettes.questions import QUESTIONS
from app.vignettes.schemas import (
    QuestionTemplate,
    VignetteAdminView,
    VignetteContent,
    VignetteUpdate,
)

router = APIRouter(tags=["vignettes"])


@router.get("/vignettes/questions")
async def list_questions(_: AdminUser) -> list[QuestionTemplate]:
    """The six questions every vignette asks. Q4 keeps its `{whatif}` placeholder."""
    return [QuestionTemplate(id=q.id, kind=q.kind, text=q.text) for q in QUESTIONS.values()]


@router.get("/vignettes")
async def list_vignettes(db: DbSession, _: AdminUser) -> list[VignetteAdminView]:
    return await service.list_vignettes(db)


@router.post("/vignettes", status_code=status.HTTP_201_CREATED)
async def create_vignette(
    body: VignetteContent, db: DbSession, admin: AdminUser
) -> VignetteAdminView:
    """A new draft. The server gives the code: the next free number, V001, V002, ..."""
    vignette = await service.create_vignette(db, body, admin)
    await db.commit()
    return VignetteAdminView.model_validate(vignette)


@router.get("/vignettes/{vignette_id}")
async def get_vignette(vignette_id: UUID, db: DbSession, _: AdminUser) -> VignetteAdminView:
    return VignetteAdminView.model_validate(await service.get_vignette(db, vignette_id))


@router.patch("/vignettes/{vignette_id}")
async def update_vignette(
    vignette_id: UUID, body: VignetteUpdate, db: DbSession, _: AdminUser
) -> VignetteAdminView:
    vignette = await service.update_vignette(db, vignette_id, body)
    await db.commit()
    return VignetteAdminView.model_validate(vignette)


@router.post("/vignettes/{vignette_id}/publish")
async def publish_vignette(vignette_id: UUID, db: DbSession, admin: AdminUser) -> VignetteAdminView:
    vignette = await service.publish_vignette(db, vignette_id, admin)
    await db.commit()
    return VignetteAdminView.model_validate(vignette)


@router.post("/vignettes/{vignette_id}/retire")
async def retire_vignette(vignette_id: UUID, db: DbSession, admin: AdminUser) -> VignetteAdminView:
    vignette = await service.retire_vignette(db, vignette_id, admin)
    await db.commit()
    return VignetteAdminView.model_validate(vignette)


@router.post("/vignettes/{vignette_id}/duplicate", status_code=status.HTTP_201_CREATED)
async def duplicate_vignette(
    vignette_id: UUID, db: DbSession, admin: AdminUser
) -> VignetteAdminView:
    """A new draft with this vignette's content and the next code: how a published text changes."""
    copy = await service.duplicate_vignette(db, vignette_id, admin)
    await db.commit()
    return VignetteAdminView.model_validate(copy)
