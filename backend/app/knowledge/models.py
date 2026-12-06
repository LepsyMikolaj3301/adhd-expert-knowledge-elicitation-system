from datetime import datetime
from enum import StrEnum
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import (
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Integer,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, enum_column, utcnow


class UnitStatus(StrEnum):
    # Cut from the answers the admin approved; nobody reads it before ingestion.
    APPROVED = "approved"
    INGESTED = "ingested"
    # Ingested once and taken out of the knowledge base when a revision of the same assignment went
    # in (`superseded_by`). Kept as history; never ingested again.
    SUPERSEDED = "superseded"
    # Taken out of the knowledge base by the admin after ingestion: its chips rows are deleted.
    REMOVED = "removed"


class KnowledgeUnit(Base):
    """A reviewable unit of an expert's text. Retrieval must only ever read `ingested` units.

    A unit is a "fragment unit" (everything the expert said about one citation) or the "case unit"
    (everything about the text as a whole): notes/new-chips-knowledge.md.
    """

    # TODO(unit-structure): review whether this is the right way to cut units. Open questions are
    # listed in notes/new-chips-knowledge.md, "To review: the unit structure".

    __tablename__ = "knowledge_units"
    __table_args__ = (
        UniqueConstraint("assignment_id", "review_round", "ordinal"),
        ForeignKeyConstraint(
            ["assignment_id", "review_round"],
            ["app.proofread_rounds.assignment_id", "app.proofread_rounds.review_round"],
            name="fk_knowledge_units_round",
        ),
    )

    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    assignment_id: Mapped[UUID] = mapped_column(ForeignKey("app.assignments.id"))
    ordinal: Mapped[int] = mapped_column(Integer)
    # Reviewers can send the units back to the author, who corrects the filing, and the units are
    # cut again: a new round. Ordinals start at 1 in each round.
    review_round: Mapped[int] = mapped_column(Integer)
    # What a reviewer reads: the unit's sentences verbatim, chips shown as short quotes.
    text: Mapped[str] = mapped_column(Text)
    # Covers the embedded text, so an approval is for exactly what gets embedded.
    content_hash: Mapped[str] = mapped_column(String(64))
    kind: Mapped[str] = mapped_column(String(16))  # fragment | case
    highlight_id: Mapped[str | None] = mapped_column(String(16))  # h1, i1; None for the case unit
    direction: Mapped[str | None] = mapped_column(String(16))  # toward | away | neutral | unclear
    patient_words: Mapped[str | None] = mapped_column(Text)  # the highlight, from the vignette
    sentence_ids: Mapped[list[str]] = mapped_column(ARRAY(String(16)))
    context: Mapped[list[str]] = mapped_column(ARRAY(String(16)))  # co-cited highlights
    embed_text: Mapped[str] = mapped_column(Text)  # I1
    status: Mapped[UnitStatus] = mapped_column(
        enum_column(UnitStatus, "status"), default=UnitStatus.APPROVED, index=True
    )
    # For a unit a revision replaced: its counterpart in the new round (the same citation, or the
    # case unit). None when the new round has nothing on that citation any more.
    superseded_by: Mapped[UUID | None] = mapped_column(ForeignKey("app.knowledge_units.id"))
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, server_default=func.now()
    )


class AnswerFindings(Base):
    """How an answer was cut: the sentences filed under citations, and the flags shown to the
    author. Kept apart from `Submission`, which is immutable; the units are built from it."""

    __tablename__ = "answer_findings"

    assignment_id: Mapped[UUID] = mapped_column(
        ForeignKey("app.assignments.id", ondelete="CASCADE"), primary_key=True
    )
    # app.knowledge.findings.record_from_lines: ids and kinds, never answer text.
    record: Mapped[dict[str, Any]] = mapped_column(JSONB)
