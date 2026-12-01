"""Revising knowledge already in the knowledge base (app/knowledge/revision.py): the admin sends
ingested answers back to the author, the new round takes the whole path again, and the knowledge
base keeps the earlier round until the new one is ingested. Ollama and LanguageTool are faked
(tests/api/conftest.py)."""

from uuid import UUID

from api_helpers import OPEN_ANSWERS, decide_all, run_jobs, save_proofread
from sqlalchemy import select
from test_api_pipeline import chips, ingested_single, units_of

from app.audit.models import AuditEvent
from app.core.db import session_factory

COMMENT = "Q2 is about the desk story too: link it to that quote."


async def revised(models):
    """One expert's answers, ingested in round 1, sent back for a revision: round 2."""
    admin, expert, assignment_id = await ingested_single(models)
    await admin.ok(
        "POST",
        f"/assignments/{assignment_id}/revise",
        json={"comments": [{"question_id": "Q2", "comment": COMMENT}]},
    )
    return admin, expert, assignment_id


async def relinked(expert, assignment_id) -> None:
    """The author links Q2 to the quote too, which changes what is said about it, and submits."""
    await save_proofread(expert, assignment_id, {}, {"Q2": {OPEN_ANSWERS["Q2"]: ["h1"]}})
    await expert.ok("POST", f"/assignments/{assignment_id}/submit-for-review")


async def in_chips(assignment_id: str) -> dict[str, str]:
    rows = await chips(
        "SELECT id, embed_text FROM chips.finding_units WHERE session_id = :sid", sid=assignment_id
    )
    return dict(rows)


async def events(action: str) -> list[AuditEvent]:
    async with session_factory()() as db:
        return list(await db.scalars(select(AuditEvent).where(AuditEvent.action == action)))


def by_round(units, review_round: int):
    return [u for u in units if u.review_round == review_round]


async def test_a_revision_sends_ingested_answers_back_with_the_admins_comments(models):
    admin, expert, assignment_id = await revised(models)
    view = await admin.ok("GET", f"/assignments/{assignment_id}")
    assert (view["state"], view["review_round"], view["ingested_round"]) == (
        "proofread_check",
        2,
        1,
    )
    assert view["allowed_actions"] == ["discard_revision"], "cancelling would orphan knowledge"
    checked = await expert.ok("GET", f"/assignments/{assignment_id}/proofread")
    assert checked["review_round"] == 2 and checked["editable"] is True
    assert checked["feedback"] == [{"question_id": "Q2", "comment": COMMENT}]
    items = {item["question_id"]: item for item in checked["items"]}
    assert items["Q2"]["final"] == OPEN_ANSWERS["Q2"], (
        "starts from the base"
    )

    await admin.fails(
        "POST",
        f"/assignments/{assignment_id}/revise",
        409,
        "illegal_transition",
        json={"comments": [{"question_id": "Q1", "comment": "again"}]},
    )


async def test_a_revision_needs_a_comment_on_an_answer_in_the_base(models):
    admin, _, assignment_id = await ingested_single(models)
    url = f"/assignments/{assignment_id}/revise"
    response = await admin.request("POST", url, json={"comments": []})
    assert response.status_code == 422
    await admin.fails(
        "POST",
        url,
        422,
        "comment_required",
        json={"comments": [{"question_id": "Q1", "comment": "   "}]},
    )
    await admin.fails(
        "POST",
        url,
        422,
        "unknown_question",
        json={"comments": [{"question_id": "Q6", "comment": "Q6 was never answered"}]},
    )
    assert (await admin.ok("GET", f"/assignments/{assignment_id}"))["state"] == "ingested"


