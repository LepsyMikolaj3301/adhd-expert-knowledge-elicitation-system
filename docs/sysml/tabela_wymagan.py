#!/usr/bin/env python3
"""Requirement tables for the thesis, generated from the SysML model.

    ./tabela_wymagan.py      # src/model/02_Wymagania.sysml -> tabela-wymagan.md

The VS Code extension's table view (GridView, asElementTable) has fixed columns (name, type, typed by,
multiplicity), so the thesis table - ID, requirement text (`doc`), needs (`frame` -> ZAG) and status
(metadata) - is written here. Rerun after every change to the requirements.
"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
MODEL = os.path.join(HERE, "src/model")
AREAS = {
    "Dostep": "Dostęp", "Winiety": "Winiety", "Odpowiadanie": "Odpowiadanie",
    "PrzeplywPracy": "Przepływ pracy", "KorektaIRecenzja": "Korekta i recenzja",
    "BazaWiedzy": "Baza wiedzy", "BezpieczenstwoIPrywatnosc": "Bezpieczeństwo i prywatność",
    "ModeleJezykowe": "Modele językowe", "Niezawodnosc": "Niezawodność",
    "JakoscUzytkowa": "Jakość użytkowa", "Eksploatacja": "Eksploatacja",
}
STATUS = {"@Zaimplementowane": "zaimplementowane", "@Propozycja": "propozycja", "@Planowane": "planowane"}


def read(name):
    with open(os.path.join(MODEL, name), encoding="utf-8") as f:
        return f.read()


def doc_text(body):
    m = re.search(r"doc\s*/\*(.*?)\*/", body, re.S)
    lines = [re.sub(r"^\s*\*\s?", "", line).strip() for line in m.group(1).split("\n")] if m else []
    return " ".join(line for line in lines if line).replace("|", "\\|")


def requirements():
    """(group, area, id, name, text, needs, status) in model order."""
    needs = {name: zid for zid, name in re.findall(r"concern <'([^']+)'> (\w+)", read("01_Interesariusze.sysml"))}
    text = read("02_Wymagania.sysml")
    group = area = None
    token = re.compile(r"package (\w+) \{|requirement <'([^']+)'> (\w+) : WymaganieSystemowe \{")
    for m in token.finditer(text):
        if m.group(1):
            if m.group(1) in ("Funkcjonalne", "Niefunkcjonalne"):
                group = m.group(1)
            elif m.group(1) in AREAS:
                area = m.group(1)
            continue
        body = text[m.end():text.index("\n            }", m.end())]
        status = next((v for k, v in STATUS.items() if k in body), "—")
        frames = ", ".join(needs[f] for f in re.findall(r"frame (\w+);", body))
        yield group, AREAS[area], m.group(2), m.group(3), doc_text(body), frames, status


def table(rows):
    out = ["| ID | Obszar | Nazwa | Wymaganie | Potrzeby | Status |", "|---|---|---|---|---|---|"]
    out += [f"| {rid} | {area} | `{name}` | {text} | {needs} | {status} |" for _, area, rid, name, text, needs, status in rows]
    return "\n".join(out)


def main():
    reqs = list(requirements())
    sections = [
        ("Wymagania funkcjonalne", [r for r in reqs if r[0] == "Funkcjonalne"]),
        ("Wymagania niefunkcjonalne", [r for r in reqs if r[0] == "Niefunkcjonalne" and r[1] != "Eksploatacja"]),
        ("Wymagania eksploatacyjne (poza widokami modelu)", [r for r in reqs if r[1] == "Eksploatacja"]),
    ]
    parts = ["# Tabela wymagań\n",
             "Wygenerowane z `src/model/02_Wymagania.sysml` przez `./tabela_wymagan.py`; nie edytować ręcznie.",
             "Potrzeby: `frame` do potrzeb ZAG-xx z `01_Interesariusze.sysml`. Status: metadane modelu",
             "(`@Zaimplementowane`, `@Propozycja`, `@Planowane`; — = bez znacznika).\n"]
    for title, rows in sections:
        parts += [f"## {title} ({len(rows)})\n", table(rows), ""]
    with open(os.path.join(HERE, "tabela-wymagan.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(parts))
    print("tabela-wymagan.md:", ", ".join(f"{t.split(' (')[0]} {len(r)}" for t, r in sections))


if __name__ == "__main__":
    main()
