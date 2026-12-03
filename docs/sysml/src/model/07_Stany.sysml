package StanyElicytacji {
    doc /*
     * Maszyny stanów (State Transition View). Nazwy stanów i sygnałów są po polsku;
     * odpowiednik w kodzie (State::*, Action::*) jest w `doc` stanu i sygnału, tabela w README.
     *   cyklZyciaPrzydzialu - cykl życia przydziału, 1:1 z TRANSITIONS w
     *                         backend/app/assignments/state_machine.py (22 przejścia tNN_<sygnał>,
     *                         w kolejności z kodu; strażnik = aktor uprawniony do akcji)
     * Cykl życia zadania w kolejce: 07_StanyZadania. Maszyny są użyciami (`state`, nie `state def`),
     * bo tylko wtedy widok State wtyczki nie miesza przejść różnych maszyn. Stany końcowe nie mają
     * przejść wyjściowych (wtyczka rysowałaby `done` jako zwykły stan).
     * Sygnał przepływu niesie aktora (`'actor'`), strażnik sprawdza go jak check_transition().
     * Prefiks tNN_ w nazwach przejść odróżnia powtórzone akcje (anuluj z czterech stanów).
     * Obie maszyny łączą się w dwie strony: wejście przydziału w stan zadania tworzy Job
     * (ZakolejkujZadanie, JOB_ON_ENTRY), a koniec zadania wysyła do przydziału sygnał powodzenia albo
     * błędu (ZglosWynikZadania, SUCCESS_ACTION / FAILURE_ACTION w worker.py).
     */

    private import ScalarValues::*;
    private import BibliotekaElicytacji::*;
    private import DaneElicytacji::*;

    // =================================================================== signals
    package Sygnaly {
        doc /* Jeden sygnał na akcję przepływu; `'actor'` = kto ją wykonuje. */

        item def SygnalPrzeplywu {
            attribute 'actor' : Actor;
        }
        item def Rozpocznij :> SygnalPrzeplywu { doc /* Action::start */ }
        item def Anuluj :> SygnalPrzeplywu { doc /* Action::cancel */ }
        item def Zglos :> SygnalPrzeplywu { doc /* Action::submit */ }
        item def Skorygowano :> SygnalPrzeplywu { doc /* Action::proofread_succeeded */ }
        item def BladKorekty :> SygnalPrzeplywu { doc /* Action::proofread_failed */ }
        item def DoRecenzji :> SygnalPrzeplywu { doc /* Action::submit_for_review */ }
        item def Przetworzono :> SygnalPrzeplywu { doc /* Action::processing_succeeded */ }
        item def BladPrzetwarzania :> SygnalPrzeplywu { doc /* Action::processing_failed */ }
        item def PonowKorekte :> SygnalPrzeplywu { doc /* Action::retry_proofread */ }
        item def PonowPrzetwarzanie :> SygnalPrzeplywu { doc /* Action::retry_processing */ }
        item def PonowIngestie :> SygnalPrzeplywu { doc /* Action::retry_ingestion */ }
        item def Zatwierdz :> SygnalPrzeplywu { doc /* Action::approve_answers */ }
        item def DoPoprawy :> SygnalPrzeplywu { doc /* Action::request_changes */ }
        item def Odrzuc :> SygnalPrzeplywu { doc /* Action::reject_all_answers */ }
        item def Wgrano :> SygnalPrzeplywu { doc /* Action::ingestion_succeeded */ }
        item def BladIngestii :> SygnalPrzeplywu { doc /* Action::ingestion_failed */ }
        item def Rewizja :> SygnalPrzeplywu { doc /* Action::revise */ }
        item def OdrzucRewizje :> SygnalPrzeplywu { doc /* Action::discard_revision */ }

        // zadania
        item def Pobranie {
            doc /* Worker pobiera zadanie; rodzajGotowy = rodzaj jest w compute.ready_kinds() (albo bramka wyłączona). */
            attribute rodzajGotowy : Boolean;
        }
        item def ZadanieUdane;
        item def BladZadania {
            doc /*
             * trwaly = PermanentJobError (np. NoUnits, UnitsNotEmbeddable);
             * brakMocy = compute.is_down_for(kind) po błędzie (komputer z modelami nie działa).
             */
            attribute trwaly : Boolean;
            attribute brakMocy : Boolean;
        }
        item def KoniecDzierzawy;
    }

    private import Sygnaly::*;

    action def ZakolejkujZadanie {
        doc /* JOB_ON_ENTRY: wejście w stan zadania tworzy Job tego rodzaju w tej samej transakcji. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/state_machine.py"; }
        in rodzaj : JobKind;
    }

    action def ZglosWynikZadania {
        doc /*
         * Koniec zadania -> sygnał do przydziału, w tej samej transakcji: po done worker woła
         * transition(SUCCESS_ACTION[kind], system), po failed _fail() woła
         * transition(FAILURE_ACTION[kind], system). Zadanie korpusu (refit, bez przydziału)
         * niczego nie wysyła. Nazwy akcji (wyslij*) są inne niż nazwy stanów, bo wtyczka czyta
         * `then nazwaStanu` z tekstu i dorysowałaby przejście.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/worker.py"; }
        in rodzaj : JobKind;
        in udane : Boolean;
        in item cel : Assignment[0..1];   // brak dla refit

        first start then wgRodzaju;
        decide wgRodzaju;
            if udane and rodzaj == JobKind::proofread then wyslijSkorygowano;
            if udane and rodzaj == JobKind::process then wyslijPrzetworzono;
            if udane and rodzaj == JobKind::ingest then wyslijWgrano;
            if not udane and rodzaj == JobKind::proofread then wyslijBladKorekty;
            if not udane and rodzaj == JobKind::process then wyslijBladPrzetwarzania;
            if not udane and rodzaj == JobKind::ingest then wyslijBladIngestii;
            else done;   // refit

        // SUCCESS_ACTION
        action wyslijSkorygowano send Skorygowano(Actor::system) to cel;
        action wyslijPrzetworzono send Przetworzono(Actor::system) to cel;
        action wyslijWgrano send Wgrano(Actor::system) to cel;
        // FAILURE_ACTION
        action wyslijBladKorekty send BladKorekty(Actor::system) to cel;
        action wyslijBladPrzetwarzania send BladPrzetwarzania(Actor::system) to cel;
        action wyslijBladIngestii send BladIngestii(Actor::system) to cel;
    }

    // =================================================================== assignment
    state cyklZyciaPrzydzialu {
        doc /*
         * Cykl życia przydziału (Assignment.state). W stanach zadań (korekta, przetwarzanie, ingestia) pracuje
         * worker; frontend odpytuje API, gdy widzi jeden z nich (JOB_STATES).
         * bladPrzetwarzania jest wspólny dla nieudanej korekty i nieudanego process. Inżynier wiedzy
         * wybiera tylko "retry"; którą akcję dostaje przydział, rozstrzyga rodzaj ostatniego
         * nieudanego zadania (retry() i RETRY_BY_JOB w assignments/service.py) - strażnik t15/t16.
         * Z REQUIRE_COMPUTE przejście osoby do stanu zadania (t04, t10, t15, t16, t19) najpierw
         * sprawdza komputer z modelami; gdy nie jest gotowy: 503 compute_unavailable i przejście
         * nie zachodzi. Przejść systemu (np. t13) się nie sprawdza: worker sam wstrzymuje zadanie
         * (cyklZyciaZadania).
         * Rewizja (t20) cofa przydział z bazy wiedzy do sprawdzania korekty w nowej rundzie; do
         * ingestii nowej rundy baza zawiera poprzednią. W trakcie rewizji anulowanie i odrzucenie
         * wszystkich odpowiedzi kończą się odrzuceniem rewizji (t21, t22; revision.cancel() i
         * submit_decisions()), stąd strażnik `not wRewizji` na t07, t09 i t11.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/state_machine.py"; }

        attribute ostatniNieudanyRodzaj : JobKind[0..1] {
            doc /* Job.kind najnowszego zadania tego przydziału w stanie nieudane (zapytanie w retry()). */
        }
        attribute wRewizji : Boolean {
            doc /* Assignment.in_revision: ingested_round ustawione, a stan inny niż ingested (wiedza przydziału jest w bazie). */
        }

        entry; then przydzielony;

        state przydzielony { doc /* State::assigned */ }
        state odpowiadanie {
            doc /* State::in_progress. Odpowiadanie; autozapis szkicu. */
        }
        state korekta {
            doc /* State::proofreading */
            entry action zakolejkuj : ZakolejkujZadanie { in :>> rodzaj = JobKind::proofread; }
        }
        state sprawdzanieKorekty {
            doc /*
             * State::proofread_check. Autor sprawdza korektę i powiązania; wraca tu po sygnale
             * DoPoprawy (nowa runda przed ingestią) albo Rewizja (nowa runda po ingestii).
             */
        }
        state recenzja {
            doc /* State::peer_review. Komentarze i głosy recenzentów; decyduje inżynier wiedzy (admin). */
        }
        state przetwarzanie {
            doc /* State::processing */
            entry action zakolejkuj : ZakolejkujZadanie { in :>> rodzaj = JobKind::process; }
        }
        state bladPrzetwarzania { doc /* State::processing_failed */ }
        state ingestia {
            doc /* State::ingesting */
            entry action zakolejkuj : ZakolejkujZadanie { in :>> rodzaj = JobKind::ingest; }
        }
        state bladIngestii { doc /* State::ingestion_failed */ }
        state wBazieWiedzy {
            doc /* State::ingested. Nie jest stanem końcowym: rewizja wraca do sprawdzania korekty. */
        }
        state odrzucony { doc /* State::rejected */ }
        state anulowany { doc /* State::cancelled */ }

        // stany końcowe (TERMINAL_STATES): odrzucony, anulowany - bez przejść wyjściowych

        // ---------------------------------------------------- TRANSITIONS (22)
        transition t01_rozpocznij
            first przydzielony
            accept s : Rozpocznij if s.'actor' == Actor::assignee
            then odpowiadanie;

        transition t02_anuluj
            first przydzielony
            accept s : Anuluj if s.'actor' == Actor::admin
            then anulowany;

        transition t03_anuluj
            first odpowiadanie
            accept s : Anuluj if s.'actor' == Actor::admin
            then anulowany;

        transition t04_zglos
            first odpowiadanie
            accept s : Zglos if s.'actor' == Actor::assignee
            then korekta;

        transition t05_skorygowano
            first korekta
            accept s : Skorygowano if s.'actor' == Actor::system
            then sprawdzanieKorekty;

        transition t06_bladKorekty
            first korekta
            accept s : BladKorekty if s.'actor' == Actor::system
            then bladPrzetwarzania;

        transition t07_anuluj
            first sprawdzanieKorekty
            accept s : Anuluj if s.'actor' == Actor::admin and not wRewizji
            then anulowany;

        transition t08_doRecenzji
            first sprawdzanieKorekty
            accept s : DoRecenzji if s.'actor' == Actor::assignee
            then recenzja;

        transition t09_anuluj
            first recenzja
            accept s : Anuluj if s.'actor' == Actor::admin and not wRewizji
            then anulowany;

        transition t10_zatwierdz
            first recenzja
            accept s : Zatwierdz if s.'actor' == Actor::admin
            then przetwarzanie;

        transition t11_odrzuc
            first recenzja
            accept s : Odrzuc if s.'actor' == Actor::admin and not wRewizji
            then odrzucony;

        transition t12_doPoprawy
            first recenzja
            accept s : DoPoprawy if s.'actor' == Actor::admin
            then sprawdzanieKorekty;

        transition t13_przetworzono
            first przetwarzanie
            accept s : Przetworzono if s.'actor' == Actor::system
            then ingestia;

        transition t14_bladPrzetwarzania
            first przetwarzanie
            accept s : BladPrzetwarzania if s.'actor' == Actor::system
            then bladPrzetwarzania;

        transition t15_ponowKorekte
            first bladPrzetwarzania
            accept s : PonowKorekte if s.'actor' == Actor::admin and ostatniNieudanyRodzaj == JobKind::proofread
            then korekta;

        transition t16_ponowPrzetwarzanie
            first bladPrzetwarzania
            accept s : PonowPrzetwarzanie if s.'actor' == Actor::admin and ostatniNieudanyRodzaj == JobKind::process
            then przetwarzanie;

        transition t17_wgrano
            first ingestia
            accept s : Wgrano if s.'actor' == Actor::system
            then wBazieWiedzy;

        transition t18_bladIngestii
            first ingestia
            accept s : BladIngestii if s.'actor' == Actor::system
            then bladIngestii;

        transition t19_ponowIngestie
            first bladIngestii
            accept s : PonowIngestie if s.'actor' == Actor::admin
            then ingestia;

        transition t20_rewizja
            first wBazieWiedzy
            accept s : Rewizja if s.'actor' == Actor::admin
            then sprawdzanieKorekty;

        transition t21_odrzucRewizje
            first sprawdzanieKorekty
            accept s : OdrzucRewizje if s.'actor' == Actor::admin and wRewizji
            then wBazieWiedzy;

        transition t22_odrzucRewizje
            first recenzja
            accept s : OdrzucRewizje if s.'actor' == Actor::admin and wRewizji
            then wBazieWiedzy;
    }
}
