# Controle Bancário Real — Progresso

Plano completo: `C:\Users\felip\.claude\plans\woolly-stargazing-honey.md`

## Blocos

- [x] Bloco 1 — Modelo de movimentação bancária
- [x] Bloco 2 — Saldo e extrato
- [x] Bloco 3 — Saldo inicial e ajuste
- [x] Bloco 4 — Pagamento direto
- [x] Bloco 5 — Recebimento direto (inclui criação do catálogo "Categoria do Recebimento",
      antecipado do Bloco 7 porque o Recebimento Direto já exige essa categoria)
- [x] Bloco 6 — Integração com Contas a Pagar (+ remoção da categoria do título)
- [x] Bloco 7 — Integração com Contas a Receber
- [x] Bloco 8 — Transferências
- [x] Bloco 9 — Estornos
- [x] Bloco 10 — Relatórios
- [x] Bloco 11 — Permissões e segurança
- [x] Bloco 12 — Testes integrados
- [x] Bloco 13 — Migrations
- [x] Bloco 14 — Validações técnicas
- [x] Bloco 15 — Atualização de versão
- [x] Bloco 16 — Deploy conforme README

## Bloco 1 — Modelo de movimentação bancária

Status: concluído.

- `MovimentacaoBancariaEntity` (tabela `movimentacoes_bancarias`), espelhando o padrão de
  `CaixaMovimentoEntity`, estende `AuditSoftDeleteEntity` (cobre criadoPor/criadoEm herdados).
- Saldo não é cacheado: é sempre `SUM(ENTRADA) - SUM(SAIDA)` calculado por
  `MovimentacaoBancariaRepository.calcularSaldo`. Estorno é sempre uma nova linha de sinal
  oposto (nunca edita/apaga a original), então o saldo se autocorrige sem lógica especial.
- Idempotência de baixa garantida em nível de banco de dados: `UNIQUE` em
  `conta_pagar_baixa_id` e `conta_receber_baixa_id` (nulos não colidem no MariaDB/H2).
- `origem` e `tipo` são enums estruturados (`MovimentacaoBancariaOrigem`,
  `MovimentacaoBancariaTipo`), sem texto livre.

Arquivos:

- `BackEnd/src/main/java/erp_api/core/movimentacaobancaria/entity/MovimentacaoBancariaEntity.java`
- `BackEnd/src/main/java/erp_api/core/movimentacaobancaria/enums/MovimentacaoBancariaTipo.java`
- `BackEnd/src/main/java/erp_api/core/movimentacaobancaria/enums/MovimentacaoBancariaOrigem.java`
- `BackEnd/src/main/java/erp_api/core/movimentacaobancaria/repository/MovimentacaoBancariaRepository.java`
- `BackEnd/src/test/java/erp_api/core/movimentacaobancaria/repository/MovimentacaoBancariaRepositoryTest.java`

Testes: `mvnw.cmd -Dtest=erp_api.core.movimentacaobancaria.repository.MovimentacaoBancariaRepositoryTest test`
— 5/5 passando (saldo soma entradas/subtrai saídas, saldo zero sem movimentações, estorno
preserva histórico e zera o efeito no saldo, unicidade de `conta_pagar_baixa_id`, saldo inicial
único por conta). `mvnw.cmd compile` — build completo do backend limpo, sem regressão.

## Bloco 2 — Saldo e extrato

Status: concluído.

- `MovimentacaoBancariaServiceImpl.saldo` delega para `repository.calcularSaldo` (sob demanda,
  não cacheado). `extrato` calcula o saldo-após-movimento sobre a sequência cronológica
  **completa** antes de aplicar qualquer filtro (período, tipo, origem, categoria, valor,
  histórico/observação) — assim o saldo mostrado em cada linha reflete a posição real na conta,
  mesmo quando o filtro esconde outras linhas.
- `registrar(...)` é o ponto de entrada único que todos os blocos seguintes (saldo inicial,
  ajuste, pagamento/recebimento direto, baixa AP/AR, transferência, estorno) vão usar para
  gravar uma movimentação: valida empresa, tipo/origem/valor/histórico obrigatórios, conta
  bancária existente e ativa, e barra duplicidade de `contaPagarBaixaId`/`contaReceberBaixaId`
  como reforço de idempotência (a trava definitiva é a constraint UNIQUE do Bloco 1).
- Endpoints: `GET /bancos/{id}/saldo`, `GET /bancos/{id}/extrato` (filtros via query params).
- Frontend: nova tela "Extrato" (ícone na lista de Bancos) mostra saldo atual, filtros
  (período, entrada/saída, origem, busca no histórico) e a lista com data/histórico/origem/
  categoria/entrada/saída/saldo após/usuário.

Arquivos:

- `BackEnd/.../movimentacaobancaria/dto/MovimentacaoBancariaResponseDTO.java`,
  `MovimentacaoBancariaSaldoResponseDTO.java`, `MovimentacaoBancariaExtratoFiltroDTO.java`
- `BackEnd/.../movimentacaobancaria/service/MovimentacaoBancariaService.java` + `Impl`
- `BackEnd/.../movimentacaobancaria/controller/MovimentacaoBancariaController.java`
- `BackEnd/src/test/.../movimentacaobancaria/service/MovimentacaoBancariaServiceImplTest.java`
- `FrontEnd/lib/models/movimentacao_bancaria.dart`
- `FrontEnd/lib/services/movimentacao_bancaria_service.dart`
- `FrontEnd/lib/pages/extrato_bancario_page.dart`
- `FrontEnd/lib/pages/banco_tab_page.dart` (botão "Extrato" por conta)

Testes: `mvnw.cmd -Dtest="erp_api.core.movimentacaobancaria.**" test` — 13/13 passando.
`mvnw.cmd compile` — build limpo. `flutter analyze` nos arquivos novos/alterados — sem issues.

## Bloco 3 — Saldo inicial e ajuste

Status: concluído.

- `POST /bancos/{id}/saldo-inicial`: gera uma `ENTRADA`/`SALDO_INICIAL`. Bloqueado por
  `existsByBancoIdAndEmpresaIdAndOrigemAndEstornadoEmIsNull` — não é possível lançar duas vezes
  para a mesma conta enquanto o lançamento anterior não for estornado.
