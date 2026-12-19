# Correção dos tiros do Turtle — 0.20.1

## Contato dos seis fragmentos

REQ-04/05/08/19/45. Base 39e8ac43. O vídeo usou contatos do próprio
porte. Para separar a verificação, [generate.py](../../tests/tools/turtle_oracle/generate.py)
gera a [referência](../../tests/fixtures/turtle_ss_native.json) sem importar
o jogo nem receber posições finais. Reutiliza o PE identificado abaixo e o
DAT conferido pelo oráculo de impactos. Com Python, Pillow e Unicorn 2.1.4
em ambiente isolado, a partir da raiz, executar

```sh
python3 tests/tools/turtle_oracle/generate.py > .tools/turtle-ss-native.json
cmp .tools/turtle-ss-native.json tests/fixtures/turtle_ss_native.json
```

Miramo Town A, seed 42, ângulo 50°, força 68%, sem vento ou colunas.
Do cenário gravado vêm a boca (78659,344578), velocidade (2585,−7552)
e aceleração (0,250) em 24.8 e o registro do Mage (919,1386) a 16°
no instante da divisão. O gerador calcula 44 passos do pai e executa
`4585e0`, `432850` e o passo virtual `4572b0` de cada filho. O cliente
varre a máscara alfa original em `455cc0` e consulta o Mage por
`450e10 → 45d640`. O desvio para `45daf8` confirma contato com o ator.
Os campos +f54/+1178 dão o pixel. A contagem começa após a divisão.

| Filho em ordem de emissão | Passo | Pixel x86 | Alvo |
| --- | --- | --- | --- |
| 1 | 12 | (845,1385) | terreno |
| 2 | 13 | (881,1402) | terreno |
| 3 | 13 | (912,1392) | terreno |
| 4 | 13 | (936,1360) | Mage |
| 5 | 14 | (977,1377) | terreno |
| 6 | 14 | (1006,1360) | terreno |

Antes, disparo e previsão davam Y=1359 no filho 4. `41c360` inicializou
Mage e Aduka pelo DAT. Em 22 amostras de `45f300/45f5d0`, oito divergiam
em Y. A 16°, o Mage desloca (7,1) e o Aduka (4,0). A correção do bit
de seleção vale para colisão e centro de dano. O porte mantém a ordem
inversa de processamento entre filhos do mesmo passo.

O oráculo isola o primeiro contato com alvo e máscara fixos, sem simular
quedas, crateras anteriores, dano ou serviços gráficos. O teste Godot
mantém terreno e atores mutáveis e obteve os mesmos seis resultados.
Não se generaliza a equivalência a outras condições ou ao cliente inteiro.

Validação local com Godot 4.7.2 em perfis isolados. Passaram
test_turtle_projectiles (266), test_aduka_combat (673), test_shot_impacts
(153), test_classic_flight_parity (78) e test_mage_native (3.998).
Ruff e regeneração byte a byte passaram. Partidas completas ficam no CI.

## Voo dos fragmentos do SS

Emenda à ADR-086, base 169a8038. REQ-04/08/19/45. PE Thor’s Hammer
`4af6283dfd151f5256b9bc0da8d07fff16384950c00da3b2baae825f5fc0fcde`.
Esta seção substitui a adaptação de voo dos filhos descrita abaixo.

- A tabela 55661c liga 48f1c0 a 4ae3a0 pelo slot +18h. Após o passo,
  48f1cb chama 4585e0 para publicar o rumo em +1c2c. O pai permanece
  parado na abertura. 4ae407 passa seis filhos a 432850.
- 432850 soma os quadrados de Vx e Vy em 24.8. A raiz rápida de
  432994 usa a tabela de 4f1eb0. Reproduzir o índice descartando o byte
  baixo do float32 e arredondar a raiz para float32. Truncar antes e
  depois do fator 1,5 de 558050. Para (3000,4000) a raiz truncada
  vale 4999 e a velocidade escalar vale 7498, sem piso artificial.
- 432a0c subtrai 3° por filho do rumo. 4337b2 avança 6° por emissão.
  432c8f..432d0f usa os senos de 54c240 e trunca cada componente.
  432d30 e 432de1 chamam 40a7d0 (IMUL) com 2 sobre +af4 e +d18.
  Cada filho recebe o dobro da aceleração congelada do pai.
- Para reproduzir os esperados de test_turtle_projectiles, executar
  4f1eb0..4f1f08 em Unicorn x86, colocar a soma dos quadrados em
  [ESP+20h] e executar 432994..4329f5 e 432a8a..432a92. Fornecer os
  rumos em [ESP+24h] e ler EAX em 432cc9 e 432d0f, omitindo as chamadas
  de sincronização e armazenamento. Para (4915,5138), rumo 312° obtido
  da tabela de ângulos, o módulo é 10665. Os seis vetores coincidiram
  no Godot. Verificadas também direções opostas e velocidade zero.
  A emulação cobre a aritmética de emissão. O dano final e o instante
  da divisão são regressões do porte, sem execução integral do cliente.

REQ-04/07/19/45, ADR-086. Pedido do usuário: T1, T2 e SS com animação
quebrada. Correção implementada; gates independentes de especificação e
qualidade aprovados. Este registro substitui, para Turtle, as conclusões
incompletas de apresentação/SS da 0.20.0. Baseline anterior preservado em
`.tools/turtle-fix/before/`; fontes originais e C# não foram modificados.

## Causas e correções

1. WaterEffect tem oito colunas de 32 px em 256 px. O renderer amostrava meia
   coluna: agora usa u=fase/8, largura 1/8 e altura 1/16, conforme
   PE 0x4c495b/0x4c4973. Alpha=(255−16*i)/255.
