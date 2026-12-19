# Mídia clássica e CI desktop

Base local `cc5d8c50`. Treino offline sem alteração de regras.

## Plano

1. Registrar os caminhos e hashes de origem. Migrar primeiro o áudio de
   disparo e impacto, depois sprites e efeitos comprovados pelo cliente.
   Preservar a mídia herdada, seus créditos, UIDs e parâmetros de importação.
2. Conferir os pixels e o PCM, as 48 combinações, os 16 mobiles, as ausências
   e os fallbacks. Verificar os filtros dos três presets e o ZIP extraído.
3. Estimar custos por caso e plataforma com dados de três execuções.
   Comparar uma fila a dois grupos, medir a sobrecarga de preparação e
   manter a adoção condicionada a ganho medido. Proteger checks e release.
4. Testar falhas, cancelamento, relatório ausente, duplicatas, divergência
   de commit e cobertura. Registrar os limites e a reversão.

## Inventário da [issue 76](https://github.com/guichafy/gunbound-recomp/issues/76)

[Inventário de mídia clássica](../../tests/fixtures/classic_media.json) com 245
arquivos, agrupados pelo destino. Cada registro guarda o caminho anterior e o
SHA-256 do arquivo entregue. Os 163 PNG têm também o hash dos pixels RGBA e
os 43 WAV têm o hash do PCM. Os 206 recursos importados preservam seu UID e o
bloco de parâmetros do Godot. O caminho da origem e o MD5 do caminho em
`res://.godot/imported` mudam juntos. A comparação direta com `cc5d8c50`
confirmou os 206 remapeamentos. Nos 39 JSON realocados, só mudaram as
referências aos arquivos de áudio de ASate. A matriz de 48 combinações já
estava em `assets/classic/combat` e teve 92 referências atualizadas.

A origem dos arquivos é o TestClient de jglim identificado pelos
[hashes pinados](../../.github/ci-tools.json). Os destinos abaixo são relativos
a `assets/classic/`. Os três presets usam `all_resources`. PNG e WAV entram
pelos remapeamentos e os JSON pelos filtros de `mobiles/*`, `audio`, `weather`
e `combat`.

| Família e fonte | Importação em scripts/ | Destino e leitura em execução | Ausência e contingência |
|---|---|---|---|
| 41 sons de sound.xfs | `import_classic_mobiles.py` | `audio/*.wav` por `ClassicShotTiming.stream` | Os três impactos do Knight e o SS do Aduka não existem no arquivo do cliente. Manter o PCM vazio. |
| Satélite de ASate, sound.xfs | `import_asate_satellite.py` | `audio/Satellite{1,2}.wav` e `satellite_audio.json`, lidos por `ClassicSprite` e testes | Sem arquivo para o terceiro slot. |
| 15 mobiles de graphics.xfs, IMG e EPA | `import_classic_mobiles.py` | `mobiles/<nome>/`, `MobileLooks` e `ClassicSprite` carregam o atlas, pivô, quadros, luzes e efeitos | Bigfoot tenta primeiro 4× e volta ao atlas nativo. Mage e Bigfoot conservam as folhas auxiliares de impacto herdadas. |
| Nak, graphics.xfs | `import_nak_assets.py` | `mobiles/nak/`, `NakSprite` carrega dez folhas e os metadados de animação de `frames.json`. A auditoria lê `source.json` | O pivô e os MP3 continuam na pasta histórica. |
| Efeitos adicionais, graphics.xfs | `import_aduka_native.py`, `import_aduka_thor.py`, `import_knight_ion.py`, `import_lightning_combat.py`, `import_mage_sparks.py` e registros por família | `mobiles/<nome>/` para as classes de arte de cada mobile, inclusive Ion, laser e Thor | O catálogo de clima usa os recursos nativos de reserva quando a cópia XFS principal é ausente ou inválida. |
| Colunas do clima, graphics.xfs | `import_mage_weather_art.py` e `import_xfs_weather.py` | `weather/` e catálogo em `assets/xfs/weather` por `ClientWeatherAssets` | Tenta primeiro as texturas em `assets/xfs`. Confere tipo, tamanho e metadados. |
| Turtle, WaterEffect.xtf | `import_classic_mobiles.py` recebe o PNG decodificado | `combat/WaterEffect.png` por `ClassicProjectileArt` | Textura obrigatória. O caminho `decoded_png` na matriz registra a extração histórica. |

### O que fica na pasta histórica

[Hashes dos 396 arquivos preservados](../../tests/fixtures/legacy_media.sha256)
relativos a `assets/openbound/`. São 276 PNG, 112 MP3, um BMP e sete JSON.
Os avisos de atribuição, licença, manifesto de origem e arquivos de importação
são mantidos separadamente. A atribuição distribuída no Android acompanha a
cópia dos pacotes desktop. Não houve consulta a outra versão do jogo.

- `maps/miramo_town` preserva as cópias de máscara, fundo e partícula
  conferidas contra o mapa principal pelo teste de terreno.
