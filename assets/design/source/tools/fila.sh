#!/bin/zsh
# fila.sh arquivo [paralelo]: gera cada linha "nome ref1 ref2" que ainda não existe, com até duas novas tentativas.
D=$(cd "$(dirname "$0")"; pwd); A="$(git -C "$D" rev-parse --show-toplevel)/.tools/arte"
for t in 1 2 3; do
  falta=$(while read -r n r; do [ -n "$n" ] && [ ! -s "$A/gen/$n.png" ] && print -r -- "$n $r"; done < "$1")
  [ -z "$falta" ] && break
  print -r -- "$falta" | xargs -P ${2:-5} -L 1 "$D/gen.sh"
done
print -r -- "FIM $1"; while read -r n r; do [ -n "$n" ] && [ ! -s "$A/gen/$n.png" ] && echo "FALTA $n"; done < "$1"; true
