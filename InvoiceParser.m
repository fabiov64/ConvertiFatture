/*
 * InvoiceParser.m
 * ConvertiFatture
 *
 * Implementazione del parser XML per il formato FatturaPA v1.2.
 *
 * Approccio: NSXMLParser con protocollo NSXMLParserDelegate.
 * Per risolvere l'ambiguità degli elementi con lo stesso nome in contesti
 * diversi (es. <Denominazione> appare sia in CedentePrestatore sia in
 * CessionarioCommittente), viene mantenuta una pila degli elementi correnti.
 */

#import "InvoiceParser.h"
#include <string.h>
#include <stdlib.h>

#pragma mark - Delegato privato del parser

/*
 * FatturaXMLDelegate
 * Classe privata che riceve gli eventi di NSXMLParser e riempie la struttura FatturaData.
 */
@interface FatturaXMLDelegate : NSObject <NSXMLParserDelegate>

/* Pila degli elementi XML aperti e non ancora chiusi */
@property (strong) NSMutableArray<NSString *> *pila;

/* Buffer per i caratteri dell'elemento corrente */
@property (strong) NSMutableString *buffer;

/* Puntatore alla struttura dati da riempire */
@property (assign) FatturaData *fattura;

/* Flag di contesto per gli elementi ripetibili */
@property (assign) BOOL inLinea;      /* Dentro <DettaglioLinee> */
@property (assign) BOOL inRiepilogo;  /* Dentro <DatiRiepilogo> */
@property (assign) BOOL inPagamento;  /* Dentro <DettaglioPagamento> */

@end

@implementation FatturaXMLDelegate

- (instancetype)initWithFattura:(FatturaData *)fattura {
    if ((self = [super init])) {
        _pila      = [NSMutableArray array];
        _buffer    = [NSMutableString string];
        _fattura   = fattura;
        _inLinea      = NO;
        _inRiepilogo  = NO;
        _inPagamento  = NO;
    }
    return self;
}

/* Verifica se un elemento è presente nella pila corrente */
- (BOOL)pilaContiene:(NSString *)elemento {
    return [self.pila containsObject:elemento];
}

#pragma mark NSXMLParserDelegate - Apertura elemento

- (void)parser:(NSXMLParser *)parser
didStartElement:(NSString *)nomeElemento
  namespaceURI:(NSString *)ns
 qualifiedName:(NSString *)qn
    attributes:(NSDictionary<NSString *, NSString *> *)attributi {

    [self.pila addObject:nomeElemento];
    [self.buffer setString:@""];

    /* Inizializza le strutture degli elementi ripetibili all'ingresso */
    if ([nomeElemento isEqualToString:@"DettaglioLinee"]) {
        self.inLinea = YES;
        int i = self.fattura->numLinee;
        if (i < MAX_LINEE_FATTURA)
            memset(&self.fattura->linee[i], 0, sizeof(LineaFattura));

    } else if ([nomeElemento isEqualToString:@"DatiRiepilogo"]) {
        self.inRiepilogo = YES;
        int i = self.fattura->numRiepiloghi;
        if (i < MAX_RIEPILOGHI_IVA)
            memset(&self.fattura->riepiloghi[i], 0, sizeof(RiepilogoIVA));

    } else if ([nomeElemento isEqualToString:@"DettaglioPagamento"]) {
        self.inPagamento = YES;
        int i = self.fattura->numPagamenti;
        if (i < MAX_PAGAMENTI)
            memset(&self.fattura->pagamenti[i], 0, sizeof(DettaglioPagamento));
    }
}

#pragma mark NSXMLParserDelegate - Caratteri

- (void)parser:(NSXMLParser *)parser foundCharacters:(NSString *)stringa {
    [self.buffer appendString:stringa];
}

#pragma mark NSXMLParserDelegate - Chiusura elemento