- `POST /bancos/{id}/ajustes`: gera `ENTRADA` ou `SAIDA`/`AJUSTE` com motivo obrigatório. Nunca
  edita saldo diretamente — sempre é uma nova movimentação.
- Ambos reutilizam `registrar(...)` do Bloco 2 (validações de conta ativa/empresa/valor) e
  retornam o saldo já atualizado (`saldoApos`) calculado após a gravação.
- Frontend: menu de ações na tela de Extrato ("Lançar saldo inicial" / "Ajuste de saldo") com
  diálogos de formulário.

Arquivos:

- `BackEnd/.../movimentacaobancaria/dto/MovimentacaoBancariaSaldoInicialRequestDTO.java`,
  `MovimentacaoBancariaAjusteRequestDTO.java`
- `BackEnd/.../movimentacaobancaria/service/MovimentacaoBancariaService.java` + `Impl`
  (`lancarSaldoInicial`, `lancarAjuste`)
- `BackEnd/.../movimentacaobancaria/controller/MovimentacaoBancariaController.java`
  (`/saldo-inicial`, `/ajustes`)
- `FrontEnd/lib/services/movimentacao_bancaria_service.dart` (`lancarSaldoInicial`, `lancarAjuste`)
- `FrontEnd/lib/pages/extrato_bancario_page.dart` (diálogos)

Testes: `mvnw.cmd clean test -Dtest="erp_api.core.movimentacaobancaria.**"` — 15/15 passando
(saldo inicial único por conta, ajuste aceita entrada/saída com motivo obrigatório).
`mvnw.cmd compile` limpo. `flutter analyze` sem issues.

## Blocos 4 e 5 — Pagamento direto e Recebimento direto

Status: concluído.

- Novo catálogo **Categoria do Recebimento** (`erp_api.core.categoriarecebimento`), espelhando
  `CategoriaDespesaEntity/Service` 1:1 (mesmos defaults seedados na primeira consulta: Venda,
  Serviços, Juros recebidos, Bonificação, Aporte, Outros recebimentos). Antecipado deste bloco
  porque o Recebimento Direto (Bloco 5) já exige essa categoria — o plano original previa criá-la
  só no Bloco 7, mas a ordem de execução do próprio pedido coloca o Bloco 5 antes.
- `POST /bancos/{id}/pagamentos-diretos`: exige `categoriaDespesaId` ativo da empresa, gera
  `SAIDA`/`PAGAMENTO_DIRETO`. Não cria Conta a Pagar (testado explicitamente).
- `POST /bancos/{id}/recebimentos-diretos`: exige `categoriaRecebimentoId` ativo da empresa, gera
  `ENTRADA`/`RECEBIMENTO_DIRETO`. Não cria Conta a Receber.
- Frontend: dois novos itens no menu de ações do Extrato, cada um com diálogo próprio
  (data, valor, categoria via dropdown, histórico, fornecedor/cliente opcional, documento,
  observação).

Arquivos:

- `BackEnd/.../categoriarecebimento/**` (entity, repository, service, controller, DTOs) — módulo novo
- `BackEnd/.../movimentacaobancaria/dto/MovimentacaoBancariaPagamentoDiretoRequestDTO.java`,
  `MovimentacaoBancariaRecebimentoDiretoRequestDTO.java`
- `BackEnd/.../movimentacaobancaria/service/MovimentacaoBancariaService.java` + `Impl`
  (`lancarPagamentoDireto`, `lancarRecebimentoDireto`)
- `BackEnd/.../movimentacaobancaria/controller/MovimentacaoBancariaController.java`
  (`/pagamentos-diretos`, `/recebimentos-diretos`)
- `FrontEnd/lib/services/categoria_recebimento_service.dart` (novo, reaproveita `CatalogoOption`)
- `FrontEnd/lib/services/movimentacao_bancaria_service.dart` (`lancarPagamentoDireto`,
  `lancarRecebimentoDireto`)
- `FrontEnd/lib/pages/extrato_bancario_page.dart` (diálogos)

Testes: `mvnw.cmd clean test -Dtest="erp_api.core.movimentacaobancaria.**,erp_api.core.categoriarecebimento.**"`
— 23/23 passando. `mvnw.cmd compile` limpo. `flutter analyze` (arquivo a arquivo e completo) —
sem issues novos (os 10 avisos pré-existentes no projeto não têm relação com este trabalho).

## Bloco 6 — Integração com Contas a Pagar (regra crítica)

Status: concluído. Este foi o bloco de maior risco do pedido (mexe em fluxo financeiro já em
produção) — investigação completa antes de qualquer edição, testes antes e depois em todo o
módulo `contapagar`.

**Categoria da Despesa removida do título:**
- `ContaPagarEntity.categoriaDespesa`: coluna deixou de ser `NOT NULL` (dado histórico
  preservado, novos títulos não preenchem mais); `normalize()` não força mais o valor.
- Removida de `ContaPagarRequestDTO` (cadastro manual), `ContaPagarDuplicataEntradaRequestDTO`
  (geração automática pela Entrada de Mercadoria) e `ContaPagarEntradaAtualizacaoRequestDTO`
  (edição do título via Entrada de Mercadoria/Custo TSO).
- `ContaPagarServiceImpl`: removida a validação/gravação de categoria em `create`,
  `createDuplicatasEntrada`, `update` e `updateByEntradaMercadoria` (esse último também parou de
  sincronizar categoria de volta para a `EntradaMercadoriaEntity` — a entrada mantém sua própria
  categoria para uso interno, só não propaga mais para o título). Método
  `resolveCategoriaDespesaAtualizacao` (só existia para essa sincronização) foi removido.
- `ContaPagarEntradaMercadoriaServiceImpl` (bridge do Custo TSO): `TituloCustoTso` perdeu os
  campos de categoria; `applyTitulo`/`novaDuplicata`/`atualizarTitulo` não tocam mais a
  categoria do título. A entrada continua exigindo e validando sua própria categoria
  (`resolveClassificacaoTitulo`/`classificacaoHistoricaInalterada` inalterados) — só o repasse
  para o título foi cortado.

**Categoria + Conta Bancária passam a pertencer à baixa:**
- `ContaPagarBaixaEntity` ganhou `bancoId`, `categoriaDespesaId`, `categoriaDespesaNome`,
  `movimentacaoBancariaId`, `estornadoEm`, `estornadoPor`.