- `random`, `mage`, `bigfoot` e o pivô do Nak preservam a prévia da sala,
  piloto, peças e referências usadas pelos consumidores históricos e HD.
  Os MP3 por mobile ficam com suas atribuições, inclusive cópias fora do
  caminho ativo dos WAV. O Nak ainda carrega os seus.
- `music`, `weather` e `thor` conservam música de contingência, ícones,
  efeitos e sons. `hud` e `items` mantêm recursos usados onde a cobertura
  do cliente é parcial. `avatars` e `shop` guardam registros e referências
  legadas. Nenhum ID de item, equipamento, mobile ou perfil foi reescrito.
- O manifesto do Nak foi separado por origem. O manifesto histórico mantém
  o registro do pivô e dos sons. Os arquivos de atribuição descrevem o novo
  endereço das folhas visuais.

### Validação de mídia

A regeneração em diretório temporário com `sound.xfs` reproduziu os 41 WAV
da matriz byte a byte. Os dois WAV de satélite têm teste de reprodução próprio.
A ausência de 151blast, 23blast e 10s3fire foi conferida no índice XFS.
Os 65.536 pixels de WaterEffect coincidiram com o ARGB4444 decodificado.
Os testes cobrem contingência do mapa, clima, áudio e atlas 4×.

ZIP macOS 0.20.5 universal x86_64/arm64 reexportado, assinatura ad hoc
verificada com `codesign --verify --deep --strict`. O executável extraído
em pasta temporária, com perfil isolado, passou no lobby, sala, loja,
16 sprites, 48 combinações de mídia, 48 disparos, 66 casos de mapas e
22 lados JEWEL. O smoke confere também os três slots do satélite e pode
carregar cada mobile sem popular o cache do Android. O empacotamento
desktop exige o novo marcador de mídia. Windows e Android tiveram verificação
de configuração e contratos, sem exportação local nem dispositivo físico.

## Experimento da [issue 78](https://github.com/guichafy/gunbound-recomp/issues/78)

> Substituído pela divisão por categoria em quatro runners, sempre ativa
> nos PRs (DECISIONS, “Testes desktop por categoria em paralelo”). A
> variável deixou de ser lida; o simulador abaixo continua como histórico.

A variável de repositório `DESKTOP_SPLIT_MATCHES` fica desativada por padrão.
A configuração só usa dois grupos quando o valor é `true`. Desativar ou
remover a variável antes da próxima execução restaura a fila única.
Uma mudança de configuração entre os jobs pode bloquear o pacote.
Uma repetição parcial também exige reexecutar os grupos da mesma tentativa. A fila global de main,
os nomes dos checks, os requisitos Android e a dependência da publicação
no sucesso de desktop foram preservados.

### Dados e reprodução

[Tempos em segundos por execução e plataforma](../../scripts/ci/desktop_timings.json).
As listas por família seguem a ordem de `MATCH_CASES` e o índice do shard
começa em zero. Cada plataforma tem 4 × 103 tempos individuais. As durações
de preparação e de empacotamento vêm dos passos dos jobs. A espera começa
na criação do job. A duração total começa na criação do primeiro job e
termina no último check entre desktop e Android, antes da publicação.

