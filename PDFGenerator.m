/*
 * PDFGenerator.m
 * ConvertiFatture
 *
 * Generazione del documento PDF tramite Core Graphics e Core Text.
 *
 * Layout pagina A4 (595 × 842 pt, margini 50 pt):
 *
 *   ┌──────────────────────────────────────────────────────┐
 *   │  ROSSI SERVIZI S.R.L.             FATTURA            │  Intestazione
 *   │  Via Roma, 25 – ...               N. 1/2026 · ...    │
 *   ├──────────────────────────────────────────────────────┤
 *   │  CESSIONARIO / COMMITTENTE                           │
 *   │  BIANCHI COMMERCIO S.R.L.                            │
 *   ├──────────────────────────────────────────────────────┤
 *   │  DATI GENERALI DEL DOCUMENTO                         │  Tabella 4 colonne
 *   ├──────────────────────────────────────────────────────┤
 *   │  BENI E SERVIZI                                       │  Tabella 5 colonne
 *   ├──────────────────────────────────────────────────────┤
 *   │  RIEPILOGO IVA E TOTALI                              │  Tabella + totali
 *   │                                TOTALE FATTURA € ...  │
 *   ├──────────────────────────────────────────────────────┤
 *   │  DATI DI PAGAMENTO                                   │  Tabella 4 colonne
 *   └──────────────────────────────────────────────────────┘
 *
 * Colori:
 *   Blu sezione  #2855A0  — separatori e titoli
 *   Grigio cella #EAEAEA  — sfondo celle intestazione tabella
 *   Grigio testo #222222  — testo principale
 *   Grigio light #666666  — testo secondario
 */

#import "PDFGenerator.h"
#import <AppKit/AppKit.h>
#import <CoreText/CoreText.h>
#import <CoreGraphics/CoreGraphics.h>

/* ============================================================
   Costanti di layout
   ============================================================ */

#define PDF_X          50.0           /* margine sinistro */
#define PDF_W         495.0           /* larghezza contenuto (595 - 2×50) */
#define PDF_ALTO      792.0           /* y iniziale (842 - 50) */
#define PDF_LARGHEZZA 595.0
#define PDF_ALTEZZA   842.0
#define H_RIG          20.0           /* altezza standard riga tabella */
#define PAD_H           5.0           /* padding orizzontale celle */
#define PAD_V           5.5           /* baseline dal bordo inferiore cella */

/* Colore blu sezioni */
#define BLU_R   0.157
#define BLU_G   0.333
#define BLU_B   0.627

/* Sfondo celle intestazione/etichetta */
#define SFTH_R  0.918
#define SFTH_G  0.918
#define SFTH_B  0.918

/* Colore bordi tabella */
#define BRD_R   0.698
#define BRD_G   0.698
#define BRD_B   0.698

/* Colore testo principale */
#define TXT_R   0.133
#define TXT_G   0.133
#define TXT_B   0.133

/* Colore testo secondario */
#define TXT2_R  0.400
#define TXT2_G  0.400
#define TXT2_B  0.400

/* Nomi font */
#define F_REG   CFSTR("HelveticaNeue")
#define F_BLD   CFSTR("HelveticaNeue-Bold")
#define F_BIT   CFSTR("HelveticaNeue-BoldItalic")

/* Dimensioni font */
#define FS_STD    9.5    /* testo corpo tabelle */
#define FS_SML    8.0    /* testo piccolo (piè pagina) */
#define FS_LBL    8.5    /* etichette sezioni */
#define FS_NOM   11.0    /* ragione sociale cedente */
#define FS_FAT   26.0    /* "FATTURA" */
#define FS_NUM   10.5    /* numero e data fattura */
#define FS_TOT   22.0    /* importo totale */
#define FS_LAB_TOT 11.0  /* etichetta TOTALE FATTURA */

/* ============================================================
   Primitivi di disegno
   ============================================================ */

static void riempireRettangolo(CGContextRef ctx,
                               CGFloat x, CGFloat y, CGFloat w, CGFloat h,
                               CGFloat r, CGFloat g, CGFloat b) {
    CGContextSetRGBFillColor(ctx, r, g, b, 1.0);
    CGContextFillRect(ctx, CGRectMake(x, y, w, h));
}

static void disegnaLinea(CGContextRef ctx,
                         CGFloat x1, CGFloat y1, CGFloat x2, CGFloat y2,
                         CGFloat r, CGFloat g, CGFloat b, CGFloat sp) {
    CGContextSetRGBStrokeColor(ctx, r, g, b, 1.0);
    CGContextSetLineWidth(ctx, sp);
    CGContextMoveToPoint(ctx, x1, y1);
    CGContextAddLineToPoint(ctx, x2, y2);
    CGContextStrokePath(ctx);
}

/*
 * Disegna testo con la baseline in (x, y) — allineato a sinistra.
 */
static void disegnaTesto(CGContextRef ctx,
                         NSString *txt, CGFloat x, CGFloat y,
                         CFStringRef nomeFont, CGFloat dim,
                         CGFloat r, CGFloat g, CGFloat b) {
    if (!txt.length) return;
    CTFontRef f    = CTFontCreateWithName(nomeFont, dim, NULL);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comp[] = { r, g, b, 1.0 };
    CGColorRef c   = CGColorCreate(cs, comp);
    CGColorSpaceRelease(cs);
    NSDictionary *attr = @{
        (__bridge id)kCTFontAttributeName:            (__bridge id)f,
        (__bridge id)kCTForegroundColorAttributeName: (__bridge id)c,
    };
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:txt attributes:attr];
    CTLineRef ln = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
    CGContextSetTextMatrix(ctx, CGAffineTransformIdentity);
    CGContextSetTextPosition(ctx, x, y);
    CTLineDraw(ln, ctx);
    CFRelease(ln); CGColorRelease(c); CFRelease(f);
}

/*
 * Disegna testo allineato a destra: il bordo destro del testo tocca rightX.
 */