2. Normais independentes abriam frestas nas curvas. Uma seção transversal
   por amostra fornece os mesmos vértices aos segmentos vizinhos. Todo o
   histórico visual é interpolado em uma cópia; a colisão não lê esse desenho.
3. Filhos SS reutilizavam a bolha grande `bullet12p`. O importador agora
   inclui `bullet12c`/EPA em SSChild, com 15 quadros próprios; a seleção usa
   o marcador `child`, sem herdar a abertura do pai.
4. O pai retomava o voo no último quadro change e dividia ao impacto.
   Agora o tick físico 44 inicia change, os dez ticks EPA completam a abertura
   e a transição cria seis filhos e remove o pai, sem dano/cratera/explosão
   no ar. Provas: ctor 0x4ae381, teste 0x4ae3d2, spawner 0x4ae404 e remoção 0x4ae40c.
5. Impacto do pai **normal** compõe flame123+ssflame12
   (0x48e0f9/0x4ae61a..649); pai em change e filhos usam somente flame123
   (filhos 0x432b5c). Eventos e efeitos preservam `child` e `ss_state`.

A pesquisa estática detalhada permanece em
`.tools/battle-execution/turtle-animation-research.md`. O cliente original
não foi executado; a textura WaterEffect já era correta e não foi regenerada.

## Revisão e regressões

A revisão independente encontrou e fechou três P2:

- Impacto exatamente no tick 44 gerava seis filhos antes da abertura.
  `burst` agora exige a sentinela `split`; impacto comum não divide o pai.
- Durante hold, endpoints anteriores faziam o renderer repetir um salto
  de 26,96 px a 20 Hz. Os endpoints visuais agora coincidem com a posição parada.
- Impacto durante change ainda desenhava SSFlame. A camada extra agora exige
  pai normal; o estado atravessa o evento e a cena.

RED inicial: 130 falhas/142 checks antes do reparo; GREEN inicial 146/0.
As regressões de revisão foram reproduzidas em RED 148/1, 157/2 e 158/1;
**suíte final Turtle 158 checks/0 falhas**, reexecutada pelo revisor. Probe
independente adicional: 18 cenários/4628 verificações/0 falhas, T1/T2/SS nos dois
sentidos a 30/60/120 FPS, igualdade real/previsão, geometria interpolada e
histórico imutável. Colisão real no tick 44 e hold foram revalidados isoladamente.
Relatório: `.tools/battle-execution/turtle-animation-review.md`.

## Captura temporal

Editor Godot nativo, com adaptador local Node para
`tests/capture_turtle_projectiles.gd`: SubViewport **1920×1080**, 270 quadros
em 60 FPS (4,5 s), incluindo 30 quadros de pausa. A captura usa Match e
ClassicSprite reais, T1/T2/SS nos dois sentidos. Quadros 090/145/195/209/230
foram inspecionados: faixa contínua e sequência bolha normal→abertura→seis
bolhas menores. Quadros 150 e 179 da pausa têm hash de bytes idêntico. Quadros completos em
`.tools/turtle-fix/gpu-frames/`; vídeo 411 KB, 1920×1080/60 FPS/270 quadros.

[Vídeo temporal](../turtle-projectiles/turtle-shots.mp4) ·
[Faixas](../turtle-projectiles/time-090.png) ·
[Abertura](../turtle-projectiles/time-195.png) ·
[Filhos](../turtle-projectiles/time-230.png).

Esta evidência Full HD é da correção Turtle; não substitui a recaptura da
matriz completa 0.20 nem comprova escuta, mouse manual ou aceite do usuário.

## Limites e fechamento

HUD, carga 3 s, limites de mira e trava SS foram preservados. A captura isolada
de projéteis não é QA completo do HUD/input. Dano, raio, velocidade inicial,
gravidade e dispersão dos filhos conservam a adaptação existente; órbita T2,
colisão refinada, dano/cratera e física especial integral não são anunciados
como paridade nativa. Armor e Boomer conservam suas regras próprias.

**Harness final aprovado: 7432 checks Godot, 16 testes Python e 29 partidas
completas (13 seeds + 16 mobiles), zero falhas; parse de todos os scripts
aprovado.** Log `.tools/turtle-fix/full-check-final.log`. Probe de recursos
na fonte: 154/0, log limpo. A primeira tentativa do harness foi
interrompida por conflito do nome `paused` com SceneTree somente no script de
captura; o nome foi corrigido e a rodada integral reiniciada.

**App/ZIP 0.20.1 reexportados**, exit0; assinatura ad-hoc verificada com
`codesign --verify --deep --strict`. ZIP de 210.315.916 bytes (aproximadamente
201 MiB), CRC e versões 0.20.1 no Info.plist interno conferidos. Smoke PCK
independente em `/tmp`: **170 checks/0 falhas/exit0**; modo packed, `res=` vazio,
`override.cfg=false` e TLS override vazio. Override ausente no ROOT e no PCK.

O único ERROR do smoke é o ambiental `get_system_ca_certificates` do macOS;
não houve SCRIPT ERROR nem leaks. O build registra os erros ambientais de
CA/editor_settings fora da sandbox; não declarar esses logs limpos.
Logs `.tools/turtle-fix/build-macos.log` e `.tools/turtle-fix/pck.log`;
hashes em `.tools/turtle-fix/release-artifacts.json`. Hashes de fonte/QA
permaneceram iguais após o harness; `git diff --check` passou. Pacote 0.20.0
preservado como baseline. Sem commit, push ou publicação nesta correção.
