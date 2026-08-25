# Modo Ultra — Progresso

Atualizado em: 2026-08-21

## Tarefas

- [x] Tarefa 1 — Empresa específica para Custo TSO dentro da Entrada de Mercadoria
- [x] Tarefa 2 — Após Custo TSO abrir lançamento de Contas a Pagar
- [x] Tarefa 3 — Empresa da Entrada de Mercadoria não altera empresa ativa
- [x] Tarefa 4 — Corrigir bug do botão Limpar na Entrada de Mercadoria
- [x] Tarefa 5 — Preservar dados financeiros existentes antes da reorganização contábil
- [x] Tarefa 6 — Corrigir edição da Entrada de Mercadoria
- [x] Tarefa 7 — Formas de Pagamento disponíveis para Loja, Escritório ou ambos
- [x] Tarefa 8 — Padronizar tudo como Conta Contábil, preservando o mapeamento legado e sem migration destrutiva
- [x] Tarefa 9 — TSO mostra forma de pagamento usada e valor por forma, com fluxo de alteração mantendo consistência do caixa
- [x] Tarefa 10 — Taxas do pagamento do TSO visíveis somente para Executivo
- [x] Tarefa 11 — Permitir múltiplos custos na mesma categoria do TSO
- [x] Tarefa 12 — Fechamento de Caixa com Saldo Total e resumo por Forma de Pagamento
- [x] Tarefa 13 — Saldo físico esperado em dinheiro no Fechamento de Caixa
- [ ] Revisão Integrada Final

## Última tarefa concluída

Tarefa 13 — Saldo físico esperado em dinheiro no Fechamento de Caixa.

Status: concluída em código com a manutenção do saldo total financeiro e do resumo por forma de pagamento, além do cálculo explícito de saldo físico esperado com base em abertura + entradas em dinheiro - saídas em dinheiro. Mantivemos compatibilidade com os dados históricos do caixa e os campos não destrutivos, sem aplicar migration em ambiente de produção.

## Próxima tarefa

Revisão Integrada Final.

## Alterações relevantes

### Tarefa 1

- Cada item com destinação `CUSTO_TSO` agora exige e persiste `empresaTsoId`.
- O formulário exibe `Empresa do TSO` usando somente empresas permitidas ao usuário; a troca limpa o TSO anterior e segmenta a busca/cache pela empresa escolhida.
- A consulta de TSO envia `empresaTsoId` como query param e preserva o header/contexto da empresa ativa.
- O backend valida o acesso do usuário à empresa alvo e resolve o TSO pelo par empresa + identidade/número, sem fallback global ambíguo.
- Criação, atualização, exclusão, snapshots, agregação e reversão de custos usam chave composta, evitando colisão entre TSOs homônimos de lojas diferentes.
- Respostas legadas inferem a empresa do TSO pela empresa da entrada, compatível com a regra histórica anterior.

Arquivos da Tarefa 1:

- `BackEnd/src/main/java/erp_api/compat/tso/controller/TsoCompatController.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/controller/EntradaMercadoriaController.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/dto/EntradaMercadoriaItemRequestDTO.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/dto/EntradaMercadoriaItemResponseDTO.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/dto/EntradaMercadoriaRequestDTO.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/entity/EntradaMercadoriaItemEntity.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/mapper/EntradaMercadoriaMapper.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/service/EntradaMercadoriaServiceImpl.java`
- `BackEnd/scripts/migrations/V20260821__entrada_mercadoria_empresa_tso_por_item.sql`
- `BackEnd/src/test/java/erp_api/compat/tso/controller/TsoCompatControllerTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/controller/EntradaMercadoriaControllerEmpresaTsoTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/dto/EntradaMercadoriaRequestDTOValidationTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/service/EntradaMercadoriaServiceImplHibridaTest.java`
- `FrontEnd/lib/models/entrada_mercadoria.dart`
- `FrontEnd/lib/pages/entrada_mercadoria_page.dart`
- `FrontEnd/lib/services/tso_service.dart`
- `FrontEnd/test/models/entrada_mercadoria_hibrida_test.dart`
- `FrontEnd/test/services/tso_service_empresa_consulta_test.dart`

Observação: havia alterações não commitadas anteriores e sobrepostas na Entrada de Mercadoria, duplicatas e edição. Elas foram preservadas; a lista acima identifica os arquivos tocados pela Tarefa 1, não atribui integralmente todo o diff desses arquivos a esta tarefa.

### Tarefa 2

