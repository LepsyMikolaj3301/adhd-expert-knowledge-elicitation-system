# Plan uproszczenia modelu SysML v2

Stan na 2026-12-03. Plan, jeszcze niewykonany. Dotyczy `docs/sysml/src/model` i rozdziału 2 pracy
(`~/repos/Praca-inzynierska/chapters/chapter2/chapter2_main.tex`).

## 1. Cel

Model ma zawierać tylko to, co praca pokazuje, i każdy rysunek z pracy ma się dać odtworzyć z modelu
w SysML v2 Studio. Szczegóły drugiego rzędu (endpointy, nazwy funkcji, algorytmy, stałe) znikają
z `doc`; zgodność z kodem zostaje na poziomie bloków, modułów, stanów i wymagań.

W pracy zostają:
1. ogólna struktura systemu,
2. serwer API i worker (IBD),
3. wymagania F i N (okrojone; diagram zależności F z widocznym kierunkiem),
4. przypadki użycia z aktorami,
5. maszyna stanów przydziału winiety.

Baza danych: ERD i główne tabele w pracy, **poza modelem**. Tabele `satisfy` i `#refinement` znikają
z pracy, ale relacje **zostają w modelu**.

## 2. Jak Studio rysuje diagramy (sprawdzone w kodzie Studio 0.8.2)

- **Widoki (`view`) nie są renderowane.** Diagram = rodzaj (BDD, IBD, req, uc, state…) + **zakres**
  wybrany w panelu. Zakresem może być pakiet, `part`, `part def`, `action def`, `state def` albo
  `use case def` (z nazwą i zawartością). Panel widzi cały model naraz (wszystkie pliki).
  `09_Widoki` służy tylko starej wtyczce i nie ma znaczenia dla Studio.
- **Układ ręczny** (przeciągnięte bloki) Studio zapisuje w `.sysml-layout.json` w korzeniu repo,
  z kluczem `rodzaj|zakres`. Ten plik trzeba commitować, żeby diagram dało się odtworzyć 1:1.
- **Edycja na diagramie zapisuje się w tekście modelu** (także usuwanie). Na diagramie tylko
  przeciągamy bloki, niczego nie usuwamy.
- **req**: rysuje wymagania, `requirement def` i `concern`. Krawędzie: tylko `:>` (strzałka ciągła
  od wymagania zależnego do wymaganego) oraz `satisfy`/`verify` (przerywane, «satisfy»).
  `frame`, `dependency` i `#refinement` nie są rysowane. **Treść `doc` jest wpisana w blok**, więc
  długi `doc` daje ogromne bloki. Etykieta bloku to nazwa (`kontaTylkoZZaproszen`), nie `<'WYM-F-02'>`.
  `satisfy` w zakresie diagramu dociąga do niego bloki struktury, więc musi leżeć poza pakietem
  wymagań.
- **uc**: przypadki użycia, aktorzy (`actor`) jako figurki połączone z przypadkami, granica
  podmiotu (`subject`). `include use case x : X;` nie daje krawędzi. Części z `perform` w zakresie
  pojawiają się jako dodatkowe bloki.
- **state**: stany i przejścia. Etykieta przejścia = wyzwalacz + `[strażnik]`, czyli dziś np.
  `s : Rozpocznij [s.'actor' == Actor::assignee]`. Zakresem nie może być użycie `state`, tylko
  `state def` albo pakiet.
- **ibd**: bloki zagnieżdżone z portami (porty użycia dziedziczone z definicji), krawędzie `connect`,
  `connection`, `flow` (strzałka, etykieta = typ), `bind`. **Wnętrze definicji części nie jest
  pokazywane w jej użyciu** (`api : SerwerApi` to pusty blok z portami), więc połączenie z
  `api.assignments.state_machine` nie ma do czego się dowiązać. To najpewniej przyczyna błędnego
  IBD w pracy.
- **bdd**: definicje strukturalne i romby kompozycji, ale **tylko między blokami w tym samym
  zakresie**. Blok nadrzędny i jego części muszą leżeć w jednym pakiecie.

Wniosek: każdy rysunek pracy = jeden pakiet albo jedna definicja w modelu, a podział na pakiety
trzeba zaprojektować pod rysunki.

## 3. Docelowy zestaw rysunków

