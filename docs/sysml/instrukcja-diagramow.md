# Diagramy do pracy: co kliknąć

Każdy rysunek generujesz osobno z plików `docs/sysml/src/model/*.sysml` wtyczką SysML v2 (0.62.0).
Nie ma jednego rysunku całości: duże diagramy są podzielone na kawałki.

## 0. Przygotowanie (raz na sesję)

1. Jasny motyw: `Ctrl+K`, `Ctrl+T` → np. **Light Modern** (kolory eksportu biorą się z motywu).
2. Eksplorator plików → prawy klik na **folderze** `docs/sysml/src/model` → **Visualize Model**.
   Otwiera się panel; poczekaj, aż zniknie napis „Rendering…”. Klik w trakcie rysowania jest po cichu
   ignorowany: jeśli rysunek się nie zmienił, wybierz widok jeszcze raz.
3. Na pasku panelu pierwszy przycisk (**▼ General**) to menu widoków. Na jego dole jest lista
   **SYSML VIEWS**. Tę listę nazywam niżej „SysML Views”.

### Układ (ustaw przed wybraniem widoku)

W widokach z SysML Views przyciski układu są ukryte, ale ustawienie obowiązuje. Dlatego:

- **Kierunek**: menu widoków → **Case** → klikaj przycisk kierunku, aż pokaże **↓ Top → Down**.
- **Connection / Grid**: menu widoków → **General** → przycisk **▦ Grid** / **⇄ Connection** (klik przełącza).
- Dopiero teraz menu widoków → SysML Views → nazwa widoku.

Ustawienia działają do zamknięcia panelu. Zacznij od **Top → Down** i **Connection**; gdzie lepszy jest
Grid, napisano w tabelach.

### Poprawki i eksport

1. Przeciągnij bloczki, jeśli linie się krzyżują albo rysunek jest za szeroki (linie idą za bloczkami).
2. Od razu (zmiana widoku kasuje ręczny układ): **⇓ Export → SVG**, zapisz w `docs/sysml/diagramy_svg/`.
3. Czerń i biel oraz pełne nazwy zamiast uciętych (`PrzyjmijZapro...`) — terminal w `docs/sysml/`:

   ```bash
   ./mono_svg.py diagramy_svg/nazwa.svg -o diagramy_svg/mono
   ```

4. Szerokość: do około 750 px na stronę pionową, do około 1100 px na poziomą; szersze będą nieczytelne.
   Puste marginesy przytnij w edytorze tekstu.

## 1. Tabela wymagań

Do pracy: `./tabela_wymagan.py` → `tabela-wymagan.md` (ID, treść, potrzeby, status). Podgląd z panelu:
SysML Views → `wymaganiaFunkcjonalne`, `wymaganiaNiefunkcjonalne` (stałe kolumny wtyczki, bez treści).

## 2. Diagramy wymagań funkcjonalnych (zależności)

Folder → SysML Views, układ **Connection**.

| Rysunek | Widok | Pokazuje |
|---|---|---|
| Wymagania 1/3 | `zaleznosciOdpowiadanie` | F-01..F-06: od dostępu i winiety do zgłoszenia i szkicu |
| Wymagania 2/3 | `zaleznosciPrzeplyw` | F-07..F-11 (granica: F-01, F-04, F-05) |
| Wymagania 3/3 | `zaleznosciBazaWiedzy` | F-12..F-15 (granica: F-11) |

Strzałka od B do A: **B zakłada A** (nie da się spełnić B bez A). Wtyczka rysuje ją grotem
specjalizacji, bo zapis to `:>`; nie znaczy to, że B jest rodzajem A ani że jest z A wyprowadzone.
Podpis do pracy: „Zależności wymagań funkcjonalnych; strzałka prowadzi od wymagania do wymagania,
którego spełnienie ono zakłada”. Wymagania graniczne powtarzają się na sąsiednich rysunkach i łączą
je w jeden łańcuch: F-01 → F-02 → F-04 → F-05 → F-09 → F-10 → F-11 → F-12 → F-13 / F-14 / F-15.

Zależności zapisuje pakiet `ZaleznosciWymagan` w `02_Wymagania.sysml`. Dodanie zależności: dopisz
` :> WYM_F_xx` w wierszu wymagania (każda osobno, `:> A :> B`, nie po przecinku).

## 3. Przypadki użycia z aktorami

1. Prawy klik na **pliku** `03_Kontekst.sysml` → **Visualize Model**.
2. Menu widoków → **Case**; przycisk kierunku według uznania.
3. Nad rysunkiem **▼ Package** → pakiet z tabeli.

