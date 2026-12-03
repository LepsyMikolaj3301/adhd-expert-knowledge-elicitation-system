# Model SysML: audyt i zakres diagramów do pracy inżynierskiej

Stan modelu `docs/sysml/src/model/` na 24.11.2026, po przycięciu widoków pod pracę. Model jest źródłem
prawdy; ten plik zbiera wynik audytu, uszeregowane potrzeby, wymagania i przypadki użycia oraz
propozycję, co pokazać w pracy. Układ rozdziałów: `docs/sysml/uklad-pracy-inzynierskiej.md`.

## 1. Wynik audytu

### Spójność

| Sprawdzenie | Wynik |
|---|---|
| Importy między pakietami | bez cykli: Biblioteka ← Interesariusze, Dane; Dane ← Stany, Proces; Stany ← Struktura; Struktura, Proces ← Kontekst; Sekwencja i Wymagania na górze |
| `satisfy` (36), `#refinement` (33), `frame` | każdy cel istnieje |
| Końce `flow` / `connect` (03, 08), `perform` (03 → 04) | wszystkie się rozwiązują |
| Maszyna stanów przydziału a kod | 12 stanów, 18 akcji, 22 przejścia zgodne z `backend/app/assignments/states.py` i `TRANSITIONS` (t20–t22: rewizja wiedzy w bazie; strażnik `wRewizji` odpowiada `Assignment.in_revision`) |
| LSP wtyczki SysML v2 (sam folder modelu) | 0 błędów; 5 ostrzeżeń „unsatisfied” dla wymagań celowo bez `satisfy` (N-10, N-11, N-13, N-15, N-21) |
| Wymagania bez potrzeby (`frame`) | 0 (przed audytem: 15) |

### Poprawione w tym audycie

1. 15 wymagań bez `frame` dostało potrzebę; dodana potrzeba ZAG-09 `ciagloscPracy`.
2. Wymagania wdrożeniowe N-11, N-18, N-19 przeniesione do obszaru `Niefunkcjonalne::Eksploatacja`
   (są w modelu, nie ma ich w widoku wymagań niefunkcjonalnych).
3. Nieaktualne opisy: lista wolnych numerów wymagań (F-20, N-08, N-09, N-14, N-20), odwołanie do
   `06_Struktura` (jest `08_Struktura`), liczba plików w opisie widoków.
4. `docs/sysml/render.py`: masowa zmiana nazw zepsuła import (`urllib.zapytanie` zamiast `urllib.request`);
   poprawione także ścieżki `Kontenery::SerwerApi` i `Kontenery::Worker`.
5. Widoki przycięte i podzielone (niżej).

### Do decyzji (bez zmian w modelu)

- WYM-F-17 `administratorDecyduje` jest doprecyzowane także przez `SkomentujOdpowiedz` i
  `ZaglosujNaOdpowiedz`, a komentowanie i głosowanie nie jest decyzją inżyniera wiedzy. Czyściej byłoby
  dodać osobne wymaganie „recenzenci komentują i głosują” (WYM-F-20 zajęła od 30.11 aktualizacja wiedzy).
- W kodzie `UnitStatus` ma wartości `pending` i `rejected`, których nic nie ustawia (jednostka powstaje
  od razu jako `approved`, potem `ingested`, a dalej `superseded` po rewizji albo `removed`).
- Eksport SVG (`docs/sysml/eksport-diagramow.export.*`) pochodzi z 23.11: trzeba go zrobić od nowa
  z `docs/sysml/eksport-diagramow.md`.

### Widoki: przed i po