async def test_the_knowledge_base_keeps_the_earlier_round_until_the_revision_is_ingested(models):
    admin, expert, assignment_id = await ingested_single(models)
    before = await in_chips(assignment_id)
    await admin.ok(
        "POST",
        f"/assignments/{assignment_id}/revise",
        json={"comments": [{"question_id": "Q2", "comment": COMMENT}]},
    )
    await relinked(expert, assignment_id)
    assert await in_chips(assignment_id) == before
    listed = await admin.ok("GET", "/knowledge-units", params={"status": "ingested"})
    assert {u["review_round"] for u in listed} == {1}

    await decide_all(admin, assignment_id)
    await run_jobs()

    view = await admin.ok("GET", f"/assignments/{assignment_id}")
    assert (view["state"], view["ingested_round"]) == ("ingested", 2)
    assert view["allowed_actions"] == ["revise"]
    units = await units_of(assignment_id)
    old, new = by_round(units, 1), by_round(units, 2)
    assert {u.status for u in old} == {"superseded"}
    assert {u.status for u in new} == {"ingested"}
    new_by_highlight = {u.highlight_id: u for u in new}
    for unit in old:
        match = new_by_highlight.get(unit.highlight_id)
        assert unit.superseded_by == (match.id if match else None)
    after = await in_chips(assignment_id)
    assert sorted(after.values()) == sorted(u.embed_text for u in new), "only round 2 is retrieved"
    assert after != before

    [event] = await events("knowledge_revised")
    assert event.entity_id == UUID(assignment_id)
    meta = event.meta
    assert (meta["review_round"], meta["previous_round"]) == (2, 1)
    assert meta["unchanged"] + meta["replaced"] + meta["dropped"] == len(old)
    assert meta["replaced"] >= 1, "linking Q2 to the quote changed what is said about it"
    listed = await admin.ok("GET", "/knowledge-units", params={"status": "superseded"})
    assert {u["id"] for u in listed} == {str(u.id) for u in old}
    assert {u["superseded_by"] for u in listed} == {str(u.superseded_by) for u in old}


async def test_rejecting_every_answer_of_a_revision_discards_it(models):
    admin, expert, assignment_id = await revised(models)
    before = await in_chips(assignment_id)
    await relinked(expert, assignment_id)
    await decide_all(admin, assignment_id, "reject")

    view = await admin.ok("GET", f"/assignments/{assignment_id}")
    assert (view["state"], view["review_round"], view["ingested_round"]) == ("ingested", 2, 1)
    assert {u.status for u in await units_of(assignment_id)} == {"ingested"}
    assert await in_chips(assignment_id) == before
    [event] = await events("discard_revision")
    assert event.from_state == "peer_review" and event.to_state == "ingested"


async def test_cancelling_a_revision_discards_it_and_the_next_starts_from_the_base(models):
    admin, expert, assignment_id = await revised(models)
    await save_proofread(expert, assignment_id, {"Q2": "Rewritten, then dropped."})
    await admin.ok("POST", f"/assignments/{assignment_id}/cancel")

    view = await admin.ok("GET", f"/assignments/{assignment_id}")
    assert view["state"] == "ingested", "the knowledge in the base stays on a live assignment"
    [event] = await events("discard_revision")
    assert event.meta["cancelled"] is True

    await admin.ok(
        "POST",
        f"/assignments/{assignment_id}/revise",
        json={"comments": [{"question_id": "Q1", "comment": "Look at Q1 again."}]},
    )
    checked = await expert.ok("GET", f"/assignments/{assignment_id}/proofread")
    assert checked["review_round"] == 3
    items = {item["question_id"]: item for item in checked["items"]}
    assert items["Q2"]["final"] == OPEN_ANSWERS["Q2"], "not the discarded round's text"


async def test_discarding_is_only_for_a_revision(models):
    admin, _, assignment_id = await ingested_single(models)
    await admin.fails(
        "POST", f"/assignments/{assignment_id}/discard-revision", 409, "not_in_revision"
    )
    await admin.ok(
        "POST",
        f"/assignments/{assignment_id}/revise",
        json={"comments": [{"question_id": "Q2", "comment": COMMENT}]},
    )
    view = await admin.ok("POST", f"/assignments/{assignment_id}/discard-revision")
    assert view["state"] == "ingested" and view["allowed_actions"] == ["revise"]


async def test_withdrawing_an_experts_knowledge_discards_their_revision(models):
    admin, expert, assignment_id = await revised(models)
    removed = await admin.ok("DELETE", f"/knowledge-units/by-expert/{expert.user_id}")
    assert removed["removed"] >= 1
    assert (await admin.ok("GET", f"/assignments/{assignment_id}"))["state"] == "ingested"
    assert await in_chips(assignment_id) == {}
    assert {u.status for u in await units_of(assignment_id)} == {"removed"}


async def test_only_the_admin_revises_or_discards(models):
    admin, expert, assignment_id = await ingested_single(models)
    body = {"comments": [{"question_id": "Q2", "comment": COMMENT}]}
    await expert.fails("POST", f"/assignments/{assignment_id}/revise", 403, "forbidden", json=body)
    await admin.ok("POST", f"/assignments/{assignment_id}/revise", json=body)
    await expert.fails("POST", f"/assignments/{assignment_id}/discard-revision", 403, "forbidden")
    await expert.fails("POST", f"/assignments/{assignment_id}/cancel", 403, "forbidden")
