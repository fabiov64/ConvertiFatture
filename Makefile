# Makefile — ConvertiFatture
#
# Compila l'applicazione come binario universale (arm64 + x86_64)
# e crea il bundle .app con la struttura richiesta da macOS.
#
# Utilizzo:
#   make          → compila e crea ConvertiFatture.app
#   make clean    → rimuove tutti i file generati
#   make run      → compila e avvia l'applicazione

# ---------------------------------------------------------------------------
# Compilatore e flag
# ---------------------------------------------------------------------------

CC      = clang
ARCHS   = -arch arm64 -arch x86_64

CFLAGS  = -Wall -Wextra -fobjc-arc -O2 \
          $(ARCHS) \
          -framework Cocoa \
          -framework CoreText \
          -framework CoreGraphics \
          -framework Foundation \
          -mmacosx-version-min=10.14

# ---------------------------------------------------------------------------
# Nome dell'applicazione e struttura del bundle
# ---------------------------------------------------------------------------

APP_NAME  = ConvertiFatture
BUNDLE    = $(APP_NAME).app
MACOS_DIR = $(BUNDLE)/Contents/MacOS
RES_DIR   = $(BUNDLE)/Contents/Resources
BINARIO   = $(MACOS_DIR)/$(APP_NAME)

# ---------------------------------------------------------------------------
# Sorgenti
# ---------------------------------------------------------------------------

SRCS = main.m InvoiceParser.m PDFGenerator.m

# ---------------------------------------------------------------------------
# Regole
# ---------------------------------------------------------------------------

.PHONY: all clean run

## Obiettivo principale: crea il bundle .app completo
all: $(BUNDLE)

$(BUNDLE): $(SRCS) InvoiceParser.h PDFGenerator.h Info.plist AppIcon.icns
	@echo "→ Creazione struttura bundle..."
	@mkdir -p "$(MACOS_DIR)"
	@mkdir -p "$(RES_DIR)"
	@echo "→ Compilazione binario universale (arm64 + x86_64)..."
	$(CC) $(CFLAGS) -o "$(BINARIO)" $(SRCS)
	@echo "→ Copia Info.plist..."
	@cp Info.plist "$(BUNDLE)/Contents/Info.plist"
	@echo "→ Copia icona applicazione..."
	@cp AppIcon.icns "$(RES_DIR)/AppIcon.icns"
	@echo ""
	@echo "✓ Build completato: $(BUNDLE)"
	@echo "  Per avviare: open $(BUNDLE)"

## Rimuove tutti i file generati dalla compilazione
clean:
	@echo "→ Pulizia in corso..."
	@rm -rf "$(BUNDLE)"
	@echo "✓ Pulizia completata."

## Compila e avvia direttamente l'applicazione
run: all
	@echo "→ Avvio $(APP_NAME)..."
	open "$(BUNDLE)"
