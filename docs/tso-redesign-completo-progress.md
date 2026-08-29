# TSO — redesenho visual completo da tela (app 1.48)

Status: **implementado e validado no front (app 1.48), pendente de deploy em homologação.**
Frontend-only (`FrontEnd/lib/pages/tso_page.dart`). Sem backend, sem migration.
Continuação de `tso-complementos-produtos-progress.md` (1.47).

## O que mudou

### Estrutura (antes → depois)

**Antes:** cabeçalho + botões + cards soltos de resumo (Subtotal/Total/Pago/
Saldo) no topo; workspace em `Row` de largura fixa (`SizedBox` 720–1200 px):
Produtos à esquerda, Medidas + Complementos empilhados numa coluna estreita à
direita; abas (`DefaultTabController`/`AppFormTabView`) abaixo de 980 px.

**Depois:** composição vertical única, sem abas, sem altura fixa, dirigida
pelo conteúdo, com o scroll vertical único da tela:

```
Cabeçalho (Nº TSO | Cliente | Vendedor | Referência | Data)  +  barra de ações
────────────────────────────────────────────────────────────────────────────
Produtos  (~75%)                                    │  Resumo do TSO (~25%)
────────────────────────────────────────────────────────────────────────────
Medidas / grau — LONGE | PERTO (OD/OE, 6 campos padronizados)
────────────────────────────────────────────────────────────────────────────
Complementos (~80%)                                 │  Custos (~20%)
────────────────────────────────────────────────────────────────────────────
Faixa informativa: vínculo master + condição de pagamento (só com TSO salvo)
```

Cada faixa vira `Column` (empilha) abaixo dos breakpoints: Produtos+Resumo
< 1080, Medidas Longe/Perto < 1040, Complementos+Custos < 980, cabeçalho vira
`Wrap` < 900.

### Padronização

- **`_denseDecoration`**: `contentPadding` unificado `h:12 / v:10` (~40 px de
  altura para todos os inputs equivalentes). Borda/raio/fill já vinham do
  `inputDecorationTheme`.
- **`_CampoMedida`**: largura fixa `_tsoCampoGrauLargura` (78) + `textAlign
  center` — os 6 campos de grau ficam idênticos entre OD/OE e Longe/Perto.
- **Escala de espaçamento**: consts `_tsoGap4/8/12/16/24` no topo do arquivo;
  todos os gaps saem dela.
- **`_tsoCard(widget)`**: card único da tela — `margin: zero`, contorno leve
  (`outlineVariant`), padding interno `_tsoGap16`. Usado por todas as faixas.
- **Barra de ações** (`_buildAcoesBar`): um único `Wrap`; todos `.icon`,
  altura padrão do M3. Hierarquia: Pagar = `FilledButton`; Novo TSO / Master /
  Emitir nota = `FilledButton.tonal`; Garantia / Troca = `OutlinedButton`.
- **Linha de produto** (`_buildProdutoItemFormCompact`): grade compacta
  `Produto | Qtd | Unit. | Subtotal | remover` numa linha só no desktop (quebra
  o campo Produto para cima em < 560 px); sem "Item N", chip de ID nem pill.
  Cabeçalho de grade (`_buildProdutosCabecalhoGrade`).
- **Custos** (`_buildCustoOperacionalField`): linha `AR [ Custo ]` + (só
  Executivo) `Custo real: R$ x` + lançamentos, recuados. Sem card por campo.
  Regra de segurança do Custo real inalterada: `registro.custosOperacionais`
  só vem preenchido do backend para o Executivo (nada de placeholder p/ o
  Operacional).
- **Resumo do TSO** (`_buildResumoConteudo`): Subtotal/Total/Pago + divisor +
  Saldo (forte) + destaque "Resta R$ x" / "TSO quitado" + mensagem. Ancorado
  no topo (`mainAxisSize.min`), não estica.

### Emissão de nota

`_buildBody` trata `_statusEmissaoNota != null` na raiz (tela inteira só com
`_buildStatusEmissaoCard`), no lugar do antigo early-return dentro de
`_buildDetalhesWorkspace`.

### Limpeza (código morto removido)

`_buildBodyLegacy`, `_buildHeader`, `_buildProdutosCard`, `_buildResumoValores`,
`_buildResumoFinanceiro`, `_buildPagamentoHistoricoItem`, `_buildVinculos`,
`_buildMedidas`, `_buildResumoWorkspace`, `_buildResumoBadges`,
`_buildDetalhesWorkspace`, `_buildOlhoColumn`/`_buildMedidaSection` e as classes
`_InfoBadge` / `_ResumoItem`. Também os `AppFormTabView`/`DefaultTabController`
da tela. Net: −806 linhas no arquivo.

## Regras de negócio

Nenhuma alterada. TSO, estoque, pagamento, Master, Garantia, Troca, fiscal,
custos, permissões, medidas e cálculos intactos — mudança 100% de apresentação.
Campos removidos da UI em 1.47 (Retifica TSO, Prometido para, TSO anexo,
Referência aro, Assinatura) continuam preservados no banco/DTO/modelo e no
salvamento (`_camposComplementaresAnteriores`).

## Validação

- `flutter analyze`: `tso_page.dart` e o teste **sem nenhum aviso** (some até o
  antigo `_buildHeader unused`). Resto do projeto: só avisos pré-existentes
  (deprecations em `entrada_mercadoria_page`, param em `controle_caixa_diario`).
- `flutter test`: **110 verdes**. `test/pages/tso_page_layout_test.dart`
  atualizado: cabeçalho + faixas presentes; empty state compacto (< 320 px);
  altura de Produtos cresce 1→3→5; **sem overflow em 1920 / 1600 / 1440 / 1366
  / 1100 / 900 / 720** com 3 produtos.
- `flutter build web --release`: OK, `1.48` no `main.dart.js`.
- Screenshots (golden de teste, Roboto): TSO vazio / 1 / 3 / 5 produtos +
  1366×768. Sem overflow, sem scroll horizontal; as faixas empilham nas
  larguras menores. (No golden o cabeçalho leva alguns frames a estabilizar o
  label flutuante — artefato de `pump`, não regressão.)
- **`dart format` global não rodado**: projeto no estilo antigo do formatter;
  rodar migraria o arquivo inteiro. Adições formatadas à mão no padrão do
  arquivo.

## Deploy

Homologação, conforme `README.md` + memória `deploy-procedure-hml`. Só
frontend: `flutter build web` → `/opt/erp/frontend/html/`. Validar `1.48` no
`main.dart.js` e abrir um TSO (login executivo + caixa aberto para exercitar
adicionar produto / medidas / custos na tela real).
