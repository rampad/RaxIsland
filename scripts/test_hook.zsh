#!/bin/zsh
# Comprueba qué comandos ignora el hook de zsh.  Uso: zsh scripts/test_hook.zsh
source "${0:A:h}/raxisland.zsh"
fails=0
check() { # check <ignora|avisa> <comando>
  local got; _raxisland_ignored "$2" && got=ignora || got=avisa
  [[ $got == $1 ]] || { echo "✗ '$2': esperaba $1, salió $got"; (( fails++ )) }
}
for c in "vim foo" "sudo -E htop" "FOO=1 ssh host" "npm run dev" "pnpm dev" "python3" "tsc --watch" \
         "git log --oneline" "/usr/bin/less x" "claude" "docker logs -f web"; do check ignora "$c"; done
for c in "python3 train.py" "make build" "cargo test" "npm test" "sudo make install" "time cargo build" \
         "docker build ." "git push"; do check avisa "$c"; done
(( fails )) && exit 1 || echo "✓ hook de zsh: todo bien"
