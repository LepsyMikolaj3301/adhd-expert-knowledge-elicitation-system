---
title: Runtime and deployment
diataxis: reference
---

# Runtime and deployment

Language: **English** · [Polski](../../pl/reference/runtime-and-deploy.md)

This page maps the files that run the stack: the local compose file and the Azure VM compose file, the Dockerfiles, the backend package metadata, the database setup and migrations, the prompt loader and prompt files, and the scripts under `scripts/`.

## Local stack: `docker-compose.yml`

### Services

| Service | Profile | Image or build | Host ports | Role |
|---|---|---|---|---|
| `ollama` | none | `ollama/ollama:latest` | `127.0.0.1:11434` | LLM server; models volume is `${OLLAMA_DATA_PATH:-ollama-data}`; GPU reservation (`driver: nvidia`, `count: all`) is active in the file |
| `languagetool` | none | `erikvl87/languagetool:6.8` | `127.0.0.1:8010` | Grammar checker; `Java_Xms` 512m, `Java_Xmx` 1g |
| `postgres` | none | `pgvector/pgvector:pg16` | `5432` | Database; data in the `postgres-data` volume; healthcheck `pg_isready` |
| `dev` | none | build `.devcontainer/Dockerfile` | none | Dev workspace, `command: sleep infinity`, repo mounted at `/workspace`, GPU reservation, `PYTHONPATH=/workspace/backend` |
| `pgadmin` | `tools` | `dpage/pgadmin4:latest` | `${PGADMIN_HOST_PORT:-5050}` -> 80 | Postgres web UI; server mode off, master password off |
| `migrate` | `app` | build `backend/Dockerfile` | none | One-shot `alembic upgrade head`; waits for healthy `postgres` |
| `rag-backend` | `app` | build `backend/Dockerfile` | `8000` | API; waits for `postgres` healthy, `migrate` completed, `ollama` started |
| `worker` | `app` | build `backend/Dockerfile` | none | `python -m app.jobs.worker`; mounts `./prompts` at `/workspace/prompts` and `./config` at `/workspace/config`, both read-only; waits for `postgres`, `migrate`, `ollama`, `languagetool` |
| `frontend` | `app` | build `./frontend`, target `dev` | `5173` | Vite dev server; `VITE_API_PROXY_TARGET=http://rag-backend:8000`; `node_modules` in a named volume |
| `playwright` | `browser` | `mcr.microsoft.com/playwright/mcp:latest` | none (`expose: 8931`) | Headless browser for Playwright MCP; command `--host 0.0.0.0 --port 8931 --allowed-hosts *` |
| `frontend-preview` | `preview` | build `./frontend` with `infra/frontend.Dockerfile` | `8080` | Production nginx image; `PORT=8080`, `API_UPSTREAM_URL=http://rag-backend:8000`, `API_HOST=rag-backend` |

Named volumes: `frontend-node-modules`, `ollama-data`, `postgres-data`, `pgadmin-data`, `uv-cache`, `hf-cache`, `claude-config`.

### Start commands

| Command | Starts |
|---|---|
| `docker compose up -d` | `ollama`, `languagetool`, `postgres`, `dev` |
| `docker compose --profile app up` | adds `migrate`, `rag-backend`, `worker`, `frontend` |
| `docker compose --profile tools up -d pgadmin` | adds `pgadmin` |
| `docker compose --profile app --profile browser up -d` | adds `playwright` |
| `docker compose --profile preview up -d --build frontend-preview` | `frontend-preview` (it looks the backend up per request; nothing orders the start) |

For a walk-through, see [Run the stack locally](../tutorials/run-the-stack-locally.md).

## Azure VM stack: `infra/azure/docker-compose.yml`

The stack runs without Ollama and LanguageTool: the backend reaches them on the machine at `PC_HOST` (`http://${PC_HOST}:11434` and `http://${PC_HOST}:8010`). The memory limits add up to about 2 GB, sized for a 4 GB VM.

