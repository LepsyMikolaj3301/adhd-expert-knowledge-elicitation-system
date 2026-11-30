"""The unit review tables go: `app.unit_decisions`, `app.unit_comments`, `app.submission_votes`.

Since 0006 reviewers vote on answers (`answer_comments`, `answer_votes`, `answer_decisions`); these
three tables had no models and nothing read them.

The downgrade recreates them empty: their rows are not restored.

Revision ID: 0013
Revises: 0012
"""

from alembic import op

revision = "0013"
down_revision = "0012"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("DROP TABLE IF EXISTS app.unit_decisions, app.unit_comments, app.submission_votes")


# One statement per execute: asyncpg runs each as a prepared statement.
DOWNGRADE = (
    """
        CREATE TABLE app.unit_decisions (
            id uuid NOT NULL,
            unit_id uuid NOT NULL,
            reviewer_id uuid NOT NULL,
            stage varchar(32) NOT NULL,
            decision varchar(32) NOT NULL,
            comment text,
            unit_content_hash varchar(64) NOT NULL,
            decided_at timestamptz DEFAULT now() NOT NULL,
            CONSTRAINT pk_unit_decisions PRIMARY KEY (id),
            CONSTRAINT uq_unit_decisions_unit_id_reviewer_id_stage
                UNIQUE (unit_id, reviewer_id, stage),
            CONSTRAINT ck_unit_decisions_decision
                CHECK (decision IN ('approve', 'reject', 'request_changes')),
            CONSTRAINT ck_unit_decisions_stage CHECK (stage IN ('admin', 'peer')),
            CONSTRAINT fk_unit_decisions_reviewer_id_users
                FOREIGN KEY (reviewer_id) REFERENCES app.users (id),
            CONSTRAINT fk_unit_decisions_unit_id_knowledge_units
                FOREIGN KEY (unit_id) REFERENCES app.knowledge_units (id)
        )
    """,
    """
        CREATE TABLE app.unit_comments (
            id uuid NOT NULL,
            unit_id uuid NOT NULL,
            author_id uuid NOT NULL,
            parent_id uuid,
            stance varchar(32),
            body text NOT NULL,
            created_at timestamptz DEFAULT now() NOT NULL,
            CONSTRAINT pk_unit_comments PRIMARY KEY (id),
            CONSTRAINT ck_unit_comments_stance
                CHECK (stance IN ('support', 'challenge', 'question')),
            CONSTRAINT fk_unit_comments_author_id_users
                FOREIGN KEY (author_id) REFERENCES app.users (id),
            CONSTRAINT fk_unit_comments_parent_id_unit_comments
                FOREIGN KEY (parent_id) REFERENCES app.unit_comments (id),
            CONSTRAINT fk_unit_comments_unit_id_knowledge_units
                FOREIGN KEY (unit_id) REFERENCES app.knowledge_units (id)
        )
    """,
    "CREATE INDEX ix_unit_comments_unit_id ON app.unit_comments (unit_id)",
    "CREATE INDEX ix_unit_comments_author_id ON app.unit_comments (author_id)",
    """
        CREATE TABLE app.submission_votes (
            assignment_id uuid NOT NULL,
            review_round integer NOT NULL,
            voter_id uuid NOT NULL,
            vote varchar(32) NOT NULL,
            created_at timestamptz DEFAULT now() NOT NULL,
            updated_at timestamptz DEFAULT now() NOT NULL,
            CONSTRAINT pk_submission_votes PRIMARY KEY (assignment_id, review_round, voter_id),
            CONSTRAINT ck_submission_votes_vote CHECK (vote IN ('accept', 'decline')),
            CONSTRAINT fk_submission_votes_assignment_id_assignments
                FOREIGN KEY (assignment_id) REFERENCES app.assignments (id),
            CONSTRAINT fk_submission_votes_voter_id_users
                FOREIGN KEY (voter_id) REFERENCES app.users (id)
        )
    """,
)


def downgrade() -> None:
    for statement in DOWNGRADE:
        op.execute(statement)
