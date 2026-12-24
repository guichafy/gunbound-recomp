#!/bin/zsh
# lote.sh nome...: gera varias folhas ao mesmo tempo (ate 8), tentando de novo a que falhar
cd /Users/guichafy/Workspaces/gunbound-recomp/.tools/mobile-hd-prova
for n in $@; do ( k=${${n#c_}%_*}; r=$(./gen.sh $n corpos/ref/${n#c_}.png gen/c_${k}_m.png); [[ $r == *ok* ]] || r=$(./gen.sh $n corpos/ref/${n#c_}.png gen/c_${k}_m.png); echo $r | tail -2 ) & done; wait
