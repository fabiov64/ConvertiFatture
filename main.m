/*
 * main.m
 * ConvertiFatture
 *
 * Punto di ingresso dell'applicazione e implementazione dell'interfaccia grafica.
 *
 * La finestra principale contiene:
 *   - Un pannello intestazione con il nome dell'applicazione
 *   - Un campo per visualizzare il percorso del file XML selezionato
 *   - Un bottone "Sfoglia..." per aprire il pannello di selezione file
 *   - Un bottone "Converti" (attivo solo con file selezionato)
 *   - Un bottone "Esci" per terminare l'applicazione
 *
 * La conversione avviene nel thread principale per semplicità.
 * Il file PDF viene salvato nella stessa cartella del file XML originale.
 */

#import <Cocoa/Cocoa.h>
#import "InvoiceParser.h"
#import "PDFGenerator.h"

/* ============================================================
   Costanti di layout della finestra (in punti logici macOS)
   ============================================================ */

#define FINESTRA_L  580.0
#define FINESTRA_H  215.0

/* Colori dell'intestazione (stessi usati nel PDF) */
#define HEADER_R    0.106
#define HEADER_G    0.227
#define HEADER_B    0.420

#pragma mark - Vista intestazione personalizzata

/*
 * VistaIntestazione
 * Disegna il pannello colorato nella parte superiore della finestra
 * con il nome e il sottotitolo dell'applicazione.
 */
@interface VistaIntestazione : NSView
@end

@implementation VistaIntestazione

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];

    /* Sfondo blu navy */
    [[NSColor colorWithRed:HEADER_R green:HEADER_G blue:HEADER_B alpha:1.0] set];
    NSRectFill(self.bounds);

    /* Striscia decorativa inferiore */
    NSRect striscia = NSMakeRect(0, 0, self.bounds.size.width, 3);
    [[NSColor colorWithRed:0.290 green:0.498 blue:0.741 alpha:1.0] set];
    NSRectFill(striscia);

    /* Nome applicazione */
    NSDictionary *attrTitolo = @{
        NSFontAttributeName:            [NSFont boldSystemFontOfSize:18],
        NSForegroundColorAttributeName: [NSColor whiteColor],
    };
    [@"ConvertiFatture" drawAtPoint:NSMakePoint(18, 32) withAttributes:attrTitolo];

    /* Sottotitolo */
    NSDictionary *attrSotto = @{
        NSFontAttributeName:            [NSFont systemFontOfSize:10],
        NSForegroundColorAttributeName: [NSColor colorWithWhite:0.75 alpha:1.0],
    };
    [@"Converti Fattura Elettronica XML in PDF"
     drawAtPoint:NSMakePoint(18, 14) withAttributes:attrSotto];
}

@end

#pragma mark - Delegato dell'applicazione

@interface AppDelegate : NSObject <NSApplicationDelegate>

@property (strong) NSWindow      *finestra;
@property (strong) NSTextField   *campoPercorso;    /* Visualizza il percorso selezionato */
@property (strong) NSTextField   *labelStato;       /* Messaggio di stato/istruzione */
@property (strong) NSButton      *bottonConverti;   /* Abilitato solo con file selezionato */
@property (copy)   NSString      *percorsoSelezionato;

@end

@implementation AppDelegate

#pragma mark Avvio applicazione

- (void)applicationDidFinishLaunching:(NSNotification *)notifica {
    [self creaBarraMenu];
    [self creaFinestraPrincipale];
    [NSApp activateIgnoringOtherApps:YES];
}

#pragma mark Creazione interfaccia

- (void)creaBarraMenu {
    /* Crea una barra dei menu minimale con solo il menu applicazione */
    NSMenu *barraMenu       = [[NSMenu alloc] init];
    NSMenuItem *vociApp     = [[NSMenuItem alloc] init];
    NSMenu *menuApp         = [[NSMenu alloc] initWithTitle:@"ConvertiFatture"];

    NSMenuItem *voceEsci = [[NSMenuItem alloc]
                             initWithTitle:@"Esci da ConvertiFatture"
                                    action:@selector(terminate:)
                             keyEquivalent:@"q"];
    [menuApp addItem:voceEsci];
    [vociApp setSubmenu:menuApp];
    [barraMenu addItem:vociApp];
    [NSApp setMainMenu:barraMenu];
}