| Widok przed | Ocena | Teraz |
|---|---|---|
| `wymagania` | drzewo z 41 wymaganiami i 10 obszarami, za duże na stronę | `wymaganiaFunkcjonalne` (24) i `wymaganiaNiefunkcjonalne` (14, bez Eksploatacji), jako tabele; wymagania nie mają relacji, które wtyczka umie narysować |
| `przypadkiUzycia` | 18 przypadków, 4 aktorów, eksport 1223×2254 px | zostaje jako przegląd + `przypadkiUzyciaEksperta` (11) i `przypadkiUzyciaInzynieraWiedzy` (8) |
| `procesBiznesowy` | zawierał tor RAG kliniki i krok przed systemem | `procesElicytacji`: tylko część `elicytacja` |
| `wnetrzeSystemu` | główne IBD, 24 elementy | zostaje + `wnetrzeSerweraApi` (27) i `wnetrzeWorkera` (22) |
| `strukturaSystemu`, `strukturaApi`, `strukturaWorkera`, `modelDanych` (15 klas i wyliczeń) | rozmiary dobre | bez zmian |
| `stanyPrzydzialu` | 12 stanów, 22 przejścia, 830×1375 px | bez zmian |
| `spelnianieWymagan` | 41 wymagań, cały `hosting::**` i 36 `satisfy` w siatce, nieczytelny; pokazuje hosting | usunięty; zamiast niego macierz Traceability |
| `kontekstSystemu` | kontekst kliniki i hosting | usunięty |
| `sekwencjaSesjiElicytacji` | 7 linii życia, 22 komunikaty, w tym RAG kliniki i baza wiedzy | usunięty |
| `interesariuszeIPotrzeby`, `pakietyModelu`, `stanyZadania` | poza potrzebami pracy | usunięte |

Usunięte widoki wracają z historii gita. Elementy, które pokazywały, zostały w modelu.

### Widoki po zmianach (14)

| Widok | Diagram | Pokazuje |
|---|---|---|
| `wymaganiaFunkcjonalne` | tabela | WYM-F z obszarów: dostęp, winiety, odpowiadanie, przepływ pracy, korekta i recenzja, baza wiedzy |
| `wymaganiaNiefunkcjonalne` | tabela | WYM-N z obszarów: bezpieczeństwo i prywatność, modele językowe, niezawodność, jakość użytkowa |
| `przypadkiUzycia` | uc | wszystkie przypadki użycia i aktorzy |
| `przypadkiUzyciaEksperta` | uc | ekspert i recenzent |
| `przypadkiUzyciaInzynieraWiedzy` | uc | inżynier wiedzy |
| `procesElicytacji` | act | od przygotowania winiety do zapisu jednostek w bazie wiedzy |
| `strukturaSystemu` | bdd | system: frontend, API, worker, baza |
| `strukturaApi` | bdd | moduły API |
| `strukturaWorkera` | bdd | kolejka i zadania workera |
| `modelDanych` | bdd | klasy ORM i wyliczenia |
| `wnetrzeSystemu` | ibd | porty, przepływy, praca przekazywana przez bazę |
| `wnetrzeSerweraApi` | ibd | moduły API i ich porty |
| `wnetrzeWorkera` | ibd | kolejka, obsługa zadań, maszyna stanów, bramka mocy (pokazuje też atrybuty i `exhibit state`) |
| `stanyPrzydzialu` | stm | cykl życia przydziału, 22 przejścia |

## 2. Potrzeby (od najważniejszych)

| Poz. | ID | Nazwa | Potrzeba | Interesariusze |
|---|---|---|---|---|
| 1 | ZAG-01 | `wiernoscWiedzy` | w bazie wiedzy są słowa eksperta, sprawdzone przez niego po korekcie | inżynier wiedzy, klinicysta |
| 2 | ZAG-08 | `wiedzaDlaRagKliniki` | klinika dołącza wiedzę do swojego RAG bez przebudowy i bez prawa zapisu | klinicysta |
| 3 | ZAG-07 | `ochronaDanychPacjenta` | z winiety ani z bazy wiedzy nie da się zidentyfikować pacjenta | pacjent |
| 4 | ZAG-04 | `kontrolaNadBazaWiedzy` | inżynier wiedzy decyduje, co trafia do bazy, i może to usunąć | inżynier wiedzy |
| 5 | ZAG-06 | `sladowalnosc` | każdą jednostkę i zmianę stanu da się odtworzyć do źródła | inżynier wiedzy, klinicysta |
| 6 | ZAG-05 | `prywatnoscEksperta` | ekspert nie występuje z nazwiska (RODO) | ekspert |
| 7 | ZAG-02 | `odpowiedziBezWplywu` | odpowiedź nie jest zabarwiona cudzymi odpowiedziami ani zamysłem autora winiety | inżynier wiedzy |
| 8 | ZAG-09 | `ciagloscPracy` | praca nie ginie przy awariach; zadania kończą się albo dają się ponowić | inżynier wiedzy, ekspert |
| 9 | ZAG-03 | `malyNakladEksperta` | ekspert poświęca czas na wiedzę, nie na narzędzie | ekspert |

