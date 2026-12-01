import re
from uuid import UUID

from pydantic import ValidationError
from sqlalchemy import select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.audit.service import record_event
from app.core.db import utcnow
from app.core.errors import DomainError, invalid, not_found
from app.core.security import content_hash
from app.users.models import User
from app.vignettes.models import CODE_SEQUENCE, Vignette, VignetteStatus, code_for
from app.vignettes.schemas import VignetteAdminView, VignetteContent, VignetteUpdate

MIN_WORDS, MAX_WORDS = 120, 250

# Words that name what the vignette is about. Experts must read the text without them.
_CONSTRUCT_TERMS = re.compile(
    r"\b(?:adhd|attention[\s-]+deficit|methylphenidate|ritalin|concerta|medikinet|adderall"
    r"|vyvanse|elvanse|lisdexamfetamine|dexamfetamine|atomoxetine|strattera|guanfacine|intuniv)\b",
    re.IGNORECASE,
)
_ADD_UPPERCASE = re.compile(r"\bADD\b")  # uppercase only: the verb "add" is ordinary


def opening_words(text: str, count: int = 40) -> str:
    """The first words of a text, for a preview."""
    words = text.split()
    return " ".join(words[:count]) + ("…" if len(words) > count else "")


def validate_content(content: VignetteContent) -> None:
    """Rules that span fields. Errors carry stable codes that the admin screens can name."""
    design = content.design
    # Every vignette asks Q4, so every vignette needs the what-if it is built on.
    if not (content.q4_whatif and content.q4_whatif.strip()):
        raise invalid("q4_without_whatif", "Q4 needs a what-if.")
    if design.is_control and design.planted_cues:
        raise invalid("control_with_cues", "A control vignette can't have planted cues.")
    if design.track == "text_analysis" and not design.knowledge_target:
        raise invalid("track_without_target", "The text_analysis track needs a knowledge target.")
    if content.variant and content.variant.arm == "B" and not content.variant.change:
        raise invalid("variant_b_without_change", "Arm B must say what it changes.")
    quotes = [cue.quote for cue in design.planted_cues]
    quotes += [confounder.quote for confounder in design.confounders]
    for quote in quotes:
        if quote not in content.text:
            raise invalid("span_not_in_text", "A design quote isn't in the text.", {"quote": quote})


def _fill(vignette: Vignette, content: VignetteContent) -> None:
    vignette.text = content.text
    vignette.content_hash = content_hash(content.text)
    vignette.framing = content.framing
    vignette.q4_whatif = content.q4_whatif
    vignette.patient_summary = content.patient_summary
    vignette.variant = content.variant.model_dump(mode="json") if content.variant else None
    vignette.design = content.design.model_dump(mode="json")


def _content(vignette: Vignette) -> dict:
    return {
        "text": vignette.text,
        "framing": vignette.framing,
        "q4_whatif": vignette.q4_whatif,
        "patient_summary": vignette.patient_summary,
        "variant": vignette.variant,
        "design": vignette.design,
    }


def check_construct_words(text: str, whatif: str | None, summary: str = "") -> None:
    """Publishing only: a draft may still be unfinished. Reports the first term found."""
    for field, value in (("text", text), ("q4_whatif", whatif or ""), ("patient_summary", summary)):
        found = _CONSTRUCT_TERMS.search(value) or _ADD_UPPERCASE.search(value)
        if found:
            term = found.group(0)
            raise invalid(
                "construct_word_in_text",
                f'The {field} contains "{term}", which names what the vignette is about. '
                "Reword it.",
                {"field": field, "term": term},
            )


async def next_code(db: AsyncSession) -> str:
    return code_for(await db.scalar(CODE_SEQUENCE.next_value()))


async def advance_code_sequence(db: AsyncSession) -> None:
    """After vignettes were created with codes of their own (the import): the next code the server
    gives follows the highest one there is. Never moves the sequence back."""
    await db.execute(
        text(
            "SELECT setval('app.vignette_code_seq', GREATEST("
            "(SELECT last_value FROM app.vignette_code_seq), "
            "(SELECT coalesce(max(substring(code FROM 2)::int), 1) FROM app.vignettes "
            "WHERE code ~ '^V[0-9]+$')))"
        )
    )


