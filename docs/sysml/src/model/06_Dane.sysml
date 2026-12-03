package DaneElicytacji {
    doc /*
     * Dane systemu: klasy ORM schematu app (backend/app/<moduł>/models.py; tylko pola potrzebne na
     * diagramach) i wyliczenia z kodu (stany, akcje i aktorzy przepływu, rodzaje i statusy zadań).
     * Najniższa warstwa modelu: korzystają z niej Stany, Struktura i Proces, a ten pakiet nie
     * importuje żadnego z nich.
     */

    private import ScalarValues::*;
    private import BibliotekaElicytacji::*;

    // =================================================================== wyliczenia (wartości z kodu)
    enum def State {
        doc /* Stan przydziału (Assignment.state). */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/states.py"; }
        enum assigned;
        enum in_progress;
        enum proofreading;          // zadanie proofread
        enum proofread_check;       // autor sprawdza korektę
        enum peer_review;
        enum processing;            // zadanie process
        enum processing_failed;     // wspólny dla nieudanej korekty i nieudanego process
        enum ingesting;             // zadanie ingest
        enum ingestion_failed;
        enum ingested;
        enum rejected;
        enum cancelled;
    }

    enum def Action {
        doc /* Akcja przepływu (argument transition()). */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/states.py"; }
        enum start;
        enum cancel;
        enum submit;
        enum proofread_succeeded;
        enum proofread_failed;
        enum submit_for_review;
        enum processing_succeeded;
        enum processing_failed;
        enum retry_proofread;
        enum retry_processing;
        enum retry_ingestion;
        enum approve_answers;
        enum request_changes;
        enum reject_all_answers;
        enum ingestion_succeeded;
        enum ingestion_failed;
        enum revise;                // rewizja odpowiedzi, które są w bazie wiedzy
        enum discard_revision;      // odrzucenie rewizji: w bazie zostaje poprzednia runda
    }

    enum def Actor {
        doc /* Kto wykonuje akcję: assignee (ekspert-autor), admin (inżynier wiedzy), reviewer, system (worker). */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/states.py"; }
        enum assignee;
        enum admin;
        enum reviewer;
        enum system;
    }

    enum def JobKind {
        doc /* Rodzaj zadania w tle (Job.kind). */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/models.py"; }
        enum proofread;
        enum process;
        enum ingest;
        enum refit;                 // zadanie korpusu, bez przydziału
    }

    enum def JobStatus {
        doc /* Status zadania w kolejce (Job.status). */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/models.py"; }
        enum queued;
        enum running;
        enum done;
        enum failed;
    }

    // =================================================================== klasy ORM
    enum def VignetteStatus {
        doc /* Status winiety; przydzielić można tylko winietę published, edytować tylko draft. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/vignettes/models.py"; }
        enum draft;
        enum published;
        enum retired;
    }
    enum def UnitStatus {
        doc /*
         * Status jednostki wiedzy (KnowledgeUnit.status). Wyszukiwanie czyta tylko ingested.
         * superseded: zastąpiona w rewizji (superseded_by wskazuje następczynię); removed: wycofana
         * z bazy przez inżyniera wiedzy. pending i rejected zostały po dawnej recenzji jednostek;
         * kod ich nie ustawia.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/models.py"; }
        enum pending;
        enum approved;
        enum rejected;
        enum ingested;
        enum superseded;
        enum removed;
    }
    part def Vignette {
        doc /*
         * Winieta: tekst pacjenta, streszczenie i zadane pytania (Q1-Q6). Kod nadaje system kolejno
         * (V001, V002...), z sekwencji, bez ponownego użycia. Tekst nie zmienia się po publikacji:
         * zmiana tekstu to nowa winieta (kopia), a stara zostaje retired razem ze swoją wiedzą. Pole
         * design (zaplanowane wskazówki, notatki punktacji; JSONB) nigdy nie trafia do ekspertów.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/vignettes/models.py"; }
        attribute code : String;
        attribute status : VignetteStatus;
        attribute text : String;
        attribute content_hash : String;
        attribute framing : String;
        attribute q4_whatif : String[0..1];
        attribute patient_summary : String;
        attribute 'variant' : String[0..1]; // JSONB
        attribute design : String;          // JSONB
    }
    part def Assignment {
        doc /*
         * Przydział: jeden ekspert na jednej winiecie (najwyżej jeden niezanulowany); nośnik stanu
         * przepływu. Rundy (review_round) obejmują poprawki przed ingestią i rewizje po niej;
         * ingested_round to runda, której jednostki są w bazie wiedzy.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/models.py"; }
        attribute 'state' : State;
        attribute review_round : Integer;
        attribute ingested_round : Integer[0..1];
    }
    part def Submission {
        doc /* Niezmienne zgłoszenie odpowiedzi (wyzwalacz w bazie), ze skrótem winiety. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/assignments/models.py"; }
        attribute vignette_hash : String;
    }
    part def ProofreadRound {
        doc /* Runda korekty (jedna na rundę recenzji): podświetlenia, flagi, przebiegi korekty. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/proofread/models.py"; }
        attribute review_round : Integer;
    }
    part def AnswerRevision {
        doc /* Tekst odpowiedzi na pytanie: original, proposed (korekta), final (po sprawdzeniu autora), lines. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/proofread/models.py"; }
        attribute question_id : String;
    }
    part def AnswerDecision {
        doc /* Decyzja inżyniera wiedzy o odpowiedzi na pytanie: approve / reject / request_changes. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/reviews/models.py"; }
        attribute question_id : String;
        attribute decision : String;
    }
    part def AnswerFindings {
        doc /* Rekord ustaleń: zdania odpowiedzi przypisane do cytatów; wejście do cięcia na jednostki. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/models.py"; }
        attribute findings_version : Integer;
    }
    part def KnowledgeUnit {
        doc /*
         * Jednostka wiedzy: słowa eksperta przy cytacie (`fragment`) albo cały przypadek (`case`).
         * Jednostka zastąpiona w rewizji ma status superseded i wskazuje następczynię z nowej rundy.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/knowledge/models.py"; }
        attribute kind : String;
        attribute text : String;
        attribute content_hash : String;
        attribute status : UnitStatus;
        attribute review_round : Integer;
    }
    part def Job {
        doc /* Zadanie w tle: wiersz tabeli jobs (kolejka w Postgresie). */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/jobs/models.py"; }
        attribute kind : JobKind;
        attribute status : JobStatus;
        attribute attempts : Integer;
        attribute last_error : String[0..1];
    }
    part def AuditEvent {
        doc /* Zdarzenie audytowe zapisywane przy każdym przejściu stanu. */
        @OdwolanieDoKodu { :>> sciezka = "backend/app/audit/models.py"; }
        attribute 'action' : String;
        attribute from_state : String[0..1];
        attribute to_state : String[0..1];
    }

    // =================================================================== tabele i klucze obce
    part schematApp {
        doc /*
         * Wiersze tabel schematu app (część = obiekt klasy ORM) i ich powiązania: połączenie prowadzi
         * od tabeli z kluczem obcym do tabeli wskazywanej, nazwa mówi, co łączy.
         * Krotność końców jest w komentarzu: zapisanej w `connect [..]` wtyczka nie umie odczytać. Tylko tabele
         * potrzebne na diagramach (pełna lista: backend/app/models.py). audit_events nie ma klucza
         * obcego do przydziału: wskazuje obiekt przez entity_type i entity_id.
         */
        @OdwolanieDoKodu { :>> sciezka = "backend/migrations/versions"; }
        part vignette : Vignette[*];
        part assignment : Assignment[*];
        part submission : Submission[*];
        part proofread_round : ProofreadRound[*];
        part answer_revision : AnswerRevision[*];
        part answer_decision : AnswerDecision[*];
        part answer_findings : AnswerFindings[*];
        part knowledge_unit : KnowledgeUnit[*];
        part job : Job[*];
        part audit_event : AuditEvent[*];

        connection przydzielonaWinieta connect assignment to vignette;        // 0..* do 1
        connection zgloszenie connect submission to assignment;               // 0..1 do 1
        connection rundaKorekty connect proofread_round to assignment;        // 0..* do 1
        connection tekstOdpowiedzi connect answer_revision to proofread_round; // 0..* do 1
        connection decyzja connect answer_decision to assignment;             // 0..* do 1
        connection ustalenia connect answer_findings to assignment;           // 0..1 do 1
        connection wiedzaZPrzydzialu connect knowledge_unit to assignment;    // 0..* do 1
        connection wiedzaZeZgloszenia connect knowledge_unit to submission;   // 0..* do 1
        connection zastapionaPrzez connect knowledge_unit to knowledge_unit;  // superseded_by: 0..* do 0..1
        connection zadaniePrzydzialu connect job to assignment;               // 0..* do 0..1; refit: bez przydziału
    }
}
