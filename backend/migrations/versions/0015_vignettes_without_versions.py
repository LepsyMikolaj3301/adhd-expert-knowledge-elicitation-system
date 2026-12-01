"""A vignette is one text: `app.vignette_versions` goes, its fields move to `app.vignettes`, and an
assignment points at the vignette. Codes come from the sequence `app.vignette_code_seq`.

What moves: the published version of each vignette, or its last version when none is published.
A vignette with versions of different texts can't be merged and stops the migration: make the
other text a vignette of its own first. Versions of the same text are merged, and their
assignments move to the vignette; an expert left with two assignments on one vignette that aren't
cancelled stops it too (cancel one first). In `chips`, a vignette's rows carry version 1 from now
on; a vignette with ingested knowledge on two versions stops the migration.

The downgrade makes every vignette a version 1 again.

Revision ID: 0015
Revises: 0014
"""

from alembic import op
from sqlalchemy import text

revision = "0015"
down_revision = "0014"
branch_labels = None
depends_on = None

CHIPS_TABLES = ("cue_keys", "highlights", "answer_sentences", "finding_units", "fragment_groups")


def _run(script: str) -> None:
    """One statement per call: asyncpg runs no more than one at a time. No `;` in literals here."""
    for statement in script.split(";"):
        if statement.strip() and not all(
            line.strip().startswith("--") or not line.strip() for line in statement.splitlines()
        ):
            op.execute(statement)


def _refuse(query: str, message: str) -> None:
    rows = op.get_bind().execute(text(query)).all()
    if rows:
        found = ", ".join(str(row[0]) for row in rows)
        raise RuntimeError(f"{message}: {found}")


def upgrade() -> None:
    _refuse(
        "SELECT w.code FROM app.vignettes w JOIN app.vignette_versions v ON v.vignette_id = w.id "
        "GROUP BY w.code HAVING count(DISTINCT v.content_hash) > 1",
        "These vignettes have versions with different texts; make each text a vignette of its own",
    )
    _refuse(
        "SELECT w.code || ' / ' || a.expert_id FROM app.assignments a "
        "JOIN app.vignette_versions v ON v.id = a.vignette_version_id "
        "JOIN app.vignettes w ON w.id = v.vignette_id WHERE a.state <> 'cancelled' "
        "GROUP BY w.code, a.expert_id HAVING count(*) > 1",
        "These experts have more than one assignment on one vignette; cancel all but one",
    )
    _refuse(
        "SELECT vignette_id FROM chips.finding_units GROUP BY vignette_id "
        "HAVING count(DISTINCT vignette_version) > 1",
        "These vignettes have knowledge from more than one version in chips",
    )

    _run(
        """
        ALTER TABLE app.vignettes
            ADD COLUMN status varchar(32),
            ADD COLUMN text text,
            ADD COLUMN content_hash varchar(64),
            ADD COLUMN framing varchar(32),
            ADD COLUMN q4_whatif text,
            ADD COLUMN patient_summary text NOT NULL DEFAULT '',
            ADD COLUMN variant jsonb,
            ADD COLUMN design jsonb,
            ADD COLUMN published_at timestamptz;

        UPDATE app.vignettes w SET
            status = v.status, text = v.text, content_hash = v.content_hash, framing = v.framing,
            q4_whatif = v.q4_whatif, patient_summary = v.patient_summary, variant = v.variant,
            design = v.design, published_at = v.published_at
        FROM (
            SELECT DISTINCT ON (vignette_id) *
            FROM app.vignette_versions
            ORDER BY vignette_id, (status = 'published') DESC, version DESC
        ) v
        WHERE v.vignette_id = w.id;

        -- A vignette that never had a version can't be kept: nothing says what it was.
        DELETE FROM app.vignettes WHERE text IS NULL;

        ALTER TABLE app.vignettes
            ALTER COLUMN status SET NOT NULL,
            ALTER COLUMN text SET NOT NULL,
            ALTER COLUMN content_hash SET NOT NULL,
            ALTER COLUMN framing SET NOT NULL,
            ALTER COLUMN design SET NOT NULL,
            ADD CONSTRAINT ck_vignettes_status
                CHECK (status IN ('draft', 'published', 'retired'));

        ALTER TABLE app.assignments ADD COLUMN vignette_id uuid;
        UPDATE app.assignments a SET vignette_id = v.vignette_id
            FROM app.vignette_versions v WHERE v.id = a.vignette_version_id;
        ALTER TABLE app.assignments
            ALTER COLUMN vignette_id SET NOT NULL,
            ADD CONSTRAINT fk_assignments_vignette_id_vignettes
                FOREIGN KEY (vignette_id) REFERENCES app.vignettes (id);
        DROP INDEX app.uq_assignments_active;
        CREATE UNIQUE INDEX uq_assignments_active ON app.assignments (vignette_id, expert_id)
            WHERE state <> 'cancelled';
        ALTER TABLE app.assignments DROP COLUMN vignette_version_id;

        DROP TABLE app.vignette_versions;

        CREATE SEQUENCE app.vignette_code_seq;
        SELECT setval('app.vignette_code_seq', max(substring(code FROM 2)::int))
            FROM app.vignettes WHERE code ~ '^V[0-9]+$' HAVING count(*) > 0;
        """
    )
    for table in CHIPS_TABLES:
        op.execute(f"UPDATE chips.{table} SET vignette_version = 1 WHERE vignette_version <> 1")
    op.execute("UPDATE chips.vignettes SET version = 1 WHERE version <> 1")


