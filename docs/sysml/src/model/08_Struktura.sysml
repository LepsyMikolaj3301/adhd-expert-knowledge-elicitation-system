package StrukturaElicytacji {
    doc /*
     * Struktura systemu elicytacji (BDD + IBD): gdzie leży logika przepływu.
     *   - API (SerwerApi) wykonuje akcje osób; każda zmiana stanu przydziału idzie przez
     *     state_machine.transition(), który w jednej transakcji zapisuje stan, zdarzenie
     *     audytowe i zadanie nowego stanu (JOB_ON_ENTRY).
     *   - Kolejką zadań jest tabela `jobs` w bazie; worker pobiera z niej zadania (next_job),
     *     wykonuje je (handlers: proofread, process, ingest, refit) i sam woła transition()
     *     z aktorem `system`.
     *   - Etapy nie przekazują sobie danych w pamięci: wszystko idzie przez bazę (schemat app),
     *     a wynik końcowy do bazy wiedzy (schemat chips, KontekstElicytacji::BazaWiedzyEksperckiej).
     *   - Compute (bramka mocy) pilnuje, by nic nie czekało na wyłączony komputer z modelami.
     *
     * Nazwy bloków, części i atrybutów są jak w kodzie (backend/app/<moduł>), opisy po polsku.
     */

    private import ScalarValues::*;
    private import ISQ::DurationValue;
    private import SI::*;
    private import BibliotekaElicytacji::*;
    private import StanyElicytacji::*;
    private import StanyZadania::*;

    // =================================================================== ports
    package Porty {
        doc /*
         * Port opisuje stronę serwera (in = żądanie, out = odpowiedź); klient używa portu
         * sprzężonego (~), w którym kierunki są odwrócone. Te same komunikaty niesie diagram
         * sekwencji (05_Sekwencja).
         */

        // ---------------------------------------------------- komunikaty
        item def ZapytanieHttp {
            doc /* Żądanie przeglądarki do API (REST /api/v1, JSON, ciasteczko sesji). */
        }
        item def OdpowiedzHttp {
            doc /* Odpowiedź API; widok przydziału zawiera stan i allowed_actions. */
        }
        item def ZapytanieModelu {
            doc /* Wywołanie lokalnych modeli: LanguageTool /v2/check, Ollama /api/chat, /api/embed. */
        }
        item def OdpowiedzModelu {
            doc /* Wynik modelu: poprawki pisowni, tekst redakcji, klasyfikacja zdań albo wektory. */
        }
        item def InstrukcjaSql {
            doc /* Instrukcja SQL (zapis albo zapytanie). */
        }
        item def WierszeSql {
            doc /* Wiersze wyniku zapytania SQL. */
        }
        item def ZmianaStanu :> InstrukcjaSql {
            doc /* Przejście stanu przydziału: Assignment.state + AuditEvent w jednej transakcji. */
        }
        item def NoweZadanie :> InstrukcjaSql {
            doc /* Nowy wiersz tabeli jobs (JOB_ON_ENTRY albo enqueue_refit). */
        }
        item def PobraneZadanie :> WierszeSql {
            doc /* Zadanie pobrane z tabeli jobs (SKIP LOCKED, tylko rodzaje z ready_kinds()). */
        }
        item def WynikZadania :> InstrukcjaSql {
            doc /* Wyniki zadania: ProofreadRound, AnswerRevision, AnswerFindings, KnowledgeUnit. */
        }

        // ---------------------------------------------------- porty
        port def PortHttp {
            doc /* REST /api/v1, JSON, ciasteczko sesji. */
            in item zapytanie : ZapytanieHttp;
            out item odpowiedz : OdpowiedzHttp;
        }
        port def PortSql {
            doc /* PostgreSQL (asyncpg w aplikacji, psycopg w expert-knowledge-rag). */
            in item instrukcja : InstrukcjaSql;
            out item wiersze : WierszeSql;
        }
        port def PortOllama {
            doc /* Ollama: /api/chat (redakcja, klasyfikator), /api/embed (bge-m3), /api/tags (sonda). */
            in item zapytanie : ZapytanieModelu;
            out item odpowiedz : OdpowiedzModelu;
        }
        port def PortLanguageTool {
            doc /* LanguageTool: /v2/check (pisownia, gramatyka), /v2/languages (sonda). */
            in item zapytanie : ZapytanieModelu;
            out item odpowiedz : OdpowiedzModelu;
        }
    }

    private import Porty::*;
    private import Wspolne::*;
    private import ModulyApi::*;
    private import Zadania::*;

    // =================================================================== shared code (API + worker)
    package Wspolne {
        doc /* Kod wspólny API i workera: przejścia stanu przydziału i bramka mocy. */

        #ModulApi #ModulApiSesji #ModulWorkera part def StateMachine {
            doc /*
             * transition(): jedyne miejsce zmiany Assignment.state. Sprawdza regułę TRANSITIONS
             * (stan, akcja -> nowy stan, dozwoleni aktorzy); gdy osoba (nie system) wprowadza przydział
             * w stan zadania, najpierw require_compute(kind) - 503 compute_unavailable zostawia stan bez
             * zmian. Potem w jednej transakcji: nowy stan, AuditEvent (record_event) i Job nowego stanu
             * (JOB_ON_ENTRY). Wołający trzyma blokadę wiersza (lock_assignment) i zatwierdza transakcję.
             * Ten sam kod działa w API (akcje osób) i w workerze (akcje systemu).
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/state_machine.py"; }
            exhibit cyklZyciaPrzydzialu;
            port sql : ~PortSql;
        }

        #ModulApi #ModulApiSesji #ModulWorkera part def Compute {
            doc /*
             * Bramka mocy (REQUIRE_COMPUTE: produkcja true, dev i testy false). Sonda (probe): GET
             * /api/tags (Ollama) i GET /v2/languages (LanguageTool) równolegle. API: watch() sonduje
             * w tle; require_compute(kind) czyta ostatnią sondę i zwraca 503 compute_unavailable
             * z details.missing. Worker: ready_kinds() - pobiera tylko zadania, których maszyna działa;
             * is_down_for(kind) po błędzie zadania. FOLLOWED_BY: po process następuje ingest, więc
             * zatwierdzenie odpowiedzi sprawdza też model osadzeń.
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/compute.py"; }
            attribute REQUIRE_COMPUTE : Boolean;
            attribute TIMEOUT : DurationValue = 3 [s];
            attribute WATCH_EVERY : DurationValue = 10 [s];
            attribute API_TRUSTS : DurationValue = 30 [s];
            attribute WORKER_TRUSTS : DurationValue = 15 [s];
            port ollama : ~PortOllama;
            port languagetool : ~PortLanguageTool;
        }
    }

    // =================================================================== API modules
    package ModulyApi {
        doc /* Moduły backendu API (backend/app/<moduł>): router + service + models + schemas. */

        #ModulApi #ModulApiZarzadzania part def Auth {
            doc /* Logowanie, sesje (session_ttl_hours), zaproszenia, blokada konta; require_role w każdym routerze. */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/auth/service.py"; }
            port http : PortHttp;
            port sql : ~PortSql;
            attribute MAX_FAILED_LOGINS : Integer = 5;
            attribute LOCKOUT : DurationValue = 15 [min];
            attribute INVITE_TTL : DurationValue = 7 [d];
            attribute session_ttl_hours : DurationValue = 12 [h];   // settings.session_ttl_hours
        }

        #ModulApi #ModulApiZarzadzania part def Users {
            doc /* Eksperci i zaproszenia (inżynier wiedzy). */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/users"; }
            port http : PortHttp;
            port sql : ~PortSql;
        }

        #ModulApi #ModulApiZarzadzania part def Home {
            doc /* Strona startowa użytkownika: GET /me/home (zadania i aktywność), POST /me/activity/seen. */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/home"; }
            port http : PortHttp;
            port sql : ~PortSql;
        }

        #ModulApi #ModulApiZarzadzania part def Vignettes {
            doc /*
             * Winiety (draft -> published -> retired), kody nadawane kolejno z sekwencji, kopia jako
             * nowa winieta (duplicate); pytania Q1-Q6; pole design nie trafia do ekspertów.
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/vignettes"; }
            port http : PortHttp;
            port sql : ~PortSql;
        }

        #ModulApi #ModulApiSesji part def Assignments {
            doc /*
             * Przydziały, szkice (draft z numerem wersji), zgłoszenia (answers.py: check_draft,
             * clean_submission), widoki z allowed_actions, start, cancel, retry, revise i
             * discard-revision (rewizja wiedzy w bazie, knowledge/revision.py). Każda akcja przepływu
             * przechodzi przez state_machine.transition().
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments"; }
            port http : PortHttp;
            port sql : ~PortSql;
            #ModulApi #ModulApiSesji part state_machine : StateMachine;
            connect state_machine.sql to sql;
        }

        #ModulApi #ModulApiSesji part def Proofread {
            doc /*
             * Sprawdzenie korekty przez autora (stan proofread_check): GET/PUT .../proofread, relink()
             * bez modelu, flagi liczone od nowa, 409 proofread_conflict; submit-for-review wymaga
             * powiązania każdej linii. Sam potok korekty wykonuje worker (ProofreadJob).
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/proofread/service.py"; }
            port sql : ~PortSql;
        }

        #ModulApi #ModulApiSesji part def Reviews {
            doc /*
             * Otwarta recenzja: dostęp (access.py), review/open (ReviewParticipant), komentarze, głosy,
             * answer-decisions: request_changes -> nowa runda (proofread_check); approve -> approve_answers;
             * brak zatwierdzonych odpowiedzi -> reject_all_answers.
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/reviews"; }
            port http : PortHttp;
            port sql : ~PortSql;
        }

        #ModulApi #ModulApiZarzadzania part def Knowledge {
            doc /*
             * Podgląd bazy wiedzy dla inżyniera wiedzy: lista i wyszukiwanie jednostek (retrievery
             * expert-knowledge-rag, osadzenie zapytania bge-m3), usuwanie jednostki albo wiedzy
             * eksperta (removal.py) i zadanie refit.
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/router.py"; }
            port http : PortHttp;
            port sql : ~PortSql;
            port ollama : ~PortOllama;
            port chips : ~PortSql;
        }
    }

    // =================================================================== worker parts
    package Zadania {
        doc /* Kolejka zadań i zadania wykonywane przez workera (backend/app/jobs, potoki modułów). */

        #ModulWorkera part def JobQueue {
            doc /*
             * next_job(kinds): najstarsze zadanie queued albo running z wygasłą dzierżawą (padnięty
             * worker), tylko z gotowych rodzajów, FOR UPDATE SKIP LOCKED - wiele workerów nie pobierze
             * tego samego zadania. Indeks uq_jobs_active: najwyżej jedno żywe zadanie danego rodzaju
             * na przydział. last_error zapisuje tylko nazwę klasy wyjątku.
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/queue.py"; }
            attribute MAX_ATTEMPTS : Integer = 3;
            attribute LEASE : DurationValue = 5 [min];
            port sql : ~PortSql;
        }

        #ModulWorkera part def JobHandlers {
            doc /*
             * handlers.py: PREPARE[kind] - wolna część (modele), bez transakcji i blokady;
             * HANDLERS[kind] - zapis wyniku pod blokadą wiersza przydziału, w tej samej transakcji
             * co przejście stanu; CORPUS_HANDLERS - zadania bez przydziału (refit).
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/handlers.py"; }
            #ModulWorkera part proofread : ProofreadJob;
            #ModulWorkera part process : ProcessJob;
            #ModulWorkera part ingest : IngestJob;
            #ModulWorkera part refit : RefitJob;

            port sql : ~PortSql;
            port chips : ~PortSql;
            port ollama : ~PortOllama;
            port languagetool : ~PortLanguageTool;

            connect proofread.ollama to ollama;
            connect proofread.languagetool to languagetool;
            connect ingest.ollama to ollama;
            connect ingest.chips to chips;
            connect refit.chips to chips;
        }

        #ModulWorkera part def ProofreadJob {
            doc /*
             * Zadanie proofread (stan proofreading). PREPARE (bez transakcji i blokady): dla każdej
             * odpowiedzi śmieci -> LanguageTool -> redakcja LLM (Answer_enhance.v1, ENHANCE_MODEL;
             * pusty = wyłączona) -> LanguageTool ponownie -> jedno zdanie na linię; potem wiązanie
             * linii z cytatami: warstwa 1 chip [n], warstwa 2 cytowane słowa, warstwa 3 klasyfikator
             * LLM (Expert_sentence_targets.v1, num_ctx 8192); flagi findings.check().
             * HANDLERS (pod blokadą przydziału): ProofreadRound + AnswerRevision.
             * Bez REQUIRE_COMPUTE niedostępna usługa jest pomijana ("unavailable"); z REQUIRE_COMPUTE
             * zadanie kończy się błędem i czeka na komputer z modelami.
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/proofread/pipeline.py"; }
            port ollama : ~PortOllama;
            port languagetool : ~PortLanguageTool;
        }

        #ModulWorkera part def ProcessJob {
            doc /*
             * Zadanie process (stan processing), bez PREPARE i bez modeli: odpowiedzi zatwierdzone
             * w bieżącej rundzie, z liniami powiązanymi przez autora -> AnswerFindings ->
             * build_units(): jednostka `fragment` na każde podświetlenie ze zdaniami i jedna `case`
             * -> KnowledgeUnit (approved). Brak ustaleń lub jednostek -> błąd trwały (NoFindings, NoUnits).
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/handlers.py"; }
        }

        #ModulWorkera part def IngestJob {
            doc /*
             * Zadanie ingest (stan ingesting). PREPARE: ingest.load (odmowy: NoUnits,
             * UnitsNotEmbeddable, NoFindings) i osadzenie bge-m3 w jednym wywołaniu: I1 tekst jednostki,
             * I2 słowa pacjenta cytatów. HANDLERS (pod blokadą przydziału,
             * w transakcji przejścia): pg_advisory_xact_lock (jedna ingestia naraz), zastąpienie wierszy
             * sesji w chips, przeliczenie BM25 (refresh_sparse) dla całego schematu, jednostki -> ingested;
             * w rewizji jednostki poprzedniej rundy -> superseded (superseded_by).
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/ingest.py"; }
            port ollama : ~PortOllama;
            port chips : ~PortSql;
        }

        #ModulWorkera part def RefitJob {
            doc /* Zadanie refit (CORPUS_HANDLERS, bez przydziału): po usunięciu wiedzy przelicza BM25 całej bazy wiedzy. */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/handlers.py"; }
            port chips : ~PortSql;
        }
    }

    // =================================================================== containers + system of interest
    package Kontenery {
        doc /* Kontenery wdrożeniowe (frontend, API, worker, baza) i system jako całość (granica systemu). */

        #Kontener part def SystemElicytacji {
            doc /*
             * System elicytacji wiedzy eksperckiej (ADHD): sesje z winietami, korekta, recenzja
             * koleżeńska, budowa jednostek wiedzy i ich zapis do bazy wiedzy. Granica systemu = ten blok.
             */

            // porty brzegowe
            port web : PortHttp;                    // przeglądarki ekspertów i inżyniera wiedzy
            port wiedza : ~PortSql;                 // baza wiedzy (chips): zapis, usuwanie, podgląd
            port ollama : ~PortOllama;              // lokalne modele (Tailscale)
            port languagetool : ~PortLanguageTool;

            #Kontener part frontend : Frontend;
            #Kontener part api : SerwerApi;
            #Kontener part worker : Worker[1..*];             // bez workera żadne zadanie (korekta, ingestia) się nie wykona
            #Kontener part db : BazaDanychAplikacji;

            // ---------------------------------------------------- IBD: kontenery
            // przepływ = połączenie z tym, co nim płynie (kierunek żądania; odpowiedź wraca tą samą drogą)
            bind web = frontend.web;
            flow of ZapytanieHttp from frontend.klientApi.zapytanie to api.http.zapytanie;

            // ---------------------------------------------------- IBD: przepływ przez bazę
            // API i worker nie rozmawiają ze sobą bezpośrednio: każdy przepływ biegnie przez port sql bazy
            // (tabela jobs i tabele przepływu, schemat app).
            flow przejsciaApi of ZmianaStanu from api.sql.instrukcja to db.sql.instrukcja;        // akcje osób
            flow kolejkowanieApi of NoweZadanie from api.sql.instrukcja to db.sql.instrukcja;     // JOB_ON_ENTRY, enqueue_refit
            flow next_job of PobraneZadanie from db.sql.wiersze to worker.sql.wiersze;            // SKIP LOCKED
            flow zapisWynikow of WynikZadania from worker.sql.instrukcja to db.sql.instrukcja;    // pod blokadą przydziału
            flow przejsciaWorkera of ZmianaStanu from worker.sql.instrukcja to db.sql.instrukcja; // *_succeeded / *_failed
            flow kolejkowanieWorkera of NoweZadanie from worker.sql.instrukcja to db.sql.instrukcja; // processing_succeeded -> ingesting

            // ---------------------------------------------------- IBD: wyjścia poza system
            // delegacja do portów brzegowych: ten sam kierunek po obu stronach
            flow of InstrukcjaSql from api.chips.instrukcja to wiedza.instrukcja;           // podgląd, usuwanie
            flow of InstrukcjaSql from worker.chips.instrukcja to wiedza.instrukcja;        // ingest, refit
            flow of ZapytanieModelu from api.ollama.zapytanie to ollama.zapytanie;              // osadzenie zapytania, sonda
            flow of ZapytanieModelu from api.languagetool.zapytanie to languagetool.zapytanie;  // sonda
            flow of ZapytanieModelu from worker.ollama.zapytanie to ollama.zapytanie;
            flow of ZapytanieModelu from worker.languagetool.zapytanie to languagetool.zapytanie;
        }

        #Kontener part def Frontend {
            doc /*
             * Vue 3 SPA serwowana przez nginx; nginx przekazuje /api/ do API (ciasteczko first-party).
             * Reguł przepływu nie powiela: pokazuje akcje z allowed_actions; w stanach zadań odpytuje API.
             */
            @OdwolanieDoKodu { :>> sciezka = "frontend/src"; }
            port web : PortHttp;
            port klientApi : ~PortHttp;
        }

        #Kontener #ModulApi #ModulApiSesji #ModulApiZarzadzania part def SerwerApi {
            doc /* FastAPI (uvicorn), prefiks /api/v1, kontrola zdrowia /api/v1/health. Moduł = router + service + models + schemas. */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/main.py"; }

            port http : PortHttp;
            port sql : ~PortSql;
            port chips : ~PortSql;
            port ollama : ~PortOllama;
            port languagetool : ~PortLanguageTool;

            #ModulApi #ModulApiZarzadzania part auth : Auth;
            #ModulApi #ModulApiZarzadzania part users : Users;
            #ModulApi #ModulApiZarzadzania part vignettes : Vignettes;
            #ModulApi #ModulApiSesji part assignments : Assignments;
            #ModulApi #ModulApiSesji part proofread : Proofread;
            #ModulApi #ModulApiSesji part reviews : Reviews;
            #ModulApi #ModulApiZarzadzania part knowledge : Knowledge;
            #ModulApi #ModulApiZarzadzania part home : Home;
            #ModulApi #ModulApiSesji part compute : Compute;      // watch() startuje z aplikacją

            // REST /api/v1: main.py włącza routery siedmiu modułów (proofread nie ma własnego routera)
            connect http to auth.http;
            connect http to users.http;
            connect http to vignettes.http;
            connect http to assignments.http;
            connect http to reviews.http;
            connect http to knowledge.http;
            connect http to home.http;

            // schemat app: każdy moduł czyta i zapisuje przez jedno połączenie z bazą (port sql)
            connect auth.sql to sql;
            connect users.sql to sql;
            connect vignettes.sql to sql;
            connect assignments.sql to sql;
            connect proofread.sql to sql;
            connect reviews.sql to sql;
            connect knowledge.sql to sql;    // także enqueue_refit (tabela jobs)
            connect home.sql to sql;

            connect knowledge.ollama to ollama;
            connect knowledge.chips to chips;
            connect compute.ollama to ollama;
            connect compute.languagetool to languagetool;

            // wywołania między modułami (importy w service.py i router.py; najważniejsze)
            connection decyzjeRecenzji connect reviews to assignments;                 // transition()
            connection oddanieDoRecenzji connect proofread to assignments;         // transition()
            connection require_compute connect assignments to compute;                     // state_machine.py
            connection tekstWiniety connect assignments to vignettes;                      // get_vignette(): tekst winiety
            connection dostepRecenzenta connect assignments to reviews;                    // access.may_review(), has_opened()
            connection tekstPoKorekcie connect reviews to proofread;
            connection zadaniaRecenzenta connect home to reviews;
            connection issue_invite connect users to auth;
            connection kodWiniety connect knowledge to vignettes;                          // get_vignette()
            connection aktualizacjaWiedzy connect knowledge to assignments;                 // revision.py: transition(REVISE)
        }

        #Kontener #ModulWorkera part def Worker {
            doc /*
             * python -m app.jobs.worker; można uruchomić wiele instancji. main() woła run_once() w pętli
             * (POLL_SECONDS przerwy, gdy nie ma pracy). run_once: ready_kinds() -> next_job() (running,
             * attempts + 1, dzierżawa) -> PREPARE z odnawianiem dzierżawy (_heartbeat) -> lock_assignment
             * i sprawdzenie, że dzierżawa nadal jest tego workera -> HANDLERS -> done ->
             * transition(*_succeeded, system). Błędy: cyklZyciaZadania. _alive() dotyka ALIVE_FILE co
             * ALIVE_SECONDS (healthcheck kontenera).
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/worker.py"; }
            attribute POLL_SECONDS : Real = 2.0;
            attribute ALIVE_SECONDS : Real = 10.0;
            attribute ALIVE_FILE : String = "/tmp/worker-alive";

            port sql : ~PortSql;
            port chips : ~PortSql;
            port ollama : ~PortOllama;
            port languagetool : ~PortLanguageTool;

            #ModulWorkera part queue : JobQueue;
            #ModulWorkera part handlers : JobHandlers;
            #ModulWorkera part state_machine : StateMachine;   // ten sam kod co w API, aktor system
            #ModulWorkera part compute : Compute;

            exhibit cyklZyciaZadania;

            // schemat app: kolejka, zapis wyników i przejścia stanu przez port sql
            connect queue.sql to sql;
            connect handlers.sql to sql;
            connect state_machine.sql to sql;

            connect handlers.ollama to ollama;
            connect handlers.languagetool to languagetool;
            connect handlers.chips to chips;
            connect compute.ollama to ollama;
            connect compute.languagetool to languagetool;

            // jedna iteracja run_once()
            connection ready_kinds connect compute to queue;                 // tylko rodzaje z gotową maszyną
            connection wykonanieZadania connect queue to handlers;           // PREPARE, HANDLERS
            connection sukces connect handlers to state_machine;             // transition(SUCCESS_ACTION, system)
            connection porazka connect queue to state_machine;               // _fail(): transition(FAILURE_ACTION, system)
            connection is_down_for connect handlers to compute;              // błąd przy braku mocy nie zużywa próby
        }

        #Kontener part def BazaDanychAplikacji {
            doc /*
             * PostgreSQL 16 z pgvector, schemat app (migracje Alembic). Fizycznie ta sama instancja co
             * baza wiedzy (schemat chips), która jest osobnym elementem kontekstu.
             */
            @OdwolanieDoKodu { :>> sciezka = "backend/migrations/versions"; }
            port sql : PortSql;

            part jobs : TabelaJobs;
            part tabelePrzeplywu : TabelePrzeplywu;

            connect sql to jobs;
            connect sql to tabelePrzeplywu;
        }

        part def TabelaJobs {
            doc /* Tabela jobs: kolejka zadań (DaneElicytacji::Job). */
        }
        part def TabelePrzeplywu {
            doc /*
             * Stan i wyniki przepływu: assignments, answer_drafts, submissions, proofread_rounds,
             * answer_revisions, review_participants, answer_comments, answer_votes, answer_decisions,
             * answer_findings, knowledge_units, audit_events.
             */
        }
    }
}
