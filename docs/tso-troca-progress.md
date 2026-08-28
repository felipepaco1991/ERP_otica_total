# TSO — Funcionalidade TROCA (Fase 1)

Status: **implementada e publicada em homologação (v1.43, 2026-08-28)**.

## O que é

Operação nova no TSO, distinta de Garantia/Cancelamento/edição. O cliente devolve
produtos de um **TSO anterior da mesma empresa** e leva outros da loja no lugar. O sistema
apura crédito e diferença, movimenta estoque nos dois sentidos e integra com
Caixa/Banco/Contas a Receber. **É a única operação do ERP autorizada a devolver valor ao
cliente** (troco da troca) — o fluxo normal de pagamento do TSO continua sem troco.

## Regra de valores (itens 31/33 do briefing)

```
valorCredito         = Σ (qtdDevolvida * valorUnitarioOriginalNoTsoAnterior)   -- valor efetivamente vendido, nunca preço atual
valorNovosProdutos   = Σ (qtdNova * valorUnitarioInformado)
diferenca            = valorNovosProdutos - valorCredito                       -- com sinal
creditoAplicadoTso   = min(valorCredito, valorNovosProdutos)
valorDevolucao       = max(0, valorCredito - valorNovosProdutos)

SEM_DIFERENCA            -> nada a cobrar/devolver
CLIENTE_PAGA_DIFERENCA   -> diferenca entra no fluxo "Pagar" do TSO (limitado à diferença)
EMPRESA_DEVOLVE_DIFERENCA -> valorDevolucao devolvido em dinheiro (caixa) ou conta bancária
```

Os produtos novos são anexados como itens reais do TSO atual; `tsos.valor_credito_troca`
acumula `creditoAplicadoTso` e o **valor a pagar do TSO = valorTotal - valor_credito_troca**
(piso 0). Sem desconto comum, sem pagamento negativo.

## Backend

### Entidades / tabelas
- `tso_trocas` (`TsoTrocaEntity`) — cabeçalho + auditoria + rastreio de devolução + `idempotency_key` UNIQUE.
- `tso_troca_itens_devolvidos` (`TsoTrocaItemDevolvidoEntity`) — `retorna_estoque` gate o movimento de entrada, não o crédito.
- `tso_troca_itens_novos` (`TsoTrocaItemNovoEntity`) — `tso_item_id` liga ao item criado no TSO.
- `tsos.valor_credito_troca DECIMAL(12,2) NOT NULL DEFAULT 0`.
- `caixas_diarios.total_devolucoes_troca DECIMAL(19,2)`.
- Migration: `BackEnd/scripts/migrations/V20260828__tso_troca.sql` (MariaDB, aditiva).

### Enums novos
- `TsoTrocaTipoResultado` / `TsoTrocaStatus` (ATIVA/ESTORNADA) / `TsoTrocaDevolucaoForma` (NENHUMA/DINHEIRO/BANCARIA)
- `EstoqueMovimentoTipo`: `SAIDA_TROCA`, `ENTRADA_TROCA_DEVOLUCAO`, `ESTORNO_TROCA`
- `CaixaMovimentoTipo.DEVOLUCAO_TROCA` (saída física da gaveta, como SANGRIA)
- `MovimentacaoBancariaOrigem.DEVOLUCAO_TROCA`

### Serviços
- `TsoTrocaService` (`compat/tso/service`) — orquestrador `@Transactional` de `confirmarTroca`
  e `estornarTroca`. Idempotência por `idempotency_key`. Estorno é EXECUTIVO e **exige
  remover antes o pagamento da diferença**.
- `EstoqueService.aplicarMovimentacoesTroca` / `estornarMovimentacoesTroca` — reusa
  `aplicarDelta`, idempotência por `estoque_aplicado_em`/`estoque_estornado_em` +
  `estorno_de_movimento_id`. `referencia_origem = "TROCA-{id}"`.
- `CaixaDiarioService.registrarDevolucaoTroca` / `estornarDevolucaoTroca` — no caixa aberto
  da empresa; `saldoSistema`, `saldoFisicoEsperado` e `totalDevolucoesTroca` recalculados.
- Devolução bancária: `MovimentacaoBancariaService.registrar()` (SAIDA / origem
  DEVOLUCAO_TROCA) + `registrarEstorno()` no estorno.
- Diferença paga pelo cliente: fluxo **existente** (`registerPayment`) — como `valorPagavel`
  já desconta o crédito, o teto é a diferença → AR/taxas incidem só sobre ela. Sem código novo.