- `ContaPagarBaixaRequestDTO` e `ContaPagarBaixaLoteRequestDTO` (baixa em lote) ganharam
  `bancoId`/`categoriaDespesaId` obrigatórios — a baixa em lote aplica a mesma categoria/conta a
  todos os títulos selecionados.
- `registrarBaixaInterna`: dentro da mesma transação da baixa, valida banco (existe, ativo, da
  empresa) e categoria (existe, ativa, da empresa), grava na baixa, cria a
  `MovimentacaoBancariaEntity` (`SAIDA`/`CONTAS_PAGAR`) vinculada a `contaPagarId` +
  `contaPagarBaixaId`, e grava o id da movimentação de volta na baixa. Se qualquer passo falhar,
  tudo reverte (já era `@Transactional`).
- `ContaPagarBaixaResponseDTO` expõe os novos campos para o frontend.

**Frontend:** formulário de cadastro/edição do título perdeu o campo Categoria da Despesa; o
modal de baixa (individual e em lote) ganhou os dois campos obrigatórios (Categoria da Despesa +
Conta Bancária de saída), com bancos/categorias carregados junto dos outros lookups da página.
Telas de Entrada de Mercadoria (duplicatas, edição financeira do Custo TSO) também perderam o
campo de categoria do título. Exibições de categoria em listas/detalhes viram
`baixa.categoriaDespesaNome ?? título.categoriaDespesa (legado) ?? '-'`.

Arquivos principais: `ContaPagarEntity/BaixaEntity`, os DTOs citados,
`ContaPagarServiceImpl`, `ContaPagarEntradaMercadoriaServiceImpl`,
`FrontEnd/lib/models/conta_pagar.dart`, `FrontEnd/lib/pages/contas_pagar_tab_page.dart`,
`FrontEnd/lib/pages/baixa_agrupada_page.dart`, `FrontEnd/lib/widgets/entrada_duplicatas_dialog.dart`,
`entrada_duplicatas_edit_section.dart`, `entrada_pagamento_section.dart`.

Testes: `mvnw.cmd clean test` (suíte **completa** do backend) — **278/278 passando**, 0 falhas,
0 erros — confirma que nada em TSO/Entrada de Mercadoria/Carnê/Caixa quebrou. Novo
`ContaPagarBaixaServiceTest` (5 testes: exige banco, exige categoria, gera movimentação vinculada
corretamente, título não guarda mais categoria, segunda baixa é bloqueada sem duplicar
movimentação). `ContaPagarEntradaAtualizacaoServiceTest` e `ContaPagarDuplicataEntradaServiceTest`
reescritos para a nova regra (9/9 e 6/6). `flutter test` — suíte **completa** do frontend —
**92/92 passando**. `flutter analyze` completo sem issues novos.

## Bloco 7 — Integração com Contas a Receber

Status: concluído. Diferente do AP, o título de AR **mantém** `categoriaReceita` (string livre) —
a regra crítica do pedido é explícita só para Contas a Pagar; decisão confirmada no plano.

- Reaproveitado o que já existia: `ContaReceberEntity.bancoId` (vindo da Forma de Pagamento) e
  `valorBruto/taxaPercentual/valorTaxa/valorLiquido`, calculados desde antes deste trabalho.
- **Categoria do Recebimento + Conta Bancária pertencem à baixa**: `ContaReceberBaixaEntity`
  ganhou os mesmos campos que o AP (`bancoId`, `categoriaRecebimentoId`,
  `categoriaRecebimentoNome`, `movimentacaoBancariaId`, `estornadoEm`, `estornadoPor`).
  `ContaReceberBaixaRequestDTO`/`ContaReceberBaixaLoteRequestDTO` exigem os dois campos.
- **Taxa sem duplicar**: investigando `registrarBaixaEmLote` descobri que ele **já** usa
  `entity.getValorLiquido()` como `valorRecebido` — ou seja, o valor recebido na baixa já é o
  líquido (a UI da baixa individual também já pré-preenche com `conta.valorLiquido`). Por isso a
  movimentação bancária usa `request.valorRecebido()` **diretamente**, sem subtrair a taxa de
  novo — subtrair de novo teria causado exatamente a "taxa dupla" que o pedido pede para evitar.
- Venda em cartão continua sem tocar o saldo até a baixa (nenhuma mudança nesse comportamento
  já existente — só confirmado com um teste dedicado).
- Frontend: modal de baixa (individual e em lote) ganhou os dois campos obrigatórios; a Conta
  Bancária vem pré-selecionada a partir de `conta.bancoId` quando a Forma de Pagamento já tinha
  uma vinculada (o usuário pode trocar). Diálogo de baixa em lote (`_BatchConfirmDialog`) passou
  a ser compartilhado entre Contas a Pagar e Contas a Receber com rótulo de categoria configurável.

Arquivos principais: `ContaReceberBaixaEntity`, os DTOs de baixa, `ContaReceberServiceImpl`,
`FrontEnd/lib/models/conta_receber.dart`, `FrontEnd/lib/pages/contas_receber_tab_page.dart`,
`FrontEnd/lib/pages/baixa_agrupada_page.dart`.

Testes: novo `ContaReceberBaixaServiceTest` (5 testes: exige banco, exige categoria, movimentação
usa o valor líquido sem subtrair taxa de novo, venda não baixada não gera movimentação, segunda
baixa bloqueada sem duplicar). `mvnw.cmd clean test` completo — **283/283 passando**.
`flutter analyze`/`flutter test` completos — sem issues novos, **92/92 passando**.

## Bloco 8 — Transferência entre contas

Status: concluído.

- Novo módulo `erp_api.core.transferenciabancaria`: `TransferenciaBancariaEntity` (cabeçalho:
  contaOrigemId, contaDestinoId, valor, data, histórico, ids das duas movimentações, campos de
  estorno já reservados para o Bloco 9) + serviço que, numa única transação, cria o cabeçalho e
  as duas pernas (`SAIDA` na origem, `ENTRADA` no destino), ambas `origem=TRANSFERENCIA` e
  vinculadas ao cabeçalho via `transferenciaId`.
- Transferência nunca gera receita/despesa: nenhuma das duas movimentações tem
  `categoriaDespesaId`/`categoriaRecebimentoId`/`contaPagarId`/`contaReceberId` — testado
  explicitamente.
