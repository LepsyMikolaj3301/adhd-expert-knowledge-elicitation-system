package BibliotekaElicytacji {
    doc /*
     * Biblioteka modelu: bazowy blok Aktor, metadane łączące elementy modelu z kodem i metadane
     * wybierające elementy diagramów struktury. Każdy plik modelu importuje
     * ten pakiet.
     */

    private import ScalarValues::*;

    abstract part def Aktor {
        doc /*
         * Aktor systemu elicytacji: osoba lub system zewnętrzny, który sam korzysta z systemu
         * (ekspert, recenzent, inżynier wiedzy, lokalny LLM). Interesariusz, który z systemu nie
         * korzysta (pacjent, klinicysta), nie jest aktorem.
         */
    }

    // ---- przynależność do diagramów BDD (prefiks #, np. `#Kontener part def Worker`); widoki
    // struktury filtrują po nich (`filter @Kontener;`), żeby pokazać dekompozycję bez portów i połączeń
    metadata def Kontener {
        doc /* Element dekompozycji systemu na kontenery (widok strukturaSystemu). */
    }
    metadata def ModulApi {
        doc /* Element dekompozycji backendu API na moduły (widok strukturaApi). */
    }
    metadata def ModulApiSesji {
        doc /* Moduły API sesji elicytacji: przydział, korekta, recenzja, maszyna stanów, bramka mocy (widok strukturaApiSesja). */
    }
    metadata def ModulApiZarzadzania {
        doc /* Pozostałe moduły API: konta, winiety, baza wiedzy, strona startowa (widok strukturaApiZarzadzanie). */
    }
    metadata def ModulWorkera {
        doc /* Element dekompozycji workera na kolejkę i zadania (widok strukturaWorkera). */
    }

    metadata def OdwolanieDoKodu {
        doc /* Ścieżka (względem korzenia repozytorium) do kodu realizującego element. */
        attribute sciezka : String;
    }

    metadata def Zaimplementowane {
        doc /* Element istnieje i działa w obecnym kodzie. */
    }

    metadata def Propozycja {
        doc /* Propozycja - wymaga decyzji autora pracy. */
    }

    metadata def Planowane {
        doc /* Zaplanowane, jeszcze niezaimplementowane (np. usuwanie danych RODO). */
    }
}
