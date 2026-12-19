# Validação antes do merge e publicação na main

Plano para REQ-01/32/45/52, em complemento ao [experimento](MEDIA_CI_76_78.md).

1. Preservar a proteção estrita e os quatro nomes obrigatórios. Vincular
   Android ao resultado obrigatório sem serializar os builds do PR.
2. Antes do build na main, confirmar PR integrado, árvore Git idêntica e
   sucesso do workflow de PR para a ponta correspondente. Bloquear em
   caso de divergência ou falta de evidência.
3. Executar lint, suítes, partidas e grupos só no PR. Na main, importar
   recursos após aplicar a versão e manter os smokes dos binários novos,
   manifestos, fila e condições de publicação Android.
4. Testar os bloqueios localmente. Conferir os dois eventos no próximo
   PR e merge, com os testes do PR divididos em quatro categorias.
5. Promover os pacotes do PR na main quando o PR vier do próprio
   repositório. Detalhes na seção abaixo.

## Promoção dos pacotes do PR

O merge do [PR 83](https://github.com/guichafy/gunbound-recomp/pull/83)
mostrou o custo: o commit `0975c1ce` da main tem a mesma árvore
(`3cb74dac`) e o mesmo pai da ponta `b5a94459`. Mesmo assim, o
[push](https://github.com/guichafy/gunbound-recomp/actions/runs/50515127420)
repetiu o [run do PR](https://github.com/guichafy/gunbound-recomp/actions/runs/50509088206),
cerca de 57 minutos no desktop e 21 no Android. No desktop, as suítes
levaram 54 minutos; o build e o smoke do pacote, cerca de 1 minuto.

Fluxo no push para a main:

1. `verify_merge.py` aprova o merge e devolve o run do PR. Para PR de
   fork, o run fica vazio.
2. No PR, o job `version` sobe o artefato `release-plan` com a versão, o
   commit e a árvore que o run construiu. Na main, `promote.py decide`
   compara esse plano com a versão recalculada e a árvore da main e
   devolve `source_run`. Plano ausente, expirado ou com outra versão leva
   ao rebuild, não a uma falha. Isso cobre o PR atualizado antes de a tag
   do release anterior existir: ele calcula a versão sobre a tag antiga e
   pode chegar a outro número que a main.
3. Com `source_run`, o job `promote` baixa `desktop-*` e o APK de teste
   desse run. `promote.py` confere versão, árvore, plataforma, tamanho,
   SHA-256, checksum e smoke dos dois ZIPs antes de gravar qualquer coisa.
   Depois troca só o `commit` do manifesto pelo da main e registra
   `source_commit` e `source_run`. O ZIP e o `.sha256` ficam intactos.
4. O APK de teste é conferido por `validate_test_candidate` com os
   relatórios das APIs 24 e 36, que o PR passa a anexar ao artefato.
   Só o `candidate.apk`, a inspeção e os relatórios sobem na main; o APK
   de diagnóstico fica no run do PR.
5. Sem `source_run`, os jobs `desktop` e `android` rodam como antes na
   main, sem as suítes. Com a publicação Android assinada ligada, o APK
   de distribuição continua construído na main, porque exige os segredos.
6. O release aceita exatamente uma origem para o desktop: promoção ou
   build na main.

`package.py` grava a árvore Git (`tree`) no manifesto. Pacotes de runs
anteriores a essa mudança não têm o campo e não são promovidos; como a
proteção exige o PR atualizado, um PR antigo precisa de novo run.

## Resultado local e limites

O [PR 81](https://github.com/guichafy/gunbound-recomp/actions/runs/50300807807)
e o [push](https://github.com/guichafy/gunbound-recomp/actions/runs/50313680626)
iniciaram a mesma matriz. A proteção consultada exige PR atualizado e
quatro checks inclusive para administradores, sem revisão humana mínima.
O check de lint agora agrega os resultados e falha também se Android
falhar ou for pulado. A configuração remota permanece intacta.

O verificador aceitou a ponta 3afd06d2 e o merge ec801323 (árvore c0757dbb).
Exige o último workflow de PR da ponta bem-sucedido, os quatro checks e
Android. Se a API não fornecer a lista de PRs do run, a associação é pelo
SHA da ponta do PR integrado. A falta de resultados, push direto ou árvore
diferente bloqueia a publicação. O token do job de versão precisa de leitura
de conteúdo, Actions e PRs.

Passaram 156 testes de automação, Ruff, actionlint com a exceção de queue,
e o cálculo com título proposto. Sem disparo remoto ou medição de tempo.
No próximo merge, conferir ausência das 206 partidas, do TestClient e do
diagnóstico Android de teste na main. O APK de teste requer relatórios das
APIs 24 e 36. A distribuição assinada também exige diagnóstico e aceite
físico. Os ZIPs continuam verificados após extração.

Validação local da promoção: 172 testes de automação (inclui
`test_ci_promote.py` e os casos novos de `test_ci_verify_merge.py`), Ruff
com as regras do CI e actionlint 1.7.12 com a exceção de `queue`. O
download entre runs, o tempo do push e a release promovida só podem ser
confirmados no GitHub Actions, no primeiro merge com esta mudança.