- Bloqueia transferência para a mesma conta (origem = destino).
- Frontend: item "Transferência entre contas" no menu de ações do Extrato (a conta atual já
  entra como origem; escolhe-se o destino entre as demais contas ativas).

Arquivos: `BackEnd/.../transferenciabancaria/**` (entity, repository, service, controller, DTOs),
`FrontEnd/lib/models/transferencia_bancaria.dart`, `services/transferencia_bancaria_service.dart`,
`pages/extrato_bancario_page.dart`.

Testes: novo `TransferenciaBancariaServiceImplTest` (3 testes: gera exatamente duas
movimentações corretamente vinculadas com os saldos esperados, nunca gera receita/despesa,
bloqueia origem=destino). `mvnw.cmd clean test` completo — **286/286 passando**. `flutter
analyze`/`flutter test` completos — **92/92 passando**.

## Bloco 9 — Estornos

Status: concluído.

- `MovimentacaoBancariaServiceImpl.registrarEstorno(original, usuarioId)`: mecanismo único usado
  por todo o sistema — **nunca edita nem apaga** a movimentação original. Sempre **insere** uma
  nova movimentação de tipo oposto (`origem=ESTORNO`, mesmo valor, mesma categoria/vínculo,
  histórico `"Estorno de: ..."`), ligada à original via `movimentacaoOrigemEstornoId`, e apenas
  marca a original com `estornadoEm`/`estornadoPor`/`movimentacaoEstornoId`. O estorno
  deliberadamente não copia `contaPagarBaixaId`/`contaReceberBaixaId` (são `UNIQUE` — copiá-los
  colidiria). Bloqueia estornar a mesma movimentação duas vezes (`ConflictException`).
- `POST /movimentacoes-bancarias/{id}/estorno` (`estornarLancamentoDireto`): estorna saldo
  inicial, ajuste, pagamento direto ou recebimento direto diretamente pela movimentação. Bloqueia
  explicitamente estornar por aqui uma movimentação vinda de baixa de Contas a Pagar/Receber ou
  de transferência (mensagem orienta a usar o fluxo próprio) e bloqueia estornar um estorno.
- `POST /contas-pagar/{id}/baixas/estorno` / `POST /contas-receber/{id}/baixas/estorno`
  (`estornarBaixa`): localiza a baixa ativa do título, chama `registrarEstorno` sobre a
  movimentação bancária vinculada a ela, marca a baixa como estornada (nunca soft-delete) e
  reabre o título (`situacao=ABERTO`) — liberando uma nova baixa completa para o mesmo título
  (parcelamento continua sendo o mecanismo para dividir valores/categorias, conforme decisão já
  validada). Bloqueia estornar uma baixa já estornada e bloqueia estornar uma baixa sem
  movimentação bancária vinculada (dado legado).
- `POST /transferencias-bancarias/{id}/estorno`: estorna **as duas pernas juntas** (nunca só uma)
  chamando `registrarEstorno` na movimentação de origem e na de destino, e marca o cabeçalho da
  transferência como estornado. Bloqueia estornar a mesma transferência duas vezes.
- **Correção de causa raiz encontrada durante a implementação** (investigação exigida pelo
  `CLAUDE.md` antes de mexer em código): `loadBaixasAtivas` em `ContaPagarServiceImpl` e
  `ContaReceberServiceImpl` não excluía baixas já estornadas ao somar `valorPago`/selecionar a
  baixa "ativa" — corrigido para pular baixas com `estornadoEm != null`. O guard de "já existe
  baixa ativa" (que antes bloqueava permanentemente uma nova baixa após qualquer baixa anterior)
  também foi ajustado para só considerar baixas **não estornadas**, liberando corretamente uma
  nova baixa completa após um estorno.
- **Segunda correção de causa raiz, encontrada por leitura cuidadosa (não por teste falhando)**:
  o método pré-existente `reabrir()` (em ambos os serviços) apenas fazia soft-delete da baixa
  (`deleted=true`) ao reabrir um título pago, sem nunca tocar a movimentação bancária vinculada a
  ela. Antes deste bloco isso era inofensivo (baixa não tocava o banco); a partir do Bloco 6/7,
  toda baixa nova gera uma movimentação bancária real — deixar `reabrir()` como estava permitiria
  reabrir um título pago via essa rota antiga e deixar o lançamento bancário órfão, permanentemente
  não revertido, quebrando a integridade entre o módulo de AP/AR e o extrato bancário. Corrigido:
  `reabrir()` agora bloqueia (`BusinessException`, orientando a usar "Estornar baixa") sempre que
  a baixa ativa tiver `movimentacaoBancariaId` preenchido; o soft-delete antigo continua
  funcionando apenas para baixas legadas sem movimentação bancária vinculada.
- Frontend: botão "Estornar" (ícone `undo`) nas linhas do Extrato para lançamentos diretos/saldo
  inicial/ajuste; botão "Estornar transferência" para movimentações de origem `TRANSFERENCIA`
  (chama o estorno pelo `transferenciaId` da própria movimentação, revertendo as duas pernas).
  Nas telas de Contas a Pagar e Contas a Receber, a ação "Reabrir" é substituída por "Estornar
  baixa" sempre que a baixa ativa tiver movimentação bancária vinculada (mantendo "Reabrir"
  apenas para os casos legados em que ele ainda é válido).

Arquivos: `MovimentacaoBancariaServiceImpl` (`registrarEstorno`, `estornarLancamentoDireto`,
`buscarPorIdEEmpresa`), `MovimentacaoBancariaEstornoController` (novo),
`TransferenciaBancariaService(Impl)`/`Controller` (`estornar`), `ContaPagarServiceImpl`/
`ContaReceberServiceImpl` (`estornarBaixa`, correções em `loadBaixasAtivas`, guard de baixa
ativa, guard em `reabrir`), `ContaPagarService`/`ContaReceberService` (interfaces),
`ContaPagarController`/`ContaReceberController` (`POST .../baixas/estorno`),
`FrontEnd/lib/services/movimentacao_bancaria_service.dart` (`estornar`),
`services/transferencia_bancaria_service.dart` (`estornar`),
`services/conta_pagar_service.dart`/`conta_receber_service.dart` (`estornarBaixa`),
`pages/extrato_bancario_page.dart`, `pages/contas_pagar_tab_page.dart`,
`pages/contas_receber_tab_page.dart`.

