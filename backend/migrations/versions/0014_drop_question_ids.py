"""`app.vignette_versions.question_ids` goes: every version asks the same Q1-Q6.

The downgrade adds the column back with Q1-Q6 on every row.

Revision ID: 0014
Revises: 0013
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0014"
down_revision = "0013"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.drop_column("vignette_versions", "question_ids", schema="app")


def downgrade() -> None:
    op.add_column(
        "vignette_versions",
        sa.Column(
            "question_ids",
            postgresql.ARRAY(sa.String(length=8)),
            server_default=sa.text("ARRAY['Q1','Q2','Q3','Q4','Q5','Q6']::varchar(8)[]"),
            nullable=False,
        ),
        schema="app",
    )
    op.alter_column("vignette_versions", "question_ids", server_default=None, schema="app")