- A criação do título de `CUSTO_TSO` permanece automática e participa da mesma transação da Entrada de Mercadoria, estoque e atualização do TSO.
- Após o POST confirmar a Entrada, o frontend localiza exatamente o título automático ativo vinculado e abre o modal de Contas a Pagar para revisão/conclusão.
- O modal atualiza o mesmo título por PUT; não usa POST manual nem o endpoint de duplicatas, evitando títulos financeiros duplicados.
- O título usa explicitamente a empresa ativa financeira recebida no contexto da requisição, mesmo quando o TSO pertence a outra empresa.
- Fornecedor, valor, descrição, referência da Entrada/NF, TSO, classificação, vencimento e demais dados conhecidos são apresentados/preenchidos quando disponíveis.
- Fechar o modal significa `Concluir depois`: a Entrada, o custo e o título automático já confirmados permanecem salvos.
- Falhas de GET, modal ou recarga após o commit nunca são reportadas como falha do POST; a mensagem confirma o salvamento e orienta recuperar o título pela aba Lista, sem reenviar a Entrada.
- Ao retirar o último Custo TSO, o título aberto é cancelado. Ao readicionar, o mesmo ID só é reaberto quando o último histórico comprova cancelamento automático pela retirada do custo; cancelamento manual ou título com baixa não é reaberto silenciosamente.
- Classificações históricas inalteradas, inclusive inativas ou legadas apenas por nome, são preservadas; criação/troca de classificação continua exigindo cadastro ativo.
- Foi eliminada uma dependência de ordem no bootstrap local: a Loja é persistida antes de receber o endereço com seu ID, estabilizando o teste de contexto sem mudar o estado final dos dados de demonstração.

Arquivos da Tarefa 2:

- `BackEnd/src/main/java/erp_api/core/contapagar/repository/ContaPagarHistoricoRepository.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/service/ContaPagarEntradaMercadoriaService.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/service/ContaPagarEntradaMercadoriaServiceImpl.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/service/ContaPagarServiceImpl.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/dto/EntradaMercadoriaRequestDTO.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/service/EntradaMercadoriaServiceImpl.java`
- `BackEnd/src/main/java/erp_api/core/usuario/config/LocalDemoDataBootstrap.java`
- `BackEnd/src/test/java/erp_api/core/contapagar/service/ContaPagarEntradaAtualizacaoServiceTest.java`
- `BackEnd/src/test/java/erp_api/core/contapagar/service/ContaPagarEntradaMercadoriaServiceImplTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/dto/EntradaMercadoriaRequestDTOValidationTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/service/EntradaMercadoriaServiceImplHibridaTest.java`
- `FrontEnd/lib/pages/entrada_mercadoria_page.dart`
- `FrontEnd/lib/utils/entrada_mercadoria_pos_commit.dart`
- `FrontEnd/lib/widgets/entrada_pagamento_section.dart`
- `FrontEnd/test/utils/entrada_mercadoria_pos_commit_test.dart`
- `FrontEnd/test/widgets/entrada_pagamento_section_test.dart`

### Tarefa 3

- Foram separados três contextos explícitos: empresa ativa/financeira (`A`), empresa operacional da Entrada (`B`) e empresa do TSO (`C`).
- O header `X-Empresa-Id` permanece sempre em `A`; o formulário envia `B` no payload/query e cada item de Custo TSO envia `C`.
- Nenhuma ação da Entrada de Mercadoria chama `EmpresaSession.setEmpresaId`, altera a revisão global ou desmonta a rota atual.
- Somente uma mudança iniciada pelo usuário no seletor global incrementa `globalSelectorRevision` e retorna ao Dashboard; login, reload, fallback e normalizações programáticas não redirecionam.
- Entradas somente de estoque mantêm duplicatas e catálogos financeiros em `B`; entradas com Custo TSO/híbridas mantêm o título automático e a classificação na empresa ativa `A`, conforme a Tarefa 2.
- O backend autoriza `A`, `B` e `C` separadamente. Atualização/exclusão validam a união das empresas TSO persistidas e novas, travam a Entrada e revalidam o escopo antes de qualquer mutação.
- A criação de duplicatas carrega e autoriza a Entrada antes de consultar existência de documentos, eliminando um oráculo de autorização por ordem de validação.
- Títulos históricos de outra empresa financeira não são migrados silenciosamente; operações incompatíveis retornam conflito e preservam os dados.

### Tarefa 4

