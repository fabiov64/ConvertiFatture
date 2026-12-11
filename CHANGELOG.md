# Storia del progetto — ConvertiFatture

## Sessione 1 — Progettazione e prima implementazione

### Requisiti iniziali

L'obiettivo era realizzare un'applicazione macOS nativa in Objective-C (superset del C) capace di convertire file XML nel formato **FatturaPA v1.2** (standard dell'Agenzia delle Entrate / SdI) in documenti PDF graficamente curati, senza dipendenze esterne.

Requisiti principali:
- Applicazione nativa macOS (Cocoa/AppKit)
- Binario universale: arm64 (Apple Silicon) + x86_64 (Intel)
- Nessuna libreria di terze parti — solo framework di sistema
- Interfaccia grafica con selezione file XML, bottone di conversione e uscita
- PDF salvato nella stessa cartella del file XML sorgente
- Layout grafico conforme a un documento di riferimento (`Esempio.pdf`)
- Nessun testo "FACSIMILE DIMOSTRATIVO" nel PDF generato
- Commenti e documentazione in italiano

### Struttura del codice

Il progetto fu organizzato in tre moduli principali:

**`InvoiceParser.h/.m`** — parsing dell'XML FatturaPA  
Usa `NSXMLParser` (parser SAX di sistema) con una pila di elementi (`NSMutableArray<NSString*>`) per disambiguare elementi con lo stesso nome che appaiono in contesti diversi dell'XML (ad esempio `Denominazione` e `Indirizzo` sono presenti sia in `CedentePrestatore` che in `CessionarioCommittente`). I dati estratti vengono memorizzati in una struct C (`FatturaData`) allocata con `calloc` — il chiamante è responsabile di liberarla con `free`.

**`PDFGenerator.h/.m`** — generazione del PDF  
Usa Core Graphics (Quartz 2D) per il disegno di forme, linee e rettangoli, e Core Text per la composizione tipografica. Il documento è in formato A4 (595 × 842 pt) con margini da 50 pt. Le funzioni di disegno sono organizzate su tre livelli: primitive di basso livello (`riempireRettangolo`, `disegnaLinea`, `disegnaTesto`), gestione celle (`disegnaTestoCella` con clipping per l'overflow) e sezioni (`disegnaIntestazione`, `disegnaCessionario`, ecc.).

**`main.m`** — interfaccia grafica  
Crea programmaticamente una finestra NSWindow (580 × 215 pt) con una vista intestazione personalizzata, un campo testo di sola lettura per il percorso del file, i bottoni "Sfoglia…", "Converti" (inizialmente disabilitato) e "Esci". Usa `NSOpenPanel` filtrato per `.xml` e `NSWorkspace` per aprire il PDF generato.

### Problemi risolti nella prima sessione

- **Disambiguazione XML:** elementi identici in contesti diversi risolti con una pila di elementi aperti; `pilaContiene:` verifica il contesto prima di assegnare i valori.
- **Celle con testo unito (merge):** la riga "Causale" nei dati generali unisce le colonne 2–4; ottenuto disegnando i separatori verticali selettivamente solo per le righe che li richiedono.
- **Overflow del testo nelle celle:** ogni `disegnaTestoCella` usa `CGContextSaveGState` / `CGContextClipToRect` / `CGContextRestoreGState` per troncare il testo al bordo della cella.
- **Partita IVA:** il formato "IT00000000000" richiede la concatenazione di `IdPaese` e `IdCodice`, che nell'XML si trovano in elementi separati. Aggiunti i campi `cedenteIdPaese` / `cessionarioIdPaese` alla struct e al parser.
- **Codice destinatario SdI:** si trova nel blocco `DatiTrasmissione` (non in `CessionarioCommittente`); aggiunto il campo `codiceDestinatario` e il relativo parsing.
- **Formato IBAN:** l'XML non contiene spazi; aggiunta la funzione `fmtIBAN()` che inserisce uno spazio ogni 4 caratteri.
- **Warning del compilatore:** risolti tutti — argomenti inutilizzati (`argc`/`argv`), funzioni non utilizzate rimosse, `allowedFileTypes` (deprecata) isolata con `#pragma clang diagnostic`, `NSTextAlignment` undefined risolto aggiungendo `#import <AppKit/AppKit.h>` in `PDFGenerator.m`.


---

## Sessione 2 — Correzioni e icona

### Separatore delle migliaia negli importi

`NSNumberFormatter` con locale `it_IT`, anche con `usesGroupingSeparator = YES` e `groupingSize = 3` esplicitamente impostati, **non inserisce il punto delle migliaia per numeri a 4 cifre** (1.000–9.999). Il comportamento è stato verificato: il separatore compare solo da 10.000 in su. Si tratta di un quirk del locale `it_IT` su macOS (il punto per i 4 cifre è considerato opzionale secondo alcune convenzioni tipografiche italiane, ma non è accettabile in un documento fiscale).

**Soluzione:** la funzione `fmtImporto()` è stata riscritta in C puro. Converte il `double` in centesimi interi con `llround()` (evitando errori di arrotondamento floating-point), poi costruisce la parte intera con un loop che inserisce il separatore `.` ogni 3 cifre, e aggiunge la parte decimale separata da `,`.

### Sovrapposizione dell'importo totale

Il blocco "TOTALE FATTURA" si sovrapponeva visivamente alla riga IVA precedente. Causa: il gap tra il separatore orizzontale e la baseline del testo grande (22 pt) era impostato a soli 6 pt, mentre l'ascender del testo (≈ 16 pt) superava il separatore verso l'alto.

**Soluzione:** il gap è stato portato a `FS_TOT + 6 = 28 pt`. L'etichetta "TOTALE FATTURA" è stata riposizionata centrando la sua altezza rispetto al testo grande: `y + (FS_TOT × 0.73 − FS_LAB_TOT) × 0.5`.

### Icona dell'applicazione

Aggiunta l'icona fornita dall'utente (file `FattureXMLtoPDF_AppIcon_v2.zip`, contenente un `.iconset` con risoluzioni da 16×16 a 512×512 @2x). Convertita in `AppIcon.icns` con `iconutil`. Il Makefile è stato aggiornato per copiare il file in `Resources/`; `Info.plist` è stato aggiornato con la chiave `CFBundleIconFile`.

---

## Sessione 3 — Celle multiriga e spaziatura

### Causale e descrizioni troncate

Le stringhe lunghe nei campi "Causale" (sezione Dati generali) e "Descrizione" (sezione Beni e servizi) venivano troncate al bordo destro della cella, perché `disegnaTestoCella` usava un clipping rect fisso senza wrapping.

**Soluzione:** aggiunte tre funzioni in `PDFGenerator.m`:

- `altezzaTestoAvvolto(txt, larghezza)` — calcola l'altezza necessaria per contenere il testo con wrapping nella larghezza indicata. Se il testo sta su una riga sola restituisce `H_RIG` (nessun impatto visivo); altrimenti usa `CTFramesetterSuggestFrameSizeWithConstraints` per l'altezza reale con wrapping.
- `disegnaTestoCellaH(...)` — variante di `disegnaTestoCella` per celle di altezza variabile con testo su una riga, posizionato in alto.
- `disegnaTestoCellaMultiriga(...)` — disegna testo avvolto su più righe tramite `CTFramesetterCreateFrame` + `CTFrameDraw`.

Le funzioni `disegnaDatiGenerali` e `disegnaBeniServizi` calcolano ora l'altezza di ogni riga dinamicamente e disegnano la griglia manualmente (anziché con `disegnaGriglia`) per gestire righe di altezza diversa.

### Spaziatura prima di "Totale imponibile"

La riga di testo "Totale imponibile" appariva attaccata al bordo inferiore della tabella riepilogo IVA. Il gap era di soli 8 pt, insufficiente per separare visivamente il testo (ascender ≈ 7 pt) dalla tabella.

**Soluzione:** gap aumentato da 8 pt a 14 pt in `disegnaRiepilogo()`.