static void disegnaTestoDx(CGContextRef ctx,
                           NSString *txt, CGFloat rightX, CGFloat y,
                           CFStringRef nomeFont, CGFloat dim,
                           CGFloat r, CGFloat g, CGFloat b) {
    if (!txt.length) return;
    CTFontRef f    = CTFontCreateWithName(nomeFont, dim, NULL);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comp[] = { r, g, b, 1.0 };
    CGColorRef c   = CGColorCreate(cs, comp);
    CGColorSpaceRelease(cs);
    NSDictionary *attr = @{
        (__bridge id)kCTFontAttributeName:            (__bridge id)f,
        (__bridge id)kCTForegroundColorAttributeName: (__bridge id)c,
    };
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:txt attributes:attr];
    CTLineRef ln = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
    CGFloat lw = CTLineGetTypographicBounds(ln, NULL, NULL, NULL);
    CGContextSetTextMatrix(ctx, CGAffineTransformIdentity);
    CGContextSetTextPosition(ctx, rightX - lw, y);
    CTLineDraw(ln, ctx);
    CFRelease(ln); CGColorRelease(c); CFRelease(f);
}

/* ============================================================
   Primitivi tabella
   ============================================================ */

/*
 * Disegna il testo di una cella con clipping al rettangolo della cella.
 * yBot: coordinata y del bordo inferiore della cella.
 */
static void disegnaTestoCella(CGContextRef ctx,
                               NSString *txt, BOOL bold, NSTextAlignment align,
                               CGFloat x, CGFloat yBot, CGFloat w,
                               CGFloat r, CGFloat g, CGFloat b) {
    if (!txt.length) return;
    CFStringRef fn = bold ? F_BLD : F_REG;
    CGFloat y_base = yBot + PAD_V;

    /* Clipping per evitare sconfinamento dalla cella */
    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx, CGRectMake(x + 1, yBot, w - 2, H_RIG));

    switch (align) {
        case NSTextAlignmentRight:
            disegnaTestoDx(ctx, txt, x + w - PAD_H, y_base, fn, FS_STD, r, g, b);
            break;
        case NSTextAlignmentCenter: {
            /* Calcola larghezza per centrare */
            CTFontRef cf = CTFontCreateWithName(fn, FS_STD, NULL);
            NSDictionary *a = @{(__bridge id)kCTFontAttributeName: (__bridge id)cf};
            NSAttributedString *as = [[NSAttributedString alloc] initWithString:txt attributes:a];
            CTLineRef ln = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
            CGFloat lw = CTLineGetTypographicBounds(ln, NULL, NULL, NULL);
            CFRelease(ln); CFRelease(cf);
            disegnaTesto(ctx, txt, x + (w - lw) / 2.0, y_base, fn, FS_STD, r, g, b);
            break;
        }
        default:
            disegnaTesto(ctx, txt, x + PAD_H, y_base, fn, FS_STD, r, g, b);
    }
    CGContextRestoreGState(ctx);
}

/*
 * Disegna la griglia di una tabella con nCol colonne e nRig righe.
 * xs[]: coordinate x di inizio di ciascuna colonna
 * ws[]: larghezze di ciascuna colonna
 * yTop: coordinata y del bordo superiore della tabella
 */
static void disegnaGriglia(CGContextRef ctx,
                            const CGFloat xs[], const CGFloat ws[], int nCol,
                            CGFloat yTop, int nRig) {
    CGFloat totW = 0;
    for (int i = 0; i < nCol; i++) totW += ws[i];
    CGFloat yBot = yTop - nRig * H_RIG;

    CGContextSetRGBStrokeColor(ctx, BRD_R, BRD_G, BRD_B, 1.0);
    CGContextSetLineWidth(ctx, 0.5);

    /* Bordo esterno */
    CGContextStrokeRect(ctx, CGRectMake(xs[0], yBot, totW, nRig * H_RIG));

    /* Linee orizzontali interne */
    for (int r = 1; r < nRig; r++) {
        CGFloat y = yTop - r * H_RIG;
        CGContextMoveToPoint(ctx, xs[0], y);
        CGContextAddLineToPoint(ctx, xs[0] + totW, y);
    }

    /* Linee verticali interne */
    CGFloat xc = xs[0];
    for (int c = 0; c < nCol - 1; c++) {
        xc += ws[c];
        CGContextMoveToPoint(ctx, xc, yBot);
        CGContextAddLineToPoint(ctx, xc, yTop);
    }
    CGContextStrokePath(ctx);
}

/* ============================================================
   Celle a altezza variabile (testo su più righe)
   ============================================================ */

/*
 * Misura l'altezza di cella necessaria per contenere txt avvolto su più righe
 * nella colonna larga `larghezza` pt.  Restituisce H_RIG se il testo è breve
 * abbastanza da stare su una riga sola.
 */
static CGFloat altezzaTestoAvvolto(NSString *txt, CGFloat larghezza) {
    if (!txt.length) return H_RIG;
    CTFontRef f = CTFontCreateWithName(F_REG, FS_STD, NULL);
    NSDictionary *attr = @{(__bridge id)kCTFontAttributeName: (__bridge id)f};
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:txt attributes:attr];
    /* Prima verifica se il testo sta su una sola riga */
    CTLineRef ln = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
    CGFloat lw = CTLineGetTypographicBounds(ln, NULL, NULL, NULL);
    CFRelease(ln);
    if (lw <= larghezza - 2*PAD_H) {
        CFRelease(f);
        return H_RIG;
    }
    /* Testo più largo: calcola l'altezza reale con wrapping */
    CTFramesetterRef fs = CTFramesetterCreateWithAttributedString(
        (__bridge CFAttributedStringRef)as);
    CGSize size = CTFramesetterSuggestFrameSizeWithConstraints(
        fs, CFRangeMake(0, 0), NULL,
        CGSizeMake(larghezza - 2*PAD_H, CGFLOAT_MAX), NULL);
    CFRelease(fs); CFRelease(f);
    return MAX(H_RIG, ceil(size.height) + 2*PAD_V + 2);
}

/*
 * Disegna una singola riga di testo in una cella di altezza h (allineata in
 * alto, stessa posizione visiva di disegnaTestoCella in una cella H_RIG).
 */
