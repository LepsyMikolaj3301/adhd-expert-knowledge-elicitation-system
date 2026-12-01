"""What each job does: proofread the answers, cut the approved ones into units, ingest them."""

from collections.abc import Awaitable, Callable
from typing import Any
from uuid import UUID

from sqlalchemy import select, text, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.assignments.models import Assignment, Submission
from app.core.db import session_factory
from app.core.security import content_hash
from app.jobs.errors import (  # noqa: F401  (PermanentJobError is also imported from here)
    NoFindings,
    NoUnits,
    PermanentJobError,
)
from app.jobs.models import JobKind
from app.knowledge import findings, revision
from app.knowledge import ingest as ingest_module
from app.knowledge.models import AnswerFindings, KnowledgeUnit, UnitStatus
from app.proofread import service as proofread_service
from app.reviews.models import AnswerDecision, DecisionValue
from app.users.models import User
from app.vignettes.models import CHIPS_VIGNETTE_VERSION
from app.vignettes.service import get_vignette

# What a job does has two parts. `PREPARE[kind](assignment_id)` is the slow part (models, network):
# it runs with no transaction and no lock open, and returns what `HANDLERS[kind]` needs. The
# handler then records the result, under the assignment lock, in the transaction that also moves
# the workflow on. A job that fails raises; the worker retries it or fails the assignment.
Prepare = Callable[[UUID], Awaitable[Any]]
Handler = Callable[[AsyncSession, Assignment, Any], Awaitable[None]]


def unit_content_hash(embed_text: str) -> str:
    """The text that will be embedded."""
    return content_hash(embed_text)


async def process(db: AsyncSession, assignment: Assignment, prepared: Any = None) -> None:
    """Cuts the answers the admin approved into units (steps 6 and 7 of
    notes/new-chips-knowledge.md), from their lines as the author linked them. The units are
    approved with their answers; nobody reads them before ingestion."""
    submission = await db.get(Submission, assignment.id)
    round_ = await proofread_service.get_round(db, assignment.id, assignment.review_round)
    expert = await db.get(User, assignment.expert_id)
    assert expert is not None
    if submission is None or round_ is None:
        raise NoFindings
    vignette = await get_vignette(db, assignment.vignette_id)
    approved = set(
        await db.scalars(
            select(AnswerDecision.question_id).where(
                AnswerDecision.assignment_id == assignment.id,
                AnswerDecision.review_round == assignment.review_round,
                AnswerDecision.decision == DecisionValue.APPROVE,
            )
        )
    )
    rows = [
        row
        for row in await proofread_service.revisions(db, assignment.id, assignment.review_round)
        if row.question_id in approved
    ]
    payload = {**submission.payload, "answers": {row.question_id: row.final for row in rows}}
    response = findings.response_from_submission(payload, vignette.code, CHIPS_VIGNETTE_VERSION)
    record = findings.record_from_lines(
        response,
        {row.question_id: row.lines for row in rows},
        round_.highlights,
        str(assignment.id),
        str(expert.id),
        None,  # experts have no role yet
        vignette.framing,
        vignette.design.get("population", "adult"),
    )
    record |= {
        # What the author was shown, as ids: the evaluation wants to know what was shown.
        "flags_shown": [
            {"kind": f["kind"], "highlight": f["highlight"], "sentence": f.get("sentence")}
            for f in round_.flags
        ],
        "track": vignette.design.get("track", "general"),
        "origin": vignette.design.get("origin", "hand_written"),
        "corrections": [],
        # Which round's units this record cut: a revision rewrites it.
        "review_round": assignment.review_round,
    }
    units = record["units"]
    if not units:
        raise NoUnits
    row = await db.get(AnswerFindings, assignment.id)
    if row is None:
        row = AnswerFindings(assignment_id=assignment.id, version=1)
        db.add(row)
    row.record = record
    row.classifier = round_.classifier
    row.prompt = round_.prompt
    row.findings_version = findings.FINDINGS_VERSION
    row.check_outcome = "completed"
    by_id = {h["id"]: h for h in record["highlights"]}
    db.add_all(
        KnowledgeUnit(
            assignment_id=assignment.id,
            submission_id=assignment.id,
            ordinal=ordinal,
            review_round=assignment.review_round,
            text=unit["body"],
            content_hash=unit_content_hash(unit["i1"]),
            kind=unit["kind"],
            highlight_id=unit["highlight"],
            direction=unit["direction"],
            patient_words=by_id[unit["highlight"]]["text"] if unit["highlight"] else None,
            sentence_ids=unit["sentences"],
            context=unit["context"],
            embed_text=unit["i1"],
            status=UnitStatus.APPROVED,
        )
        for ordinal, unit in enumerate(units, start=1)
    )


async def prepare_ingest(assignment_id: UUID) -> ingest_module.Ingestion:
    """Reads what was approved and embeds it."""
    async with session_factory()() as db:
        data = await ingest_module.load(db, assignment_id)
    return await ingest_module.embed(data)


async def ingest(
    db: AsyncSession, assignment: Assignment, prepared: ingest_module.Ingestion
) -> None:
    """Writes the approved units into the RAG tables and marks them ingested. In a revision, the
    write replaces the earlier round in the RAG tables, and `supersede` marks its units."""
    await ingest_module.write(db, prepared)
    await db.execute(
        update(KnowledgeUnit)
        .where(
            KnowledgeUnit.assignment_id == assignment.id,
            KnowledgeUnit.review_round == assignment.review_round,
            KnowledgeUnit.status == UnitStatus.APPROVED,
        )
        .values(status=UnitStatus.INGESTED)
    )
    await revision.supersede(db, assignment)


async def refit(db: AsyncSession) -> None:
    """Refits BM25 over the whole knowledge base, after units were removed. No model is needed:
    bge-m3 is frozen, and the other units' dense vectors don't depend on what was removed."""
    await db.execute(text("SELECT pg_advisory_xact_lock(:k)"), {"k": ingest_module.BM25_LOCK})
    await ingest_module.refresh_sparse(db)


# Jobs of the whole corpus: no assignment, no workflow step, nothing to prepare.
CORPUS_HANDLERS: dict[JobKind, Callable[[AsyncSession], Awaitable[None]]] = {
    JobKind.REFIT: refit,
}

# Proofreading and ingestion have a slow part; cutting into units does not.
PREPARE: dict[JobKind, Prepare] = {
    JobKind.PROOFREAD: proofread_service.prepare,
    JobKind.INGEST: prepare_ingest,
}

HANDLERS: dict[JobKind, Handler] = {
    JobKind.PROOFREAD: proofread_service.record,
    JobKind.PROCESS: process,
    JobKind.INGEST: ingest,
}
