"""Erasing an expert (GDPR): an operator command (`python -m app.cli erase-expert EMAIL`), not an
API action.

Their knowledge is first withdrawn from the knowledge base the usual way (agreement counts, BM25
refit). Then everything they wrote is deleted: their assignments with answers, units, reviews and
jobs, and their comments and votes on colleagues' answers. A comment of theirs that someone
replied to keeps its place in the thread with its text replaced.

The user row stays as a tombstone with no personal data: the audit trail (ids and counts only, and
UPDATE is rejected there) keeps pointing at it. Its pseudonym no longer leads to anybody.
"""

from dataclasses import dataclass
from typing import cast
from uuid import UUID

from sqlalchemy import CursorResult, delete, func, select, update
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased

from app.assignments.models import Assignment, Submission
from app.audit.service import record_event
from app.auth.models import AuthSession, Invite
from app.core.errors import DomainError, not_found
from app.jobs.models import Job, JobStatus
from app.knowledge.models import KnowledgeUnit
from app.knowledge.removal import withdraw_expert
from app.reviews.models import AnswerComment, AnswerDecision, AnswerVote, ReviewParticipant
from app.users.models import Role, User

REMOVED_COMMENT = "[removed]"
ERASED_NAME = "Removed user"


@dataclass
class Erased:
    pseudonym: str
    assignments: int
    units_withdrawn: int
    comments_deleted: int
    comments_blanked: int


async def erase_expert(db: AsyncSession, email: str, actor_id: UUID | None = None) -> Erased:
    """Erases the expert with `email`, in the caller's transaction."""
    user = await db.scalar(
        select(User).where(User.email == email.strip().lower()).with_for_update()
    )
    if user is None:
        raise not_found("User")
    if user.role != Role.EXPERT:
        raise DomainError("not_an_expert", "Only an expert's account can be erased.")

    assignment_ids = list(
        await db.scalars(select(Assignment.id).where(Assignment.expert_id == user.id))
    )
    live = await db.scalar(
        select(func.count())
        .select_from(Job)
        .where(
            Job.assignment_id.in_(assignment_ids),
            Job.status.in_((JobStatus.QUEUED, JobStatus.RUNNING)),
        )
    )
    if live:
        raise DomainError(
            "jobs_in_progress",
            "The worker still has jobs on this expert's answers. Try again once they are done.",
            details={"jobs": live},
        )

    withdrawn = await withdraw_expert(db, user.id, actor_id)

    # Their assignments with everything on them, children first; drafts, findings and proofread
    # rounds (with their revisions) cascade.
    for model in (AnswerVote, AnswerDecision, ReviewParticipant, Job):
        await db.execute(delete(model).where(model.assignment_id.in_(assignment_ids)))
    on_theirs = AnswerComment.assignment_id.in_(assignment_ids)
    await db.execute(delete(AnswerComment).where(on_theirs, AnswerComment.parent_id.is_not(None)))
    await db.execute(delete(AnswerComment).where(on_theirs))
    await db.execute(delete(KnowledgeUnit).where(KnowledgeUnit.assignment_id.in_(assignment_ids)))
    await db.execute(delete(Submission).where(Submission.assignment_id.in_(assignment_ids)))
    await db.execute(delete(Assignment).where(Assignment.id.in_(assignment_ids)))

    # What they did on colleagues' answers.
    await db.execute(delete(AnswerVote).where(AnswerVote.voter_id == user.id))
    await db.execute(delete(ReviewParticipant).where(ReviewParticipant.expert_id == user.id))
    reply = aliased(AnswerComment)
    replied = select(reply.id).where(reply.parent_id == AnswerComment.id).exists()
    deleted = cast(
        CursorResult,
        await db.execute(delete(AnswerComment).where(AnswerComment.author_id == user.id, ~replied)),
    )
    blanked = cast(
        CursorResult,
        await db.execute(
            update(AnswerComment)
            .where(AnswerComment.author_id == user.id)
            .values(body=REMOVED_COMMENT, stance=None)
        ),
    )

    # The tombstone.
    await db.execute(delete(AuthSession).where(AuthSession.user_id == user.id))
    await db.execute(delete(Invite).where(Invite.user_id == user.id))
    user.email = f"erased-{user.id}@invalid"
    user.display_name = ERASED_NAME
    user.password_hash = None
    user.is_active = False
    user.failed_logins = 0
    user.locked_until = None
    user.activity_seen_at = None
    user.privacy_version = None
    user.privacy_accepted_at = None

    erased = Erased(
        pseudonym=user.pseudonym,
        assignments=len(assignment_ids),
        units_withdrawn=withdrawn,
        comments_deleted=deleted.rowcount,
        comments_blanked=blanked.rowcount,
    )
    record_event(
        db,
        actor_id=actor_id,
        entity_type="user",
        entity_id=user.id,
        action="user_erased",
        meta={
            "assignments": erased.assignments,
            "units_withdrawn": erased.units_withdrawn,
            "comments_deleted": erased.comments_deleted,
            "comments_blanked": erased.comments_blanked,
        },
    )
    return erased