| Service | Profile | Image | Ports | Limits | Health check |
|---|---|---|---|---|---|
| `caddy` | none | `caddy:2-alpine` | `80`, `443` | 64m, 0.5 CPU | none; waits for healthy `frontend` |
| `frontend` | none | `${REGISTRY}/frontend:${IMAGE_TAG:-latest}` | none published | 64m, 0.5 CPU | `wget` on `http://127.0.0.1:8080/healthz` every 15 s |
| `rag-backend` | none | `${REGISTRY}/backend:${IMAGE_TAG:-latest}` | none published | 512m, 1.0 CPU | Python `urlopen` on `http://127.0.0.1:8000/api/v1/health` every 15 s |
| `worker` | none | same backend image; command `python -m app.jobs.worker` | none | 512m, 1.0 CPU | passes while `/tmp/worker-alive` was modified within 60 s |
| `migrate` | none | same backend image; command `alembic upgrade head` | none | 384m | none; `restart: "no"` |
| `postgres` | none | `pgvector/pgvector:pg16` | none published | 768m, 1.0 CPU | `pg_isready -U rag -d rag` every 5 s |
| `cli` | `tools` | same backend image; entrypoint `python -m app.cli` | none | 384m | none; mounts `./import` at `/import` read-only |

- `rag-backend` and `worker` wait for `postgres` healthy and `migrate` completed; `migrate` waits for `postgres` healthy.
- Postgres starts with `shared_buffers=128MB`, `max_connections=30`, `work_mem=8MB`.
- The shared `logging` anchor (json-file, `max-size` 10m, `max-file` 3) applies to all seven services: `caddy`, `frontend` and `postgres` set it directly, `rag-backend`, `worker`, `migrate` and `cli` inherit it from `x-backend`.
- Volumes: `postgres-data`, `caddy-data` (the TLS certificate), `caddy-config`.
- The one-shot commands of `cli` are `create-admin`, `import-vignettes` and `recompute-agreement`; the compose file comments show `docker compose --profile tools run --rm cli create-admin --email ... --name ...` and `... cli import-vignettes --dir /import/vignettes --whatifs /import/chip_whatifs.json --admin-email ...`. The commands themselves are listed in [Backend core API](backend-core-api.md).

Environment of the backend-image services (`x-backend`):

| Variable | Value |
|---|---|
| `DATABASE_URL` | `postgresql://rag:${POSTGRES_PASSWORD}@postgres:5432/rag` |
| `ENVIRONMENT` | `${ENVIRONMENT:-production}` |
| `COOKIE_SECURE` | `${COOKIE_SECURE:-true}` |
| `SESSION_TTL_HOURS` | `${SESSION_TTL_HOURS:-12}` |
| `OLLAMA_BASE_URL` | `http://${PC_HOST}:11434` |
| `LANGUAGETOOL_URL` | `http://${PC_HOST}:8010` |
| `CLASSIFIER_MODEL`, `ENHANCE_MODEL` | `${...:-qwen3.5:9b}` |
| `REQUIRE_COMPUTE` | `"true"` (fixed in the file) |

`frontend` receives `PORT=8080`, `API_UPSTREAM_URL=http://rag-backend:8000` and `API_HOST=rag-backend`.

### `infra/azure/Caddyfile`

Site address `{$DOMAIN}`; directives `encode gzip` and `reverse_proxy frontend:8080`. Caddy requests the TLS certificate itself; the comment states that ports 80 and 443 must be open to the internet.

### `infra/azure/env.example`

| Key | Value in the template |
|---|---|
| `DOMAIN` | empty; the public name of the VM |
| `REGISTRY` | `ghcr.io/owner/repo` |
| `IMAGE_TAG` | `latest` |
| `PC_HOST` | empty; Tailscale IP of the PC that runs Ollama and LanguageTool |
| `POSTGRES_PASSWORD` | empty |
| `CLASSIFIER_MODEL`, `ENHANCE_MODEL` | `qwen3.5:9b` |
| `ENVIRONMENT`, `COOKIE_SECURE`, `SESSION_TTL_HOURS` | `production`, `true`, `12` |

### VM scripts