Testes: `TransferenciaBancariaServiceImplTest` +2 (`estornarReverteAsDuasPernasJuntas`,
`naoPermiteEstornarTransferenciaJaEstornada`); `ContaPagarBaixaServiceTest` +4
(`estornarBaixaReabreOTituloEReverteAMovimentacaoSemApagarHistorico`,
`naoPermiteEstornarBaixaJaEstornada`, `aposEstornoUmaNovaBaixaPodeSerRegistradaParaOMesmoTitulo`,
`reabrirBloqueiaQuandoBaixaAtivaPossuiMovimentacaoBancariaVinculada`,
`reabrirContinuaFuncionandoParaBaixaLegadaSemMovimentacaoBancaria` — 10 testes no total agora);
`ContaReceberBaixaServiceTest` espelhando os mesmos casos (9 testes no total agora);
`MovimentacaoBancariaServiceImplTest` com os testes de estorno já adicionados
(`registrarEstornoInsereLinhaOpostaEMarcaOriginalSemEditarValores`,
`naoPermiteEstornarDuasVezes`, `estornarLancamentoDiretoBloqueiaOrigemDeBaixaOuTransferencia`,
`estornarLancamentoDiretoFuncionaParaPagamentoDireto`). `mvnw.cmd clean test` completo —
**301/301 passando**, 0 falhas, 0 erros. `flutter analyze` sem apontamentos e `flutter test`
completo — **92/92 passando**.

## Bloco 10 — Relatórios

Status: concluído.

Investigação inicial (exigida pelo plano): `RelatorioService.buscar(fonte, ...)` é um
dispatcher genérico por `RelatorioFonte` — cada fonte devolve uma lista plana de DTOs de
resposta já existentes do próprio módulo (`ContaPagarResponseDTO`, `CaixaDiarioResponseDTO`
etc.), filtrada por `RelatorioEmpresaScopeService` (uma empresa, lista de empresas ou "todas").
No Flutter, `ReportBuilderService`/`ReportSource` consomem essa lista via `ReportRecord`
(`Map<String,dynamic>` livre) com filtro/agrupamento/subtotal por empresa genéricos — não é
preciso um relatório por tipo de consulta, uma única fonte bem coluna-da já cobre extrato,
período, categoria, origem etc. via filtro.

- Duas fontes novas, seguindo exatamente esse padrão:
  - `movimentacoesBancarias`: todas as movimentações bancárias das empresas do escopo, mais
    recentes primeiro, com banco/categoria já resolvidos. Cobre **extrato por conta** (filtro de
    banco), **entradas/saídas por período** (filtro de tipo + data), **pagamentos/recebimentos
    diretos** (filtro de origem), **por categoria de despesa/recebimento** (coluna/filtro
    categoria), **por origem AP/AR** (filtro de origem), **transferências** (origem=
    Transferencia) e **estornos** (origem=Estorno ou coluna "Estornada") — tudo com uma única
    fonte filtrável/agrupável, exatamente como Contas a Pagar/Receber já funcionam hoje.
  - `saldosBancarios`: saldo atual de cada conta bancária (inclui contas inativas — relatório
    mostra o retrato histórico completo, diferente das telas de lançamento que só oferecem
    contas ativas).
  - Ambas leem a categoria da **movimentação bancária** (que por sua vez herda da baixa/
    lançamento direto), nunca do título de AP/AR — confirma a regra crítica do pedido.
- `MovimentacaoBancariaService.listarParaRelatorio(empresaIds)` /
  `.listarSaldosParaRelatorio(empresaIds)` (novos): agregam bancos/categorias de **todas** as
  empresas do escopo num único resultado consolidado (suporta o "todas as empresas" que o
  relatório genérico já oferece para as outras fontes).
- **Bug de causa raiz corrigido durante a investigação** (não relacionado a nenhuma mudança
  deste bloco, mas encontrado ao reler `toResponse` para reaproveitá-lo no relatório):
  `MovimentacaoBancariaServiceImpl.extrato()` sempre devolvia `categoriaRecebimentoNome=null`
  (hardcoded), mesmo quando a movimentação tinha um `categoriaRecebimentoId` válido — só
  `categoriaDespesaNome` era resolvido por mapa. Isso significa que **todo recebimento direto ou
  baixa de Contas a Receber aparecia sem nome de categoria no extrato bancário** desde o Bloco
  5/7. Corrigido resolvendo `categoriasRecebimento` da mesma forma que `categoriasDespesa` já
  era resolvido.
- `MovimentacaoBancariaResponseDTO` e `MovimentacaoBancariaSaldoResponseDTO` ganharam o campo
  `empresaId` (usado pela consolidação "todas as empresas" do relatório, no mesmo padrão de
  `CaixaDiarioResponseDTO`). Único ponto de construção de cada um já era interno ao service —
  sem impacto em outros módulos.
- Frontend: `ReportSource.movimentacoesBancarias`/`saldosBancarios` registradas em
  `report_builder.dart` (label, descrição, `hasCompanyContext=true`) e em
  `report_builder_service.dart` (`ReportSourceDefinition` com colunas/filtros/métricas,
  `_loadMovimentacoesBancariasRecords`/`_loadSaldosBancariosRecords`, métricas `entradas`/
  `saidas`/`saldoLiquido`/`saldoTotal`) — aparecem automaticamente na tela de Relatórios
  (`reports_page.dart`) já existente, sem precisar de nenhuma tela nova.

Arquivos: `RelatorioFonte` (2 valores novos), `RelatorioService` (2 casos no switch + injeção de
`MovimentacaoBancariaService`), `MovimentacaoBancariaService`/`Impl` (`listarParaRelatorio`,
`listarSaldosParaRelatorio`, fix do `categoriaRecebimentoNome` no `extrato`),
`MovimentacaoBancariaResponseDTO`/`MovimentacaoBancariaSaldoResponseDTO` (+`empresaId`),
`BancoRepository`/`BancoService` (`listAllEntitiesForReport`),
`MovimentacaoBancariaRepository` (`findAllByEmpresaIdInOrderByDataDescIdDesc`),
`FrontEnd/lib/models/report_builder.dart`, `services/report_builder_service.dart`,
`models/movimentacao_bancaria.dart` (+`empresaId` nos dois modelos).

