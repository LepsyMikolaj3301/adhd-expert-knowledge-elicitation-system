"""`app` keeps only what the application writes and reads.

Goes: `submissions.payload_format`, `vignette_hash` and `submitted_at`, and the payload keys
`vignette_code`, `vignette_version`, `expert_pseudonym`, `started_at` and `submitted_at`;
`vignettes.content_hash` and `created_by`; `assignments.assigned_by` and `created_at`;
`answer_findings.version`, `check_outcome`, `findings_version`, `classifier`, `prompt`,
`created_at` and `updated_at`, and `corrections` in its record; `answer_decisions.content_hash` and
`reviewer_id`; `knowledge_units.submission_id`; `proofread_rounds.created_at` and `updated_at`;
`review_participants.opened_at`; `auth_sessions.created_at`. The unit statuses `pending` and
`rejected` are no longer values: units in them (cut before the units were approved with their
answers) are deleted, and so are the findings of assignments left without a unit.

`knowledge_units.kind`, `sentence_ids`, `context` and `embed_text` become NOT NULL (a unit left with
none of them stops the migration), and `review_round` loses its default. Comments, votes and
decisions now point at the answer they are about (`answer_revisions`), and units at their round
(`proofread_rounds`).

The downgrade brings the columns back with what can be derived: hashes recomputed from the texts,
`assigned_by`, `created_by` and `reviewer_id` from the audit trail (else the first admin),
`classifier` and `prompt` from the unit's round, timestamps from the audit trail or now. The deleted
units, and the answer's own `corrections`, are not restored.

Revision ID: 0018
Revises: 0017
"""

from alembic import op
from sqlalchemy import text

revision = "0018"
down_revision = "0017"
branch_labels = None
depends_on = None

PAYLOAD_KEYS = (
    "vignette_code",
    "vignette_version",
    "expert_pseudonym",
    "started_at",
    "submitted_at",
)
FIRST_ADMIN = "(SELECT id FROM app.users WHERE role = 'admin' ORDER BY created_at LIMIT 1)"
ANSWER_REFS = (
    ("answer_comments", "fk_answer_comments_answer"),
    ("answer_votes", "fk_answer_votes_answer"),
    ("answer_decisions", "fk_answer_decisions_answer"),
)


def _run(script: str) -> None:
    """One statement per call: asyncpg runs no more than one at a time. No `;` in literals here."""
    for statement in script.split(";"):
        if statement.strip():
            op.execute(statement)


def upgrade() -> None:
    _run(
        """
        DELETE FROM app.knowledge_units WHERE status IN ('pending', 'rejected');
        DELETE FROM app.answer_findings f WHERE NOT EXISTS
            (SELECT 1 FROM app.knowledge_units u WHERE u.assignment_id = f.assignment_id);
        UPDATE app.answer_findings SET record = record - 'corrections'
        """
    )
    nulls = (
        op.get_bind()
        .execute(
            text(
                "SELECT count(*) FROM app.knowledge_units WHERE kind IS NULL "
                "OR sentence_ids IS NULL OR context IS NULL OR embed_text IS NULL"
            )
        )
        .scalar()
    )
    if nulls:
        raise RuntimeError(f"{nulls} units have no kind, sentences, context or embedded text")

    op.execute("ALTER TABLE app.submissions DISABLE TRIGGER submissions_immutable")
    strip = "".join(f" - '{key}'" for key in PAYLOAD_KEYS)
    op.execute(f"UPDATE app.submissions SET payload = payload{strip}")
    op.execute("ALTER TABLE app.submissions ENABLE TRIGGER submissions_immutable")

    _run(
        """
        ALTER TABLE app.submissions
            DROP COLUMN payload_format, DROP COLUMN vignette_hash, DROP COLUMN submitted_at;
        ALTER TABLE app.vignettes DROP COLUMN content_hash, DROP COLUMN created_by;
        ALTER TABLE app.assignments DROP COLUMN assigned_by, DROP COLUMN created_at;
        ALTER TABLE app.answer_findings
            DROP COLUMN version, DROP COLUMN check_outcome, DROP COLUMN findings_version,
            DROP COLUMN classifier, DROP COLUMN prompt,
            DROP COLUMN created_at, DROP COLUMN updated_at;
        ALTER TABLE app.answer_decisions DROP COLUMN content_hash, DROP COLUMN reviewer_id;
        ALTER TABLE app.proofread_rounds DROP COLUMN created_at, DROP COLUMN updated_at;
        ALTER TABLE app.review_participants DROP COLUMN opened_at;
        ALTER TABLE app.auth_sessions DROP COLUMN created_at;

        ALTER TABLE app.knowledge_units
            DROP COLUMN submission_id,
            DROP CONSTRAINT ck_knowledge_units_status,
            ADD CONSTRAINT ck_knowledge_units_status
                CHECK (status IN ('approved', 'ingested', 'superseded', 'removed')),
            ALTER COLUMN kind SET NOT NULL,
            ALTER COLUMN sentence_ids SET NOT NULL,
            ALTER COLUMN context SET NOT NULL,
            ALTER COLUMN embed_text SET NOT NULL,
            ALTER COLUMN review_round DROP DEFAULT;
        ALTER TABLE app.knowledge_units ADD CONSTRAINT fk_knowledge_units_round
            FOREIGN KEY (assignment_id, review_round)
            REFERENCES app.proofread_rounds (assignment_id, review_round)
        """
    )
    for table, name in ANSWER_REFS:
        op.execute(
            f"ALTER TABLE app.{table} ADD CONSTRAINT {name} "
            "FOREIGN KEY (assignment_id, review_round, question_id) "
            "REFERENCES app.answer_revisions (assignment_id, review_round, question_id)"
        )


