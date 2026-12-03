# Tabela wymagań

Wygenerowane z `src/model/02_Wymagania.sysml` przez `./tabela_wymagan.py`; nie edytować ręcznie.
Potrzeby: `frame` do potrzeb ZAG-xx z `01_Interesariusze.sysml`. Status: metadane modelu
(`@Zaimplementowane`, `@Planowane`; — = bez znacznika).

## Wymagania funkcjonalne (25)

| ID | Obszar | Nazwa | Wymaganie | Potrzeby | Status |
|---|---|---|---|---|---|
| WYM-F-01 | Dostęp | `dostepWgRol` | System rozróżnia role admin i expert; każde wywołanie API sprawdza uprawnienia roli. | ZAG-05, ZAG-04 | zaimplementowane |
| WYM-F-02 | Dostęp | `kontaTylkoZZaproszen` | Konto eksperta powstaje tylko z zaproszenia inżyniera wiedzy (ważnego 7 dni, INVITE_TTL). | ZAG-04 | zaimplementowane |
| WYM-F-03 | Winiety | `statusyWiniet` | Winieta ma status draft -> published -> retired. Opublikowanej nie edytuje się; zmiana tekstu to nowa winieta. Kod nadaje system, kolejno (V001, V002...). | ZAG-06 | zaimplementowane |
| WYM-F-04 | Winiety | `przydzialTylkoOpublikowanych` | Przydzielić można tylko winietę opublikowaną; jedna winieta - wielu ekspertów, ekspert ma najwyżej jeden niezanulowany przydział do winiety. | ZAG-06 | zaimplementowane |
| WYM-F-05 | Winiety | `ukrytyProjektWiniety` | Pole `design` (zaplanowane wskazówki, notatki punktacji) nigdy nie trafia do ekspertów ani recenzentów. | ZAG-02 | zaimplementowane |
| WYM-F-06 | Odpowiadanie | `wszystkiePytaniaWidoczne` | Ekspert widzi od razu wszystkie pytania Q1-Q6. | ZAG-03 | zaimplementowane |
| WYM-F-07 | Odpowiadanie | `cytatyZgodneZWinieta` | Cytaty (chipy) są numerowane od 1 bez przerw, ich zakres odpowiada dokładnie tekstowi winiety, a każdy chip [n] w odpowiedzi wskazuje istniejący cytat. | ZAG-01 | zaimplementowane |
| WYM-F-08 | Odpowiadanie | `kierunekCytatu` | Przy zgłoszeniu każdy cytat ma kierunek: toward / away / neutral / unclear. | ZAG-01 | zaimplementowane |
| WYM-F-09 | Odpowiadanie | `kompletneZgloszenie` | Zgłoszenie wymaga odpowiedzi na każde zadane pytanie otwarte (długość nie jest sprawdzana). Q4: hipoteza robocza, przesunięcie -2..+2, kierunek przy przesunięciu > 0, uzasadnienie przy przesunięciu != 0. Q6: ocena 1-5 albo "za mało informacji". | ZAG-03 | zaimplementowane |
| WYM-F-10 | Odpowiadanie | `autozapisSzkicu` | Szkic zapisuje się z numerem wersji; nieaktualna karta dostaje draft_conflict zamiast nadpisać tekst. | ZAG-03 | zaimplementowane |
| WYM-F-11 | Odpowiadanie | `niezmienneZgloszenie` | Zgłoszenie (Submission) jest niezmienne (wyzwalacz w bazie) i zawiera skrót winiety oraz pseudonim eksperta. | ZAG-06 | zaimplementowane |
| WYM-F-12 | Przepływ pracy | `jedenPunktPrzejsc` | Stan przydziału zmienia wyłącznie transition(): w jednej transakcji zmienia stan, zapisuje zdarzenie audytowe i kolejkuje zadanie nowego stanu (JOB_ON_ENTRY). | ZAG-06 | zaimplementowane |
| WYM-F-13 | Przepływ pracy | `dozwoloneAkcje` | Każdy widok przydziału zawiera allowed_actions - frontend nie powiela reguł przepływu. | ZAG-03 | zaimplementowane |
| WYM-F-21 | Przepływ pracy | `ponawianieNieudanychZadan` | Inżynier wiedzy ponawia nieudaną korektę, przetwarzanie lub ingestię (retry). | ZAG-09 | zaimplementowane |
| WYM-F-22 | Przepływ pracy | `sladAudytowy` | Każde przejście stanu zapisuje zdarzenie audytowe (kto, co, z jakiego stanu do jakiego). | ZAG-06 | zaimplementowane |
| WYM-F-14 | Korekta i recenzja | `automatycznaKorekta` | Po zgłoszeniu system poprawia pisownię (LanguageTool), proponuje redakcję (LLM), odrzuca zdania-śmieci i wiąże zdania odpowiedzi z cytatami. | ZAG-03 | zaimplementowane |
| WYM-F-15 | Korekta i recenzja | `autorSprawdzaKorekte` | Autor sprawdza i może poprawić wynik korekty i powiązania przed oddaniem do recenzji. | ZAG-01 | zaimplementowane |
| WYM-F-16 | Korekta i recenzja | `otwartaRecenzja` | Odpowiedzi w recenzji może czytać każdy aktywny ekspert poza autorem i osobami, które same mają jeszcze odpowiedzieć na tę winietę. Otwarcie recenzji jest rejestrowane i wyklucza recenzenta z przydziału tej winiety. | ZAG-02 | zaimplementowane |
| WYM-F-17 | Korekta i recenzja | `administratorDecyduje` | Recenzenci komentują i głosują, ale tylko inżynier wiedzy (admin) decyduje, per pytanie: approve, reject albo request_changes - wtedy zaczyna się nowa runda. | ZAG-04 | zaimplementowane |
| WYM-F-18 | Baza wiedzy | `budowaJednostek` | Zatwierdzone odpowiedzi są cięte na jednostki wiedzy (`fragment` przy cytacie, `case` - cały przypadek). | ZAG-01 | zaimplementowane |
| WYM-F-19 | Baza wiedzy | `ingestiaJednostek` | Jednostki są osadzane (bge-m3 + BM25) i zapisywane w bazie wiedzy (schemat chips). | ZAG-06 | zaimplementowane |
| WYM-F-20 | Baza wiedzy | `aktualizacjaWiedzy` | Inżynier wiedzy otwiera rewizję odpowiedzi przydziału, który jest w bazie wiedzy. Do ingestii nowej rundy wyszukiwanie zwraca poprzednią; po ingestii nowa zastępuje ją w jednej transakcji, a poprzednia zostaje jako historia (superseded, superseded_by). Odrzucenie rewizji zostawia w bazie poprzednią rundę. | ZAG-04, ZAG-06, ZAG-01 | zaimplementowane |
| WYM-F-23 | Baza wiedzy | `wyszukiwanieWiedzy` | Podgląd bazy wiedzy dla inżyniera wiedzy: wyszukiwanie jednostek tymi samymi retrieverami co RAG kliniki (pytanie albo tekst pacjenta), k = 1..20. | ZAG-04 | zaimplementowane |
| WYM-F-24 | Baza wiedzy | `usuwanieWiedzy` | Inżynier wiedzy usuwa jednostkę albo całą wiedzę eksperta; indeks BM25 jest przeliczany (zadanie refit). | ZAG-04 | zaimplementowane |
| WYM-F-25 | Baza wiedzy | `udostepnienieBazyWiedzy` | Baza wiedzy (schemat chips) jest dostępna dla zewnętrznego RAG przez bibliotekę expert-knowledge-rag (retrievery LangChain), tylko do odczytu: każde wywołanie działa w transakcji READ ONLY. Zapisuje do niej tylko system elicytacji. | ZAG-08 | zaimplementowane |