| # | Rysunek w pracy | Rodzaj | Zakres w Studio |
|---|---|---|---|
| 1 | Struktura systemu (kontenery) | bdd | pakiet `StrukturaElicytacji::Kontenery` |
| 2 | Wnętrze systemu (lokalne, porty brzegowe) | ibd | `part def SystemElicytacji` |
| 3 | Wnętrze serwera API | ibd | `part def SerwerApi` |
| 4 | Wnętrze workera | ibd | `part def Worker` |
| 5 | Zależności wymagań funkcjonalnych | req | pakiet `WymaganiaElicytacji::Funkcjonalne` |
| 6 | Przypadki użycia z aktorami | uc | pakiet `PrzypadkiUzycia` |
| 7 | Maszyna stanów przydziału | state | `state def CyklZyciaPrzydzialu` albo jego pakiet |

Wymagania N są w pracy tylko tabelą (nie mają zależności do narysowania).

**Do decyzji (D1):** BDD modułów API i workera. Romb `SerwerApi ◆ moduły` wymaga, żeby
`SerwerApi` i moduły były w jednym pakiecie, a rysunek 1 wymaga, żeby `SerwerApi` był w pakiecie
kontenerów. Blok nie może być w dwóch pakietach. Opcje:
- **(a) zalecana:** bez osobnych BDD dla API i workera. Ich moduły pokazują IBD 3 i 4, razem
  z połączeniami. W pracy jest 7 rysunków zamiast 11.
- (b) BDD modułów bez rombu od `SerwerApi` (same bloki modułów).
- (c) jeden duży BDD całej struktury (około 20 bloków) zamiast rysunku 1.

## 4. Docelowe pliki

Studio rozwiązuje nazwy między plikami, więc kolejność plików nie ma dla niego znaczenia. Numerację
porządkujemy, bo i tak znika połowa plików (D2: czy przenumerować).

| Teraz | Po zmianie | Zawartość |
|---|---|---|
| `00_Biblioteka` | `00_Biblioteka` | `Aktor`, `@OdwolanieDoKodu`, `@Zaimplementowane`, `@Propozycja`, `@Planowane`. Usunąć `#Kontener`, `#ModulApi*`, `#ModulWorkera` (filtry starej wtyczki). |
| `01_Interesariusze` | `01_Interesariusze` | bez zmian (role, ZAG-01..09; `frame` z nich korzysta) |
| `02_Wymagania` | `02_Wymagania` | `WymaganieSystemowe`, `Funkcjonalne` (płasko, zależności `:>` wprost w wymaganiach), `Niefunkcjonalne` |
| `03_Kontekst` | `03_PrzypadkiUzycia` | przypadki użycia i `LokalnyLlm` (aktor drugorzędny) |
| `04_Proces` | — | usunąć |
| `05_Sekwencja` | — | usunąć |
| `06_Dane` | — | usunąć (ERD jest poza modelem); `JobKind` przenieść do stanów |
| `07_Stany` | `05_StanyPrzydzialu` | maszyna stanów przydziału, sygnały, `JobKind`, `ZakolejkujZadanie` |
| `07_StanyZadania` | — | usunąć |
| `08_Struktura` | `04_Struktura` | `Porty`, `Kontenery`, `ModulyApi`, `ZadaniaWorkera`, `Wspolne` |
| `09_Widoki` | `06_SladWymagan` | `RealizacjaWymagan` (`#refinement`), `Spelnianie` (`satisfy`), korzeń ścieżek `satisfy` |

## 5. Zmiany w poszczególnych częściach

### 5.1 Wymagania (`02_Wymagania`)

- `doc` każdego wymagania = brzmienie z tabeli w pracy (już jest na poziomie „co”), poprzedzone
  identyfikatorem (`WYM-F-02. Konto eksperta…`), bo blok pokazuje nazwę, a nie `<'WYM-F-02'>`.
  Identyfikator `<'…'>` zostaje dla `tabela_wymagan.py` (skrypt trzeba dostosować do prefiksu w `doc`).
- Usunąć podpakiety obszarów w `Funkcjonalne`, bo `:>` między pakietami wymaga importów, a krawędź do
  bloku spoza zakresu znika. Obszar zostaje w komentarzu i w tabeli w pracy.
- Zależności wpisać wprost w deklaracji: `requirement <'WYM-F-04'> przydzialTylkoOpublikowanych :
  WymaganieSystemowe :> statusyWiniet, kontaTylkoZZaproszen { … }`. Usunąć pakiet
  `ZaleznosciWymagan` (25 podwójnych bloków `ref requirement` i 25 nierozwiązanych odwołań).
- Usunąć pakiet `Eksploatacja` i `require constraint` wiążące wymagania ze stałymi w kodzie
  (D3; atrybuty wartości, np. `czasBlokady = 15 [min]`, zostają).