| Script | Runs on | What it does |
|---|---|---|
| `infra/azure/vm.sh start\|stop\|status` | developer PC (needs `az`, logged in) | `az vm start`, `az vm deallocate` or only the power-state query for VM `rag-vm` in resource group `rag-rg`, subscription named `Azure for Students`; prints `rag-vm: <state>` |
| `infra/azure/setup-vm.sh` | the VM, as root | Adds a 2 GB `/swapfile` and `vm.swappiness=10`; installs Docker and Tailscale if missing; installs `unattended-upgrades` and `anacron`; creates `/opt/rag` and `/opt/rag/import`; copies `docker-compose.yml`, `Caddyfile`, `env.example`, `deploy.sh`, `backup.sh` there; links `/opt/rag/backup.sh` to `/etc/cron.daily/rag-backup` |
| `infra/azure/deploy.sh [IMAGE_TAG]` | the VM, in `/opt/rag` | Requires `.env`; with a tag matching `^[A-Za-z0-9._-]+$` writes `IMAGE_TAG` to `.env`; runs `docker compose pull --quiet`, then `docker compose up -d --remove-orphans`; waits up to 180 s each for `rag-backend`, `worker` and `frontend` to be healthy (prints the last 40 log lines on failure); runs `docker image prune -f`; prints `docker compose ps` |
| `infra/azure/backup.sh` | the VM, as root (daily) | Runs `docker compose exec -T postgres pg_dump -U rag -Fc rag` in `${RAG_DIR:-/opt/rag}` to `/var/backups/rag/rag-<date>.dump` (directory mode 700); logs to the journal tag `rag-backup`; deletes `rag-*.dump` older than 7 days |
| `infra/ts-serve.sh up [service...]\|fix\|status` | developer PC (WSL) | Resets `tailscale serve`, runs `docker compose up -d` (recreates `ollama` and `languagetool` when they do not answer on `127.0.0.1`), waits until `:11434/api/version` and `:8010/v2/languages` answer, then serves TCP ports 11434 and 8010 with `tailscale serve --bg --tcp`; `fix` recreates the two services and serves again; `status` prints `tailscale serve status` and the HTTP code of each local port |

For the step sequence, see [How to deploy to the Azure VM](../how-to/deploy-to-azure-vm.md).

## Images

| File | Base | Build context | Notes |
|---|---|---|---|
| `backend/Dockerfile` | `python:3.12-slim` | repo root | Dev image: apt packages `git`, `ca-certificates`, `tesseract-ocr` (`eng`, `pol`), `libgl1`, `libglib2.0-0`; `uv sync --frozen --package rag-backend --no-default-groups` into `/opt/venv`; user `vscode` (uid 1000); copies `backend`, `prompts`, `config`; `EXPOSE 8000`; `CMD uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload` |
| `infra/backend.Dockerfile` | `python:${PYTHON_VERSION}-slim` (3.12) | repo root | Production API image, two stages; `uv sync ... --no-editable`; system user `app`; `ENVIRONMENT=production`, `PORT=8000`; `CMD` runs uvicorn on `${PORT}` with `--proxy-headers --forwarded-allow-ips='*'`, no reload; migrations are not run in the image |
| `frontend/Dockerfile` | `node:${NODE_VERSION}-slim` (24) | `frontend/` | Dev image, stage `dev`; user `node`; `EXPOSE 5173`; `CMD npm install && exec npm run dev` |
| `infra/frontend.Dockerfile` | build `node:${NODE_VERSION}-slim` (24), run `nginx:1.28-alpine` | `frontend/` | `npm ci`, `npm run build`; copies `nginx/default.conf.template` and `dist`; defaults `PORT=8080`, `API_UPSTREAM_URL=http://rag-backend:8000`, `API_HOST=rag-backend`, `NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1` |

`docker build -f infra/backend.Dockerfile -t rag-backend .` builds the production API image; `docker build -f infra/frontend.Dockerfile -t rag-frontend frontend/` builds the production web image. Both commands are written in the Dockerfile headers.

## Python packaging