Testes: `MovimentacaoBancariaServiceImplTest` +3
(`extratoResolveNomeDaCategoriaDeRecebimentoAssimComoResolveADeDespesa` — cobre o bug de causa
raiz, `listarParaRelatorioResolveBancoECategoriaEntreVariasEmpresas`,
`listarSaldosParaRelatorioRetornaSaldoDeCadaContaIncluindoInativas` — 20 testes no total agora);
novo `test/services/report_builder_movimentacao_bancaria_test.dart` no Flutter (4 testes:
fontes registradas com definição completa, métricas entradas/saídas/saldo líquido, filtro por
origem=Estorno, métrica saldoTotal). `mvnw.cmd clean test` completo — **304/304 passando**, 0
falhas, 0 erros. `flutter analyze` sem apontamentos novos e `flutter test` completo — **96/96
passando**.

## Bloco 11 — Permissões e segurança

Status: concluído (auditoria — nenhuma mudança de código necessária).

Confirmação de que os módulos novos seguem exatamente os mesmos padrões de segurança já usados
em todo o resto do backend/frontend, sem inventar um esquema novo (o pedido original e o plano
aprovado são explícitos nisso):

- **Isolamento por empresa (multi-tenant)**: todo controller novo (`MovimentacaoBancariaController`,
  `MovimentacaoBancariaEstornoController`, `TransferenciaBancariaController`,
  `CategoriaRecebimentoController`, os endpoints `.../baixas/estorno` de AP/AR) extrai
  `empresaId`/`usuarioId` exclusivamente do header (`X-Empresa-Id`/`X-Usuario-Id`, injetado
  automaticamente pelo `ApiClient` do Flutter) — nunca de um campo no corpo da requisição.
  Confirmado por grep em todos os arquivos novos: nenhum usa `empresaId`/`usuarioId` do body.
- Todo service novo revalida a posse do recurso pela empresa do header antes de qualquer
  operação — `BancoService.requireEntity`, `MovimentacaoBancariaService.buscarPorIdEEmpresa`,
  `ContaPagarServiceImpl.loadConta`/`ContaReceberServiceImpl.loadConta` — o mesmo padrão
  "carrega e checa `entity.getEmpresaId().equals(empresaObrigatoria)`, senão 404" usado em todo
  o resto do sistema. Um usuário autenticado na empresa A nunca consegue ler/alterar
  movimentação, baixa, categoria ou transferência da empresa B, mesmo sabendo o id.
- **Validações padrão em todo novo caminho de escrita** (mesmo padrão de
  `ContaPagarServiceImpl`/`CaixaDiarioServiceImpl` que o plano previa seguir):
  `MovimentacaoBancariaServiceImpl.registrar` valida empresa obrigatória, tipo/origem
  obrigatórios, valor > 0, histórico obrigatório, banco existe e está ativo, e os dois guards de
  idempotência (`contaPagarBaixaId`/`contaReceberBaixaId` únicos) — todos já em vigor desde o
  Bloco 1, confirmados por releitura direta do código nesta auditoria.
- **`@PreAuthorize`**: confirmado que continua em zero ocorrências no projeto inteiro — nenhum
  módulo novo introduziu um esquema de autorização diferente do resto do sistema.
- **Perfil de usuário (Flutter)**: o único padrão de restrição por perfil no app inteiro é ad-hoc
  e pontual — "Reabrir caixa" e "Alterar TSO existente" são restritos ao perfil Executivo
  (`controle_caixa_diario_page.dart`, `tso_page.dart`); não existe gating por perfil no menu
  principal (`app_scaffold.dart`) nem em nenhum módulo financeiro análogo (Contas a Pagar,
  Contas a Receber, Caixa). Seguindo a mesma régua, as telas novas (Extrato Bancário,
  estorno de baixa/transferência/lançamento direto) **não** recebem uma restrição de perfil que
  o restante do módulo financeiro não tem — criar uma exceção só para o banco seria inventar uma
  política de acesso nova, o que o pedido e o plano aprovado pediram para evitar.
- Nenhuma tela nova ficou mais visível/acessível do que as telas equivalentes já existentes
  (mesma navegação padrão do `AppScaffold`, sem rota nem botão condicionado a perfil).

Nenhum arquivo foi alterado neste bloco — é uma auditoria de conformidade sobre o código já
escrito nos Blocos 1-10. `mvnw.cmd clean test` (304/304) e `flutter test` (96/96) permanecem
verdes, sem qualquer alteração.

## Bloco 12 — Testes integrados

Status: concluído.

Auditoria de cobertura sobre os cenários de ponta a ponta previstos no plano aprovado (saldo
inicial, ajuste, pagamento/recebimento direto, baixa AP simples e com múltiplas parcelas/
categorias, taxa de cartão líquida, transferência, estorno, idempotência). A maioria já tinha
teste dedicado, incrementalmente, em cada bloco anterior — **um gap real foi encontrado e
fechado**:

- **Gap encontrado**: nenhum teste exercitava de ponta a ponta a decisão arquitetural central
  validada com o usuário ("reusar parcelamento existente" em vez de baixa parcial) — ou seja,
  duas parcelas do mesmo parcelamento, cada uma baixada com **categoria e conta bancária
  diferentes**, sem vazamento entre elas. Adicionados:
  - `ContaPagarBaixaServiceTest.duasParcelasDoMesmoParcelamentoPodemUsarCategoriasEContasBancariasDiferentes`:
    parcela 1 (título 10L) baixada no Itaú/categoria "Aluguel", parcela 2 (título 11L) baixada no
    Bradesco/categoria "Manutenção" — confirma duas movimentações bancárias independentes, com
    `contaPagarBaixaId` distintos, e que **nenhum dos dois títulos** recebe categoria (ela
    pertence só à baixa, em ambas as parcelas).
  - `ContaReceberBaixaServiceTest.duasParcelasDoMesmoParcelamentoPodemUsarCategoriasEContasBancariasDiferentes`:
    mesmo cenário do lado de Contas a Receber (categoria do recebimento + conta bancária
    diferentes por parcela).
