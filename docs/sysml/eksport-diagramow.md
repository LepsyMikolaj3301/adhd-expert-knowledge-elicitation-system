# Eksport diagramów do pracy (wtyczka SysML v2 dla VS Code)

Otwórz ten plik w VS Code (jasny motyw), potem `Ctrl+Shift+P` → **SysML: Export Markdown Diagrams to SVG**
i zapisz jako `eksport-diagramow.export.md` obok. SVG trafią do `eksport-diagramow.export.diagrams/diagram-N.svg`
w kolejności bloków poniżej.

Wtyczka renderuje tylko jeden plik modelu, więc model musi być sklejony (jak w `push.sh`).
Po każdej zmianie w `src/model/` uruchom w `docs/sysml/`: `./build_export.py`
(skleja model)
(`build/` jest w `.gitignore` i pomijany przez skan workspace'u wtyczki, więc nie dubluje definicji).

Tabele wymagań do pracy (ID, treść, potrzeby, status) nie idą stąd: `./tabela_wymagan.py` → `tabela-wymagan.md`.

Do pracy dyplomowej kolory zamienia się na czerń i biel (po eksporcie, także z panelu):
`./mono_svg.py eksport-diagramow.export.diagrams/*.svg -o build/mono` albo `./mono_svg.py plik.svg --inplace`.

1. wymaganiaFunkcjonalne (tabela wtyczki) → tab-wymagania-funkcjonalne.svg

```sysmlv2-view
model: build/model.sysml
view: wymaganiaFunkcjonalne
```

2. wymaganiaNiefunkcjonalne (tabela wtyczki) → tab-wymagania-niefunkcjonalne.svg

```sysmlv2-view
model: build/model.sysml
view: wymaganiaNiefunkcjonalne
```

3. przypadkiUzycia (Case: aktorzy jako figurki; przegląd) → uc-przypadki-uzycia.svg

```sysmlv2-view
model: build/model.sysml
view: przypadkiUzycia
```

4. przypadkiUzyciaEksperta → uc-przypadki-uzycia-eksperta.svg

```sysmlv2-view
model: build/model.sysml
view: przypadkiUzyciaEksperta
```

5. przypadkiUzyciaInzynieraWiedzy → uc-przypadki-uzycia-inzyniera-wiedzy.svg

```sysmlv2-view
model: build/model.sysml
view: przypadkiUzyciaInzynieraWiedzy
```

6. procesElicytacji → act-proces-elicytacji.svg

```sysmlv2-view
model: build/model.sysml
view: procesElicytacji
```

7. strukturaSystemu → bdd-struktura-systemu.svg

```sysmlv2-view
model: build/model.sysml
view: strukturaSystemu
```

8. strukturaApi → bdd-struktura-api.svg

```sysmlv2-view
model: build/model.sysml
view: strukturaApi
```

9. strukturaWorkera → bdd-struktura-workera.svg

```sysmlv2-view
model: build/model.sysml
view: strukturaWorkera
```

10. modelDanych → bdd-model-danych.svg

```sysmlv2-view
model: build/model.sysml
view: modelDanych
```

11. wnetrzeSystemu → ibd-wnetrze-systemu.svg

```sysmlv2-view
model: build/model.sysml
view: wnetrzeSystemu
```

12. wnetrzeSerweraApi → ibd-wnetrze-serwera-api.svg

```sysmlv2-view
model: build/model.sysml
view: wnetrzeSerweraApi
```

13. wnetrzeWorkera → ibd-wnetrze-workera.svg

```sysmlv2-view
model: build/model.sysml
view: wnetrzeWorkera
```

14. stanyPrzydzialu → stm-stany-przydzialu.svg

```sysmlv2-view
model: build/stany-przydzialu.sysml
view: stanyPrzydzialu
```
