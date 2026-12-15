#!/bin/sh
# Harness de qualidade: roda todas as suites headless e consolida o resultado.
# Uso: scripts/check.sh [--quick] [suite ...]
#   --quick   omite as quatro suites de partidas completas
# Sem suites nomeadas, antes roda --check-only em scripts/**/*.gd e tests/**/*.gd,
# incluindo as capturas GPU que nao entram no harness.
#   suite     roda apenas as suites informadas (nomes sem tests/ nem .gd)
# GODOT=/caminho/do/Godot sobrepoe o binario padrao do macOS.
# SUITE_TIMEOUT=segundos limita cada suite (padrao 900).
set -eu
cd "$(dirname "$0")/.."
exec python3 scripts/check_local.py "$@"
