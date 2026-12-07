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
                doc /*
                 * System rozróżnia role inżyniera wiedzy (admin) i eksperta; każda operacja jest
                 * dostępna tylko dla uprawnionej roli, a użytkownik widzi tylko akcje dozwolone mu
                 * w bieżącym stanie przydziału.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/auth/dependencies.py"; }
                frame prywatnoscEksperta;
                frame kontrolaNadBazaWiedzy;
            }

            requirement <'WYM-F-02'> kontaTylkoZZaproszen : WymaganieSystemowe {
                doc /* Konto eksperta powstaje tylko z zaproszenia inżyniera wiedzy, ważnego 7 dni. */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/auth/service.py"; }
                frame kontrolaNadBazaWiedzy;
                attribute waznoscZaproszenia : DurationValue = 7 [d];
                require constraint { system.api.auth.INVITE_TTL == waznoscZaproszenia }
            }
        }

        package Winiety {
            doc /* Winiety i ich przydział. */

            requirement <'WYM-F-03'> statusyWiniet : WymaganieSystemowe {
                doc /*
                 * Winieta ma status szkic -> opublikowana -> wycofana. Opublikowanej nie edytuje się;
                 * zmiana tekstu to nowa winieta.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/vignettes/models.py"; }
                frame sladowalnosc;
            }

            requirement <'WYM-F-04'> przydzialTylkoOpublikowanych : WymaganieSystemowe {
                doc /*
                 * Przydzielić można tylko winietę opublikowaną; jedna winieta - wielu ekspertów,
                 * ekspert ma najwyżej jeden aktywny przydział do winiety.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/assignments/service.py"; }
                frame sladowalnosc;
            }
        }

        package Odpowiadanie {
            doc /* Odpowiadanie eksperta na winietę: pytania, cytaty, szkic, zgłoszenie. */

            requirement <'WYM-F-05'> odpowiadanieNaWiniete : WymaganieSystemowe {
                doc /*
                 * Ekspert widzi tekst winiety i wszystkie zadane pytania, cytuje fragmenty winiety
                 * i nadaje każdemu cytatowi kierunek (toward / away / neutral / unclear). System
                 * przyjmuje tylko kompletne zgłoszenie: odpowiedź na każde pytanie, cytaty zgodne
                 * z tekstem winiety. Przyjęte zgłoszenie się nie zmienia.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/assignments/answers.py"; }
                frame wiernoscWiedzy;
                frame malyNakladEksperta;
                frame sladowalnosc;
            }

            requirement <'WYM-F-06'> autozapisSzkicu : WymaganieSystemowe {
                doc /* Szkic odpowiedzi zapisuje się sam; zapis z nieaktualnej karty nie nadpisuje nowszego tekstu. */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/assignments/service.py"; }
                frame malyNakladEksperta;
            }
        }

        package PrzeplywPracy {
            doc /* Przepływ pracy przydziału: przejścia stanów, audyt, ponawianie. */

            requirement <'WYM-F-07'> sladAudytowy : WymaganieSystemowe {
                doc /*
                 * Przydział przechodzi przez stany przepływu pracy; każde przejście zapisuje zdarzenie
                 * audytowe (kto, co, z jakiego stanu do jakiego).
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/assignments/state_machine.py"; }
                frame sladowalnosc;
            }

            requirement <'WYM-F-08'> ponawianieNieudanychZadan : WymaganieSystemowe {
                doc /* Inżynier wiedzy ponawia nieudaną korektę, przetwarzanie lub ingestię. */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/assignments/service.py"; }
                frame ciagloscPracy;
            }
        }

        package KorektaIRecenzja {
            doc /* Korekta automatyczna sprawdzana przez autora, recenzja i decyzja. */

            requirement <'WYM-F-09'> automatycznaKorekta : WymaganieSystemowe {
                doc /*
                 * Po zgłoszeniu system poprawia pisownię, proponuje redakcję, odrzuca zdania bez treści
                 * i wiąże zdania odpowiedzi z cytatami. Autor sprawdza i może poprawić wynik przed
                 * oddaniem do recenzji.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/proofread/pipeline.py"; }
                frame malyNakladEksperta;
                frame wiernoscWiedzy;
            }

            requirement <'WYM-F-10'> recenzjaBezWplywu : WymaganieSystemowe {
                doc /*
                 * Ekspert nie widzi projektu winiety (zaplanowanych wskazówek, notatek punktacji) ani
                 * cudzych odpowiedzi na winietę, na którą sam ma jeszcze odpowiedzieć. Odpowiedzi
                 * w recenzji czyta każdy inny aktywny ekspert; otwarcie recenzji wyklucza go
                 * z przydziału tej winiety.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/reviews/access.py"; }
                frame odpowiedziBezWplywu;
            }

            requirement <'WYM-F-11'> administratorDecyduje : WymaganieSystemowe {
                doc /*
                 * Recenzenci komentują i głosują, ale tylko inżynier wiedzy decyduje, per pytanie:
                 * zatwierdza, odrzuca albo prosi o poprawki - wtedy zaczyna się nowa runda.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/reviews/service.py"; }
                frame kontrolaNadBazaWiedzy;
            }
        }

        package BazaWiedzy {
            doc /* Zasilenie, aktualizacja i zarządzanie bazą wiedzy, udostępnienie RAG kliniki. */

            requirement <'WYM-F-12'> budowaBazyWiedzy : WymaganieSystemowe {
                doc /*
                 * Zatwierdzone odpowiedzi są dzielone na jednostki wiedzy (fragment przy cytacie, cały
                 * przypadek) i zapisywane w bazie wiedzy z indeksem do wyszukiwania.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/knowledge/ingest.py"; }
                frame wiernoscWiedzy;
                frame sladowalnosc;
            }

            requirement <'WYM-F-13'> aktualizacjaWiedzy : WymaganieSystemowe {
                doc /*
                 * Inżynier wiedzy otwiera rewizję odpowiedzi, która jest w bazie wiedzy. Do czasu
                 * zapisania nowej rundy wyszukiwanie zwraca poprzednią; potem nowa ją zastępuje,
                 * a poprzednia zostaje jako historia. Odrzucenie rewizji zostawia poprzednią rundę.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/knowledge/revision.py"; }
                frame kontrolaNadBazaWiedzy;
                frame sladowalnosc;
                frame wiernoscWiedzy;
            }

            requirement <'WYM-F-14'> zarzadzanieBazaWiedzy : WymaganieSystemowe {
                doc /*
                 * Inżynier wiedzy wyszukuje jednostki w bazie wiedzy tymi samymi retrieverami co RAG
                 * kliniki (pytanie albo tekst pacjenta, k = 1..20) i usuwa jednostkę albo całą wiedzę
                 * eksperta.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/knowledge/router.py"; }
                frame kontrolaNadBazaWiedzy;
                attribute maksymalneK : Integer = 20;
            }

            requirement <'WYM-F-15'> udostepnienieBazyWiedzy : WymaganieSystemowe {
                doc /*
                 * Baza wiedzy jest dostępna dla zewnętrznego RAG przez bibliotekę expert-knowledge-rag,
                 * tylko do odczytu. Zapisuje do niej tylko system elicytacji.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "packages/expert-knowledge-rag/src/expert_knowledge_rag/store.py"; }
                frame wiedzaDlaRagKliniki;
            }
        }
    }

    // =================================================================== non-functional
    package Niefunkcjonalne {
        package BezpieczenstwoIPrywatnosc {
            doc /* Bezpieczeństwo i prywatność: modele lokalne, ochrona konta, pseudonimy, RODO, anonimowe winiety. */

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

            requirement <'WYM-N-02'> ochronaKonta : WymaganieSystemowe {
                doc /*
                 * Konto jest chronione przed zgadywaniem hasła i przejęciem sesji: najwyżej 5 nieudanych
                 * logowań przed blokadą konta na co najmniej 15 min, odpowiedź na błąd logowania nie
                 * zdradza jego przyczyny, a sesja jest ważna najwyżej 12 h.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/auth/service.py"; }
                frame prywatnoscEksperta;
                attribute maksymalnaLiczbaNieudanychLogowan : Integer = 5;
                attribute czasBlokady : DurationValue = 15 [min];
                attribute waznoscSesji : DurationValue = 12 [h];
                require constraint { system.api.auth.MAX_FAILED_LOGINS <= maksymalnaLiczbaNieudanychLogowan }
                require constraint { system.api.auth.LOCKOUT >= czasBlokady }
                require constraint { system.api.auth.session_ttl_hours <= waznoscSesji }
            }

            requirement <'WYM-N-03'> pseudonimizacja : WymaganieSystemowe {
                doc /* Zgłoszenia i baza wiedzy identyfikują eksperta pseudonimem, nie nazwiskiem. */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/assignments/service.py"; }
                frame prywatnoscEksperta;
            }

            requirement <'WYM-N-04'> usuwanieDanychRodo : WymaganieSystemowe {
                doc /*
                 * Usunięcie danych na dwóch poziomach: jedna jednostka; całe zgłoszenie lub ekspert z
                 * odpowiedziami. Ekspert z odpowiedziami: polecenie operatora `erase-expert`; konto
                 * zostaje jako pseudonim bez danych osobowych (ślad audytu). Jedna jednostka i jedno
                 * zgłoszenie: dziś tylko wycofanie z indeksu, tekst zostaje w tabelach `app`.
                 */
                @Planowane;
                @OdwolanieDoKodu { sciezka = "backend/app/users/erasure.py"; }
                frame prywatnoscEksperta;
            }

            requirement <'WYM-N-05'> anonimowaWinieta : WymaganieSystemowe {
                doc /*
                 * Tekst winiety (wypowiedzi pacjenta) nie zawiera danych pozwalających zidentyfikować
                 * pacjenta. Obowiązek inżyniera wiedzy przy pisaniu winiety; kod tego nie sprawdza.
                 */
                @Zaimplementowane;
                frame ochronaDanychPacjenta;
            }
        }

        package ModeleJezykowe {
            doc /* Modele językowe: język systemu. */

            requirement <'WYM-N-06'> jezykAngielski : WymaganieSystemowe {
                doc /*
                 * System działa w języku angielskim: interfejs, winiety i pytania, odpowiedzi ekspertów,
                 * prompty modeli, korekta (LanguageTool en-US) i baza wiedzy (stemmer i stopwords
                 * angielskie w BM25). Powód: w heurystycznej ocenie autora małe modele wielojęzyczne
                 * (Qwen) dawały na winietach trafniejsze wyniki po angielsku niż sprawdzone modele
                 * polskie Bielik i PLLuM. Porównania PL/EN na danych systemu nie wykonano.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/settings.py"; }
                frame wiernoscWiedzy;
            }
        }

        package Niezawodnosc {
            doc /* Niezawodność: kolejka zadań, odporność na brak maszyny z modelami. */

            requirement <'WYM-N-07'> niezawodnaKolejkaZadan : WymaganieSystemowe {
                doc /*
                 * Zadanie w tle wykonuje naraz najwyżej jeden worker, także gdy wiele workerów działa
                 * równolegle. Zadanie ma najwyżej 3 próby; zadanie przerwane awarią workera przejmuje
                 * inny po upływie dzierżawy (5 min).
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/jobs/queue.py"; }
                frame ciagloscPracy;
                attribute maksymalnaLiczbaProb : Integer = 3;
                attribute dzierzawa : DurationValue = 5 [min];
                require constraint { system.worker.queue.MAX_ATTEMPTS <= maksymalnaLiczbaProb }
                require constraint { system.worker.queue.LEASE == dzierzawa }
            }

            requirement <'WYM-N-08'> odpornoscNaBrakMocy : WymaganieSystemowe {
                doc /*
                 * Niedostępność komputera z modelami nie psuje pracy: żądanie, które wymagałoby modeli,
                 * jest odrzucane z listą braków, zanim cokolwiek się zmieni (przydział zostaje w swoim
                 * stanie), w czasie nie dłuższym niż limit sondy. Zadania w kolejce czekają na maszynę
                 * bez zużywania prób; korekta nie pomija LanguageTool ani modelu redakcji.
                 */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "backend/app/compute.py"; }
                frame malyNakladEksperta;
                frame wiernoscWiedzy;
                attribute limitCzasuSondy : DurationValue = 3 [s];
                attribute maksymalnyWiekSondy : DurationValue = 30 [s];
                require constraint { system.api.compute.TIMEOUT <= limitCzasuSondy }
                require constraint { system.api.compute.API_TRUSTS <= maksymalnyWiekSondy }
            }
        }

        package Eksploatacja {
            doc /*
             * Eksploatacja: dostępność i kopie zapasowe. Dotyczą wdrożenia (VM, docker compose),
             * nie logiki systemu; są w modelu, ale poza widokami do pracy.
             */

            requirement <'WYM-N-09'> dostepnosc : WymaganieSystemowe {
                doc /*
                 * Dostępność usługi w okresie zbierania danych. Zależy od dwóch maszyn: VM (aplikacja)
                 * i komputera właściciela (modele) - bez niego zgłoszenia i decyzje czekają (WYM-N-08).
                 */
                @Zaimplementowane;
                frame ciagloscPracy;
                attribute docelowaDostepnosc : Real = 0.99;
            }

            requirement <'WYM-N-10'> kopieZapasoweBazy : WymaganieSystemowe {
                doc /* Codzienna kopia bazy, przechowywana 7 dni; także po starcie wyłączonej na noc VM. */
                @Zaimplementowane;
                @OdwolanieDoKodu { sciezka = "infra/azure/backup.sh"; }
                frame sladowalnosc;
                frame ciagloscPracy;
                attribute przechowywanie : DurationValue = 7 [d];
            }
        }

        package JakoscUzytkowa {
            doc /* Jakość użytkowa: jakość wyszukiwania, dostępność interfejsu. */

            requirement <'WYM-N-11'> jakoscWyszukiwania : WymaganieSystemowe {
                doc /*
                 * Jakość wyszukiwania jednostek na zamrożonym zbiorze ewaluacyjnym, progi jak w teście
                 * regresji (tests/integration/test_retrieval_regression.py): retriever hybrydowy
                 * (bge-m3 + BM25), pytanie eksperta jako zapytanie, k = 4. Dodatkowo żadna główna
                 * metryka nie spada o więcej niż tolerancjaRegresji poniżej zapisanej linii bazowej.
                 */
                @Zaimplementowane;
                frame wiedzaDlaRagKliniki;
                attribute k : Integer = 4;
                attribute minimalnyHitAtK : Real = 0.8;
                attribute minimalnyMrr : Real = 0.5;
                attribute minimalnyNdcgAt10 : Real = 0.4;
                attribute tolerancjaRegresji : Real = 0.02;
            }

            requirement <'WYM-N-12'> dostepnoscInterfejsu : WymaganieSystemowe {
                doc /* Interfejs dostępny według WCAG. */
                @Zaimplementowane;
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
         * Zależności wymagań funkcjonalnych (diagramy wymagań). WYM_F_xx wskazuje (`::>`) wymaganie
         * WYM-F-xx z pakietu Funkcjonalne. `B :> A` znaczy: B zakłada A, nie da się spełnić B bez
         * spełnienia A. To zależność, nie wyprowadzenie wymagania ani jego rodzaj; wtyczka rysuje ją
         * grotem specjalizacji. Podane są tylko zależności bezpośrednie.
         * Nazwy bez identyfikatora w `<...>`, bo wtyczka nie rysuje relacji do elementów,
         * które go mają. `#derivation connection` i `dependency` wtyczka nie rysuje wcale.
         */
        ref requirement WYM_F_01 ::> dostepWgRol { doc /* Role i dozwolone akcje. */ }
        ref requirement WYM_F_02 ::> kontaTylkoZZaproszen :> WYM_F_01 { doc /* Konto eksperta tylko z zaproszenia. */ }
        ref requirement WYM_F_03 ::> statusyWiniet { doc /* Status winiety: szkic, opublikowana, wycofana. */ }
        ref requirement WYM_F_04 ::> przydzialTylkoOpublikowanych :> WYM_F_03 :> WYM_F_02 { doc /* Przydział tylko opublikowanej winiety. */ }
        ref requirement WYM_F_05 ::> odpowiadanieNaWiniete :> WYM_F_04 { doc /* Pytania, cytaty z kierunkiem, kompletne i niezmienne zgłoszenie. */ }
        ref requirement WYM_F_06 ::> autozapisSzkicu :> WYM_F_05 { doc /* Szkic zapisuje się sam. */ }
        ref requirement WYM_F_07 ::> sladAudytowy :> WYM_F_04 { doc /* Zdarzenie audytowe przy każdym przejściu. */ }
        ref requirement WYM_F_08 ::> ponawianieNieudanychZadan :> WYM_F_07 { doc /* Ponowienie nieudanego zadania. */ }
        ref requirement WYM_F_09 ::> automatycznaKorekta :> WYM_F_05 { doc /* Korekta po zgłoszeniu, sprawdzana przez autora. */ }
        ref requirement WYM_F_10 ::> recenzjaBezWplywu :> WYM_F_09 { doc /* Recenzja bez wpływu na odpowiedzi. */ }
        ref requirement WYM_F_11 ::> administratorDecyduje :> WYM_F_10 :> WYM_F_01 { doc /* Decyzja inżyniera wiedzy per pytanie. */ }
        ref requirement WYM_F_12 ::> budowaBazyWiedzy :> WYM_F_11 { doc /* Zatwierdzone odpowiedzi w bazie wiedzy. */ }
        ref requirement WYM_F_13 ::> aktualizacjaWiedzy :> WYM_F_12 { doc /* Rewizja wiedzy w bazie. */ }
        ref requirement WYM_F_14 ::> zarzadzanieBazaWiedzy :> WYM_F_12 { doc /* Wyszukiwanie i usuwanie wiedzy. */ }
        ref requirement WYM_F_15 ::> udostepnienieBazyWiedzy :> WYM_F_12 { doc /* Odczyt bazy przez RAG kliniki. */ }
    }

    // =================================================================== przypadki użycia -> wymagania
    package RealizacjaWymagan {
        doc /*
         * Który przypadek użycia doprecyzowuje które wymaganie (#refinement: przypadek użycia
         * jest dokładniejszym opisem wymagania, jak «refine» w SysML 1.x). Wymagania przekrojowe
         * (WYM-F-07 i większość niefunkcjonalnych) nie mają tu powiązań: spełniają je elementy
         * struktury (Spelnianie).
         */
        private import ModelingMetadata::*;
        private import KontekstElicytacji::PrzypadkiUzycia::**;

        // konto
        #refinement dependency PrzyjmijZaproszenie to kontaTylkoZZaproszen;
        #refinement dependency ZalogujSie to dostepWgRol;
        #refinement dependency ZalogujSie to ochronaKonta;

        // ekspert
        #refinement dependency OdpowiedzNaWiniete to odpowiadanieNaWiniete;
        #refinement dependency OdpowiedzNaWiniete to recenzjaBezWplywu;
        #refinement dependency CytujFragmenty to odpowiadanieNaWiniete;
        #refinement dependency ZapiszSzkic to autozapisSzkicu;
        #refinement dependency ZglosOdpowiedzi to odpowiadanieNaWiniete;
        #refinement dependency ZglosOdpowiedzi to pseudonimizacja;
        #refinement dependency ZglosOdpowiedzi to odpornoscNaBrakMocy;
        #refinement dependency KorektaAutomatyczna to automatycznaKorekta;
        #refinement dependency KorektaAutomatyczna to odpornoscNaBrakMocy;
        #refinement dependency SprawdzKorekte to automatycznaKorekta;

        // recenzent
        #refinement dependency RecenzujOdpowiedzi to recenzjaBezWplywu;
        #refinement dependency SkomentujOdpowiedz to administratorDecyduje;
        #refinement dependency ZaglosujNaOdpowiedz to administratorDecyduje;

        // inżynier wiedzy
        #refinement dependency PrzygotujWiniete to statusyWiniet;
        #refinement dependency PrzygotujWiniete to anonimowaWinieta;
        #refinement dependency ZaprosIPrzydzielEksperta to kontaTylkoZZaproszen;
        #refinement dependency ZaprosIPrzydzielEksperta to przydzialTylkoOpublikowanych;
        #refinement dependency RozstrzygnijRecenzje to administratorDecyduje;
        #refinement dependency RozstrzygnijRecenzje to odpornoscNaBrakMocy;
        #refinement dependency ZasilenieBazyWiedzy to budowaBazyWiedzy;
        #refinement dependency PonowNieudaneZadanie to ponawianieNieudanychZadan;
        #refinement dependency PonowNieudaneZadanie to odpornoscNaBrakMocy;
        #refinement dependency ZarzadzajBazaWiedzy to zarzadzanieBazaWiedzy;
        #refinement dependency ZaktualizujWiedze to aktualizacjaWiedzy;
        #refinement dependency UsunDaneEksperta to usuwanieDanychRodo;
    }

    // =================================================================== satisfy
    package Spelnianie {
        doc /*
         * Który element struktury (08_Struktura, 03_Kontekst) spełnia wymaganie. Korzeniem ścieżek
         * jest kontekstKliniki; system elicytacji to kontekstKliniki.hosting.system.
         * Bez `satisfy`: WYM-N-09 (dostępność zależy od dwóch maszyn, nie od jednego elementu),
         * WYM-N-11 (weryfikuje ewaluacja, nie element struktury), WYM-N-12 (do uzupełnienia),
         * WYM-N-04 (planowane), WYM-N-05 (obowiązek inżyniera wiedzy, nie kodu), WYM-N-06 (język
         * dotyczy całego systemu: interfejsu, danych i modeli, nie jednego elementu).
         */

        // ---- API
        satisfy dostepWgRol by kontekstKliniki.hosting.system.api.auth;
        satisfy kontaTylkoZZaproszen by kontekstKliniki.hosting.system.api.auth;
        satisfy ochronaKonta by kontekstKliniki.hosting.system.api.auth;
        satisfy statusyWiniet by kontekstKliniki.hosting.system.api.vignettes;
        satisfy przydzialTylkoOpublikowanych by kontekstKliniki.hosting.system.api.assignments;
        satisfy odpowiadanieNaWiniete by kontekstKliniki.hosting.system.api.assignments;
        satisfy autozapisSzkicu by kontekstKliniki.hosting.system.api.assignments;
        satisfy ponawianieNieudanychZadan by kontekstKliniki.hosting.system.api.assignments;
        satisfy pseudonimizacja by kontekstKliniki.hosting.system.api.assignments;
        satisfy recenzjaBezWplywu by kontekstKliniki.hosting.system.api.assignments;
        satisfy sladAudytowy by kontekstKliniki.hosting.system.api.assignments.state_machine;
        satisfy automatycznaKorekta by kontekstKliniki.hosting.system.api.proofread;
        satisfy recenzjaBezWplywu by kontekstKliniki.hosting.system.api.reviews;
        satisfy administratorDecyduje by kontekstKliniki.hosting.system.api.reviews;
        satisfy zarzadzanieBazaWiedzy by kontekstKliniki.hosting.system.api.knowledge;
        satisfy aktualizacjaWiedzy by kontekstKliniki.hosting.system.api.assignments;
        satisfy odpornoscNaBrakMocy by kontekstKliniki.hosting.system.api.compute;

        // ---- worker
        satisfy automatycznaKorekta by kontekstKliniki.hosting.system.worker.handlers.proofread;
        satisfy budowaBazyWiedzy by kontekstKliniki.hosting.system.worker.handlers.process;
        satisfy budowaBazyWiedzy by kontekstKliniki.hosting.system.worker.handlers.ingest;
        satisfy aktualizacjaWiedzy by kontekstKliniki.hosting.system.worker.handlers.ingest;
        satisfy niezawodnaKolejkaZadan by kontekstKliniki.hosting.system.worker.queue;
        satisfy odpornoscNaBrakMocy by kontekstKliniki.hosting.system.worker.compute;

        // ---- baza danych, baza wiedzy, modele, hosting
        satisfy odpowiadanieNaWiniete by kontekstKliniki.hosting.system.db;   // zgłoszenie niezmienne
        satisfy udostepnienieBazyWiedzy by kontekstKliniki.hosting.bazaWiedzy;
        satisfy modeleLokalne by kontekstKliniki.lokalnyLlm;
        satisfy kopieZapasoweBazy by kontekstKliniki.hosting;
    }
}
