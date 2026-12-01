# Model SysML v2 systemu elicytacji wiedzy eksperckiej

Model systemu w notacji tekstowej **SysML v2**, wyprowadzony z **aktualnego kodu** (nie z `docs/*.md`,
które miejscami są nieaktualne). Pokazuje jeden przepływ: od wypowiedzi pacjenta, przez sesję elicytacji
z winietą, korektę, recenzję i decyzję, po bazę wiedzy, z której korzysta **osobny RAG kliniki**.

Wartości docelowe wymagań (atrybuty bez wartości) i elementy `@Propozycja` są do uzupełnienia przez autora.

## Konwencja nazw

- **Po polsku** (bez znaków diakrytycznych w identyfikatorach) jest poziom biznesowy: interesariusze,
  potrzeby, wymagania, przypadki użycia, kroki procesu, a także stany i sygnały
  maszyn stanów (`korekta`, `DoRecenzji`; kod w ich `doc` i w tabeli niżej) oraz wszystkie opisy `doc`.
- **Po angielsku, dokładnie jak w kodzie**, jest to, co wskazuje kod: bloki i moduły (`assignments`,
  `state_machine`, `compute`, `jobs`), klasy ORM (`Assignment`, `Submission`, `KnowledgeUnit`, `Job`),
  wartości wyliczeń (`State::in_progress`, `Action::submit_for_review`, `Actor::assignee`),
  rodzaje zadań, stałe (`MAX_ATTEMPTS`, `LEASE`) i ścieżki API w komunikatach sekwencji.
  `def` są w PascalCase, a usage mają nazwę z kodu (dozwolony snake_case).
- Nazwy będące słowami kluczowymi SysML są w cudzysłowie: `'state'`, `'action'`, `'actor'`.
- `@OdwolanieDoKodu { sciezka = "..."; }` wskazuje plik lub katalog w repozytorium.

## Pliki

| Plik | Pakiet | Zawartość |
|---|---|---|
| `00_Biblioteka.sysml` | `BibliotekaElicytacji` | `Aktor` (abstrakcyjny typ bazowy aktorów); metadane `@OdwolanieDoKodu`, `@Zaimplementowane`, `@Propozycja`, `@Planowane`; metadane diagramów struktury `#Kontener`, `#ModulApi`, `#ModulWorkera` |
| `01_Interesariusze.sysml` | `InteresariuszeElicytacji` | interesariusze (pacjent, ekspert, recenzent, inżynier wiedzy, klinicysta) i ich potrzeby (`concern` ZAG-01..09) |
| `02_Wymagania.sysml` | `WymaganiaElicytacji` | wymagania WYM-F / WYM-N z `frame` do potrzeb, w podpakietach obszarów (`Funkcjonalne::Dostep`, `Niefunkcjonalne::Niezawodnosc`…; wdrożeniowe w `Niefunkcjonalne::Eksploatacja`, bez widoku); pakiety `ZaleznosciWymagan` (łańcuchy wymagań funkcjonalnych, `:>`), `RealizacjaWymagan` (przypadek użycia → wymaganie, `#refinement`) i `Spelnianie` (`satisfy`) |
| `03_Kontekst.sysml` | `KontekstElicytacji` | systemy zewnętrzne, `kontekstKliniki` (diagram kontekstu, tory procesu, przepływy `flow`), przypadki użycia |
| `04_Proces.sysml` | `ProcesElicytacji` | proces biznesowy: przed systemem / system elicytacji / RAG kliniki |
| `05_Sekwencja.sysml` | `SekwencjaElicytacji` | sesja elicytacji (jeden przydział), system jako czarna skrzynka (komunikaty z `StrukturaElicytacji::Porty`; odpowiedzi HTTP tylko po odpytaniu API) |
| `06_Dane.sysml` | `DaneElicytacji` | klasy ORM (`Vignette`, `Assignment`, `KnowledgeUnit`…), ich powiązania (`schematApp`: klucze obce) i wyliczenia z kodu (`State`, `Action`, `Actor`, `JobKind`, `JobStatus`, `VignetteStatus`, `UnitStatus`) |
| `07_Stany.sysml` | `StanyElicytacji` | sygnały przepływu (`Sygnaly`), `ZakolejkujZadanie`, `ZglosWynikZadania`; `cyklZyciaPrzydzialu` |
| `07_StanyZadania.sysml` | `StanyZadania` | `cyklZyciaZadania` (osobny plik, bo widok State rysuje wszystkie maszyny z wczytanych plików) |
| `08_Struktura.sysml` | `StrukturaElicytacji` | podpakiety jak w kodzie: `Kontenery` (`SystemElicytacji`, `Frontend`, `SerwerApi`, `Worker`, `BazaDanychAplikacji`; IBD systemu z przepływami), `ModulyApi` (moduły API), `Zadania` (kolejka i zadania workera), `Wspolne` (`StateMachine`, `Compute`), `Porty` (komunikaty i porty) |
| `09_Widoki.sysml` | `WidokiElicytacji` | 24 widoki (diagramy) pod pracę inżynierską i wizualizator VS Code; `view def CaseView` dla diagramu przypadków użycia |