- `RealizacjaWymagan` i `Spelnianie` przenieść do `06_SladWymagan`, żeby `satisfy` nie dociągał
  bloków struktury na diagram wymagań.

Propozycja okrojenia (D4). Numery usuniętych wymagań zostają wolne, jak dotąd.

| Wymaganie | Decyzja | Uzasadnienie |
|---|---|---|
| WYM-F-06 wszystkie pytania widoczne | usunąć | szczegół interfejsu |
| WYM-F-08 kierunek cytatu | włączyć do F-07 | to ta sama reguła cytatu |
| WYM-F-10 autozapis szkicu | usunąć | szczegół interfejsu |
| WYM-F-13 dozwolone akcje | usunąć | decyzja implementacyjna |
| WYM-F-22 ślad audytowy | włączyć do F-12 | F-12 już mówi o zdarzeniu audytowym |
| WYM-F-23 wyszukiwanie wiedzy | do decyzji | podgląd bazy dla inżyniera wiedzy (ZAG-04) |
| WYM-N-02 budżet kontekstu | usunąć | nie ma go w pracy |
| WYM-N-05 czas życia sesji | włączyć do N-04 („ochrona konta”) | oba dotyczą logowania |
| WYM-N-11, N-18, N-19 (Eksploatacja) | usunąć | wdrożenie, nie ma ich w pracy |
| WYM-N-15 WCAG | usunąć | propozycja bez ustalonego poziomu |
| WYM-N-17 zadania czekają na moc | włączyć do N-16 | druga połowa tej samej bramki mocy |

Wynik: 19–20 wymagań F zamiast 25 i 11 wymagań N zamiast 18.

Skutki w pracy: usunięte lub scalone numery są cytowane w rozdz. 3 (F-10, F-13, N-02, N-05, N-11)
i rozdz. 4 (F-10, F-13, N-17). Trzeba je przepiąć na wymaganie scalające albo usunąć zdanie;
część może być w `%NOTA%`.

### 5.2 Przypadki użycia (`03_PrzypadkiUzycia`)

- Scalić kroki, których Studio i tak nie łączy relacją `include` (D5): `CytujFragmenty`,
  `ZapiszSzkic` i `ZglosOdpowiedzi` do `OdpowiedzNaWiniete`, a `SkomentujOdpowiedz` i
  `ZaglosujNaOdpowiedz` do `RecenzujOdpowiedzi`. Zostaje 14 przypadków zamiast 19.
- `include` zostawić tam, gdzie niesie sens: zgłoszenie → `KorektaAutomatyczna`,
  `RozstrzygnijRecenzje` → `ZasilenieBazyWiedzy`, `ZaktualizujWiedze` → `RozstrzygnijRecenzje`.
  W etapie 0 sprawdzić, czy da się je narysować (np. `include use case :> X;`); jeśli nie,
  opisać je jednym zdaniem w pracy.
- Ujednolicić nazwy aktorów, bo figurki są grupowane po nazwie: `ekspert`, `recenzent`,
  `inzynierWiedzy`, `lokalnyLlm` (dziś raz `llm`).
- `doc`: bez endpointów i liczb (7 dni, 5 prób, 12 h; te są w wymaganiach).
- `kontekstKliniki` nie może leżeć w pakiecie przypadków, bo jego części z `perform` dochodzą do
  diagramu jako bloki. Pakiet `SystemyZewnetrzne` okroić do `LokalnyLlm` i
  `BazaWiedzyEksperckiej`. `RagKliniki`, `DokumentyMedyczne` i `Hosting` usunąć.

### 5.3 Struktura (`04_Struktura`)

Pakiety pod rysunki:

```
StrukturaElicytacji
  Porty           port def i komunikaty (item def): HTTP, SQL, Ollama, LanguageTool
  Kontenery       SystemElicytacji, Frontend, SerwerApi, Worker, BazaDanychAplikacji   -> rys. 1
  ModulyApi       Auth, Users, Vignettes, Assignments, Proofread, Reviews, Knowledge, Home
  ZadaniaWorkera  JobQueue, JobHandlers, ProofreadJob, ProcessJob, IngestJob, RefitJob
  Wspolne         StateMachine, Compute
```

**Rys. 2, `SystemElicytacji`** (lokalnie, bez otoczenia): części `frontend`, `api`, `worker[1..*]`,
`db` i porty brzegowe `web`, `wiedza`, `ollama`, `languagetool`. Połączenia wyłącznie między
portami tych czterech części i portami brzegowymi:
- `web` ↔ `frontend.web`,
- `frontend.klientApi` → `api.http`,
- `api.sql` → `db.sql`, `worker.sql` → `db.sql`,
- `api` i `worker` → `wiedza`, `ollama`, `languagetool`.

