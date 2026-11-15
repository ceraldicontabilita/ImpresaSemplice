# Ceraldi Group srl — riepilogo tributi, crediti e documenti mancanti

Preparato il 15/11/2026. Nel gestionale: viste `tributi_riepilogo`, `attese_mancanti`, tabelle `crediti_fascicoli`, `crediti_f24_fonti`, `ravvedimenti_proposti`, avvisi di tipo `ravvedimento_tributo`. Ogni documento citato si apre dalla scheda protocollo, riquadro «Documenti collegati».

## 1. Da fare subito (scadenzario)

| Cosa | Importo | Scadenza | Note |
|---|---|---|---|
| Addizionali e 1075 di settembre 2026 (3802, 3847, 3848, 1075) | 415,38 € + 5,77 € sanzione + 0,57 € interessi = **421,72 €** | 16/11/2026 | Ravvedimento al 1,39% (dal 17/11 al 14/01/2027); al 15/11 sarebbe 1,25% |
| Ritenute 1001 di settembre 2026 | da stabilire | 16/11/2026 | Due modelli con importi diversi; codice sanzione 8947 |
| INPS settembre 2026 (DM10 4.588,00 + CXX 2.101,80) | **6.689,80 €** + sanzioni civili | 16/11/2026 | Le sanzioni civili le calcola l'INPS o il consulente |
| DM10 di ottobre 2026 | — | 16/11/2026 | Scadenza ordinaria |
| LIPE terzo trimestre 2026 | — | 30/11/2026 | Credito IVA a fine giugno 15.747,17 € |

Le percentuali di sanzione seguono le regole in vigore dal 01/09/2024 (sanzione base 25%, 12,5% entro 90 giorni): **da far confermare dalla commercialista**.

## 2. Crediti d'imposta usati in F24 e documenti che li giustificano

| Credito | Usato in F24 | Documento | Esito |
|---|---|---|---|
| 6897 Formazione 4.0 | 61.420,35 € (2022-2023) | Relazione del revisore Amoroso sulle spese 2021 (28.630,16 €); per il 2022 solo la proforma Certifica 490 | **Parziale**: manca la relazione 2022; il credito 2021 usato (16.146,65 €) va confrontato con la misura spettante |
| 6869 Investimenti Mezzogiorno | 19.179,00 € (2020-2023) | CIM17 dell'08/09/2020: 9.040 € | **Parziale**: 9.040 € coincidono anno per anno; altri 10.139 € (anni 2021-2022) senza seconda comunicazione |
| 6817 Aree svantaggiate | 24.973,00 € (14/03/2013) | nessuno | Manca l'autorizzazione (anno 2007) |
| 6918 Adeguamento luoghi di lavoro | 2.384,00 € (2021) | nessuno | Manca la comunicazione delle spese |
| 6917 Sanificazione | 794,00 € (2021) | nessuno | Manca la comunicazione delle spese |
| 6099 Credito IVA | 33.511,16 € | dichiarazioni IVA e LIPE | Collegati 16 utilizzi su 20 (mancano le dichiarazioni fino al 2015) |
| 2003 IRES / 3800 IRAP | 10.608,25 € / 5.070,40 € | — | Da collegare alle dichiarazioni Redditi e IRAP |
| Crediti del sostituto (1627, 1631, 1701, 1704, 3796, 3797, 6781…) | — | cedolini del mese e modelli 770 | Collegati per i mesi con cedolini; mancano i cedolini prima del 2021 (bonus 1655) |

## 3. Tributi secondo il registro automatico

Il registro (`tributi_riepilogo`) conta ogni modello F24 senza quietanza. I numeri sono **lordi**: molti tributi risultano pagati con rateazioni, cartelle o compensazioni già verificate nelle analisi IVA e INPS (vedi `REGISTRO_RIORDINO.md`), e fino al 2019 vale la regola «storico pagato».

| Gruppo | 2020-2026 | Fino al 2019 |
|---|---|---|
| Non pagati secondo il registro | 66 voci, 120.130 € (INPS 96.954 €) | 294 voci, 179.177 € |
| Pagati in ritardo senza ravvedimento | 83 voci, 129.840 € pagati | 11 voci, 24.731 € |
| Pagati in ritardo con ravvedimento | 106 voci, 63.338 € pagati | — |

Dalle verifiche già fatte, i mancati versamenti certi sono pochi: INPS 08/2020, 04/2023 (620 € in meno), 06/2024, 07/2024, 11/2025 (20 €), settembre 2026; IVA febbraio e marzo 2020 (finite in cartella, oggi a zero).

## 4. Documenti mancanti

- **Attese documentali aperte**: 129 (ritenute dipendenti 82, IVA 13, tributi locali 8, crediti 6, INPS 4, IRES/IRAP 4, ritenute autonomi 4, dividendi 4, sanzioni 3, registro 1).
- **Crediti d'imposta**: seconda comunicazione CIM (Mezzogiorno 2021-2022), relazione del revisore Formazione 4.0 2022 e comunicazione al Ministero, autorizzazione 6817 (2007), comunicazioni 6917/6918.
- **Professionisti**: Panarella 2021-2022 (3.780,88 €), Ferrantini 1.500 € (05/2023), De Juliis (scarto di 118,56 € e FPR 6/24 senza bonifico), Di Pietro, Campanile, De Palma, Alabiso, Vitelli, Parlunk; Ciervo FPR 8/26 e 10/26 da verificare.
- **Assicurazioni**: ricevute Generali 2025-2026 e polizza Sessa.
- **XML da recuperare dal Cassetto fiscale**: Kimbo 0070004598 e 0070005551 (2022), Puma 188 (2025).
- **Altro**: dichiarazione IVA 2024 leggibile, LIPE rettificate 2022, verbali dividendi e CUPE, ricevute Entratel di 215 F24.
