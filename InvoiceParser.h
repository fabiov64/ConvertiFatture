/*
 * InvoiceParser.h
 * ConvertiFatture
 *
 * Definisce le strutture dati per rappresentare una Fattura Elettronica (FatturaPA)
 * e dichiara la classe InvoiceParser per l'analisi del file XML.
 *
 * Formato supportato: FatturaPA versione 1.2 (FPR12)
 * Standard: Agenzia delle Entrate - Sistema di Interscambio (SdI)
 */

#import <Foundation/Foundation.h>

/* Limiti dimensionali degli array nelle strutture */
#define MAX_LINEE_FATTURA    100
#define MAX_RIEPILOGHI_IVA    20
#define MAX_PAGAMENTI         10

/* Dimensioni massime delle stringhe */
#define MAX_STR_BREVE         64
#define MAX_STR_MEDIA        256
#define MAX_STR_LUNGA        512

/*
 * LineaFattura - Singola riga di dettaglio beni/servizi
 * Corrisponde all'elemento <DettaglioLinee> del tracciato FatturaPA
 */
typedef struct {
    int    numero;                           /* Numero progressivo riga */
    char   descrizione[MAX_STR_MEDIA];       /* Descrizione bene/servizio */
    char   unitaMisura[MAX_STR_BREVE];       /* Unità di misura (opzionale) */
    double quantita;                         /* Quantità */
    double prezzoUnitario;                   /* Prezzo per unità */
    double prezzoTotale;                     /* Totale riga (qty × prezzo) */
    double aliquotaIVA;                      /* Aliquota IVA in percentuale */
} LineaFattura;

/*
 * RiepilogoIVA - Riepilogo per aliquota IVA
 * Corrisponde all'elemento <DatiRiepilogo> del tracciato FatturaPA
 */
typedef struct {
    double aliquota;                         /* Aliquota IVA in percentuale */
    double imponibile;                       /* Base imponibile */
    double imposta;                          /* Importo IVA calcolato */
    char   esigibilitaIVA[MAX_STR_BREVE];   /* I=Immediata, D=Differita, S=Split */
} RiepilogoIVA;

/*
 * DettaglioPagamento - Dettaglio di una scadenza di pagamento
 * Corrisponde all'elemento <DettaglioPagamento> del tracciato FatturaPA
 */
typedef struct {
    char   modalita[MAX_STR_BREVE];          /* Codice modalità (es. MP05=Bonifico) */
    char   dataScadenza[MAX_STR_BREVE];      /* Data scadenza in formato YYYY-MM-DD */
    double importo;                          /* Importo da pagare */
    char   iban[MAX_STR_MEDIA];             /* Coordinate bancarie IBAN */
} DettaglioPagamento;

/*
 * FatturaData - Struttura principale che raccoglie tutti i dati della fattura
 *
 * La struttura viene allocata con calloc() dal parser; il chiamante
 * è responsabile di liberare la memoria con free() al termine dell'uso.
 */
typedef struct {

    /* ---- Dati trasmissione (header SdI) ---- */
    char   codiceDestinatario[MAX_STR_BREVE];    /* Codice destinatario SdI */

    /* ---- Dati del cedente/prestatore (emittente/venditore) ---- */
    char   cedenteIdPaese[MAX_STR_BREVE];        /* Codice paese per P.IVA (es. IT) */
    char   cedenteDenominazione[MAX_STR_MEDIA];  /* Ragione sociale */
    char   cedenteNome[MAX_STR_BREVE];           /* Nome (persona fisica) */
    char   cedenteCognome[MAX_STR_BREVE];        /* Cognome (persona fisica) */
    char   cedenteIndirizzo[MAX_STR_MEDIA];      /* Via/piazza */
    char   cedenteNumeroCivico[MAX_STR_BREVE];   /* Numero civico */
    char   cedenteCAP[MAX_STR_BREVE];            /* Codice di avviamento postale */
    char   cedenteComune[MAX_STR_MEDIA];         /* Comune */
    char   cedenteProvincia[MAX_STR_BREVE];      /* Sigla provincia */
    char   cedenteNazione[MAX_STR_BREVE];        /* Codice nazione ISO */
    char   cedentePartitaIVA[MAX_STR_BREVE];     /* Partita IVA */
    char   cedenteCodiceFiscale[MAX_STR_BREVE];  /* Codice fiscale */
    char   cedenteRegimeFiscale[MAX_STR_BREVE];  /* Codice regime fiscale */

    /* ---- Dati del cessionario/committente (destinatario/acquirente) ---- */
    char   cessionarioIdPaese[MAX_STR_BREVE];
    char   cessionarioDenominazione[MAX_STR_MEDIA];
    char   cessionarioNome[MAX_STR_BREVE];
    char   cessionarioCognome[MAX_STR_BREVE];
    char   cessionarioIndirizzo[MAX_STR_MEDIA];
    char   cessionarioNumeroCivico[MAX_STR_BREVE];
    char   cessionarioCAP[MAX_STR_BREVE];
    char   cessionarioComune[MAX_STR_MEDIA];
    char   cessionarioProvincia[MAX_STR_BREVE];
    char   cessionarioNazione[MAX_STR_BREVE];
    char   cessionarioPartitaIVA[MAX_STR_BREVE];
    char   cessionarioCodiceFiscale[MAX_STR_BREVE];

    /* ---- Dati generali del documento ---- */
    char   tipoDocumento[MAX_STR_BREVE];         /* Codice tipo (es. TD01=Fattura) */
    char   divisa[MAX_STR_BREVE];                /* Codice valuta ISO (es. EUR) */
    char   data[MAX_STR_BREVE];                  /* Data emissione YYYY-MM-DD */
    char   numero[MAX_STR_MEDIA];                /* Numero progressivo fattura */
    double importoTotaleDocumento;               /* Totale documento (imponibile + IVA) */
    char   causale[MAX_STR_LUNGA];               /* Causale/descrizione generale */

    /* ---- Righe di dettaglio beni/servizi ---- */
    int          numLinee;
    LineaFattura linee[MAX_LINEE_FATTURA];

    /* ---- Riepilogo IVA per aliquota ---- */
    int          numRiepiloghi;
    RiepilogoIVA riepiloghi[MAX_RIEPILOGHI_IVA];

    /* ---- Modalità e scadenze di pagamento ---- */
    char               condizioniPagamento[MAX_STR_BREVE]; /* TP01/TP02/TP03 */
    int                numPagamenti;
    DettaglioPagamento pagamenti[MAX_PAGAMENTI];

} FatturaData;


/*
 * InvoiceParser
 *
 * Classe di servizio per l'analisi di file XML in formato FatturaPA.
 * Espone un unico metodo di classe (+parseXMLAtPath:error:).
 */
@interface InvoiceParser : NSObject

/**
 * Legge e analizza un file XML FatturaPA e restituisce un puntatore
 * a una struttura FatturaData allocata con calloc().
 *
 * @param filePath  Percorso assoluto del file XML da analizzare
 * @param error     In caso di errore, conterrà la descrizione del problema
 * @return          Puntatore alla struttura allocata, oppure NULL in caso di errore.
 *                  Il chiamante deve liberare la memoria con free().
 */
+ (FatturaData *)parseXMLAtPath:(NSString *)filePath error:(NSError **)error;

@end
