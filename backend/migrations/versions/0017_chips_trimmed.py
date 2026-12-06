"""`chips` keeps only what retrieval and the agreement counts read.

Goes: the tables `vignettes`, `answer_sentences`, `finding_unit_sentences` and `review_events`;
`vignette_version` everywhere (a vignette has one text since 0015); `experts.role`;
`elicitation_sessions.created_at`; `highlights.chip` and `direction_changed_after_flag`;
`finding_units.segmenter` and `embedding_model`; `fragment_groups.rule_version` and `computed_at`;
`fragment_group_members.expert_id`. The sentences stay in `elicitation_sessions.document`.

The downgrade brings the columns back with their defaults (version 1, no role, now) and the tables
empty: what was dropped is not restored.

Revision ID: 0017
Revises: 0016
"""

from alembic import op

revision = "0017"
down_revision = "0016"
branch_labels = None
depends_on = None

UPGRADE = """
DROP TABLE chips.finding_unit_sentences;
DROP TABLE chips.answer_sentences;
DROP TABLE chips.review_events;
DROP TABLE chips.vignettes;

ALTER TABLE chips.experts DROP COLUMN role;
ALTER TABLE chips.elicitation_sessions DROP COLUMN created_at;

ALTER TABLE chips.cue_keys DROP COLUMN vignette_version;
ALTER TABLE chips.cue_keys ADD CONSTRAINT cue_keys_vignette_id_span_key UNIQUE (vignette_id, span);

ALTER TABLE chips.highlights
    DROP COLUMN vignette_version,
    DROP COLUMN chip,
    DROP COLUMN direction_changed_after_flag;

ALTER TABLE chips.finding_units
    DROP COLUMN vignette_version,
    DROP COLUMN segmenter,
    DROP COLUMN embedding_model;

ALTER TABLE chips.fragment_groups
    DROP COLUMN vignette_version,
    DROP COLUMN rule_version,
    DROP COLUMN computed_at;
CREATE INDEX fragment_groups_vignette_idx ON chips.fragment_groups (vignette_id);

ALTER TABLE chips.fragment_group_members DROP COLUMN expert_id
"""

DOWNGRADE = """
ALTER TABLE chips.fragment_group_members ADD COLUMN expert_id text;
UPDATE chips.fragment_group_members m SET expert_id = s.expert_id
    FROM chips.highlights h JOIN chips.elicitation_sessions s ON s.id = h.session_id
    WHERE h.id = m.highlight_id;
ALTER TABLE chips.fragment_group_members ALTER COLUMN expert_id SET NOT NULL;

DROP INDEX chips.fragment_groups_vignette_idx;
ALTER TABLE chips.fragment_groups
    ADD COLUMN vignette_version integer NOT NULL DEFAULT 1,
    ADD COLUMN rule_version integer NOT NULL DEFAULT 1,
    ADD COLUMN computed_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE chips.fragment_groups
    ALTER COLUMN vignette_version DROP DEFAULT,
    ALTER COLUMN rule_version DROP DEFAULT;
CREATE INDEX fragment_groups_vignette_idx
    ON chips.fragment_groups (vignette_id, vignette_version);

ALTER TABLE chips.finding_units
    ADD COLUMN vignette_version integer NOT NULL DEFAULT 1,
    ADD COLUMN segmenter jsonb NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN embedding_model text;
ALTER TABLE chips.finding_units
    ALTER COLUMN vignette_version DROP DEFAULT,
    ALTER COLUMN segmenter DROP DEFAULT;

ALTER TABLE chips.highlights
    ADD COLUMN vignette_version integer NOT NULL DEFAULT 1,
    ADD COLUMN chip smallint,
    ADD COLUMN direction_changed_after_flag boolean NOT NULL DEFAULT false;
ALTER TABLE chips.highlights ALTER COLUMN vignette_version DROP DEFAULT;

ALTER TABLE chips.cue_keys DROP CONSTRAINT cue_keys_vignette_id_span_key;
ALTER TABLE chips.cue_keys ADD COLUMN vignette_version integer NOT NULL DEFAULT 1;
ALTER TABLE chips.cue_keys ALTER COLUMN vignette_version DROP DEFAULT;
ALTER TABLE chips.cue_keys ADD UNIQUE (vignette_id, vignette_version, span);

ALTER TABLE chips.elicitation_sessions ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE chips.elicitation_sessions ALTER COLUMN created_at DROP DEFAULT;
ALTER TABLE chips.experts ADD COLUMN role text;

CREATE TABLE chips.vignettes (
    id text NOT NULL, version integer NOT NULL, tier text NOT NULL,
    text text NOT NULL, content_hash text NOT NULL, framing text NOT NULL,
    population text NOT NULL, track text NOT NULL,
    PRIMARY KEY (id, version, tier)
);

CREATE TABLE chips.answer_sentences (
    id text PRIMARY KEY,
    session_id text NOT NULL REFERENCES chips.elicitation_sessions ON DELETE CASCADE,
    vignette_id text NOT NULL, vignette_version integer NOT NULL,
    question_id text NOT NULL, question_version integer NOT NULL DEFAULT 1,
    idx smallint NOT NULL,
    span int4range NOT NULL,
    targets text[] NOT NULL,
    assigned_by text NOT NULL
);

CREATE TABLE chips.finding_unit_sentences (
    unit_id text REFERENCES chips.finding_units ON DELETE CASCADE,
    sentence_id text REFERENCES chips.answer_sentences ON DELETE CASCADE,
    ord smallint NOT NULL,
    PRIMARY KEY (unit_id, sentence_id)
);

CREATE TABLE chips.review_events (
    session_id text REFERENCES chips.elicitation_sessions ON DELETE CASCADE,
    vignette_id text NOT NULL,
    kind text NOT NULL,
    payload jsonb NOT NULL,
    at timestamptz NOT NULL
)
"""


def _run(script: str) -> None:
    for statement in script.split(";"):  # asyncpg runs one statement per call
        if statement.strip():
            op.execute(statement)


def upgrade() -> None:
    _run(UPGRADE)


def downgrade() -> None:
    _run(DOWNGRADE)