- Demais cenários confirmados já cobertos (sem necessidade de novo teste): saldo inicial/ajuste
  (Bloco 3), pagamento/recebimento direto (Blocos 4-5), baixa AP/AR simples (Blocos 6-7), taxa de
  cartão líquida sem "taxa dupla" (`baixaComTaxaGeraMovimentacaoPeloValorLiquidoSemSubtrairTaxaDeNovo`,
  Bloco 7), transferência gerando exatamente duas movimentações (Bloco 8), estorno de baixa AP/AR/
  lançamento direto/transferência sem apagar histórico (Bloco 9), e idempotência tanto a nível de
  serviço (segunda baixa/segundo estorno bloqueados) quanto a nível de banco de dados real
  (`MovimentacaoBancariaRepositoryTest.contaPagarBaixaIdENaoPodeSeRepetir`, `@DataJpaTest` com H2,
  prova que a constraint `UNIQUE` realmente existe na tabela, não só uma checagem de aplicação).

Arquivos: `ContaPagarBaixaServiceTest.java` (+1 teste, 11 no total),
`ContaReceberBaixaServiceTest.java` (+1 teste, 10 no total).

Testes: `mvnw.cmd clean test` completo — **306/306 passando**, 0 falhas, 0 erros.

## Bloco 13 — Migrations

Status: concluído.

Duas migrations novas em `BackEnd/scripts/migrations/`, dialeto MariaDB (10.11, mesmo servidor
de homologação), seguindo exatamente a convenção já usada na pasta (nome `V<data>[_N]__descrição.sql`,
operações idempotentes, comentário de cabeçalho explicando causa/segurança):

- **`V20260827__controle_bancario_real.sql`** (aditiva/documentação): `ddl-auto=update` já cria
  tudo isto sozinho no boot, mas o script documenta o schema e permite aplicação manual —
  `CREATE TABLE IF NOT EXISTS`/`CREATE INDEX IF NOT EXISTS` para `movimentacoes_bancarias`
  (com as duas `UNIQUE` de idempotência), `categorias_recebimento` e `transferencias_bancarias`;
  `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` para as 6 colunas novas em `contas_pagar_baixas`
  (`banco_id`, `categoria_despesa_id`, `categoria_despesa_nome`, `movimentacao_bancaria_id`,
  `estornado_em`, `estornado_por`) e as 6 equivalentes em `contas_receber_baixas`. Nenhum dado
  existente é tocado.
- **`V20260827_2__contas_pagar_categoria_despesa_nullable.sql`** (**obrigatória antes do boot do
  backend novo**): `ALTER TABLE contas_pagar MODIFY COLUMN categoria_despesa/categoria_despesa_id
  ... NULL` — a única alteração que `ddl-auto=update` **não** faz sozinho (ele nunca relaxa uma
  constraint `NOT NULL` já existente). Sem essa migration, todo `INSERT` em `contas_pagar` feito
  pelo código novo (que não envia mais categoria ao criar título) falharia com
  `Column 'categoria_despesa' cannot be null`. Não apaga nem altera nenhum valor já gravado —
  títulos antigos mantêm a categoria histórica exatamente como estava, só deixa de ser
  obrigatória para os novos.

Confirmado que nenhuma outra alteração de schema deste recurso precisa de migration manual: as
demais mudanças (novas colunas simples, novas tabelas) são todas aditivas e o próprio
`ddl-auto=update` resolve sozinho — só a relaxação de `NOT NULL` exige script manual.

Arquivos: `BackEnd/scripts/migrations/V20260827__controle_bancario_real.sql`,
`BackEnd/scripts/migrations/V20260827_2__contas_pagar_categoria_despesa_nullable.sql`.

Nenhum teste automatizado aplicável (scripts SQL manuais, aplicados contra o banco de
homologação antes do deploy do backend — não fazem parte da suíte `mvnw test`, que usa H2 com
`ddl-auto=create-drop` a partir das anotações JPA). Serão executados manualmente no Bloco 16
antes do restart do backend.

## Bloco 14 — Validações técnicas

Status: concluído.

Validação final consolidada, incluindo os dois comandos de build reais do deploy (não só os
testes) — lidos diretamente do `README.md` raiz para garantir que o pacote que vai para
homologação no Bloco 16 realmente compila:

- `mvnw.cmd clean package -DskipTests` (backend): **BUILD SUCCESS**, jar gerado em
  `target/erp-api-0.0.1-SNAPSHOT.jar` (repackaged pelo Spring Boot plugin).
- `flutter build web --release --dart-define=API_BASE_URL=https://api-hml.sistemadivisao.com.br`
  (frontend): **build concluído** em `build/web` (avisos de tree-shaking de fontes e de
  incompatibilidade com Wasm são pré-existentes/irrelevantes — o build alvo é JS, não Wasm).
- `mvnw.cmd clean test` (backend): **306/306 passando**, 0 falhas, 0 erros.
- `flutter analyze` (frontend): **10 apontamentos, todos pré-existentes e em arquivos não
  tocados por este recurso** (`controle_caixa_diario_page.dart`, `entrada_mercadoria_page.dart`,
  `tso_page.dart`) — nenhum novo apontamento introduzido pelo controle bancário.
- `flutter test` (frontend): **96/96 passando**, "All tests passed!".

Nenhum arquivo de código foi alterado neste bloco — é a validação final antes da atualização de
versão (Bloco 15) e do deploy (Bloco 16).

## Bloco 15 — Atualização de versão

Status: concluído.

`FrontEnd/lib/config/app_version.dart`: `AppVersion.current` `"1.31"` → `"1.32"`, seguindo o
padrão sequencial já usado no projeto (um único bump ao final de toda a entrega, mesmo tendo
sido feita em 16 blocos). `test/widgets/app_footer_test.dart` lê `AppVersion.current`
dinamicamente (não tem a versão hardcoded), então continua passando sem alteração.

Arquivos: `FrontEnd/lib/config/app_version.dart`.

Testes: `flutter test test/widgets/app_footer_test.dart` — 1/1 passando.

## Bloco 16 — Deploy conforme README

Status: concluído (com uma ressalva de hygiene não-bloqueante, ver abaixo).

Executado exatamente o procedimento do `README.md` raiz, contra `deploy@187.77.38.146`
(autenticação SSH por chave, já configurada no ambiente — nunca precisei ler nem digitar a
senha documentada no README, conforme a regra do `AGENTS.md`):

