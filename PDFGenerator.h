/*
 * PDFGenerator.h
 * ConvertiFatture
 *
 * Dichiara la classe PDFGenerator per la creazione del documento PDF
 * a partire dalla struttura FatturaData già analizzata dal parser XML.
 *
 * Il PDF viene generato tramite le API Core Graphics (Quartz 2D) e Core Text
 * incluse in macOS, senza dipendenze esterne.
 * Formato pagina: A4 verticale (595 × 842 punti tipografici).
 */

#import <Foundation/Foundation.h>
#import "InvoiceParser.h"

/*
 * PDFGenerator
 *
 * Classe di servizio per la generazione del PDF della fattura.
 * Espone un unico metodo di classe (+generaPDFPerFattura:percorso:errore:).
 */
@interface PDFGenerator : NSObject

/**
 * Genera un file PDF graficamente curato a partire dai dati della fattura.
 *
 * @param fattura   Puntatore alla struttura FatturaData già riempita dal parser
 * @param percorso  Percorso assoluto del file PDF da creare (sovrascrive se esiste)
 * @param errore    In caso di errore, conterrà la descrizione del problema
 * @return          YES in caso di successo, NO in caso di errore
 */
+ (BOOL)generaPDFPerFattura:(const FatturaData *)fattura
                   percorso:(NSString *)percorso
                     errore:(NSError **)errore;

@end
