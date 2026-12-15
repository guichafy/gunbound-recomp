# Recursos e procedência

Consulte o [inventário por família](../docs/sdd/MEDIA_CI_76_78.md) e a
ADR-132. Use o TestClient clássico identificado em
[ci-tools.json](../.github/ci-tools.json) para conferir as fontes.

- `classic/` reúne mídia comprovada, dados de combate e tabelas de física.
  Confira os importadores em `scripts/` e os caminhos montados em execução.
  `xfs/` contém catálogos e recursos extraídos. Preserve os originais ao
  atualizar derivados em `hd/`.
- `openbound/` guarda dependências históricas ativas, incluindo o pivô e
  os MP3 do Nak. Preserve os créditos, as licenças e as contingências.
  Não consulte o projeto externo como fonte de novas regras ou arte.
- Em uma mudança de caminho, preserve o UID e os parâmetros do arquivo
  `.import`. Confira as referências de origem, os hashes de pixels e PCM
  e os filtros dos três presets em [export_presets.cfg](../export_presets.cfg).
  Documente a origem de qualquer alteração intencional nos manifestos.

Execute `./scripts/check.sh test_classic_asset_manifest test_original_mobiles test_ci_smoke`.
Se mudar o empacotamento, confira o recurso também no pacote extraído.
