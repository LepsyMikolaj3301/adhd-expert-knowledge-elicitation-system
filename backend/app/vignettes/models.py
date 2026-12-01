from datetime import datetime
from enum import StrEnum
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import DateTime, ForeignKey, Sequence, String, Text, func
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import APP_SCHEMA, Base, enum_column, utcnow

# Codes are V001, V002, ...: the server takes the next number, and a number is never used again.
CODE_SEQUENCE = Sequence("vignette_code_seq", schema=APP_SCHEMA, metadata=Base.metadata)

# The knowledge records and the `chips` tables still carry a vignette version, from when a vignette
# had several. A vignette now has one text, so it is always this.
CHIPS_VIGNETTE_VERSION = 1


def code_for(number: int) -> str:
    return f"V{number:03d}"


class VignetteStatus(StrEnum):
    DRAFT = "draft"
    PUBLISHED = "published"
    RETIRED = "retired"


class Vignette(Base):
    """One patient's text and how it is asked about. A draft can be edited; once published, the
    text never changes, since the experts' citations point into it. A new text is a new vignette
    (`duplicate`), and the old one is retired."""

    __tablename__ = "vignettes"

    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    code: Mapped[str] = mapped_column(String(32), unique=True)
    status: Mapped[VignetteStatus] = mapped_column(
        enum_column(VignetteStatus, "status"), default=VignetteStatus.DRAFT
    )
    text: Mapped[str] = mapped_column(Text)
    content_hash: Mapped[str] = mapped_column(String(64))
    framing: Mapped[str] = mapped_column(String(32))
    q4_whatif: Mapped[str | None] = mapped_column(Text)
    # A short description of the patient, shown to experts above the text.
    patient_summary: Mapped[str] = mapped_column(Text, default="", server_default="")
    variant: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
    # Planted cues and scoring notes. Never reaches experts or peers; see the view schemas.
    design: Mapped[dict[str, Any]] = mapped_column(JSONB)
    created_by: Mapped[UUID] = mapped_column(ForeignKey("app.users.id"))
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, server_default=func.now()
    )
    published_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