- A limpeza do formulário agora recria a `GlobalKey<FormState>` e zera o estado local de empresa/operação/item/TSO antes de relançar o formulário em novo cadastro.
- O estado de edição, o produto preso, a empresa local da entrada, as refs do item e o cache de TSO/empresa do item são zerados antes de abrir outra entrada.
- O reset usa a empresa inicial configurada do formulário e mantém o contexto global imutável; não altera a empresa ativa do sistema.
- A limpeza da tela também dispara `FormState.reset()` em post-frame para garantir que campos controlados e autocomplete não carreguem valores antigos.

Arquivos da Tarefa 4:

- `FrontEnd/lib/pages/entrada_mercadoria_page.dart`

Migrations:

- Nenhuma migration criada.

Testes executados:

- `cd FrontEnd && flutter test --reporter compact`

Problemas encontrados:

- O bug do Limpar estava causado por reuso do mesmo estado do formulário e de refs de item/empresa/TSO depois do reset; o formulário permanecia com estado interno antigo e o próximo cadastro herdava o produto e o contexto do cadastro anterior.

### Tarefa 5 — levantamento contábil

- A estrutura oficial de contas já está em `contas_contabeis` com `conta_contabil_id`, `codigo`, `descricao`, `tipo`, `natureza`, `conta_pai_id`, `aceita_lancamento` e indices por empresa.
- `centros_custo` e `categorias_despesa` continuam sendo catálogos independentes de empresa e nome, e não são a mesma entidade que o plano de contas. Eles representam classificações operacionais/financeiras e devem ser preservados como dados legados até a padronização final.
- `formas_pagamento`, `formas_pagamento_catalogo` e `bancos` ainda carregam texto legado (`centro_custo`, `conta_contabil`) e também campos apontando para `conta_contabil_id`. Esse é o principal ponto de risco de migração e perda de vínculo.
- O mesmo padrão aparece no frontend em `FormaPagamento`, `Banco` e em campos como `classificacaoContaId` / `contaContabilId`, o que reforça que a padronização precisa preservar o ID e o texto legado durante o processo.
- O arquivo `V20260807__cadastro_conta_contabil_estruturado.sql` faz backfill inteligente de `conta_contabil_id` a partir do texto legado e reforça constraints, mas não apaga dados nem remove as estrutura legadas. Isso deve ser mantido como regra até a Tarefa 8.
- Não haverá migration destrutiva nesta etapa; o objetivo é mapear, preservar e validar o estado atual como base para a consolidação sem perda histórica.

Arquivos relevantes da Tarefa 5:

- `BackEnd/src/main/java/erp_api/core/contacontabil/entity/ContaContabilEntity.java`
- `BackEnd/src/main/java/erp_api/core/centrocusto/entity/CentroCustoEntity.java`
- `BackEnd/src/main/java/erp_api/core/categoriadespesa/entity/CategoriaDespesaEntity.java`
- `BackEnd/src/main/java/erp_api/core/formaPagamento/entity/FormaPagamentoEntity.java`
- `BackEnd/src/main/java/erp_api/core/formapagamentocatalogo/entity/FormaPagamentoCatalogoEntity.java`
- `BackEnd/scripts/migrations/V20260807__cadastro_conta_contabil_estruturado.sql`
- `FrontEnd/lib/models/conta_contabil.dart`
- `FrontEnd/lib/models/forma_pagamento.dart`

Próxima tarefa:

- Tarefa 6 — corrigir edição completa da Entrada de Mercadoria.

### Tarefa 6 — edição completa da Entrada de Mercadoria

- A edição agora é tratada como um estado controlado do formulário e não mais como um estado desabilitado apenas por `initialValue`/`_isEditing`.
- O `DropdownButtonFormField` da empresa local passou a usar `value` em vez de `initialValue`, permitindo que o valor carregado da Entrada reflita corretamente no formulário quando o registro é aberto para edição.
- A troca de empresa no cadastro em modo de edição não é bloqueada artificialmente; a validação de limpeza e a confirmação de itens continuam protegendo a operação, sem quebrar a empresa ativa global.
- Os dropdowns de destino, categoria TSO e empresa do TSO também foram ajustados para refletir o estado real do item e evitar que o formulário fique preso em um valor antigo.
- A correção é focada no frontend e preserva a lógica de transação/backend do fluxo de edição já existente, sem criar cadastro duplicado ou alterar o contexto global da aplicação.

Arquivos da Tarefa 6:

- `FrontEnd/lib/pages/entrada_mercadoria_page.dart`

Migrations:

- Nenhuma migration criada.

Testes executados:

- `cd FrontEnd && flutter test --reporter compact`

