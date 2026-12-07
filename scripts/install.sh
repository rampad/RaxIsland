#!/bin/zsh
# Instala RaxIsland para tu usuario (sin sudo):
#   ~/Applications/RaxIsland.app     la app
#   ~/.local/bin/raxisland           el comando `raxisland`
#
#   scripts/install.sh               compila, instala y abre RaxIsland
#   scripts/install.sh --no-launch   instala sin cerrar ni abrir RaxIsland
#   scripts/install.sh --uninstall   la quita
set -e
cd "$(dirname "$0")/.."

APPS="$HOME/Applications"
APP="$APPS/RaxIsland.app"
BIN_DIR="$HOME/.local/bin"
LINK="$BIN_DIR/raxisland"
LAUNCH=1
[[ "$1" == "--no-launch" ]] && LAUNCH=0

if [[ "$1" == "--uninstall" ]]; then
  pkill -x RaxIsland 2>/dev/null || true
  rm -rf "$APP"
  [[ -L "$LINK" ]] && rm "$LINK"
  echo "RaxIsland desinstalada. Quita también la línea 'source …raxisland.zsh' de ~/.zshrc"
  echo "y los hooks de RaxIsland en ~/.claude/settings.json si los añadiste."
  exit 0
fi

./scripts/build.sh

(( LAUNCH )) && { pkill -x RaxIsland 2>/dev/null && sleep 0.5 || true; }
mkdir -p "$APPS" "$BIN_DIR"
rm -rf "$APP"
ditto build/RaxIsland.app "$APP"
ln -sf "$APP/Contents/MacOS/RaxIsland" "$LINK"
(( LAUNCH )) && open "$APP"

# Antes se llamaba Isla: quita la copia antigua para que no haya dos islas en el notch.
OLD_APP="$APPS/Isla.app"
if [[ -d "$OLD_APP" ]]; then
  pkill -x Isla 2>/dev/null || true
  rm -rf "$OLD_APP"
  echo "✓ Quitada la versión anterior ($OLD_APP)"
fi
[[ -L "$BIN_DIR/isla" ]] && rm "$BIN_DIR/isla"
grep -q 'Isla.app/Contents/Resources/isla.zsh' "$HOME/.zshrc" 2>/dev/null \
  && echo "  → En ~/.zshrc cambia la línea de Isla (isla.zsh) por la de RaxIsland (abajo)."
grep -q 'Isla.app/Contents/MacOS/Isla' "$HOME/.claude/settings.json" 2>/dev/null \
  && echo "  → En ~/.claude/settings.json cambia Isla.app/Contents/MacOS/Isla por $APP/Contents/MacOS/RaxIsland"

echo
echo "✓ RaxIsland instalada en $APP"
echo "✓ Comando: $LINK"
[[ ":$PATH:" == *":$BIN_DIR:"* ]] || echo "  ⚠︎ $BIN_DIR no está en tu PATH: añade  export PATH=\"\$HOME/.local/bin:\$PATH\"  a ~/.zshrc"

# Avisos sobre configuraciones que apuntan a la copia de desarrollo
NEW_HOOK="source ~/Applications/RaxIsland.app/Contents/Resources/raxisland.zsh"
if grep -q 'scripts/raxisland.zsh' "$HOME/.zshrc" 2>/dev/null; then
  echo "  → En ~/.zshrc cambia la línea de RaxIsland por:  $NEW_HOOK"
elif ! grep -q 'raxisland.zsh' "$HOME/.zshrc" 2>/dev/null; then
  echo "  → Para avisos de la terminal, añade a ~/.zshrc:  $NEW_HOOK"
fi
if grep -q 'build/RaxIsland.app/Contents/MacOS/RaxIsland' "$HOME/.claude/settings.json" 2>/dev/null; then
  echo "  → Los hooks de Claude Code apuntan a build/: cámbialos a  $APP/Contents/MacOS/RaxIsland"
fi
echo "  → Si tenías 'Abrir al iniciar sesión', vuelve a activarlo en Ajustes (la app cambió de sitio)."
