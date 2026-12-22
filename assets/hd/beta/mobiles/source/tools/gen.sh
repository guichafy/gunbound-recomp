#!/bin/zsh
# gen.sh nome ref1 ref2 ... ; prompt em gen/nome.txt
cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/.tools/mobile-hd-prova"
n=$1; shift; a=(); for r in $@; do a+=(-i $PWD/$r); done
mkdir -p gen/cwd; touch gen/$n.stamp
{ print "Use your built-in image generation tool (GPT Images) exactly once, using the attached image(s) as references. Do not write code, do not run shell commands. After generating, reply only with the absolute path of the saved generated image file.\n\nImage prompt:"; cat gen/$n.txt } | codex exec -m gpt-5.6-sol --sandbox read-only --skip-git-repo-check -C $PWD/gen/cwd $a - > gen/$n.log 2>&1
f=$(find ~/.codex/generated_images -name '*.png' -newer gen/$n.stamp | xargs ls -t 2>/dev/null | head -1)
grep -o '/[^ ]*generated_images[^ ]*png' gen/$n.log | tail -1 | read g; [ -n "$g" ] && f=$g
[ -n "$f" ] && cp "$f" gen/$n.png && echo "$n ok $f" || { echo "$n FALHOU"; tail -15 gen/$n.log }