Komunikacja API–worker przez kolejkę: dwa nazwane połączenia `api`–`db` („kolejkowanie zadań”) i
`db`–`worker` („pobranie zadania”), bez odwołań do wnętrza `db` (`db.jobs`, `db.tabelePrzeplywu`
znikają). `BazaDanychAplikacji` bez części wewnętrznych.

**Rys. 3, `SerwerApi`**: moduły, porty `http`, `sql`, `chips`, `ollama`, `languagetool` i
połączenia między modułami (jak dziś, opisuje je praca). `state_machine` deklarowany jako część
zagnieżdżona w użyciu: `part assignments : Assignments { part state_machine : StateMachine; }`,
żeby był widocznym blokiem i dało się do niego podłączyć `reviews`, `proofread` i `knowledge`.

**Rys. 4, `Worker`**: `queue`, `handlers` (z zagnieżdżonymi `proofread`, `process`, `ingest`,
`refit`, zadeklarowanymi w użyciu jak wyżej), `state_machine`, `compute`, porty `sql`, `chips`,
`ollama`, `languagetool`. Połączenia pętli zadania: `compute`–`queue`, `queue`–`handlers`,
`handlers`–`state_machine` (sukces), `queue`–`state_machine` (porażka) i połączenia z portami.

Usunąć: atrybuty-stałe (`POLL_SECONDS`, `ALIVE_*`, `TIMEOUT`, `WATCH_EVERY`, `*_TRUSTS`,
`MAX_ATTEMPTS`, `LEASE`, `INVITE_TTL`…), `exhibit cyklZyciaZadania`, wszystkie metadane `#Kontener`
i `#Modul*`. `doc` bloków: 1–2 zdania „za co odpowiada”, bez opisu algorytmu.
`@OdwolanieDoKodu` zostaje.

### 5.4 Maszyna stanów (`05_StanyPrzydzialu`)

- `state cyklZyciaPrzydzialu` zamienić na `state def CyklZyciaPrzydzialu` (zakres w Studio). Użycie
  w `StateMachine` przez `exhibit state : CyklZyciaPrzydzialu`.
- 12 stanów i 22 przejścia zostają, 1:1 z `TRANSITIONS`.
- Usunąć strażniki aktora i `wRewizji` / `ostatniNieudanyRodzaj`. Etykieta przejścia = sama
  nazwa sygnału (`Rozpocznij`, `Zatwierdz`…). Kto wykonuje akcję i warunki rewizji zostają
  jednym zdaniem w `doc` maszyny.
- Sygnały: jedna linia na sygnał, bez bazowego `SygnalPrzeplywu` i atrybutu `'actor'`. Usunąć
  sygnały zadań i `ZglosWynikZadania`.
- `ZakolejkujZadanie` zostaje jako akcja wejścia w `korekta`, `przetwarzanie`, `ingestia` (praca
  o niej pisze). Parametr przez `:>>`, żeby nie było ostrzeżeń `shadowing`.

### 5.5 Ślad wymagań (`06_SladWymagan`)

- `RealizacjaWymagan` (`#refinement`) przepięty na scalone przypadki użycia i wymagania.
- `Spelnianie` (`satisfy`): korzeń ścieżek zamiast `kontekstKliniki.hosting.system`. Na przykład
  `part srodowisko { part system : SystemElicytacji; part bazaWiedzy : BazaWiedzyEksperckiej; part
  lokalnyLlm : LokalnyLlm; }`, a ścieżki `srodowisko.system.api.auth` itd. Ścieżki do części
  zagnieżdżonych w użyciach (`api.assignments.state_machine`, `worker.handlers.proofread`) sprawdzić
  w etapie 0.
- Ten plik nie ma rysunku w pracy.

### 5.6 Narzędzia i dokumentacja (`docs/sysml`)

- `README.md` (modelu i katalogu) oraz `instrukcja-diagramow.md` przepisać na Studio: tabela
  rysunek → rodzaj → zakres (sekcja 3), układ w `.sysml-layout.json`, nic nie usuwać na diagramie.
- Usunięcie `09_Widoki` usuwa 147 ostrzeżeń (`importVisibility`, `StandardViewDefinitions`).
- Narzędzia starej wtyczki, SysON i Pilota (`render.py`, `push.sh`, `export.sh`, `mono_svg.py`,
  `build_export.py`, `eksport-diagramow*.md`, `docker-compose.yml`, `pilot/`) przestają pasować do
  modelu. D6: usunąć je czy zostawić niezmienione?
