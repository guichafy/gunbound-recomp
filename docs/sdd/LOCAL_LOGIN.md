# Entrada local no desktop

REQ-LOGIN-01, REQ-01/02/27–30/49/52. O usuário pediu uma janela de login
adaptada à tela, criação local por New ID e entrada em tela cheia com o ID
autenticado. Essa extensão do treino offline não usa servidor.

## Plano e aceite

1. Configurar o ícone do projeto e dos executáveis macOS e Windows.
   A janela inicial deve caber na área útil do monitor e ficar centralizada.
   Usar a barra de título do sistema, pôster dourado, painel metálico,
   campos claros e botões azuis com início verde, como no print recebido.
2. Validar ID, senha e confirmação. Impedir substituição de uma conta,
   guardar somente o verificador com sal aleatório e rejeitar falha de
   leitura ou gravação. A primeira conta copia o perfil e as preferências
   anteriores, quando presentes, sem alterar os originais.
3. Manter progresso e opções por ID. Game Start válido abre o lobby em
   tela cheia com o nome registrado, também na sala e no loading.
   Manter a entrada direta do Android e a preparação isolada do smoke.
4. Verificar dimensões, cadastro, persistência, rejeições, isolamento,
   janela e entrada no jogo em perfil temporário. Reservar a matriz ao CI.

## Implementação e procedência

O [iniciador](../../scripts/launcher.gd) usa uma área lógica de 560 × 648
e mantém a proporção dentro de 90% da largura e 84% da altura útil do
monitor. A decoração é do sistema. Game Start restaura os 1280 × 800
lógicos do jogo e pede tela cheia. O ID registrado é passado ao Game
antes da leitura de perfil e permanece fixo nos dois painéis de ajustes.
O Android mantém a cena principal. No desktop, o argumento de smoke
encaminha à validação de perfil temporário que já existia no Game.

O ícone e o pôster de [assets/launcher](../../assets/launcher/) foram
gerados com GPT Image a partir das referências de marca fornecidas
pelo usuário ([fundo azul](https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcSyFRB8cwEPj5iCsVG_OMJnowEX6K6fD4wTNG19DzphDozUXS2UV2jEOr8&s=10)
e [logotipo](https://media.moddb.com/images/downloads/1/116/115378/xU4sxF0.png))
e da captura amarela do iniciador. O nome adotado foi Gunbound Recomp.
O PNG do piloto anterior foi preservado.

## Dados locais

[LocalAccounts](../../scripts/local_accounts.gd) aceita ID de 3 a 12 letras
ASCII, dígitos ou sublinhados. A comparação ignora caixa e a exibição usa a
grafia cadastrada. A senha tem de 8 a 128 caracteres. O cadastro grava em
diretório temporário e o renomeia após concluir o verificador e a cópia
inicial. Os arquivos de cada ID ficam em `user://accounts/id-<id minúsculo>/`.
O jogo continua usando `profile.json` e `profile-options.json` nessa pasta.
O arquivo global `user://launcher.json` contém idioma do iniciador, opção
de lembrar o ID e, quando habilitada, o ID. As opções do jogo são por conta.

O registro v1 em `login.json` usa PBKDF2-HMAC-SHA256 com 600 mil iterações,
sal aleatório de 16 bytes e saída de 32 bytes. Ver [RFC 8018 §5.2](https://www.rfc-editor.org/rfc/rfc8018#section-5.2)
e [parâmetros da OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html#pbkdf2).
A derivação usa Crypto do Godot em uma thread separada e a comparação
usa `constant_time_compare`. Não há recuperação de senha. O login separa
perfis de treino. Quem controla os arquivos locais pode modificá-los.

## Verificação local

- Godot 4.7.2, uma suíte de cada vez com perfil isolado. Passaram
  `test_local_login` (43), `test_lobby_settings` (14), `test_i18n` (292),
  `test_ci_smoke` (10) e `test_android_smoke` (13), total de 372.
  A derivação foi comparada a um vetor de `hashlib.pbkdf2_hmac`.
- Godot com GPU no macOS, perfil de teste e áudio desativado. Na área útil
  de 3024 × 1786, a janela abriu em 1296 × 1500. Cliques simulados em
  New ID, Create ID e Game Start levaram à tela cheia de 3024 × 1898.
  O ID Capitao apareceu no lobby, na sala e no loading. As outras áreas
  foram conferidas por geometria. Capturas locais em `.tools/login/`.
- `scripts/build_macos.py` exportou 0.20.5 universal. Assinatura local
  verificada com `codesign --verify --deep --strict` no app e no ZIP
  extraído. O ICNS contém dez representações, de 16 a 1024 pixels.
  A cópia extraída carregou a cena e o pôster em quatro quadros headless.
  O fluxo gráfico completo foi verificado no projeto.
- O usuário confirmou o cadastro e o login no macOS. Após substituir
  a cópia em Aplicativos pela versão testada, confirmou também o novo
  ícone no Dock e o acesso com a mesma conta. Os arquivos de dados
  permaneceram idênticos durante a instalação.
- A exportação Windows, o Android em emulador e a matriz completa
  ficam para o GitHub Actions.
