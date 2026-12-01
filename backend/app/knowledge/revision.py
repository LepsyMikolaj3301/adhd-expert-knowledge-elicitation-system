"""Revising knowledge already in the knowledge base.

The admin sends ingested answers back to their author with a comment on what to change (`revise`).
The new round takes the whole path again: the author's check, the colleagues' review, the admin's
decision per answer, cutting into units, ingestion. Until the new round is ingested, the knowledge
base keeps the earlier one, so retrieval never sees the expert's knowledge missing or twice. When
it is, `supersede` marks the earlier units `superseded`, each pointing at its counterpart in the
new round. A revision that ends with nothing approved, or that the admin drops, is discarded: the
assignment is `ingested` again, with the earlier round still in the knowledge base.
"""

from collections import Counter
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.assignments.models import Assignment
from app.assignments.state_machine import check_transition, transition
from app.assignments.states import Action, Actor
from app.audit.service import record_event
from app.core.errors import DomainError, invalid
from app.knowledge.models import KnowledgeUnit, UnitStatus
from app.knowledge.schemas import RevisionComment
from app.proofread import service as proofread
from app.users.models import User


async def revise(
    db: AsyncSession,
    assignment: Assignment,
    actor: Actor,
    viewer: User,
    comments: list[RevisionComment],
) -> None:
    """Opens a new round for the author, from the round in the knowledge base."""
    check_transition(assignment.state, Action.REVISE, actor)
    source = assignment.ingested_round or assignment.review_round
    answered = {row.question_id for row in await proofread.revisions(db, assignment.id, source)}
    feedback = [
        {"question_id": c.question_id, "comment": c.comment.strip()}
        for c in comments
        if c.comment.strip()
    ]
    if not feedback:
        raise invalid("comment_required", "Say what should change in at least one answer.")
    if unknown := sorted({f["question_id"] for f in feedback} - answered):
        raise invalid(
            "unknown_question",
            "These answers aren't in the knowledge base.",
            {"question_ids": unknown},
        )
    assignment.ingested_round = source
    assignment.review_round += 1
    await transition(
        db,
        assignment,
        Action.REVISE,
        actor,
        viewer.id,
        {"review_round": assignment.review_round, "ingested_round": source},
    )
    await proofread.open_next_round(db, assignment, feedback, source_round=source)


async def discard(
    db: AsyncSession,
    assignment: Assignment,
    actor: Actor,
    actor_id: UUID | None,
    meta: dict | None = None,
) -> None:
    """Ends a revision without ingesting it: the earlier round stays in the knowledge base."""
    if not assignment.in_revision:
        raise DomainError(
            "not_in_revision",
            "The assignment isn't being revised.",
            details={"state": assignment.state.value},
        )
    await transition(
        db,
        assignment,
        Action.DISCARD_REVISION,
        actor,
        actor_id,
        {**(meta or {}), "review_round": assignment.review_round},
    )


async def cancel(db: AsyncSession, assignment: Assignment, actor: Actor, viewer: User) -> None:
    """Cancelling a revision only discards it: the assignment's knowledge is in the base."""
    if assignment.in_revision:
        await discard(db, assignment, actor, viewer.id, {"cancelled": True})
    else:
        await transition(db, assignment, Action.CANCEL, actor, viewer.id)


async def supersede(db: AsyncSession, assignment: Assignment) -> None:
    """After the round `assignment.review_round` went into the knowledge base: the units of the
    earlier one leave it. Called in the ingestion's transaction, after `ingest.write`."""
    previous = assignment.ingested_round
    assignment.ingested_round = assignment.review_round
    if previous is None or previous == assignment.review_round:
        return
    units = list(
        await db.scalars(
            select(KnowledgeUnit).where(
                KnowledgeUnit.assignment_id == assignment.id,
                KnowledgeUnit.review_round.in_([previous, assignment.review_round]),
                KnowledgeUnit.status == UnitStatus.INGESTED,
            )
        )
    )
    new = {u.highlight_id: u for u in units if u.review_round == assignment.review_round}
    old = [u for u in units if u.review_round == previous]
    counts: Counter[str] = Counter()
    for unit in old:
        match = new.get(unit.highlight_id)  # None is the case unit's key
        unit.status = UnitStatus.SUPERSEDED
        unit.superseded_by = match.id if match else None
        if match is None:
            counts["dropped"] += 1
        elif match.content_hash == unit.content_hash:
            counts["unchanged"] += 1
        else:
            counts["replaced"] += 1
    counts["added"] = len(set(new) - {u.highlight_id for u in old})
    record_event(
        db,
        actor_id=None,
        entity_type="assignment",
        entity_id=assignment.id,
        action="knowledge_revised",
        meta={
            "review_round": assignment.review_round,
            "previous_round": previous,
            **{k: counts[k] for k in ("unchanged", "replaced", "dropped", "added")},
        },
    )