def downgrade() -> None:
    for table, name in ANSWER_REFS:
        op.execute(f"ALTER TABLE app.{table} DROP CONSTRAINT {name}")
    _run(
        f"""
        ALTER TABLE app.knowledge_units DROP CONSTRAINT fk_knowledge_units_round;
        ALTER TABLE app.knowledge_units
            DROP CONSTRAINT ck_knowledge_units_status,
            ADD CONSTRAINT ck_knowledge_units_status CHECK (status IN
                ('pending', 'approved', 'rejected', 'ingested', 'superseded', 'removed')),
            ALTER COLUMN kind DROP NOT NULL,
            ALTER COLUMN sentence_ids DROP NOT NULL,
            ALTER COLUMN context DROP NOT NULL,
            ALTER COLUMN embed_text DROP NOT NULL,
            ALTER COLUMN review_round SET DEFAULT 1,
            ADD COLUMN submission_id uuid;
        UPDATE app.knowledge_units SET submission_id = assignment_id;
        ALTER TABLE app.knowledge_units
            ALTER COLUMN submission_id SET NOT NULL,
            ADD CONSTRAINT fk_knowledge_units_submission_id_submissions
                FOREIGN KEY (submission_id) REFERENCES app.submissions (assignment_id);

        ALTER TABLE app.auth_sessions ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
        ALTER TABLE app.review_participants
            ADD COLUMN opened_at timestamptz NOT NULL DEFAULT now();
        ALTER TABLE app.proofread_rounds
            ADD COLUMN created_at timestamptz NOT NULL DEFAULT now(),
            ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();

        ALTER TABLE app.answer_decisions
            ADD COLUMN reviewer_id uuid, ADD COLUMN content_hash varchar(64);
        UPDATE app.answer_decisions d SET
            reviewer_id = COALESCE((SELECT e.actor_id FROM app.audit_events e
                WHERE e.entity_type = 'assignment' AND e.entity_id = d.assignment_id
                AND e.action IN ('approve_answers', 'request_changes', 'reject_all_answers')
                AND e.actor_id IS NOT NULL ORDER BY e.at DESC LIMIT 1), {FIRST_ADMIN}),
            content_hash = encode(sha256(convert_to(r.final || E'\\n\\n' || COALESCE((
                SELECT string_agg(array_to_string(
                    ARRAY(SELECT jsonb_array_elements_text(l.line -> 'targets')), ','), E'\\n'
                    ORDER BY l.ord)
                FROM jsonb_array_elements(r.lines) WITH ORDINALITY AS l(line, ord)), ''),
                'UTF8')), 'hex')
        FROM app.answer_revisions r
        WHERE (r.assignment_id, r.review_round, r.question_id)
            = (d.assignment_id, d.review_round, d.question_id);
        ALTER TABLE app.answer_decisions
            ALTER COLUMN reviewer_id SET NOT NULL,
            ALTER COLUMN content_hash SET NOT NULL,
            ADD CONSTRAINT fk_answer_decisions_reviewer_id_users
                FOREIGN KEY (reviewer_id) REFERENCES app.users (id);

        ALTER TABLE app.answer_findings
            ADD COLUMN version integer NOT NULL DEFAULT 1,
            ADD COLUMN check_outcome varchar(16) NOT NULL DEFAULT 'completed',
            ADD COLUMN findings_version integer,
            ADD COLUMN classifier varchar(64),
            ADD COLUMN prompt varchar(64),
            ADD COLUMN created_at timestamptz NOT NULL DEFAULT now(),
            ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
        UPDATE app.answer_findings SET
            record = record || '{{"corrections": []}}'::jsonb,
            findings_version = COALESCE((record ->> 'version')::int, 1);
        UPDATE app.answer_findings f SET classifier = r.classifier, prompt = r.prompt
        FROM app.proofread_rounds r
        WHERE r.assignment_id = f.assignment_id
            AND r.review_round = COALESCE((f.record ->> 'review_round')::int, 1);
        ALTER TABLE app.answer_findings
            ALTER COLUMN version DROP DEFAULT,
            ALTER COLUMN check_outcome DROP DEFAULT,
            ALTER COLUMN findings_version SET NOT NULL;
        ALTER TABLE app.answer_findings ALTER COLUMN check_outcome DROP NOT NULL;

        ALTER TABLE app.assignments
            ADD COLUMN assigned_by uuid,
            ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
        UPDATE app.assignments a SET
            assigned_by = COALESCE((SELECT e.actor_id FROM app.audit_events e
                WHERE e.entity_type = 'assignment' AND e.entity_id = a.id
                AND e.action = 'assigned' AND e.actor_id IS NOT NULL
                ORDER BY e.at LIMIT 1), {FIRST_ADMIN}),
            created_at = COALESCE((SELECT min(e.at) FROM app.audit_events e
                WHERE e.entity_type = 'assignment' AND e.entity_id = a.id), a.created_at);
        ALTER TABLE app.assignments
            ALTER COLUMN assigned_by SET NOT NULL,
            ADD CONSTRAINT fk_assignments_assigned_by_users
                FOREIGN KEY (assigned_by) REFERENCES app.users (id);

        ALTER TABLE app.vignettes
            ADD COLUMN content_hash varchar(64), ADD COLUMN created_by uuid;
        UPDATE app.vignettes v SET
            content_hash = encode(sha256(convert_to(v.text, 'UTF8')), 'hex'),
            created_by = COALESCE((SELECT e.actor_id FROM app.audit_events e
                WHERE e.entity_type = 'vignette' AND e.entity_id = v.id
                AND e.action = 'vignette_created' AND e.actor_id IS NOT NULL
                ORDER BY e.at LIMIT 1), {FIRST_ADMIN});
        ALTER TABLE app.vignettes
            ALTER COLUMN content_hash SET NOT NULL,
            ALTER COLUMN created_by SET NOT NULL,
            ADD CONSTRAINT fk_vignettes_created_by_users
                FOREIGN KEY (created_by) REFERENCES app.users (id);

        ALTER TABLE app.submissions
            ADD COLUMN payload_format integer NOT NULL DEFAULT 2,
            ADD COLUMN vignette_hash varchar(64),
            ADD COLUMN submitted_at timestamptz;
        ALTER TABLE app.submissions ALTER COLUMN payload_format DROP DEFAULT;
        ALTER TABLE app.submissions DISABLE TRIGGER submissions_immutable
        """
    )
    iso = "'YYYY-MM-DD\"T\"HH24:MI:SS.US+00:00'"
    op.execute(
        f"""
        UPDATE app.submissions s SET
            vignette_hash = v.content_hash,
            submitted_at = COALESCE(a.submitted_at, now()),
            payload = s.payload || jsonb_build_object(
                'vignette_code', v.code,
                'vignette_version', 1,
                'expert_pseudonym', u.pseudonym,
                'started_at', to_char(a.started_at AT TIME ZONE 'UTC', {iso}),
                'submitted_at', to_char(COALESCE(a.submitted_at, now()) AT TIME ZONE 'UTC', {iso}))
        FROM app.assignments a
        JOIN app.vignettes v ON v.id = a.vignette_id
        JOIN app.users u ON u.id = a.expert_id
        WHERE a.id = s.assignment_id
        """
    )
    _run(
        """
        ALTER TABLE app.submissions ENABLE TRIGGER submissions_immutable;
        ALTER TABLE app.submissions
            ALTER COLUMN vignette_hash SET NOT NULL, ALTER COLUMN submitted_at SET NOT NULL
        """
    )