- (void)creaFinestraPrincipale {

    NSRect rettangolo = NSMakeRect(0, 0, FINESTRA_L, FINESTRA_H);

    self.finestra = [[NSWindow alloc]
                     initWithContentRect:rettangolo
                               styleMask:(NSWindowStyleMaskTitled         |
                                          NSWindowStyleMaskClosable       |
                                          NSWindowStyleMaskMiniaturizable)
                                 backing:NSBackingStoreBuffered
                                   defer:NO];

    self.finestra.title                   = @"ConvertiFatture";
    self.finestra.releasedWhenClosed      = NO;
    self.finestra.minSize                 = NSMakeSize(FINESTRA_L, FINESTRA_H);
    self.finestra.maxSize                 = NSMakeSize(FINESTRA_L, FINESTRA_H);

    NSView *contenuto = self.finestra.contentView;

    /* ----- Pannello intestazione ----- */
    VistaIntestazione *intestazione =
        [[VistaIntestazione alloc] initWithFrame:NSMakeRect(0, 155, FINESTRA_L, 60)];
    [contenuto addSubview:intestazione];

    /* ----- Label etichetta "File XML:" ----- */
    NSTextField *etichetta = [NSTextField labelWithString:@"File XML:"];
    etichetta.frame = NSMakeRect(18, 115, 60, 20);
    etichetta.font  = [NSFont boldSystemFontOfSize:11];
    [contenuto addSubview:etichetta];

    /* ----- Campo di testo che mostra il percorso selezionato ----- */
    self.campoPercorso = [[NSTextField alloc] initWithFrame:NSMakeRect(82, 112, 388, 24)];
    self.campoPercorso.editable         = NO;
    self.campoPercorso.selectable       = YES;
    self.campoPercorso.bezeled          = YES;
    self.campoPercorso.bezelStyle       = NSTextFieldRoundedBezel;
    self.campoPercorso.placeholderString = @"Nessun file selezionato";
    self.campoPercorso.font             = [NSFont systemFontOfSize:10];
    self.campoPercorso.lineBreakMode    = NSLineBreakByTruncatingMiddle;
    [contenuto addSubview:self.campoPercorso];

    /* ----- Bottone "Sfoglia..." ----- */
    NSButton *bottoneSfoglia = [NSButton buttonWithTitle:@"Sfoglia…"
                                                  target:self
                                                  action:@selector(sfogliaFile:)];
    bottoneSfoglia.frame = NSMakeRect(480, 111, 82, 26);
    [contenuto addSubview:bottoneSfoglia];

    /* ----- Etichetta di stato/istruzione ----- */
    self.labelStato = [NSTextField labelWithString:
                       @"Seleziona un file XML di Fattura Elettronica per abilitare la conversione."];
    self.labelStato.frame     = NSMakeRect(18, 85, 544, 18);
    self.labelStato.font      = [NSFont systemFontOfSize:10];
    self.labelStato.textColor = [NSColor secondaryLabelColor];
    self.labelStato.alignment = NSTextAlignmentCenter;
    [contenuto addSubview:self.labelStato];

    /* ----- Separatore ----- */
    NSBox *separatore = [[NSBox alloc] initWithFrame:NSMakeRect(0, 68, FINESTRA_L, 1)];
    separatore.boxType = NSBoxSeparator;
    [contenuto addSubview:separatore];

    /* ----- Bottone "Esci" ----- */
    NSButton *bottoneEsci = [NSButton buttonWithTitle:@"Esci"
                                               target:NSApp
                                               action:@selector(terminate:)];
    bottoneEsci.frame = NSMakeRect(18, 20, 80, 32);
    [contenuto addSubview:bottoneEsci];

    /* ----- Bottone "Converti" (disabilitato fino alla selezione del file) ----- */
    self.bottonConverti = [NSButton buttonWithTitle:@"Converti"
                                             target:self
                                             action:@selector(convertiFile:)];
    self.bottonConverti.frame          = NSMakeRect(474, 20, 90, 32);
    self.bottonConverti.enabled        = NO;
    self.bottonConverti.keyEquivalent  = @"\r";   /* Invio come scorciatoia */
    self.bottonConverti.bezelStyle     = NSBezelStyleAccessoryBarAction;
    [contenuto addSubview:self.bottonConverti];

    [self.finestra center];
    [self.finestra makeKeyAndOrderFront:nil];
}

#pragma mark Azioni bottoni

/*
 * Apre il pannello di selezione file filtrato per i soli file XML.
 * Il bottone "Converti" viene abilitato solo dopo la selezione di un file valido.
 */
- (IBAction)sfogliaFile:(id)mittente {
    NSOpenPanel *pannello = [NSOpenPanel openPanel];
    pannello.title                  = @"Seleziona Fattura Elettronica XML";
    pannello.message                = @"Seleziona il file XML generato dall'Agenzia delle Entrate (SdI):";
    /* Per retrocompatibilità con macOS 10.14-11, si usa allowedFileTypes
       che filtra per estensione. Nelle versioni più recenti è equivalente
       all'API moderna allowedContentTypes. */
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    pannello.allowedFileTypes       = @[@"xml"];
#pragma clang diagnostic pop
    pannello.allowsMultipleSelection = NO;
    pannello.canChooseDirectories   = NO;
    pannello.canChooseFiles         = YES;

    if ([pannello runModal] == NSModalResponseOK) {
        self.percorsoSelezionato       = pannello.URL.path;
        self.campoPercorso.stringValue = self.percorsoSelezionato;
        self.labelStato.stringValue    =
            @"File selezionato. Premi «Converti» per generare il PDF.";
        self.bottonConverti.enabled    = YES;
    }
}