## Wymagania niefunkcjonalne (15)

| ID | Obszar | Nazwa | Wymaganie | Potrzeby | Status |
|---|---|---|---|---|---|
| WYM-N-01 | Bezpieczeństwo i prywatność | `modeleLokalne` | Modele językowe działają lokalnie (Ollama na komputerze właściciela, osiągalnym z serwera tylko przez sieć Tailscale); odpowiedzi ekspertów i tekst winiet nie trafiają do zewnętrznych usług AI. | ZAG-05, ZAG-07 | zaimplementowane |
| WYM-N-04 | Bezpieczeństwo i prywatność | `ochronaLogowania` | Po 5 nieudanych logowaniach konto jest blokowane na 15 min (MAX_FAILED_LOGINS, LOCKOUT); ta sama odpowiedź dla każdego błędu logowania. | ZAG-05 | zaimplementowane |
| WYM-N-05 | Bezpieczeństwo i prywatność | `czasZyciaSesji` | Sesja wygasa po 12 h (SESSION_TTL_HOURS). | ZAG-05 | zaimplementowane |
| WYM-N-06 | Bezpieczeństwo i prywatność | `pseudonimizacja` | Zgłoszenia i baza wiedzy identyfikują eksperta pseudonimem, nie nazwiskiem. | ZAG-05 | zaimplementowane |
| WYM-N-10 | Bezpieczeństwo i prywatność | `usuwanieDanychRodo` | Usunięcie danych na dwóch poziomach: jedna jednostka; całe zgłoszenie lub ekspert z odpowiedziami. Ekspert z odpowiedziami: polecenie operatora `erase-expert`; konto zostaje jako pseudonim bez danych osobowych (ślad audytu). Jedna jednostka i jedno zgłoszenie: dziś tylko wycofanie z indeksu, tekst zostaje w tabelach `app`. | ZAG-05 | planowane |
| WYM-N-21 | Bezpieczeństwo i prywatność | `anonimowaWinieta` | Tekst winiety (wypowiedzi pacjenta) nie zawiera danych pozwalających zidentyfikować pacjenta. Obowiązek inżyniera wiedzy przy pisaniu winiety; kod tego nie sprawdza. | ZAG-07 | — |
| WYM-N-02 | Modele językowe | `budzetKontekstu` | Każde wywołanie LLM mieści się w oknie kontekstu małego modelu (num_ctx). | ZAG-01 | zaimplementowane |
| WYM-N-16 | Modele językowe | `gotowoscMocyPrzedZadaniem` | Gdy komputer z modelami nie jest gotowy, żądanie osoby, które zakolejkowałoby zadanie wymagające modeli, dostaje 503 compute_unavailable (z listą braków), zanim cokolwiek się zmieni: przydział zostaje w swoim stanie, zadanie nie powstaje. API nie czeka na sieć pod blokadą wiersza - czyta ostatnią sondę. | ZAG-03 | zaimplementowane |
| WYM-N-17 | Modele językowe | `zadaniaCzekajaNaMoc` | Worker nie pobiera zadania, którego maszyna nie działa; błąd zadania przy niedziałającej maszynie nie zużywa próby. Korekta nie pomija wtedy LanguageTool ani modelu redakcji - autor nie dostaje niesprawdzonej odpowiedzi. | ZAG-01 | zaimplementowane |
| WYM-N-22 | Modele językowe | `jezykAngielski` | System działa w języku angielskim: interfejs, winiety i pytania, odpowiedzi ekspertów, prompty modeli, korekta (LanguageTool en-US) i baza wiedzy (stemmer i stopwords angielskie w BM25). Powód: w heurystycznej ocenie autora małe modele wielojęzyczne (Qwen) dawały na winietach trafniejsze wyniki po angielsku niż sprawdzone modele polskie Bielik i PLLuM. Porównania PL/EN na danych systemu nie wykonano. | ZAG-01 | zaimplementowane |
| WYM-N-03 | Niezawodność | `ograniczonePonawianieZadan` | Zadanie ma najwyżej 3 próby (MAX_ATTEMPTS); dzierżawa 5 min (LEASE) odnawiana w trakcie pracy, więc zadanie po awarii workera jest przejmowane po jednej dzierżawie. | ZAG-09 | zaimplementowane |
| WYM-N-07 | Niezawodność | `skalowalneWorkery` | Wiele workerów może działać równolegle bez pobrania tego samego zadania (FOR UPDATE SKIP LOCKED). | ZAG-09 | zaimplementowane |
| WYM-N-12 | Jakość użytkowa | `szybkoscDzialania` | Żądanie osoby nie czeka na modele językowe: korekta, przetwarzanie i ingestia są zadaniami w tle (JOB_ON_ENTRY, worker), a API od razu zwraca nowy stan przydziału. Wyjątek: wyszukiwanie w podglądzie bazy wiedzy osadza zapytanie (bge-m3) w trakcie żądania. Bez progu czasu odpowiedzi: system nie ma testów wydajności. | ZAG-03 | zaimplementowane |
| WYM-N-13 | Jakość użytkowa | `jakoscWyszukiwania` | Jakość wyszukiwania jednostek na zamrożonym zbiorze ewaluacyjnym, progi jak w teście regresji (tests/integration/test_retrieval_regression.py): retriever hybrydowy (bge-m3 + BM25), pytanie eksperta jako zapytanie, k = 4. Dodatkowo żadna główna metryka nie spada o więcej niż tolerancjaRegresji poniżej zapisanej linii bazowej. | ZAG-08 | — |
| WYM-N-15 | Jakość użytkowa | `dostepnoscInterfejsu` | Interfejs dostępny według WCAG. | ZAG-03 | — |

## Wymagania eksploatacyjne (poza widokami modelu) (3)

| ID | Obszar | Nazwa | Wymaganie | Potrzeby | Status |
|---|---|---|---|---|---|
| WYM-N-11 | Eksploatacja | `dostepnosc` | Dostępność usługi w okresie zbierania danych. Zależy od dwóch maszyn: VM (aplikacja) i komputera właściciela (modele) - bez niego zgłoszenia i decyzje czekają (WYM-N-16). | ZAG-09 | — |
| WYM-N-18 | Eksploatacja | `kontrolaZdrowiaUslug` | Każdy długo działający kontener ma kontrolę zdrowia (API /api/v1/health, worker - plik życia nie starszy niż 60 s, frontend /healthz, Postgres pg_isready); wdrożenie czeka, aż API, worker i frontend będą zdrowe, a potem robi test dymny. | ZAG-09 | zaimplementowane |
| WYM-N-19 | Eksploatacja | `kopieZapasoweBazy` | Codzienna kopia bazy (pg_dump), przechowywana 7 dni; także po starcie wyłączonej na noc VM. | ZAG-06, ZAG-09 | zaimplementowane |
