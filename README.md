# ConvertiFatture

Applicazione macOS per la conversione di **Fatture Elettroniche** dal formato XML (FatturaPA v1.2 — Agenzia delle Entrate / SdI) in un documento **PDF** graficamente curato.

---

## Caratteristiche

- Interfaccia grafica nativa macOS (AppKit / Cocoa)
- Navigazione file con pannello standard di macOS, filtrato per `.xml`
- Conversione senza dipendenze esterne (solo framework di sistema)
- Binario universale: **arm64** (Apple Silicon) + **x86_64** (Intel)
- Il PDF viene salvato nella stessa cartella del file XML sorgente
- Layout A4 con sezioni: intestazione, dati anagrafici, tabella voci, totali IVA, pagamento

---

## Requisiti

| Elemento | Versione minima |
|---|---|
| macOS (Intel) | 10.14 Mojave |
| macOS (Apple Silicon) | 11.0 Big Sur |
| Xcode Command Line Tools | 14 o superiore |

Per installare gli strumenti da riga di comando:
```
xcode-select --install
```

---

## Compilazione

Dalla cartella del progetto:

```bash
make
```

Questo crea il bundle `ConvertiFatture.app` nella cartella corrente.

**Avvio diretto:**
```bash
make run
```

**Pulizia:**
```bash
make clean
```

---

## Struttura del progetto

```
ConvertiFatture/
├── main.m                              # Punto di ingresso e interfaccia grafica (AppDelegate)
├── InvoiceParser.h / InvoiceParser.m   # Analisi XML FatturaPA → struttura C FatturaData
├── PDFGenerator.h / PDFGenerator.m     # Generazione PDF (Core Graphics + Core Text)
├── Info.plist                          # Metadati del bundle macOS
├── Makefile                            # Sistema di build
└── facsimile_fattura_elettronica.xml   # File di esempio (Agenzia delle Entrate)
```

---

## Utilizzo

1. Avviare `ConvertiFatture.app`
2. Cliccare **Sfoglia…** e selezionare il file XML della fattura
3. Cliccare **Converti** (si attiva solo dopo la selezione)
4. Il PDF viene creato nella stessa cartella del file XML
5. Cliccare **Apri PDF** per visualizzarlo direttamente in Anteprima

---

## Formato XML supportato

Il programma supporta il tracciato **FatturaPA versione 1.2** (`FPR12`) emesso dal Sistema di Interscambio (SdI) dell'Agenzia delle Entrate.

Elementi riconosciuti:

| Sezione XML | Dati estratti |
|---|---|
| `CedentePrestatore` | Ragione sociale, indirizzo, P.IVA, C.F. |
| `CessionarioCommittente` | Ragione sociale, indirizzo, P.IVA, C.F. |
| `DatiGeneraliDocumento` | Tipo doc, numero, data, importo totale, causale |
| `DettaglioLinee` | Numero, descrizione, quantità, prezzi, aliquota IVA |
| `DatiRiepilogo` | Imponibile, imposta per aliquota |
| `DatiPagamento` | Modalità, scadenza, importo, IBAN |

Limiti strutturali (modificabili in `InvoiceParser.h`):

| Costante | Valore | Significato |
|---|---|---|
| `MAX_LINEE_FATTURA` | 100 | Massimo righe di dettaglio |
| `MAX_RIEPILOGHI_IVA` | 20 | Massimo aliquote IVA distinte |
| `MAX_PAGAMENTI` | 10 | Massimo scadenze di pagamento |

---

## Layout del PDF

Pagina A4 (595 × 842 pt), margini 45 pt.

| Sezione | Contenuto |
|---|---|
| Intestazione | Tipo e numero fattura, data, divisa (sfondo blu navy) |
| Anagrafica | Cedente e cessionario in due colonne |
| Tabella | Righe beni/servizi con colonne: N., Descrizione, Qtà, P.Unit., Totale, IVA% |
| Totali | Imponibile e IVA per aliquota, totale complessivo |
| Note | Causale del documento (se presente) |
| Pagamento | Modalità, IBAN, data scadenza |

---

## Architettura del codice

Il progetto è scritto in **Objective-C** (superset di C), compilato con Clang.
Non sono utilizzate librerie di terze parti: tutto si basa su framework inclusi in macOS.

| Framework | Utilizzo |
|---|---|
| `Foundation` | Stringhe, array, parser XML (`NSXMLParser`) |
| `Cocoa / AppKit` | Finestra, bottoni, pannello file (`NSOpenPanel`) |
| `CoreGraphics` | Contesto PDF, rettangoli, linee |
| `CoreText` | Rendering del testo nel PDF (`CTLine`, `CTFont`) |

---

## Licenza

Progetto ad uso privato.