## 3. Wymagania funkcjonalne (od najważniejszych)

Wszystkie 24 mają status @Zaimplementowane.

| Poz. | ID | Nazwa | Co wymaga | Potrzeby | Spełnia |
|---|---|---|---|---|---|
| 1 | WYM-F-12 | `jedenPunktPrzejsc` | stan przydziału zmienia tylko `transition()`: stan, zdarzenie audytowe i zadanie w jednej transakcji | ZAG-06 | `api.assignments.state_machine` |
| 2 | WYM-F-17 | `administratorDecyduje` | tylko inżynier wiedzy decyduje per pytanie: approve, reject, request_changes | ZAG-04 | `api.reviews` |
| 3 | WYM-F-18 | `budowaJednostek` | zatwierdzone odpowiedzi cięte na jednostki `fragment` i `case` | ZAG-01 | `worker.handlers.process` |
| 4 | WYM-F-19 | `ingestiaJednostek` | jednostki osadzone (bge-m3 + BM25) i zapisane w `chips` | ZAG-06 | `worker.handlers.ingest` |
| 5 | WYM-F-25 | `udostepnienieBazyWiedzy` | baza wiedzy dostępna dla RAG kliniki przez expert-knowledge-rag, tylko READ ONLY | ZAG-08 | `bazaWiedzy` |
| 6 | WYM-F-07 | `cytatyZgodneZWinieta` | cytaty numerowane bez przerw, zgodne z tekstem winiety | ZAG-01 | `api.assignments` |
| 7 | WYM-F-15 | `autorSprawdzaKorekte` | autor sprawdza i poprawia wynik korekty przed recenzją | ZAG-01 | `api.proofread` |
| 8 | WYM-F-14 | `automatycznaKorekta` | LanguageTool, redakcja LLM, odrzucenie śmieci, wiązanie zdań z cytatami | ZAG-03 | `worker.handlers.proofread` |
| 9 | WYM-F-11 | `niezmienneZgloszenie` | zgłoszenie niezmienne (wyzwalacz), ze skrótem winiety i pseudonimem | ZAG-06 | `db` |
| 10 | WYM-F-09 | `kompletneZgloszenie` | zgłoszenie wymaga odpowiedzi na każde zadane pytanie | ZAG-03 | `api.assignments` |
| 11 | WYM-F-16 | `otwartaRecenzja` | kto może recenzować; otwarcie recenzji wyklucza z przydziału tej winiety | ZAG-02 | `api.reviews` |
| 12 | WYM-F-05 | `ukrytyProjektWiniety` | pole `design` nie trafia do ekspertów ani recenzentów | ZAG-02 | `api.assignments` |
| 13 | WYM-F-22 | `sladAudytowy` | każde przejście stanu zapisuje zdarzenie audytowe | ZAG-06 | `api.assignments.state_machine` |
| 14 | WYM-F-24 | `usuwanieWiedzy` | usunięcie jednostki albo wiedzy eksperta, przeliczenie BM25 | ZAG-04 | `api.knowledge` |
| 15 | WYM-F-04 | `przydzialTylkoOpublikowanych` | przydzielić można tylko opublikowaną winietę; ekspert najwyżej raz | ZAG-06 | `api.assignments` |
| 16 | WYM-F-03 | `statusyWiniet` | winieta: draft → published → retired; kod nadaje system; zmiana tekstu = nowa winieta | ZAG-06 | `api.vignettes` |
| 17 | WYM-F-01 | `dostepWgRol` | role admin i expert sprawdzane w każdym wywołaniu API | ZAG-05, ZAG-04 | `api.auth` |
| 18 | WYM-F-02 | `kontaTylkoZZaproszen` | konto eksperta tylko z zaproszenia (7 dni) | ZAG-04 | `api.auth` |
| 19 | WYM-F-08 | `kierunekCytatu` | każdy cytat ma kierunek: toward / away / neutral / unclear | ZAG-01 | `api.assignments` |
| 20 | WYM-F-06 | `wszystkiePytaniaWidoczne` | ekspert widzi od razu wszystkie zadane pytania | ZAG-03 | `api.assignments` |
| 21 | WYM-F-13 | `dozwoloneAkcje` | widok przydziału zawiera `allowed_actions`; frontend nie powiela reguł | ZAG-03 | `api.assignments` |
| 22 | WYM-F-21 | `ponawianieNieudanychZadan` | inżynier wiedzy ponawia nieudaną korektę, przetwarzanie lub ingestię | ZAG-09 | `api.assignments` |
| 23 | WYM-F-10 | `autozapisSzkicu` | szkic z numerem wersji; nieaktualna karta dostaje `draft_conflict` | ZAG-03 | `api.assignments` |
| 24 | WYM-F-23 | `wyszukiwanieWiedzy` | podgląd bazy wiedzy tymi samymi retrieverami co RAG kliniki, k ≤ 20 | ZAG-04 | `api.knowledge` |
| 25 | WYM-F-20 | `aktualizacjaWiedzy` | rewizja odpowiedzi w bazie wiedzy; nowa runda zastępuje poprzednią po ingestii, poprzednia zostaje jako historia | ZAG-04, ZAG-06, ZAG-01 | `api.assignments`, `worker.handlers.ingest` |