Zależności między pakietami (importy) idą w jedną stronę, bez cykli:
Biblioteka ← Interesariusze, Dane; Dane ← Stany, Proces; Stany ← Struktura; Struktura, Proces ←
Kontekst; Kontekst, Struktura ← Sekwencja, Wymagania. Widoki tylko wskazują elementy (`expose`).
Nazwy są po polsku; po angielsku zostają tylko odwołania do kodu (moduły, klasy ORM, stany, akcje,
stałe, ścieżki API) oraz nazwy produktów (Ollama, LanguageTool).

## Widoki (diagramy)

Typ widoku (albo `render`) wybiera diagram w wizualizatorze wtyczki SysML v2 dla VS Code:
**SysML: Visualize Model** na folderze `src/model/`, potem menu widoków → **SysML Views** → nazwa
widoku. Krok po kroku, rysunek po rysunku: `../../instrukcja-diagramow.md`. Widoki standardowe
są typowane bezpośrednio, bo panel rozpoznaje typ tylko po nazwie typu samego widoku. Wyjątek to
`CaseView`: nie ma go w bibliotece standardowej. Eksport rysuje go jako Case, a panel jako General
(w panelu Case wybiera się przyciskiem **Case**; pokazuje tych samych aktorów i przypadki użycia).

Zachowanie wizualizatora, które wpływa na model widoków:
- Układu nie da się wybrać w tekście modelu. Widoki General i Interconnection startują w siatce (Grid),
  a przycisk układu jest w widokach z **SysML Views** ukryty, choć jego stan w nich obowiązuje. Układ
  automatyczny (warstwowy, według połączeń): menu widoków → **General** → kliknij **▦ Grid**, aż pokaże
  **⇄ Connection** → dopiero potem wybierz widok. Działa do zamknięcia panelu.
- Bloczki można przeciągać w obu układach (linie idą za nimi), a SVG z panelu zapisuje ich położenie.
  Ręczny układ znika po przejściu do innego widoku, zmianie rozmiaru panelu albo modelu, więc eksport
  trzeba zrobić od razu.
- General nie rysuje `frame`. Interconnection nie rysuje połączeń części z portem brzegowym bloku,
  więc w `wnetrzeSerweraApi` i `wnetrzeWorkera` widać tylko wywołania między modułami.
- Relacja między elementami rysuje się tylko, gdy cel nie ma identyfikatora `<...>` (panel nazywa element
  `<WYM-F-01> nazwa`, a relacja wskazuje samą nazwę); stąd `WYM_F_xx` w `ZaleznosciWymagan`.
- Połączenia i przejścia stanów nie podlegają `expose`: rysuje się każde, którego oba końce mają na rysunku
  element o tej nazwie. Widok State dorysowuje też końce przejść z innych maszyn,
  chyba że maszyna jest użyciem (`state`, nie `state def`) wskazanym przez `expose` bez `::**`; `done` rysuje jako zwykły
  stan, więc stany końcowe nie mają przejść wyjściowych.
- Widok Case w panelu zawęża się pakietem (**Package**); dlatego przypadki użycia są w podpakietach.
- Relacje wymagań funkcjonalnych są w `ZaleznosciWymagan`; `frame`, `satisfy` (rysowane z jednego węzła `kontekstKliniki`)
  i `#refinement` (nieodczytywane) nie dają na diagramie połączeń. Widoki wymagań są więc tabelami
  (`GridView` + `render asElementTable`) o stałych kolumnach wtyczki (Name, Type, Typed By); tabelę do pracy
  (ID, treść, potrzeby, status) generuje `../../tabela_wymagan.py` do `../../tabela-wymagan.md`.