def downgrade() -> None:
    _run(
        """
        DROP SEQUENCE app.vignette_code_seq;

        CREATE TABLE app.vignette_versions (
            id uuid NOT NULL CONSTRAINT pk_vignette_versions PRIMARY KEY,
            vignette_id uuid NOT NULL CONSTRAINT fk_vignette_versions_vignette_id_vignettes
                REFERENCES app.vignettes (id),
            version integer NOT NULL,
            status varchar(32) NOT NULL CONSTRAINT ck_vignette_versions_status
                CHECK (status IN ('draft', 'published', 'retired')),
            text text NOT NULL,
            content_hash varchar(64) NOT NULL,
            framing varchar(32) NOT NULL,
            q4_whatif text,
            patient_summary text NOT NULL DEFAULT '',
            variant jsonb,
            design jsonb NOT NULL,
            created_at timestamptz NOT NULL DEFAULT now(),
            published_at timestamptz,
            CONSTRAINT uq_vignette_versions_vignette_id_version UNIQUE (vignette_id, version)
        );
        CREATE INDEX ix_vignette_versions_vignette_id ON app.vignette_versions (vignette_id);

        -- The vignette's id is reused for its version 1: the mapping needs no table.
        INSERT INTO app.vignette_versions (id, vignette_id, version, status, text, content_hash,
            framing, q4_whatif, patient_summary, variant, design, created_at, published_at)
        SELECT id, id, 1, status, text, content_hash, framing, q4_whatif, patient_summary,
            variant, design, created_at, published_at
        FROM app.vignettes;

        ALTER TABLE app.assignments ADD COLUMN vignette_version_id uuid;
        UPDATE app.assignments SET vignette_version_id = vignette_id;
        ALTER TABLE app.assignments
            ALTER COLUMN vignette_version_id SET NOT NULL,
            ADD CONSTRAINT fk_assignments_vignette_version_id_vignette_versions
                FOREIGN KEY (vignette_version_id) REFERENCES app.vignette_versions (id);
        DROP INDEX app.uq_assignments_active;
        CREATE UNIQUE INDEX uq_assignments_active
            ON app.assignments (vignette_version_id, expert_id) WHERE state <> 'cancelled';
        ALTER TABLE app.assignments
            DROP CONSTRAINT fk_assignments_vignette_id_vignettes,
            DROP COLUMN vignette_id;

        ALTER TABLE app.vignettes
            DROP CONSTRAINT ck_vignettes_status,
            DROP COLUMN status,
            DROP COLUMN text,
            DROP COLUMN content_hash,
            DROP COLUMN framing,
            DROP COLUMN q4_whatif,
            DROP COLUMN patient_summary,
            DROP COLUMN variant,
            DROP COLUMN design,
            DROP COLUMN published_at;
        """
    )