| Run | Origem dos tempos de teste | Último check observado | Fila atual simulada | Divisão simulada |
|---|---|---:|---:|---:|
| [44777608683](https://github.com/guichafy/gunbound-recomp/actions/runs/44777608683) | Logs de ambos os jobs | 77,12 min | 75,70 min | 49,15 min |
| [44870640904](https://github.com/guichafy/gunbound-recomp/actions/runs/44870640904) | Logs de ambos os jobs | 79,10 min | 77,69 min | 45,60 min |
| [47018020137](https://github.com/guichafy/gunbound-recomp/actions/runs/47018020137) | Dois report.json | 56,78 min | 55,30 min | 34,14 min |
| [47018155875](https://github.com/guichafy/gunbound-recomp/actions/runs/47018155875) | Dois report.json | 78,28 min | 76,96 min | 49,55 min |
| **Mediana** | | **77,70 min** | **76,33 min** | **47,38 min** |

Os relatórios dos dois primeiros runs expiraram. Seus logs ainda continham
todos os casos e a duração do teste isolado. Para esses runs, a importação
vai do início do passo até a linha `CI workers`. A duração comum vai daí
até o último teste comum, e a faixa Python até o total de cobertura.
Um quinto relatório completo, local em macOS com oito workers, serviu de
controle separado. O comando levou 628,554 s e a reprodução calculou
628,482 s na fila atual e 548,763 s em dois hosts equivalentes. O controle
não participa das medianas dos runners hospedados. Ainda falta coletar um
terceiro run remoto com os dois report.json disponíveis.

Executar `python scripts/ci/compare_desktop.py`. Com o experimento ativo,
o job de versão publica a tabela histórica e os critérios de reversão no
resumo do GitHub Actions usando `--summary`. Para reproduzir uma execução
completa adicional usar `--report macos caminho/report.json` ou
`--report windows caminho/report.json`. Esse modo compara apenas o comando
de testes. Os quatro relatórios hospedados e o controle local foram lidos
pelo simulador. Os logs e perfis ficam fora do Git.

### Tempo e custo

| Mediana por sistema | Até o check observado | Fila única estimada | Dois grupos estimados | Minutos de runner na fila única | Minutos de runner na divisão |
|---|---:|---:|---:|---:|---:|
| macOS | 61,23 min | 59,32 min | 47,38 min | 56 | 63 |
| Windows | 77,70 min | 76,33 min | 43,76 min | 75,5 | 82 |

| Mediana por job | Checkout | Bootstrap | Importação do Godot | Espera por runner |
|---|---:|---:|---:|---:|
| macOS | 29,5 s | 17 s | 133,2 s | 154 s |
| Windows | 27,5 s | 16 s | 111,2 s | 3 s |

Os 422 processos de verificação de scripts por relatório hospedado custaram
175,4–175,8 s no macOS e 201,7–261,1 s no Windows. A mediana por processo
variou entre 0,328 e 0,348 s no macOS e entre 0,294 e 0,362 s no Windows.
Isso inclui iniciar o Godot e analisar o script. O custo de inicialização
puro não foi isolado. Essa etapa roda uma vez por sistema.

O simulador reserva um worker para cada faixa comum e Python até sua conclusão.
Distribui as partidas em ordem de custo mediano decrescente e atribui cada
uma ao grupo com menos trabalho acumulado. Considera o teste de frames
exclusivo no grupo zero. Os dois grupos recebem 50 e 53 partidas,
respectivamente. Cada caso mantém seu processo, timeout de 900 s, perfil e
log. O job de pacote aguarda a matriz inteira, confere os relatórios e
importa o projeto no novo runner. O custo inclui três preparações e três
importações por sistema, com bootstrap completo estimado mesmo nos dois
jobs que dispensam templates. Reservam-se 10 s por job para transferência
de evidências. A simulação repete a espera observada por sistema em cada
fase, presume disponibilidade simultânea dos quatro runners e preserva os
tempos de cada caso sob concorrência. A espera do macOS chegou a 305 s.

Os minutos estimados arredondam cada job desktop para cima antes da soma.
Excluem espera, lint, versão e Android do custo de desktop. A coluna de
tempo até o check inclui as dependências. Franquia, tarifas e valor cobrado
não foram consultados. A projeção de redução de 37,9% até o último check
depende dessas premissas e usa as mesmas amostras para planejar e avaliar.

### Critérios de adoção e de reversão

Exigir pelo menos três execuções hospedadas completas em cada configuração,
comparáveis em SHA e classe de runner. A proposta é adotar apenas com redução de pelo menos 20% na mediana até o último check
e aumento de até 15% nos minutos por plataforma. Reverter se uma janela de
três execuções ultrapassar esse custo ou perder o benefício. Qualquer falha
de isolamento, cobertura, integridade de artefatos ou inventário impede a
adoção. A projeção atual justifica o experimento e ainda requer a medição.

Os relatórios são vinculados ao SHA do checkout e da versão, run, tentativa,
plataforma e grupo. O verificador rejeita chaves repetidas, ausência, falha,
cancelamento, divergências de identidade, casos trocados e cobertura incompleta.
A união exige 13 seeds, 16 mobiles, 44 casos de mapas e 30 JEWEL. O grupo zero
também deve comprovar cada parse, suíte, Python, cobertura e teste de frames.
O gate de desktop precede a criação do pacote. A publicação depende dos
checks de desktop e Android e continua vinculada ao commit.

## Registro local de 15/12/2026

A execução de `scripts/ci/check.py --workers 8` durou 659,990 s com outras
validações locais em andamento. Os 424 parses e as 103 partidas passaram.
O relatório contém 143 suítes Godot fora das partidas, 93.056 verificações
no total e 24 verificações de desempenho isoladas em 29,809 s. As famílias
têm os 13 + 16 + 44 + 30 IDs esperados, conferidos um por um.

O relatório original em `.tools/check-logs/report.json` registra duas
falhas. `test_original_mobiles` ainda exigia o fragmento de caminho
`/original/` e três testes Python já carregados usavam a mensagem de smoke
anterior. As correções foram verificadas separadamente. Não houve nova
execução integral após as correções.

- Sete suítes de mídia reexecutadas em `.tools/media76`, todas aprovadas.
  A asserção do Mage exige o caminho exato do novo atlas.
- 276 testes Python sem skips, 64% na cobertura de automação da reexecução
  em `.tools/validation76`. Após o acréscimo do resumo do experimento,
  os 145 testes de automação passaram novamente em `.tools/ci-final78.log`.
- Ruff e actionlint passaram com as opções do CI. O ZIP extraído passou
  no teste de mídia atualizado e na conferência dos cinco avisos distribuídos.
- As medições de dois grupos são projeções. Não houve publicação, mudança
  de variáveis remotas, execução de workflow remoto ou fechamento de issues.