- `expose P::**` spłaszcza hierarchię (każdy potomek trafia też na najwyższy poziom).
- Wyrażenie `filter` dociera do wizualizatora bez spacji (`@A or @B` → `@Aor@B`), więc działa tylko
  jeden warunek. Widoki struktury filtrują więc po jednej metadanej (`filter @Kontener;`), którą bloki
  i części dostają prefiksem (`#Kontener part def Worker`); metadana w ciele (`@Kontener;`) nie jest
  przez wtyczkę odczytywana. Bez filtra General rysuje porty, połączenia, przepływy i stany jako
  osobne węzły.
- Diagram Package wtyczki to płaska siatka wszystkich pakietów (bez zagnieżdżenia), a importów ani
  `dependency` wtyczka nie odczytuje; dlatego nie ma widoku pakietów.

| Widok | Typ widoku → diagram w wizualizatorze | Diagram SysML v1 (Visual Paradigm) | Źródło |
|---|---|---|---|
| `wymaganiaFunkcjonalne` | `GridView` + `render asElementTable` → Table | tabela wymagań WYM-F | `02` |
| `wymaganiaNiefunkcjonalne` | `GridView` + `render asElementTable` → Table | tabela wymagań WYM-N bez `Eksploatacja` | `02` |
| `zaleznosciOdpowiadanie`, `zaleznosciPrzeplyw`, `zaleznosciBazaWiedzy` | `GeneralView` → General | Requirement Diagram (req), zależności WYM-F w trzech kawałkach | `02` |
| `przypadkiUzycia` | `CaseView` → Case (w panelu: przycisk Case) | Use Case Diagram (uc), przegląd | `03` |
| `przypadkiUzyciaEksperta` | `CaseView` → Case | Use Case Diagram (uc): ekspert i recenzent | `03` |
| `przypadkiUzyciaInzynieraWiedzy` | `CaseView` → Case | Use Case Diagram (uc): inżynier wiedzy | `03` |
| `procesElicytacji` | `ActionFlowView` → Action Flow | Activity Diagram (act), tylko część `elicytacja` | `04` |
| `strukturaSystemu` | `GeneralView` + `filter @Kontener` → General | Block Definition Diagram (bdd), kontenery | `08` |
| `strukturaApi` | `GeneralView` + `filter @ModulApi` → General | Block Definition Diagram (bdd), moduły API | `08` |
| `strukturaApiSesja`, `strukturaApiZarzadzanie` | `GeneralView` + `filter @ModulApiSesji` / `@ModulApiZarzadzania` → General | bdd, moduły API w dwóch kawałkach | `08` |
| `strukturaWorkera` | `GeneralView` + `filter @ModulWorkera` → General | Block Definition Diagram (bdd), worker i zadania | `08` |
| `klasyDanych` | `GeneralView` → General | Block Definition Diagram (bdd), klasy danych z atrybutami | `06` |
| `modelDanych`, `modelDanychOdpowiedz`, `modelDanychWiedza` | `InterconnectionView` → Interconnection | Internal Block Diagram (ibd), powiązania danych (całość i dwa kawałki) | `06` |
| `wnetrzeSystemu` | `InterconnectionView` → Interconnection | Internal Block Diagram (ibd), system | `08` |
| `wnetrzeSystemuApi`, `wnetrzeSystemuWorker` | `InterconnectionView` → Interconnection | ibd, kawałki `wnetrzeSystemu` | `08` |
| `wnetrzeSerweraApi` | `InterconnectionView` → Interconnection | Internal Block Diagram (ibd), `SerwerApi` | `08` |
| `wnetrzeWorkera` | `InterconnectionView` → Interconnection | Internal Block Diagram (ibd), `Worker` | `08` |
| `stanyPrzydzialu` | `StateTransitionView` → State Transition | State Machine Diagram (stm) | `07` |

Bez widoku (elementy zostają w modelu, w pracy opisane tekstem albo tabelą): kontekst kliniki
(`kontekstKliniki`, RAG kliniki, baza wiedzy, hosting, lokalne modele), proces poza systemem
(`zebranieWypowiedziPacjenta`, `wykorzystanieWKlinice`), sekwencja `SesjaElicytacji`, interesariusze
i potrzeby, `satisfy` (`Spelnianie`), `cyklZyciaZadania`, wymagania `Niefunkcjonalne::Eksploatacja`.
Usunięte widoki (`kontekstSystemu`, `sekwencjaSesjiElicytacji`, `interesariuszeIPotrzeby`,
`spelnianieWymagan`, `pakietyModelu`, `stanyZadania`) są w historii gita. Audyt modelu i dobór
diagramów do pracy: `notes/sysml-audyt-i-zakres-pracy.md`.

