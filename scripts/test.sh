#!/bin/zsh
# Ejecuta todos los tests: los de Swift y los del hook de zsh.
set -e
cd "$(dirname "$0")/.."
zsh scripts/test_hook.zsh
# Con solo las Command Line Tools, el plugin de macros de Swift Testing está en una subcarpeta
# que la compilación no busca sola.
PLUGINS=/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
EXTRA=()
[[ -d $PLUGINS ]] && EXTRA=(-Xswiftc -plugin-path -Xswiftc $PLUGINS)
swift test $EXTRA 2>&1 | grep -E "✔ Test run|✘|error:|passed after|failed" | grep -vE "^✔ (Test|Suite) [a-zA-Z]+\(?\)? (passed|started)" || true
