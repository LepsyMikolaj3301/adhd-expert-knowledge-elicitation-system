package StanyZadania {
    doc /*
     * Cykl życia zadania w kolejce (backend/app/jobs/worker.py). Nazwy stanów po polsku; wartość
     * JobStatus jest w `doc` stanu. Osobny plik, więc diagram robi się z samego pliku.
     */

    private import ScalarValues::*;
    private import BibliotekaElicytacji::*;
    private import DaneElicytacji::*;
    private import StanyElicytacji::*;
    private import StanyElicytacji::Sygnaly::*;

    state cyklZyciaZadania {
        doc /*
         * Zadanie w kolejce (next_job: najstarsze oczekujące albo wykonywane z wygasłą dzierżawą,
         * SKIP LOCKED, tylko rodzaje gotowe). Błąd przejściowy wraca do kolejki; błąd przy
         * niedziałającym komputerze z modelami wraca do kolejki bez zużycia próby; błąd trwały
         * lub ostatnia próba kończy porażką. Wejście w wykonane / nieudane wysyła do przydziału
         * sygnał powodzenia / błędu (ZglosWynikZadania); zadanie refit nie ma przydziału.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/worker.py"; }

        attribute kind : JobKind;
        ref item assignment : Assignment[0..1];   // brak dla refit
        attribute attempts : Integer = 0;
        attribute MAX_ATTEMPTS : Integer = 3;     // JobQueue.MAX_ATTEMPTS

        entry; then oczekujace;

        state oczekujace { doc /* JobStatus::queued */ }
        state wykonywane {
            doc /* JobStatus::running. Dzierżawa LEASE (5 min), odnawiana co 1/3 dzierżawy (_heartbeat); attempts + 1. */
        }
        state wykonane {
            doc /* JobStatus::done; przydział dostaje sygnał powodzenia (SUCCESS_ACTION). */
            entry action zglos : ZglosWynikZadania {
                in :>> rodzaj = kind;
                in :>> udane = true;
                in item :>> cel = assignment;
            }
        }
        state nieudane {
            doc /* JobStatus::failed (_fail); przydział dostaje sygnał błędu (FAILURE_ACTION). */
            entry action zglos : ZglosWynikZadania {
                in :>> rodzaj = kind;
                in :>> udane = false;
                in item :>> cel = assignment;
            }
        }

        transition pobranie
            first oczekujace
            accept c : Pobranie if c.rodzajGotowy and attempts < MAX_ATTEMPTS
            then wykonywane;

        transition brakProb
            first oczekujace
            accept c : Pobranie if c.rodzajGotowy and attempts >= MAX_ATTEMPTS
            then nieudane;

        transition sukces
            first wykonywane
            accept ZadanieUdane
            then wykonane;

        // próba się nie liczy (attempts - 1); last_error zostaje zapisany
        transition czekaNaMoc
            first wykonywane
            accept e : BladZadania if not e.trwaly and e.brakMocy
            then oczekujace;

        transition bladPrzejsciowy
            first wykonywane
            accept e : BladZadania if not e.trwaly and not e.brakMocy and attempts < MAX_ATTEMPTS
            then oczekujace;

        transition bladTrwaly
            first wykonywane
            accept e : BladZadania if e.trwaly or (not e.brakMocy and attempts >= MAX_ATTEMPTS)
            then nieudane;

        transition koniecDzierzawy
            first wykonywane
            accept KoniecDzierzawy
            then oczekujace;
    }
}