Problemas encontrados:

- O problema real era o uso de `initialValue` em `DropdownButtonFormField` para campos que mudam dinamicamente durante a carga do registro e a troca do formulário; isso deixava o widget preso ao valor anterior e fazia a edição parecer bloqueada.

Próxima tarefa:

- Tarefa 7 — disponibilizar Forma de Pagamento por contexto Loja/Escritório.

### Tarefa 7 — disponibilidade por contexto da Forma de Pagamento

- O cadastro global de forma de pagamento ganhou os flags `disponivelLojaOperacional` e `disponivelEscritorioExecutivo`, mantendo a mesma entidade para Loja e Escritório sem criar cópias por empresa.
- A validação do backend exige pelo menos uma opção marcada e o payload/DTO/response foram estendidos para persistir e expor as flags.
- O frontend filtra automaticamente as formas de pagamento conforme o perfil do usuário e mantém os catálogos visíveis para Operacional e Executivo apenas no contexto permitido.
- A migration local segura adiciona colunas e constraint de consistência, sem alterações destrutivas nem aplicação em produção.

Arquivos da Tarefa 7:

- `FrontEnd/lib/models/forma_pagamento.dart`
- `FrontEnd/lib/pages/forma_pagamento_tab_page.dart`
- `FrontEnd/lib/services/forma_pagamento_service.dart`
- `BackEnd/src/main/java/erp_api/core/formapagamentocatalogo/entity/FormaPagamentoCatalogoEntity.java`
- `BackEnd/src/main/java/erp_api/core/formapagamentocatalogo/dto/FormaPagamentoCatalogoRequestDTO.java`
- `BackEnd/src/main/java/erp_api/core/formapagamentocatalogo/dto/FormaPagamentoCatalogoResponseDTO.java`
- `BackEnd/src/main/java/erp_api/core/formapagamentocatalogo/service/FormaPagamentoCatalogoService.java`
- `BackEnd/scripts/migrations/V20260821__formas_pagamento_disponibilidade_contexto.sql`
- `BackEnd/src/test/java/erp_api/core/formapagamentocatalogo/service/FormaPagamentoCatalogoServiceGlobalTest.java`

Migrations:

- `BackEnd/scripts/migrations/V20260821__formas_pagamento_disponibilidade_contexto.sql`

Testes executados:

- `./mvnw.cmd test -Dtest=FormaPagamentoCatalogoServiceGlobalTest`
- `cd FrontEnd && flutter test --reporter compact`

Problemas encontrados:

- A regra de disponibilidade por contexto foi integrada no backend e no frontend para garantir que a visibilidade seja consistente e não dependente apenas de esconder na UI.

Próxima tarefa:

- Tarefa 8 — padronizar o conceito contábil e manter o mapeamento preservado.

Arquivos da Tarefa 3:

- `BackEnd/src/main/java/erp_api/core/categoriadespesa/controller/CategoriaDespesaController.java`
- `BackEnd/src/main/java/erp_api/core/centrocusto/controller/CentroCustoController.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/controller/ContaPagarController.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/service/ContaPagarService.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/service/ContaPagarServiceImpl.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/service/ContaPagarEntradaMercadoriaService.java`
- `BackEnd/src/main/java/erp_api/core/contapagar/service/ContaPagarEntradaMercadoriaServiceImpl.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/controller/EntradaMercadoriaController.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/repository/EntradaMercadoriaRepository.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/service/EntradaMercadoriaService.java`
- `BackEnd/src/main/java/erp_api/core/entradaMercadoria/service/EntradaMercadoriaServiceImpl.java`
- `BackEnd/src/test/java/erp_api/core/contapagar/service/ContaPagarDuplicataEntradaServiceTest.java`
- `BackEnd/src/test/java/erp_api/core/contapagar/service/ContaPagarEntradaAtualizacaoServiceTest.java`
- `BackEnd/src/test/java/erp_api/core/contapagar/service/ContaPagarEntradaMercadoriaServiceImplTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/controller/EntradaMercadoriaCatalogoEmpresaScopeTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/controller/EntradaMercadoriaControllerEmpresaTsoTest.java`
- `BackEnd/src/test/java/erp_api/core/entradaMercadoria/service/EntradaMercadoriaServiceImplHibridaTest.java`
- `FrontEnd/lib/pages/entrada_mercadoria_page.dart`
- `FrontEnd/lib/services/categoria_despesa_service.dart`
- `FrontEnd/lib/services/centro_custo_service.dart`
- `FrontEnd/lib/services/conta_pagar_service.dart`
- `FrontEnd/lib/services/entrada_mercadoria_service.dart`
- `FrontEnd/lib/state/empresa_session.dart`
- `FrontEnd/lib/utils/entrada_mercadoria_empresa_operacional.dart`
- `FrontEnd/lib/widgets/empresa_context_navigator.dart`
- `FrontEnd/lib/widgets/entrada_duplicatas_dialog.dart`
- `FrontEnd/lib/widgets/entrada_pagamento_section.dart`
- `FrontEnd/lib/widgets/global_empresa_selector.dart`
- `FrontEnd/test/services/entrada_financeiro_empresa_test.dart`
- `FrontEnd/test/services/entrada_mercadoria_empresa_operacional_test.dart`
- `FrontEnd/test/state/empresa_session_test.dart`
- `FrontEnd/test/widgets/empresa_context_navigation_test.dart`

