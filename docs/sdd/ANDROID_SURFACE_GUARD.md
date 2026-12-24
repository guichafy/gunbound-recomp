# Tela preta ao voltar rápido no Android — REQ-ANDROID-V1 / ADR-169

## Sintoma

Em 24/12/2026, o smoke Android (execução 51507685404, API 36) apertou Home,
reabriu o jogo em seguida e encontrou a tela preta por 30 s. O jogo seguia
vivo. O log trazia `eglSwapBuffers failed: EGL_BAD_SURFACE` e não trazia `OnStop`.

## Causa

O defeito está em `GLSurfaceView.java` do Godot 4.7.2. O arquivo do ramo
principal do motor era igual em 24/12/2026.

1. O jogo desenha um quadro lento e o Android destrói a superfície.
2. O usuário volta e o Android cria outra antes de o quadro terminar.
3. No Android original, `surfaceDestroyed` espera a thread de desenho. No
   Godot essa espera foi removida para evitar travamentos do sistema.
4. A thread volta com uma superfície disponível e não percebe a troca. A
   entrega do quadro na superfície antiga falha e marca `mSurfaceIsBad`.
5. Só a perda da superfície limpa essa marca. Nenhum quadro é mais desenhado.

Quando o `OnStop` chega a tempo, o motor às vezes se recupera sozinho. Um
relato parecido no Godot (124773) foi fechado sem correção.

## Correção

Os eventos do motor continuam chegando ao jogo com o desenho parado.
`game.gd` inicia o vigia em `APPLICATION_FOCUS_IN` e o cancela em
`APPLICATION_FOCUS_OUT`. A cada 500 ms ele compara o contador de quadros:

- Se avançou em três conferências, termina sem tocar na superfície.
- Se parou, chama `surfaceDestroyed` e, 100 ms depois, `surfaceCreated` na
  tela do motor. A thread de desenho vê a perda e cria a superfície de novo.
- Repete até dez vezes por retorno e registra `Android surface:` no log.

O contexto gráfico, o modelo, o RNG e o perfil não mudam. Fora do Android o
vigia não é criado.

## Validação

Emulador API 36, ARM64, Godot 4.7.2 e motor do APK 0.27.2. A lentidão de
900 ms por quadro foi provocada só nas cópias de teste.

| Cenário | Sem o vigia | Com o vigia |
| --- | --- | --- |
| Projeto mínimo, 8 retornos de 1,15 a 1,35 s | 8 travaram | nenhum travou, 7 reparos |
| Jogo, 5 retornos de 1,15 a 1,35 s | 5 com tela 100% preta | nenhum travou, 2 reparos |

Nos outros três retornos do jogo com o vigia, o motor se recuperou sozinho.
Em velocidade normal, seis retornos de 0 a 3 s não geraram reparo nem erro.
`test_android_surface_guard` simula a thread de desenho. Ela não cobre as
chamadas Java, conferidas só no emulador.

## Limites

- API 24 e o smoke completo ficam para o CI. Sem teste em aparelho físico.
- A tela pode ficar preta por cerca de 0,6 s antes do reparo.
- O vigia depende de `GodotGLRenderView`. Ao trocar a versão do Godot, repetir
  a comparação e remover o vigia se o motor já corrigir a corrida.
