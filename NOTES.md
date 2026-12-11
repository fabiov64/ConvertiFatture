# Note di sviluppo — ConvertiFatture

## Stato del progetto

Applicazione funzionante e compilata. Binario universale arm64 + x86_64.  
Compilare con: `make`  
Avviare con: `open ConvertiFatture.app`

---

## Decisioni tecniche rilevanti

### Separatore delle migliaia negli importi

`NSNumberFormatter` con locale `it_IT` **non aggiunge il punto delle migliaia per numeri a 4 cifre** (1.000–9.999) anche impostando `usesGroupingSeparator = YES`. Comportamento confermato su Darwin 27.x.

**Soluzione adottata:** la funzione `fmtImporto()` in `PDFGenerator.m` usa `llround()` per convertire il `double` in centesimi interi, poi inserisce il separatore `.` manualmente ogni 3 cifre con un loop C.

### Sovrapposizione importo totale

Il testo "TOTALE FATTURA" (font 22pt, `FS_TOT`) si sovrapponeva alla riga IVA precedente perché il gap prima del totale era solo 6pt — insufficiente per l'ascender del testo (≈ 16pt).

**Soluzione adottata:** in `disegnaRiepilogo()` il gap è stato portato a `FS_TOT + 6 = 28pt`. L'etichetta "TOTALE FATTURA" è centrata verticalmente rispetto all'importo grande con `y + (FS_TOT * 0.73 - FS_LAB_TOT) * 0.5`.

### Celle tabella a altezza variabile (testo su più righe)

Le celle "Causale" (Dati generali) e "Descrizione" (Beni e servizi) possono contenere testo più lungo della larghezza disponibile. Con `disegnaTestoCella` il testo veniva troncato al bordo della cella.

**Soluzione adottata:**

1. `altezzaTestoAvvolto(txt, larghezza)` — misura la larghezza della stringa su una riga con `CTLineGetTypographicBounds`. Se il testo sta in una riga sola restituisce `H_RIG` (nessun cambiamento visivo); altrimenti chiama `CTFramesetterSuggestFrameSizeWithConstraints` per calcolare l'altezza con wrapping e aggiunge il padding (`2 × PAD_V + 2`).

2. `disegnaTestoCellaH(ctx, txt, bold, align, x, yBot, w, h, ...)` — come `disegnaTestoCella` ma per celle di altezza `h`. La baseline è posizionata a `h − (H_RIG − PAD_V)` dal bordo inferiore, mantenendo lo stesso allineamento ottico del bordo superiore di una cella standard.

3. `disegnaTestoCellaMultiriga(ctx, txt, bold, x, yBot, w, h, ...)` — usa `CTFramesetterCreateFrame` + `CTFrameDraw` per distribuire il testo su più righe nell'area `[x+PAD_H, yBot+PAD_V, w−2×PAD_H, h−2×PAD_V]`.

`disegnaDatiGenerali` e `disegnaBeniServizi` calcolano ora l'altezza di ciascuna riga dinamicamente. La griglia viene disegnata manualmente (non più con `disegnaGriglia`) per gestire le altezze variabili.

### Spaziatura prima di "Totale imponibile"

Il gap tra il bordo inferiore della tabella riepilogo IVA e il testo "Totale imponibile" era di 8 pt. Con `FS_STD = 9.5 pt` l'ascender del testo (≈ 7 pt) emergeva quasi a contatto con la tabella.

**Soluzione adottata:** gap aumentato a 14 pt in `disegnaRiepilogo()`.



Generata da `FattureXMLtoPDF_AppIcon_v2.zip` con:
```
iconutil -c icns FattureXMLtoPDF_v2.iconset -o AppIcon.icns
```
Il Makefile copia `AppIcon.icns` in `Resources/`. Dichiarata in `Info.plist` con `CFBundleIconFile = AppIcon`.

---

## Versioni macOS supportate

| Contesto | Versione |
|---|---|
| Compilazione | macOS 10.15.4+ (Xcode 12 / Clang con arm64) |
| Esecuzione Intel (x86_64) | macOS 10.14+ (Mojave) |
| Esecuzione Apple Silicon (arm64) | macOS 11.0+ (Big Sur) |

---

## File del progetto

Necessari alla compilazione:

```
main.m
InvoiceParser.h / InvoiceParser.m
PDFGenerator.h / PDFGenerator.m
Info.plist
AppIcon.icns
Makefile
```

Da non includere nel repository: file XML/PDF di test, `Icone.iconset/`, `Esempio.pdf`.

---

## Possibili sviluppi futuri

- Supporto multi-pagina per fatture con molte righe (attualmente tutto su pagina singola)
- Gestione di fatture con più aliquote IVA nella sezione riepilogo
- Supporto al formato FatturaPA per la Pubblica Amministrazione (FPA12)
- Drag & drop di file XML direttamente sulla finestra
- Conversione in batch di più file contemporaneamente
