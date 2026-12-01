"""Revising knowledge already in the knowledge base: `knowledge_units.superseded_by` points from a
unit a revision replaced to its counterpart in the new round, and `assignments.ingested_round`
says which round of an assignment is in the knowledge base.

An assignment ingested before this has the round of its last ingested (or since removed) units.

Revision ID: 0016
Revises: 0015
"""

import sqlalchemy as sa
from alembic import op

revision = "0016"
down_revision = "0015"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "knowledge_units",
        sa.Column("superseded_by", sa.Uuid(), nullable=True),
        schema="app",
    )
    op.create_foreign_key(
        "fk_knowledge_units_superseded_by_knowledge_units",
        "knowledge_units",
        "knowledge_units",
        ["superseded_by"],
        ["id"],
        source_schema="app",
        referent_schema="app",
    )
    op.add_column(
        "assignments", sa.Column("ingested_round", sa.Integer(), nullable=True), schema="app"
    )
    op.execute(
        "UPDATE app.assignments a SET ingested_round = COALESCE("
        "(SELECT max(u.review_round) FROM app.knowledge_units u WHERE u.assignment_id = a.id "
        "AND u.status IN ('ingested', 'removed')), a.review_round) "
        "WHERE a.state = 'ingested'"
    )


def downgrade() -> None:
    op.drop_column("assignments", "ingested_round", schema="app")
    op.drop_constraint(
        "fk_knowledge_units_superseded_by_knowledge_units",
        "knowledge_units",
        schema="app",
        type_="foreignkey",
    )
    op.drop_column("knowledge_units", "superseded_by", schema="app")
