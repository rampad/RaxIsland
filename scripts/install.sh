#!/bin/zsh
# Instala Isla para tu usuario (sin sudo):
#   ~/Applications/Isla.app     la app
#   ~/.local/bin/isla           el comando `isla`
#
#   scripts/install.sh               compila, instala y abre Isla
#   scripts/install.sh --no-launch   instala sin cerrar ni abrir Isla
#   scripts/install.sh --uninstall   la quita
set -e
cd "$(dirname "$0")/.."

APPS="$HOME/Applications"
APP="$APPS/Isla.app"
BIN_DIR="$HOME/.local/bin"
LINK="$BIN_DIR/isla"
LAUNCH=1
[[ "$1" == "--no-launch" ]] && LAUNCH=0

if [[ "$1" == "--uninstall" ]]; then
  pkill -x Isla 2>/dev/null || true
  rm -rf "$APP"
  [[ -L "$LINK" ]] && rm "$LINK"
  echo "Isla desinstalada. Quita también la línea 'source …isla.zsh' de ~/.zshrc"
  echo "y los hooks de Isla en ~/.claude/settings.json si los añadiste."
  exit 0
fi

./scripts/build.sh

(( LAUNCH )) && { pkill -x Isla 2>/dev/null && sleep 0.5 || true; }
mkdir -p "$APPS" "$BIN_DIR"
rm -rf "$APP"
ditto build/Isla.app "$APP"
ln -sf "$APP/Contents/MacOS/Isla" "$LINK"
(( LAUNCH )) && open "$APP"

echo
echo "✓ Isla instalada en $APP"
echo "✓ Comando: $LINK"
[[ ":$PATH:" == *":$BIN_DIR:"* ]] || echo "  ⚠︎ $BIN_DIR no está en tu PATH: añade  export PATH=\"\$HOME/.local/bin:\$PATH\"  a ~/.zshrc"

# Avisos sobre configuraciones que apuntan a la copia de desarrollo
NEW_HOOK="source ~/Applications/Isla.app/Contents/Resources/isla.zsh"
if grep -q 'isla/scripts/isla.zsh' "$HOME/.zshrc" 2>/dev/null; then
  echo "  → En ~/.zshrc cambia la línea de Isla por:  $NEW_HOOK"
elif ! grep -q 'isla.zsh' "$HOME/.zshrc" 2>/dev/null; then
  echo "  → Para avisos de la terminal, añade a ~/.zshrc:  $NEW_HOOK"
fi
if grep -q 'build/Isla.app/Contents/MacOS/Isla' "$HOME/.claude/settings.json" 2>/dev/null; then
  echo "  → Los hooks de Claude Code apuntan a build/: cámbialos a  $APP/Contents/MacOS/Isla"
fi
echo "  → Si tenías 'Abrir al iniciar sesión', vuelve a activarlo en Ajustes (la app cambió de sitio)."
