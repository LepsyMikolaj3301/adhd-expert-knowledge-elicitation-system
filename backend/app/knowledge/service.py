"""Knowledge units as the admin reads them: the unit, its case and expert, and how it was cut."""

from collections.abc import Sequence
from typing import cast
from uuid import UUID

from sqlalchemy import ColumnElement, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.assignments.answers import Direction
from app.assignments.models import Assignment
from app.knowledge.models import AnswerFindings, KnowledgeUnit
from app.knowledge.schemas import CitedTogether, KnowledgeUnitListItem, UnitSentence
from app.proofread.models import ProofreadRound
from app.users.models import User
from app.vignettes.models import Vignette, VignetteStatus


async def unit_items(
    db: AsyncSession,
    *conditions: ColumnElement[bool],
    limit: int | None = None,
    offset: int = 0,
) -> list[KnowledgeUnitListItem]:
    """The units matching `conditions`, newest first, with the findings record of each one's
    assignment read for the sentences and the quotes cited together."""
    query = (
        select(
            KnowledgeUnit,
            Vignette.code,
            Vignette.status,
            Vignette.framing,
            User.id,
            User.pseudonym,
            ProofreadRound.classifier,
            ProofreadRound.prompt,
        )
        .join(Assignment, Assignment.id == KnowledgeUnit.assignment_id)
        .join(
            ProofreadRound,
            (ProofreadRound.assignment_id == KnowledgeUnit.assignment_id)
            & (ProofreadRound.review_round == KnowledgeUnit.review_round),
        )
        .join(Vignette, Vignette.id == Assignment.vignette_id)
        .join(User, User.id == Assignment.expert_id)
        .where(*conditions)
        .order_by(KnowledgeUnit.created_at.desc(), KnowledgeUnit.ordinal, KnowledgeUnit.id)
        .offset(offset)
    )
    if limit is not None:
        query = query.limit(limit)
    rows = (await db.execute(query)).all()
    findings = await _findings(db, {unit.assignment_id for unit, *_ in rows})
    return [
        _item(
            unit,
            code,
            vignette_status,
            framing,
            expert_id,
            pseudonym,
            classifier,
            prompt,
            findings.get(unit.assignment_id),
        )
        for unit, code, vignette_status, framing, expert_id, pseudonym, classifier, prompt in rows
    ]


async def _findings(db: AsyncSession, assignment_ids: set[UUID]) -> dict[UUID, AnswerFindings]:
    if not assignment_ids:
        return {}
    rows = await db.scalars(
        select(AnswerFindings).where(AnswerFindings.assignment_id.in_(assignment_ids))
    )
    return {row.assignment_id: row for row in rows}


def _item(
    unit: KnowledgeUnit,
    code: str,
    vignette_status: VignetteStatus,
    framing: str | None,
    expert_id: UUID,
    pseudonym: str,
    classifier: str | None,
    prompt: str | None,
    findings: AnswerFindings | None,
) -> KnowledgeUnitListItem:
    record = findings.record if findings else {}
    version = record.get("version")
    # The record is rewritten for each round that is cut into units; for a unit of another round,
    # its sentences' ids may now mean other sentences.
    if record.get("review_round", unit.review_round) != unit.review_round:
        record = {"highlights": record.get("highlights", [])}
    return KnowledgeUnitListItem(
        id=unit.id,
        assignment_id=unit.assignment_id,
        vignette_code=code,
        vignette_status=vignette_status,
        expert_id=expert_id,
        expert_pseudonym=pseudonym,
        ordinal=unit.ordinal,
        review_round=unit.review_round,
        text=unit.text,
        kind=unit.kind,
        highlight_id=unit.highlight_id,
        direction=cast(Direction | None, unit.direction),
        patient_words=unit.patient_words,
        status=unit.status,
        superseded_by=unit.superseded_by,
        created_at=unit.created_at,
        embed_text=unit.embed_text,
        sentences=_sentences(unit.sentence_ids, record),
        context=_context(unit.context, record),
        framing=framing,
        classifier=classifier,
        prompt=prompt,
        findings_version=version,
    )


def _sentences(ids: Sequence[str], record: dict) -> list[UnitSentence]:
    """The unit's sentences in the order it was built, each with how it was filed. The record
    is the expert's current one: a sentence it no longer holds is left out, not guessed."""
    by_id = {s["id"]: s for s in record.get("sentences", [])}
    return [
        UnitSentence(
            id=i, question_id=by_id[i]["question_id"], assigned_by=by_id[i].get("assigned_by")
        )
        for i in ids
        if i in by_id
    ]


def _context(ids: Sequence[str], record: dict) -> list[CitedTogether]:
    by_id = {h["id"]: h for h in record.get("highlights", [])}
    return [CitedTogether(id=i, text=by_id[i]["text"]) for i in ids if i in by_id]