Powiązania potrzeba → wymaganie (`frame`), przypadek użycia → wymaganie (`RealizacjaWymagan`) i `satisfy`
przegląda się jako macierz: **SysML: Edit Model** → Traceability.

Najważniejsze decyzje w modelu:

- **Granica systemu** to `kontekstKliniki.hosting.system`. Baza wiedzy (schemat `chips`) jest osobnym
  elementem: system tylko do niej zapisuje, RAG kliniki tylko z niej czyta (`expert-knowledge-rag`,
  transakcje READ ONLY). Fizycznie to ta sama instancja PostgreSQL co schemat `app`.
- **Interesariusz a aktor.** Aktorem jest ten, kto sam korzysta z systemu: `Ekspert` (i przez niego
  `Recenzent`), `InzynierWiedzy` i `LokalnyLlm` dziedziczą po `BibliotekaElicytacji::Aktor`. Pacjent
  i klinicysta są interesariuszami, ale nie aktorami. W SysML v2 `actor` jest rolą w przypadku
  użycia, a nie osobnym rodzajem elementu, dlatego podział zapisuje abstrakcyjny typ bazowy.
- **Inżynier wiedzy** to rola administratora w aplikacji. Deweloper (autor systemu) nie jest aktorem
  ani interesariuszem: wdrożenie, CI/CD i testy są poza modelem.
- **Tory** diagramu czynności są zapisane jako `perform` w częściach `kontekstKliniki`; wykonawca jest
  też w pierwszym zdaniu `doc` każdego kroku (na wypadek, gdyby narzędzie nie rysowało torów).
- **Gdzie leży logika** (`wnetrzeSystemu`): akcje osób idą przez API do `state_machine.transition()`,
  który w jednej transakcji zapisuje stan, zdarzenie audytowe i zadanie (`JOB_ON_ENTRY`); worker
  pobiera zadania z tabeli `jobs` i sam woła `transition()` jako `system`. Etapy przekazują sobie dane
  przez bazę, nie w pamięci. Połączenia między modułami a tabelami są logiczne; fizycznie biegną
  przez porty `sql` (delegowane wewnątrz `SerwerApi`, `Worker` i `BazaDanychAplikacji`).
- **Maszyny stanów są sprzężone**: wejście przydziału w stan zadania tworzy `Job` (`ZakolejkujZadanie`),
  a koniec zadania wysyła do przydziału sygnał powodzenia albo błędu (`ZglosWynikZadania`).
- **HTTP w sekwencji**: system niczego nie wysyła do przeglądarki sam; o końcu zadania w tle frontend
  dowiaduje się, odpytując API.

## Słowniczek: pojęcie ↔ kod

| Pojęcie | W kodzie |
|---|---|
| winieta | `Vignette` (`draft` → `published` → `retired`); kod `V001`, `V002`… z sekwencji `vignette_code_seq`; zmiana tekstu = nowa winieta (`duplicate`) |
| przydział | `Assignment`, stan `Assignment.state` |
| sesja elicytacji | jeden przydział, od stanu `przydzielony` do `wBazieWiedzy`; w bazie wiedzy `session_id` = id przydziału. Część eksperta (start → submit) to przypadek użycia `OdpowiedzNaWiniete` |
| szkic, zgłoszenie | `AnswerDraft`, `Submission` |
| cytat (chip [n]) | podświetlenie (`highlight`) |
| korekta, sprawdzenie korekty | `proofread` (`ProofreadRound`, `AnswerRevision`), stan `sprawdzanieKorekty` |
| recenzja koleżeńska | `peer_review` (`ReviewParticipant`, `AnswerComment`, `AnswerVote`) |
| decyzja | `AnswerDecision` (`approve` / `reject` / `request_changes`) |
| rekord ustaleń, jednostka wiedzy | `AnswerFindings`, `KnowledgeUnit` (`fragment`, `case`) |
| rewizja wiedzy | `Action::revise`, `Action::discard_revision` (przejścia t20–t22), `Assignment.ingested_round`, `UnitStatus::superseded` z `superseded_by` |
| przetwarzanie, ingestia | zadania `process`, `ingest` |
| zadanie w tle | `Job`, `JobKind`, `JobStatus` |
| bramka mocy | `compute.py`, `REQUIRE_COMPUTE`, `503 compute_unavailable` |
| baza wiedzy | schemat `chips` (pgvector + BM25) |
| inżynier wiedzy, ekspert, recenzent, system | aktorzy `admin`, `assignee`, `reviewer`, `system` |

