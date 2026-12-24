#!/bin/zsh
# gen.sh nome ref1 [ref2 ...]: gera uma imagem com o GPT Images pelo Codex CLI.
# Prompt em .tools/arte/gen/<nome>.txt; saída em .tools/arte/gen/<nome>.png.
# Cada chamada usa um diretório de trabalho vazio, sem acesso ao projeto.
cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/.tools/arte"
n=$1; shift; a=(); for r in $@; do a+=(-i $PWD/$r); done
mkdir -p gen/cwd
{ print "Use your built-in image generation tool (GPT Images) exactly once, using the attached image(s) as references. Do not write code, do not run shell commands. After generating, reply only with the absolute path of the saved generated image file.\n\nImage prompt:"; cat gen/$n.txt } | codex exec -m gpt-5.6-sol --json --sandbox read-only --skip-git-repo-check -C $PWD/gen/cwd $a - > gen/$n.log 2>&1
# O id da conversa nomeia a pasta da imagem, então chamadas paralelas não se misturam.
id=$(grep -o '"thread_id":"[^"]*"' gen/$n.log | head -1 | cut -d'"' -f4)
f=$(ls -t ~/.codex/generated_images/$id/*.png 2>/dev/null | head -1)
[ -n "$id" ] && [ -n "$f" ] && cp "$f" gen/$n.png && echo "$n ok" || { echo "$n FALHOU"; tail -3 gen/$n.log | cut -c1-400 }