| File | Content |
|---|---|
| `backend/pyproject.toml` | Package `rag-backend` 0.1.0, `requires-python >=3.12`, `[tool.uv] package = false`; dependencies `fastapi>=0.115`, `uvicorn[standard]>=0.32`, `asyncpg>=0.30`, `pgvector>=0.3`, `pydantic-settings>=2.6`, `httpx>=0.27`, `numpy>=2.0`, `sqlalchemy[asyncio]>=2.0`, `alembic>=1.14`, `argon2-cffi>=23.1`, `email-validator>=2.2`, `pyyaml>=6.0`, `wordfreq>=3.1`, `expert-knowledge-core`, `expert-knowledge-rag` (both `workspace = true`) |
| `pyproject.toml` | Virtual workspace `rag-workspace` 0.0.0; members `backend` and `packages/*`; `default-groups = ["dev", "notebooks", "scripts"]`; groups `dev` (pytest, pre-commit, ruff, ty, pytest-asyncio, pytest-cov), `notebooks` (ipykernel, ipywidgets, jupyterlab), `scripts` (prompt-toolkit, pyyaml, langchain-ollama), `experiments` (empty); ruff `line-length = 100`, rules `E, F, I, UP, B, ASYNC, SIM`; pytest `testpaths`, `pythonpath`, `asyncio_mode = "auto"` and the markers `integration`, `regression`, `scale` |

See [How to run tests and checks](../how-to/run-tests-and-checks.md) for the test commands.

## Database setup

The `postgres` service mounts no SQL file; the tables come from the Alembic migrations below, and the migration creates the `vector` extension.

### Alembic

| File | Content |
|---|---|
| `backend/alembic.ini` | `script_location = %(here)s/migrations`; `file_template = %%(rev)s_%%(slug)s`; logging to stderr |
| `backend/migrations/env.py` | Creates schema `app` if missing; autogenerate covers schema `app` only (`include_name`); version table stored in schema `app`; URL from the `sqlalchemy.url` option or `settings.database_url`, converted by `to_async_url` |

Schema `chips` is not autogenerated; schema `chips` is created by the initial migration with plain SQL.

### Migrations

The initial revision `0014` (`down_revision = None`) creates the whole schema; `0015` to `0018` change it. Before `0015` on a database with data, check whether vignettes have versions with different texts, whether an expert has two assignments on one vignette that aren't cancelled, and whether the knowledge in `chips` comes from two versions: the migration stops in each case and names the codes.

| Revision | File | Change |
|---|---|---|
| 0014 | `0014_initial.py` | Schema `app`: sequence `user_pseudonym_seq`, the tables of the SQLAlchemy models and the triggers that refuse updates of `audit_events` and `submissions`; extension `vector`; schema `chips`, which the downgrade keeps |
| 0015 | `0015_vignettes_without_versions.py` | A vignette is one text: the fields of `vignette_versions` move to `vignettes`, an assignment points at the vignette, codes come from the sequence `vignette_code_seq`; in `chips`, `vignette_version = 1` |
| 0016 | `0016_knowledge_revision.py` | `knowledge_units.superseded_by`, `assignments.ingested_round` (filled for assignments in the base) |
| 0017 | `0017_chips_trimmed.py` | `chips` keeps what retrieval and the agreement counts read: the tables `vignettes`, `answer_sentences`, `finding_unit_sentences`, `review_events` and the columns `vignette_version`, `experts.role`, `elicitation_sessions.created_at`, `highlights.chip`, `highlights.direction_changed_after_flag`, `finding_units.segmenter`, `finding_units.embedding_model`, `fragment_groups.rule_version`, `fragment_groups.computed_at`, `fragment_group_members.expert_id` are dropped; the downgrade brings them back empty or with defaults |
| 0018 | `0018_current_state_only.py` | `app` keeps what the application writes and reads: drops `submissions.payload_format`, `vignette_hash` and `submitted_at` (and five keys of the payload), `vignettes.content_hash` and `created_by`, `assignments.assigned_by` and `created_at`, `answer_findings.version`, `check_outcome`, `findings_version`, `classifier`, `prompt`, `created_at` and `updated_at`, `answer_decisions.content_hash` and `reviewer_id`, `knowledge_units.submission_id`, `proofread_rounds.created_at` and `updated_at`, `review_participants.opened_at` and `auth_sessions.created_at`; deletes units with status `pending` or `rejected` (and the findings of assignments left without units); the statuses leave the check, and `kind`, `sentence_ids`, `context` and `embed_text` become NOT NULL; comments, votes and decisions get a foreign key to `answer_revisions`, units one to `proofread_rounds`; the downgrade brings the columns back with derived values (hashes recomputed, authors from the audit trail) and does not restore the deleted units |