## Stany i sygnały ↔ kod

| Stan przydziału | `State::` | Sygnał | `Action::` |
|---|---|---|---|
| `przydzielony` | `assigned` | `Rozpocznij` | `start` |
| `odpowiadanie` | `in_progress` | `Anuluj` | `cancel` |
| `korekta` | `proofreading` | `Zglos` | `submit` |
| `sprawdzanieKorekty` | `proofread_check` | `Skorygowano` | `proofread_succeeded` |
| `recenzja` | `peer_review` | `BladKorekty` | `proofread_failed` |
| `przetwarzanie` | `processing` | `DoRecenzji` | `submit_for_review` |
| `bladPrzetwarzania` | `processing_failed` | `Przetworzono` | `processing_succeeded` |
| `ingestia` | `ingesting` | `BladPrzetwarzania` | `processing_failed` |
| `bladIngestii` | `ingestion_failed` | `PonowKorekte` | `retry_proofread` |
| `wBazieWiedzy` | `ingested` | `PonowPrzetwarzanie` | `retry_processing` |
| `odrzucony` | `rejected` | `PonowIngestie` | `retry_ingestion` |
| `anulowany` | `cancelled` | `Zatwierdz` | `approve_answers` |
|  |  | `DoPoprawy` | `request_changes` |
|  |  | `Odrzuc` | `reject_all_answers` |
|  |  | `Wgrano` | `ingestion_succeeded` |
|  |  | `BladIngestii` | `ingestion_failed` |

Stany zadania (`JobStatus::`): `oczekujace` = `queued`, `wykonywane` = `running`, `wykonane` = `done`, `nieudane` = `failed`.

## Jak otworzyć i sprawdzić

1. **VS Code + wtyczka SysML v2** (zalecane): otwórz katalog `docs/sysml/src/model/`; diagramy przez
   **SysML: Visualize Model** (sekcja „Widoki”), eksport do PNG/SVG przez **SysML: Export Visualization**.
   Wtyczka sprawdza składnię i typy; nie sprawdza końców `flow` ani celów `dependency`.
2. **Visual Paradigm (SysML 1.x)**: widoki z tabeli przerysuj jako diagramy odpowiedniego typu.
   Model tekstowy pozostaje źródłem prawdy.
3. SysON (`docs/sysml/README.md`, `./push.sh`) nie jest już używany.

## Do uzupełnienia

- `WYM-N-15 dostepnoscInterfejsu`: `poziomWcag` (np. "2.1 AA").
- `Compute.REQUIRE_COMPUTE`: bez wartości, bo zależy od środowiska (produkcja true, dev i testy false).
- Bez `satisfy`: `WYM-N-11 dostepnosc` (0,99), `WYM-N-13 jakoscWyszukiwania` (progi z testu regresji),
  `WYM-N-15`.
- `WYM-N-01 modeleLokalne`, `WYM-N-21 anonimowaWinieta` (@Propozycja): potwierdzić.
- `WYM-N-10 usuwanieDanychRodo` (@Planowane): element spełniający po implementacji.
- `RagKliniki` i część procesu `wykorzystanieWKlinice` (@Propozycja): to nie jest część systemu.
- `WYM-F-17 administratorDecyduje` doprecyzowują też `SkomentujOdpowiedz` i `ZaglosujNaOdpowiedz`;
  do decyzji: osobne wymaganie „recenzenci komentują i głosują”.
- `WYM-F-20 aktualizacjaWiedzy` (rewizja wiedzy w bazie) zajęło dawny wolny numer.
- Numery `WYM-N-08`, `WYM-N-09`, `WYM-N-14` i `WYM-N-20` są wolne (usunięte wymagania); numerów nie przesuwano.

## Rozbieżności kod ↔ dokumentacja

Model idzie za kodem. W `docs/` są nieaktualne opisy:

- **Brak bramki między pytaniami.** Wszystkie zadane pytania są widoczne od razu
  (`_visible_questions` w `backend/app/assignments/service.py`).
- **Inne stany przepływu** niż w `notes/backend-workflow.md`. Kod: `proofreading → proofread_check →
  peer_review → processing → ingesting`. Dokumentacja: `processing → expert_check → building_units → …`.

## Historia

Wcześniejsza, pełniejsza wersja modelu (37 widoków: plan testów, macierze alokacji, wdrożenie
produkcyjne i deweloperskie, CI/CD, parametryka, szczegółowa ścieżka przetwarzania) jest w historii
gita, w commicie `d35647d`.
