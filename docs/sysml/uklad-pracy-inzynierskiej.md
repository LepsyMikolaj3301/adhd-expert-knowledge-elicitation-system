# Układ pracy inżynierskiej na podstawie modelu SysML

Układ idzie tą samą drogą co model: najpierw ludzie i ich potrzeby, potem wymagania, kontekst, proces,
struktura, a na końcu stany. Przy każdym rozdziale podany jest plik modelu (`src/model/`) i widok
(diagram), który się do niego przydaje. Kontekst kliniki, interesariusze, sekwencja i `satisfy` są
w modelu, ale bez widoku: w pracy opisuje się je tekstem albo tabelą. Audyt modelu, uszeregowane
potrzeby, wymagania i przypadki użycia oraz propozycja rysunków: `notes/sysml-audyt-i-zakres-pracy.md`.

## 1. Wstęp

- Problem: wiedza ekspertów klinicznych jest trudna do zebrania i do wykorzystania w RAG.
- Cel i zakres pracy. Granica systemu: system elicytacji zapisuje do bazy wiedzy, a RAG kliniki tylko z niej czyta.
- Układ pracy.

## 2. Tło i przegląd rozwiązań

- Elicytacja wiedzy eksperckiej i metoda winiet klinicznych.
- RAG, embeddingi, lokalne modele LLM.
- Krótko o SysML v2 jako metodzie modelowania (dlaczego v2 i dlaczego notacja tekstowa).

*Tego nie ma w modelu. Ten rozdział trzeba napisać z literatury.*

## 3. Analiza dziedziny i interesariuszy

Źródło: `01_Interesariusze.sysml` (bez diagramu: tabela potrzeb).

- Interesariusze: pacjent, ekspert, recenzent, inżynier wiedzy, klinicysta.
- Czym różni się interesariusz od aktora. Pacjent i klinicysta są interesariuszami, ale nie aktorami.
- Potrzeby ZAG-01..09.

## 4. Wymagania

Źródło: `02_Wymagania.sysml`; w pracy tabele z `tabela-wymagan.md` (generuje `./tabela_wymagan.py`) i diagramy zależności
wymagań funkcjonalnych (widoki `zaleznosciOdpowiadanie`, `zaleznosciPrzeplyw`, `zaleznosciBazaWiedzy`). Jak wygenerować
rysunki: `instrukcja-diagramow.md`.

- 4.1 Funkcjonalne według obszarów: dostęp, winiety, odpowiadanie, przepływ pracy, korekta i recenzja, baza wiedzy.
- 4.2 Niefunkcjonalne: bezpieczeństwo i prywatność (lokalne modele, pseudonimizacja, RODO), modele językowe,
  niezawodność, jakość użytkowa. Wymagania eksploatacyjne (`Eksploatacja`: dostępność, kontrola zdrowia,
  kopie) tylko wymienić tekstem.
- 4.3 Śledzenie: potrzeba → wymaganie → przypadek użycia lub blok (`frame`, `#refinement`, `satisfy`).
  Zamiast diagramu satisfy: macierz Traceability (SysML: Edit Model → Traceability).

## 5. Kontekst i przypadki użycia

Źródło: `03_Kontekst.sysml`, widoki `przypadkiUzyciaEksperta`, `przypadkiUzyciaInzynieraWiedzy` (przegląd: `przypadkiUzycia`).

- 5.1 Kontekst (tekstem, bez diagramu): baza wiedzy, RAG kliniki, lokalny LLM, dokumenty medyczne, hosting.
- 5.2 Przypadki użycia (18) pogrupowane według aktorów. Najważniejsze 3–4 warto rozpisać scenariuszem tekstowym.

## 6. Model procesu i zachowania

- 6.1 Proces elicytacji: od przygotowania winiety do zapisu jednostek w bazie wiedzy (kroki przed systemem
  i w RAG kliniki tekstem). Źródło: `04_Proces.sysml`, widok `procesElicytacji`.
- 6.2 Sesja elicytacji (tekstem albo listą kroków; model: `05_Sekwencja.sysml`, bez widoku).

## 7. Architektura systemu

Źródło: `08_Struktura.sysml` (model danych: `06_Dane.sysml`).

- 7.1 Dekompozycja: frontend, API, worker, baza (widok `strukturaSystemu`).
- 7.2 Moduły API (widoki `strukturaApiSesja`, `strukturaApiZarzadzanie`).
- 7.3 Worker i kolejka zadań: korekta, przetwarzanie, ingestia, refit (widok `strukturaWorkera`).
- 7.4 Model danych: `Vignette`, `Assignment`, `Submission`, `KnowledgeUnit`, `Job` (widoki `klasyDanych`, `modelDanychOdpowiedz`, `modelDanychWiedza`).
- 7.5 Wnętrze systemu: porty i przepływy (widok `wnetrzeSystemu`; szczegóły `wnetrzeSerweraApi`, `wnetrzeWorkera`).

## 8. Cykle życia (maszyny stanów)

Źródło: `07_Stany.sysml`.

- 8.1 `cyklZyciaPrzydzialu` (widok `stanyPrzydzialu`): od `przydzielony` po `wBazieWiedzy`, `odrzucony` i `anulowany`,
  z akcjami dozwolonymi w każdym stanie.
- 8.2 `cyklZyciaZadania` (bez widoku, tekstem): ponawianie (`MAX_ATTEMPTS`) i dzierżawa (`LEASE`).

Tu jest najwięcej „mięsa” inżynierskiego. To dobre miejsce, żeby pokazać, jak model przekłada się na kod
(`@OdwolanieDoKodu`).

## 9. Implementacja (wybrane fragmenty)

- Stos technologiczny, uruchomienie (docker-compose), wybrane rozwiązania: jeden punkt przejść stanów,
  kolejka zadań, budżet kontekstu LLM.
- Odwołania do kodu można brać z adnotacji `@OdwolanieDoKodu` w modelu.

## 10. Weryfikacja i ewaluacja

- 10.1 Weryfikacja wymagań: które są spełnione (`@Zaimplementowane`), a które zostały propozycją
  (`@Propozycja` / `@Planowane`).
- 10.2 Testy (CI, testy jednostkowe i integracyjne).
- 10.3 Ewaluacja RAG: metryki wyszukiwania i ocena generacji przez sędziów LLM, łącznie z przypadkiem
  „crowding” przy wielu ekspertach.

*Tego też nie ma w modelu SysML. Wyniki są w raporcie z ewaluacji.*

## 11. Podsumowanie

- Co osiągnięto i jakie są ograniczenia. Na przykład wymagania niefunkcjonalne mają wartości docelowe
  oznaczone „TBD” i warto to uczciwie nazwać.
- Dalsze prace.

## Załączniki

- Pełny kod modelu SysML (pliki `.sysml`).
- Pełna macierz śledzenia.
- Eksport wszystkich diagramów.

## Uwagi

- Model obejmuje rozdziały 3–8, czyli analizę i projekt. Rozdziały 2, 9 i 10 trzeba napisać z innych źródeł:
  z literatury, z kodu i z wyników ewaluacji.
- Jeśli promotor woli krótszy układ, można połączyć rozdziały 3+4 w „Analizę wymagań”, a 5–8 w
  „Projekt systemu”. Kolejność od ogółu do szczegółu się wtedy nie zmienia.