/*
 * Esegue la conversione XML → PDF:
 *   1. Analisi del file XML tramite InvoiceParser
 *   2. Generazione del PDF tramite PDFGenerator
 *   3. Apertura del PDF in Anteprima in caso di successo
 */
- (IBAction)convertiFile:(id)mittente {
    if (!self.percorsoSelezionato) return;

    /* Blocca il bottone durante l'elaborazione */
    self.bottonConverti.enabled = NO;
    self.labelStato.stringValue = @"Conversione in corso…";

    /* Passo 1: Analisi XML */
    NSError    *erroreParser = nil;
    FatturaData *fattura = [InvoiceParser parseXMLAtPath:self.percorsoSelezionato
                                                   error:&erroreParser];
    if (!fattura) {
        [self mostraErrore:@"Errore di lettura XML"
               dettaglio:erroreParser.localizedDescription
                       ?: @"Il file selezionato non è un XML FatturaPA valido."];
        [self ripristinaBottonConverti];
        return;
    }

    /* Passo 2: Costruzione del percorso PDF di destinazione */
    NSString *nomeBase  = [[self.percorsoSelezionato lastPathComponent]
                           stringByDeletingPathExtension];
    NSString *cartella  = [self.percorsoSelezionato stringByDeletingLastPathComponent];
    NSString *percorsoPDF = [[cartella stringByAppendingPathComponent:nomeBase]
                             stringByAppendingPathExtension:@"pdf"];

    /* Passo 3: Generazione PDF */
    NSError *erroreGenerazione = nil;
    BOOL successo = [PDFGenerator generaPDFPerFattura:fattura
                                             percorso:percorsoPDF
                                               errore:&erroreGenerazione];
    free(fattura);  /* Libera la struttura allocata dal parser */

    if (!successo) {
        [self mostraErrore:@"Errore nella generazione del PDF"
               dettaglio:erroreGenerazione.localizedDescription
                       ?: @"Impossibile scrivere il file PDF."];
        [self ripristinaBottonConverti];
        return;
    }

    /* Passo 4: Notifica di successo con opzione di apertura del file */
    self.labelStato.stringValue =
        [NSString stringWithFormat:@"PDF salvato in: %@", percorsoPDF];

    NSAlert *avviso = [[NSAlert alloc] init];
    avviso.messageText     = @"Conversione completata";
    avviso.informativeText = [NSString stringWithFormat:
                              @"Il PDF è stato salvato in:\n%@", percorsoPDF];
    avviso.alertStyle      = NSAlertStyleInformational;
    [avviso addButtonWithTitle:@"Apri PDF"];
    [avviso addButtonWithTitle:@"OK"];

    NSModalResponse risposta = [avviso runModal];
    if (risposta == NSAlertFirstButtonReturn) {
        [[NSWorkspace sharedWorkspace] openURL:[NSURL fileURLWithPath:percorsoPDF]];
    }

    [self ripristinaBottonConverti];
}

#pragma mark Metodi di supporto

/* Ripristina il bottone "Converti" dopo un'operazione */
- (void)ripristinaBottonConverti {
    self.bottonConverti.enabled = (self.percorsoSelezionato != nil);
}

/* Mostra un pannello di errore con messaggio e dettaglio */
- (void)mostraErrore:(NSString *)messaggio dettaglio:(NSString *)dettaglio {
    NSAlert *avviso          = [[NSAlert alloc] init];
    avviso.messageText       = messaggio;
    avviso.informativeText   = dettaglio ?: @"Si è verificato un errore imprevisto.";
    avviso.alertStyle        = NSAlertStyleCritical;
    [avviso runModal];
    self.labelStato.stringValue = [NSString stringWithFormat:@"Errore: %@", messaggio];
}

#pragma mark NSApplicationDelegate

/* Termina l'applicazione alla chiusura della finestra principale */
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app {
    return YES;
}

@end

#pragma mark - Funzione principale

int main(int argc, const char *argv[]) {
    (void)argc; (void)argv;
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];

        /* Impostazione necessaria per applicazioni senza bundle .app:
           rende il processo visibile nel Dock e abilita la ricezione di eventi UI */
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];

        AppDelegate *delegato = [[AppDelegate alloc] init];
        [app setDelegate:delegato];

        [app run];
    }
    return 0;
}
