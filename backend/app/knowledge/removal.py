"""Taking ingested units out of the knowledge base: one unit, or everything an expert gave.

Retrieval reads the `chips` tables, so removing a unit deletes its rows there, in the same
transaction that marks it `removed`. The dense vectors of the other units don't depend on it, but
the BM25 weights are corpus-wide, so a `refit` job is queued for the worker
(app.jobs.handlers.refit).
"""

import json
from collections import defaultdict
from uuid import UUID

from sqlalchemy import select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.assignments.models import Assignment
from app.assignments.states import Actor, State
from app.audit.service import record_event
from app.core.errors import DomainError
from app.jobs.models import Job, JobKind, JobStatus
from app.knowledge import agreement, revision
from app.knowledge.findings import CASE
from app.knowledge.ingest import BM25_LOCK
from app.knowledge.models import KnowledgeUnit, UnitStatus
from app.vignettes.models import CHIPS_VIGNETTE_VERSION
from app.vignettes.service import get_vignette


async def enqueue_refit(db: AsyncSession) -> None:
    """Queues a refit unless one is already waiting. One that is running doesn't count: it may
    have read the corpus before this transaction commits."""
    waiting = await db.scalar(
        select(Job.id).where(Job.kind == JobKind.REFIT, Job.status == JobStatus.QUEUED).limit(1)
    )
    if waiting is None:
        db.add(Job(kind=JobKind.REFIT, assignment_id=None))


async def remove_units(db: AsyncSession, units: list[KnowledgeUnit], actor_id: UUID | None) -> int:
    """Removes ingested `units` from retrieval and marks them removed. Returns how many."""
    units = [u for u in units if u.status == UnitStatus.INGESTED]
    if not units:
        return 0
    # The same lock as ingestion: its write and refit never see half of a removal.
    await db.execute(text("SELECT pg_advisory_xact_lock(:k)"), {"k": BM25_LOCK})

    by_session: dict[str, list[KnowledgeUnit]] = defaultdict(list)
    for unit in units:
        by_session[str(unit.assignment_id)].append(unit)

    experts: set[str] = set()
    cases: set[tuple[str, int]] = set()
    for session_id, removed in by_session.items():
        assignment = await db.get(Assignment, removed[0].assignment_id)
        assert assignment is not None
        code = (await get_vignette(db, assignment.vignette_id)).code
        experts.add(str(assignment.expert_id))
        cases.add((code, CHIPS_VIGNETTE_VERSION))
        local_ids = {u.highlight_id or CASE for u in removed}
        await db.execute(
            text("DELETE FROM chips.finding_units WHERE id = ANY(:ids)"),
            {"ids": [f"{session_id}-{code}-{local}" for local in local_ids]},
        )
        left = await db.scalar(
            text("SELECT count(*) FROM chips.finding_units WHERE session_id = :sid"),
            {"sid": session_id},
        )
        if not left:
            await db.execute(
                text("DELETE FROM chips.elicitation_sessions WHERE id = :sid"), {"sid": session_id}
            )
        else:
            document = await db.scalar(
                text("SELECT document FROM chips.elicitation_sessions WHERE id = :sid"),
                {"sid": session_id},
            )
            if document is not None:
                document["units"] = [u for u in document["units"] if u["id"] not in local_ids]
                await db.execute(
                    text(
                        "UPDATE chips.elicitation_sessions SET document = CAST(:doc AS jsonb) "
                        "WHERE id = :sid"
                    ),
                    {"doc": json.dumps(document), "sid": session_id},
                )

    # What nothing points at any more, among what this touched only (other tiers live here too):
    # the patient's words no highlight cites, and experts with no session left.
    for code, version_number in cases:
        await db.execute(
            text(
                "DELETE FROM chips.cue_keys c WHERE c.vignette_id = :vid "
                "AND c.vignette_version = :ver "
                "AND NOT EXISTS (SELECT 1 FROM chips.highlights h WHERE h.cue_key_id = c.id) "
                "AND NOT EXISTS (SELECT 1 FROM chips.unit_cues u WHERE u.cue_key_id = c.id)"
            ),
            {"vid": code, "ver": version_number},
        )
    await db.execute(
        text(
            "DELETE FROM chips.experts e WHERE e.id = ANY(:ids) AND NOT EXISTS "
            "(SELECT 1 FROM chips.elicitation_sessions s WHERE s.expert_id = e.id)"
        ),
        {"ids": sorted(experts)},
    )

    # The counts of who agreed must not include an expert who was just withdrawn.
    for code, version_number in sorted(cases):
        await agreement.recompute(db, code, version_number)

    for unit in units:
        unit.status = UnitStatus.REMOVED
        record_event(
            db,
            actor_id=actor_id,
            entity_type="knowledge_unit",
            entity_id=unit.id,
            action="unit_removed",
            from_state=UnitStatus.INGESTED.value,
            to_state=UnitStatus.REMOVED.value,
            meta={"assignment_id": str(unit.assignment_id)},
        )
    await enqueue_refit(db)
    return len(units)


# Where a revision can be dropped: with the author or in review (state_machine.TRANSITIONS).
DISCARDABLE = frozenset({State.PROOFREAD_CHECK, State.PEER_REVIEW})


async def withdraw_expert(db: AsyncSession, expert_id: UUID, actor_id: UUID | None) -> int:
    """Takes everything `expert_id` gave out of the knowledge base, in every case. Returns how
    many units were removed. `actor_id` is None for an operator command."""
    # A revision under way would put the knowledge back: it is discarded first. Assignments are
    # locked before units, the order ingestion takes them in.
    revising = list(
        await db.scalars(
            select(Assignment)
            .where(
                Assignment.expert_id == expert_id,
                Assignment.ingested_round.is_not(None),
                Assignment.state != State.INGESTED,
            )
            .order_by(Assignment.id)
            .with_for_update()
        )
    )
    if busy := [a for a in revising if a.state not in DISCARDABLE]:
        raise DomainError(
            "revision_in_progress",
            "A revision of this expert's answers is being cut into units or ingested. "
            "Try again once it is done.",
            details={"assignments": [str(a.id) for a in busy]},
        )
    for assignment in revising:
        await revision.discard(db, assignment, Actor.ADMIN, actor_id, {"knowledge_withdrawn": True})
    units = list(
        await db.scalars(
            select(KnowledgeUnit)
            .join(Assignment, Assignment.id == KnowledgeUnit.assignment_id)
            .where(Assignment.expert_id == expert_id, KnowledgeUnit.status == UnitStatus.INGESTED)
            .order_by(KnowledgeUnit.assignment_id, KnowledgeUnit.ordinal)
            .with_for_update(of=KnowledgeUnit)
        )
    )
    removed = await remove_units(db, units, actor_id)
    if removed:
        record_event(
            db,
            actor_id=actor_id,
            entity_type="user",
            entity_id=expert_id,
            action="knowledge_withdrawn",
            meta={"units": removed},
        )
    return removed