async def create_vignette(
    db: AsyncSession, content: VignetteContent, admin: User, code: str | None = None
) -> Vignette:
    """A new draft. The code is the next one in the sequence; only the import gives its own."""
    validate_content(content)
    vignette = Vignette(code=code or await next_code(db), created_by=admin.id)
    _fill(vignette, content)
    db.add(vignette)
    try:
        await db.flush()
    except IntegrityError as exc:
        raise DomainError("vignette_code_taken", f"{vignette.code} already exists.") from exc
    record_event(
        db,
        actor_id=admin.id,
        entity_type="vignette",
        entity_id=vignette.id,
        action="vignette_created",
        meta={"code": vignette.code},
    )
    return vignette


async def duplicate_vignette(db: AsyncSession, vignette_id: UUID, admin: User) -> Vignette:
    """A new draft with the content of `vignette_id` and the next code: how a published text is
    changed. The original stays as it is; retire it when the copy is published."""
    source = await db.get(Vignette, vignette_id)
    if source is None:
        raise not_found("Vignette")
    copy = await create_vignette(db, VignetteContent.model_validate(_content(source)), admin)
    record_event(
        db,
        actor_id=admin.id,
        entity_type="vignette",
        entity_id=copy.id,
        action="vignette_duplicated",
        meta={"code": copy.code, "copied_from": source.code},
    )
    return copy


async def get_vignette(db: AsyncSession, vignette_id: UUID) -> Vignette:
    vignette = await db.get(Vignette, vignette_id)
    if vignette is None:
        raise not_found("Vignette")
    return vignette


async def _lock(db: AsyncSession, vignette_id: UUID) -> Vignette:
    vignette = await db.scalar(select(Vignette).where(Vignette.id == vignette_id).with_for_update())
    if vignette is None:
        raise not_found("Vignette")
    return vignette


async def update_vignette(db: AsyncSession, vignette_id: UUID, changes: VignetteUpdate) -> Vignette:
    vignette = await _lock(db, vignette_id)
    if vignette.status != VignetteStatus.DRAFT:
        raise DomainError(
            "vignette_not_draft",
            "Only a draft can be edited. Duplicate the vignette to change a published text.",
        )
    try:
        merged = VignetteContent.model_validate(
            {**_content(vignette), **changes.model_dump(exclude_unset=True)}
        )
    except ValidationError as exc:
        # E.g. an explicit null for a required field: valid for PATCH, not for the merged content.
        fields = [str(error["loc"][0]) for error in exc.errors() if error["loc"]]
        raise invalid("validation_error", "The change isn't valid.", {"fields": fields}) from exc
    validate_content(merged)
    _fill(vignette, merged)
    return vignette


async def publish_vignette(db: AsyncSession, vignette_id: UUID, admin: User) -> Vignette:
    vignette = await _lock(db, vignette_id)
    if vignette.status != VignetteStatus.DRAFT:
        raise DomainError("vignette_not_draft", "Only a draft can be published.")
    words = len(vignette.text.split())
    if not MIN_WORDS <= words <= MAX_WORDS:
        raise invalid(
            "word_count_out_of_range",
            f"The text must be {MIN_WORDS}-{MAX_WORDS} words; it has {words}.",
            {"words": words},
        )
    if not vignette.patient_summary.strip():
        raise invalid("summary_missing", "Add a short description of the patient.")
    check_construct_words(vignette.text, vignette.q4_whatif, vignette.patient_summary)
    vignette.status = VignetteStatus.PUBLISHED
    vignette.published_at = utcnow()
    record_event(
        db,
        actor_id=admin.id,
        entity_type="vignette",
        entity_id=vignette.id,
        action="vignette_published",
        from_state=VignetteStatus.DRAFT,
        to_state=VignetteStatus.PUBLISHED,
    )
    return vignette


async def retire_vignette(db: AsyncSession, vignette_id: UUID, admin: User) -> Vignette:
    """Stops new assignments. Assignments already made run to the end, and the knowledge from
    them stays: it is about this text."""
    vignette = await _lock(db, vignette_id)
    if vignette.status != VignetteStatus.PUBLISHED:
        raise DomainError("vignette_not_published", "Only a published vignette can be retired.")
    vignette.status = VignetteStatus.RETIRED
    record_event(
        db,
        actor_id=admin.id,
        entity_type="vignette",
        entity_id=vignette.id,
        action="vignette_retired",
        from_state=VignetteStatus.PUBLISHED,
        to_state=VignetteStatus.RETIRED,
    )
    return vignette


async def list_vignettes(db: AsyncSession) -> list[VignetteAdminView]:
    vignettes = await db.scalars(select(Vignette).order_by(Vignette.code))
    return [VignetteAdminView.model_validate(v) for v in vignettes]
