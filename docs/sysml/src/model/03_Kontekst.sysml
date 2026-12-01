package KontekstElicytacji {
    doc /*
     * Kontekst systemu i przypadki użycia.
     *   SystemyZewnetrzne - wszystko poza granicą systemu elicytacji (RAG kliniki, baza wiedzy,
     *                       lokalne modele, hosting)
     *   kontekstKliniki   - diagram kontekstu: klinika, która ma własny RAG po dokumentach
     *                       medycznych, a system elicytacji go dopełnia wiedzą ekspercką;
     *                       korzeń drzewa części dla `satisfy` i torów procesu (`perform`)
     *   PrzypadkiUzycia   - przypadki użycia systemu elicytacji (bez korzystania z wiedzy,
     *                       które należy do RAG kliniki)
         */

    private import BibliotekaElicytacji::*;
    private import InteresariuszeElicytacji::Interesariusze::*;
    private import StrukturaElicytacji::Kontenery::SystemElicytacji;
    private import StrukturaElicytacji::Porty::*;
    private import ProcesElicytacji::procesBiznesowy;

    // =================================================================== external systems
    package SystemyZewnetrzne {
        part def BazaWiedzyEksperckiej {
            doc /*
             * Baza wiedzy: schemat `chips` w PostgreSQL z pgvector (jednostki wiedzy, cytaty, zdania,
             * wektory bge-m3 i BM25). Zapisuje do niej tylko system elicytacji (ingest, usuwanie);
             * RAG kliniki tylko czyta. Fizycznie ta sama instancja PostgreSQL co schemat `app`
             * systemu, ale to osobny, publiczny kontrakt danych.
             */
            @OdwolanieDoKodu { sciezka = "backend/migrations/versions/0014_initial.py"; }
            port zapis : PortSql;
            port odczyt : PortSql;
        }

        part def RagKliniki {
            doc /*
             * Samodzielny system kliniki, poza granicą systemu elicytacji: RAG po dokumentach
             * medycznych kliniki. Może dołączyć bibliotekę expert-knowledge-rag (retrievery
             * ExpertQuestionRetriever, PatientTextRetriever) i czytać bazę wiedzy, tylko do odczytu.
             */
            @Propozycja;
            @OdwolanieDoKodu { sciezka = "packages/expert-knowledge-rag"; }
            port wiedza : ~PortSql;
            port llm : ~PortOllama;
        }

        part def DokumentyMedyczne {
            doc /* Dokumenty medyczne kliniki (wytyczne, procedury, dokumentacja), zindeksowane przez RAG kliniki. */
        }

        part def LokalnyLlm :> Aktor {
            doc /*
             * Lokalne modele na komputerze właściciela z GPU, osiągalne z serwera tylko przez sieć
             * Tailscale; bywa wyłączony (wtedy działa bramka mocy, Compute). Ollama: qwen3.5:9b
             * (klasyfikator, redakcja), bge-m3 (osadzanie). LanguageTool: pisownia i gramatyka (en-US).
             */
            @OdwolanieDoKodu { sciezka = "docker-compose.yml"; }
            port ollama : PortOllama;
            port languagetool : PortLanguageTool;
        }

        part def Hosting {
            doc /*
             * Maszyna wirtualna Azure (Standard_B2s, 4 GB, Ubuntu), docker compose: Caddy (TLS)
             * -> nginx (frontend) -> API, worker, PostgreSQL; obrazy z ghcr.io. Z internetu tylko
             * porty 80 i 443; SSH i wdrożenie przez Tailscale; codzienna kopia bazy. Szczegóły
             * wdrożenia są poza modelem (notes/azure-setup-guide.md).
             */
            @OdwolanieDoKodu { sciezka = "infra/azure/docker-compose.yml"; }
        }
    }

    private import SystemyZewnetrzne::*;

    // =================================================================== system context
    part kontekstKliniki {
        doc /*
         * Kontekst: samodzielna klinika z własnym RAG po dokumentach medycznych. System elicytacji
         * zbiera wiedzę od ekspertów i zapisuje ją do bazy wiedzy; RAG kliniki czyta ją obok
         * dokumentów medycznych. Granica systemu = hosting.system.
         * Części osób wykonują kroki procesu biznesowego (`perform` = tory diagramu czynności).
         */

        part pacjent : Pacjent {
            perform procesBiznesowy.zebranieWypowiedziPacjenta;
        }
        part inzynierWiedzy : InzynierWiedzy {
            perform procesBiznesowy.zebranieWypowiedziPacjenta;
            perform procesBiznesowy.elicytacja.przygotujWiniete;
            perform procesBiznesowy.elicytacja.przydzielEksperta;
            perform procesBiznesowy.elicytacja.rozstrzygnij;
        }
        part ekspert : Ekspert[1..*] {
            perform procesBiznesowy.elicytacja.odpowiedzNaWiniete;
            perform procesBiznesowy.elicytacja.zglosOdpowiedzi;
            perform procesBiznesowy.elicytacja.sprawdzKorekte;
            perform procesBiznesowy.elicytacja.oddajDoRecenzji;
        }
        part recenzent : Recenzent[0..*] {
            doc /* Inny ekspert w roli recenzenta tej samej sesji. */
            perform procesBiznesowy.elicytacja.recenzja;
        }
        part klinicysta : Klinicysta[1..*] {
            perform procesBiznesowy.wykorzystanieWKlinice.zadajPytanie;
            perform procesBiznesowy.wykorzystanieWKlinice.przeczytajOdpowiedz;
        }

        part hosting : Hosting {
            part system : SystemElicytacji {
                perform procesBiznesowy.elicytacja.korektaAutomatyczna;
                perform procesBiznesowy.elicytacja.zbudujJednostki;
                perform procesBiznesowy.elicytacja.wgrajDoBazyWiedzy;
            }
            part bazaWiedzy : BazaWiedzyEksperckiej;
        }

        part ragKliniki : RagKliniki {
            perform procesBiznesowy.wykorzystanieWKlinice.szukajWDokumentachMedycznych;
            perform procesBiznesowy.wykorzystanieWKlinice.szukajWBazieWiedzy;
            perform procesBiznesowy.wykorzystanieWKlinice.wygenerujOdpowiedz;
        }
        part dokumentyMedyczne : DokumentyMedyczne;
        part lokalnyLlm : LokalnyLlm;

        // ---------------------------------------------------- osoby
        connection wypowiedziPacjenta connect pacjent to inzynierWiedzy {
            doc /* Pośrednio: wypowiedzi pacjenta stają się tekstem winiety (poza systemem). */
        }
        connect inzynierWiedzy to hosting.system.web;
        connect ekspert to hosting.system.web;
        connect recenzent to hosting.system.web;
        connect klinicysta to ragKliniki;

        // ---------------------------------------------------- baza wiedzy: zapis tylko z systemu, odczyt z RAG kliniki
        flow zapisWiedzy of InstrukcjaSql from hosting.system.wiedza.instrukcja to hosting.bazaWiedzy.zapis.instrukcja {
            doc /* Ingest jednostek, usuwanie wiedzy, przeliczanie BM25 (worker i API). */
        }
        flow odczytWiedzy of InstrukcjaSql from ragKliniki.wiedza.instrukcja to hosting.bazaWiedzy.odczyt.instrukcja {
            doc /*
             * RAG kliniki pyta bazę wiedzy przez expert-knowledge-rag (ExpertKnowledgeStore),
             * w transakcjach READ ONLY; jednostki wiedzy (WierszeSql) wracają tą samą drogą.
             */
        }
        connect ragKliniki to dokumentyMedyczne;

        // ---------------------------------------------------- lokalne modele
        flow of ZapytanieModelu from hosting.system.ollama.zapytanie to lokalnyLlm.ollama.zapytanie;
        flow of ZapytanieModelu from hosting.system.languagetool.zapytanie to lokalnyLlm.languagetool.zapytanie;
        flow ragDoLlm of ZapytanieModelu from ragKliniki.llm.zapytanie to lokalnyLlm.ollama.zapytanie {
            doc /* RAG kliniki może generować odpowiedzi tym samym lokalnym modelem albo własnym. */
            @Propozycja;
        }
    }

    // =================================================================== use cases
    package PrzypadkiUzycia {
        doc /*
         * Przypadki użycia systemu elicytacji (podmiot: SystemElicytacji). Korzystanie z wiedzy
         * (pytania klinicysty) należy do RAG kliniki i nie jest przypadkiem użycia tego systemu.
         * LokalnyLlm jest aktorem drugorzędnym przypadków wykonywanych przez zadania w tle.
         * Podpakiet = jeden diagram uc: w panelu wtyczki widok Case wybiera się po pakiecie.
         */

        package PrzypadkiEksperta {
            doc /* Diagram uc: ekspert i recenzent (konto, odpowiadanie na winietę, sprawdzenie korekty, recenzja). */

            // ----------------------------------------------------- konto
            use case def PrzyjmijZaproszenie {
                doc /* POST /auth/accept-invite: link z zaproszenia (ważny 7 dni) jest jednorazowy. */
                subject system : SystemElicytacji;
                actor ekspert : Ekspert;
                objective { doc /* Założyć konto z zaproszenia inżyniera wiedzy i ustawić hasło. */ }
            }

            use case def ZalogujSie {
                doc /*
                 * Wykonuje ekspert albo inżynier wiedzy. POST /auth/login, /auth/logout; po 5 nieudanych
                 * próbach blokada na 15 min, sesja ważna 12 h.
                 */
                subject system : SystemElicytacji;
                actor ekspert : Ekspert[0..1];
                actor inzynierWiedzy : InzynierWiedzy[0..1];
                objective { doc /* Zalogować się i pracować w swojej roli (admin albo expert). */ }
            }

            // ----------------------------------------------------- ekspert: odpowiedzi w sesji elicytacji
            use case def OdpowiedzNaWiniete {
                doc /*
                 * Część sesji elicytacji (przydziału) wykonywana przez eksperta: czyta winietę (tekst
                 * pacjenta) i odpowiada naraz na wszystkie zadane pytania (Q1-Q6), cytując jej fragmenty.
                 * Stany: przydzielony -> odpowiadanie (start) -> korekta (submit).
                 */
                subject system : SystemElicytacji;
                actor ekspert : Ekspert;
                objective { doc /* Zgłosić komplet odpowiedzi z cytatami z winiety. */ }
                include use case cytujFragmenty : CytujFragmenty;
                include use case zapiszSzkic : ZapiszSzkic;
                include use case zglosOdpowiedzi : ZglosOdpowiedzi;
            }

            use case def CytujFragmenty {
                subject system : SystemElicytacji;
                actor ekspert : Ekspert;
                objective { doc /* Zaznaczyć fragment winiety (chip [n]) i nadać mu kierunek. */ }
            }

            use case def ZapiszSzkic {
                subject system : SystemElicytacji;
                actor ekspert : Ekspert;
                objective { doc /* Autozapis szkicu z kontrolą wersji (409 draft_conflict). */ }
            }

            use case def ZglosOdpowiedzi {
                subject system : SystemElicytacji;
                actor ekspert : Ekspert;
                objective { doc /* Zgłosić komplet odpowiedzi; zgłoszenie (Submission) jest niezmienne. */ }
                include use case korektaAutomatyczna : KorektaAutomatyczna;
            }

            use case def KorektaAutomatyczna {
                doc /* Zadanie proofread w workerze: korekta -> sprawdzanieKorekty. */
                subject system : SystemElicytacji;
                actor llm : LokalnyLlm;
                objective { doc /* Poprawić pisownię, zredagować odpowiedzi, powiązać zdania z cytatami. */ }
            }

            use case def SprawdzKorekte {
                doc /* Stan sprawdzanieKorekty; kończy się submit_for_review (-> recenzja). */
                subject system : SystemElicytacji;
                actor ekspert : Ekspert;
                objective { doc /* Sprawdzić i poprawić teksty po korekcie i powiązania zdań z cytatami, oddać do recenzji. */ }
            }

            // ----------------------------------------------------- recenzent
            use case def RecenzujOdpowiedzi {
                doc /* Otwarcie recenzji jest jawne i wyklucza recenzenta z przydziału tej winiety. */
                subject system : SystemElicytacji;
                actor recenzent : Recenzent;
                objective { doc /* Przeczytać i przedyskutować odpowiedzi kolegi. */ }
                include use case skomentujOdpowiedz : SkomentujOdpowiedz;
                include use case zaglosujNaOdpowiedz : ZaglosujNaOdpowiedz;
            }

            use case def SkomentujOdpowiedz {
                subject system : SystemElicytacji;
                actor recenzent : Recenzent;
                objective { doc /* Skomentować odpowiedź (support / challenge / question). */ }
            }

            use case def ZaglosujNaOdpowiedz {
                subject system : SystemElicytacji;
                actor recenzent : Recenzent;
                objective { doc /* Zagłosować za albo przeciw odpowiedzi na pytanie (approve / disapprove). */ }
            }
        }

        package PrzypadkiInzynieraWiedzy {
            doc /* Diagram uc: inżynier wiedzy (winiety, przydziały, decyzje, baza wiedzy). */

            use case def PrzygotujWiniete {
                subject system : SystemElicytacji;
                actor inzynierWiedzy : InzynierWiedzy;
                objective { doc /* Napisać winietę (tekst pacjenta, streszczenie, pytania), opublikować ją albo wycofać; zmienić tekst przez kopię jako nową winietę. */ }
            }

            use case def ZaprosIPrzydzielEksperta {
                subject system : SystemElicytacji;
                actor inzynierWiedzy : InzynierWiedzy;
                objective { doc /* Zaprosić eksperta (link ważny 7 dni), przydzielić mu opublikowaną winietę (najwyżej raz), w razie potrzeby anulować przydział. */ }
            }

            use case def RozstrzygnijRecenzje {
                doc /* answer-decisions: approve -> przetwarzanie, request_changes -> sprawdzanieKorekty (nowa runda), reject -> odrzucony. */
                subject system : SystemElicytacji;
                actor inzynierWiedzy : InzynierWiedzy;
                objective { doc /* Zdecydować o każdej odpowiedzi: zatwierdzić, odesłać do poprawy albo odrzucić. */ }
                include use case zasilenieBazyWiedzy : ZasilenieBazyWiedzy;
            }

            use case def ZasilenieBazyWiedzy {
                doc /* Zadania process i ingest w workerze: przetwarzanie -> ingestia -> wBazieWiedzy. */
                subject system : SystemElicytacji;
                actor llm : LokalnyLlm;
                objective { doc /* Pociąć zatwierdzone odpowiedzi na jednostki wiedzy, osadzić je (bge-m3) i zapisać w bazie wiedzy. */ }
            }

            use case def ZaktualizujWiedze {
                doc /*
                 * Rewizja: wBazieWiedzy -> sprawdzanieKorekty (nowa runda). Ekspert poprawia odpowiedzi
                 * w SprawdzKorekte, dalej recenzja i decyzja jak przed ingestią; odrzucenie rewizji
                 * wraca do wBazieWiedzy z poprzednią rundą w bazie.
                 */
                subject system : SystemElicytacji;
                actor inzynierWiedzy : InzynierWiedzy;
                objective { doc /* Na prośbę eksperta albo z własnej inicjatywy otworzyć rewizję odpowiedzi, które są w bazie wiedzy; po decyzji nowa wersja zastępuje poprzednią, a odrzucenie poprawki ją zostawia. */ }
                include use case rozstrzygnijRecenzje : RozstrzygnijRecenzje;
            }

            use case def PonowNieudaneZadanie {
                subject system : SystemElicytacji;
                actor inzynierWiedzy : InzynierWiedzy;
                objective { doc /* Ponowić nieudaną korektę, przetwarzanie lub ingestię (retry). */ }
            }

            use case def ZarzadzajBazaWiedzy {
                subject system : SystemElicytacji;
                actor inzynierWiedzy : InzynierWiedzy;
                objective { doc /* Przejrzeć i przeszukać jednostki wiedzy, także zastąpione w rewizji i usunięte; usunąć jednostkę albo całą wiedzę eksperta, przeliczyć BM25. */ }
            }

            use case def UsunDaneEksperta {
                doc /* WYM-N-10. Szerzej niż ZarzadzajBazaWiedzy: także zgłoszenia i konto. Zaimplementowane dla całego eksperta (`erase-expert`); jedna jednostka i jedno zgłoszenie jeszcze nie. */
                @Planowane;
                subject system : SystemElicytacji;
                actor inzynierWiedzy : InzynierWiedzy;
                objective { doc /* Na żądanie eksperta (RODO) usunąć jedną jednostkę albo całe zgłoszenie lub eksperta z odpowiedziami. */ }
            }
        }
    }
}
