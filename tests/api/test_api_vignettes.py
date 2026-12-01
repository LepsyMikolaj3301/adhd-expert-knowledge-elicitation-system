import pytest
from api_helpers import (
    CUE,
    DESIGN_SECRET,
    VIGNETTE_TEXT,
    admin_api,
    assign,
    expert_api,
    published_vignette,
    vignette_body,
)

from app.core.db import session_factory
from app.vignettes.deletion import delete_vignette


async def test_create_edit_publish_retire():
    admin = await admin_api()
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    assert vignette["code"] == "V001"
    assert vignette["status"] == "draft"
    assert vignette["word_count"] == len(VIGNETTE_TEXT.split())

    new_text = VIGNETTE_TEXT + " extra"
    edited = await admin.ok("PATCH", f"/vignettes/{vignette['id']}", json={"text": new_text})
    assert edited["text"] == new_text
    assert edited["content_hash"] != vignette["content_hash"]

    published = await admin.ok("POST", f"/vignettes/{vignette['id']}/publish")
    assert published["status"] == "published"
    assert published["published_at"]
    await admin.fails(
        "PATCH",
        f"/vignettes/{vignette['id']}",
        409,
        "vignette_not_draft",
        json={"text": VIGNETTE_TEXT},
    )
    await admin.fails("POST", f"/vignettes/{vignette['id']}/publish", 409, "vignette_not_draft")
    retired = await admin.ok("POST", f"/vignettes/{vignette['id']}/retire")
    assert retired["status"] == "retired"
    await admin.fails("POST", f"/vignettes/{vignette['id']}/retire", 409, "vignette_not_published")


async def test_the_server_gives_the_codes_in_order_and_never_twice():
    admin = await admin_api()
    first = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    second = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    assert [first["code"], second["code"]] == ["V001", "V002"]
    # A code the client sends is not accepted: the content has no such field.
    response = await admin.request("POST", "/vignettes", json={**vignette_body(), "code": "V050"})
    assert response.status_code == 422
    # A number is not given again, even after its vignette is gone.
    async with session_factory()() as db:
        await delete_vignette(db, "V002")
        await db.commit()
    third = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    assert third["code"] == "V003"
    listed = await admin.ok("GET", "/vignettes")
    assert [v["code"] for v in listed] == ["V001", "V003"]


async def test_a_duplicate_is_a_new_draft_with_the_next_code_and_the_same_content():
    admin = await admin_api()
    original = await published_vignette(admin)
    copy = await admin.ok("POST", f"/vignettes/{original['id']}/duplicate", 201)
    assert copy["code"] == "V002" and copy["status"] == "draft"
    for field in ("text", "content_hash", "framing", "q4_whatif", "patient_summary", "design"):
        assert copy[field] == original[field], field
    # The copy is edited and published; the original stays as it was until it is retired.
    await admin.ok("PATCH", f"/vignettes/{copy['id']}", json={"text": VIGNETTE_TEXT + " more"})
    unchanged = await admin.ok("GET", f"/vignettes/{original['id']}")
    assert unchanged["text"] == VIGNETTE_TEXT and unchanged["status"] == "published"


async def test_an_expert_gets_a_vignette_at_most_once():
    admin = await admin_api()
    expert = await expert_api("e@example.com")
    vignette = await published_vignette(admin)
    [first] = await assign(admin, vignette, expert)
    await admin.fails(
        "POST",
        f"/vignettes/{vignette['id']}/assignments",
        409,
        "already_assigned",
        json={"expert_ids": [expert.user_id]},
    )
    # Once the first one is cancelled, the vignette can be assigned again.
    await admin.ok("POST", f"/assignments/{first}/cancel")
    assert len(await assign(admin, vignette, expert)) == 1


@pytest.mark.parametrize(
    ("overrides", "code"),
    [
        ({"q4_whatif": None}, "q4_without_whatif"),
        ({"q4_whatif": "   "}, "q4_without_whatif"),
        (
            {
                "design": {
                    "purpose": "x",
                    "is_control": True,
                    "planted_cues": [{"quote": CUE, "trait": "t", "strength": "weak"}],
                }
            },
            "control_with_cues",
        ),
        ({"design": {"purpose": "x", "track": "text_analysis"}}, "track_without_target"),
        (
            {
                "design": {
                    "purpose": "x",
                    "confounders": [{"quote": "not in the text", "alternative_explanation": "y"}],
                }
            },
            "span_not_in_text",
        ),
        ({"variant": {"pair_id": "P1", "arm": "B"}}, "variant_b_without_change"),
    ],
)
async def test_content_rules_have_stable_codes(overrides, code):
    admin = await admin_api()
    await admin.fails("POST", "/vignettes", 422, code, json=vignette_body(**overrides))


async def test_the_admin_cannot_choose_the_questions():
    admin = await admin_api()
    body = vignette_body(question_ids=["Q1", "Q2", "Q3"])
    response = await admin.request("POST", "/vignettes", json=body)
    assert response.status_code == 422
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    vignette_id = vignette["id"]
    response = await admin.request(
        "PATCH", f"/vignettes/{vignette_id}", json={"question_ids": ["Q1"]}
    )
    assert response.status_code == 422


async def test_a_missing_whatif_is_refused_even_for_a_draft():
    admin = await admin_api()
    body = vignette_body()
    del body["q4_whatif"]
    await admin.fails("POST", "/vignettes", 422, "q4_without_whatif", json=body)
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    await admin.fails(
        "PATCH",
        f"/vignettes/{vignette['id']}",
        422,
        "q4_without_whatif",
        json={"q4_whatif": "  "},
    )