static void disegnaTestoCellaH(CGContextRef ctx,
                                NSString *txt, BOOL bold, NSTextAlignment align,
                                CGFloat x, CGFloat yBot, CGFloat w, CGFloat h,
                                CGFloat r, CGFloat g, CGFloat b) {
    if (!txt.length) return;
    CFStringRef fn = bold ? F_BLD : F_REG;
    /* Baseline alla stessa distanza dal bordo superiore di una cella H_RIG */
    CGFloat y_base = yBot + h - (H_RIG - PAD_V);

    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx, CGRectMake(x + 1, yBot, w - 2, h));

    switch (align) {
        case NSTextAlignmentRight:
            disegnaTestoDx(ctx, txt, x + w - PAD_H, y_base, fn, FS_STD, r, g, b);
            break;
        case NSTextAlignmentCenter: {
            CTFontRef cf = CTFontCreateWithName(fn, FS_STD, NULL);
            NSDictionary *a = @{(__bridge id)kCTFontAttributeName: (__bridge id)cf};
            NSAttributedString *as = [[NSAttributedString alloc] initWithString:txt attributes:a];
            CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
            CGFloat lw = CTLineGetTypographicBounds(line, NULL, NULL, NULL);
            CFRelease(line); CFRelease(cf);
            disegnaTesto(ctx, txt, x + (w - lw) / 2.0, y_base, fn, FS_STD, r, g, b);
            break;
        }
        default:
            disegnaTesto(ctx, txt, x + PAD_H, y_base, fn, FS_STD, r, g, b);
    }
    CGContextRestoreGState(ctx);
}

/*
 * Disegna testo avvolto su più righe in una cella di altezza h tramite
 * CTFrameDraw. Usare solo quando h > H_RIG (testo lungo che non sta su una
 * riga). Per testo breve usare disegnaTestoCella o disegnaTestoCellaH.
 */
static void disegnaTestoCellaMultiriga(CGContextRef ctx,
                                        NSString *txt, BOOL bold,
                                        CGFloat x, CGFloat yBot, CGFloat w, CGFloat h,
                                        CGFloat r, CGFloat g, CGFloat b) {
    if (!txt.length) return;
    CTFontRef f = CTFontCreateWithName(bold ? F_BLD : F_REG, FS_STD, NULL);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comp[] = {r, g, b, 1.0};
    CGColorRef c = CGColorCreate(cs, comp);
    CGColorSpaceRelease(cs);
    NSDictionary *attr = @{
        (__bridge id)kCTFontAttributeName:            (__bridge id)f,
        (__bridge id)kCTForegroundColorAttributeName: (__bridge id)c,
    };
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:txt attributes:attr];
    CTFramesetterRef framesetter = CTFramesetterCreateWithAttributedString(
        (__bridge CFAttributedStringRef)as);
    /* Area testo con padding su tutti i lati */
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathAddRect(path, NULL, CGRectMake(x + PAD_H, yBot + PAD_V,
                                         w - 2*PAD_H, h - 2*PAD_V));
    CTFrameRef frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, NULL);
    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx, CGRectMake(x + 1, yBot, w - 2, h));
    CTFrameDraw(frame, ctx);
    CGContextRestoreGState(ctx);
    CFRelease(frame); CGPathRelease(path);
    CFRelease(framesetter); CGColorRelease(c); CFRelease(f);
}

/* ============================================================
   Funzioni di formattazione
   ============================================================ */

/* Formatta un importo in stile italiano: 1.234,56 (il locale it_IT di macOS
   non inserisce il punto delle migliaia per numeri a 4 cifre, quindi si usa
   una funzione C che inserisce il separatore manualmente). */
static NSString *fmtImporto(double v) {
    /* Arrotonda ai centesimi ed evita "-0,00" */
    long long cents = llround(v * 100.0);
    if (cents < 0) cents = -cents; /* importi fattura sono sempre positivi */
    long long intPart = cents / 100;
    int       decPart = (int)(cents % 100);

    /* Costruisci la parte intera con separatore migliaia "." */
    char intBuf[32], outBuf[48];
    snprintf(intBuf, sizeof(intBuf), "%lld", intPart);
    NSInteger len = (NSInteger)strlen(intBuf);
    NSInteger firstGroup = len % 3;
    if (firstGroup == 0) firstGroup = 3;
    NSInteger pos = 0;
    for (NSInteger i = 0; i < firstGroup; i++) outBuf[pos++] = intBuf[i];
    for (NSInteger i = firstGroup; i < len; i++) {
        if ((i - firstGroup) % 3 == 0) outBuf[pos++] = '.';
        outBuf[pos++] = intBuf[i];
    }
    outBuf[pos] = '\0';

    char final[64];
    snprintf(final, sizeof(final), "%s,%02d", outBuf, decPart);
    return [NSString stringWithUTF8String:final];
}

static NSString *fmtImportoEuro(double v) {
    return [NSString stringWithFormat:@"€ %@", fmtImporto(v)];
}

static NSString *fmtData(const char *iso) {
    NSString *s = [NSString stringWithUTF8String:iso ?: ""];
    if (s.length != 10) return s;
    NSArray *p = [s componentsSeparatedByString:@"-"];
    return (p.count == 3) ? [NSString stringWithFormat:@"%@/%@/%@", p[2], p[1], p[0]] : s;
}

/* Formatta l'IBAN in gruppi di 4 caratteri: "IT00X..." → "IT00 X000 ..." */
static NSString *fmtIBAN(const char *iban) {
    NSString *raw = [[NSString stringWithUTF8String:iban ?: ""]
                     stringByReplacingOccurrencesOfString:@" " withString:@""];
    NSMutableString *out = [NSMutableString string];
    for (NSUInteger i = 0; i < raw.length; i++) {
        if (i > 0 && i % 4 == 0) [out appendString:@" "];
        [out appendString:[raw substringWithRange:NSMakeRange(i, 1)]];
    }
    return out;
}

static NSString *descTipoDoc(const char *cod) {
    static NSDictionary *m = nil;
    if (!m) m = @{@"TD01":@"Fattura", @"TD02":@"Acconto su fattura",
                  @"TD03":@"Acconto su parcella", @"TD04":@"Nota di credito",
                  @"TD05":@"Nota di debito", @"TD06":@"Parcella",
                  @"TD16":@"Integrazione RC", @"TD17":@"Autofattura servizi estero",
                  @"TD18":@"Integrazione intracomunitaria", @"TD24":@"Fattura differita",
                  @"TD25":@"Fattura differita (art.21)", @"TD27":@"Autoconsumo"};
    NSString *k = [NSString stringWithUTF8String:cod ?: ""];
    return m[k] ?: k;
}

