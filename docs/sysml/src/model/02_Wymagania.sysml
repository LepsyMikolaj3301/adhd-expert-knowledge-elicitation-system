package WymaganiaElicytacji {
    doc /*
     * Wymagania (diagram wymagań).
     * Identyfikatory: WYM-F-xx funkcjonalne, WYM-N-xx niefunkcjonalne. Potrzeby ZAG-xx są
     * w 01_Interesariusze; `frame` wskazuje potrzebę, na którą wymaganie odpowiada.
     * Wymagania są pogrupowane w podpakiety obszarów (Funkcjonalne::Dostep, ...), a widoki-tabele
     * `wymaganiaFunkcjonalne` i `wymaganiaNiefunkcjonalne` wskazują je po obszarach (`::*`).
     * Tabelę do pracy generuje docs/sysml/tabela_wymagan.py.
     * Obszar Niefunkcjonalne::Eksploatacja (wdrożenie) jest w modelu, ale nie ma go w widokach.
     *   ZaleznosciWymagan - które wymaganie zakłada spełnienie którego (łańcuchy)
     *   RealizacjaWymagan - który przypadek użycia doprecyzowuje wymaganie (#refinement)
     *   Spelnianie        - który element struktury spełnia wymaganie (`satisfy`)
     * Wymagania wskazują elementy kontekstu i struktury, ale same nie są importowane przez inne
     * pakiety (zależność tylko w jedną stronę).
     * Numery WYM-N-08, WYM-N-09, WYM-N-14 i WYM-N-20 są wolne (usunięte wymagania);
     * numerów nie przesuwano.
     */

    private import ScalarValues::*;
    private import ISQ::DurationValue;
    private import SI::*;
    private import BibliotekaElicytacji::*;
    private import InteresariuszeElicytacji::Potrzeby::*;
    private import StrukturaElicytacji::Kontenery::SystemElicytacji;
    private import KontekstElicytacji::kontekstKliniki;

    // =================================================================== base definition
    requirement def WymaganieSystemowe {
        doc /* Wymaganie systemowe; podmiotem jest cały system. */
        subject system : SystemElicytacji;
    }

    // =================================================================== functional
    package Funkcjonalne {
        package Dostep {
            doc /* Dostęp: role, zaproszenia. */

            requirement <'WYM-F-01'> dostepWgRol : WymaganieSystemowe {
                doc /* System rozróżnia role admin i expert; każde wywołanie API sprawdza uprawnienia roli. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/auth/dependencies.py"; }
                frame prywatnoscEksperta;
                frame kontrolaNadBazaWiedzy;
            }

            requirement <'WYM-F-02'> kontaTylkoZZaproszen : WymaganieSystemowe {
                doc /* Konto eksperta powstaje tylko z zaproszenia inżyniera wiedzy (ważnego 7 dni, INVITE_TTL). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/auth/service.py"; }
                frame kontrolaNadBazaWiedzy;
                attribute waznoscZaproszenia : DurationValue = 7 [d];
                require constraint { system.api.auth.INVITE_TTL == waznoscZaproszenia }
            }
        }

        package Winiety {
            doc /* Winiety i ich przydział. */

            requirement <'WYM-F-03'> statusyWiniet : WymaganieSystemowe {
                doc /*
                 * Winieta ma status draft -> published -> retired. Opublikowanej nie edytuje się;
                 * zmiana tekstu to nowa winieta. Kod nadaje system, kolejno (V001, V002...).
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/vignettes/models.py"; }
                frame sladowalnosc;
            }

            requirement <'WYM-F-04'> przydzialTylkoOpublikowanych : WymaganieSystemowe {
                doc /*
                 * Przydzielić można tylko winietę opublikowaną; jedna winieta - wielu ekspertów,
                 * ekspert ma najwyżej jeden niezanulowany przydział do winiety.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/service.py"; }
                frame sladowalnosc;
            }

            requirement <'WYM-F-05'> ukrytyProjektWiniety : WymaganieSystemowe {
                doc /* Pole `design` (zaplanowane wskazówki, notatki punktacji) nigdy nie trafia do ekspertów ani recenzentów. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/schemas.py"; }
                frame odpowiedziBezWplywu;
            }
        }

        package Odpowiadanie {
            doc /* Odpowiadanie eksperta na winietę: pytania, cytaty, szkic, zgłoszenie. */

            requirement <'WYM-F-06'> wszystkiePytaniaWidoczne : WymaganieSystemowe {
                doc /* Ekspert widzi od razu wszystkie pytania Q1-Q6. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/service.py"; }
                frame malyNakladEksperta;
            }

            requirement <'WYM-F-07'> cytatyZgodneZWinieta : WymaganieSystemowe {
                doc /*
                 * Cytaty (chipy) są numerowane od 1 bez przerw, ich zakres odpowiada dokładnie tekstowi
                 * winiety, a każdy chip [n] w odpowiedzi wskazuje istniejący cytat.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/answers.py"; }
                frame wiernoscWiedzy;
            }

            requirement <'WYM-F-08'> kierunekCytatu : WymaganieSystemowe {
                doc /* Przy zgłoszeniu każdy cytat ma kierunek: toward / away / neutral / unclear. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/answers.py"; }
                frame wiernoscWiedzy;
            }

            requirement <'WYM-F-09'> kompletneZgloszenie : WymaganieSystemowe {
                doc /*
                 * Zgłoszenie wymaga odpowiedzi na każde zadane pytanie otwarte (długość nie jest
                 * sprawdzana). Q4: hipoteza robocza, przesunięcie -2..+2, kierunek przy przesunięciu > 0,
                 * uzasadnienie przy przesunięciu != 0. Q6: ocena 1-5 albo "za mało informacji".
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/answers.py"; }
                frame malyNakladEksperta;
            }

            requirement <'WYM-F-10'> autozapisSzkicu : WymaganieSystemowe {
                doc /* Szkic zapisuje się z numerem wersji; nieaktualna karta dostaje draft_conflict zamiast nadpisać tekst. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/service.py"; }
                frame malyNakladEksperta;
            }

            requirement <'WYM-F-11'> niezmienneZgloszenie : WymaganieSystemowe {
                doc /*
                 * Zgłoszenie (Submission) jest niezmienne (wyzwalacz w bazie) i zawiera skrót winiety
                 * oraz pseudonim eksperta.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/models.py"; }
                frame sladowalnosc;
            }
        }

        package PrzeplywPracy {
            doc /* Przepływ pracy przydziału: przejścia stanów, dozwolone akcje, ponawianie, audyt. */

            requirement <'WYM-F-12'> jedenPunktPrzejsc : WymaganieSystemowe {
                doc /*
                 * Stan przydziału zmienia wyłącznie transition(): w jednej transakcji zmienia stan,
                 * zapisuje zdarzenie audytowe i kolejkuje zadanie nowego stanu (JOB_ON_ENTRY).
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/state_machine.py"; }
                frame sladowalnosc;
            }

            requirement <'WYM-F-13'> dozwoloneAkcje : WymaganieSystemowe {
                doc /* Każdy widok przydziału zawiera allowed_actions - frontend nie powiela reguł przepływu. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/service.py"; }
                frame malyNakladEksperta;
            }

            requirement <'WYM-F-21'> ponawianieNieudanychZadan : WymaganieSystemowe {
                doc /* Inżynier wiedzy ponawia nieudaną korektę, przetwarzanie lub ingestię (retry). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/service.py"; }
                frame ciagloscPracy;
            }

            requirement <'WYM-F-22'> sladAudytowy : WymaganieSystemowe {
                doc /* Każde przejście stanu zapisuje zdarzenie audytowe (kto, co, z jakiego stanu do jakiego). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/audit/service.py"; }
                frame sladowalnosc;
            }
        }

        package KorektaIRecenzja {
            doc /* Korekta automatyczna, sprawdzenie korekty przez autora, recenzja i decyzja. */

            requirement <'WYM-F-14'> automatycznaKorekta : WymaganieSystemowe {
                doc /*
                 * Po zgłoszeniu system poprawia pisownię (LanguageTool), proponuje redakcję (LLM),
                 * odrzuca zdania-śmieci i wiąże zdania odpowiedzi z cytatami.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/proofread/pipeline.py"; }
                frame malyNakladEksperta;
            }

            requirement <'WYM-F-15'> autorSprawdzaKorekte : WymaganieSystemowe {
                doc /* Autor sprawdza i może poprawić wynik korekty i powiązania przed oddaniem do recenzji. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/proofread/service.py"; }
                frame wiernoscWiedzy;
            }

            requirement <'WYM-F-16'> otwartaRecenzja : WymaganieSystemowe {
                doc /*
                 * Odpowiedzi w recenzji może czytać każdy aktywny ekspert poza autorem i osobami, które
                 * same mają jeszcze odpowiedzieć na tę winietę. Otwarcie recenzji jest rejestrowane i
                 * wyklucza recenzenta z przydziału tej winiety.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/reviews/access.py"; }
                frame odpowiedziBezWplywu;
            }

            requirement <'WYM-F-17'> administratorDecyduje : WymaganieSystemowe {
                doc /*
                 * Recenzenci komentują i głosują, ale tylko inżynier wiedzy (admin) decyduje, per
                 * pytanie: approve, reject albo request_changes - wtedy zaczyna się nowa runda.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/reviews/service.py"; }
                frame kontrolaNadBazaWiedzy;
            }
        }

        package BazaWiedzy {
            doc /* Budowa i ingestia jednostek wiedzy, podgląd, usuwanie, udostępnienie RAG kliniki. */

            requirement <'WYM-F-18'> budowaJednostek : WymaganieSystemowe {
                doc /* Zatwierdzone odpowiedzi są cięte na jednostki wiedzy (`fragment` przy cytacie, `case` - cały przypadek). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/findings.py"; }
                frame wiernoscWiedzy;
            }

            requirement <'WYM-F-19'> ingestiaJednostek : WymaganieSystemowe {
                doc /* Jednostki są osadzane (bge-m3 + BM25) i zapisywane w bazie wiedzy (schemat chips). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/ingest.py"; }
                frame sladowalnosc;
            }

            requirement <'WYM-F-20'> aktualizacjaWiedzy : WymaganieSystemowe {
                doc /*
                 * Inżynier wiedzy otwiera rewizję odpowiedzi przydziału, który jest w bazie wiedzy.
                 * Do ingestii nowej rundy wyszukiwanie zwraca poprzednią; po ingestii nowa zastępuje
                 * ją w jednej transakcji, a poprzednia zostaje jako historia (superseded,
                 * superseded_by). Odrzucenie rewizji zostawia w bazie poprzednią rundę.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/revision.py"; }
                frame kontrolaNadBazaWiedzy;
                frame sladowalnosc;
                frame wiernoscWiedzy;
            }

            requirement <'WYM-F-23'> wyszukiwanieWiedzy : WymaganieSystemowe {
                doc /*
                 * Podgląd bazy wiedzy dla inżyniera wiedzy: wyszukiwanie jednostek tymi samymi
                 * retrieverami co RAG kliniki (pytanie albo tekst pacjenta), k = 1..20.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/router.py"; }
                frame kontrolaNadBazaWiedzy;
                attribute maksymalneK : Integer = 20;
            }

            requirement <'WYM-F-24'> usuwanieWiedzy : WymaganieSystemowe {
                doc /* Inżynier wiedzy usuwa jednostkę albo całą wiedzę eksperta; indeks BM25 jest przeliczany (zadanie refit). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/removal.py"; }
                frame kontrolaNadBazaWiedzy;
            }

            requirement <'WYM-F-25'> udostepnienieBazyWiedzy : WymaganieSystemowe {
                doc /*
                 * Baza wiedzy (schemat chips) jest dostępna dla zewnętrznego RAG przez bibliotekę
                 * expert-knowledge-rag (retrievery LangChain), tylko do odczytu: każde wywołanie działa
                 * w transakcji READ ONLY. Zapisuje do niej tylko system elicytacji.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "packages/expert-knowledge-rag/src/expert_knowledge_rag/store.py"; }
                frame wiedzaDlaRagKliniki;
            }
        }
    }

    // =================================================================== non-functional
    package Niefunkcjonalne {
        package BezpieczenstwoIPrywatnosc {
            doc /* Bezpieczeństwo i prywatność: modele lokalne, logowanie, sesja, pseudonimy, RODO, anonimowe winiety. */

            requirement <'WYM-N-01'> modeleLokalne : WymaganieSystemowe {
                doc /*
                 * Modele językowe działają lokalnie (Ollama na komputerze właściciela, osiągalnym z serwera
                 * tylko przez sieć Tailscale); odpowiedzi ekspertów i tekst winiet nie trafiają do
                 * zewnętrznych usług AI.
                 */
                @Zaimplementowane;
                frame prywatnoscEksperta;
                frame ochronaDanychPacjenta;
            }

            requirement <'WYM-N-04'> ochronaLogowania : WymaganieSystemowe {
                doc /*
                 * Po 5 nieudanych logowaniach konto jest blokowane na 15 min (MAX_FAILED_LOGINS,
                 * LOCKOUT); ta sama odpowiedź dla każdego błędu logowania.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/auth/service.py"; }
                frame prywatnoscEksperta;
                attribute maksymalnaLiczbaNieudanychLogowan : Integer = 5;
                attribute czasBlokady : DurationValue = 15 [min];
                require constraint { system.api.auth.MAX_FAILED_LOGINS <= maksymalnaLiczbaNieudanychLogowan }
                require constraint { system.api.auth.LOCKOUT >= czasBlokady }
            }

            requirement <'WYM-N-05'> czasZyciaSesji : WymaganieSystemowe {
                doc /* Sesja wygasa po 12 h (SESSION_TTL_HOURS). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/settings.py"; }
                frame prywatnoscEksperta;
                attribute waznoscSesji : DurationValue = 12 [h];
                require constraint { system.api.auth.session_ttl_hours <= waznoscSesji }
            }

            requirement <'WYM-N-06'> pseudonimizacja : WymaganieSystemowe {
                doc /* Zgłoszenia i baza wiedzy identyfikują eksperta pseudonimem, nie nazwiskiem. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/service.py"; }
                frame prywatnoscEksperta;
            }

            requirement <'WYM-N-10'> usuwanieDanychRodo : WymaganieSystemowe {
                doc /*
                 * Usunięcie danych na dwóch poziomach: jedna jednostka; całe zgłoszenie lub ekspert z
                 * odpowiedziami. Ekspert z odpowiedziami: polecenie operatora `erase-expert`; konto
                 * zostaje jako pseudonim bez danych osobowych (ślad audytu). Jedna jednostka i jedno
                 * zgłoszenie: dziś tylko wycofanie z indeksu, tekst zostaje w tabelach `app`.
                 */
                @Planowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/users/erasure.py"; }
                frame prywatnoscEksperta;
            }

            requirement <'WYM-N-21'> anonimowaWinieta : WymaganieSystemowe {
                doc /*
                 * Tekst winiety (wypowiedzi pacjenta) nie zawiera danych pozwalających zidentyfikować
                 * pacjenta. Obowiązek inżyniera wiedzy przy pisaniu winiety; kod tego nie sprawdza.
                 */
                frame ochronaDanychPacjenta;
            }
        }

        package ModeleJezykowe {
            doc /* Modele językowe na osobnej maszynie: okno kontekstu, gotowość mocy obliczeniowej. */

            requirement <'WYM-N-02'> budzetKontekstu : WymaganieSystemowe {
                doc /* Każde wywołanie LLM mieści się w oknie kontekstu małego modelu (num_ctx). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/classifier.py"; }
                frame wiernoscWiedzy;
                attribute rozmiarKontekstu : Integer = 8192;
            }

            requirement <'WYM-N-16'> gotowoscMocyPrzedZadaniem : WymaganieSystemowe {
                doc /*
                 * Gdy komputer z modelami nie jest gotowy, żądanie osoby, które zakolejkowałoby zadanie
                 * wymagające modeli, dostaje 503 compute_unavailable (z listą braków), zanim cokolwiek się
                 * zmieni: przydział zostaje w swoim stanie, zadanie nie powstaje. API nie czeka na sieć pod
                 * blokadą wiersza - czyta ostatnią sondę.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/compute.py"; }
                frame malyNakladEksperta;
                attribute limitCzasuSondy : DurationValue = 3 [s];
                attribute maksymalnyWiekSondy : DurationValue = 30 [s];
                require constraint { system.api.compute.TIMEOUT <= limitCzasuSondy }
                require constraint { system.api.compute.API_TRUSTS <= maksymalnyWiekSondy }
            }

            requirement <'WYM-N-17'> zadaniaCzekajaNaMoc : WymaganieSystemowe {
                doc /*
                 * Worker nie pobiera zadania, którego maszyna nie działa; błąd zadania przy niedziałającej
                 * maszynie nie zużywa próby. Korekta nie pomija wtedy LanguageTool ani modelu redakcji -
                 * autor nie dostaje niesprawdzonej odpowiedzi.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/worker.py"; }
                frame wiernoscWiedzy;
            }

            requirement <'WYM-N-22'> jezykAngielski : WymaganieSystemowe {
                doc /*
                 * System działa w języku angielskim: interfejs, winiety i pytania, odpowiedzi ekspertów,
                 * prompty modeli, korekta (LanguageTool en-US) i baza wiedzy (stemmer i stopwords
                 * angielskie w BM25). Powód: w heurystycznej ocenie autora małe modele wielojęzyczne
                 * (Qwen) dawały na winietach trafniejsze wyniki po angielsku niż sprawdzone modele
                 * polskie Bielik i PLLuM. Porównania PL/EN na danych systemu nie wykonano.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/settings.py"; }
                frame wiernoscWiedzy;
            }
        }

        package Niezawodnosc {
            doc /* Niezawodność: ograniczone ponawianie zadań, wiele workerów równolegle. */

            requirement <'WYM-N-03'> ograniczonePonawianieZadan : WymaganieSystemowe {
                doc /*
                 * Zadanie ma najwyżej 3 próby (MAX_ATTEMPTS); dzierżawa 5 min (LEASE) odnawiana
                 * w trakcie pracy, więc zadanie po awarii workera jest przejmowane po jednej dzierżawie.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/queue.py"; }
                frame ciagloscPracy;
                attribute maksymalnaLiczbaProb : Integer = 3;
                attribute dzierzawa : DurationValue = 5 [min];
                require constraint { system.worker.queue.MAX_ATTEMPTS <= maksymalnaLiczbaProb }
                require constraint { system.worker.queue.LEASE == dzierzawa }
            }

            requirement <'WYM-N-07'> skalowalneWorkery : WymaganieSystemowe {
                doc /* Wiele workerów może działać równolegle bez pobrania tego samego zadania (FOR UPDATE SKIP LOCKED). */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/queue.py"; }
                frame ciagloscPracy;
            }
        }

        package Eksploatacja {
            doc /*
             * Eksploatacja: dostępność, kontrola zdrowia kontenerów i kopie zapasowe. Dotyczą wdrożenia
             * (VM, docker compose), nie logiki systemu; są w modelu, ale poza widokami do pracy.
             */

            requirement <'WYM-N-11'> dostepnosc : WymaganieSystemowe {
                doc /*
                 * Dostępność usługi w okresie zbierania danych. Zależy od dwóch maszyn: VM (aplikacja)
                 * i komputera właściciela (modele) - bez niego zgłoszenia i decyzje czekają (WYM-N-16).
                 */
                frame ciagloscPracy;
                attribute docelowaDostepnosc : Real = 0.99;
            }

            requirement <'WYM-N-18'> kontrolaZdrowiaUslug : WymaganieSystemowe {
                doc /*
                 * Każdy długo działający kontener ma kontrolę zdrowia (API /api/v1/health, worker - plik
                 * życia nie starszy niż 60 s, frontend /healthz, Postgres pg_isready); wdrożenie czeka, aż
                 * API, worker i frontend będą zdrowe, a potem robi test dymny.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "infra/azure/docker-compose.yml"; }
                frame ciagloscPracy;
                attribute maksymalnyWiekPlikuZycia : DurationValue = 60 [s];
                attribute czasOczekiwaniaNaZdrowie : DurationValue = 180 [s];
            }

            requirement <'WYM-N-19'> kopieZapasoweBazy : WymaganieSystemowe {
                doc /* Codzienna kopia bazy (pg_dump), przechowywana 7 dni; także po starcie wyłączonej na noc VM. */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "infra/azure/backup.sh"; }
                frame sladowalnosc;
                frame ciagloscPracy;
                attribute przechowywanie : DurationValue = 7 [d];
            }
        }

        package JakoscUzytkowa {
            doc /* Jakość użytkowa: szybkość działania, jakość wyszukiwania, dostępność interfejsu. */

            requirement <'WYM-N-12'> szybkoscDzialania : WymaganieSystemowe {
                doc /*
                 * Żądanie osoby nie czeka na modele językowe: korekta, przetwarzanie i ingestia są
                 * zadaniami w tle (JOB_ON_ENTRY, worker), a API od razu zwraca nowy stan przydziału.
                 * Wyjątek: wyszukiwanie w podglądzie bazy wiedzy osadza zapytanie (bge-m3) w trakcie
                 * żądania. Bez progu czasu odpowiedzi: system nie ma testów wydajności.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/state_machine.py"; }
                frame malyNakladEksperta;
            }

            requirement <'WYM-N-13'> jakoscWyszukiwania : WymaganieSystemowe {
                doc /*
                 * Jakość wyszukiwania jednostek na zamrożonym zbiorze ewaluacyjnym, progi jak w teście
                 * regresji (tests/integration/test_retrieval_regression.py): retriever hybrydowy
                 * (bge-m3 + BM25), pytanie eksperta jako zapytanie, k = 4. Dodatkowo żadna główna
                 * metryka nie spada o więcej niż tolerancjaRegresji poniżej zapisanej linii bazowej.
                 */
                frame wiedzaDlaRagKliniki;
                attribute k : Integer = 4;
                attribute minimalnyHitAtK : Real = 0.8;
                attribute minimalnyMrr : Real = 0.5;
                attribute minimalnyNdcgAt10 : Real = 0.4;
                attribute tolerancjaRegresji : Real = 0.02;
            }

            requirement <'WYM-N-15'> dostepnoscInterfejsu : WymaganieSystemowe {
                doc /* Interfejs dostępny według WCAG. */
                frame malyNakladEksperta;
                attribute poziomWcag : String;   // do uzupełnienia, np. "2.1 AA"
            }
        }
    }

    private import Funkcjonalne::**;
    private import Niefunkcjonalne::**;

    // =================================================================== wymaganie -> wymaganie
    package ZaleznosciWymagan {
        doc /*
         * Łańcuchy zależności wymagań funkcjonalnych (diagramy wymagań). WYM_F_xx wskazuje (`::>`)
         * wymaganie WYM-F-xx z pakietu Funkcjonalne. `B :> A` znaczy: B zakłada A, nie da się spełnić
         * B bez spełnienia A (wymaganie to ograniczenie, więc spełnienie B pociąga spełnienie A).
         * Odpowiednik w SysML 1.x: «deriveReqt» od B do A. Podane są tylko zależności bezpośrednie.
         * Nazwy bez identyfikatora w `<...>`, bo wtyczka nie rysuje relacji do elementów,
         * które go mają. `#derivation connection` i `dependency` wtyczka nie rysuje wcale.
         */
        requirement lancuchFunkcjonalny : WymaganieSystemowe {
            doc /* Grupa wymagań funkcjonalnych z zależnościami. */

            ref requirement WYM_F_01 ::> dostepWgRol { doc /* Role admin i expert. */ }
            ref requirement WYM_F_02 ::> kontaTylkoZZaproszen :> WYM_F_01 { doc /* Konto eksperta tylko z zaproszenia. */ }
            ref requirement WYM_F_03 ::> statusyWiniet { doc /* Status winiety: draft, published, retired; kod nadaje system. */ }
            ref requirement WYM_F_04 ::> przydzialTylkoOpublikowanych :> WYM_F_03 :> WYM_F_02 { doc /* Przydział tylko opublikowanej winiety, raz na eksperta. */ }
            ref requirement WYM_F_05 ::> ukrytyProjektWiniety :> WYM_F_01 { doc /* Pole design niewidoczne dla ekspertów. */ }
            ref requirement WYM_F_06 ::> wszystkiePytaniaWidoczne :> WYM_F_04 { doc /* Wszystkie pytania widoczne od razu. */ }
            ref requirement WYM_F_07 ::> cytatyZgodneZWinieta :> WYM_F_04 { doc /* Cytaty zgodne z tekstem winiety. */ }
            ref requirement WYM_F_08 ::> kierunekCytatu :> WYM_F_07 { doc /* Każdy cytat ma kierunek. */ }
            ref requirement WYM_F_09 ::> kompletneZgloszenie :> WYM_F_10 :> WYM_F_08 { doc /* Odpowiedź na każde zadane pytanie. */ }
            ref requirement WYM_F_10 ::> autozapisSzkicu :> WYM_F_06 { doc /* Szkic z numerem wersji. */ }
            ref requirement WYM_F_11 ::> niezmienneZgloszenie :> WYM_F_09 { doc /* Zgłoszenie niezmienne. */ }
            ref requirement WYM_F_12 ::> jedenPunktPrzejsc { doc /* Stan zmienia tylko transition(). */ }
            ref requirement WYM_F_13 ::> dozwoloneAkcje :> WYM_F_12 :> WYM_F_01 { doc /* Widok przydziału z allowed_actions. */ }
            ref requirement WYM_F_14 ::> automatycznaKorekta :> WYM_F_11 :> WYM_F_12 { doc /* Korekta po zgłoszeniu. */ }
            ref requirement WYM_F_15 ::> autorSprawdzaKorekte :> WYM_F_14 { doc /* Autor sprawdza korektę. */ }
            ref requirement WYM_F_16 ::> otwartaRecenzja :> WYM_F_15 { doc /* Recenzja przez innych ekspertów. */ }
            ref requirement WYM_F_17 ::> administratorDecyduje :> WYM_F_16 :> WYM_F_01 { doc /* Decyzja inżyniera wiedzy per pytanie. */ }
            ref requirement WYM_F_18 ::> budowaJednostek :> WYM_F_17 { doc /* Zatwierdzone odpowiedzi na jednostki. */ }
            ref requirement WYM_F_19 ::> ingestiaJednostek :> WYM_F_18 { doc /* Osadzenie i zapis jednostek w chips. */ }
            ref requirement WYM_F_20 ::> aktualizacjaWiedzy :> WYM_F_19 :> WYM_F_17 { doc /* Rewizja wiedzy w bazie. */ }
            ref requirement WYM_F_21 ::> ponawianieNieudanychZadan :> WYM_F_12 { doc /* Ponowienie nieudanego zadania. */ }
            ref requirement WYM_F_22 ::> sladAudytowy :> WYM_F_12 { doc /* Zdarzenie audytowe przy każdym przejściu. */ }
            ref requirement WYM_F_23 ::> wyszukiwanieWiedzy :> WYM_F_19 { doc /* Podgląd i wyszukiwanie jednostek. */ }
            ref requirement WYM_F_24 ::> usuwanieWiedzy :> WYM_F_19 { doc /* Usuwanie jednostek, przeliczenie BM25. */ }
            ref requirement WYM_F_25 ::> udostepnienieBazyWiedzy :> WYM_F_19 { doc /* Odczyt bazy przez RAG kliniki (READ ONLY). */ }
        }
    }

    // =================================================================== przypadki użycia -> wymagania
    package RealizacjaWymagan {
        doc /*
         * Który przypadek użycia doprecyzowuje które wymaganie (#refinement: przypadek użycia
         * jest dokładniejszym opisem wymagania, jak «refine» w SysML 1.x). Wymagania przekrojowe
         * (WYM-F-12, WYM-F-13, WYM-F-22 i większość niefunkcjonalnych) nie mają tu powiązań:
         * spełniają je elementy struktury (Spelnianie).
         */
        private import ModelingMetadata::*;
        private import KontekstElicytacji::PrzypadkiUzycia::**;

        // konto
        #refinement dependency PrzyjmijZaproszenie to kontaTylkoZZaproszen;
        #refinement dependency ZalogujSie to dostepWgRol;
        #refinement dependency ZalogujSie to ochronaLogowania;
        #refinement dependency ZalogujSie to czasZyciaSesji;

        // ekspert
        #refinement dependency OdpowiedzNaWiniete to wszystkiePytaniaWidoczne;
        #refinement dependency OdpowiedzNaWiniete to ukrytyProjektWiniety;
        #refinement dependency CytujFragmenty to cytatyZgodneZWinieta;
        #refinement dependency CytujFragmenty to kierunekCytatu;
        #refinement dependency ZapiszSzkic to autozapisSzkicu;
        #refinement dependency ZglosOdpowiedzi to kompletneZgloszenie;
        #refinement dependency ZglosOdpowiedzi to niezmienneZgloszenie;
        #refinement dependency ZglosOdpowiedzi to pseudonimizacja;
        #refinement dependency ZglosOdpowiedzi to gotowoscMocyPrzedZadaniem;
        #refinement dependency KorektaAutomatyczna to automatycznaKorekta;
        #refinement dependency KorektaAutomatyczna to budzetKontekstu;
        #refinement dependency KorektaAutomatyczna to zadaniaCzekajaNaMoc;
        #refinement dependency SprawdzKorekte to autorSprawdzaKorekte;

        // recenzent
        #refinement dependency RecenzujOdpowiedzi to otwartaRecenzja;
        #refinement dependency SkomentujOdpowiedz to administratorDecyduje;
        #refinement dependency ZaglosujNaOdpowiedz to administratorDecyduje;

        // inżynier wiedzy
        #refinement dependency PrzygotujWiniete to statusyWiniet;
        #refinement dependency PrzygotujWiniete to anonimowaWinieta;
        #refinement dependency ZaprosIPrzydzielEksperta to kontaTylkoZZaproszen;
        #refinement dependency ZaprosIPrzydzielEksperta to przydzialTylkoOpublikowanych;
        #refinement dependency RozstrzygnijRecenzje to administratorDecyduje;
        #refinement dependency RozstrzygnijRecenzje to gotowoscMocyPrzedZadaniem;
        #refinement dependency ZasilenieBazyWiedzy to budowaJednostek;
        #refinement dependency ZasilenieBazyWiedzy to ingestiaJednostek;
        #refinement dependency PonowNieudaneZadanie to ponawianieNieudanychZadan;
        #refinement dependency PonowNieudaneZadanie to gotowoscMocyPrzedZadaniem;
        #refinement dependency ZarzadzajBazaWiedzy to wyszukiwanieWiedzy;
        #refinement dependency ZarzadzajBazaWiedzy to usuwanieWiedzy;
        #refinement dependency ZaktualizujWiedze to aktualizacjaWiedzy;
        #refinement dependency UsunDaneEksperta to usuwanieDanychRodo;
    }

    // =================================================================== satisfy
    package Spelnianie {
        doc /*
         * Który element struktury (08_Struktura, 03_Kontekst) spełnia wymaganie. Korzeniem ścieżek
         * jest kontekstKliniki; system elicytacji to kontekstKliniki.hosting.system.
         * Bez `satisfy`: WYM-N-11 (dostępność zależy od dwóch maszyn, nie od jednego elementu),
         * WYM-N-13 (weryfikuje ewaluacja, nie element struktury), WYM-N-15 (do uzupełnienia),
         * WYM-N-10 (planowane), WYM-N-21 (obowiązek inżyniera wiedzy, nie kodu), WYM-N-22 (język
         * dotyczy całego systemu: interfejsu, danych i modeli, nie jednego elementu).
         */

        // ---- API
        satisfy dostepWgRol by kontekstKliniki.hosting.system.api.auth;
        satisfy kontaTylkoZZaproszen by kontekstKliniki.hosting.system.api.auth;
        satisfy ochronaLogowania by kontekstKliniki.hosting.system.api.auth;
        satisfy czasZyciaSesji by kontekstKliniki.hosting.system.api.auth;
        satisfy statusyWiniet by kontekstKliniki.hosting.system.api.vignettes;
        satisfy przydzialTylkoOpublikowanych by kontekstKliniki.hosting.system.api.assignments;
        satisfy ukrytyProjektWiniety by kontekstKliniki.hosting.system.api.assignments;
        satisfy wszystkiePytaniaWidoczne by kontekstKliniki.hosting.system.api.assignments;
        satisfy cytatyZgodneZWinieta by kontekstKliniki.hosting.system.api.assignments;
        satisfy kierunekCytatu by kontekstKliniki.hosting.system.api.assignments;
        satisfy kompletneZgloszenie by kontekstKliniki.hosting.system.api.assignments;
        satisfy autozapisSzkicu by kontekstKliniki.hosting.system.api.assignments;
        satisfy dozwoloneAkcje by kontekstKliniki.hosting.system.api.assignments;
        satisfy ponawianieNieudanychZadan by kontekstKliniki.hosting.system.api.assignments;
        satisfy pseudonimizacja by kontekstKliniki.hosting.system.api.assignments;
        satisfy jedenPunktPrzejsc by kontekstKliniki.hosting.system.api.assignments.state_machine;
        satisfy sladAudytowy by kontekstKliniki.hosting.system.api.assignments.state_machine;
        satisfy szybkoscDzialania by kontekstKliniki.hosting.system.api.assignments.state_machine;   // JOB_ON_ENTRY: praca modeli w tle
        satisfy autorSprawdzaKorekte by kontekstKliniki.hosting.system.api.proofread;
        satisfy otwartaRecenzja by kontekstKliniki.hosting.system.api.reviews;
        satisfy administratorDecyduje by kontekstKliniki.hosting.system.api.reviews;
        satisfy wyszukiwanieWiedzy by kontekstKliniki.hosting.system.api.knowledge;
        satisfy usuwanieWiedzy by kontekstKliniki.hosting.system.api.knowledge;
        satisfy aktualizacjaWiedzy by kontekstKliniki.hosting.system.api.assignments;
        satisfy gotowoscMocyPrzedZadaniem by kontekstKliniki.hosting.system.api.compute;

        // ---- worker
        satisfy automatycznaKorekta by kontekstKliniki.hosting.system.worker.handlers.proofread;
        satisfy budzetKontekstu by kontekstKliniki.hosting.system.worker.handlers.proofread;
        satisfy budowaJednostek by kontekstKliniki.hosting.system.worker.handlers.process;
        satisfy ingestiaJednostek by kontekstKliniki.hosting.system.worker.handlers.ingest;
        satisfy aktualizacjaWiedzy by kontekstKliniki.hosting.system.worker.handlers.ingest;
        satisfy ograniczonePonawianieZadan by kontekstKliniki.hosting.system.worker.queue;
        satisfy skalowalneWorkery by kontekstKliniki.hosting.system.worker.queue;
        satisfy zadaniaCzekajaNaMoc by kontekstKliniki.hosting.system.worker.compute;

        // ---- baza danych, baza wiedzy, modele, hosting
        satisfy niezmienneZgloszenie by kontekstKliniki.hosting.system.db;
        satisfy udostepnienieBazyWiedzy by kontekstKliniki.hosting.bazaWiedzy;
        satisfy modeleLokalne by kontekstKliniki.lokalnyLlm;
        satisfy kontrolaZdrowiaUslug by kontekstKliniki.hosting;
        satisfy kopieZapasoweBazy by kontekstKliniki.hosting;
    }
}
