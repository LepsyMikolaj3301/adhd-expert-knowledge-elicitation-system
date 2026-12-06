# Tabela wymagań

Wygenerowane z `src/model/02_Wymagania.sysml` przez `./tabela_wymagan.py`; nie edytować ręcznie.
Potrzeby: `frame` do potrzeb ZAG-xx z `01_Interesariusze.sysml`. Status: metadane modelu
(`@Zaimplementowane`, `@Propozycja`, `@Planowane`; — = bez znacznika).

## Wymagania funkcjonalne (15)

| ID | Obszar | Nazwa | Wymaganie | Potrzeby | Status |
|---|---|---|---|---|---|
| WYM-F-01 | Dostęp | `dostepWgRol` | System rozróżnia role inżyniera wiedzy (admin) i eksperta; każda operacja jest dostępna tylko dla uprawnionej roli, a użytkownik widzi tylko akcje dozwolone mu w bieżącym stanie przydziału. | ZAG-05, ZAG-04 | zaimplementowane |
| WYM-F-02 | Dostęp | `kontaTylkoZZaproszen` | Konto eksperta powstaje tylko z zaproszenia inżyniera wiedzy, ważnego 7 dni. | ZAG-04 | zaimplementowane |
| WYM-F-03 | Winiety | `statusyWiniet` | Winieta ma status szkic -> opublikowana -> wycofana. Opublikowanej nie edytuje się; zmiana tekstu to nowa winieta. | ZAG-06 | zaimplementowane |
| WYM-F-04 | Winiety | `przydzialTylkoOpublikowanych` | Przydzielić można tylko winietę opublikowaną; jedna winieta - wielu ekspertów, ekspert ma najwyżej jeden aktywny przydział do winiety. | ZAG-06 | zaimplementowane |
| WYM-F-05 | Odpowiadanie | `odpowiadanieNaWiniete` | Ekspert widzi tekst winiety i wszystkie zadane pytania, cytuje fragmenty winiety i nadaje każdemu cytatowi kierunek (toward / away / neutral / unclear). System przyjmuje tylko kompletne zgłoszenie: odpowiedź na każde pytanie, cytaty zgodne z tekstem winiety. Przyjęte zgłoszenie się nie zmienia. | ZAG-01, ZAG-03, ZAG-06 | zaimplementowane |
| WYM-F-06 | Odpowiadanie | `autozapisSzkicu` | Szkic odpowiedzi zapisuje się sam; zapis z nieaktualnej karty nie nadpisuje nowszego tekstu. | ZAG-03 | zaimplementowane |
| WYM-F-07 | Przepływ pracy | `sladAudytowy` | Przydział przechodzi przez stany przepływu pracy; każde przejście zapisuje zdarzenie audytowe (kto, co, z jakiego stanu do jakiego). | ZAG-06 | zaimplementowane |
| WYM-F-08 | Przepływ pracy | `ponawianieNieudanychZadan` | Inżynier wiedzy ponawia nieudaną korektę, przetwarzanie lub ingestię. | ZAG-09 | zaimplementowane |
| WYM-F-09 | Korekta i recenzja | `automatycznaKorekta` | Po zgłoszeniu system poprawia pisownię, proponuje redakcję, odrzuca zdania bez treści i wiąże zdania odpowiedzi z cytatami. Autor sprawdza i może poprawić wynik przed oddaniem do recenzji. | ZAG-03, ZAG-01 | zaimplementowane |
| WYM-F-10 | Korekta i recenzja | `recenzjaBezWplywu` | Ekspert nie widzi projektu winiety (zaplanowanych wskazówek, notatek punktacji) ani cudzych odpowiedzi na winietę, na którą sam ma jeszcze odpowiedzieć. Odpowiedzi w recenzji czyta każdy inny aktywny ekspert; otwarcie recenzji wyklucza go z przydziału tej winiety. | ZAG-02 | zaimplementowane |
| WYM-F-11 | Korekta i recenzja | `administratorDecyduje` | Recenzenci komentują i głosują, ale tylko inżynier wiedzy decyduje, per pytanie: zatwierdza, odrzuca albo prosi o poprawki - wtedy zaczyna się nowa runda. | ZAG-04 | zaimplementowane |
| WYM-F-12 | Baza wiedzy | `budowaBazyWiedzy` | Zatwierdzone odpowiedzi są dzielone na jednostki wiedzy (fragment przy cytacie, cały przypadek) i zapisywane w bazie wiedzy z indeksem do wyszukiwania. | ZAG-01, ZAG-06 | zaimplementowane |
| WYM-F-13 | Baza wiedzy | `aktualizacjaWiedzy` | Inżynier wiedzy otwiera rewizję odpowiedzi, która jest w bazie wiedzy. Do czasu zapisania nowej rundy wyszukiwanie zwraca poprzednią; potem nowa ją zastępuje, a poprzednia zostaje jako historia. Odrzucenie rewizji zostawia poprzednią rundę. | ZAG-04, ZAG-06, ZAG-01 | zaimplementowane |
| WYM-F-14 | Baza wiedzy | `zarzadzanieBazaWiedzy` | Inżynier wiedzy wyszukuje jednostki w bazie wiedzy tymi samymi retrieverami co RAG kliniki (pytanie albo tekst pacjenta, k = 1..20) i usuwa jednostkę albo całą wiedzę eksperta. | ZAG-04 | zaimplementowane |
| WYM-F-15 | Baza wiedzy | `udostepnienieBazyWiedzy` | Baza wiedzy jest dostępna dla zewnętrznego RAG przez bibliotekę expert-knowledge-rag, tylko do odczytu. Zapisuje do niej tylko system elicytacji. | ZAG-08 | zaimplementowane |

