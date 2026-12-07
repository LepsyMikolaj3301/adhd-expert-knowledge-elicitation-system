#!/usr/bin/env bash
# ERD diagrams (SVG, crow's-foot notation, with a legend) of the schemas `app` and `chips`, and of
# `app` with its key columns only (app_keys.svg):
#   mermerd (Postgres -> Mermaid erDiagram)  ->  mermaid-cli (Mermaid -> SVG)  ->  legend added.
#
#   MERMERD=/path/to/mermerd scripts/db/erd.sh [outdir]      # default outdir: docs/erd
#
# Needs: mermerd 0.13 (github.com/KarnerTh/mermerd/releases), Docker (image minlag/mermaid-cli),
# python3, and DATABASE_URL (read from .env when unset).
set -euo pipefail
cd "$(dirname "$0")/../.."
[ -n "${DATABASE_URL:-}" ] || { set -a; . ./.env; set +a; }
out=$(realpath -m "${1:-docs/erd}")
work=$(mktemp -d); chmod 777 "$work"; trap 'rm -rf "$work"' EXIT
mkdir -p "$out"

# neon look draws the lines with a dash pattern that static SVG viewers do not show; use classic
cat > "$work/cfg.json" <<'JSON'
{"theme":"neutral","look":"classic","htmlLabels":false,"flowchart":{"htmlLabels":false},
 "themeVariables":{"fontFamily":"Helvetica, Arial, sans-serif","lineColor":"#000000"}}
JSON
mmdc() { docker run --rm -v "$work:/data" minlag/mermaid-cli -c /data/cfg.json -b white "$@" >/dev/null; }

cp scripts/db/erd_legend.mmd "$work/legend.mmd"
mmdc -i /data/legend.mmd -o /data/legend.svg -I legend

for schema in app chips; do
  "$MERMERD" -c "$DATABASE_URL" -s "$schema" --useAllTables --ignoreTables alembic_version \
    --showDescriptions notNull -o "$work/$schema.raw.mmd" >/dev/null
  # mermerd repeats every relationship line several times
  awk '/\}o--|\|o--|--\|\|/ { if (seen[$0]++) next } { print }' "$work/$schema.raw.mmd" > "$work/$schema.mmd"
done

# app_keys: `app` with only its key columns (PK, FK, UK), readable at its full width
awk '/\{$/ { inside = 1; print; next } /^ *\}/ { inside = 0 }
     inside && !/ (PK|FK|UK)[, "]/ && !/ (PK|FK|UK)$/ { next }
     { sub(/ "\{NOT_NULL\}"/, ""); print }' "$work/app.mmd" |
  # one line per pair of tables: a composite key (one line per column from mermerd) becomes one
  awk -F' : ' '/\}o--|\|o--|--\|\|/ { k = $1; gsub(/"/, "", $2)
         if (!(k in cols)) order[++n] = k; cols[k] = (k in cols) ? cols[k] ", " $2 : $2; next }
       { print } END { for (i = 1; i <= n; i++) print order[i] " : \"" cols[order[i]] "\"" }' \
  > "$work/app_keys.mmd"

for name in app chips app_keys; do
  mmdc -i "/data/$name.mmd" -o "/data/$name.svg" -I diagram
  python3 - "$work/$name.svg" "$work/legend.svg" "$out/$name.svg" <<'PY'
import re, sys

def nest(path, y):
    s = open(path).read()
    tag = re.match(r"<svg [^>]*>", s).group(0)
    vb = re.search(r'viewBox="([\d. -]+)"', tag).group(1)
    sid = re.search(r' id="([^"]+)"', tag).group(1)
    w, h = map(float, vb.split()[2:])
    new = (f'<svg id="{sid}" class="erDiagram" x="0" y="{y}" width="{w}" height="{h}" viewBox="{vb}" '
           'xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">')
    return s.replace(tag, new, 1), w, h

main, legend, out = sys.argv[1:]
a, wa, ha = nest(main, 0)
top = ha + 70
b, wb, hb = nest(legend, top + 20)
w, h = max(wa, wb), top + 20 + hb
open(out, "w").write(
    f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 {w} {h}" width="{w}" height="{h}">'
    f'<rect width="100%" height="100%" fill="white"/>{a}'
    f'<text x="8" y="{top}" font-family="Helvetica, Arial, sans-serif" font-size="22" font-weight="bold">Legend</text>{b}</svg>\n')
PY
done
echo "written: $out/app.svg $out/chips.svg $out/app_keys.svg"
