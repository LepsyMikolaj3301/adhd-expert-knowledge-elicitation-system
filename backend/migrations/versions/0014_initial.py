"""The whole schema.

Revision ID: 0014
Revises:

The id stays 0014, so a database already at 0014 needs no change.

`app` follows the SQLAlchemy models. `chips` (approved answers for retrieval) is plain SQL, since it
uses pgvector types: a frozen copy of scripts/db/chips_schema.sql, where the design is documented.
Changing either takes a new migration. `chips` is never dropped: it holds ingested answers, and on a
database that already has it the statements do nothing.
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0014"
down_revision = None
branch_labels = None
depends_on = None

# In creation order; the downgrade drops them in reverse.
TABLES = (
    "users",
    "audit_events",
    "auth_sessions",
    "invites",
    "vignettes",
    "vignette_versions",
    "assignments",
    "answer_comments",
    "answer_decisions",
    "answer_drafts",
    "answer_findings",
    "answer_votes",
    "jobs",
    "proofread_rounds",
    "review_participants",
    "submissions",
    "answer_revisions",
    "knowledge_units",
)
IMMUTABLE = ("audit_events", "submissions")

CHIPS_DDL = """
CREATE SCHEMA IF NOT EXISTS chips;

CREATE TABLE IF NOT EXISTS chips.experts (
    id text PRIMARY KEY,
    role text
);

CREATE TABLE IF NOT EXISTS chips.vignettes (
    id text NOT NULL, version integer NOT NULL, tier text NOT NULL,
    text text NOT NULL, content_hash text NOT NULL, framing text NOT NULL,
    population text NOT NULL, track text NOT NULL,
    PRIMARY KEY (id, version, tier)
);