## 4. Wymagania niefunkcjonalne (od najważniejszych)

| Poz. | ID | Nazwa | Co wymaga | Potrzeby | Status | Spełnia |
|---|---|---|---|---|---|---|
| 1 | WYM-N-01 | `modeleLokalne` | modele działają lokalnie; dane nie trafiają do zewnętrznych usług AI | ZAG-05, ZAG-07 | @Propozycja | `lokalnyLlm` |
| 2 | WYM-N-06 | `pseudonimizacja` | zgłoszenia i baza wiedzy identyfikują eksperta pseudonimem | ZAG-05 | @Zaimplementowane | `api.assignments` |
| 3 | WYM-N-21 | `anonimowaWinieta` | tekst winiety bez danych identyfikujących pacjenta (obowiązek inżyniera wiedzy) | ZAG-07 | @Propozycja | — |
| 4 | WYM-N-13 | `jakoscWyszukiwania` | hit@4 ≥ 0,8, MRR ≥ 0,5, nDCG@10 ≥ 0,4, spadek ≤ 0,02 od linii bazowej | ZAG-08 | bez znacznika | — (weryfikuje ewaluacja) |
| 5 | WYM-N-17 | `zadaniaCzekajaNaMoc` | worker czeka na maszynę z modelami; błąd przy braku mocy nie zużywa próby | ZAG-01 | @Zaimplementowane | `worker.compute` |
| 6 | WYM-N-16 | `gotowoscMocyPrzedZadaniem` | bez gotowych modeli 503 `compute_unavailable`, zanim cokolwiek się zmieni | ZAG-03 | @Zaimplementowane | `api.compute` |
| 7 | WYM-N-03 | `ograniczonePonawianieZadan` | najwyżej 3 próby, dzierżawa 5 min | ZAG-09 | @Zaimplementowane | `worker.queue` |
| 8 | WYM-N-12 | `szybkoscDzialania` | żądanie osoby nie czeka na modele; praca modeli w tle | ZAG-03 | @Zaimplementowane | `api.assignments.state_machine` |
| 9 | WYM-N-02 | `budzetKontekstu` | każde wywołanie LLM mieści się w `num_ctx` 8192 | ZAG-01 | @Zaimplementowane | `worker.handlers.proofread` |
| 10 | WYM-N-10 | `usuwanieDanychRodo` | usunięcie jednostki, zgłoszenia albo eksperta z odpowiedziami | ZAG-05 | @Planowane | — |
| 11 | WYM-N-04 | `ochronaLogowania` | po 5 nieudanych logowaniach blokada na 15 min | ZAG-05 | @Zaimplementowane | `api.auth` |
| 12 | WYM-N-05 | `czasZyciaSesji` | sesja wygasa po 12 h | ZAG-05 | @Zaimplementowane | `api.auth` |
| 13 | WYM-N-07 | `skalowalneWorkery` | wiele workerów bez pobrania tego samego zadania (SKIP LOCKED) | ZAG-09 | @Zaimplementowane | `worker.queue` |
| 14 | WYM-N-15 | `dostepnoscInterfejsu` | interfejs dostępny według WCAG (poziom do uzupełnienia) | ZAG-03 | @Propozycja | — |