static NSString *descModalita(const char *cod) {
    static NSDictionary *m = nil;
    if (!m) m = @{@"MP01":@"Contanti", @"MP02":@"Assegno",
                  @"MP03":@"Assegno circolare", @"MP04":@"Contanti Tesoreria",
                  @"MP05":@"Bonifico", @"MP06":@"Vaglia cambiario",
                  @"MP08":@"Carta di pagamento", @"MP09":@"RID",
                  @"MP12":@"RIBA", @"MP13":@"MAV",
                  @"MP19":@"SEPA Direct Debit", @"MP20":@"SEPA DD CORE",
                  @"MP21":@"SEPA DD B2B"};
    NSString *k = [NSString stringWithUTF8String:cod ?: ""];
    return m[k] ?: k;
}

static NSString *descRegimeFiscale(const char *cod) {
    static NSDictionary *m = nil;
    if (!m) m = @{@"RF01":@"Ordinario", @"RF02":@"Contribuenti minimi",
                  @"RF04":@"Agricoltura", @"RF17":@"IVA per cassa",
                  @"RF18":@"Altro", @"RF19":@"Forfettario"};
    NSString *k = [NSString stringWithUTF8String:cod ?: ""];
    return m[k] ?: k;
}

/*
 * Costruisce la denominazione dell'anagrafica (ragione sociale o Nome Cognome).
 */
static NSString *denominazione(const char *den, const char *nome, const char *cog) {
    NSString *d = [NSString stringWithUTF8String:den  ?: ""];
    NSString *n = [NSString stringWithUTF8String:nome ?: ""];
    NSString *c = [NSString stringWithUTF8String:cog  ?: ""];
    if (d.length) return d;
    if (n.length || c.length)
        return [[n stringByAppendingString:@" "] stringByAppendingString:c];
    return @"—";
}

/*
 * Costruisce l'indirizzo completo su una riga: "Via Roma, 25 – 20121 Milano (MI)"
 */
static NSString *indirizzo(const char *via, const char *civ,
                            const char *cap, const char *com, const char *prov) {
    NSMutableString *s = [NSMutableString string];
    NSString *v = [NSString stringWithUTF8String:via  ?: ""];
    NSString *n = [NSString stringWithUTF8String:civ  ?: ""];
    NSString *a = [NSString stringWithUTF8String:cap  ?: ""];
    NSString *o = [NSString stringWithUTF8String:com  ?: ""];
    NSString *p = [NSString stringWithUTF8String:prov ?: ""];
    if (v.length) [s appendString:v];
    if (n.length) [s appendFormat:@", %@", n];
    if (a.length || o.length) {
        [s appendString:@" – "];  /* – (trattino lungo) */
        if (a.length) [s appendFormat:@"%@ ", a];
        [s appendString:o];
        if (p.length) [s appendFormat:@" (%@)", p];
    }
    return s;
}

/* ============================================================
   Separatori e etichette di sezione
   ============================================================ */

/*
 * Disegna una linea separatrice blu e restituisce la y dopo la linea + gap.
 * Parametro y: posizione del bordo superiore della linea.
 */
static CGFloat disegnaSepar(CGContextRef ctx, CGFloat y) {
    disegnaLinea(ctx, 0, y, PDF_LARGHEZZA, y, BLU_R, BLU_G, BLU_B, 0.8);
    return y - 1 - 9;   /* 1pt linea + 9pt spazio sotto */
}

/*
 * Disegna l'etichetta corsiva blu di intestazione sezione.
 * Parametro y: top disponibile; restituisce y dopo l'etichetta + gap.
 */
static CGFloat disegnaEtichetta(CGContextRef ctx, NSString *titolo, CGFloat y) {
    disegnaTesto(ctx, titolo,
                 PDF_X, y - FS_LBL - 1,
                 F_BIT, FS_LBL,
                 BLU_R, BLU_G, BLU_B);
    return y - FS_LBL - 1 - 6;   /* testo + gap sotto */
}

/* ============================================================
   Sezione 1: Intestazione (cedente a sinistra, FATTURA a destra)
   ============================================================ */