## Wymagania niefunkcjonalne (10)

| ID | Obszar | Nazwa | Wymaganie | Potrzeby | Status |
|---|---|---|---|---|---|
| WYM-N-01 | Bezpieczeństwo i prywatność | `modeleLokalne` | Modele językowe działają lokalnie (Ollama na komputerze właściciela, osiągalnym z serwera tylko przez sieć Tailscale); odpowiedzi ekspertów i tekst winiet nie trafiają do zewnętrznych usług AI. | ZAG-05, ZAG-07 | propozycja |
| WYM-N-02 | Bezpieczeństwo i prywatność | `ochronaKonta` | Konto jest chronione przed zgadywaniem hasła i przejęciem sesji: najwyżej 5 nieudanych logowań przed blokadą konta na co najmniej 15 min, odpowiedź na błąd logowania nie zdradza jego przyczyny, a sesja jest ważna najwyżej 12 h. | ZAG-05 | zaimplementowane |
| WYM-N-03 | Bezpieczeństwo i prywatność | `pseudonimizacja` | Zgłoszenia i baza wiedzy identyfikują eksperta pseudonimem, nie nazwiskiem. | ZAG-05 | zaimplementowane |
| WYM-N-04 | Bezpieczeństwo i prywatność | `usuwanieDanychRodo` | Usunięcie danych na dwóch poziomach: jedna jednostka; całe zgłoszenie lub ekspert z odpowiedziami. Ekspert z odpowiedziami: polecenie operatora `erase-expert`; konto zostaje jako pseudonim bez danych osobowych (ślad audytu). Jedna jednostka i jedno zgłoszenie: dziś tylko wycofanie z indeksu, tekst zostaje w tabelach `app`. | ZAG-05 | planowane |
| WYM-N-05 | Bezpieczeństwo i prywatność | `anonimowaWinieta` | Tekst winiety (wypowiedzi pacjenta) nie zawiera danych pozwalających zidentyfikować pacjenta. Obowiązek inżyniera wiedzy przy pisaniu winiety; kod tego nie sprawdza. | ZAG-07 | propozycja |
| WYM-N-06 | Modele językowe | `jezykAngielski` | System działa w języku angielskim: interfejs, winiety i pytania, odpowiedzi ekspertów, prompty modeli, korekta (LanguageTool en-US) i baza wiedzy (stemmer i stopwords angielskie w BM25). Powód: w heurystycznej ocenie autora małe modele wielojęzyczne (Qwen) dawały na winietach trafniejsze wyniki po angielsku niż sprawdzone modele polskie Bielik i PLLuM. Porównania PL/EN na danych systemu nie wykonano. | ZAG-01 | zaimplementowane |
| WYM-N-07 | Niezawodność | `niezawodnaKolejkaZadan` | Zadanie w tle wykonuje naraz najwyżej jeden worker, także gdy wiele workerów działa równolegle. Zadanie ma najwyżej 3 próby; zadanie przerwane awarią workera przejmuje inny po upływie dzierżawy (5 min). | ZAG-09 | zaimplementowane |
| WYM-N-08 | Niezawodność | `odpornoscNaBrakMocy` | Niedostępność komputera z modelami nie psuje pracy: żądanie, które wymagałoby modeli, jest odrzucane z listą braków, zanim cokolwiek się zmieni (przydział zostaje w swoim stanie), w czasie nie dłuższym niż limit sondy. Zadania w kolejce czekają na maszynę bez zużywania prób; korekta nie pomija LanguageTool ani modelu redakcji. | ZAG-03, ZAG-01 | zaimplementowane |
| WYM-N-11 | Jakość użytkowa | `jakoscWyszukiwania` | Jakość wyszukiwania jednostek na zamrożonym zbiorze ewaluacyjnym, progi jak w teście regresji (tests/integration/test_retrieval_regression.py): retriever hybrydowy (bge-m3 + BM25), pytanie eksperta jako zapytanie, k = 4. Dodatkowo żadna główna metryka nie spada o więcej niż tolerancjaRegresji poniżej zapisanej linii bazowej. | ZAG-08 | — |
| WYM-N-12 | Jakość użytkowa | `dostepnoscInterfejsu` | Interfejs dostępny według WCAG. | ZAG-03 | propozycja |

## Wymagania eksploatacyjne (poza widokami modelu) (2)

| ID | Obszar | Nazwa | Wymaganie | Potrzeby | Status |
|---|---|---|---|---|---|
| WYM-N-09 | Eksploatacja | `dostepnosc` | Dostępność usługi w okresie zbierania danych. Zależy od dwóch maszyn: VM (aplikacja) i komputera właściciela (modele) - bez niego zgłoszenia i decyzje czekają (WYM-N-08). | ZAG-09 | — |
| WYM-N-10 | Eksploatacja | `kopieZapasoweBazy` | Codzienna kopia bazy, przechowywana 7 dni; także po starcie wyłączonej na noc VM. | ZAG-06, ZAG-09 | zaimplementowane |