async def test_an_admin_written_vignette_is_hand_written_by_default():
    admin = await admin_api()
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    assert vignette["design"]["origin"] == "hand_written"
    llm = await admin.ok(
        "POST",
        "/vignettes",
        201,
        json=vignette_body(design={"purpose": "x", "origin": "llm"}),
    )
    assert llm["design"]["origin"] == "llm"


@pytest.mark.parametrize(
    ("overrides", "field", "term"),
    [
        ({"text": VIGNETTE_TEXT + " My ADHD makes this hard."}, "text", "ADHD"),
        ({"text": VIGNETTE_TEXT + " An attention-deficit story."}, "text", "attention-deficit"),
        (
            {"text": VIGNETTE_TEXT + " They put me on Attention Deficit pills."},
            "text",
            "Attention Deficit",
        ),
        ({"text": VIGNETTE_TEXT + " I take ritalin daily."}, "text", "ritalin"),
        ({"q4_whatif": "the writer takes methylphenidate"}, "q4_whatif", "methylphenidate"),
        ({"q4_whatif": "the writer has ADHD"}, "q4_whatif", "ADHD"),
    ],
)
async def test_publishing_refuses_words_that_name_the_construct(overrides, field, term):
    admin = await admin_api()
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body(**overrides))
    vignette_id = vignette["id"]
    error = await admin.fails(
        "POST", f"/vignettes/{vignette_id}/publish", 422, "construct_word_in_text"
    )
    assert error["details"] == {"field": field, "term": term}
    listed = await admin.ok("GET", "/vignettes")
    assert listed[0]["status"] == "draft"


async def test_ordinary_words_that_look_like_the_construct_are_fine():
    admin = await admin_api()
    text = VIGNETTE_TEXT + " I add milk. My medication is a vitamin. Hyperfocus on the add-on."
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body(text=text))
    published = await admin.ok("POST", f"/vignettes/{vignette['id']}/publish")
    assert published["status"] == "published"


async def test_patch_is_checked_against_the_merged_content():
    admin = await admin_api()
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    vignette_id = vignette["id"]
    # The cue quotes stop matching if the text is replaced.
    await admin.fails(
        "PATCH", f"/vignettes/{vignette_id}", 422, "span_not_in_text", json={"text": "new"}
    )
    # A null for a required field is well-formed for PATCH but not for the vignette.
    await admin.fails(
        "PATCH", f"/vignettes/{vignette_id}", 422, "validation_error", json={"text": None}
    )


@pytest.mark.parametrize("text", ["short text", " ".join(["word"] * 251)])
async def test_publish_requires_the_word_range(text):
    admin = await admin_api()
    body = vignette_body(text=text, design={"purpose": "x"})
    vignette = await admin.ok("POST", "/vignettes", 201, json=body)
    await admin.fails(
        "POST",
        f"/vignettes/{vignette['id']}/publish",
        422,
        "word_count_out_of_range",
    )


async def test_only_published_vignettes_can_be_assigned():
    admin = await admin_api()
    expert = await expert_api("e@example.com")
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body())
    await admin.fails(
        "POST",
        f"/vignettes/{vignette['id']}/assignments",
        409,
        "vignette_not_published",
        json={"expert_ids": [expert.user_id]},
    )
    await admin.ok("POST", f"/vignettes/{vignette['id']}/publish")
    await admin.ok("POST", f"/vignettes/{vignette['id']}/retire")
    await admin.fails(
        "POST",
        f"/vignettes/{vignette['id']}/assignments",
        409,
        "vignette_not_published",
        json={"expert_ids": [expert.user_id]},
    )


async def test_retiring_keeps_existing_assignments_working():
    admin = await admin_api()
    expert = await expert_api("e@example.com")
    vignette = await published_vignette(admin)
    [assignment_id] = await assign(admin, vignette, expert)
    await admin.ok("POST", f"/vignettes/{vignette['id']}/retire")
    view = await expert.ok("POST", f"/assignments/{assignment_id}/start")
    assert view["state"] == "in_progress"
    assert DESIGN_SECRET not in str(view)


async def test_publishing_needs_a_patient_summary():
    admin = await admin_api()
    vignette = await admin.ok("POST", "/vignettes", 201, json=vignette_body(patient_summary=""))
    vignette_id = vignette["id"]
    await admin.fails("POST", f"/vignettes/{vignette_id}/publish", 422, "summary_missing")
    await admin.ok("PATCH", f"/vignettes/{vignette_id}", json={"patient_summary": "A student."})
    await admin.ok("POST", f"/vignettes/{vignette_id}/publish")


async def test_design_notes_round_trip_and_purpose_is_optional():
    admin = await admin_api()
    body = vignette_body(design={"notes": "Check the sleep cue."})
    vignette = await admin.ok("POST", "/vignettes", 201, json=body)
    assert vignette["design"]["notes"] == "Check the sleep cue."


async def test_the_questions_come_from_the_server_with_the_q4_placeholder():
    admin = await admin_api()
    questions = await admin.ok("GET", "/vignettes/questions")
    assert [q["id"] for q in questions] == ["Q1", "Q2", "Q3", "Q4", "Q5", "Q6"]
    assert "{whatif}" in questions[3]["text"]