- `tabela_wymagan.py`: bez obszaru Eksploatacja; `doc` z prefiksem identyfikatora.
- `.sysml-layout.json` w korzeniu repo: zacząć od czystego pliku (stare klucze dotyczą usuwanych
  elementów) i commitować po ułożeniu rysunków.

## 6. Zmiany w pracy (rozdział 2)

- Usunąć tabelę `satisfy` (podrozdz. „Elementy spełniające wymagania”) i akapit o `#refinement`.
- Usunąć 3 rysunki zależności wymagań, dodać 1 (rys. 5) z opisem kierunku strzałki: od wymagania
  zależnego do wymaganego.
- Tabele wymagań F/N skrócić według D4.
- Przypadki użycia: nowy rysunek (14 przypadków). Opis grup skrócić, bo scalone przypadki nie
  wymagają tłumaczenia `include`. D7: czy zostają obie tabele scenariuszy (`OdpowiedzNaWiniete`,
  `RozstrzygnijRecenzje`)?
- Struktura: rys. 1 i, zależnie od D1, bez BDD modułów. IBD: nowe rys. 2–4.
- Podpisy rysunków: zamiast „widok `x`” podać zakres w Studio (np. „blok `SerwerApi`”).
- Poprawić nieaktualne zdania o wersjach winiet (wiersze 307 i 374; wersje usunęła migracja 0015),
  zdanie o „jedenastu pakietach” (wiersz 8) i o `require constraint` (wiersz 41, jeśli D3).
- D8: czy tabela potrzeb ZAG zostaje w pracy? W modelu zostaje.

## 7. Kolejność prac

0. **Próba w Studio** (osobny plik roboczy, potem usunięty), żeby potwierdzić założenia z sekcji 2:
   - wymaganie z `: WymaganieSystemowe :> a, b` daje strzałki,
   - IBD użycia z portami odziedziczonymi i połączenia port–port,
   - część zagnieżdżona w użyciu (`part assignments : Assignments { part state_machine … }`) jako
     blok i cel połączenia,
   - zakres `state def`,
   - rysowanie `include`,
   - rozwiązywanie ścieżek `satisfy` przez części zagnieżdżone w użyciach.

   Wynik może zmienić punkty 5.2–5.5.
1. Wymagania (5.1) i ślad (5.5). Walidacja.
2. Przypadki użycia (5.2). Walidacja.
3. Struktura (5.3). Walidacja i `describe_diagram ibd/bdd` dla zakresów z sekcji 3.
4. Stany (5.4). Walidacja i `describe_diagram state`.
5. Usunięcie plików 04, 05, 06, 07_StanyZadania i 09; przenumerowanie (D2); dokumentacja (5.6).
6. Ułożenie rysunków w panelu Studio, eksport SVG do pracy, commit `.sysml-layout.json`.
7. Zmiany w pracy (sekcja 6).

## 8. Kryteria odbioru

- `validate`: 0 błędów składni. Ostrzeżenia tylko z braków biblioteki Studio (spodziewane:
  `#refinement` → `ModelingMetadata`), każde opisane w README.
- Każdy rysunek z sekcji 3 da się otworzyć w Studio przez rodzaj i zakres. `describe_diagram`
  nie pokazuje bloków spoza rysunku ani krawędzi do niczego.
- Model ma około 1000–1300 linii (dziś 2823).
- Wszystkie ścieżki `@OdwolanieDoKodu` istnieją, a stany i przejścia zgadzają się z
  `backend/app/assignments/state_machine.py`.

## 9. Decyzje do podjęcia

| | Pytanie | Zalecenie |
|---|---|---|
| D1 | BDD modułów API i workera | (a) bez nich, moduły pokazują IBD |
| D2 | Przenumerować pliki (00–06)? | tak |
| D3 | Usunąć `require constraint`? | tak, zostają same wartości |
| D4 | Lista wymagań do usunięcia lub scalenia (5.1); F-23? | jak w tabeli; F-23 zostawić |
| D5 | Scalić 5 przypadków składowych? | tak |
| D6 | Narzędzia starej wtyczki, SysON i Pilota | usunąć (model zmienia się i tak) |
| D7 | Tabele scenariuszy dwóch przypadków użycia w pracy | zostawić jedną (`OdpowiedzNaWiniete`) |
| D8 | Tabela potrzeb ZAG w pracy | zostawić (krótka, uzasadnia `frame`) |