### Tarefa 10 — taxas visíveis somente ao Executivo

- O histórico de pagamentos do TSO agora mostra `Taxas` e `Líquido` apenas quando o usuário está no perfil Executivo.
- O resumo do modal de pagamento também mascarou os campos de taxa e líquido para perfil Operacional, preservando apenas `Valor pago`, `Forma de Pagamento`, `Parcelas` e saldo restante.
- O filtro é implementado na UI com base no perfil autenticado; a regra de negócio continua centralizada no backend para valores mais sensíveis e não depende somente de CSS.

Arquivos da Tarefa 10:

- `FrontEnd/lib/pages/tso_page.dart`

Testes executados:

- `cd FrontEnd && flutter test --reporter compact`

Problemas encontrados:

- Os campos restritos eram expostos ao mesmo tempo em que o usuário operacional tinha acesso ao histórico e ao modal de pagamento; a correção passou a esconder esses campos de forma consistente sem quebrar a operação.

Próxima tarefa:

- Tarefa 8 — padronizar o conceito contábil e preservar o mapeamento histórico.

## Entidades e tabelas afetadas

### Tarefa 1

- Entidade `EntradaMercadoriaItemEntity`: novo atributo/coluna `empresaTsoId` / `empresa_tso_id`.
- Tabela `entradas_mercadoria_itens`: nova coluna, FK para `lojas`, regra condicional por destinação e índice composto.
- Tabelas consultadas no backfill: `entradas_mercadoria`, `tsos` e `lojas`.
- Nova tabela de revisão `entradas_mercadoria_empresa_tso_revisao`, que preserva exceções históricas para reconciliação sem apagar dados.
- Nenhum repository foi alterado; foram reutilizadas consultas existentes com resolução e lock pela identidade interna do TSO.

### Tarefa 2

- Entidades lógicas afetadas: Entrada de Mercadoria, item de Custo TSO, título de Contas a Pagar, baixa e histórico do título.
- Tabelas utilizadas: `entradas_mercadoria`, `entradas_mercadoria_itens`, `contas_pagar`, `contas_pagar_baixas` e `contas_pagar_historicos`.
- Não houve alteração de schema nem perda de dados; o histórico financeiro existente diferencia de forma determinística cancelamento automático e manual.

### Tarefa 3

- Entidades lógicas afetadas: Entrada de Mercadoria, itens, estoque, TSO, documentos/títulos de Contas a Pagar, categorias de despesa, centros de custo e contexto de empresa do frontend.
- Tabelas apenas consultadas/movimentadas pelos fluxos: `entradas_mercadoria`, `entradas_mercadoria_itens`, `contas_pagar`, `contas_pagar_documentos`, `categorias_despesa`, `centros_custo`, `tsos` e tabelas de estoque.
- Nenhuma entidade JPA ou coluna nova foi necessária. O repository da Entrada ganhou leitura com lock pessimista para proteger a validação do escopo durante update/delete.

## Migrations

### Tarefa 1

- `V20260821__entrada_mercadoria_empresa_tso_por_item.sql`:
  - adiciona `empresa_tso_id` de forma idempotente;
  - faz backfill pelo TSO exato e, para registros históricos, pela empresa da entrada;
  - não reescreve `numero_tso` histórico;
  - registra órfãos/ambiguidades em tabela de revisão;
  - adiciona FK e check como `NOT VALID`, validando-os apenas quando o legado estiver consistente;
  - cria índice parcial por empresa e número do TSO.
- O projeto não possui Flyway/Liquibase configurado; a aplicação da migration é manual e permanece pendente para a janela de deploy, após backup.