CREATE TABLE IF NOT EXISTS chips.elicitation_sessions (
    id text PRIMARY KEY,
    expert_id text NOT NULL REFERENCES chips.experts ON DELETE CASCADE,
    document jsonb NOT NULL,
    created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS chips.cue_keys (
    id bigserial PRIMARY KEY,
    vignette_id text NOT NULL, vignette_version integer NOT NULL, span int4range NOT NULL,
    text text NOT NULL,
    embedding vector(1024) NOT NULL, sparse sparsevec(1048576),
    UNIQUE (vignette_id, vignette_version, span)
);

CREATE TABLE IF NOT EXISTS chips.highlights (
    id text PRIMARY KEY,
    session_id text NOT NULL REFERENCES chips.elicitation_sessions ON DELETE CASCADE,
    vignette_id text NOT NULL, vignette_version integer NOT NULL,
    chip smallint,
    span int4range NOT NULL,
    origin text NOT NULL,
    direction text,
    direction_changed_after_flag boolean NOT NULL DEFAULT false,
    cue_key_id bigint NOT NULL REFERENCES chips.cue_keys
);

CREATE TABLE IF NOT EXISTS chips.answer_sentences (
    id text PRIMARY KEY,
    session_id text NOT NULL REFERENCES chips.elicitation_sessions ON DELETE CASCADE,
    vignette_id text NOT NULL, vignette_version integer NOT NULL,
    question_id text NOT NULL, question_version integer NOT NULL DEFAULT 1,
    idx smallint NOT NULL,
    span int4range NOT NULL,
    targets text[] NOT NULL,
    assigned_by text NOT NULL
);

CREATE TABLE IF NOT EXISTS chips.finding_units (
    id text PRIMARY KEY,
    session_id text NOT NULL REFERENCES chips.elicitation_sessions ON DELETE CASCADE,
    expert_id text NOT NULL,
    vignette_id text NOT NULL, vignette_version integer NOT NULL,
    kind text NOT NULL,
    highlight_id text REFERENCES chips.highlights,
    direction text,
    population text NOT NULL, track text NOT NULL, framing text NOT NULL,
    segmenter jsonb NOT NULL,
    embed_text text NOT NULL,
    embedding vector(1024) NOT NULL, sparse sparsevec(1048576),
    embedding_model text
);

CREATE TABLE IF NOT EXISTS chips.finding_unit_sentences (
    unit_id text REFERENCES chips.finding_units ON DELETE CASCADE,
    sentence_id text REFERENCES chips.answer_sentences ON DELETE CASCADE,
    ord smallint NOT NULL,
    PRIMARY KEY (unit_id, sentence_id)
);

CREATE TABLE IF NOT EXISTS chips.unit_cues (
    unit_id text REFERENCES chips.finding_units ON DELETE CASCADE,
    cue_key_id bigint NOT NULL REFERENCES chips.cue_keys,
    role text NOT NULL,
    PRIMARY KEY (unit_id, cue_key_id, role)
);

CREATE TABLE IF NOT EXISTS chips.review_events (
    session_id text REFERENCES chips.elicitation_sessions ON DELETE CASCADE,
    vignette_id text NOT NULL,
    kind text NOT NULL,
    payload jsonb NOT NULL,
    at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS chips.fragment_groups (
    id bigserial PRIMARY KEY,
    vignette_id text NOT NULL, vignette_version integer NOT NULL,
    span int4range NOT NULL,
    n_answered integer NOT NULL,
    n_attending integer NOT NULL,
    n_toward integer NOT NULL, n_away integer NOT NULL, n_neutral integer NOT NULL,
    n_unclear integer NOT NULL, n_mixed integer NOT NULL,
    label text NOT NULL,
    rule_version integer NOT NULL,
    computed_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS fragment_groups_vignette_idx
    ON chips.fragment_groups (vignette_id, vignette_version);

CREATE TABLE IF NOT EXISTS chips.fragment_group_members (
    group_id bigint NOT NULL REFERENCES chips.fragment_groups ON DELETE CASCADE,
    highlight_id text NOT NULL REFERENCES chips.highlights ON DELETE CASCADE,
    expert_id text NOT NULL,
    PRIMARY KEY (group_id, highlight_id)
);

CREATE INDEX IF NOT EXISTS fragment_group_members_highlight_idx
    ON chips.fragment_group_members (highlight_id);
"""


def upgrade() -> None:
    op.execute("CREATE SEQUENCE app.user_pseudonym_seq")
    op.create_table(
        "users",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("email", sa.String(length=320), nullable=False),
        sa.Column("display_name", sa.String(length=200), nullable=False),
        sa.Column(
            "role",
            sa.Enum(
                "admin",
                "expert",
                name="role",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column("pseudonym", sa.String(length=32), nullable=False),
        sa.Column("password_hash", sa.String(length=255), nullable=True),
        sa.Column("is_active", sa.Boolean(), nullable=False),
        sa.Column("failed_logins", sa.Integer(), nullable=False),
        sa.Column("locked_until", sa.DateTime(timezone=True), nullable=True),
        sa.Column("activity_seen_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("privacy_version", sa.String(length=32), nullable=True),
        sa.Column("privacy_accepted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint("email = lower(email)", name=op.f("ck_users_email_lowercase")),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_users")),
        sa.UniqueConstraint("email", name=op.f("uq_users_email")),
        sa.UniqueConstraint("pseudonym", name=op.f("uq_users_pseudonym")),
        schema="app",
    )
    op.create_table(
        "audit_events",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("actor_id", sa.Uuid(), nullable=True),
        sa.Column("entity_type", sa.String(length=32), nullable=False),
        sa.Column("entity_id", sa.Uuid(), nullable=False),
        sa.Column("action", sa.String(length=64), nullable=False),
        sa.Column("from_state", sa.String(length=32), nullable=True),
        sa.Column("to_state", sa.String(length=32), nullable=True),
        sa.Column("metadata", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column(
            "at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(
            ["actor_id"], ["app.users.id"], name=op.f("fk_audit_events_actor_id_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_audit_events")),
        schema="app",
    )
    op.create_index(
        "ix_audit_events_action_at", "audit_events", ["action", "at"], unique=False, schema="app"
    )
    op.create_index(
        "ix_audit_events_entity",
        "audit_events",
        ["entity_type", "entity_id", "at"],
        unique=False,
        schema="app",
    )
    op.create_table(
        "auth_sessions",
        sa.Column("token_hash", sa.String(length=64), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["app.users.id"],
            name=op.f("fk_auth_sessions_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("token_hash", name=op.f("pk_auth_sessions")),
        schema="app",
    )
    op.create_index(
        op.f("ix_auth_sessions_user_id"), "auth_sessions", ["user_id"], unique=False, schema="app"
    )
    op.create_table(
        "invites",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("token_hash", sa.String(length=64), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("used_at", sa.DateTime(timezone=True), nullable=True),
        sa.ForeignKeyConstraint(
            ["user_id"], ["app.users.id"], name=op.f("fk_invites_user_id_users"), ondelete="CASCADE"
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_invites")),
        sa.UniqueConstraint("token_hash", name=op.f("uq_invites_token_hash")),
        schema="app",
    )
    op.create_index(op.f("ix_invites_user_id"), "invites", ["user_id"], unique=False, schema="app")
    op.create_table(
        "vignettes",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("code", sa.String(length=32), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["app.users.id"], name=op.f("fk_vignettes_created_by_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_vignettes")),
        sa.UniqueConstraint("code", name=op.f("uq_vignettes_code")),
        schema="app",
    )
    op.create_table(
        "vignette_versions",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("vignette_id", sa.Uuid(), nullable=False),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column(
            "status",
            sa.Enum(
                "draft",
                "published",
                "retired",
                name="status",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column("text", sa.Text(), nullable=False),
        sa.Column("content_hash", sa.String(length=64), nullable=False),
        sa.Column("framing", sa.String(length=32), nullable=False),
        sa.Column("q4_whatif", sa.Text(), nullable=True),
        sa.Column("patient_summary", sa.Text(), server_default="", nullable=False),
        sa.Column("variant", postgresql.JSONB(astext_type=sa.Text()), nullable=True),
        sa.Column("design", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column("published_at", sa.DateTime(timezone=True), nullable=True),
        sa.ForeignKeyConstraint(
            ["vignette_id"],
            ["app.vignettes.id"],
            name=op.f("fk_vignette_versions_vignette_id_vignettes"),
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_vignette_versions")),
        sa.UniqueConstraint(
            "vignette_id", "version", name=op.f("uq_vignette_versions_vignette_id_version")
        ),
        schema="app",
    )
    op.create_index(
        op.f("ix_vignette_versions_vignette_id"),
        "vignette_versions",
        ["vignette_id"],
        unique=False,
        schema="app",
    )
    op.create_table(
        "assignments",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("vignette_version_id", sa.Uuid(), nullable=False),
        sa.Column("expert_id", sa.Uuid(), nullable=False),
        sa.Column("assigned_by", sa.Uuid(), nullable=False),
        sa.Column(
            "state",
            sa.Enum(
                "assigned",
                "in_progress",
                "proofreading",
                "proofread_check",
                "peer_review",
                "processing",
                "processing_failed",
                "ingesting",
                "ingestion_failed",
                "ingested",
                "rejected",
                "cancelled",
                name="state",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column("review_round", sa.Integer(), server_default="1", nullable=False),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("submitted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assigned_by"], ["app.users.id"], name=op.f("fk_assignments_assigned_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["expert_id"], ["app.users.id"], name=op.f("fk_assignments_expert_id_users")
        ),
        sa.ForeignKeyConstraint(
            ["vignette_version_id"],
            ["app.vignette_versions.id"],
            name=op.f("fk_assignments_vignette_version_id_vignette_versions"),
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_assignments")),
        schema="app",
    )
    op.create_index(
        op.f("ix_assignments_expert_id"), "assignments", ["expert_id"], unique=False, schema="app"
    )
    op.create_index(
        op.f("ix_assignments_state"), "assignments", ["state"], unique=False, schema="app"
    )
    op.create_index(
        "uq_assignments_active",
        "assignments",
        ["vignette_version_id", "expert_id"],
        unique=True,
        schema="app",
        postgresql_where=sa.text("state <> 'cancelled'"),
    )
    op.create_table(
        "answer_comments",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("review_round", sa.Integer(), nullable=False),
        sa.Column("question_id", sa.String(length=8), nullable=False),
        sa.Column("author_id", sa.Uuid(), nullable=False),
        sa.Column("parent_id", sa.Uuid(), nullable=True),
        sa.Column(
            "stance",
            sa.Enum(
                "support",
                "challenge",
                "question",
                name="stance",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=True,
        ),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_answer_comments_assignment_id_assignments"),
        ),
        sa.ForeignKeyConstraint(
            ["author_id"], ["app.users.id"], name=op.f("fk_answer_comments_author_id_users")
        ),
        sa.ForeignKeyConstraint(
            ["parent_id"],
            ["app.answer_comments.id"],
            name=op.f("fk_answer_comments_parent_id_answer_comments"),
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_answer_comments")),
        schema="app",
    )
    op.create_index(
        "ix_answer_comments_answer",
        "answer_comments",
        ["assignment_id", "review_round"],
        unique=False,
        schema="app",
    )
    op.create_index(
        op.f("ix_answer_comments_author_id"),
        "answer_comments",
        ["author_id"],
        unique=False,
        schema="app",
    )
    op.create_table(
        "answer_decisions",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("review_round", sa.Integer(), nullable=False),
        sa.Column("question_id", sa.String(length=8), nullable=False),
        sa.Column("reviewer_id", sa.Uuid(), nullable=False),
        sa.Column(
            "decision",
            sa.Enum(
                "approve",
                "reject",
                "request_changes",
                name="decision",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column("comment", sa.Text(), nullable=True),
        sa.Column("content_hash", sa.String(length=64), nullable=False),
        sa.Column(
            "decided_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_answer_decisions_assignment_id_assignments"),
        ),
        sa.ForeignKeyConstraint(
            ["reviewer_id"], ["app.users.id"], name=op.f("fk_answer_decisions_reviewer_id_users")
        ),
        sa.PrimaryKeyConstraint(
            "assignment_id", "review_round", "question_id", name=op.f("pk_answer_decisions")
        ),
        schema="app",
    )
    op.create_table(
        "answer_drafts",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("payload", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_answer_drafts_assignment_id_assignments"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("assignment_id", name=op.f("pk_answer_drafts")),
        schema="app",
    )
    op.create_table(
        "answer_findings",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("record", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column("check_outcome", sa.String(length=16), nullable=True),
        sa.Column("classifier", sa.String(length=64), nullable=True),
        sa.Column("prompt", sa.String(length=64), nullable=True),
        sa.Column("findings_version", sa.Integer(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_answer_findings_assignment_id_assignments"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("assignment_id", name=op.f("pk_answer_findings")),
        schema="app",
    )
    op.create_table(
        "answer_votes",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("review_round", sa.Integer(), nullable=False),
        sa.Column("question_id", sa.String(length=8), nullable=False),
        sa.Column("voter_id", sa.Uuid(), nullable=False),
        sa.Column(
            "vote",
            sa.Enum(
                "approve",
                "disapprove",
                name="vote",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_answer_votes_assignment_id_assignments"),
        ),
        sa.ForeignKeyConstraint(
            ["voter_id"], ["app.users.id"], name=op.f("fk_answer_votes_voter_id_users")
        ),
        sa.PrimaryKeyConstraint(
            "assignment_id", "review_round", "question_id", "voter_id", name=op.f("pk_answer_votes")
        ),
        schema="app",
    )
    op.create_table(
        "jobs",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column(
            "kind",
            sa.Enum(
                "proofread",
                "process",
                "ingest",
                "refit",
                name="kind",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column("assignment_id", sa.Uuid(), nullable=True),
        sa.Column(
            "status",
            sa.Enum(
                "queued",
                "running",
                "done",
                "failed",
                name="status",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column("attempts", sa.Integer(), nullable=False),
        sa.Column("locked_until", sa.DateTime(timezone=True), nullable=True),
        sa.Column("last_error", sa.String(length=200), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_jobs_assignment_id_assignments"),
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_jobs")),
        schema="app",
    )
    op.create_index("ix_jobs_claim", "jobs", ["status", "created_at"], unique=False, schema="app")
    op.create_index(
        "uq_jobs_active",
        "jobs",
        ["assignment_id", "kind"],
        unique=True,
        schema="app",
        postgresql_where=sa.text("status IN ('queued', 'running')"),
    )
    op.create_table(
        "proofread_rounds",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("review_round", sa.Integer(), nullable=False),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column("highlights", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("flags", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("passes", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("classifier", sa.String(length=64), nullable=True),
        sa.Column("prompt", sa.String(length=64), nullable=True),
        sa.Column("feedback", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("submitted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_proofread_rounds_assignment_id_assignments"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("assignment_id", "review_round", name=op.f("pk_proofread_rounds")),
        schema="app",
    )
    op.create_table(
        "review_participants",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("expert_id", sa.Uuid(), nullable=False),
        sa.Column(
            "opened_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_review_participants_assignment_id_assignments"),
        ),
        sa.ForeignKeyConstraint(
            ["expert_id"], ["app.users.id"], name=op.f("fk_review_participants_expert_id_users")
        ),
        sa.PrimaryKeyConstraint("assignment_id", "expert_id", name=op.f("pk_review_participants")),
        schema="app",
    )
    op.create_index(
        op.f("ix_review_participants_expert_id"),
        "review_participants",
        ["expert_id"],
        unique=False,
        schema="app",
    )
    op.create_table(
        "submissions",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("payload", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("payload_format", sa.Integer(), nullable=False),
        sa.Column("vignette_hash", sa.String(length=64), nullable=False),
        sa.Column("submitted_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_submissions_assignment_id_assignments"),
        ),
        sa.PrimaryKeyConstraint("assignment_id", name=op.f("pk_submissions")),
        schema="app",
    )
    op.create_table(
        "answer_revisions",
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("review_round", sa.Integer(), nullable=False),
        sa.Column("question_id", sa.String(length=8), nullable=False),
        sa.Column("original", sa.Text(), nullable=False),
        sa.Column("proposed", sa.Text(), nullable=False),
        sa.Column("final", sa.Text(), nullable=False),
        sa.Column("lines", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("dropped", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.ForeignKeyConstraint(
            ["assignment_id", "review_round"],
            ["app.proofread_rounds.assignment_id", "app.proofread_rounds.review_round"],
            name=op.f("fk_answer_revisions_assignment_id_review_round_proofread_rounds"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint(
            "assignment_id", "review_round", "question_id", name=op.f("pk_answer_revisions")
        ),
        schema="app",
    )
    op.create_table(
        "knowledge_units",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("submission_id", sa.Uuid(), nullable=False),
        sa.Column("ordinal", sa.Integer(), nullable=False),
        sa.Column("review_round", sa.Integer(), server_default="1", nullable=False),
        sa.Column("text", sa.Text(), nullable=False),
        sa.Column("content_hash", sa.String(length=64), nullable=False),
        sa.Column("kind", sa.String(length=16), nullable=True),
        sa.Column("highlight_id", sa.String(length=16), nullable=True),
        sa.Column("direction", sa.String(length=16), nullable=True),
        sa.Column("patient_words", sa.Text(), nullable=True),
        sa.Column("sentence_ids", postgresql.ARRAY(sa.String(length=16)), nullable=True),
        sa.Column("context", postgresql.ARRAY(sa.String(length=16)), nullable=True),
        sa.Column("embed_text", sa.Text(), nullable=True),
        sa.Column(
            "status",
            sa.Enum(
                "pending",
                "approved",
                "rejected",
                "ingested",
                "superseded",
                "removed",
                name="status",
                native_enum=False,
                create_constraint=True,
                length=32,
                schema="app",
            ),
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["assignment_id"],
            ["app.assignments.id"],
            name=op.f("fk_knowledge_units_assignment_id_assignments"),
        ),
        sa.ForeignKeyConstraint(
            ["submission_id"],
            ["app.submissions.assignment_id"],
            name=op.f("fk_knowledge_units_submission_id_submissions"),
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_knowledge_units")),
        sa.UniqueConstraint(
            "assignment_id",
            "review_round",
            "ordinal",
            name=op.f("uq_knowledge_units_assignment_id_review_round_ordinal"),
        ),
        schema="app",
    )
    op.create_index(
        op.f("ix_knowledge_units_status"), "knowledge_units", ["status"], unique=False, schema="app"
    )

    op.execute(
        """
        CREATE FUNCTION app.reject_update() RETURNS trigger AS $$
        BEGIN
            RAISE EXCEPTION '% rows are immutable', TG_TABLE_NAME;
        END
        $$ LANGUAGE plpgsql
        """
    )
    for table in IMMUTABLE:
        op.execute(
            f"CREATE TRIGGER {table}_immutable BEFORE UPDATE ON app.{table} "
            "FOR EACH ROW EXECUTE FUNCTION app.reject_update()"
        )

    op.execute("CREATE EXTENSION IF NOT EXISTS vector")
    for statement in CHIPS_DDL.split(";"):  # asyncpg runs one statement per call
        if statement.strip():
            op.execute(statement)


def downgrade() -> None:
    for table in reversed(TABLES):
        op.drop_table(table, schema="app")
    op.execute("DROP FUNCTION app.reject_update()")
    op.execute("DROP SEQUENCE app.user_pseudonym_seq")
