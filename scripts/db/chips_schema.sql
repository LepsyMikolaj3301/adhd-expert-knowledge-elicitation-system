-- Tables of notes/new-chips-knowledge.md ("Storage"), in their own schema so that nothing touches
-- the application's tables. {schema} is filled in by load_chips_pg.py (default
-- chips_eval: `chips` itself is the web application's, created by the migrations (0014, then
-- 0017), which hold the same tables; change both together). vector / sparsevec come from the
-- extension in public.
CREATE SCHEMA IF NOT EXISTS {schema};
SET search_path = {schema}, public;

CREATE TABLE IF NOT EXISTS experts (
    id text PRIMARY KEY                        -- <tier>/<expert id>: tiers share expert ids
);

CREATE TABLE IF NOT EXISTS elicitation_sessions (
    id text PRIMARY KEY,                       -- <tier>/<session id>
    expert_id text NOT NULL REFERENCES experts ON DELETE CASCADE,
    document jsonb NOT NULL                    -- the findings record: highlights, sentences, units
);

-- one cue key per distinct vignette span, shared across experts (and tiers: same vignettes)
CREATE TABLE IF NOT EXISTS cue_keys (
    id bigserial PRIMARY KEY,
    vignette_id text NOT NULL, span int4range NOT NULL,
    text text NOT NULL,
    embedding vector(1024) NOT NULL, sparse sparsevec(1048576),
    UNIQUE (vignette_id, span)
);

CREATE TABLE IF NOT EXISTS highlights (
    id text PRIMARY KEY,                       -- <session>-<vignette>-h<chip> | -i<n> (implicit)
    session_id text NOT NULL REFERENCES elicitation_sessions ON DELETE CASCADE,
    vignette_id text NOT NULL,
    span int4range NOT NULL,
    origin text NOT NULL,                      -- expert | implicit
    direction text,                            -- toward | away | neutral | unclear; NULL for implicit
    cue_key_id bigint NOT NULL REFERENCES cue_keys
);

CREATE TABLE IF NOT EXISTS finding_units (
    id text PRIMARY KEY,
    session_id text NOT NULL REFERENCES elicitation_sessions ON DELETE CASCADE,
    expert_id text NOT NULL,
    vignette_id text NOT NULL,
    kind text NOT NULL,                        -- fragment | case
    highlight_id text REFERENCES highlights,   -- NULL for case units
    direction text,
    population text NOT NULL, track text NOT NULL, framing text NOT NULL,
    embed_text text NOT NULL,                  -- I1
    embedding vector(1024) NOT NULL, sparse sparsevec(1048576)
);

CREATE TABLE IF NOT EXISTS unit_cues (
    unit_id text REFERENCES finding_units ON DELETE CASCADE,
    cue_key_id bigint NOT NULL REFERENCES cue_keys,
    role text NOT NULL,                        -- cue | context
    PRIMARY KEY (unit_id, cue_key_id, role)
);

-- Where experts agree (derived: recomputed per vignette by app.knowledge.agreement, rules in
-- expert_knowledge_core.agreement). A group is the highlights of different experts that overlap
-- by IoU >= 0.5, chained. Source of truth stays `highlights`; nothing here is ever edited by hand.
CREATE TABLE IF NOT EXISTS fragment_groups (
    id bigserial PRIMARY KEY,
    vignette_id text NOT NULL,
    span int4range NOT NULL,                   -- union of the members' spans
    n_answered integer NOT NULL,               -- experts with units for this vignette
    n_attending integer NOT NULL,              -- experts who marked the passage (each once)
    n_toward integer NOT NULL, n_away integer NOT NULL, n_neutral integer NOT NULL,
    n_unclear integer NOT NULL, n_mixed integer NOT NULL,   -- experts per direction; mixed = self-contradicting
    label text NOT NULL                        -- single | split | agreed | leaning
);
CREATE INDEX IF NOT EXISTS fragment_groups_vignette_idx ON fragment_groups (vignette_id);

CREATE TABLE IF NOT EXISTS fragment_group_members (
    group_id bigint NOT NULL REFERENCES fragment_groups ON DELETE CASCADE,
    highlight_id text NOT NULL REFERENCES highlights ON DELETE CASCADE,
    PRIMARY KEY (group_id, highlight_id)
);
CREATE INDEX IF NOT EXISTS fragment_group_members_highlight_idx ON fragment_group_members (highlight_id);