### Tarefa 2

- Nenhuma migration criada ou necessária.

### Tarefa 3

- Nenhuma migration criada ou necessária; a separação usa os identificadores de empresa já persistidos e contratos explícitos de requisição.

## Endpoints, services e repositories

### Tarefa 1

- `GET /tso`: novo query param opcional `empresaTsoId`; `X-Empresa-Id` continua representando a empresa ativa.
- `POST /entradas-mercadoria` e `PUT /entradas-mercadoria/{id}`: autorizam separadamente todas as empresas de TSO informadas no payload.
- `EntradaMercadoriaServiceImpl`: resolução canônica e transacional por empresa + TSO em create/update/delete e reversões.
- `TsoService.list`: nova consulta por empresa alvo via query, sem alterar a sessão global.
- Repositories: nenhum contrato alterado na Tarefa 1.

### Tarefa 2

- `POST /entradas-mercadoria`: continua criando a Entrada e exatamente um título automático de origem `CUSTO_TSO` na mesma transação quando houver custo.
- `GET /contas-pagar/entrada-mercadoria/{entradaId}`: lista o título vinculado dentro do escopo da empresa financeira ativa.
- `PUT /contas-pagar/entrada-mercadoria/{entradaId}/titulos/{tituloId}`: revisa o mesmo título automático, validando empresa, vínculo e classificação, sem permitir conversão em título manual.
- `ContaPagarEntradaMercadoriaService`: recebe `empresaFinanceiraId` explicitamente na sincronização e preserva a empresa original do título em atualizações.
- `ContaPagarEntradaMercadoriaServiceImpl`: sincronização idempotente, cancelamento/reabertura auditados e preservação de classificação histórica inalterada.
- `ContaPagarServiceImpl`: autorização do GET/PUT pelo título da empresa ativa e validação de classificação no contexto financeiro.
- `ContaPagarHistoricoRepository`: consulta determinística do último histórico para provar a causa do cancelamento antes de reabrir.
- `EntradaMercadoriaServiceImpl`: passa o contexto financeiro explicitamente e mantém o título dentro da transação da Entrada.

### Tarefa 3

- `GET /entradas-mercadoria/{id}`, `GET /entradas-mercadoria/{id}/historico` e `DELETE /entradas-mercadoria/{id}`: aceitam `empresaId=B` como query operacional autorizada, sem alterar o header `A`.
- `POST /entradas-mercadoria` e `PUT /entradas-mercadoria/{id}`: usam `empresaId=B` do corpo e mantêm `A` como contexto financeiro; empresas `C` dos itens são autorizadas separadamente.
- `GET /contas-pagar/entrada-mercadoria/{entradaId}` e o PUT de título vinculado: aceitam empresa financeira alvo explícita e também autorizam a empresa operacional da Entrada.
- Criação de duplicatas da Entrada: usa `empresaId=B`, preservando a regra de estoque, e valida a autorização antes de qualquer consulta que revele estado.
- Listagens de Categoria de Despesa e Centro de Custo: aceitam `empresaId` alvo autorizado; Forma de Pagamento continua global.
- `EntradaMercadoriaRepository`: novo carregamento pessimista da Entrada para update/delete.
- Services de Entrada e Contas a Pagar: contratos recebem empresa operacional e financeira separadamente, rejeitam migração silenciosa de ownership e mantêm rollback transacional.

## Componentes

### Tarefa 1

- `EntradaMercadoriaPage`: select `Empresa do TSO`, validação obrigatória, limpeza de seleção dependente, busca por empresa e exibição da empresa no resumo do item.
- Modelo Flutter `EntradaMercadoriaItem`: round-trip de `empresaTsoId` em JSON e `copyWith`.
- Cache/listagem do `TsoService`: segmentação pela empresa consultada.

### Tarefa 2

- `EntradaMercadoriaPage`: captura a empresa ativa financeira, preserva o snapshot retornado pelo save e dispara o handoff financeiro somente após o commit.
- `EntradaPagamentoEditDialog`: tornou-se reutilizável/publicamente acessível para o fluxo pós-save e salva pelo endpoint específico da Entrada.
- Resumo do modal: empresa financeira, fornecedor, valor, descrição, Entrada/NF, TSO(s) desambiguados, classificação, vencimento e forma prevista.
- `executarEntradaMercadoriaPosCommit`: isola handoff e recarga, limita cada tentativa e gera mensagem recuperável sem sugerir repetição do POST.

### Tarefa 3

