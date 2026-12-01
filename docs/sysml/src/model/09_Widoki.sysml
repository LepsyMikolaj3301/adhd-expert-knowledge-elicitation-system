package WidokiElicytacji {
    doc /*
     * Widoki = diagramy modelu (24), dobrane pod pracę inżynierską: wymagania, przypadki użycia,
     * proces elicytacji, struktura (BDD, IBD), model danych i cykl życia przydziału. Kontekst kliniki
     * (RAG kliniki, baza wiedzy, hosting), sekwencja, interesariusze, spełnianie wymagań (`satisfy`)
     * i cykl życia zadania są w modelu, ale bez widoków; w pracy opisuje się je tekstem albo tabelą
     * (Traceability). Każdy widok wskazuje (expose) elementy, a jego typ wybiera diagram
     * w wizualizatorze wtyczki SysML v2 dla VS Code (SysML: Visualize Model na folderze modelu,
     * potem menu widoków -> SysML Views; krok po kroku: instrukcja-diagramow.md):
     *   StandardViewDefinitions::GeneralView         -> General (bloki; domyślnie w siatce, układ Connection: README)
     *   StandardViewDefinitions::GridView + render asElementTable -> Table (wiersze elementów)
     *   StandardViewDefinitions::InterconnectionView -> Interconnection (IBD), render asInterconnectionDiagram
     *   StandardViewDefinitions::ActionFlowView      -> Action Flow (diagram czynności)
     *   StandardViewDefinitions::StateTransitionView -> State Transition (maszyna stanów)
     *   CaseView (niżej, poza biblioteką standardową) -> Case (aktorzy, przypadki użycia, include)
     * Widoki standardowe są typowane bezpośrednio (bez własnych `view def`), bo panel wizualizatora
     * rozpoznaje typ po nazwie typu samego widoku. Odpowiednik w SysML 1.x (Visual Paradigm) jest
     * w pierwszym zdaniu `doc` każdego widoku.
     */

    private import Views::*;
    private import StandardViewDefinitions::*;

    view def CaseView {
        doc /*
         * Diagram przypadków użycia wtyczki VS Code (renderer Case: aktorzy z `actor`, przypadki
         * użycia, `include`). Nie ma go w StandardViewDefinitions; eksport z eksport-diagramow.md
         * rozpoznaje go po nazwie `CaseView`. Celowo bez specjalizacji widoku standardowego: eksport
         * idzie po specjalizacji i wybrałby wtedy diagram widoku bazowego. Panel wizualizatora nie
         * zna tej nazwy i rysuje taki widok jako General; tam Case wybiera się przyciskiem Case.
         */
    }

    // =================================================================== views (diagrams)

    // ---- 1. wymagania jako tabele (GridView, render asElementTable)
    // Zależności wymagań są niżej (zaleznosci*); `frame`, `satisfy` i `#refinement` wtyczka gubi albo
    // rysuje z jednego węzła, więc diagram nie dałby połączeń. Tabela wtyczki ma stałe kolumny
    // (#, Name, Type, Typed By, Multiplicity); tabelę do pracy (ID, treść, potrzeby, status) daje
    // ../../tabela_wymagan.py. Obszary są wskazane przez `::*`, żeby wierszami były same wymagania.
    view wymaganiaFunkcjonalne : GridView {
        doc /* SysML 1.x: tabela wymagań. Wymagania funkcjonalne WYM-F (obszary: Dostep, Winiety, Odpowiadanie, PrzeplywPracy, KorektaIRecenzja, BazaWiedzy). */
        render asElementTable;
        expose WymaganiaElicytacji::Funkcjonalne::Dostep::*;
        expose WymaganiaElicytacji::Funkcjonalne::Winiety::*;
        expose WymaganiaElicytacji::Funkcjonalne::Odpowiadanie::*;
        expose WymaganiaElicytacji::Funkcjonalne::PrzeplywPracy::*;
        expose WymaganiaElicytacji::Funkcjonalne::KorektaIRecenzja::*;
        expose WymaganiaElicytacji::Funkcjonalne::BazaWiedzy::*;
    }
    view wymaganiaNiefunkcjonalne : GridView {
        doc /*
         * SysML 1.x: tabela wymagań. Wymagania niefunkcjonalne WYM-N, bez obszaru Eksploatacja
         * (wdrożenie: dostępność, kontrola zdrowia, kopie zapasowe).
         */
        render asElementTable;
        expose WymaganiaElicytacji::Niefunkcjonalne::BezpieczenstwoIPrywatnosc::*;
        expose WymaganiaElicytacji::Niefunkcjonalne::ModeleJezykowe::*;
        expose WymaganiaElicytacji::Niefunkcjonalne::Niezawodnosc::*;
        expose WymaganiaElicytacji::Niefunkcjonalne::JakoscUzytkowa::*;
    }

    // Zależności wymagań funkcjonalnych w trzech kawałkach; wymaganie graniczne (WYM_F_11, WYM_F_17)
    // powtarza się na sąsiednich diagramach i łączy je w jeden łańcuch.
    view zaleznosciOdpowiadanie : GeneralView {
        doc /* SysML 1.x: req. Od dostępu i winiety do niezmiennego zgłoszenia (WYM-F-01..11). */
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_01;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_02;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_03;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_04;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_05;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_06;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_07;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_08;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_09;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_10;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_11;
    }
    view zaleznosciPrzeplyw : GeneralView {
        doc /* SysML 1.x: req. Przejścia stanów, korekta, recenzja, decyzja (WYM-F-12..17, 21, 22; granica: 01 i 11). */
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_01;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_11;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_12;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_13;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_14;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_15;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_16;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_17;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_21;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_22;
    }
    view zaleznosciBazaWiedzy : GeneralView {
        doc /* SysML 1.x: req. Od decyzji do bazy wiedzy (WYM-F-18..20, 23..25; granica: 17). */
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_17;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_18;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_19;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_20;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_23;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_24;
        expose WymaganiaElicytacji::ZaleznosciWymagan::lancuchFunkcjonalny::WYM_F_25;
    }

    // ---- 2. przypadki użycia (przegląd + po jednym diagramie na aktora głównego)
    view przypadkiUzycia : CaseView {
        doc /*
         * SysML 1.x: uc. Wszystkie przypadki użycia, aktorzy (Ekspert, Recenzent, InzynierWiedzy,
         * LokalnyLlm z `actor` w przypadkach użycia) i include. Aktorzy jako figurki.
         */
        expose KontekstElicytacji::PrzypadkiUzycia::**;
        expose InteresariuszeElicytacji::Interesariusze::Ekspert;
        expose InteresariuszeElicytacji::Interesariusze::Recenzent;
        expose InteresariuszeElicytacji::Interesariusze::InzynierWiedzy;
        expose KontekstElicytacji::SystemyZewnetrzne::LokalnyLlm;
    }
    view przypadkiUzyciaEksperta : CaseView {
        doc /* SysML 1.x: uc. Ekspert i recenzent: konto, odpowiadanie na winietę, sprawdzenie korekty, recenzja. */
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::PrzyjmijZaproszenie;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::ZalogujSie;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::OdpowiedzNaWiniete;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::CytujFragmenty;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::ZapiszSzkic;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::ZglosOdpowiedzi;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::KorektaAutomatyczna;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::SprawdzKorekte;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::RecenzujOdpowiedzi;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::SkomentujOdpowiedz;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::ZaglosujNaOdpowiedz;
        expose InteresariuszeElicytacji::Interesariusze::Ekspert;
        expose InteresariuszeElicytacji::Interesariusze::Recenzent;
        expose KontekstElicytacji::SystemyZewnetrzne::LokalnyLlm;
    }
    view przypadkiUzyciaInzynieraWiedzy : CaseView {
        doc /* SysML 1.x: uc. Inżynier wiedzy: winiety, przydziały, decyzje, zasilenie, aktualizacja i zarządzanie bazą wiedzy. */
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiEksperta::ZalogujSie;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::PrzygotujWiniete;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::ZaprosIPrzydzielEksperta;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::RozstrzygnijRecenzje;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::ZasilenieBazyWiedzy;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::ZaktualizujWiedze;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::PonowNieudaneZadanie;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::ZarzadzajBazaWiedzy;
        expose KontekstElicytacji::PrzypadkiUzycia::PrzypadkiInzynieraWiedzy::UsunDaneEksperta;
        expose InteresariuszeElicytacji::Interesariusze::InzynierWiedzy;
        expose KontekstElicytacji::SystemyZewnetrzne::LokalnyLlm;
    }

    // ---- 3. proces elicytacji (tylko część systemu, bez RAG kliniki)
    view procesElicytacji : ActionFlowView {
        doc /*
         * SysML 1.x: act. Część `elicytacja` procesu biznesowego: od przygotowania winiety do zapisu
         * jednostek w bazie wiedzy. Kroki przed systemem i w RAG kliniki są w modelu, ale nie tutaj.
         */
        expose ProcesElicytacji::ProcesBiznesowy::elicytacja;
        expose ProcesElicytacji::ProcesBiznesowy::elicytacja::**;
    }

    // ---- 4. BDD (trzy widoki, żeby diagramy były czytelne)
    // Filtr metadanych (00_Biblioteka: Kontener, ModulApi, ModulWorkera) zostawia tylko bloki i ich
    // części: kompozycja (romb) od bloku do części, typowanie od części do bloku. Bez filtra wtyczka
    // rysuje też porty, połączenia, przepływy i stany jako osobne węzły (to treść IBD i STM).
    view strukturaSystemu : GeneralView {
        doc /*
         * SysML 1.x: bdd. Dekompozycja systemu: SystemElicytacji składa się z frontend, api,
         * worker[1..*] i db. Szczegóły: strukturaApi, strukturaWorkera, połączenia: wnetrzeSystemu.
         */
        expose StrukturaElicytacji::Kontenery::*;
        filter @Kontener;
    }
    view strukturaApi : GeneralView {
        doc /* SysML 1.x: bdd. SerwerApi i jego moduły; Assignments zawiera StateMachine. */
        expose StrukturaElicytacji::Kontenery::SerwerApi;
        expose StrukturaElicytacji::ModulyApi::*;
        expose StrukturaElicytacji::Wspolne::*;
        filter @ModulApi;
    }
    // strukturaApi w dwóch kawałkach (cały diagram jest za szeroki na stronę)
    view strukturaApiSesja : GeneralView {
        doc /* SysML 1.x: bdd. Moduły API sesji: assignments ze state_machine, proofread, reviews, compute. */
        expose StrukturaElicytacji::Kontenery::SerwerApi;
        expose StrukturaElicytacji::ModulyApi::*;
        expose StrukturaElicytacji::Wspolne::*;
        filter @ModulApiSesji;
    }
    view strukturaApiZarzadzanie : GeneralView {
        doc /* SysML 1.x: bdd. Pozostałe moduły API: auth, users, vignettes, knowledge, home. */
        expose StrukturaElicytacji::Kontenery::SerwerApi;
        expose StrukturaElicytacji::ModulyApi::*;
        filter @ModulApiZarzadzania;
    }
    view strukturaWorkera : GeneralView {
        doc /* SysML 1.x: bdd. Worker: kolejka, obsługa zadań (proofread, process, ingest, refit), kod wspólny z API. */
        expose StrukturaElicytacji::Kontenery::Worker;
        expose StrukturaElicytacji::Zadania::*;
        expose StrukturaElicytacji::Wspolne::*;
        filter @ModulWorkera;
    }

    // ---- 5. model danych: atrybuty klas (General) i powiązania (IBD, w dwóch kawałkach), bo General
    // nie rysuje powiązań między klasami, a IBD atrybutów
    view klasyDanych : GeneralView {
        doc /* SysML 1.x: bdd (model danych). Klasy ORM schematu app z atrybutami. */
        expose DaneElicytacji::Vignette;
        expose DaneElicytacji::Assignment;
        expose DaneElicytacji::Submission;
        expose DaneElicytacji::ProofreadRound;
        expose DaneElicytacji::AnswerRevision;
        expose DaneElicytacji::AnswerDecision;
        expose DaneElicytacji::AnswerFindings;
        expose DaneElicytacji::KnowledgeUnit;
        expose DaneElicytacji::Job;
        expose DaneElicytacji::AuditEvent;
    }
    view modelDanych : InterconnectionView {
        doc /* SysML 1.x: ibd (model danych). Powiązania wszystkich klas ORM (klucze obce schematu app). */
        render asInterconnectionDiagram;
        expose DaneElicytacji::schematApp::vignette;
        expose DaneElicytacji::schematApp::assignment;
        expose DaneElicytacji::schematApp::submission;
        expose DaneElicytacji::schematApp::proofread_round;
        expose DaneElicytacji::schematApp::answer_revision;
        expose DaneElicytacji::schematApp::answer_decision;
        expose DaneElicytacji::schematApp::answer_findings;
        expose DaneElicytacji::schematApp::knowledge_unit;
        expose DaneElicytacji::schematApp::job;
        expose DaneElicytacji::schematApp::audit_event;
    }
    view modelDanychOdpowiedz : InterconnectionView {
        doc /* SysML 1.x: ibd. Kawałek modelDanych: od winiety do tekstu odpowiedzi po korekcie. */
        render asInterconnectionDiagram;
        expose DaneElicytacji::schematApp::vignette;
        expose DaneElicytacji::schematApp::assignment;
        expose DaneElicytacji::schematApp::submission;
        expose DaneElicytacji::schematApp::proofread_round;
        expose DaneElicytacji::schematApp::answer_revision;
    }
    view modelDanychWiedza : InterconnectionView {
        doc /* SysML 1.x: ibd. Kawałek modelDanych: od przydziału i zgłoszenia do jednostek wiedzy i zadań. */
        render asInterconnectionDiagram;
        expose DaneElicytacji::schematApp::assignment;
        expose DaneElicytacji::schematApp::submission;
        expose DaneElicytacji::schematApp::answer_decision;
        expose DaneElicytacji::schematApp::answer_findings;
        expose DaneElicytacji::schematApp::knowledge_unit;
        expose DaneElicytacji::schematApp::job;
    }

    // ---- 6. IBD (system + dwa najważniejsze kontenery)
    view wnetrzeSystemu : InterconnectionView {
        doc /*
         * SysML 1.x: ibd. Gdzie leży logika: API i worker przekazują sobie pracę przez bazę (tabela
         * jobs, schemat app); przepływy (flow) niosą komunikaty z portów.
         */
        render asInterconnectionDiagram;
        expose StrukturaElicytacji::Kontenery::SystemElicytacji;
        expose StrukturaElicytacji::Kontenery::SystemElicytacji::**;
    }
    // ten sam ibd w dwóch kawałkach: strona osób (przez API) i strona zadań w tle (worker)
    view wnetrzeSystemuApi : InterconnectionView {
        doc /* SysML 1.x: ibd. Kawałek wnetrzeSystemu: frontend, API i baza (akcje osób, kolejkowanie zadań). */
        render asInterconnectionDiagram;
        expose StrukturaElicytacji::Kontenery::SystemElicytacji::frontend;
        expose StrukturaElicytacji::Kontenery::SystemElicytacji::api;
        expose StrukturaElicytacji::Kontenery::SystemElicytacji::db;
    }
    view wnetrzeSystemuWorker : InterconnectionView {
        doc /* SysML 1.x: ibd. Kawałek wnetrzeSystemu: baza i worker (pobranie zadania, zapis wyników, przejścia). */
        render asInterconnectionDiagram;
        expose StrukturaElicytacji::Kontenery::SystemElicytacji::worker;
        expose StrukturaElicytacji::Kontenery::SystemElicytacji::db;
    }
    view wnetrzeSerweraApi : InterconnectionView {
        doc /*
         * SysML 1.x: ibd. SerwerApi: moduły i ich połączenia z portami (sql - schemat app, chips -
         * baza wiedzy, ollama i languagetool - lokalne modele).
         */
        render asInterconnectionDiagram;
        expose StrukturaElicytacji::Kontenery::SerwerApi;
        expose StrukturaElicytacji::Kontenery::SerwerApi::**;
    }
    view wnetrzeWorkera : InterconnectionView {
        doc /*
         * SysML 1.x: ibd. Worker: kolejka, obsługa zadań, maszyna stanów i bramka mocy, połączone
         * z portami (sql, chips, ollama, languagetool).
         */
        render asInterconnectionDiagram;
        expose StrukturaElicytacji::Kontenery::Worker;
        expose StrukturaElicytacji::Kontenery::Worker::**;
    }

    // ---- 7. maszyna stanów
    view stanyPrzydzialu : StateTransitionView {
        doc /* SysML 1.x: stm. Cykl życia przydziału (19 przejść z TRANSITIONS). */
        expose StanyElicytacji::cyklZyciaPrzydzialu;
    }
}
