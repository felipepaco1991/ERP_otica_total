# Contas a Pagar — permanecer em edição após salvar + edição completa de título e parcelas

Status: **implementado, pendente de deploy em homologação (app 1.46)**.

## Contexto / problema

Na aba **Cadastro** de Contas a Pagar:

- Ao salvar um **novo** lançamento o formulário limpava tudo e voltava ao estado
  "novo em branco"; ao salvar uma **edição** voltava para a aba Consulta. O
  usuário perdia de vista a conta recém-criada.
- A edição só existia para **uma parcela por vez**. No modelo atual **cada
  parcela é uma linha própria em `contas_pagar`** (agrupadas por
  `grupo_geracao_id`, com `sequencia_numero`/`sequencia_total` e
  `valor_total_grupo`). Não havia como alterar quantidade de parcelas,
  redistribuir valores ou mudar vencimentos parcela a parcela para lançamentos
  manuais.
- "Visualizar" abria diálogo somente leitura, sem caminho para "Alterar".
- Sem verificação de concorrência no `update`.

## Decisões de negócio (validadas com o usuário)

1. **Sem baixa parcial** (mantém a arquitetura atual — decisão já registrada em
   `ContaPagarBaixaServiceTest`). Parcela é 100% aberta ou 100% paga. Parcela
   paga/movimentada fica travada (valor, vencimento e remoção bloqueados; exige
   estorno). Regra do total: `novo valorTotalGrupo >= Σ principal já pago no grupo`.
2. **Grupo parcialmente pago**: libera edição do cabeçalho + valor/vencimento das
   parcelas **ainda abertas**. Não permite adicionar/remover parcelas se houver
   parcela paga. Grupo 100% pago/cancelado → edição bloqueada (mensagem para
   reabrir/estornar).
3. **Concorrência**: checagem otimista via `updatedAt` do grupo (máx. das linhas),
   truncado a segundos. **Sem migration.**

Nenhuma migration nova — reaproveita tabelas/colunas existentes.

## Backend (`erp_api.core.contapagar`)

### Novo
- `GET /contas-pagar/{id}/grupo` → `ContaPagarGrupoResponseDTO` (o `{id}` é
  qualquer parcela; o serviço resolve o `grupoGeracaoId`).
- `PUT /contas-pagar/{id}/grupo` → `ContaPagarGrupoUpdateRequestDTO` →
  `ContaPagarGrupoResponseDTO`.
- DTOs: `ContaPagarGrupoResponseDTO`, `ContaPagarGrupoUpdateRequestDTO`,
  `ContaPagarGrupoParcelaRequestDTO`.
- `ContaPagarService.getGrupo` / `updateGrupo`.

### `ContaPagarServiceImpl.updateGrupo` (transacional), modelado em
`ContaPagarEntradaMercadoriaServiceImpl.sincronizarConjuntoDuplicatas`:
- guarda: todas as parcelas `origem == MANUAL` (senão 409 → usar fluxo de origem);
- concorrência: `updatedAt` do request == máx. do grupo (409 se defasado);
- grupo precisa ter ≥1 parcela `ABERTO`;
- `Σ parcelas.valor == valorTotalGrupo` (BigDecimal escala 2) — senão erro com
  "Total da conta / Total das parcelas / Diferença";
- `valorTotalGrupo >= Σ principalPago` (baixas não estornadas) — 409;
- parcela movimentada informada: `valor`/`vencimento` inalterados (409);
- removidas: só `ABERTO` sem baixa → soft-delete + histórico `CANCELAMENTO`;
- quantidade alterada + qualquer parcela movimentada → 409;
- novas parcelas: `origem MANUAL`, mesmo `grupoGeracaoId`, `tipoLancamento` do grupo;
- cabeçalho (fornecedor, favorecido, descrição, emissão, observação, forma,
  documento, competência) replicado em todas as parcelas; `valor`/`vencimento`
  só nas abertas; renumera `sequencia`, `sequenciaTotal = N`,
  `tipoLancamento = N>1 ? PARCELADA : UNICA`;
- `RECORRENTE_MENSAL`: só cabeçalho + valor/vencimento de ocorrências abertas
  (sem soma travada, sem adicionar/remover);
- histórico `EDICAO`/`CRIACAO` por parcela; recálculo de status é dinâmico.

## Frontend

- `lib/models/conta_pagar.dart`: `ContaPagarGrupo`, `ContaPagarGrupoParcelaPayload`,
  `ContaPagarGrupoUpdatePayload`.
- `lib/services/conta_pagar_service.dart`: `detalharGrupo`, `atualizarGrupo`.
- `lib/widgets/contas_pagar_parcelas_edit_section.dart` (novo, adaptado de
  `EntradaDuplicatasEditSection`): editor de parcelas com Total da conta / Total
  das parcelas / Diferença; adicionar/redistribuir/remover; parcelas pagas
  desabilitadas; `validate()` + `buildPayload()`.
- `lib/pages/contas_pagar_tab_page.dart`:
  - após `criar()` → `detalharGrupo(contasGeradas.first.id)` e **permanece em
    modo edição** (sem limpar, sem voltar para a lista);
  - modo edição: cabeçalho "Conta a Pagar #<parcela1>" + status, campo "Valor
    total da conta" editável, seção de parcelas; empresa read-only;
  - "Salvar alterações" → `atualizarGrupo(primeiraParcelaId, payload)` com
    `updatedAt`; atualiza o grupo **in place** e permanece; em 409 de
    concorrência recarrega;
  - diálogo "Visualizar" ganhou botão **"Alterar"** (títulos manuais não
    cancelados);
  - `_handleSaved` não volta mais para a lista; só "Voltar" retorna.
- `lib/config/app_version.dart`: **1.45 → 1.46**.

## Testes
- Backend: `ContaPagarGrupoServiceTest` (10 casos — soma, teto do já pago,
  parcela paga travada, add/remove bloqueado, concorrência, origem entrada,
  edição não reabre parcela paga). Suite completa: 413 verdes.
- Frontend: `test/models/conta_pagar_grupo_test.dart`,
  `test/widgets/contas_pagar_parcelas_edit_section_test.dart`,
  `test/services/conta_pagar_service_grupo_test.dart`. Suite completa: 106 verdes.

## Deploy
Homologação, conforme `README.md` + memória `deploy-procedure-hml`. **Sem
migration.** Backend jar → `docker compose up -d --build backend`; frontend
`flutter build web` → `/opt/erp/frontend/html/`. Validar rota
`GET /contas-pagar/1/grupo` → 401 (existe) e `1.46` no `main.dart.js`.