- `EntradaMercadoriaPage`: empresa da operação e empresa do TSO são estados locais; carregar, selecionar, salvar, editar, visualizar e excluir não mutam `EmpresaSession`.
- `EntradaMercadoriaService`: detalhes/exclusão enviam a empresa operacional por query e preservam o header ativo.
- `EntradaDuplicatasDialog` e `EntradaPagamentoEditDialog`: resolvem explicitamente a empresa financeira correta para estoque versus Custo TSO/híbrida.
- `GlobalEmpresaSelector`: diferencia ação explícita do usuário de reload/normalização interna e protege respostas assíncronas obsoletas.
- `EmpresaContextNavigator`: observa apenas `globalSelectorRevision`, consome a mudança sem reempilhar o Dashboard e ignora alterações programáticas.

## Decisões arquiteturais

- `X-Empresa-Id` nunca transporta a empresa alvo do TSO; ele permanece ligado ao contexto global. A empresa do TSO é dado explícito da operação.
- A autorização no backend é obrigatória mesmo que o select do frontend já filtre empresas permitidas, evitando IDOR por payload adulterado.
- Número de exibição de TSO não é identidade global. Toda mutação usa chave composta empresa + TSO e bloqueio pessimista pela identidade interna.
- O vínculo histórico é preservado e anomalias são encaminhadas para reconciliação, sem exclusão ou sobrescrita silenciosa.
- As 13 tarefas formam uma única entrega funcional; a versão visível será incrementada uma vez, de `1.3` para `1.4`, após a revisão integrada e antes da publicação.
- Não foi criado commit por tarefa porque os repositórios aninhados já possuíam alterações anteriores sobrepostas; checkpoints persistentes serão a trilha de continuidade desta execução.
- O título automático de Custo TSO é a fonte única do handoff financeiro: o modal apenas confirma/edita esse registro, nunca cria um segundo título.
- A empresa financeira é um parâmetro explícito de domínio e não pode ser derivada da empresa do TSO.
- A fronteira de commit termina no retorno de `salvar`: falhas posteriores são recuperáveis e não invalidam nem repetem a operação persistida.
- Reabertura automática exige prova no último evento de auditoria; na ausência dessa prova, prevalece o cancelamento financeiro deliberado.
- A separação de empresa segue a matriz `A/B/C`: header e título CUSTO em `A`; Entrada, estoque e duplicatas comuns em `B`; custo aplicado ao TSO em `C`.
- Sinais de estado e navegação são distintos: `contextRevision` informa mudança real de contexto, enquanto `globalSelectorRevision` só autoriza o reset de rota iniciado no seletor global.
- O escopo autorizado é revalidado depois do lock da Entrada para evitar que o payload e o estado persistido divirjam entre autorização e mutação.
- Ownership financeiro histórico nunca é transferido implicitamente ao trocar a empresa ativa; qualquer reconciliação futura deverá ser explícita e auditável.

## Regras que não podem ser esquecidas

- Seletores internos da Entrada de Mercadoria não podem alterar a empresa ativa global nem disparar navegação ao Dashboard.
- Na Tarefa 2, o Contas a Pagar deve usar a empresa ativa global, mesmo quando o custo pertence a TSO de outra empresa.
- Preservar dados históricos e criar migrations seguras antes de remover estruturas antigas.
- Operações financeiras, de estoque, TSO e caixa devem permanecer consistentes e transacionais quando aplicável.
- Validação de campo obrigatório deve abrir a seção correta, focar/rolar ao primeiro campo inválido e preservar os demais valores.
- Antes de publicar: incrementar a versão visível, executar backups, aplicar migrations manuais na ordem documentada e seguir o roteiro do `README.md`, sem registrar credenciais.

## Testes executados

### Tarefa 1

- Backend focado: `EntradaMercadoriaRequestDTOValidationTest`, `EntradaMercadoriaServiceImplHibridaTest`, `EntradaMercadoriaControllerEmpresaTsoTest` e `TsoCompatControllerTest`.
- Backend adicional: cenário com duas empresas possuindo `TSO-0150`, garantindo atualização independente.
- Backend completo: `mvnw.cmd test`.
- Backend isolado: `RelatorioApplicationContextTest` repetido após a falha da suíte completa.
- Backend build: `mvnw.cmd clean package -DskipTests`.
- Frontend análise: `flutter analyze`.
- Frontend focado: testes de modelo híbrido e consulta de TSO por empresa alvo.
- Frontend completo: `flutter test --reporter compact`.
- Frontend build web release com `API_BASE_URL` do roteiro de homologação.
- Higiene de diff: `git diff --check` nos repositórios Backend e Frontend.