- `TsoCompatService`: `valorPagavel(entity)` alimenta `calculateTotal`,
  `calculateTotalWithChildren`, `paymentStatus`, `validatePaidForIssue`, `listAllForReport`,
  saldo/response; `toResponse` expõe `valorCreditoTroca`, `valorAPagar`, `possuiTroca`,
  `trocas`, `trocasComoAnterior`.

### Endpoints (`/tso`)
| Método | Rota |
|---|---|
| GET | `/tso/troca-candidatos?currentId=&q=` |
| GET | `/tso/{id}/troca/itens-anteriores?tsoAnteriorId=` |
| GET | `/tso/{id}/trocas` |
| POST | `/tso/{id}/trocas` |
| POST | `/tso/{id}/trocas/{trocaId}/estorno` |
| GET | `/tso/relatorio-trocas?empresaTsoId=&grupo=&de=&ate=` (base p/ relatórios — Fase 2) |

## Frontend (Flutter, v1.43)

- `lib/widgets/tso_troca_dialog.dart` — wizard de 4 etapas (TSO anterior → devolvidos →
  novos → resumo/devolução). Após confirmar `CLIENTE_PAGA_DIFERENCA`, oferece abrir o
  pagamento (fluxo existente).
- `lib/pages/tso_page.dart` — botão **Troca** (ao lado de Garantia; exige TSO salvo, mesma
  empresa, não cancelado; backend valida caixa/permissões), `_abrirTroca`, `_estornarTroca`,
  banners "ESTE TSO É UMA TROCA" (com estorno p/ EXECUTIVO) e "POSSUI TROCA VINCULADA".
- `lib/models/tso.dart` — `TsoTroca`, `TsoTrocaItemAnterior`, `TsoTrocaItemLinha`,
  `TsoTrocaComoAnterior` + campos no `Tso`.
- `lib/services/tso_service.dart` — `buscarCandidatosTroca`,
  `listarItensTsoAnteriorParaTroca`, `confirmarTroca`, `estornarTroca`.

## Testes

- Backend: `TsoTrocaServiceTest` (19) — cenários 49/50/51/52, qtd disponível (44/9),
  validações (58), idempotência (26/56), estorno (57) + bloqueio por pagamento, e o
  **requisito do caixa**: a troca não altera o TSO anterior nem estorna/recalcula
  movimentos de caixa existentes (`trocaNaoAlteraOTsoAnteriorNemMovimentosDeCaixaExistentes`);
  caixa só recebe valor no dia da troca quando há diferença — a menos
  (`empresaDevolveDiferenca_lancaNoCaixaExatamenteADiferenca`) ou a mais
  (`clientePagaDiferenca_confirmarTrocaNaoLancaNoCaixa`, valor entra pelo fluxo "Pagar"
  separado); sem diferença não lança nada (`semDiferenca_naoLancaNadaNoCaixaNemNoBanco`).
  `CaixaDiarioServiceImplSaldoFisicoScenariosTest` — DEVOLUCAO_TROCA no fechamento (53).
  Suíte completa: **399 testes, 0 falhas.**

### Garantia: caixa do dia do pagamento original nunca é afetado

- `confirmarTroca` lê o TSO anterior somente (`getItems`/`getNumeroTso`/`getLojaId`) — nunca
  `tsoRepository.save(anterior)`. Não toca em `TsoPagamentoEntity` nem em `CaixaMovimentoEntity`
  de pagamentos anteriores.
- `registrarDevolucaoTroca` e o pagamento da diferença (`registerPayment` → `registrarVendaTso`)
  operam sempre em `buscarCaixaOperacionalParaTso(empresaId)` = o caixa **aberto** (dia da
  troca); `atualizarTotaisDoCaixa` recalcula só esse caixa.
- Os totais de qualquer caixa são somados de `CaixaMovimentoEntity.getValor()` (snapshot do
  momento do pagamento), não do `valorTotal` atual do TSO — então mudar `valorTotal`/
  `valor_credito_troca` na troca não reprocessa o caixa histórico.
- Estorno: `estornarDevolucaoTroca` reverte o movimento `DEVOLUCAO_TROCA` no caixa que o
  contém (dia da troca); estorno bloqueado enquanto houver pagamento da diferença — o
  operador remove esse pagamento antes, e a remoção estorna o movimento **daquele** pagamento
  (dia da troca), nunca o original.
- Frontend: `flutter analyze` limpo (nas áreas alteradas), `flutter test` **100 testes OK**.

## Fora de escopo (Fase 2)

- Telas de relatório dedicadas de troca (endpoint-base `/tso/relatorio-trocas` já pronto).
- Automação fiscal (NF de devolução / entrada / nova NF) — só guarda `documento_fiscal_anterior_id` e o vínculo entre TSOs.
- Estorno com cascata do pagamento da diferença.
