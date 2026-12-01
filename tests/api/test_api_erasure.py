"""erase-expert (GDPR): the expert's knowledge leaves retrieval, everything they wrote leaves the
database, and the account keeps only its id and pseudonym for the audit trail."""

import asyncio
from uuid import UUID

from api_helpers import PASSWORD, Api, admin_api, decide_all, expert_api, reach_review, run_jobs
from sqlalchemy import func, select
from test_api_pipeline import chips
from test_api_reviews import comments_url, open_review, vote

from app import cli
from app.assignments.models import Assignment, Submission
from app.audit.models import AuditEvent
from app.core.db import session_factory
from app.jobs.models import Job, JobKind
from app.knowledge.models import KnowledgeUnit
from app.reviews.models import AnswerComment, AnswerVote
from app.users.models import User


async def _erase(email: str, *flags: str) -> int:
    # In a thread: the command starts its own event loop.
    return await asyncio.to_thread(cli.main, ["erase-expert", email, *flags])


async def _count(model, *where) -> int:
    async with session_factory()() as db:
        return await db.scalar(select(func.count()).select_from(model).where(*where)) or 0


async def _setup():
    """e1 is leaving. Their answer is ingested; they commented on e2's answer (no replies) and on
    e3's (e3 replied), voted on e2's, and e2 commented on theirs."""
    admin = await admin_api()
    e1, e2, e3 = [await expert_api(f"e{i}@example.com") for i in (1, 2, 3)]
    [first, second, third], _ = await reach_review(admin, e1, e2, e3)
    for reader, assignment_id in ((e1, second), (e1, third), (e2, first)):
        await open_review(reader, assignment_id)
    await e2.ok("POST", comments_url(first, "Q1"), 201, json={"body": "on e1's answer"})
    await e1.ok("POST", comments_url(second, "Q1"), 201, json={"body": "lonely"})
    top = await e1.ok("POST", comments_url(third, "Q1"), 201, json={"body": "personal words"})
    await e3.ok(
        "POST", comments_url(third, "Q1"), 201, json={"body": "reply", "parent_id": top["id"]}
    )
    await vote(e1, second, "approve")
    await decide_all(admin, first)
    await run_jobs()
    return admin, e1, e2, e3, first, second, third


async def test_erasing_an_expert_leaves_nothing_of_theirs_but_the_tombstone(models, capsys):
    admin, e1, e2, e3, first, second, third = await _setup()
    leaving = UUID(e1.user_id)
    assert await chips("SELECT 1 FROM chips.experts WHERE id = :id", id=e1.user_id)

    # A dry run says what it would do and changes nothing.
    assert await _erase("E1@example.com") == 0
    assert "Would erase" in capsys.readouterr().out
    assert await _count(Assignment, Assignment.expert_id == leaving) == 1

    assert await _erase("e1@example.com", "--yes") == 0
    out = capsys.readouterr().out
    assert "1 assignment(s)" in out and "1 comment(s) on colleagues' answers deleted" in out

    assert await _count(Assignment, Assignment.expert_id == leaving) == 0
    assert await _count(Submission, Submission.assignment_id == UUID(first)) == 0
    assert await _count(KnowledgeUnit, KnowledgeUnit.assignment_id == UUID(first)) == 0
    assert await _count(AnswerVote, AnswerVote.voter_id == leaving) == 0
    assert await chips("SELECT 1 FROM chips.experts WHERE id = :id", id=e1.user_id) == []
    assert await chips("SELECT 1 FROM chips.elicitation_sessions WHERE id = :id", id=first) == []
    assert await _count(Job, Job.kind == JobKind.REFIT) == 1

    async with session_factory()() as db:
        theirs = list(
            await db.scalars(select(AnswerComment).where(AnswerComment.author_id == leaving))
        )
        others = list(
            await db.scalars(select(AnswerComment).where(AnswerComment.author_id != leaving))
        )
        user = await db.get(User, leaving)
        [event] = await db.scalars(select(AuditEvent).where(AuditEvent.action == "user_erased"))
    # The comment someone replied to keeps its place; nothing of what it said is left.
    assert [(c.assignment_id, c.body, c.stance) for c in theirs] == [
        (UUID(third), "[removed]", None)
    ]
    assert [c.body for c in others] == ["reply"], "e2's comment went with e1's answer"

    assert user is not None and user.pseudonym == e1.pseudonym
    assert user.email == f"erased-{leaving}@invalid"
    assert user.display_name == "Removed user" and user.password_hash is None
    assert not user.is_active and user.privacy_accepted_at is None
    assert event.entity_id == leaving and event.meta == {
        "assignments": 1,
        "units_withdrawn": event.meta["units_withdrawn"],
        "comments_deleted": 1,
        "comments_blanked": 1,
    }
    assert event.meta["units_withdrawn"] > 0

    # Gone for good: the old login no longer works, and the colleagues' work is untouched.
    await Api().fails(
        "POST",
        "/auth/login",
        401,
        "invalid_credentials",
        json={"email": "e1@example.com", "password": PASSWORD},
    )
    assert await _count(Assignment, Assignment.id.in_([UUID(second), UUID(third)])) == 2
    assert await _erase("e1@example.com", "--yes") == 1, "the email is gone too"


async def test_only_an_expert_can_be_erased(capsys):
    await admin_api()
    assert await _erase("admin@example.com", "--yes") == 1
    assert "Only an expert" in capsys.readouterr().err
    assert await _count(User, User.email == "admin@example.com") == 1