1. `./scripts/backup-db.sh` e `./scripts/backup-files.sh` (backup pré-deploy).
2. As duas migrations do Bloco 13 aplicadas contra `erp-db-hml` (MariaDB 10.11) via
   `docker exec ... mariadb ... < arquivo.sql`, credenciais lidas do `.env` do servidor (nunca
   impressas). Verificado por consulta a `information_schema` após aplicar: as 3 tabelas novas
   existem, as 6 colunas novas existem em `contas_pagar_baixas` e em `contas_receber_baixas`, e
   `contas_pagar.categoria_despesa`/`categoria_despesa_id` agora são `IS_NULLABLE = YES`.
3. `mvnw clean package -DskipTests` → `scp` do jar para `/opt/erp/backend/app/app.jar` →
   `docker compose up -d --build backend`. Container `erp-backend-hml` subiu **healthy**, log
   confirma `Started ErpApiApplication` sem nenhum `ERROR`/`Exception`/`Caused by`.
4. `flutter clean && flutter pub get && flutter build web --release --dart-define=API_BASE_URL=https://api-hml.sistemadivisao.com.br`
   (já com a versão 1.32) → `scp -r build/web/*` para `/opt/erp/frontend/html/`.
5. **Ressalva não-bloqueante**: os 3 comandos finais de ownership/permissão
   (`sudo chown -R deploy:www-data ...`, dois `sudo find ... chmod ...`) exigem senha
   interativa de `sudo` que não tenho e não vou pedir/digitar (mesma regra do `AGENTS.md` sobre
   nunca gravar/usar a senha de deploy). Os arquivos já chegaram com permissão `644`/`755`
   (mundo-legível) pelo `scp` puro, então o site funciona normalmente sem o `chown` — confirmado
   pelo `curl` abaixo. Se quiser a propriedade de grupo exatamente como documentada, rode
   manualmente as 3 linhas de `sudo` do README (só isso ficou pendente).

**Validação pós-deploy**:
- `curl -I https://hml.sistemadivisao.com.br` → **HTTP 200** (frontend novo servido).
- `curl https://api-hml.sistemadivisao.com.br/` → **HTTP 401** (backend no ar, autenticação
  exigida como esperado).
- As 6 rotas novas (`/bancos/{id}/saldo`, `/movimentacoes-bancarias/{id}/estorno`,
  `/transferencias-bancarias`, `/categorias-recebimento`, `/contas-pagar/{id}/baixas/estorno`,
  `/contas-receber/{id}/baixas/estorno`) devolvem **401** (rota existe, exige autenticação) e
  não 404 — confirma que o jar novo está realmente no ar, não o antigo.
- `docker compose ps` → `erp-backend-hml` e `erp-db-hml` ambos `healthy`.

Validação funcional completa dentro da aplicação (login + clicar nas telas novas) fica para o
usuário, já que não tenho nem devo usar credenciais de login da aplicação em homologação — só a
credencial de infraestrutura (SSH) foi necessária para este bloco.

## Pós-entrega — Cadastro de Bancos global (conta única / saldo compartilhado)

Plano: `C:\Users\felip\.claude\plans\wiggly-petting-meteor.md`. Pedido do usuário: "o cadastro
do banco precisa ser global no sistema todo", com duas decisões confirmadas — **conta
totalmente compartilhada (saldo único somando todas as empresas)** e **remoção da Categoria da
Despesa do cadastro de banco**.

- **`BancoEntity` virou catálogo global**: removidas as colunas `empresa_id` e
  `categoria_despesa_id`; índice `idx_bancos_empresa_nome` → `idx_bancos_nome`; unicidade agora
  é global por `nome+agência+conta` (`uk_bancos_identidade`). `BancoService` perdeu o parâmetro
  `empresaId` em `listAll/getById/create/update/delete/requireEntity` (assinatura nova
  `requireEntity(id, label)`); `ensureSeedData` semeia uma única vez a partir do catálogo global
  de formas de pagamento (`GLOBAL_EMPRESA_ID`). `BancoController` não lê mais `X-Empresa-Id`.
- **Saldo/extrato consolidam todas as empresas**: `MovimentacaoBancariaRepository.calcularSaldo`
  deixou de filtrar por `empresa_id`; `findAllByBancoIdAndEmpresaId...` → `findAllByBancoId...`;
  `existsByBancoIdAndEmpresaIdAndOrigem...` → `existsByBancoIdAndOrigem...` (saldo inicial agora
  é único por conta **globalmente**). O `saldoApós` do extrato é a posição real da conta
  compartilhada. As movimentações **mantêm** `empresa_id` como "empresa que originou" (auditoria
  + relatório de movimentações continua filtrável por empresa); o extrato resolve o nome da
  categoria pelo catálogo da empresa de origem de cada linha e passou a expor `empresaNome`
  (resolvido via `LojaRepository`). `MovimentacaoBancariaSaldoResponseDTO` perdeu `empresaId`;
  o relatório `SALDOS_BANCARIOS` virou lista global consolidada (uma linha por conta).
- **Migration** `BackEnd/scripts/migrations/V20260827_3__bancos_globais.sql` (MariaDB, manual
  antes do boot): consolida contas duplicadas por `nome+agência+conta`, remapeia as FKs
  (`movimentacoes_bancarias`, `contas_pagar_baixas`, `contas_receber_baixas`, `contas_receber`,
  `tso_pagamentos`, `transferencias_bancarias` origem/destino, `formas_pagamento_catalogo`,
  `formas_pagamento_configuracoes_empresa`), apaga as não-canônicas e dropa as colunas
  `categoria_despesa_id`/`empresa_id` + índice legado. Segue o padrão de
  `V20260807_2__formas_pagamento_catalogo_global.sql`.
- **Frontend**: `Banco` sem `empresaId`/`categoriaDespesa`; `banco_tab_page` sem o listener de
  troca de empresa (lista global) e sem o campo de categoria; `extrato_bancario_page` mostra a
  empresa de origem por linha; `report_builder` de saldos sem coluna/filtro de empresa.
- **Versão**: `FrontEnd/lib/config/app_version.dart` `1.38` → `1.39`.
- **Testes**: `MovimentacaoBancariaRepositoryTest`/`ServiceImplTest`, `TransferenciaBancariaServiceImplTest`,
  `ContaPagarBaixaServiceTest`, `ContaReceberBaixaServiceTest` ajustados às novas assinaturas;
  novos casos: saldo global soma empresas, extrato consolida empresas; novo `BancoServiceTest`;
  `report_builder_movimentacao_bancaria_test.dart` ajustado.