### Tarefa 2

- Backend focado: 43 testes de sincronização financeira, atualização do título, reabertura/cancelamento, classificação histórica, Entrada híbrida e validação DTO.
- Backend completo: `mvnw.cmd -q test`.
- Backend build: `mvnw.cmd -q clean package -DskipTests`.
- Frontend focado: testes do modal/handoff financeiro e da fronteira pós-commit, além das regressões da Tarefa 1.
- Frontend completo: `flutter test --reporter compact`.
- Frontend análise: `flutter analyze`.
- Frontend build: `flutter build web --release --dart-define=API_BASE_URL=https://api-hml.sistemadivisao.com.br`.
- Higiene de diff: `git diff --check` em Backend e Frontend.

### Tarefa 3

- Backend focado: 59 testes cobrindo controller/escopo da Entrada, serviço híbrido, sincronização/atualização/duplicatas financeiras, ownership e autorização antes de consultas.
- Backend completo: `mvnw.cmd -q test`.
- Backend build limpo: `mvnw.cmd -q clean package -DskipTests`.
- Frontend focado: matriz A/B/C, contratos HTTP, sessão intacta, sinal de troca global e navegação ao Dashboard.
- Frontend completo: `flutter test`.
- Frontend análise: `flutter analyze`.
- Frontend build web release.
- Auditorias independentes do fluxo A/B/C, IDOR, ownership, lock e redirecionamento.
- Higiene de diff: `git diff --check` em Backend e Frontend.

## Resultado dos testes

### Tarefa 1

- Backend focado: 32 testes, 0 falhas, 0 erros; repetição de `EntradaMercadoriaServiceImplHibridaTest` após o novo cenário também passou.
- Backend completo: 129 testes, 128 passaram e 1 erro intermitente em `RelatorioApplicationContextTest`, durante bootstrap de `LojaEnderecoEntity`; o mesmo teste passou isoladamente sem alteração. Não há arquivo da Tarefa 1 no stack/caminho da falha.
- Backend build: concluído com sucesso.
- Flutter analyze: sem issues.
- Flutter completo: 62 testes, todos passaram.
- Flutter build web: concluído com sucesso; apenas avisos existentes de compatibilidade Wasm/fontes.
- `git diff --check`: sem erros de whitespace; somente avisos de conversão LF/CRLF no Frontend.

### Tarefa 2

- Backend focado: 43/43 testes passaram.
- Backend completo após todos os ajustes: 144 testes, 0 falhas, 0 erros, 0 ignorados.
- Backend build: concluído com sucesso.
- Frontend focado/regressão: 14 testes passaram na rodada do pós-commit; testes adicionais do modal também passaram.
- Frontend completo: 68 testes, todos passaram.
- Flutter analyze: sem issues.
- Flutter build web: concluído com sucesso; somente avisos não bloqueantes já conhecidos sobre Wasm e fontes.
- Bootstrap/contexto: falha intermitente reproduzida, causa de ordem corrigida e suíte completa estabilizada.
- `git diff --check`: sem erros.

### Tarefa 3

- Backend focado: 59/59 testes passaram.
- Backend completo final: 162 testes em 29 suítes, 0 falhas, 0 erros e 0 ignorados.
- Backend build limpo: concluído com sucesso.
- Frontend completo final: 76/76 testes passaram.
- Flutter analyze: sem issues.
- Flutter build web: concluído com sucesso; somente avisos preexistentes sobre Wasm/fontes.
- `git diff --check`: sem erros; apenas avisos de conversão LF/CRLF no Frontend.

## Pendências

- Iniciar a Tarefa 4 investigando a causa real do estado quebrado do componente de Produto após `Limpar`, antes de implementar a correção.
- Na Tarefa 6, apresentar UX clara quando uma Entrada possuir título histórico em empresa financeira diferente da empresa ativa; o backend já bloqueia migração silenciosa e preserva os dados.
- Ainda não há teste JPA concorrente real para provar o lock/rollback integrado de Entrada + estoque + TSO + Contas a Pagar; a regra possui cobertura unitária e será reavaliada na revisão integrada.
- Aplicar e conferir a migration da Tarefa 1 em PostgreSQL somente após os backups da publicação; reconciliar eventuais linhas da tabela `entradas_mercadoria_empresa_tso_revisao`.
- A versão visível e o deploy permanecem reservados para a entrega integrada das 13 tarefas.
