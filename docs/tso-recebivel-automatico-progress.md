# TSO → Forma de Pagamento → Contas a Receber → Conta Bancária — Progresso

Plano: `C:\Users\felip\.claude\plans\humming-coalescing-garden.md`
Status: **concluído e publicado em homologação (v1.42, 2026-08-28)**.

## Problema

As vendas do TSO geravam o título em Contas a Receber com o snapshot correto
(valor bruto, taxa, valor líquido, data prevista por parcela, banco previsto
vindo da Forma de Pagamento), mas **não geravam a movimentação bancária** — o
saldo do banco (`SUM(ENTRADA) - SUM(SAIDA)` sobre `movimentacoes_bancarias`)
nunca refletia o recebimento. Além disso **não existia nenhum job/scheduler** no
projeto, então um recebível de cartão D+30 ficava `ABERTO` para sempre a não ser
que alguém fizesse a baixa manual.

## O que foi feito

- **`ContaReceberService.liquidarRecebivelAutomatico` / `estornarLiquidacaoAutomatica`**
  (novos, `ContaReceberServiceImpl`): reusam o `registrarBaixaInterna` já
  existente e validado — cria a baixa, gera a `MovimentacaoBancariaEntity`
  `ENTRADA/CONTAS_RECEBER` pelo **valor líquido** (sem subtrair taxa de novo),
  vincula `contaReceberBaixaId` (UNIQUE → idempotência), marca `RECEBIDO`.
  Resolve o banco pelo banco previsto do título e a categoria via
  `CategoriaRecebimentoService.resolveDefaultRecebimentoVendas` ("Venda").
  Headless (ator "SISTEMA" quando sem `SecurityContext`). Idempotentes.
- **`TsoContaReceberBridgeService`**: grava o snapshot `baixaAutomatica`; para
  D+0 (`deveLiquidarImediatamente`) liquida na própria transação da venda (Pix
  entra no banco no mesmo dia); nos ramos `RECEBIDO` de
  `reconciliarAlteracaoValorPagamento` / `estornarPorCancelamentoTso` estorna a
  movimentação bancária (linha oposta, histórico preservado) via
  `estornarLiquidacaoAutomatica`. `saveBaixaImediata` (código morto) removido.
- **`TsoRecebivelAutomaticoService` + `TsoRecebivelAutomaticoScheduler` +
  `SchedulingConfig`** (novos): `@Scheduled(cron 0 15 0 * * *)` diário +
  endpoint manual `POST /contas-receber/recebiveis-automaticos/processamento`.
  Cada recebível é processado em `@Transactional(REQUIRES_NEW)` com
  `@Lock(PESSIMISTIC_WRITE)`; uma falha isolada não aborta o lote. Só processa
  `data_vencimento >= app.tso.recebivel-automatico.data-inicio` (= data do
  deploy) → o backlog vencido antigo não é liquidado retroativamente.
- **`FormaPagamentoCatalogoEntity` + `ContaReceberEntity`**: campo
  `baixa_automatica` (padrão `true`). Forma → tela; título → snapshot na venda.
- **Frontend**: toggle "Baixa automática" no cadastro de Forma de Pagamento
  (`forma_pagamento_tab_page`, model + adapter Hive + service). Versão `1.42`.
- **Migration** `BackEnd/scripts/migrations/V20260827_5__tso_recebivel_automatico.sql`
  (MariaDB, aditiva). Aplicada em homologação antes do restart.

## Testes

Backend: `mvnw clean test` — **379/379**. Novos:
`ContaReceberBaixaServiceTest` (+5), `TsoRecebivelAutomaticoServiceTest` (novo,
5), `ContaReceberRecebivelAutomaticoRepositoryTest` (novo `@DataJpaTest`, 1),
`CategoriaRecebimentoServiceTest` (+3), `TsoContaReceberBridgeServiceTest`
reescrito (10). Frontend: `flutter test` — **100/100**, `flutter analyze` limpo.

## Deploy (2026-08-28)

Backups → `V20260827_5` aplicada em `erp-db-hml` (colunas verificadas) →
`APP_TSO_RECEBIVEL_AUTOMATICO_DATA_INICIO=2026-08-28` no `/opt/erp/.env` →
jar + `docker compose up -d --build backend` (healthy, `Started
ErpApiApplication`, 0 erros) → `flutter build web` + scp. Validação: front 200,
API 401, nova rota 401 (existe). Validação funcional no app (Pix D+0, cartão
D+30, parcelado, alteração, exclusão) fica para o usuário.
