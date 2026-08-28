# Estoque individualizado por empresa/loja

Status: **implementado, pendente de deploy em homologação (app 1.44)**.

## O que mudou

Até aqui o saldo de estoque era um escalar global por produto
(`produtos.estoque_atual`). Todas as operações — Entrada de Mercadoria, Ajuste,
Saída/Transferência, venda por TSO e TROCA — somavam/subtraíam desse mesmo
número, sem saber em qual das lojas (`lojas`/`LojaEntity`) o estoque estava.

Agora **cada dupla (produto, loja) tem seu próprio saldo** e todo movimento é
amarrado à loja onde acontece.

### Decisões de negócio
1. **Migração:** todo o saldo global atual (e o histórico do ledger) foi
   atribuído à **loja principal** = `SELECT MIN(id) FROM lojas`. Demais lojas
   começam em zero.
2. **Cadastro de produto:** o campo "Quantidade em estoque" virou **saldo
   inicial na empresa/loja ativa** (só no cadastro; na edição é read-only e o
   ajuste passa a ser feito pelo Controle de Estoque).
3. **Transferência:** passou a **mover de fato** — debita a loja ativa (origem)
   e credita a loja de destino, com dois lançamentos no ledger.

## Backend

### Novo
- `produto_estoque_saldos` (`ProdutoEstoqueSaldoEntity`) — `UNIQUE(produto_id,
  loja_id)`, `saldo DECIMAL(19,4)`. `ProdutoEstoqueSaldoRepository`.
- `EstoqueSaldoPorLojaDTO(lojaId, lojaNome, saldo)`.
- `GET /estoque/produtos/{produtoId}/saldos` → distribuição por loja.
- Migration: `BackEnd/scripts/migrations/V20260828_2__estoque_saldo_por_loja.sql`
  (MariaDB, aditiva + backfill).

### Alterado
- `estoque_movimentos` ganhou `loja_id` (`EstoqueMovimentoEntity.lojaId`,
  índice `(loja_id, produto_id)`). Histórico preenchido com a loja principal.
- `EstoqueMovimentoTipo` +`SAIDA_TRANSFERENCIA`, +`ENTRADA_TRANSFERENCIA`.
- `EstoqueServiceImpl.aplicarDelta` agora recebe `lojaId`: trava o produto,
  faz find-or-create da linha `produto_estoque_saldos(produto, loja)`, valida
  piso zero **por loja**, grava o movimento com `loja_id` e mantém
  `produtos.estoque_atual` como **total da rede** (mesmo delta).
  - `ajustar(request, lojaId)`, `registrarSaida(request, lojaOrigemId)` (TRANSFERENCIA
    debita origem + credita destino, mesma `referencia_origem` `TRANSF-<uuid>`).
  - `registrarSaidaPorTso` usa `tso.getLojaId()`; estornos usam
    `movimento.getLojaId()` (fallback loja principal para linhas legadas).
  - `aplicarMovimentacoesTroca` usa `troca.getEmpresaId()`.
- `EstoqueController` resolve a loja de origem via `RelatorioEmpresaScopeService`
  (header `X-Empresa-Id`); valida acesso à loja de destino na transferência.
- `ProdutoServiceImpl`: `ProdutoResponseDTO.estoqueAtual` passa a ser o **saldo
  da empresa ativa** (resolvida pelo scope service; sem contexto → total da
  rede). Cadastro aplica o saldo inicial via `EstoqueService`.
  `ProdutoMapper` deixou de mapear `estoqueAtual`.
- `EntradaMercadoriaServiceImpl.applyStockDeltas` credita/debita
  `produto_estoque_saldos(produto, entrada.lojaId)` + total. Item de resposta
  mostra o saldo **daquela loja** (`estoqueAtualProduto`).
- `TsoTrocaService` valida saldo suficiente dos produtos novos contra o saldo
  **da loja da troca**.
- `LocalDemoDataBootstrap` semeia a linha de saldo na loja principal.

## Frontend (app 1.44)

- `EstoqueService.saldosPorLoja(produtoId)`; `registrarSaida` só envia
  `lojaDestinoId` na transferência (origem = empresa ativa).
- `ControleEstoquePage`: banner "Empresa ativa: …" deixa claro qual loja está
  sendo movimentada; transferência bloqueia destino == origem.
- `ProdutoDetailPage`: seção Estoque mostra o saldo da empresa ativa + a
  distribuição por loja + total da rede.
- `ProdutoPage`: campo "Saldo inicial (empresa ativa)" só no cadastro;
  read-only na edição.

## Testes

`./mvnw test` — 403 testes, verde. `EstoqueServiceImplTest` reescrito
(saldo por loja, isolamento entre lojas, transferência, piso zero por loja,
`loja_id` no movimento). Construtores de teste ajustados em
`ProdutoServiceImpl*Test`, `EntradaMercadoriaServiceImpl*Test`,
`TsoTrocaServiceTest`.

## Deploy

Ver `deploy-procedure-hml`. **Aplicar `V20260828_2__estoque_saldo_por_loja.sql`
antes do restart do backend** (faz o backfill que o `ddl-auto` nunca faz).
Validar: `GET /estoque/produtos/1/saldos` (401 sem token); no app, total por
produto = `estoque_atual` migrado (tudo na loja principal); ajuste/venda/
entrada afetam só a loja correta; transferência move entre lojas.