Obszar `Eksploatacja` (w modelu, bez widoku; w pracy wystarczy wymienić):

| ID | Nazwa | Co wymaga | Potrzeby | Status | Spełnia |
|---|---|---|---|---|---|
| WYM-N-11 | `dostepnosc` | dostępność 0,99 w okresie zbierania danych | ZAG-09 | bez znacznika | — |
| WYM-N-19 | `kopieZapasoweBazy` | codzienna kopia bazy, przechowywana 7 dni | ZAG-06, ZAG-09 | @Zaimplementowane | `hosting` |
| WYM-N-18 | `kontrolaZdrowiaUslug` | kontrola zdrowia każdego kontenera, test dymny po wdrożeniu | ZAG-09 | @Zaimplementowane | `hosting` |

## 5. Przypadki użycia (od najważniejszych)

| Poz. | Przypadek użycia | Aktor | Cel | Doprecyzowuje |
|---|---|---|---|---|
| 1 | `OdpowiedzNaWiniete` | ekspert | zgłosić komplet odpowiedzi z cytatami (include: `CytujFragmenty`, `ZapiszSzkic`, `ZglosOdpowiedzi`) | F-05, F-06 |
| 2 | `RozstrzygnijRecenzje` | inżynier wiedzy | zatwierdzić, odesłać do poprawy albo odrzucić każdą odpowiedź (include: `ZasilenieBazyWiedzy`) | F-17, N-16 |
| 3 | `ZasilenieBazyWiedzy` | LokalnyLlm | pociąć zatwierdzone odpowiedzi na jednostki, osadzić i zapisać w bazie wiedzy | F-18, F-19 |
| 4 | `SprawdzKorekte` | ekspert | sprawdzić tekst po korekcie i powiązania z cytatami, oddać do recenzji | F-15 |
| 5 | `KorektaAutomatyczna` | LokalnyLlm | poprawić pisownię, zredagować, powiązać zdania z cytatami | F-14, N-02, N-17 |
| 6 | `RecenzujOdpowiedzi` | recenzent | przeczytać i przedyskutować odpowiedzi kolegi (include: `SkomentujOdpowiedz`, `ZaglosujNaOdpowiedz`) | F-16 |
| 7 | `PrzygotujWiniete` | inżynier wiedzy | napisać winietę, opublikować albo wycofać; nowy tekst przez kopię | F-03, N-21 |
| 8 | `ZaprosIPrzydzielEksperta` | inżynier wiedzy | zaprosić eksperta i przydzielić mu opublikowaną winietę | F-02, F-04 |
| 9 | `ZglosOdpowiedzi` | ekspert | zgłosić komplet odpowiedzi (include: `KorektaAutomatyczna`) | F-09, F-11, N-06, N-16 |
| 10 | `CytujFragmenty` | ekspert | zaznaczyć fragment winiety i nadać mu kierunek | F-07, F-08 |
| 11 | `ZarzadzajBazaWiedzy` | inżynier wiedzy | przeszukać jednostki (także zastąpione i usunięte), usunąć jednostkę albo wiedzę eksperta | F-23, F-24 |
| 12 | `PonowNieudaneZadanie` | inżynier wiedzy | ponowić nieudaną korektę, przetwarzanie lub ingestię | F-21, N-16 |
| 13 | `SkomentujOdpowiedz` | recenzent | skomentować odpowiedź (support / challenge / question) | F-17 |
| 14 | `ZaglosujNaOdpowiedz` | recenzent | zagłosować za albo przeciw odpowiedzi | F-17 |
| 15 | `ZapiszSzkic` | ekspert | autozapis szkicu z kontrolą wersji | F-10 |
| 16 | `ZalogujSie` | ekspert, inżynier wiedzy | zalogować się i pracować w swojej roli | F-01, N-04, N-05 |
| 17 | `PrzyjmijZaproszenie` | ekspert | założyć konto z zaproszenia | F-02 |
| 19 | `ZaktualizujWiedze` | inżynier wiedzy | otworzyć rewizję odpowiedzi w bazie wiedzy (include: `RozstrzygnijRecenzje`) | F-20 |
| 18 | `UsunDaneEksperta` (@Planowane) | inżynier wiedzy | na żądanie eksperta usunąć jednostkę, zgłoszenie albo całą jego wiedzę | N-10 |

