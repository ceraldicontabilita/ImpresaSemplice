# Registro storico

Per un nuovo intervento conserva il riscontro e le verifiche nella pull request o nel commit associato. Usa il [passaggio operativo](HANDOFF.md) quando cambia un lavoro ancora aperto.

La documentazione precedente è consultabile nella revisione Git [del 2 dicembre 2026](https://github.com/ceraldicontabilita/ImpresaSemplice/tree/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs). Quella revisione contiene i testi originali, le anteprime e le verifiche di allora. Usala per ricostruire una decisione o una prova specifica.

| Materiale | Riferimento |
| --- | --- |
| Cronologia del riordino | [Registro completo](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/REGISTRO_RIORDINO.md) |
| Anteprime, struttura delle cartelle, censimenti, analisi del cestino e script | [Indice precedente](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/INDICE.md) |
| Mappa delle pagine e audit | [Audit vecchio e nuovo](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md) · [Pagine da realizzare](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/PAGINE_DA_REALIZZARE.md) |
| Regole e confronti del vecchio gestionale | [Regole precedenti](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/AGENT_RULES.md) · [Estratti delle logiche](https://github.com/ceraldicontabilita/ImpresaSemplice/tree/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/logiche_vecchio) |
| Attività implementate e riscontri | [Passaggio di consegne precedente](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/HANDOFF.md) |
| Promemoria e quesiti fiscali storici | [Promemoria](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/PROMEMORIA_APERTI.md) · [Quesiti al commercialista](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/ELENCO_PER_COMMERCIALISTA.md) · [Riepilogo tributi](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/RIEPILOGO_TRIBUTI_E_DOCUMENTI.md) |
| Prove storiche di impaginazione | [Primo collaudo](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/REGOLA_SPAZIO_PAGINE.md) |

### 10/12/2026 — Regole di dominio senza nomi del vecchio programma

Dai nove file in `regole/` sono stati tolti 222 nomi tecnici che non esistono nel codice né nel database `qswbzkfyphpzivjogthe` (funzioni, tabelle, colonne, valori fissi e testo di funzioni, viste, vincoli e job verificati il 10/12/2026): funzioni e moduli Python, endpoint FastAPI, operatori MongoDB, costanti e variabili d'ambiente. Le regole restano uguali; gli stati sono scritti in parole. Il testo con i nomi vecchi è nella [revisione precedente](https://github.com/ceraldicontabilita/ImpresaSemplice/tree/fa98246/docs/regole).

| Regola archiviata | Regola vigente |
| --- | --- |
| Fisco, fascicolo dividendi: «un movimento da export CSV/XLSX è provvisorio» | Fa fede l'estratto ufficiale o la lista movimenti dell'home banking ([banca](AGENT_RULES.md#banca-pagamenti-e-riconciliazione)) |

### 10/12/2026 — Regole comuni allineate all'architettura attuale

| Regola archiviata | Testo storico | Regola vigente |
| --- | --- | --- |
| Riferimenti al backend Python: `Decimal`, router e DTO, `except Exception`, `correlation_id`, event loop, endpoint `DELETE /fatture/all` | [Regole comuni prima del 10/12](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/b15ed18/docs/AGENT_RULES.md) | [Architettura, dato mancante, errori e log](AGENT_RULES.md#architettura) |
| Rimozioni con funzioni nominate (`rimuovi_f24_con_collegamenti`, `CascadeOperations.delete_fattura_cascade`, `rimuovi_busta_paga_con_collegamenti`) e tabelle `f24_rimossi`, `buste_paga_rimosse`, inesistenti nel progetto | [Regole comuni prima del 10/12](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/b15ed18/docs/AGENT_RULES.md#nessuna-cancellazione-della-storia) | [Nessuna cancellazione della storia](AGENT_RULES.md#nessuna-cancellazione-della-storia) |
| Stato dei lavori lunghi in `sistema_stato` (tabella inesistente) | [Regole comuni prima del 10/12](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/b15ed18/docs/AGENT_RULES.md#idempotenza-e-retry) | [Idempotenza e retry](AGENT_RULES.md#idempotenza-e-retry) |
| Dare/avere «da dicembre 2022» in banca, con rinvio al vecchio §6 | [Banca prima del 10/12](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/b15ed18/docs/regole/banca.md) | [Partitario per persona](AGENT_RULES.md#partitario-dareavere) |

### 03/12/2026 — Riordino delle regole operative

| Regola archiviata | Testo storico | Regola vigente |
| --- | --- | --- |
| Liste movimenti trattate come provvisorie | [Movimenti bancari e decisioni del 6 novembre](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/5409fd518d28fb82ce751afc8b11b4a8113872e2/docs/AGENT_RULES.md#movimenti-bancari) | [Prova bancaria e saldo certificato](AGENT_RULES.md#banca-pagamenti-e-riconciliazione) |
| Taglio dello storico HR e abbinamenti fra cedolini e singoli bonifici | [Regole HR precedenti](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/5409fd518d28fb82ce751afc8b11b4a8113872e2/docs/AGENT_RULES.md#stipendio-pagamento-e-prova) | [Partitario per persona](AGENT_RULES.md#personale-cedolini-e-paghe) |
| Pulsante Salva anche per i metadati semplici | [Vecchi passaggi di consegne](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/5409fd518d28fb82ce751afc8b11b4a8113872e2/docs/AGENT_RULES.md#12-regole-dai-vecchi-passaggi-di-consegne-portate-qui-il-16112026) | [Salvataggio nell'interfaccia](AGENT_RULES.md#semplicità-duso) |
| Percorsi Python, vecchi servizi, istruzioni di collaudo e riepiloghi datati | [Testo integrale prima del riordino](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/5409fd518d28fb82ce751afc8b11b4a8113872e2/docs/AGENT_RULES.md) | [Regole comuni e domini](AGENT_RULES.md) |

### 02/12/2026 — Catalogo Menu unificato

Catalogo unico da Qromo e ricette vendibili. Vetrina confluita nel filtro prezzi, raggruppamento delle varianti e writer prezzi condiviso. Due sovrapposizioni di sfogliatelle mignon ricondotte alla scheda Qromo. Migrazione `20261202050742_menu_catalogo_unico_prezzi_varianti.sql` applicata e verificata.