static CGFloat disegnaIntestazione(CGContextRef ctx, const FatturaData *f, CGFloat y) {

    /* Colonna destra: titolo "FATTURA" (o tipo documento) */
    NSString *tipoDoc = descTipoDoc(f->tipoDocumento);
    disegnaTestoDx(ctx, [tipoDoc uppercaseString],
                   PDF_X + PDF_W, y - FS_FAT * 0.14,  /* allineamento ottico */
                   F_BLD, FS_FAT,
                   BLU_R, BLU_G, BLU_B);

    NSString *numData = [NSString stringWithFormat:@"N. %s · %@",
                         f->numero, fmtData(f->data)];
    disegnaTestoDx(ctx, numData,
                   PDF_X + PDF_W, y - FS_FAT - 6,
                   F_REG, FS_NUM,
                   TXT_R, TXT_G, TXT_B);

    /* Colonna sinistra: dati cedente/prestatore */
    NSString *nomeCed = denominazione(f->cedenteDenominazione,
                                      f->cedenteNome, f->cedenteCognome);
    CGFloat yL = y - FS_NOM;
    disegnaTesto(ctx, nomeCed, PDF_X, yL, F_BLD, FS_NOM, TXT_R, TXT_G, TXT_B);

    yL -= 13;
    NSString *indiCed = indirizzo(f->cedenteIndirizzo, f->cedenteNumeroCivico,
                                  f->cedenteCAP, f->cedenteComune,
                                  f->cedenteProvincia);
    disegnaTesto(ctx, indiCed, PDF_X, yL, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);

    yL -= 12;
    if (f->cedentePartitaIVA[0]) {
        NSString *paese = [NSString stringWithUTF8String:
                           f->cedenteIdPaese[0] ? f->cedenteIdPaese : "IT"];
        disegnaTesto(ctx,
                     [NSString stringWithFormat:@"P. IVA %@%s",
                      paese, f->cedentePartitaIVA],
                     PDF_X, yL, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        yL -= 12;
    }
    if (f->cedenteCodiceFiscale[0]) {
        disegnaTesto(ctx,
                     [NSString stringWithFormat:@"C.F. %s", f->cedenteCodiceFiscale],
                     PDF_X, yL, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        yL -= 12;
    }
    if (f->cedenteRegimeFiscale[0]) {
        NSString *regime = [NSString stringWithFormat:@"Regime fiscale: %s – %@",
                            f->cedenteRegimeFiscale,
                            descRegimeFiscale(f->cedenteRegimeFiscale)];
        disegnaTesto(ctx, regime, PDF_X, yL, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        yL -= 12;
    }

    /* Ritorna il punto più basso tra la colonna sinistra e destra */
    CGFloat yDx = y - FS_FAT - 6 - FS_NUM - 8;  /* fine colonna destra + padding */
    return MIN(yL, yDx);
}

/* ============================================================
   Sezione 2: Cessionario / committente
   ============================================================ */

static CGFloat disegnaCessionario(CGContextRef ctx, const FatturaData *f, CGFloat y) {

    y = disegnaEtichetta(ctx, @"CESSIONARIO / COMMITTENTE", y);

    NSString *nomeCes = denominazione(f->cessionarioDenominazione,
                                      f->cessionarioNome, f->cessionarioCognome);
    disegnaTesto(ctx, nomeCes, PDF_X, y - FS_NOM, F_BLD, FS_NOM, TXT_R, TXT_G, TXT_B);
    y -= FS_NOM + 3;

    y -= 12;
    NSString *indiCes = indirizzo(f->cessionarioIndirizzo, f->cessionarioNumeroCivico,
                                  f->cessionarioCAP, f->cessionarioComune,
                                  f->cessionarioProvincia);
    disegnaTesto(ctx, indiCes, PDF_X, y, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);

    y -= 12;
    NSMutableString *pivaLinea = [NSMutableString string];
    if (f->cessionarioPartitaIVA[0]) {
        NSString *paese = [NSString stringWithUTF8String:
                           f->cessionarioIdPaese[0] ? f->cessionarioIdPaese : "IT"];
        [pivaLinea appendFormat:@"P. IVA %@%s", paese, f->cessionarioPartitaIVA];
    }
    if (f->cessionarioCodiceFiscale[0]) {
        if (pivaLinea.length) [pivaLinea appendString:@" · "];
        [pivaLinea appendFormat:@"C.F. %s", f->cessionarioCodiceFiscale];
    }
    if (pivaLinea.length) {
        disegnaTesto(ctx, pivaLinea, PDF_X, y, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        y -= 12;
    }
    if (f->codiceDestinatario[0]) {
        disegnaTesto(ctx,
                     [NSString stringWithFormat:@"Codice destinatario: %s",
                      f->codiceDestinatario],
                     PDF_X, y, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        y -= 12;
    }

    return y - 4;
}

/* ============================================================
   Sezione 3: Dati generali del documento
   Tabella 4 colonne, 3 righe.
   Riga 3 (Causale): colonne 2-4 unificate.
   ============================================================ */

static CGFloat disegnaDatiGenerali(CGContextRef ctx, const FatturaData *f, CGFloat y) {

    y = disegnaEtichetta(ctx, @"DATI GENERALI DEL DOCUMENTO", y);

    /* Larghezze colonne: 110 | 155 | 100 | 130 = 495 */
    const CGFloat w1 = 110, w2 = 155, w3 = 100, w4 = 130;
    const CGFloat x1 = PDF_X;
    const CGFloat x2 = x1 + w1;
    const CGFloat x3 = x2 + w2;
    const CGFloat x4 = x3 + w3;
    const CGFloat wCausale = w2 + w3 + w4;

    NSString *tipoDesc = [NSString stringWithFormat:@"%s – %@",
                          f->tipoDocumento, descTipoDoc(f->tipoDocumento)];
    NSString *divisa   = [NSString stringWithUTF8String:f->divisa[0] ? f->divisa : "EUR"];
    NSString *numero   = [NSString stringWithUTF8String:f->numero];
    NSString *data     = fmtData(f->data);
    NSString *causale  = [NSString stringWithUTF8String:f->causale[0] ? f->causale : ""];

    /* Altezza della riga Causale: espandersi se il testo va a capo */
    CGFloat h3 = altezzaTestoAvvolto(causale, wCausale);

    CGFloat yTop  = y;
    CGFloat y1Bot = yTop - H_RIG;
    CGFloat y2Bot = y1Bot - H_RIG;
    CGFloat y3Bot = y2Bot - h3;

    /* ----- Sfondo celle etichetta (grigio) ----- */
    riempireRettangolo(ctx, x1, y1Bot, w1, H_RIG, SFTH_R, SFTH_G, SFTH_B);
    riempireRettangolo(ctx, x3, y1Bot, w3, H_RIG, SFTH_R, SFTH_G, SFTH_B);
    riempireRettangolo(ctx, x1, y2Bot, w1, H_RIG, SFTH_R, SFTH_G, SFTH_B);
    riempireRettangolo(ctx, x3, y2Bot, w3, H_RIG, SFTH_R, SFTH_G, SFTH_B);
    riempireRettangolo(ctx, x1, y3Bot, w1, h3,    SFTH_R, SFTH_G, SFTH_B);

    /* ----- Testo righe 1 e 2 (singola riga) ----- */
    disegnaTestoCella(ctx, @"Tipo documento", YES, NSTextAlignmentLeft,
                      x1, y1Bot, w1, TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, tipoDesc, NO, NSTextAlignmentLeft,
                      x2, y1Bot, w2, TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"Divisa", YES, NSTextAlignmentLeft,
                      x3, y1Bot, w3, TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, divisa, NO, NSTextAlignmentLeft,
                      x4, y1Bot, w4, TXT_R, TXT_G, TXT_B);

    disegnaTestoCella(ctx, @"Numero", YES, NSTextAlignmentLeft,
                      x1, y2Bot, w1, TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, numero, NO, NSTextAlignmentLeft,
                      x2, y2Bot, w2, TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"Data", YES, NSTextAlignmentLeft,
                      x3, y2Bot, w3, TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, data, NO, NSTextAlignmentLeft,
                      x4, y2Bot, w4, TXT_R, TXT_G, TXT_B);

    /* ----- Riga 3: Causale — colonne 2-4 unificate, altezza variabile ----- */
    disegnaTestoCellaH(ctx, @"Causale", YES, NSTextAlignmentLeft,
                       x1, y3Bot, w1, h3, TXT_R, TXT_G, TXT_B);
    if (h3 > H_RIG)
        disegnaTestoCellaMultiriga(ctx, causale, NO,
                                   x2, y3Bot, wCausale, h3, TXT_R, TXT_G, TXT_B);
    else
        disegnaTestoCella(ctx, causale, NO, NSTextAlignmentLeft,
                          x2, y3Bot, wCausale, TXT_R, TXT_G, TXT_B);

    /* ----- Griglia ----- */
    CGContextSetRGBStrokeColor(ctx, BRD_R, BRD_G, BRD_B, 1.0);
    CGContextSetLineWidth(ctx, 0.5);

    /* Bordo esterno */
    CGContextStrokeRect(ctx, CGRectMake(x1, y3Bot, PDF_W, yTop - y3Bot));

    /* Linee orizzontali interne */
    CGContextMoveToPoint(ctx, x1, y1Bot);
    CGContextAddLineToPoint(ctx, x1 + PDF_W, y1Bot);
    CGContextMoveToPoint(ctx, x1, y2Bot);
    CGContextAddLineToPoint(ctx, x1 + PDF_W, y2Bot);

    /* Linea verticale col1-col2 (tutte e 3 le righe) */
    CGContextMoveToPoint(ctx, x2, y3Bot);
    CGContextAddLineToPoint(ctx, x2, yTop);

    /* Linee verticali col2-col3 e col3-col4 (solo righe 1 e 2) */
    CGContextMoveToPoint(ctx, x3, y2Bot);
    CGContextAddLineToPoint(ctx, x3, yTop);
    CGContextMoveToPoint(ctx, x4, y2Bot);
    CGContextAddLineToPoint(ctx, x4, yTop);

    CGContextStrokePath(ctx);

    return y3Bot - 5;
}

/* ============================================================
   Sezione 4: Beni e servizi
   Tabella 5 colonne: Descrizione | Quantità | P. unitario | P. totale | IVA
   ============================================================ */

static CGFloat disegnaBeniServizi(CGContextRef ctx, const FatturaData *f, CGFloat y) {

    y = disegnaEtichetta(ctx, @"BENI E SERVIZI", y);

    /* Larghezze colonne: 195 | 65 | 85 | 90 | 60 = 495 */
    const int N = 5;
    const CGFloat xs[5] = {PDF_X, PDF_X+195, PDF_X+260, PDF_X+345, PDF_X+435};
    const CGFloat ws[5] = {195, 65, 85, 90, 60};

    int nLinee = f->numLinee;

    /* Calcola l'altezza di ciascuna riga dati in base alla descrizione */
    CGFloat *rowH = calloc(nLinee > 0 ? nLinee : 1, sizeof(CGFloat));
    for (int i = 0; i < nLinee; i++) {
        NSString *desc = [NSString stringWithUTF8String:f->linee[i].descrizione ?: ""];
        rowH[i] = altezzaTestoAvvolto(desc, ws[0]);
    }

    CGFloat yTop = y;

    /* ----- Riga intestazione (grigio pieno, altezza fissa) ----- */
    for (int c = 0; c < N; c++)
        riempireRettangolo(ctx, xs[c], yTop - H_RIG, ws[c], H_RIG,
                           SFTH_R, SFTH_G, SFTH_B);

    disegnaTestoCella(ctx, @"Descrizione",    YES, NSTextAlignmentLeft,
                      xs[0], yTop-H_RIG, ws[0], TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"Quantità",        YES, NSTextAlignmentCenter,
                      xs[1], yTop-H_RIG, ws[1], TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"Prezzo unitario", YES, NSTextAlignmentRight,
                      xs[2], yTop-H_RIG, ws[2], TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"Prezzo totale",   YES, NSTextAlignmentRight,
                      xs[3], yTop-H_RIG, ws[3], TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"IVA",             YES, NSTextAlignmentCenter,
                      xs[4], yTop-H_RIG, ws[4], TXT_R, TXT_G, TXT_B);

    /* ----- Righe dati con altezza variabile ----- */
    CGFloat yRowTop = yTop - H_RIG;
    for (int i = 0; i < nLinee; i++) {
        const LineaFattura *rl = &f->linee[i];
        CGFloat rh     = rowH[i];
        CGFloat yRowBot = yRowTop - rh;

        NSString *desc = [NSString stringWithUTF8String:rl->descrizione ?: ""];
        NSString *qta  = fmtImporto(rl->quantita);
        NSString *pun  = fmtImportoEuro(rl->prezzoUnitario);
        NSString *ptot = fmtImportoEuro(rl->prezzoTotale);
        NSString *iva  = [NSString stringWithFormat:@"%.0f%%", rl->aliquotaIVA];

        /* Descrizione: multi-riga se necessario */
        if (rh > H_RIG)
            disegnaTestoCellaMultiriga(ctx, desc, NO,
                                       xs[0], yRowBot, ws[0], rh, TXT_R, TXT_G, TXT_B);
        else
            disegnaTestoCella(ctx, desc, NO, NSTextAlignmentLeft,
                              xs[0], yRowBot, ws[0], TXT_R, TXT_G, TXT_B);

        /* Colonne numeriche: testo singolo allineato in alto */
        disegnaTestoCellaH(ctx, qta,  NO, NSTextAlignmentCenter,
                           xs[1], yRowBot, ws[1], rh, TXT_R, TXT_G, TXT_B);
        disegnaTestoCellaH(ctx, pun,  NO, NSTextAlignmentRight,
                           xs[2], yRowBot, ws[2], rh, TXT_R, TXT_G, TXT_B);
        disegnaTestoCellaH(ctx, ptot, NO, NSTextAlignmentRight,
                           xs[3], yRowBot, ws[3], rh, TXT_R, TXT_G, TXT_B);
        disegnaTestoCellaH(ctx, iva,  NO, NSTextAlignmentCenter,
                           xs[4], yRowBot, ws[4], rh, TXT_R, TXT_G, TXT_B);

        yRowTop = yRowBot;
    }
    CGFloat yBot = yRowTop;

    /* ----- Griglia con righe a altezza variabile ----- */
    CGContextSetRGBStrokeColor(ctx, BRD_R, BRD_G, BRD_B, 1.0);
    CGContextSetLineWidth(ctx, 0.5);

    /* Bordo esterno */
    CGContextStrokeRect(ctx, CGRectMake(xs[0], yBot, PDF_W, yTop - yBot));

    /* Linea dopo l'intestazione */
    CGContextMoveToPoint(ctx, xs[0], yTop - H_RIG);
    CGContextAddLineToPoint(ctx, xs[0] + PDF_W, yTop - H_RIG);

    /* Linee tra le righe dati */
    CGFloat yLine = yTop - H_RIG;
    for (int i = 0; i < nLinee - 1; i++) {
        yLine -= rowH[i];
        CGContextMoveToPoint(ctx, xs[0], yLine);
        CGContextAddLineToPoint(ctx, xs[0] + PDF_W, yLine);
    }

    /* Linee verticali interne (tutta l'altezza) */
    for (int c = 1; c < N; c++) {
        CGContextMoveToPoint(ctx, xs[c], yBot);
        CGContextAddLineToPoint(ctx, xs[c], yTop);
    }

    CGContextStrokePath(ctx);

    free(rowH);
    return yBot - 5;
}

/* ============================================================
   Sezione 5: Riepilogo IVA e totali
   ============================================================ */

static CGFloat disegnaRiepilogo(CGContextRef ctx, const FatturaData *f, CGFloat y) {

    y = disegnaEtichetta(ctx, @"RIEPILOGO IVA E TOTALI", y);

    /* Tabella riepilogo: Aliquota IVA | Imponibile | Imposta — 120 | 190 | 185 = 495 */
    const int N = 3;
    const CGFloat xs[3] = {PDF_X, PDF_X+120, PDF_X+310};
    const CGFloat ws[3] = {120, 190, 185};
    int nRig = 1 + f->numRiepiloghi;

    /* Intestazione grigia */
    for (int c = 0; c < N; c++)
        riempireRettangolo(ctx, xs[c], y - H_RIG, ws[c], H_RIG,
                           SFTH_R, SFTH_G, SFTH_B);

    disegnaTestoCella(ctx, @"Aliquota IVA", YES, NSTextAlignmentLeft,
                      xs[0], y-H_RIG, ws[0], TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"Imponibile",    YES, NSTextAlignmentRight,
                      xs[1], y-H_RIG, ws[1], TXT_R, TXT_G, TXT_B);
    disegnaTestoCella(ctx, @"Imposta",       YES, NSTextAlignmentRight,
                      xs[2], y-H_RIG, ws[2], TXT_R, TXT_G, TXT_B);

    for (int i = 0; i < f->numRiepiloghi; i++) {
        const RiepilogoIVA *ri = &f->riepiloghi[i];
        CGFloat yR = y - (i + 2) * H_RIG;
        NSString *aliq = [NSString stringWithFormat:@"%.0f%%", ri->aliquota];
        disegnaTestoCella(ctx, aliq,                    NO, NSTextAlignmentLeft,
                          xs[0], yR, ws[0], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, fmtImportoEuro(ri->imponibile), NO, NSTextAlignmentRight,
                          xs[1], yR, ws[1], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, fmtImportoEuro(ri->imposta),    NO, NSTextAlignmentRight,
                          xs[2], yR, ws[2], TXT_R, TXT_G, TXT_B);
    }

    disegnaGriglia(ctx, xs, ws, N, y, nRig);

    y = y - nRig * H_RIG - 14;

    /* Totale imponibile e IVA per riga (dal riepilogo) */
    for (int i = 0; i < f->numRiepiloghi; i++) {
        const RiepilogoIVA *ri = &f->riepiloghi[i];
        NSString *labelImp = @"Totale imponibile";
        NSString *labelIVA = [NSString stringWithFormat:@"IVA %.0f%%", ri->aliquota];

        disegnaTesto(ctx, labelImp, PDF_X, y, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        disegnaTestoDx(ctx, fmtImportoEuro(ri->imponibile),
                       PDF_X + PDF_W, y, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        y -= 14;

        disegnaTesto(ctx, labelIVA, PDF_X, y, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        disegnaTestoDx(ctx, fmtImportoEuro(ri->imposta),
                       PDF_X + PDF_W, y, F_REG, FS_STD, TXT_R, TXT_G, TXT_B);
        y -= 10;
    }

    /* Separatore prima del totale complessivo */
    disegnaLinea(ctx, PDF_X, y, PDF_X + PDF_W, y, BRD_R, BRD_G, BRD_B, 0.5);
    /* Gap >= ascender del testo grande (FS_TOT * 0.75) per evitare sovrapposizioni */
    y -= FS_TOT + 6;

    /* Riga TOTALE FATTURA — importo grande a destra, etichetta centrata sull'altezza */
    CGFloat ascTot = FS_TOT * 0.73;
    disegnaTesto(ctx, @"TOTALE FATTURA",
                 PDF_X, y + (ascTot - FS_LAB_TOT) * 0.5,
                 F_BLD, FS_LAB_TOT,
                 TXT_R, TXT_G, TXT_B);
    disegnaTestoDx(ctx, fmtImportoEuro(f->importoTotaleDocumento),
                   PDF_X + PDF_W, y,
                   F_BLD, FS_TOT,
                   BLU_R, BLU_G, BLU_B);

    return y - FS_TOT * 0.3;
}

/* ============================================================
   Sezione 6: Dati di pagamento
   Tabella 4 colonne: Modalità | valore | Scadenza | valore
                      IBAN     | valore | Importo  | valore
   ============================================================ */

static CGFloat disegnaPagamento(CGContextRef ctx, const FatturaData *f, CGFloat y) {

    if (f->numPagamenti == 0) return y;

    y = disegnaEtichetta(ctx, @"DATI DI PAGAMENTO", y);

    /* Larghezze colonne: 90 | 185 | 85 | 135 = 495 */
    const int N = 4;
    const CGFloat xs[4] = {PDF_X, PDF_X+90, PDF_X+275, PDF_X+360};
    const CGFloat ws[4] = {90, 185, 85, 135};

    for (int i = 0; i < f->numPagamenti && i < 10; i++) {
        const DettaglioPagamento *pag = &f->pagamenti[i];

        NSString *modalita = [NSString stringWithFormat:@"%s – %@",
                              pag->modalita, descModalita(pag->modalita)];
        NSString *scadenza = fmtData(pag->dataScadenza);
        NSString *ibanFmt  = fmtIBAN(pag->iban);
        NSString *importo  = fmtImportoEuro(pag->importo);

        /* Riga 1: Modalità / Scadenza */
        riempireRettangolo(ctx, xs[0], y - H_RIG,   ws[0], H_RIG, SFTH_R, SFTH_G, SFTH_B);
        riempireRettangolo(ctx, xs[2], y - H_RIG,   ws[2], H_RIG, SFTH_R, SFTH_G, SFTH_B);

        disegnaTestoCella(ctx, @"Modalità",  YES, NSTextAlignmentLeft,
                          xs[0], y-H_RIG, ws[0], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, modalita,     NO,  NSTextAlignmentLeft,
                          xs[1], y-H_RIG, ws[1], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, @"Scadenza",  YES, NSTextAlignmentLeft,
                          xs[2], y-H_RIG, ws[2], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, scadenza,     NO,  NSTextAlignmentLeft,
                          xs[3], y-H_RIG, ws[3], TXT_R, TXT_G, TXT_B);

        /* Riga 2: IBAN / Importo */
        riempireRettangolo(ctx, xs[0], y - 2*H_RIG, ws[0], H_RIG, SFTH_R, SFTH_G, SFTH_B);
        riempireRettangolo(ctx, xs[2], y - 2*H_RIG, ws[2], H_RIG, SFTH_R, SFTH_G, SFTH_B);

        disegnaTestoCella(ctx, @"IBAN",      YES, NSTextAlignmentLeft,
                          xs[0], y-2*H_RIG, ws[0], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, ibanFmt,      NO,  NSTextAlignmentLeft,
                          xs[1], y-2*H_RIG, ws[1], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, @"Importo",   YES, NSTextAlignmentLeft,
                          xs[2], y-2*H_RIG, ws[2], TXT_R, TXT_G, TXT_B);
        disegnaTestoCella(ctx, importo,      NO,  NSTextAlignmentLeft,
                          xs[3], y-2*H_RIG, ws[3], TXT_R, TXT_G, TXT_B);

        disegnaGriglia(ctx, xs, ws, N, y, 2);

        y = y - 2*H_RIG - 5;
    }

    return y;
}

/* ============================================================
   Piè di pagina
   ============================================================ */

static void disegnaPiePagina(CGContextRef ctx, int pag) {
    CGFloat y = 32;
    disegnaLinea(ctx, PDF_X, y + 10, PDF_X + PDF_W, y + 10,
                 BRD_R, BRD_G, BRD_B, 0.4);

    NSString *s = [NSString stringWithFormat:@"Pagina %d", pag];
    /* Centra il testo */
    CTFontRef f = CTFontCreateWithName(F_REG, FS_SML, NULL);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comp[] = {TXT2_R, TXT2_G, TXT2_B, 1.0};
    CGColorRef c = CGColorCreate(cs, comp);
    CGColorSpaceRelease(cs);
    NSDictionary *attr = @{(__bridge id)kCTFontAttributeName:            (__bridge id)f,
                           (__bridge id)kCTForegroundColorAttributeName: (__bridge id)c};
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:s attributes:attr];
    CTLineRef ln = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
    CGFloat lw = CTLineGetTypographicBounds(ln, NULL, NULL, NULL);
    CGContextSetTextMatrix(ctx, CGAffineTransformIdentity);
    CGContextSetTextPosition(ctx, (PDF_LARGHEZZA - lw) / 2.0, y);
    CTLineDraw(ln, ctx);
    CFRelease(ln); CGColorRelease(c); CFRelease(f);
}

/* ============================================================
   PDFGenerator — implementazione pubblica
   ============================================================ */

@implementation PDFGenerator

+ (BOOL)generaPDFPerFattura:(const FatturaData *)fattura
                   percorso:(NSString *)percorso
                     errore:(NSError **)errore {

    if (!fattura || !percorso.length) {
        if (errore)
            *errore = [NSError errorWithDomain:@"PDFGeneratorErrorDomain" code:1
                                      userInfo:@{NSLocalizedDescriptionKey: @"Parametri non validi."}];
        return NO;
    }

    CGRect mediaBox = CGRectMake(0, 0, PDF_LARGHEZZA, PDF_ALTEZZA);

    NSDictionary *meta = @{
        (__bridge id)kCGPDFContextTitle:   [NSString stringWithFormat:@"Fattura N. %s",
                                            fattura->numero],
        (__bridge id)kCGPDFContextAuthor:  [NSString stringWithUTF8String:
                                            fattura->cedenteDenominazione[0]
                                                ? fattura->cedenteDenominazione : ""],
        (__bridge id)kCGPDFContextSubject: @"Fattura Elettronica",
        (__bridge id)kCGPDFContextCreator: @"ConvertiFatture 1.0",
    };

    NSURL *url = [NSURL fileURLWithPath:percorso];
    CGContextRef ctx = CGPDFContextCreateWithURL((__bridge CFURLRef)url,
                                                 &mediaBox,
                                                 (__bridge CFDictionaryRef)meta);
    if (!ctx) {
        if (errore)
            *errore = [NSError errorWithDomain:@"PDFGeneratorErrorDomain" code:2
                                      userInfo:@{NSLocalizedDescriptionKey:
                                                     @"Impossibile creare il contesto PDF."}];
        return NO;
    }

    CGPDFContextBeginPage(ctx, NULL);

    /* Sfondo bianco */
    riempireRettangolo(ctx, 0, 0, PDF_LARGHEZZA, PDF_ALTEZZA, 1.0, 1.0, 1.0);

    /* Disegno sequenziale delle sezioni */
    CGFloat y = PDF_ALTO;

    y = disegnaIntestazione(ctx, fattura, y);
    y -= 5;
    y = disegnaSepar(ctx, y);

    y = disegnaCessionario(ctx, fattura, y);
    y -= 2;
    y = disegnaSepar(ctx, y);

    y = disegnaDatiGenerali(ctx, fattura, y);
    y -= 2;
    y = disegnaSepar(ctx, y);

    y = disegnaBeniServizi(ctx, fattura, y);
    y -= 2;
    y = disegnaSepar(ctx, y);

    y = disegnaRiepilogo(ctx, fattura, y);
    y -= 8;
    y = disegnaSepar(ctx, y);

    disegnaPagamento(ctx, fattura, y);
    disegnaPiePagina(ctx, 1);

    CGPDFContextEndPage(ctx);
    CGPDFContextClose(ctx);
    CGContextRelease(ctx);

    return YES;
}

@end