Wymagania przekrojowe bez przypadku użycia (spełnia je struktura): F-12, F-13, F-22, F-25, N-01, N-03,
N-07, N-12, N-13, N-15 i obszar Eksploatacja.

## 6. Co zawrzeć w pracy

### Rysunki i tabele

| Rozdział (wg układu pracy) | Widok | Diagram |
|---|---|---|
| 4.1 Wymagania funkcjonalne | tabela z `docs/sysml/tabela-wymagan.md` | tabela |
| 4.2 Wymagania niefunkcjonalne | tabela z `docs/sysml/tabela-wymagan.md` | tabela |
| 5.2 Przypadki użycia | `przypadkiUzyciaEksperta`, `przypadkiUzyciaInzynieraWiedzy` (albo jeden `przypadkiUzycia`) | uc |
| 6.1 Proces elicytacji | `procesElicytacji` | act |
| 7.1 Dekompozycja systemu | `strukturaSystemu` | bdd |
| 7.2 Moduły API | `strukturaApi` | bdd |
| 7.3 Worker | `strukturaWorkera` | bdd |
| 7.4 Model danych | `modelDanych` | bdd |
| 7.5 Wnętrze systemu | `wnetrzeSystemu` (opcjonalnie `wnetrzeWorkera`) | ibd |
| 8.1 Cykl życia przydziału | `stanyPrzydzialu` | stm |

Zamiast diagramu `satisfy`: macierz Traceability (SysML: Edit Model → Traceability) albo tabele
z rozdziałów 3–5 tego pliku. Kontekst kliniki, interesariuszy i sesję elicytacji opisać tekstem.

### Najważniejsze tematy

1. **Granica systemu.** System tylko zapisuje do bazy wiedzy, RAG kliniki tylko z niej czyta
   (expert-knowledge-rag, READ ONLY). Wystarczy akapit i ewentualnie prosty rysunek poglądowy.
2. **Interesariusz a aktor.** Pacjent i klinicysta są interesariuszami, ale nie aktorami; lokalny LLM jest
   aktorem drugorzędnym.
3. **Jeden punkt przejść stanów.** `transition()` w jednej transakcji zmienia stan, zapisuje zdarzenie
   audytowe i kolejkuje zadanie (`JOB_ON_ENTRY`). Na tym opiera się sprzężenie maszyny przydziału
   z kolejką zadań (`ZakolejkujZadanie`, `ZglosWynikZadania`).
4. **Praca asynchroniczna na zawodnej maszynie z modelami.** Kolejka w Postgresie, SKIP LOCKED,
   dzierżawa, ograniczone ponawianie, bramka mocy (N-16, N-17). To najmocniejsza część inżynierska.
5. **Wierność wiedzy.** Cytaty zgodne z winietą, korekta zatwierdzana przez autora, decyzja per pytanie,
   jednostki `fragment` i `case`.
6. **Prywatność.** Lokalne modele, pseudonimy, anonimowa winieta, RODO. Uczciwie zaznaczyć, co jest
   @Propozycja (N-01, N-21, N-15) i @Planowane (N-10).
7. **Weryfikacja.** Co jest @Zaimplementowane, a co nie; N-13 weryfikuje ewaluacja RAG (wyniki
   z `notes/final-evaluation.md`); N-12 nie ma progu, bo nie ma testów wydajności.
