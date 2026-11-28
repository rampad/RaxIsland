# Hook de zsh para Isla: avisa en el notch cuando un comando largo termina.
# Añade a ~/.zshrc la línea que aparece en Ajustes de Isla › Terminal, p. ej.:
#   source ~/Applications/Isla.app/Contents/Resources/isla.zsh
#
# El mínimo de segundos se elige en los ajustes de Isla. Personalización (antes del `source`):
#   ISLA_MIN_SECONDS=30                   # manda sobre los ajustes
#   ISLA_IGNORE+=(k9s)                    # programas que nunca avisan
#   ISLA_IGNORE_PATTERNS+=('make watch*') # patrones de comando completo

# Binario: el de la app en la que viaja este archivo, o el de build/ si se usa desde el repo.
if [[ -z $ISLA_BIN ]]; then
  () {
    local here=${${(%):-%x}:A:h}
    if [[ -x $here/../MacOS/Isla ]]; then ISLA_BIN=$here/../MacOS/Isla
    else ISLA_BIN=$here/../build/Isla.app/Contents/MacOS/Isla; fi
  }
fi
ISLA_BIN=${ISLA_BIN:A}
# Por debajo de esto ni siquiera preguntamos a Isla (ahorra lanzar un proceso tras cada comando)
: ${ISLA_FLOOR:=${ISLA_MIN_SECONDS:-3}}

# Programas interactivos o de larga duración: cerrarlos no es "terminar una tarea".
(( ${+ISLA_IGNORE} )) || typeset -ga ISLA_IGNORE
ISLA_IGNORE+=(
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
(( ${+ISLA_IGNORE_PATTERNS} )) || typeset -ga ISLA_IGNORE_PATTERNS
ISLA_IGNORE_PATTERNS+=(
  'python' 'python3' 'node' 'bun' 'deno' 'swift' 'ipython'   # REPLs sin argumentos
  '(npm|pnpm|yarn|bun) (run )#(dev|start|serve|watch)*'
  '*--watch*' 'git log*' 'git diff*' 'docker logs -f*' 'kubectl logs -f*'
)

isla() { "$ISLA_BIN" "$@" }

# ¿Hay que callarse con este comando?
_isla_ignored() {
  local cmd="$1" pat
  local -a words=(${(z)cmd})
  # Saltar prefijos (VAR=valor, sudo, time, nohup, env…) y sus opciones (-E, -u…)
  while (( $#words )) && [[ $words[1] == *=* || $words[1] == -* || $words[1] == (sudo|time|nohup|command|exec|env|noglob) ]]; do
    shift words
  done
  (( $#words )) || return 0
  (( ${ISLA_IGNORE[(Ie)${words[1]:t}]} )) && return 0
  cmd="${(j: :)words}"
  setopt localoptions extendedglob
  for pat in $ISLA_IGNORE_PATTERNS; do
    [[ $cmd == ${~pat} ]] && return 0
  done
  return 1
}

_isla_preexec() { _isla_cmd="$1"; _isla_start=$EPOCHSECONDS }
_isla_precmd() {
  local code=$?
  [[ -z "$_isla_start" ]] && return
  local secs=$(( EPOCHSECONDS - _isla_start ))
  local cmd="$_isla_cmd"
  unset _isla_start _isla_cmd
  (( secs < ISLA_FLOOR )) && return
  _isla_ignored "$cmd" && return
  # Isla decide el resto: mínimo de los ajustes, Ctrl-C, si estás mirando la terminal…
  "$ISLA_BIN" shell-done --cmd "$cmd" --secs $secs --code $code &!
}

zmodload zsh/datetime
autoload -Uz add-zsh-hook
add-zsh-hook preexec _isla_preexec
add-zsh-hook precmd _isla_precmd
