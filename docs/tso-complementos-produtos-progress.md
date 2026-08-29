# TSO — simplificação dos complementos + seção de Produtos com altura dinâmica

Status: **implementado e validado no front (app 1.47), pendente de deploy em homologação.**
Frontend-only. Sem backend, sem migration.

## Contexto / problema

Na tela do TSO (`FrontEnd/lib/pages/tso_page.dart`, layout "workspace"):

1. A seção **"Observacoes e complementos"** misturava 9 campos num único `Wrap`.
   O cliente não usa cinco deles: **Retifica TSO, Prometido para, TSO anexo,
   Referência aro, Assinatura**.
2. A seção **Produtos** tinha altura fixa gigante mesmo vazia: `_buildBody`
   embrulhava tudo num `SizedBox(height: (maxHeight-96).clamp(720, 1200))` e
   `_buildProdutosWorkspace` usava `Expanded` + `ListView` interno — o card
   ocupava ~720‑1200 px com zero produtos.
3. O cabeçalho de Produtos (`Row` com título + `Spacer` + "Subtotal: X" +
   botão) estourava (`RenderFlex overflowed by 21px`) quando a coluna ficava
   estreita (≈540 px, faixa 980‑1320). **Bug pré‑existente**, sem teste que
   pegasse.

## Decisões

- **Não** remover colunas do banco (`tso.retifica_tso`, `referencia_aro`,
  `tso_anexo`, `assinatura`, `prometido_para`), nem os campos do
  `TsoCamposExtrasDTO` / `TsoEntity` / modelo `TsoCamposComplementares`. Dados
  históricos de TSOs antigos são preservados.
- Os 5 campos saem **da tela e da composição** (controllers, dispose, clear,
  preencher, foco/Tab). No salvamento, os valores desses campos vêm de
  `_registroAtual.camposComplementares` (getter `_camposComplementaresAnteriores`)
  — editar um TSO antigo **não zera** o histórico; TSO novo grava vazio.
- "Subtotal: X" sai do cabeçalho de Produtos (continua nos badges do cabeçalho
  do workspace e no Resumo). Cabeçalho vira `Wrap` "Produtos … [+ Adicionar]".
- Layout `>= 980`: `Row(crossAxisAlignment.start)` + `Column(mainAxisSize.min)`
  na coluna direita → altura dirigida pelo conteúdo; painel direito ancorado no
  topo. `< 980`: mantém abas, com `SizedBox` de altura baseada no viewport e
  cada aba num `SingleChildScrollView`.

## Mudanças (`FrontEnd/lib/pages/tso_page.dart`)

- Removidos: controllers `_retificaTsoCtrl` / `_referenciaAroCtrl` /
  `_tsoAnexoCtrl` / `_assinaturaCtrl`, campo `_prometidoPara`, método
  `_buildPrometidoParaField`. Limpezas correspondentes em dispose / 2 blocos de
  reset / `_preencherCampos`.
- Novo getter `_camposComplementaresAnteriores`; `_montarPayload` preserva os 5
  campos a partir dele.
- Novo `_buildComplementoField(controller, label)` — componente único p/ LM/Aro/
  Ponte (mesma altura, label, formatação).
- `_buildDetalhesWorkspace`: título "Complementos"; `Row` de 3 `Expanded`
  (LM/Aro/Ponte, largura igual) com fallback empilhado `< 360`; `Observacoes`
  `minLines: 2 / maxLines: 4`; `Expanded`+`ListView` → `LayoutBuilder`+`Column`.
- `_buildProdutosWorkspace`: cabeçalho `Wrap`; empty state = `Padding` compacto;
  itens num `for … ...[]` dentro de `Column(mainAxisSize.min)` (sem `Expanded`,
  sem lista com scroll próprio — TSO tem no máx. 5 itens).
- `_buildMedidasWorkspace`: `ListView` → `Column(mainAxisSize.min)`.
- `_buildWorkspaceArea`: breakpoints 1320/980 unificados (só muda o flex 7↔6);
  `crossAxisAlignment.start`, colunas `mainAxisSize.min`. Ramo estreito com
  `SizedBox` + `SingleChildScrollView` por aba.
- `_buildBody`: removido o `SizedBox(height: workspaceHeight)` e o cálculo.
- `lib/config/app_version.dart`: **1.46 → 1.47**.

## Testes

- Novo `FrontEnd/test/pages/tso_page_layout_test.dart` (4 casos, 1º teste de
  widget da tela): campos removidos ausentes / essenciais presentes; empty state
  compacto (card < 320 px); altura de Produtos cresce 1→3→5 itens; sem
  overflow/erro em 1680/1320/1100/900/720 px.
- Suíte completa: **110 verdes** (106 + 4).
- `flutter analyze`: só avisos pré‑existentes (`_buildHeader`,
  deprecations em `entrada_mercadoria_page`).
- `flutter build web --release` OK; `1.47` presente em `main.dart.js`.
- **Não** foi rodado `dart format` global: o projeto está no estilo antigo do
  formatter e `dart format` migraria o arquivo inteiro (~20 hunks não
  relacionados) para o "tall style". As adições foram formatadas à mão no
  padrão do arquivo.

## Verificação visual

Screenshots (golden gerado em teste, fonte Roboto do cache do Flutter),
1440 px, modo somente‑leitura: TSO vazio / 1 / 3 / 5 produtos — a seção de
Produtos cresce com o conteúdo; Complementos compacto (LM|Aro|Ponte + Obs.);
os 5 campos não aparecem. Observação: no golden o header do workspace (Número
TSO/Cliente/…) mostra label e valor sobrepostos — é artefato de animação não
estabilizada no teste (`pump` sem `pumpAndSettle`), não regressão; esse header
não foi tocado.

Confirmar na tela real em homologação após deploy (login executivo + caixa
aberto para exercitar edição/adicionar produto).

## Deploy

Homologação, conforme `README.md` + memória `deploy-procedure-hml`. **Sem
migration, sem backend.** Só frontend: `flutter build web` →
`/opt/erp/frontend/html/`. Validar `1.47` no `main.dart.js` e abrir um TSO.
