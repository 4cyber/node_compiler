#!/bin/bash

# ========================================================
#      NODE.JS EXE BUILDER (LINUX/BASH VERSION)
# ========================================================

# Variabili colori per output
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Variabili di default
SOURCE_JS=""
APP_NAME=""
BUNDLED_JS="temp_bundle.js"
BLOB_NAME="sea-prep.blob"
CONFIG_JSON="sea-config.json"

# ---------------------------------------------------------
# FUNZIONE HELP
# ---------------------------------------------------------
show_help() {
    echo ""
    echo "Utilizzo:"
    echo "  ./node_build.sh -input [file.js] [-output [nome_eseguibile]]"
    echo ""
    echo "Parametri:"
    echo "  -input   [FILE]  : (Obbligatorio) Il file JavaScript principale."
    echo "  -output  [FILE]  : (Opzionale) Nome dell'eseguibile finale."
    echo "                     Se omesso, usa il nome dell'input senza estensione."
    echo "  -help            : Mostra questa guida."
    echo ""
    echo "Esempi:"
    echo "  ./node_build.sh -input app.js"
    echo "  ./node_build.sh -input server.js -output start_server"
    echo ""
}

# ---------------------------------------------------------
# PARSING ARGOMENTI
# ---------------------------------------------------------
if [ $# -eq 0 ]; then
    show_help
    exit 1
fi

while [[ $# -gt 0 ]]; do
    key="$1"
    case $key in
        -input|-i)
            SOURCE_JS="$2"
            shift # past argument
            shift # past value
            ;;
        -output|-o)
            APP_NAME="$2"
            shift
            shift
            ;;
        -help|-h)
            show_help
            exit 0
            ;;
        *)
            echo -e "${RED}[ERRORE] Argomento sconosciuto: $1${NC}"
            exit 1
            ;;
    esac
done

# ---------------------------------------------------------
# VALIDAZIONE
# ---------------------------------------------------------

if [ -z "$SOURCE_JS" ]; then
    echo -e "${RED}[ERRORE] Parametro -input mancante.${NC}"
    show_help
    exit 1
fi

if [ ! -f "$SOURCE_JS" ]; then
    echo -e "${RED}[ERRORE] Il file di input '$SOURCE_JS' non esiste.${NC}"
    exit 1
fi

# Se non c'è output, usa il nome del file input (senza estensione)
if [ -z "$APP_NAME" ]; then
    FILENAME=$(basename -- "$SOURCE_JS")
    APP_NAME="${FILENAME%.*}"
    echo -e "${CYAN}[INFO] Nessun output specificato. Usando: $APP_NAME${NC}"
fi

# ---------------------------------------------------------
# INIZIO PROCESSO
# ---------------------------------------------------------
echo -e "${CYAN}========================================================${NC}"
echo -e "${CYAN} GENERAZIONE: $SOURCE_JS --> $APP_NAME${NC}"
echo -e "${CYAN}========================================================${NC}"

# Pulizia preventiva
[ -f "$APP_NAME" ] && rm "$APP_NAME"

# 1. BUNDLING
echo -e "[1/5] Bundling (esbuild)..."
# Nota: --platform=node assicura compatibilità Linux
npx --yes esbuild "$SOURCE_JS" --bundle --platform=node --target=node20 --outfile="$BUNDLED_JS" 2>/dev/null

if [ ! -f "$BUNDLED_JS" ]; then
    echo -e "${RED}[ERRORE] Bundling fallito. Verifica esbuild.${NC}"
    exit 1
fi

# 2. CONFIG GENERATION
echo -e "[2/5] Configurazione SEA..."
cat > "$CONFIG_JSON" <<EOF
{
  "main": "$BUNDLED_JS",
  "output": "$BLOB_NAME",
  "disableExperimentalSEAWarning": true,
  "useSnapshot": false,
  "useCodeCache": true
}
EOF

# 3. BLOB GENERATION
echo -e "[3/5] Generazione Blob..."
node --experimental-sea-config "$CONFIG_JSON" >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo -e "${RED}[ERRORE] Generazione Blob fallita.${NC}"
    exit 1
fi

# 4. COPIA BINARIO NODE
echo -e "[4/5] Copia Node binary..."
NODE_PATH=$(node -e 'console.log(process.execPath)')
cp "$NODE_PATH" "$APP_NAME"

if [ ! -f "$APP_NAME" ]; then
    echo -e "${RED}[ERRORE] Impossibile copiare l'eseguibile node.${NC}"
    exit 1
fi

# 5. INIEZIONE E PERMESSI
echo -e "[5/5] Iniezione Codice (Postject)..."
npx --yes postject "$APP_NAME" NODE_SEA_BLOB "$BLOB_NAME" --sentinel-fuse NODE_SEA_FUSE_fce680ab2cc467b6e072b8b5df1996b2 2>/dev/null

if [ $? -ne 0 ]; then
    echo -e "${RED}[ERRORE] Iniezione fallita.${NC}"
    exit 1
fi

# IMPORTANTE SU LINUX: Rendere eseguibile
chmod +x "$APP_NAME"

# 6. PULIZIA
echo -e "${CYAN}[INFO] Pulizia file temporanei...${NC}"
[ -f "$CONFIG_JSON" ] && rm "$CONFIG_JSON"
[ -f "$BLOB_NAME" ] && rm "$BLOB_NAME"
[ -f "$BUNDLED_JS" ] && rm "$BUNDLED_JS"

# SUCCESSO
echo ""
echo -e "${GREEN}********************************************************${NC}"
echo -e "${GREEN} COMPLETATO CON SUCCESSO: ./$APP_NAME${NC}"
echo -e "${GREEN}********************************************************${NC}"
echo ""