- (void)parser:(NSXMLParser *)parser
 didEndElement:(NSString *)nomeElemento
  namespaceURI:(NSString *)ns
 qualifiedName:(NSString *)qn {

    /* Valore testuale dell'elemento appena chiuso */
    NSString *valore = [self.buffer
                        stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    const char *v = [valore UTF8String] ?: "";

    FatturaData *d        = self.fattura;
    BOOL cedente     = [self pilaContiene:@"CedentePrestatore"];
    BOOL cessionario = [self pilaContiene:@"CessionarioCommittente"];

    /* ------------------------------------------------------------------ */
    /* Dati trasmissione (header SdI)                                      */
    /* ------------------------------------------------------------------ */
    if ([self pilaContiene:@"DatiTrasmissione"] && !cedente && !cessionario) {
        if ([nomeElemento isEqualToString:@"CodiceDestinatario"])
            strncpy(d->codiceDestinatario, v, MAX_STR_BREVE - 1);
    }

    /* ------------------------------------------------------------------ */
    /* Dati cedente/prestatore                                             */
    /* ------------------------------------------------------------------ */
    if (cedente) {

        if ([nomeElemento isEqualToString:@"IdPaese"] &&
            [self pilaContiene:@"IdFiscaleIVA"])
            strncpy(d->cedenteIdPaese, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Denominazione"] &&
            [self pilaContiene:@"Anagrafica"])
            strncpy(d->cedenteDenominazione, v, MAX_STR_MEDIA - 1);

        else if ([nomeElemento isEqualToString:@"Nome"] &&
                 [self pilaContiene:@"Anagrafica"])
            strncpy(d->cedenteNome, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Cognome"] &&
                 [self pilaContiene:@"Anagrafica"])
            strncpy(d->cedenteCognome, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"IdCodice"] &&
                 [self pilaContiene:@"IdFiscaleIVA"])
            strncpy(d->cedentePartitaIVA, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"CodiceFiscale"] &&
                 [self pilaContiene:@"DatiAnagrafici"])
            strncpy(d->cedenteCodiceFiscale, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"RegimeFiscale"])
            strncpy(d->cedenteRegimeFiscale, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Indirizzo"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cedenteIndirizzo, v, MAX_STR_MEDIA - 1);

        else if ([nomeElemento isEqualToString:@"NumeroCivico"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cedenteNumeroCivico, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"CAP"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cedenteCAP, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Comune"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cedenteComune, v, MAX_STR_MEDIA - 1);

        else if ([nomeElemento isEqualToString:@"Provincia"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cedenteProvincia, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Nazione"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cedenteNazione, v, MAX_STR_BREVE - 1);
    }

    /* ------------------------------------------------------------------ */
    /* Dati cessionario/committente                                        */
    /* ------------------------------------------------------------------ */
    else if (cessionario) {

        if ([nomeElemento isEqualToString:@"IdPaese"] &&
            [self pilaContiene:@"IdFiscaleIVA"])
            strncpy(d->cessionarioIdPaese, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Denominazione"] &&
            [self pilaContiene:@"Anagrafica"])
            strncpy(d->cessionarioDenominazione, v, MAX_STR_MEDIA - 1);

        else if ([nomeElemento isEqualToString:@"Nome"] &&
                 [self pilaContiene:@"Anagrafica"])
            strncpy(d->cessionarioNome, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Cognome"] &&
                 [self pilaContiene:@"Anagrafica"])
            strncpy(d->cessionarioCognome, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"IdCodice"] &&
                 [self pilaContiene:@"IdFiscaleIVA"])
            strncpy(d->cessionarioPartitaIVA, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"CodiceFiscale"] &&
                 [self pilaContiene:@"DatiAnagrafici"])
            strncpy(d->cessionarioCodiceFiscale, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Indirizzo"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cessionarioIndirizzo, v, MAX_STR_MEDIA - 1);

        else if ([nomeElemento isEqualToString:@"NumeroCivico"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cessionarioNumeroCivico, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"CAP"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cessionarioCAP, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Comune"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cessionarioComune, v, MAX_STR_MEDIA - 1);

        else if ([nomeElemento isEqualToString:@"Provincia"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cessionarioProvincia, v, MAX_STR_BREVE - 1);

        else if ([nomeElemento isEqualToString:@"Nazione"] &&
                 [self pilaContiene:@"Sede"])
            strncpy(d->cessionarioNazione, v, MAX_STR_BREVE - 1);
    }

    /* ------------------------------------------------------------------ */
    /* Dati generali del documento                                         */
    /* ------------------------------------------------------------------ */
    else if ([self pilaContiene:@"DatiGeneraliDocumento"]) {

        if ([nomeElemento isEqualToString:@"TipoDocumento"])
            strncpy(d->tipoDocumento, v, MAX_STR_BREVE - 1);
        else if ([nomeElemento isEqualToString:@"Divisa"])
            strncpy(d->divisa, v, MAX_STR_BREVE - 1);
        else if ([nomeElemento isEqualToString:@"Data"])
            strncpy(d->data, v, MAX_STR_BREVE - 1);
        else if ([nomeElemento isEqualToString:@"Numero"])
            strncpy(d->numero, v, MAX_STR_MEDIA - 1);
        else if ([nomeElemento isEqualToString:@"ImportoTotaleDocumento"])
            d->importoTotaleDocumento = [valore doubleValue];
        else if ([nomeElemento isEqualToString:@"Causale"])
            strncpy(d->causale, v, MAX_STR_LUNGA - 1);
    }

    /* ------------------------------------------------------------------ */
    /* Righe di dettaglio beni/servizi                                     */
    /* ------------------------------------------------------------------ */
    else if (self.inLinea && [self pilaContiene:@"DettaglioLinee"]) {

        int i = d->numLinee;
        if (i < MAX_LINEE_FATTURA) {
            if ([nomeElemento isEqualToString:@"NumeroLinea"])
                d->linee[i].numero = [valore intValue];
            else if ([nomeElemento isEqualToString:@"Descrizione"])
                strncpy(d->linee[i].descrizione, v, MAX_STR_MEDIA - 1);
            else if ([nomeElemento isEqualToString:@"UnitaMisura"])
                strncpy(d->linee[i].unitaMisura, v, MAX_STR_BREVE - 1);
            else if ([nomeElemento isEqualToString:@"Quantita"])
                d->linee[i].quantita = [valore doubleValue];
            else if ([nomeElemento isEqualToString:@"PrezzoUnitario"])
                d->linee[i].prezzoUnitario = [valore doubleValue];
            else if ([nomeElemento isEqualToString:@"PrezzoTotale"])
                d->linee[i].prezzoTotale = [valore doubleValue];
            else if ([nomeElemento isEqualToString:@"AliquotaIVA"])
                d->linee[i].aliquotaIVA = [valore doubleValue];
        }
    }

    /* ------------------------------------------------------------------ */
    /* Riepilogo IVA per aliquota                                          */
    /* ------------------------------------------------------------------ */
    else if (self.inRiepilogo && [self pilaContiene:@"DatiRiepilogo"]) {

        int i = d->numRiepiloghi;
        if (i < MAX_RIEPILOGHI_IVA) {
            if ([nomeElemento isEqualToString:@"AliquotaIVA"])
                d->riepiloghi[i].aliquota = [valore doubleValue];
            else if ([nomeElemento isEqualToString:@"ImponibileImporto"])
                d->riepiloghi[i].imponibile = [valore doubleValue];
            else if ([nomeElemento isEqualToString:@"Imposta"])
                d->riepiloghi[i].imposta = [valore doubleValue];
            else if ([nomeElemento isEqualToString:@"EsigibilitaIVA"])
                strncpy(d->riepiloghi[i].esigibilitaIVA, v, MAX_STR_BREVE - 1);
        }
    }

    /* ------------------------------------------------------------------ */
    /* Dati di pagamento                                                   */
    /* ------------------------------------------------------------------ */
    else if ([self pilaContiene:@"DatiPagamento"]) {

        if ([nomeElemento isEqualToString:@"CondizioniPagamento"])
            strncpy(d->condizioniPagamento, v, MAX_STR_BREVE - 1);

        else if (self.inPagamento && [self pilaContiene:@"DettaglioPagamento"]) {
            int i = d->numPagamenti;
            if (i < MAX_PAGAMENTI) {
                if ([nomeElemento isEqualToString:@"ModalitaPagamento"])
                    strncpy(d->pagamenti[i].modalita, v, MAX_STR_BREVE - 1);
                else if ([nomeElemento isEqualToString:@"DataScadenzaPagamento"])
                    strncpy(d->pagamenti[i].dataScadenza, v, MAX_STR_BREVE - 1);
                else if ([nomeElemento isEqualToString:@"ImportoPagamento"])
                    d->pagamenti[i].importo = [valore doubleValue];
                else if ([nomeElemento isEqualToString:@"IBAN"])
                    strncpy(d->pagamenti[i].iban, v, MAX_STR_MEDIA - 1);
            }
        }
    }

    /* Incrementa i contatori e reimposta i flag alla chiusura dei contenitori */
    if ([nomeElemento isEqualToString:@"DettaglioLinee"]) {
        self.inLinea = NO;
        if (d->numLinee < MAX_LINEE_FATTURA) d->numLinee++;

    } else if ([nomeElemento isEqualToString:@"DatiRiepilogo"]) {
        self.inRiepilogo = NO;
        if (d->numRiepiloghi < MAX_RIEPILOGHI_IVA) d->numRiepiloghi++;

    } else if ([nomeElemento isEqualToString:@"DettaglioPagamento"]) {
        self.inPagamento = NO;
        if (d->numPagamenti < MAX_PAGAMENTI) d->numPagamenti++;
    }

    /* Rimuove l'elemento dalla pila e svuota il buffer */
    [self.pila removeLastObject];
    [self.buffer setString:@""];
}

@end

#pragma mark - InvoiceParser

@implementation InvoiceParser

+ (FatturaData *)parseXMLAtPath:(NSString *)percorso error:(NSError **)errore {

    /* Alloca la struttura con calloc per inizializzare tutto a zero */
    FatturaData *dati = (FatturaData *)calloc(1, sizeof(FatturaData));
    if (!dati) {
        if (errore)
            *errore = [NSError errorWithDomain:NSPOSIXErrorDomain
                                          code:ENOMEM
                                      userInfo:@{NSLocalizedDescriptionKey:
                                                     @"Memoria insufficiente per allocare la struttura dati."}];
        return NULL;
    }

    /* Carica il file in memoria */
    NSData *xmlData = [NSData dataWithContentsOfFile:percorso options:0 error:errore];
    if (!xmlData) {
        free(dati);
        return NULL;
    }

    /* Avvia il parser SAX */
    NSXMLParser *parser = [[NSXMLParser alloc] initWithData:xmlData];
    FatturaXMLDelegate *delegato = [[FatturaXMLDelegate alloc] initWithFattura:dati];
    parser.delegate = delegato;
    parser.shouldProcessNamespaces = YES;   /* Gestisce lo spazio dei nomi FatturaPA */

    if (![parser parse]) {
        NSError *erroreParser = parser.parserError;
        if (errore)
            *errore = erroreParser ?: [NSError errorWithDomain:@"InvoiceParserErrorDomain"
                                                          code:1
                                                      userInfo:@{NSLocalizedDescriptionKey:
                                                                     @"Errore nell'analisi del file XML."}];
        free(dati);
        return NULL;
    }

    return dati;
}

@end
