# Hook de zsh para RaxIsland: avisa en el notch cuando un comando largo termina.
# Añade a ~/.zshrc la línea que aparece en Ajustes de RaxIsland › Terminal, p. ej.:
#   source ~/Applications/RaxIsland.app/Contents/Resources/raxisland.zsh
#
# El mínimo de segundos se elige en los ajustes de RaxIsland. Personalización (antes del `source`):
#   RAXISLAND_MIN_SECONDS=30                   # manda sobre los ajustes
#   RAXISLAND_IGNORE+=(k9s)                    # programas que nunca avisan
#   RAXISLAND_IGNORE_PATTERNS+=('make watch*') # patrones de comando completo

# Binario: el de la app en la que viaja este archivo, o el de build/ si se usa desde el repo.
if [[ -z $RAXISLAND_BIN ]]; then
  () {
    local here=${${(%):-%x}:A:h}
    if [[ -x $here/../MacOS/RaxIsland ]]; then RAXISLAND_BIN=$here/../MacOS/RaxIsland
    else RAXISLAND_BIN=$here/../build/RaxIsland.app/Contents/MacOS/RaxIsland; fi
  }
fi
RAXISLAND_BIN=${RAXISLAND_BIN:A}
# Por debajo de esto ni siquiera preguntamos a RaxIsland (ahorra lanzar un proceso tras cada comando)
: ${RAXISLAND_FLOOR:=${RAXISLAND_MIN_SECONDS:-3}}

# Programas interactivos o de larga duración: cerrarlos no es "terminar una tarea".
(( ${+RAXISLAND_IGNORE} )) || typeset -ga RAXISLAND_IGNORE
RAXISLAND_IGNORE+=(
  vi vim nvim nano emacs micro hx code
  less more man bat most
  ssh mosh telnet sftp
  top htop btop glances watch tail
  tmux screen zellij
  fzf lazygit tig gitui
  claude aider
  psql mysql sqlite3 redis-cli mongosh
  irb pry ghci
)
# Patrones sobre el comando completo (globs de zsh)
(( ${+RAXISLAND_IGNORE_PATTERNS} )) || typeset -ga RAXISLAND_IGNORE_PATTERNS
RAXISLAND_IGNORE_PATTERNS+=(
  'python' 'python3' 'node' 'bun' 'deno' 'swift' 'ipython'   # REPLs sin argumentos
  '(npm|pnpm|yarn|bun) (run )#(dev|start|serve|watch)*'
  '*--watch*' 'git log*' 'git diff*' 'docker logs -f*' 'kubectl logs -f*'
)

raxisland() { "$RAXISLAND_BIN" "$@" }

# ¿Hay que callarse con este comando?
_raxisland_ignored() {
  local cmd="$1" pat
  local -a words=(${(z)cmd})
  # Saltar prefijos (VAR=valor, sudo, time, nohup, env…) y sus opciones (-E, -u…)
  while (( $#words )) && [[ $words[1] == *=* || $words[1] == -* || $words[1] == (sudo|time|nohup|command|exec|env|noglob) ]]; do
    shift words
  done
  (( $#words )) || return 0
  (( ${RAXISLAND_IGNORE[(Ie)${words[1]:t}]} )) && return 0
  cmd="${(j: :)words}"
  setopt localoptions extendedglob
  for pat in $RAXISLAND_IGNORE_PATTERNS; do
    [[ $cmd == ${~pat} ]] && return 0
  done
  return 1
}

_raxisland_preexec() { _raxisland_cmd="$1"; _raxisland_start=$EPOCHSECONDS }
_raxisland_precmd() {
  local code=$?
  [[ -z "$_raxisland_start" ]] && return
  local secs=$(( EPOCHSECONDS - _raxisland_start ))
  local cmd="$_raxisland_cmd"
  unset _raxisland_start _raxisland_cmd
  (( secs < RAXISLAND_FLOOR )) && return
  _raxisland_ignored "$cmd" && return
  # RaxIsland decide el resto: mínimo de los ajustes, Ctrl-C, si estás mirando la terminal…
  "$RAXISLAND_BIN" shell-done --cmd "$cmd" --secs $secs --code $code &!
}

zmodload zsh/datetime
autoload -Uz add-zsh-hook
add-zsh-hook preexec _raxisland_preexec
add-zsh-hook precmd _raxisland_precmd
