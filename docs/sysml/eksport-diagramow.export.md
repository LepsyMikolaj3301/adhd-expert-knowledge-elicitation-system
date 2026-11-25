# Eksport diagramów do pracy (wtyczka SysML v2 dla VS Code)

Otwórz ten plik w VS Code (jasny motyw), potem `Ctrl+Shift+P` → **SysML: Export Markdown Diagrams to SVG**
i zapisz jako `eksport-diagramow.export.md` obok. SVG trafią do `eksport-diagramow.export.diagrams/diagram-N.svg`
w kolejności bloków poniżej.

Wtyczka renderuje tylko jeden plik modelu, więc model musi być sklejony (jak w `push.sh`).
Po każdej zmianie w `src/model/` uruchom w `docs/sysml/`: `cat src/model/*.sysml > build/model.sysml`
(`build/` jest w `.gitignore` i pomijany przez skan workspace'u wtyczki, więc nie dubluje definicji).

1. kontekstSystemu → ibd-kontekst-systemu.svg

![SysML diagram 1](<eksport-diagramow.export.diagrams/diagram-1.svg>)

2. przypadkiUzycia → uc-przypadki-uzycia.svg

![SysML diagram 2](<eksport-diagramow.export.diagrams/diagram-2.svg>)

3. strukturaSystemu → bdd-struktura-systemu.svg

![SysML diagram 3](<eksport-diagramow.export.diagrams/diagram-3.svg>)

4. strukturaApi → bdd-struktura-api.svg

![SysML diagram 4](<eksport-diagramow.export.diagrams/diagram-4.svg>)

5. strukturaWorkera → bdd-struktura-workera.svg

![SysML diagram 5](<eksport-diagramow.export.diagrams/diagram-5.svg>)

6. wnetrzeSystemu → ibd-wnetrze-systemu.svg

![SysML diagram 6](<eksport-diagramow.export.diagrams/diagram-6.svg>)

7. procesBiznesowy → act-proces-biznesowy.svg

![SysML diagram 7](<eksport-diagramow.export.diagrams/diagram-7.svg>)

8. modelDanych → bdd-model-danych.svg

![SysML diagram 8](<eksport-diagramow.export.diagrams/diagram-8.svg>)

9. stanyPrzydzialu → stm-stany-przydzialu.svg

![SysML diagram 9](<eksport-diagramow.export.diagrams/diagram-9.svg>)

10. stanyZadania → stm-stany-zadania.svg

![SysML diagram 10](<eksport-diagramow.export.diagrams/diagram-10.svg>)

11. sekwencjaSesjiElicytacji → seq_sekwencja_elicytacji.svg

![SysML diagram 11](<eksport-diagramow.export.diagrams/diagram-11.svg>)