`alembic upgrade head` is the `command` of the `migrate` service in both compose files.

### Schema diagrams

ERD diagrams of the database after the migrations, in crow's-foot notation, each with a legend of the line ends and column markers (PK, FK, UK, `{NOT_NULL}`). `scripts/db/erd.sh` generates them from a live database.

| File | Content |
|---|---|
| [`docs/erd/app.svg`](../../erd/app.svg) | Schema `app`: every table with every column, its type and NOT NULL; table `alembic_version` left out |
| [`docs/erd/app_keys.svg`](../../erd/app_keys.svg) | Schema `app` with the key columns only (PK, FK, UK); one line per pair of tables, labelled with the foreign key columns |
| [`docs/erd/chips.svg`](../../erd/chips.svg) | Schema `chips`: every table with every column |

## Configuration keys

### Backend `Settings` (`backend/app/settings.py`)

| Key | Type | Default | Description |
|---|---|---|---|
| `DATABASE_URL` | str | `postgresql://rag:rag@localhost:5432/rag` | Postgres DSN |
| `OLLAMA_BASE_URL` | str | `http://localhost:11434` | Ollama endpoint |
| `REQUIRE_COMPUTE` | bool | `false` | When true, a request that would queue a job first asks the compute machine and answers 503 `compute_unavailable` if it is not ready |
| `CLASSIFIER_MODEL` | str | `qwen3.5:9b` | Model that files sentences without a citation (prompt `Expert_sentence_targets.v1`) |
| `ENHANCE_MODEL` | str | `qwen3.5:9b` | Model that turns fragments into sentences (prompt `Answer_enhance.v2`); empty switches enhancement off |
| `OLLAMA_REQUEST_TIMEOUT` | float | `600` | Seconds one Ollama reply may take |
| `LANGUAGETOOL_URL` | str | `http://localhost:8010` | Grammar checker |
| `LANGUAGETOOL_LANGUAGE` | str | `en-US` | LanguageTool language |
| `LANGUAGETOOL_TIMEOUT` | float | `60` | Seconds |
| `PROJECT_ROOT` (field `project_root`) | Path | two levels above `backend/app` (the repo root; `/workspace` in the images) | Folder holding `prompts/` and `config/` |
| `ENVIRONMENT` | `development` or `production` | `development` | Any other value stops the app at startup; `production` forces the HTTPS-only cookie |
| `COOKIE_SECURE` | bool | `false` | HTTPS-only session cookie |
| `SESSION_TTL_HOURS` | int | `12` | Session lifetime |

### Compose and `.env.example` keys

| Key | Default | Used by |
|---|---|---|
| `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` | `rag`, `rag`, `rag` | `postgres` and the `DATABASE_URL` built for `dev`, `migrate`, `rag-backend`, `worker` |
| `OLLAMA_DATA_PATH` | unset (named volume `ollama-data`) | `ollama` models mount |
| `OLLAMA_LOAD_TIMEOUT`, `OLLAMA_KEEP_ALIVE` | `5m`, `5m` | `ollama` environment |
| `PGADMIN_HOST_PORT`, `PGADMIN_EMAIL`, `PGADMIN_PASSWORD` | `5050`, `admin@local.dev`, dev value in the file | `pgadmin` |
| `VITE_API_PROXY_TARGET` | `http://rag-backend:8000` in compose | `dev`, `frontend` |

The `dev`, `rag-backend` and `worker` services read `.env` through `env_file`; `DATABASE_URL`, `OLLAMA_BASE_URL` and `LANGUAGETOOL_URL` are overridden in the compose file with in-network host names (`rag-backend` overrides the first two).

## Prompt loader: `backend/app/prompts.py`

`scripts/elicitation/prompt_loader.py` re-exports `PROMPTS_DIR`, `Prompt`, `PromptError` and `load_prompt` from it.

### `load_prompt(name: str, prompts_dir: Path = PROMPTS_DIR) -> Prompt`

