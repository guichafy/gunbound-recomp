# Desenvolvimento

## Preparar e verificar

Na raiz do projeto, com Godot 4.7.2 e Python 3.13, use um ambiente virtual
com as dependências de `.github/requirements-ci.txt`. O comando abaixo
prepara as fontes de teste verificadas. Para usar uma cópia local, acrescente
`--client-source /caminho/para/TestClient`.

```bash
python3 -m venv .tools/venv
source .tools/venv/bin/activate
python3 -m pip install -r .github/requirements-ci.txt
python3 scripts/ci/bootstrap.py --skip-godot --no-legacy-sound
export GUNBOUND_SOUND_XFS="$PWD/.tools/gunbound-client/sound.xfs"
```

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --editor --path . --import
```

```bash
./scripts/check.sh
```

`check.sh` verifica scripts e capturas e roda o inventário de `tests/suites.txt`
em série. Inclui 103 partidas (13 seeds, 16 mobiles, 44 de mapas e 30 JEWEL).
`--quick` omite as quatro suítes de partidas. Para um recorte sem a etapa
de compilação global, use por exemplo `./scripts/check.sh test_turn_actions test_hud`.
O comando completo é `python3 scripts/ci/check.py`. Ele importa o
projeto, divide as partidas entre processos e inclui as suítes de automação
`test_ci_*.py`, cobertura e relatório em `.tools/check-logs/report.json`.
No PR, o CI roda o mesmo executor em quatro runners por plataforma, um por
categoria (`scripts/ci/match_groups.py`), e confere a união dos relatórios.
Mudanças em regras de combate exigem os testes de modelos e as partidas completas. Mudanças de
navegação ou input exigem os testes de cena.

`.godot/`, `.tools/` e `builds/` são locais e ficam fora do Git. Um checkout novo precisa
importar o projeto antes dos testes. Os testes usam um perfil isolado, nunca o real.

## Exportar o aplicativo

```bash
python3 scripts/build_macos.py
```

O template é o `macos.zip` oficial do Godot 4.7.2, em `.tools/macos.zip`. O script exporta,
normaliza o executável para `GunboundRecomp`, assina e gera o ZIP. Rodar o projeto no
editor não atualiza o `.app` já exportado. Confira a assinatura depois de cada exportação.

## Mapa do código

| Onde | O quê |
|---|---|
| `scripts/match.gd` | Turno, dano e resultado. Única autoridade da partida |
| `scripts/game.gd` | Cena: apresenta estado e eventos, sem decidir regra |
| `scripts/mobiles.gd`, `mobile_looks.gd` | Regras por mobile e apresentação por mobile |
| `scripts/classic_ballistics.gd` | Passo balístico do cliente, 20 Hz e ponto fixo 24.8 |
| `scripts/flight_snapshot.gd` | Estado copiado pela previsão da CPU |
| `scripts/*_effect.gd`, `*_combat.gd` | Efeitos e combate próprios das famílias portadas |
| `scripts/lobby_screen.gd`, `menu_screen.gd` | Lobby e sala clássicos |
| `scripts/avatar_shop.gd`, `classic_shop_art.gd` | Avatar Shop sobre os quadros originais |
| `assets/xfs/`, `assets/classic/`, `*/original/` | Assets extraídos do cliente |
| `assets/openbound/` | Assets herdados de uma fase anterior (nome histórico), a substituir pelo cliente |
| `assets/hd/` | Derivados HD e 4×, preservados mesmo quando fora do uso ativo |
| `tests/` | Suítes (`test_*.gd`) e capturas GPU (`capture_*.gd`) |
| `skills/` | Skills de porte do cliente e de arte clássica HD |

Uma leitura guiada do código está em [APRENDIZADO.md](APRENDIZADO.md). A arquitetura e os
invariantes estão em [DESIGN.md](sdd/DESIGN.md). A origem da arte está em [ART.md](ART.md).

## Trabalho orientado por especificação

Antes de mudar comportamento, identifique os `REQ-*` afetados em [SPEC.md](sdd/SPEC.md).
Registre decisões em [DECISIONS.md](sdd/DECISIONS.md) e atualize [TASKS.md](sdd/TASKS.md)
e [HANDOFF.md](sdd/HANDOFF.md) ao concluir. A organização completa está em
[sdd/README.md](sdd/README.md).

## Pipeline desktop

O workflow `.github/workflows/desktop.yml` executa o harness em macOS e Windows,
incluindo 29 partidas, e publica os ZIPs só após validar ambos. A preparação é
reproduzível com `python scripts/ci/bootstrap.py --no-legacy-sound`; instalar
antes `.github/requirements-ci.txt`. O runner multiplataforma é
`python scripts/ci/check.py`, dividido em categorias por
`python scripts/ci/match_groups.py`; para exportar/empacotar usar
`python scripts/ci/package.py --platform macos` ou `--platform windows` no SO
correspondente. O editor vem de `GODOT` (caminho absoluto). O script de versão
modifica apenas o checkout do build. Detalhes e limites em
[CI_CD_DESIGN.md](sdd/CI_CD_DESIGN.md).