| Rysunek | Package |
|---|---|
| Przypadki użycia eksperta i recenzenta (11) | `PrzypadkiEksperta` |
| Przypadki użycia inżyniera wiedzy (7) | `PrzypadkiInzynieraWiedzy` |
| Przegląd, wszystkie 18 (tylko załącznik) | `PrzypadkiUzycia` |

`ZalogujSie` jest na pierwszym rysunku z dwoma aktorami, bo loguje się też inżynier wiedzy. Nie wybieraj
`przypadkiUzycia*` z SysML Views: panel narysuje je jako General, bez figurek.

## 4. BDD systemu w kawałkach

Folder → SysML Views, układ **Connection**.

| Rysunek | Widok | Pokazuje | Rozmiar |
|---|---|---|---|
| BDD 1: system | `strukturaSystemu` | frontend, API, worker, baza | 720×480 |
| BDD 2: API, sesja | `strukturaApiSesja` | assignments ze state_machine, proofread, reviews, compute | 720×800 |
| BDD 3: API, zarządzanie | `strukturaApiZarzadzanie` | auth, users, vignettes, knowledge, home | 910×490 |
| BDD 4: worker | `strukturaWorkera` | kolejka, zadania, kod wspólny | 740×840 |

`strukturaApi` (całe API, 1670 px) tylko do załącznika. Uwaga do podpisu: wtyczka rysuje romb przy
**części**, a nie przy całości jak w standardzie.

## 5. IBD systemu w kawałkach

Folder → SysML Views, kierunek **Top → Down**.

| Rysunek | Widok | Układ | Rozmiar |
|---|---|---|---|
| IBD 1: cały system | `wnetrzeSystemu` | Connection | 900×520 |
| IBD 2: strona osób (frontend, API, baza) | `wnetrzeSystemuApi` | Grid | 720×260 |
| IBD 3: strona zadań (baza, worker) | `wnetrzeSystemuWorker` | Grid | 720×140 |
| IBD 4: wnętrze API | `wnetrzeSerweraApi` | Grid | 1160×500 |
| IBD 5: wnętrze workera | `wnetrzeWorkera` | Connection | 900×520 |

W IBD 2 i 3 rozsuń bloczki, jeśli etykiety połączeń na siebie wchodzą. Połączeń modułów z portami
brzegowymi (`sql`, `chips`, `ollama`) wtyczka nie rysuje; widać wywołania między modułami.

## 6. Maszyny stanów

| Rysunek | Jak |
|---|---|
| Stan odpowiedzi eksperta na winietę (przydział) | folder → SysML Views → `stanyPrzydzialu` |
| Stan zadania w tle | **plik** `07_StanyZadania.sysml` → Visualize Model → menu widoków → **State** |

Kierunek: **↓ Top → Down**. Nazwy stanów i sygnałów są po polsku; odpowiedniki w kodzie są w README modelu
(tabela „Stany i sygnały ↔ kod”) i nadają się do pracy jako tabela pod rysunkiem. Stany bez strzałki
wychodzącej (`wBazieWiedzy`, `odrzucony`, `anulowany`) są końcowe. Dwie ucięte etykiety
(`s:BladPrzetw...`, `s:PonowPrzet...`) i angielski tytuł `State Machine:` poprawia `mono_svg.py`.

## 7. Dane

Folder → SysML Views, kierunek **Top → Down**.

| Rysunek | Widok | Układ | Rozmiar |
|---|---|---|---|
| Klasy danych z atrybutami (bdd) | `klasyDanych` | Connection | 830×630 |
| Powiązania 1/2: winieta → odpowiedź | `modelDanychOdpowiedz` | Connection | 900×960 |
| Powiązania 2/2: odpowiedź → wiedza | `modelDanychWiedza` | Grid | 1160×320 |

Całość na jednym rysunku (`modelDanych`) ma ponad 2600 px, więc najwyżej do załącznika. Krotności są
w komentarzach `schematApp` w `06_Dane.sysml`, bo wtyczka ich nie rysuje.

## 8. Inne, warte rozważenia

| Rysunek | Jak | Po co |
|---|---|---|
| Proces elicytacji (act) | folder → SysML Views → `procesElicytacji` | przebieg od winiety do bazy wiedzy; **polecam** |
| Sekwencja sesji (sd) | plik `05_Sekwencja.sysml` → Visualize Model → **Sequence** | kto kiedy co wysyła; 22 komunikaty, strona pozioma |
| Macierz śledzenia | prawy klik na folderze → **Edit Model** → Traceability | potrzeba → wymaganie → element spełniający; do załącznika |

Minimalny zestaw do pracy: tabela wymagań, 3 diagramy wymagań, 2 przypadków użycia, BDD 1–4, IBD 1, 4, 5,
maszyna stanów przydziału, `klasyDanych` i oba powiązania danych, `procesElicytacji`.