Reads `<prompts_dir>/<name>.md`; `name` is the file stem, for example `Synthetic_expert_answer.v1`. The file starts with `---\n` front-matter (`key: value` per line, split at the first colon; values starting with `{` or `[` are parsed as YAML and kept as strings when that fails), then either `# System` and `# User` sections or a `# Template` section. `id` and `version` are read from the front-matter. Raises `PromptError` when the front-matter is missing, a front-matter line has no colon, or neither a `# User` nor a `# Template` section exists; a missing `id` or `version` key raises `KeyError`.

### `Prompt`

Frozen dataclass: `id: str`, `version: int`, `meta: dict`, `system: str | None`, `user: str` (the whole raw prompt for a `# Template` file).

### `Prompt.fill(**variables) -> Prompt`

Drops a `(e.g. ...)` hint after a placeholder, keeps text between `{{IF_VARIANT}}` and `{{END_IF}}` only when `IF_VARIANT` is truthy, substitutes `{{VAR}}` (names `[A-Z0-9_]+`) and strips the result. Raises `PromptError` for a missing variable and for a variable the template does not use.

### Constants

| Name | Value |
|---|---|
| `PROMPTS_DIR` | `settings.project_root / "prompts"` |
| `PromptError` | subclass of `ValueError` |

### Prompt files

The backend loads two prompts: `Expert_sentence_targets.v1` (`backend/app/knowledge/classifier.py`, constant `PROMPT`) and `Answer_enhance.v2` (`backend/app/proofread/enhance.py`, constant `PROMPT`). The other files serve the scripts.

| Family | Files (id, version) | Target in the front-matter |
|---|---|---|
| Persona texts | `Persona_base_fewshot.v1.md` (`persona_base_fewshot`), `Persona_claude.v1.md`, `Persona_claude.v2.md` (`persona_claude`) | base model with raw completion; Claude |
| Synthetic expert answers | `Synthetic_expert_answer.v1.md` to `v5.md` (`synthetic_expert_answer`, versions 1-5) | v1-v3 Claude; v4 Claude (silver) or a local model (bronze); v5 local instruct models, one per expert |
| Expert personas | `expert_personas/E21.v1.md` to `E32.v1.md` (12 files, `expert_persona`, version 1) | model named inside each file |
| Expert unit retrieval | `Expert_unit_keys.v1.md`, `Expert_unit_queries.v1.md`, `Expert_unit_pooling.v1.md` (`expert_unit_keys`, `expert_unit_queries`, `expert_unit_pooling`) | local model; Claude; Claude |
| Sentence classification | `Expert_sentence_targets.v1.md` (`expert_sentence_targets`) | local instruct model, JSON mode |
| Answer enhancement | `Answer_enhance.v1.md`, `Answer_enhance.v2.md` (`answer_enhance`), `Enhance_fidelity_judge.v1.md` (`enhance_fidelity_judge`) | local instruct model; local instruct model; Claude |

## Scripts

Run from the repository root (`scripts/README.md`). Scripts inside one folder import each other by module name.

### `scripts/db/`

| File | Purpose |
|---|---|
| `psql.sh` | `psql` in the `postgres` container (or through `DATABASE_URL` when `docker` is absent); `overview` prints extensions, table sizes and estimated rows, and the indexes of schema `public`; other arguments go to `psql` |
| `chips_backup.py` | Backs up, checks, restores and empties the tables of schema `chips` through binary COPY |
| `chips_schema.sql` | Tables of the chips test with a `{schema}` placeholder |
| `chips_fixture.py` | `export`, `check` and `seed` of the filled vignettes in `tests/fixtures/scale_answers/`; builds, embeds and seeds them for the integration tests |
| `explore_chips.sql` | Read-only SELECT tour of schema `chips` and the `app` tables that feed it |
| `load_chips_pg.py` | Loads built chip units into a schema (default `chips_eval`) |
| `seed_silver_reviews.py` | Development data: silver answers submitted by two experts and peer-reviewed by two more |
| `erd.sh` | Writes `app.svg`, `chips.svg` and `app_keys.svg` to `docs/erd` (or the folder given as the first argument): mermerd reads the schema from `DATABASE_URL` (from `.env` when unset) into a Mermaid `erDiagram`, the Docker image `minlag/mermaid-cli` renders it to SVG, and python3 appends the legend. Needs mermerd 0.13, given by the `MERMERD` variable: `MERMERD=/path/to/mermerd scripts/db/erd.sh` |
| `erd_legend.mmd` | Mermaid source of the legend that `erd.sh` appends to each diagram |

