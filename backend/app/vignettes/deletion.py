"""Deleting a vignette with everything that hangs on it: an operator command
(`python -m app.cli delete-vignette CODE`), not an API action.

It is for a vignette that should never have existed (a test or demo text), so it refuses one whose
knowledge is in the knowledge base: that is withdrawn first, through the knowledge screen, so that
retrieval, the BM25 weights and the agreement counts are updated the usual way. The audit trail
keeps what happened before (it holds no text) and gains one `vignette_deleted` event.
"""

from dataclasses import dataclass
from uuid import UUID

from sqlalchemy import delete, func, select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.assignments.models import Assignment, Submission
from app.audit.service import record_event
from app.core.errors import DomainError, not_found
from app.jobs.models import Job
from app.knowledge.ingest import BM25_LOCK
from app.knowledge.models import KnowledgeUnit, UnitStatus
from app.reviews.models import AnswerComment, AnswerDecision, AnswerVote, ReviewParticipant
from app.vignettes.models import Vignette


@dataclass
class Deleted:
    code: str
    assignments: int


async def delete_vignette(db: AsyncSession, code: str, actor_id: UUID | None = None) -> Deleted:
    """Deletes the vignette `code` and its assignments, in the caller's
    transaction. Refuses while any of its knowledge is in the knowledge base."""
    vignette = await db.scalar(select(Vignette).where(Vignette.code == code).with_for_update())
    if vignette is None:
        raise not_found("Vignette")
    # Ingestion and removal hold this lock: nothing reaches `chips` while we check it is empty.
    await db.execute(text("SELECT pg_advisory_xact_lock(:k)"), {"k": BM25_LOCK})

    assignment_ids = list(
        await db.scalars(select(Assignment.id).where(Assignment.vignette_id == vignette.id))
    )
    ingested = await db.scalar(
        select(func.count())
        .select_from(KnowledgeUnit)
        .where(
            KnowledgeUnit.assignment_id.in_(assignment_ids),
            KnowledgeUnit.status == UnitStatus.INGESTED,
        )
    )
    in_chips = await db.scalar(
        text("SELECT count(*) FROM chips.highlights WHERE vignette_id = :code"), {"code": code}
    )
    if ingested or in_chips:
        raise DomainError(
            "vignette_has_knowledge",
            f"{code} has knowledge in the knowledge base. Withdraw it first.",
            details={"ingested_units": ingested, "chips_highlights": in_chips},
        )

    # Children first; drafts, findings and proofread rounds (with their revisions) cascade.
    for model in (AnswerComment, AnswerVote, AnswerDecision, ReviewParticipant, Job):
        await db.execute(delete(model).where(model.assignment_id.in_(assignment_ids)))
    await db.execute(delete(KnowledgeUnit).where(KnowledgeUnit.assignment_id.in_(assignment_ids)))
    await db.execute(delete(Submission).where(Submission.assignment_id.in_(assignment_ids)))
    await db.execute(delete(Assignment).where(Assignment.id.in_(assignment_ids)))
    # What ingestion may have left for the code without any highlight: the text and stale groups.
    for table in ("fragment_groups", "cue_keys"):
        await db.execute(
            text(f"DELETE FROM chips.{table} WHERE vignette_id = :code"), {"code": code}
        )
    await db.execute(text("DELETE FROM chips.vignettes WHERE id = :code"), {"code": code})
    await db.delete(vignette)

    record_event(
        db,
        actor_id=actor_id,
        entity_type="vignette",
        entity_id=vignette.id,
        action="vignette_deleted",
        meta={"code": code, "assignments": len(assignment_ids)},
    )
    return Deleted(code=code, assignments=len(assignment_ids))
