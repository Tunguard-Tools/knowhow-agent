#!/bin/bash
#
# Knowhow Agent installer for Mac/Linux
# Installs the RAG plugin, instructions, and command for OpenCode.
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

info()  { echo -e "  ${CYAN}[i]${NC} $1"; }
ok()    { echo -e "  ${GREEN}[OK]${NC} $1"; }
warn()  { echo -e "  ${YELLOW}[!]${NC} $1"; }
err()   { echo -e "  ${RED}[X]${NC} $1"; }
step()  { echo -e "\n-- $1"; }

# Paths
OPENCODE_DIR="$HOME/.config/opencode"
PLUGINS_DIR="$OPENCODE_DIR/plugins"
INSTR_DIR="$OPENCODE_DIR/instructions"
CMDS_DIR="$OPENCODE_DIR/commands"
KEY_FILE="$OPENCODE_DIR/knowhow.key"

RAG_SERVER="http://192.168.11.108:8100"

# Source directory (where this script is located)
SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo ""
echo "  ============================================="
echo "    KNOWHOW AGENT - OpenCode instalacia"
echo "    Tunguard RAG - $RAG_SERVER"
echo "  ============================================="
echo ""

# 1. Check OpenCode directory
step "Kontrola OpenCode"

if [ ! -d "$OPENCODE_DIR" ]; then
    warn "Adresar $OPENCODE_DIR neexistuje."
    info "Vytvaram ho..."
    mkdir -p "$OPENCODE_DIR"
    ok "Vytvoreny: $OPENCODE_DIR"
else
    ok "OpenCode adresar najdeny: $OPENCODE_DIR"
fi

# 2. Check source files
step "Kontrola zdrojových suborov"

MISSING=0
for file in "plugins/knowhow-rag.ts" "instructions/knowhow.md" "commands/knowhow.md"; do
    if [ ! -f "$SOURCE_DIR/$file" ]; then
        err "Chyba: $file"
        MISSING=1
    fi
done

if [ $MISSING -eq 1 ]; then
    err "Chybajúce zdrojove subory v $SOURCE_DIR"
    exit 1
fi
ok "Vsetky zdrojove subory najdene."

# 3. Create target directories
step "Vytvaranie adresarov"

for dir in "$PLUGINS_DIR" "$INSTR_DIR" "$CMDS_DIR"; do
    if [ ! -d "$dir" ]; then
        mkdir -p "$dir"
        info "Vytvoreny: $dir"
    else
        info "Existuje: $dir"
    fi
done

# 4. Copy files
step "Kopirovanie suborov"

cp "$SOURCE_DIR/plugins/knowhow-rag.ts" "$PLUGINS_DIR/"
ok "plugins/knowhow-rag.ts"

cp "$SOURCE_DIR/instructions/knowhow.md" "$INSTR_DIR/"
ok "instructions/knowhow.md"

cp "$SOURCE_DIR/commands/knowhow.md" "$CMDS_DIR/"
ok "commands/knowhow.md"

# 5. API key
step "API kluc"

if [ -f "$KEY_FILE" ]; then
    info "Pouzijem existujuci kluc z: $KEY_FILE"
else
    echo ""
    echo "  Ziskaj API kluc od administratora RAG servera."
    echo "  (Alebo stlac Enter pre preskocenie - auth je aktualne vypnuta)"
    echo ""
    read -p "  Vloz API kluc (alebo Enter pre preskocenie): " API_KEY
    API_KEY=$(echo "$API_KEY" | tr -d '[:space:]')
    
    if [ -n "$API_KEY" ]; then
        echo -n "$API_KEY" > "$KEY_FILE"
        ok "Kluc ulozeny: $KEY_FILE"
    else
        warn "Ziadny kluc - plugin bude fungovat bez nho (auth vypnuta)"
    fi
fi

# 6. Test connection
step "Test pripojenia na RAG server"

if command -v curl &> /dev/null; then
    RESPONSE=$(curl -s -m 10 "$RAG_SERVER/health" 2>&1)
    if echo "$RESPONSE" | grep -q '"status":"ok"'; then
        ok "RAG server odpoveda!"
        COLLECTION=$(echo "$RESPONSE" | grep -o '"collection":"[^"]*"' | cut -d'"' -f4)
        if [ -n "$COLLECTION" ]; then
            info "Kolekcia: $COLLECTION"
        fi
    else
        err "Nepodarilo sa pripojit na RAG server"
        info "Skontroluj:"
        info "  1. Si pripojeny na LAN (192.168.11.0/24)?"
        info "  2. Bezi RAG server? (docker ps na VM 105)"
        warn "Instalacia bola dokoncena, ale server nie je dosiahnuteLny."
    fi
else
    warn "curl nie je dostupny - preskocim test"
fi

# 7. Summary
step "Dokoncene!"

echo ""
echo "  >>> Knowhow agent je nainstalovany." -e
echo ""
echo "  Dalsie kroky:"
echo "    1. Restartuj OpenCode (alebo /reload)"
echo "    2. Otestuj:  /mcps"
echo "    3. Skus:     /knowhow Co vieme o tuneloch?"
echo ""
echo "  Dostupne nastroje:"
echo "    knowhow.search      - rygle hladanie (~0.5 s)"
echo "    knowhow.ask         - syntetizovana odpoved (5-30 s)"
echo "    knowhow.status      - statistiky indexu"
echo "    knowhow.collections - zoznam kolekcii + predvolena"
echo ""
echo "  Pridavanie dokumentov:"
echo "    curl -X POST $RAG_SERVER/ingest -F 'file=@dokument.pdf'"
echo ""