### `scripts/rag/`

| File | Purpose |
|---|---|
| `judge_generations.py` | LLM-as-judge scoring of an expert generation run (`eval_expert_generation.py`, `eval_chip_generation.py`) |
| `rag_common.py` | Helpers shared by the expert-notes scripts: query embedder and BM25 settings of `config/indexing.yaml`, `OllamaChat`, `write_json`, the clinician judge rubric and its parsers |
| `eval_expert_units.py` | Compares ways to index expert answers, in memory |
| `expert_retrieval.py` | Building blocks shared by `eval_expert_units.py` and `eval_expert_generation.py` |
| `expert_metrics.py` | Retrieval metrics, numpy only |
| `eval_expert_generation.py` | Answers questions from expert notes with a local 9B model |
| `chat_expert.py` | Chat with the expert-notes generator and human rating of answers |
| `try_expert_rag.py` | Runs the `expert-knowledge-rag` package end to end: retrieve from Postgres, generate, save for grading |
| `chip_retrieval.py` | Retrieval over chip units |
| `eval_chip_units.py` | Chip units against the B1 baseline, retrieval only, in memory |
| `eval_chip_generation.py` | Answers from chip notes and from B1 notes with a local model |
| `eval_scale_retrieval.py` | Retrieval as the experts per vignette grow, on schema `chips_scale` |
| `eval_style_diversity.py` | How differently the scale-fixture experts write, before and after proofreading |

### `scripts/elicitation/`

| File | Purpose |
|---|---|
| `make_fixtures.py` | Builds synthetic ElicitationDocuments and reference claims |
| `llm_clients.py` | Text-generation sources behind one interface: `OllamaGenerator`, `FileGenerator`, `InboxGenerator`, `CachedGenerator` |
| `prompt_loader.py` | Re-exports the loader of `backend/app/prompts.py` |
| `leak_terms.py` | Words a vignette must not contain (`LEAK_TERMS`) |
| `export_schema.py` | Writes the ElicitationDocument JSON Schema to `data/schemas/elicitation_document.schema.json` |
| `elicitation_schema.py` | Session schema handed over by the web platform (`ElicitationDocument`, `ReferenceClaim`) |
| `elicitation_units.py` | Turns expert answers into retrievable units, no model calls |
| `make_unit_keys.py` | Retrieval keys for expert units with a local model |
| `chips_schema.py` | Chip documents: highlights, direction toggles, `⟦hN⟧` chips |
| `make_chip_fixtures.py` | Chip fixtures: shared vignettes, then expert answers |
| `classify_sentence_targets.py` | Step 3 of the chips pipeline: a local model files sentences without a chip |
| `chip_findings.py` | Chip answers to fragment units, no models; re-exports `backend/app/knowledge/findings.py` |
| `build_chip_units.py` | Chip documents and classifier labels to units, cue keys and embeddings |
| `make_scale_fixtures.py` | Local scale fixture: 32 experts, 24 vignettes; stages `seed`, `vignettes`, `answers`, `proofread`, `build` |
| `export_scale_answers.py` | Writes all scale-fixture answers to one JSON file (`data/exports/scale_answers.json` by default) |
| `eval_enhance.py` | Compares `Answer_enhance` v1 and v2 under two sets of reply checks |

## Sources in code

- `docker-compose.yml` - local services, profiles, ports, environment, volumes
- `backend/Dockerfile` - dev API image
- `backend/pyproject.toml` - backend package and dependencies
- `backend/alembic.ini` - alembic settings
- `backend/migrations/env.py` - alembic environment, schema scope
- `backend/migrations/versions/0014_initial.py` - app schema, chips schema, vector extension
- `backend/migrations/versions/0015_vignettes_without_versions.py` - vignettes without versions
- `backend/migrations/versions/0016_knowledge_revision.py` - knowledge revision
- `backend/migrations/versions/0017_chips_trimmed.py` - the trimmed `chips` schema
- `backend/migrations/versions/0018_current_state_only.py` - `app` without unused columns, with the answer foreign keys
- `backend/app/settings.py` - Settings keys and defaults
- `backend/app/prompts.py` - prompt loader
- `backend/app/knowledge/classifier.py:20,42` - classifier prompt constant and use
- `backend/app/proofread/enhance.py:24,96` - enhancement prompt constant and use
- `pyproject.toml` - workspace, groups, ruff, pytest
- `.env.example` - local environment template
- `infra/backend.Dockerfile` - production API image
- `infra/frontend.Dockerfile` - production web image
- `frontend/Dockerfile` - dev web image
- `infra/azure/docker-compose.yml` - VM stack
- `infra/azure/Caddyfile` - TLS reverse proxy
- `infra/azure/env.example` - VM environment template
- `infra/azure/deploy.sh` - VM deploy script
- `infra/azure/backup.sh` - database dump script
- `infra/azure/setup-vm.sh` - first-boot VM setup
- `infra/azure/vm.sh` - VM start, stop, status
- `infra/ts-serve.sh` - Tailscale serve for Ollama and LanguageTool
- `prompts/Answer_enhance.v2.md` - front-matter id, version and target (the other prompt files follow the same layout)
- `scripts/README.md` - run rules and folder map
- `scripts/db/chips_backup.py:1` - module docstring
- `scripts/db/chips_schema.sql:1-7` - header comment
- `scripts/db/chips_fixture.py:1-21` - module docstring
- `scripts/db/explore_chips.sql:1-6` - header comment
- `scripts/db/load_chips_pg.py:1-8` - module docstring
- `scripts/db/psql.sh:1-39` - psql wrapper and overview
- `scripts/db/erd.sh:1-10` - header comment: outputs, pipeline, requirements
- `scripts/db/erd_legend.mmd` - legend of the diagrams
- `scripts/db/seed_silver_reviews.py:1-2` - module docstring
- `scripts/elicitation/build_chip_units.py:1-6` - module docstring
- `scripts/elicitation/chip_findings.py:1-6` - module docstring
- `scripts/elicitation/chips_schema.py:1-6` - module docstring
- `scripts/elicitation/classify_sentence_targets.py:1-6` - module docstring
- `scripts/elicitation/elicitation_schema.py:1-6` - module docstring
- `scripts/elicitation/elicitation_units.py:1-6` - module docstring
- `scripts/elicitation/eval_enhance.py:1-8` - module docstring
- `scripts/elicitation/export_scale_answers.py:1-6` - module docstring
- `scripts/elicitation/export_schema.py:1-6` - module docstring
- `scripts/elicitation/leak_terms.py:1-6` - module docstring
- `scripts/elicitation/llm_clients.py:1-6` - module docstring
- `scripts/elicitation/make_chip_fixtures.py:1-6` - module docstring
- `scripts/elicitation/make_fixtures.py:1-8` - module docstring
- `scripts/elicitation/make_scale_fixtures.py:1-12` - module docstring
- `scripts/elicitation/make_unit_keys.py:1-6` - module docstring
- `scripts/elicitation/prompt_loader.py:1-5` - re-export
- `scripts/rag/chat_expert.py:1` - module docstring
- `scripts/rag/chip_retrieval.py:1` - module docstring
- `scripts/rag/eval_chip_generation.py:1` - module docstring
- `scripts/rag/eval_chip_units.py:1` - module docstring
- `scripts/rag/eval_expert_generation.py:1` - module docstring
- `scripts/rag/eval_expert_units.py:1` - module docstring
- `scripts/rag/eval_scale_retrieval.py:1-8` - module docstring
- `scripts/rag/eval_style_diversity.py:1-6` - module docstring
- `scripts/rag/expert_metrics.py:1` - module docstring
- `scripts/rag/expert_retrieval.py:1` - module docstring
- `scripts/rag/judge_generations.py:1-25` - module docstring
- `scripts/rag/rag_common.py:1-8,25-45,90-100` - module docstring, helpers, judge rubric
- `config/indexing.yaml` - embedder and BM25 settings read by rag_common
- `scripts/rag/try_expert_rag.py:1-6` - module docstring
