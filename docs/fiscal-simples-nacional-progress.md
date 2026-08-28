# Reestruturação Fiscal — Simples Nacional (NF-e 55 / NFC-e 65)

> Documento de acompanhamento. Cada etapa deve ser validada antes da próxima.
> Regra de negócio: o ERP atende **exclusivamente** lojas optantes pelo **Simples Nacional**.
> Não desenvolver motor de Lucro Presumido / Lucro Real.

---

## ETAPA 1 — AUDITORIA DO CÓDIGO ATUAL (concluída em 2026-08-27)

### 1.1 Stack fiscal encontrada

| Item | Situação |
|---|---|
| Biblioteca | `br.com.swconsultoria:java-nfe:4.00.51` + `java_certificado:3.8` ([pom.xml](../BackEnd/pom.xml)) |
| Layout | NF-e/NFC-e **4.00** (`schema_4`), `ConstantesUtil.VERSAO.NFE = "4.00"` |
| Schemas | `BackEnd/.nfe/schemas/schemas/` — `leiauteNFe_v4.00.xsd` já contém grupo **`IBSCBS` (opcional, minOccurs=0)** e `IBSCBSTot` — a lib 4.00.51 traz classes `TIBSCBSTot`, `TCIBS`, `TIBSCBSMonoTot`, `TCredPresIBSZFM`, `TTribRegular` etc. |
| Migrations | **Não há Flyway/Liquibase.** Evolução de schema é `spring.jpa.hibernate.ddl-auto=update` ([application.yml](../BackEnd/src/main/resources/application.yml)) |
| Persistência | MySQL/MariaDB (prod), H2 (local) |
| Certificado | A1 `.pfx` em `../Certificado` ou upload por loja; senha criptografada (`CryptoConverter`) em `nfe_configuracoes.certificado_senha` |
| Deploy | Manual via SSH (`187.77.38.146`), `docker compose up -d --build backend` + `flutter build web` + `scp` ([README.md](../README.md)) |
| Versão atual | `1.32` em [FrontEnd/lib/config/app_version.dart](../FrontEnd/lib/config/app_version.dart) |

### 1.2 Capacidades da biblioteca `java-nfe` 4.00.51 (facade `br.com.swconsultoria.nfe.Nfe`)

Confirmado nos fontes do jar (`Nfe.java`):

- `montaNfe`, `enviarNfe`, `consultaRecibo` — **em uso**
- `statusServico` — **em uso** ([NfeSefazService](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/service/NfeSefazService.java))
- `consultaXml(config, chave, tipoDocumento)` — consulta situação pela chave — **disponível, não usado**
- `cancelarNfe(config, TEnvEvento, valida, tipoDocumento)` — evento cancelamento — **disponível, não usado**
- `cce(config, ...)` — carta de correção — **disponível, não usado**
- `inutilizacao(config, TInutNFe, tipoDocumento, valida)` — **disponível, não usado**
- `consultaCadastro`, `distribuicaoDfe`, `enviarEpec`, `manifestacao` — disponíveis

**Conclusão:** cancelamento, CC-e, inutilização e consulta por chave **não precisam de nada inventado** — a lib suporta. Falta implementar a camada do ERP (montagem do evento, envio, persistência de protocolo/XML).

### 1.3 Confirmação dos placeholders apontados no diagnóstico anterior

Todos **confirmados** no código atual:

| Item | Local | Situação atual |
|---|---|---|
| CSOSN 102 hardcoded | [NfeEmissaoService.buildImposto()](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/service/NfeEmissaoService.java) L378-407 | `ICMSSN102` fixo, `CSOSN "102"` fixo, sem parâmetro |
| Origem `0` hardcoded | mesmo método, L384 | `icmssn102.setOrig("0")` |
| PIS CST 99 / base 0 / % 0 | L387-393 | `PISOutr` CST `99`, VBC/PPIS/VPIS `0.00` |
| COFINS CST 99 / base 0 / % 0 | L395-401 | `COFINSOutr` CST `99`, tudo `0.00` |
| Totais fiscais zerados | [buildTotal()](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/service/NfeEmissaoService.java) L409-436 | vBC, vICMS, vFCP, vST, vPIS, vCOFINS, vIPI, vDesc, vFrete = `"0.00"` fixos; só vProd/vNF calculados de `tso.getValorTotal()` |
| CFOP do item | [buildProduto()](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/service/NfeEmissaoService.java) L365 | `prod.setCFOP(configuracao.getCfopPadrao())` — mesmo CFOP para todos |
| CFOP padrão 5102 | [NfeProperties](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/config/NfeProperties.java) L15, [NfeConfiguracaoEntity](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/entity/NfeConfiguracaoEntity.java) L91/L110 | `normalize(cfopPadrao, "5102")` fixo, sem lógica interna/interestadual |
| Restrição a homologação | [NfeEmissaoService.emitir()](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/service/NfeEmissaoService.java) L107; [DocumentoFiscalService](../BackEnd/src/main/java/erp_api/core/documentofiscal/service/DocumentoFiscalService.java) L66 chama `validarProntoParaHomologacao` | Ambiente vem de `NfeConfiguracaoEntity.ambiente` (HOMOLOGACAO/PRODUCAO) — **PRODUÇÃO já é tecnicamente possível**; o gate real é `criarConfiguracoes()` L194 que já lê `getAmbiente()`. Não há bloqueio rígido a produção, mas o diagnóstico pré-emissão só valida "pronto para homologação" |

### 1.4 Achados adicionais (não estavam no diagnóstico anterior)

1. **Não existe snapshot fiscal algum.** `DocumentoFiscalEntity` não tem coleção de itens. `NfeEmissaoService.buildItens()` e `DocumentoFiscalManutencaoService.buildItens()` leem os itens **ao vivo da TSO** toda vez (inclusive na tela de detalhe/gestão). Se produto/preço mudar depois, a "nota" exibida muda. XML de envio só é persistido se `<= 4000 chars` (`safeXmlForStorage`), senão é descartado; XML autorizado idem, com fallback para arquivo em disco.
2. **Dados do produto do form são ignorados na emissão.** [produto_page.dart](../FrontEnd/lib/pages/produto_page.dart) coleta ICMS/PIS/IPI/COFINS (dropdowns) e NCM (texto), mas `buildImposto()` não recebe o produto — os valores digitados nunca chegam ao XML.
3. **NCM** é `String` livre ([ProdutoEntity](../BackEnd/src/main/java/erp_api/core/produto/entity/ProdutoEntity.java) L67-69); validação só de tamanho (`length == 8`) no front. Sem tabela de referência.
4. **Sem CEST, sem origem da mercadoria, sem CFOP por produto/operação, sem CST IPI utilizável, sem unidade tributável × comercial, sem GTIN real** (`CEAN`/`CEANTrib` = `"SEM GTIN"` sempre).
5. **`enum Icms`** já traz CSOSN 101–900 mas com descrições atípicas ("não mapeado") e `doCodigo(null)` cai em `CST_102` (fallback perigoso).
6. **Numeração NF-e/NFC-e compartilhada.** `NfeConfiguracaoEntity` tem **um** `serie` + **um** `proximoNumero`. NFC-e e NF-e usam o mesmo contador — fiscalmente devem ser sequências independentes (modelo 55 × 65).
7. **Reserva de número não é concorrente-segura.** [`reservarProximoNumero()`](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/service/NfeEmissaoService.java) L712-719 faz `get + save` sem lock/transação isolada — dois emissores simultâneos podem pegar o mesmo número.
8. **Cancelamento / CC-e / Inutilização** ([DocumentoFiscalManutencaoService](../BackEnd/src/main/java/erp_api/core/documentofiscal/service/DocumentoFiscalManutencaoService.java) L259-311): apenas registram evento `NAO_IMPLEMENTADA` / `BLOQUEADA`. Não há chamada SEFAZ. `DocumentoFiscalStatus` nem tem estados para cancelamento pendente/CC-e.
9. **`consultarStatus` do documento** chama `sefazService.consultarStatus(documento.getEmpresaId(), null)` — mas isso é **status do serviço** (`Nfe.statusServico`), não consulta da situação da chave (`Nfe.consultaXml`). Reconciliação real (perdi a resposta, consultar antes de reemitir) não existe.
10. **CRT hardcoded `"1"`** ([buildEmit](../BackEnd/src/main/java/erp_api/core/documentofiscal/nfe/service/NfeEmissaoService.java) L304). Correto para a maioria de Simples Nacional, mas deveria vir do cadastro (1 = Simples; 4 = MEI; 2 = Simples com excesso sublimite).
11. **`generateCodigoNumerico` (cNF)** é determinístico a partir do número + nanossegundos — risco baixo mas não é aleatório real como recomenda a SEFAZ.
12. **`resolveCodigoPagamento`** mapeia só DINHEIRO→01, PIX→17, resto→99. NFC-e com tPag 99 tende a rejeição (cStat 528/償). Cartão (03/04), precisa de grupo `card` com CNPJ credenciadora/bandeira em muitos casos.
13. **DIFAL / partilha** (`idDest=2`, consumidor final não contribuinte interestadual): não tratado. Para óptica/varejo Simples Nacional a venda interestadual a consumidor final teria ICMS DIFAL — hoje sai sem nada.
14. **`DocumentoFiscalManutencaoService.consultarStatus`** usa `documento.getEmpresaId()` como `lojaId` — ok, empresa = loja aqui (`LOJA.loja_id`). Confirmar que `empresaId` no documento é sempre o `loja_id` correto da TSO (é setado em `TsoCompatService.issueFiscalDocument` a partir de `empresaId`/`tso.getLojaId()`).
15. **Sem testes fiscais.** `BackEnd/src/test` não tem nenhum teste de `documentofiscal` / `nfe`.
16. **Endereço da loja/cliente** usa `firstLojaEndereco` / `min(id)` — não há conceito de endereço fiscal principal.
17. **`fiscal.nfe.enabled=true` e CSC de homologação hardcoded no `application.yml`** (`nfce-csc-padrao`) — aceitável para homologação, precisa sair para produção.

### 1.5 Ciclo fiscal atual (resumo)

```
TSO paga → issueFiscalDocument → DocumentoFiscalService.emitir
  → valida "pronto p/ homologação"
  → NfeEmissaoService.emitir: reserva número, monta XML (impostos placeholder),
    envia (síncrono/assíncrono), processa protocolo, grava chave/protocolo/XML
  → status EMITIDA | ERRO
Ações pós-emissão: consultar status do serviço, reprocessar, imprimir DANFE, ver/baixar XML.
Cancelamento / CC-e / inutilização / estorno: NÃO implementados (stub).
```

---

## DECISÕES PENDENTES (bloqueiam o avanço)

1. **Migrations:** adotar **Flyway** (recomendado para área fiscal — histórico auditável, evita `ddl-auto` recriar/derrubar coluna) ou manter `ddl-auto=update` só aditivo?
2. **CSOSNs realmente usados** pelas lojas (óptica/varejo): tipicamente `102` (sem ST) e `500` (mercadoria com ICMS-ST já recolhido — armações/lentes com ST em vários estados). Confirmar lista.
3. **PIS/COFINS Simples Nacional:** padrão para revenda no Simples é **CST 49** (outras operações de saída) com base/valor zero, OU CST 99. Confirmar o que a contabilidade da empresa orienta. (Hoje está 99.)
4. **Homologação:** há certificado A1 + CSC de homologação disponíveis para testes reais contra a SEFAZ (UF)? Qual UF? Sem isso, os testes ficam limitados a geração+validação de XML contra XSD.
5. **Escopo desta entrega:** implementar tudo (etapas 2–41) é várias semanas. Proponho fatiar (ver plano abaixo) e entregar/validar por fase. Confirmar prioridade.
6. **Reforma tributária (IBS/CBS/IS):** o grupo é **opcional** no schema atual. Em 2026 (ano-teste) a obrigatoriedade de preenchimento tem regras específicas por NT. Manter como **infraestrutura + armazenamento, sem cálculo/rates fabricados** até a contabilidade definir? (recomendado)
7. **Deploy:** o README traz senha SSH em texto. Não executarei deploy com credencial exposta sem confirmação explícita e não registrarei segredo em commit/log.

---

## PLANO PROPOSTO (fases)

- **Fase A — Fundação de dados fiscais** (etapas 3,5,6,7,8,10): NCM ref., CEST, Origem (enum), CFOP (tabela + seleção interna/interestadual), cadastro fiscal do produto, CRT na loja, série/numeração NF-e × NFC-e separadas + reserva transacional.
- **Fase B — Motor tributário + snapshot** (etapas 9,11,12,13,14,15): `MotorTributarioSimplesNacional` isolado do builder XML; `DocumentoFiscalItemEntity` com snapshot (NCM/CEST/CFOP/origem/CSOSN/CST PIS/COFINS/IPI/bases/%/valores); totais calculados dos itens; persistência garantida de XML.
- **Fase C — Builder XML real** (etapa 8 cont., 16): `buildImposto` por item a partir do snapshot; DIFAL/FCP/ST quando aplicável; pagamentos NFC-e corretos.
- **Fase D — Eventos SEFAZ** (etapas 19,20,21,22,23,24,25): cancelamento, CC-e, inutilização, consulta por chave, idempotência, tratamento de rejeição legível.
- **Fase E — NFC-e** (etapa 18): QR Code, CSC por ambiente, contingência, DANFE NFC-e.
- **Fase F — Produção** (etapas 17,29,34,41): diagnóstico pré-produção, config por empresa, proteção de segredo.
- **Fase G — Front + validações** (etapas 27,28,33): Gestão Fiscal, filtros, validação no cadastro de produto (scroll/foco/erro).
- **Fase H — Testes** (etapas 37,38,39): unitários do motor, XML×XSD, homologação real (se credenciais).
- **Fase I — Versão + deploy** (conforme README).

---

## DECISÕES TOMADAS (2026-08-27)

1. **Ritmo:** fase por fase, com validação do usuário entre fases.
2. **Migrations:** adotar **Flyway** agora.
3. **Homologação:** há certificado A1 + CSC reais (usuário informará UF/dados na Fase de testes).
4. **Regra fiscal:** usar defaults conservadores **parametrizáveis** e documentar "confirmar com contabilidade":
   - CSOSN `102` (sem ST) e `500` (com ST retido) selecionáveis por produto;
   - PIS/COFINS **CST 49** (outras operações de saída), base/valor zero, para revenda no Simples;
   - Origem `0` como default editável.

---

## ⚠️ ACHADO DE INTEGRAÇÃO — FLYWAY × `ddl-auto`

O projeto inteiro depende de `spring.jpa.hibernate.ddl-auto=update` para **criar todo o schema**. O Flyway (autoconfig Spring Boot) roda **antes** do Hibernate. Consequências:

- Em um **banco já existente** (produção atual, H2 local já populado): Flyway pode rodar `ALTER TABLE` / `CREATE TABLE` normalmente, e o `ddl-auto=update` seguinte só reconcilia o resto. **Funciona.**
- Em um **banco vazio** (novos testes `@SpringBootTest` com `create-drop`, primeiro deploy, CI): o Flyway roda contra um schema **sem nenhuma tabela** e qualquer `ALTER TABLE produtos ...` **falha** (a tabela ainda não existe — quem a cria é o Hibernate, depois).

Há ~4 testes `@SpringBootTest` de contexto completo que sobem o Spring inteiro com H2 `create-drop`. Se o Flyway ficar habilitado globalmente com migrations que fazem `ALTER` em tabelas do Hibernate, **esses testes quebram**.

### Estratégia adotada (segura, não destrutiva)

1. Flyway habilitado em todos os perfis, `baseline-on-migrate=true`, `baseline-version=1` (o schema atual de produção é "carimbado" como v1).
2. **Migrations Flyway só criam tabelas novas e independentes** (`ncm`, `cfop`, ... com `CREATE TABLE IF NOT EXISTS`) — nunca `ALTER TABLE` em tabela que hoje é do Hibernate.
3. **Colunas novas em tabelas existentes** (`produtos`, `nfe_configuracoes`) continuam sendo criadas pelo `ddl-auto=update` (aditivas, `NULL`-able → seguro em MySQL e H2).
4. **Dados de referência** (lista de CFOP, NCMs curados) são semeados por um *seeder* Java idempotente (`find-or-create`), não por `INSERT` SQL — cross-DB safe e re-executável. Segue o padrão de `UsuarioBootstrap` já existente.
5. `ddl-auto` permanece `update` nesta fase (transição). Migração completa para `validate` fica como item futuro fora do escopo desta entrega.

Quando existir uma migration que **precise** alterar tabela do Hibernate ou fazer backfill de dados legados, ela será um passo Java (`ApplicationRunner`) transacional e idempotente, não SQL Flyway — para não depender da ordem de criação.

---

## PLANO DETALHADO — FASE A (Fundação de dados fiscais)

Sub-fatiada para validação incremental:

### A1 — Infra + referência (backend)
- `flyway-core` + `flyway-mysql` no pom; config em `application.yml` / `-local`.
- `V2__fiscal_reference_tables.sql`: `CREATE TABLE IF NOT EXISTS ncm`, `cfop`.
- `NcmEntity` + repo + `NcmService` (validação de formato sempre; existência só se `fiscal.ncm.exigir-cadastro=true`, default `false`) + `NcmController` (CRUD) + seeder curado (~15 NCM de óptica/varejo).
- `CfopEntity` + repo + `CfopService` + `CfopController` + seeder curado (CFOPs oficiais de venda/devolução) + `CfopResolverService` (interna 5xxx × interestadual 6xxx, com/sem ST).
- `enum OrigemMercadoria` (0–8, Anexo I Convênio s/nº) — sem tabela.
- `enum CestFormato` util + validador de formato CEST (7 dígitos).
- Testes unitários: `OrigemMercadoria`, validadores NCM/CEST, `CfopResolverService`.

### A2 — Cadastro fiscal do produto (backend + frontend)
- `ProdutoEntity`: `+cest`, `+origem`, `+unidadeTributavel`, `+gtin` (mantém `ncm`, `icms`=CSOSN, `pis`, `cofins`, `ipi`). Colunas via `ddl-auto`.
- `ProdutoRequestDTO` / `ProdutoResponseDTO` / `ProdutoMapper` / `ProdutoServiceImpl` (validações: NCM formato, CEST formato quando informado, origem obrigatória, CSOSN compatível com Simples).
- Front: `produto_page.dart` — campos CEST, Origem (dropdown), unidade tributável, GTIN; correção dos defaults de CSOSN; UX de erro (scroll + foco + preserva dados) conforme Etapa 33.

### A3 — Numeração NF-e × NFC-e + CRT
- `NfeConfiguracaoEntity`: `+serieNfce`, `+proximoNumeroNfce`, `+crt` (default `"1"`). Colunas via `ddl-auto`; backfill idempotente (`serieNfce = serie` etc.) por `ApplicationRunner`.
- `NfeNumeroService`: reserva transacional (`@Transactional(REQUIRES_NEW)` + lock pessimista) por `(lojaId, modelo)`.
- Wire mínimo em `NfeEmissaoService`: usar série/número da NFC-e quando `tipo == NFCE`.
- `NfeConfiguracaoRequestDTO`/`ResponseDTO` + tela de config fiscal no front.

> **Nada nesta fase altera o cálculo de imposto nem o XML de impostos** — `buildImposto`/`buildTotal` continuam com placeholder até a Fase B/C. A Fase A só monta a base de dados e a numeração correta.

---

## A1 — CONCLUÍDA (2026-08-27) — versão 1.32 → 1.33

### Entregue

**Infra Flyway**
- `flyway-core` + `flyway-mysql` no [pom.xml](../BackEnd/pom.xml).
- `spring.flyway` em [application.yml](../BackEnd/src/main/resources/application.yml): `enabled=true`, `baseline-on-migrate=true`, `baseline-version=1`, `locations=classpath:db/migration`, `out-of-order=true`.
- `BackEnd/src/main/resources/db/migration/V2__fiscal_reference_tables.sql` — `CREATE TABLE IF NOT EXISTS ncm`, `cfop` (compatível MySQL/MariaDB + H2 MODE=MySQL). **Não altera nenhuma tabela existente.**
- Verificado: Flyway roda contra H2 vazio (testes) e o `ddl-auto=update` reconcilia o resto. 324 testes verdes.

**NCM** (`erp_api.core.ncm`)
- `NcmEntity` / `NcmRepository` / `NcmService` / `NcmController` (`/fiscal/ncm` CRUD).
- `NcmService.validarFormato()` — 8 dígitos numéricos, rejeita `00000000`.
- `NcmService.validarParaProduto()` — sempre valida formato; exige NCM cadastrado/ativo só se `fiscal.ncm.exigir-cadastro=true` (default `false`).
- `NcmSeeder` (`ApplicationRunner`, idempotente) — 15 NCM de óptica/varejo (armações 9003.x, óculos 9004.x, lentes 9001.x, estojos, etc.).

**CFOP** (`erp_api.core.cfop`)
- `CfopEntity` / `CfopRepository` / `CfopService` / `CfopController` (`/fiscal/cfop` CRUD).
- Enums `TipoOperacaoFiscal` (ENTRADA/SAIDA), `AmbitoOperacao` (INTERNO/INTERESTADUAL/EXTERIOR), `FinalidadeOperacao` (VENDA/DEVOLUCAO/...).
- `CfopService.validarFormato()` — 4 dígitos, 1º dígito ∈ {1,2,3,5,6,7}.
- **`CfopResolverService.resolverVendaSaida(ufOrigem, ufDestino, comIcmsStRetido)`** — seleção automática: mesma UF → 5xxx, UFs diferentes → 6xxx; com ST retido (CSOSN 500) → 5405/6404, sem ST → 5102/6102. Lança `BusinessException` clara se o CFOP não estiver cadastrado (não faz fallback hardcoded).
- `CfopSeeder` (idempotente) — 10 CFOP oficiais (5102/6102/5405/6404 venda; 5202/6202/1202/2202/1411/2411 devolução).

**Origem da mercadoria**
- `erp_api.core.produto.enums.OrigemMercadoria` — códigos oficiais 0–8 (Anexo I Convênio s/nº). `doCodigo(null)` → `NACIONAL` (0). Ainda **não** ligado ao produto/XML (isso é A2).

**Testes** (todos verdes, 324 no total)
- `OrigemMercadoriaTest`, `NcmServiceTest`, `CfopServiceTest`, `CfopResolverServiceTest`, + `RelatorioApplicationContextTest` (contexto completo com Flyway).

### O que A1 **não** faz (de propósito)
- Não altera `buildImposto` / `buildTotal` — placeholders de imposto continuam.
- `CfopResolverService` existe mas ainda não está plugado no `NfeEmissaoService` (fica na Fase C junto do snapshot).
- Nenhum campo novo no produto ainda (A2).
- Numeração NF-e × NFC-e ainda compartilhada (A3).

### Como validar A1
1. Subir o backend local (`./mvnw spring-boot:run -Dspring-boot.run.profiles=local`) — deve aplicar `V2` e logar `CfopSeeder: 10...` / `NcmSeeder: 15...`.
2. `GET /fiscal/ncm` e `GET /fiscal/cfop` (autenticado) — devem retornar as listas semeadas.
3. `POST /fiscal/ncm` com `{"codigo":"1234","descricao":"x"}` → 400 com mensagem de formato.
4. Conferir que nada no fluxo de emissão/TSO mudou.

### Pendências / decisões para A2
- Confirmar campos fiscais a adicionar no produto: `cest`, `origem`, `unidadeTributavel`, `gtin` (o resto já existe).
- UF de homologação + dados do certificado (para a fase de testes SEFAZ).

---

---

## A2 + A3 — CONCLUÍDAS (2026-08-27) — versão 1.33 → 1.34

### A2 — Cadastro fiscal do produto (etapas 4, 6, 7, 33)

**Backend**
- `ProdutoEntity` +`cest` (7 díg.), +`origem` ("0".."8"), +`unidadeTributavel`, +`gtin` — colunas via `ddl-auto` (aditivas/nullable). Normalização em `@PrePersist/@PreUpdate`.
- `ProdutoRequestDTO` / `ProdutoResponseDTO` / `ProdutoMapper` — os 4 campos (MapStruct auto-mapeia; DTOs com `@Pattern` para CEST/origem/GTIN).
- `ProdutoServiceImpl` agora injeta `NcmService` e valida no create/update ([`validarCadastroFiscal`](../BackEnd/src/main/java/erp_api/core/produto/service/ProdutoServiceImpl.java)):
  - NCM: `ncmService.validarParaProduto()` (formato sempre; cadastro se configurado);
  - CEST: 7 díg. ou vazio;
  - origem: código 0–8; **ausente → assume "0" (Nacional)** — default conservador editável;
  - GTIN: normalizado para dígitos.
- `withoutCost()` (mascaramento de custo) atualizado para os novos campos.

**Frontend**
- `produto.dart`: model + `fromJson`/`toJson` dos 4 campos.
- `produto_page.dart`: campos **CEST** (7 díg.), **Origem da mercadoria** (dropdown 0–8), **GTIN/EAN** (8/12–14 díg.), com validação client-side. UX de scroll/foco/erro já existente (`AppForm.focusBackendError`) preservada — etapa 33.
- `produto_detail_page.dart`: exibe CEST / Origem / GTIN / CSOSN.

**Tests**: `ProdutoServiceImplCadastroFiscalTest` (5 casos) + ajuste dos testes existentes (`+NcmService` mock, `+4` args nos DTOs). Front `flutter analyze` limpo.

### A3 — Numeração NF-e × NFC-e + CRT + concorrência (etapas 3, 29, 30)

- `NfeConfiguracaoEntity` +`serieNfce`, +`proximoNumeroNfce`, +`crt` (default "1"). Colunas via `ddl-auto`; defaults em `@PrePersist/@PreUpdate`.
- `NfeConfiguracaoBackfillRunner` (`ApplicationRunner`, idempotente) — preenche `serieNfce`/`proximoNumeroNfce`/`crt` em configs legadas.
- **`NfeNumeroService.reservar(lojaId, tipo)`** — reserva transacional com **trava pessimista** (`NfeConfiguracaoRepository.findByLojaIdParaAtualizacao` com `@Lock(PESSIMISTIC_WRITE)`). Contadores 55 e 65 **independentes**. Dentro da transação de emissão → falha local reverte o incremento.
- `NfeEmissaoService`: usa `NfeNumeroService` (removido o `get+save` sem lock); série/número corretos por modelo propagados até `ChaveUtil`/`ide.setSerie`; **CRT do emitente vem de `configuracao.getCrt()`** (antes fixo "1"), com fallback validado 1/2/4.
- `NfeConfiguracaoRequestDTO`/`ResponseDTO` + `NfeConfiguracaoService.save`/`buildDefault` — novos campos.
- **Não altera cálculo de imposto nem grupos do XML de impostos** — segue placeholder até Fase C.

**Tests**: `NfeNumeroServiceTest` (4 casos: contadores independentes, herança de série, config ausente). **333 testes verdes.**

### Pendências desta fase
- Tela de configuração fiscal (frontend) com `serieNfce`/`crt` → agrupar na Fase G.
- UF/dados do certificado de homologação (usuário fornece na Fase H).

---

## FASE A CONCLUÍDA. Próximo: **Fase B** (motor tributário + snapshot do documento + totais).

---

## FASE B + C — CONCLUÍDAS (2026-08-27) — versão 1.34 → 1.35

**Placeholders removidos:** `buildImposto()` fixo (CSOSN 102 / PIS 99 / COFINS 99 / bases 0) e `buildTotal()` zerado **não existem mais**. O XML de impostos e os totais agora vêm do motor tributário item a item.

### Motor tributário — `erp_api.core.documentofiscal.tributacao` (etapas 9–13, 15)
- **`MotorTributarioSimplesNacional.calcular(ContextoTributario, ItemTributavel)` → `ResultadoTributarioItem`** — cálculo separado da serialização XML.
- Regras (conservadoras, **sem inventar alíquota**):
  - CSOSN **102/103/300/400** → grupo `ICMSSN102` (orig + CSOSN), ICMS zero;
  - CSOSN **500** → grupo `ICMSSN500` (orig + CSOSN apenas; valores de ST retido **não presumidos** — sequência opcional no XSD);
  - CSOSN **101** → `ICMSSN101` com `pCredSN`/`vCredICMSSN`, **exige `fiscal.simples.percentual-credito-icms-sn`** senão recusa;
  - CSOSN **201/202/203/900** → **recusa a emissão** com mensagem clara (dependem de parâmetros de ST/MVA ausentes);
  - **PIS/COFINS** → CST **49** (decisão do projeto), base/valor **0.00**, grupo `PISOutr`/`COFINSOutr`; CST 04–09 → grupo `PISNT`/`COFINSNT` preservado;
  - **IPI** → **omitido** por padrão (revenda); `fiscal.simples.ipi-habilitado` para casos específicos;
  - **DIFAL/FCP/ST calculado** → **desligados** por padrão. DIFAL para Simples: nota no doc (ADI 5469/Tema 1093, liminar ADI 5464). Se acionado sem tabela de alíquotas → recusa, não fabrica valor.
- **`CfopResolverService`** agora plugado: CFOP do item vem da operação (interna 5xxx / interestadual 6xxx / ST 5405-6404), **não** mais do `cfopPadrao` 5102.
- **`TotalizadorFiscal`** — soma itens já arredondados a 2 casas → total == soma exata, **sem diferença de centavos** (etapa 15). `vNF = vProd − vDesc + vST + vFrete + vSeg + vOutro + vIPI`.
- `TributacaoProperties` (`fiscal.simples.*`): `cst-pis-cofins-padrao=49`, `percentual-credito-icms-sn` (sem default), `difal-habilitado=false`, `fcp-interno-habilitado=false`, `ipi-habilitado=false`.

### Snapshot fiscal do documento (etapa 14)
- **`DocumentoFiscalItemEntity`** (`documentos_fiscais_itens`, criada pelo `ddl-auto` — FK para `documentos_fiscais`) — 1 linha por item, **nunca recalculada**:
  - colunas denormalizadas (NCM, CEST, CFOP, origem, CSOSN, CST PIS/COFINS/IPI, quantidade, valores, bases, valores de tributo) para filtro/relatório;
  - `tributacao_snapshot` (TEXT/JSON) com o detalhamento completo — bases, percentuais, grupos e os campos da reforma tributária quando aplicáveis.
- `DocumentoFiscalEntity.itens` (`@OneToMany` cascade ALL). Persistido junto com o documento na emissão (mesmo em caso de rejeição SEFAZ, o snapshot fica gravado). Re-emissão limpa e regrava.
- `NfeEmissaoService`: calcula contexto+resultados+totais **antes** de reservar número (recusa fiscal não consome numeração); monta `Det`/`Imposto`/`Total` a partir de `ResultadoTributarioItem`; usa NCM/CEST/GTIN/unidade tributável reais do produto.

### Reforma tributária (etapa 31)
- A lib `java-nfe 4.00.51` e o `leiauteNFe_v4.00.xsd` do projeto **já trazem o grupo `IBSCBS` (opcional)**.
- Nesta fase: **infraestrutura de armazenamento** — o `tributacao_snapshot` JSON tem espaço para os campos; o motor está isolado para receber um `CalculadorReformaTributaria` futuro. **Nenhuma alíquota de transição hardcoded.** Emissão no layout vigente não exige o grupo preenchido.

### Testes (todos verdes — 349)
- `MotorTributarioSimplesNacionalTest` (10): CSOSN 102/500/101/900, interna×interestadual, PIS NT, arredondamento, DIFAL on/off.
- `TotalizadorFiscalTest` (2): soma sem drift, desconto.
- `NfeImpostoXmlTest` (4): marshalling do `Imposto`/`Total` → estrutura `<ICMSSN102>`/`<CSOSN>`/`<PISOutr><CST>49`/`<vProd>`/`<vNF>`; confirma ausência de `CST 99` e de `<IPI>`.

### Pendências
- Validação XML **completa contra XSD com assinatura** → Fase H (precisa do certificado de homologação).
- Grupos ICMS-ST reais (201/202/203/900), FCP interno, DIFAL calculado → dependem de parâmetros da contabilidade (bloqueiam emissão hoje, com mensagem clara).

---

## FASE D — CONCLUÍDA (2026-08-27) — versão 1.35 → 1.36

Eventos SEFAZ reais (a lib `java-nfe 4.00.51` suporta todos — nada inventado).

### `NfeEventoService` (`erp_api.core.documentofiscal.nfe.service`)
- **`cancelar(documento, justificativa)`** → `CancelamentoUtil.montaCancelamento` + `Nfe.cancelarNfe` + `criaProcEventoCancelamento`. cStat 135/136/155 = aceito (inclui fora do prazo). Retorna protocolo + XML do procEvento.
- **`cartaCorrecao(documento, texto, sequencia)`** → `CartaCorrecaoUtil.montaCCe` + `Nfe.cce`. Só NF-e 55. Sequência calculada a partir dos eventos já registrados.
- **`consultarPorChave(lojaId, chave, tipo)`** → `Nfe.consultaXml`. cStat 100 = autorizada, 101/151 ou `retCancNFe`/procEvento 110111 = cancelada.

### `DocumentoFiscalManutencaoService` — stubs substituídos
- `cancelar` / `cartaCorrecao`: chamam a SEFAZ de verdade; sucesso → `status=CANCELADA` (cancel) e persistência do evento com **protocolo, cStat, sequência, chave, XML do evento** (`DocumentoFiscalEventoEntity` ganhou esses campos). Rejeição → `BusinessException` com **`cStat - xMotivo` legível** (etapa 25), nota permanece EMITIDA, evento FALHA gravado.
- `consultarStatus`: se há chave → consulta a **situação da chave** e **reconcilia o estado local** (etapa 23) — nota cancelada na SEFAZ vira CANCELADA localmente; nota autorizada apesar de ERRO local vira EMITIDA (resposta perdida).
- `buildAcoes`: `podeCancelar`/`podeCartaCorrecao` agora exigem nota **com chave**; `podeInutilizar = true`.

### Cancelamento fiscal ≠ cancelar TSO (etapa 20)
- O cancelamento passa **obrigatoriamente** pela SEFAZ. Não há marcação local de "cancelado" sem evento autorizado. Se a SEFAZ recusar (prazo etc.), a mensagem é exibida e o status não é falsificado.

### Inutilização (etapa 22) — `NfeInutilizacaoService` + `/fiscal/nfe/inutilizacoes`
- `NfeInutilizacaoEntity` (`nfe_inutilizacoes`, `ddl-auto`): modelo, série, nº inicial/final, ano, justificativa (15–255), status (SOLICITADA/HOMOLOGADA/REJEITADA), cStat, motivo, protocolo, XML, usuário.
- `InutilizacaoUtil.montaInutilizacao` + `Nfe.inutilizacao`. cStat 102 = homologada → persiste protocolo + procInutilizacao.

### Idempotência (etapa 24)
- `DocumentoFiscalService.emitir`: antes de reemitir uma nota com chave anterior e status ≠ EMITIDA/CANCELADA, **consulta a chave na SEFAZ**. Se já autorizada → assume EMITIDA e retorna (não gera 2ª nota). Se cancelada → bloqueia com mensagem. Consulta indisponível → não bloqueia, registra aviso.
- Numeração já era reservada só após o cálculo fiscal (recusa não consome número) — Fase A3/C.

### Testes (353 verdes)
- `DocumentoFiscalCancelamentoTest` (4): cancelamento autorizado muda status + grava evento; rejeição SEFAZ mantém EMITIDA; bloqueio quando não-emitida; CC-e só NF-e.

### Pendências
- Estorno interno permanece indisponível (sem regra de negócio) — proposital.
- Testes reais dos eventos contra a SEFAZ homologação → Fase H (certificado).

---

## FASE E + F + G — CONCLUÍDAS (2026-08-27) — versão 1.36 → 1.37

### Fase E — NFC-e modelo 65 (etapa 18)
- **Consumidor não identificado:** `validarTso` relaxado para NFC-e — sem CPF/CNPJ válido a NFC-e é emitida com o grupo `dest` **ausente** (permitido no modelo 65). NF-e 55 continua exigindo destinatário identificado. Endereço do destinatário: obrigatório na NF-e, opcional na NFC-e.
- **Formas de pagamento:** `resolveCodigoPagamento` expandido para os códigos `tPag` reais (01 dinheiro, 02 cheque, 03 crédito, 04 débito, 05 crediário/loja, 10/11 vale, 15 boleto, 16 depósito, 17 PIX, 18 transferência, 90 sem pagamento, 99 outros com `xPag`).
- Troco (`vTroco`) e QR Code / CSC / URL de consulta da NFC-e já funcionavam (suplemento) — preservados.

### Fase F — Produção (etapas 17, 41)
- **Trava de produção:** `NfeConfiguracaoEntity.producaoLiberada` (default `false`). `NfeEmissaoService.emitir` **recusa emissão em PRODUCAO** enquanto não liberada explicitamente, com mensagem orientando validar homologação primeiro. Homologação não depende da trava.
- **Segredos (etapa 41):** removido o CSC de NFC-e hardcoded de `application.yml` (base de produção, versionada) — agora só por env var / configuração da empresa. `application-local.yml` mantém default apenas para dev/homologação. O diagnóstico nunca retorna o valor do segredo (só booleanos). Senha do certificado continua criptografada (`CryptoConverter`) e ausente de logs.

### Fase G — Frontend
- **Configuração fiscal** (`configuracoes_page.dart`): nova seção "Numeração fiscal e regime" — série/próximo número **NF-e e NFC-e separados**, **CRT** (1/2/4), switch **"Produção liberada"** com aviso. Endpoint `POST /fiscal/nfe/configuracoes/empresa-ativa` estendido para receber esses campos.
- **Gestão Fiscal** (`nfe_gestao_page.dart`): a página **já tinha** lista completa (empresa, TSO, tipo, número, série, data, cliente, valor, status, chave), filtros (empresa, tipo, número, série, chave, cliente, período, status, valor — etapas 27/28) e botões de ação lendo `acoes.podeCancelar`/`podeCartaCorrecao`/`podeConsultarStatus`. Com o backend da Fase D, **esses botões agora executam eventos SEFAZ reais** (antes retornavam "não implementado").
- **Inutilização:** botão na barra da Gestão Fiscal → diálogo (modelo 55/65, série, nº inicial/final, justificativa 15–255) → `POST /fiscal/nfe/inutilizacoes`.

### Testes: 353 verdes. `flutter analyze` sem novas ocorrências (10 pré-existentes em arquivos não tocados).

---

---

# ETAPA 42 — RELATÓRIO TÉCNICO FINAL

## 1. Como era a emissão antes
`NfeEmissaoService.buildImposto()` gerava **fixo** para todo item: `ICMSSN102` (orig 0, CSOSN 102), `PISOutr`/`COFINSOutr` CST **99** com base/percentual/valor `0.00`. `buildTotal()` zerava todos os campos exceto `vProd`/`vNF` (= `tso.getValorTotal()`). CFOP fixo `5102` (`cfopPadrao`). CRT fixo `"1"`. Sem snapshot: a tela de gestão e o XML liam os itens **ao vivo da TSO**. NF-e/NFC-e compartilhavam série e contador. Cancelamento, CC-e e inutilização eram stubs. Sem testes fiscais.

## 2. Placeholders removidos
- CSOSN 102 / origem 0 hardcoded → vêm do produto (`icms` = CSOSN, `origem`) via motor.
- PIS/COFINS CST 99 base 0 → CST **49** (Simples), grupo correto por CST.
- Totais zerados fixos → calculados dos itens (`TotalizadorFiscal`).
- CFOP item `null` / `5102` fixo → `CfopResolverService` (interna/interestadual/ST).
- CRT `"1"` fixo → `NfeConfiguracaoEntity.crt`.
- Restrição implícita a homologação → trava explícita `producaoLiberada`.

## 3. Motor fiscal
`erp_api.core.documentofiscal.tributacao` — `MotorTributarioSimplesNacional.calcular(ContextoTributario, ItemTributavel) → ResultadoTributarioItem`. **Cálculo separado da serialização XML.** `TributacaoProperties` (`fiscal.simples.*`) parametriza defaults; valores que dependem da contabilidade (crédito ICMS SN, MVA de ST, alíquotas DIFAL) **não têm default** — a emissão é recusada com mensagem clara se acionada sem eles.

## 4–10. Cadastros e regras
- **NCM:** `NcmEntity` + `/fiscal/ncm` CRUD + `NcmService.validarParaProduto()` (formato sempre; existência opcional via `fiscal.ncm.exigir-cadastro`) + seeder curado (15 NCM óptica/varejo).
- **CFOP:** `CfopEntity` + `/fiscal/cfop` CRUD + `CfopResolverService` + seeder (10 CFOP oficiais venda/devolução, com/sem ST).
- **CEST:** `produto.cest` (7 díg., opcional, validado formato) → tag `CEST` no XML quando presente.
- **Origem:** `OrigemMercadoria` (0–8, Anexo I Convênio s/nº); `produto.origem` default "0" editável → tag `orig`.
- **CSOSN:** `produto.icms` (enum já existente 101–900). Suportados: 102/103/300/400 (ICMSSN102), 500 (ICMSSN500), 101 (ICMSSN101, exige % crédito). 201/202/203/900 recusados com mensagem (dependem de parâmetros de ST).
- **PIS/COFINS/IPI:** grupo por CST. Simples → PIS/COFINS CST 49 zerados; CST 04–09 → `PISNT`/`COFINSNT`. IPI **omitido** por padrão (revenda); habilitável.
- **ST/FCP/DIFAL:** arquitetura pronta (`ResultadoTributarioItem.Difal`, campos no snapshot). Cálculo desligado por padrão (DIFAL de optante do Simples: ADI 5469/Tema 1093, liminar ADI 5464). Sem tabela de alíquotas → recusa, não fabrica.

## 11. Snapshots
`DocumentoFiscalItemEntity` (`documentos_fiscais_itens`) — 1 linha/item, colunas denormalizadas (NCM, CEST, CFOP, origem, CSOSN, CST PIS/COFINS/IPI, quantidades, valores, bases, valores de tributo) + `tributacao_snapshot` JSON com o detalhamento completo. Persistido em cascata com o documento na emissão. **Nunca recalculado.**

## 12–13. NF-e / NFC-e
NF-e 55: destinatário e endereço obrigatórios. NFC-e 65: consumidor não identificado → `dest` ausente; endereço opcional; `tPag` mapeado; QR Code/CSC/URL de consulta (suplemento). Numeração 55×65 independente, reserva com trava pessimista (`NfeNumeroService`).

## 14–15. Homologação / Produção
Ambiente por `NfeConfiguracaoEntity.ambiente`. `diagnosticar()` valida certificado, senha, schemas, dados do emitente, credenciais da Receita para o ambiente configurado. **Produção só emite com `producaoLiberada = true`** (definido no front após validar homologação).

## 16–19. Eventos SEFAZ
`NfeEventoService`: `cancelar` (`Nfe.cancelarNfe`), `cartaCorrecao` (`Nfe.cce`, só NF-e), `consultarPorChave` (`Nfe.consultaXml`). `NfeInutilizacaoService` + `/fiscal/nfe/inutilizacoes` (`Nfe.inutilizacao`). Persistem protocolo, cStat, XML do evento, sequência, chave, usuário, motivo. Rejeições exibem `cStat - xMotivo`. Reconciliação: `consultarStatus` ajusta o estado local ao da SEFAZ. Idempotência: antes de reemitir, consulta a chave anterior.

## 20. Reforma tributária
Lib `java-nfe 4.00.51` e `leiauteNFe_v4.00.xsd` do projeto **já trazem o grupo `IBSCBS` (opcional)**. Entregue: infraestrutura de armazenamento (`tributacao_snapshot` comporta os campos) e motor isolado para receber um calculador futuro. **Nenhuma alíquota de transição hardcoded.** O layout vigente não exige o grupo preenchido.

## 21. Fora de escopo (proposital)
Motor de Lucro Presumido/Real; SPED/EFD/DCTF; apuração mensal contábil; split payment / cashback ao consumidor; cálculo real de ICMS-ST (MVA), FCP e DIFAL (dependem de parâmetros da contabilidade — hoje recusam emissão com mensagem); estorno interno de documento fiscal.

## 22. Migrations
Flyway adotado: `V2__fiscal_reference_tables.sql` cria só `ncm` e `cfop` (`CREATE TABLE IF NOT EXISTS`, cross-DB). `baseline-on-migrate=true`. **Nenhuma migration destrói dados, XML, histórico ou notas emitidas.** Colunas novas em tabelas existentes (`produtos`, `nfe_configuracoes`, `documentos_fiscais_eventos`) + tabelas novas com FK (`documentos_fiscais_itens`, `nfe_inutilizacoes`) via `ddl-auto=update` (aditivo). Backfill idempotente por `ApplicationRunner` para série/número NFC-e e CRT.

## 23. Arquivos alterados/criados
**Backend novos:** `core/ncm/**`, `core/cfop/**`, `core/produto/enums/OrigemMercadoria.java`, `core/documentofiscal/tributacao/**` (9 classes), `core/documentofiscal/entity/DocumentoFiscalItemEntity.java`, `core/documentofiscal/nfe/service/{NfeNumeroService,NfeEventoService,NfeInutilizacaoService}.java`, `core/documentofiscal/nfe/entity/NfeInutilizacaoEntity.java`, `core/documentofiscal/nfe/{repository,dto,controller,config}/**` (inutilização + backfill), `resources/db/migration/V2__*.sql`.
**Backend alterados:** `pom.xml`, `application.yml`, `NfeEmissaoService.java` (motor/snapshot/NFC-e/produção), `DocumentoFiscalService.java` (idempotência), `DocumentoFiscalManutencaoService.java` (eventos reais), `NfeConfiguracao{Entity,Service,Controller,RequestDTO,ResponseDTO}.java`, `NfeConfiguracaoRepository.java` (lock), `DocumentoFiscalEntity.java` / `DocumentoFiscalEventoEntity.java` (campos), `ProdutoEntity.java` / `ProdutoRequestDTO`/`ProdutoResponseDTO`/`ProdutoServiceImpl` (campos fiscais).
**Frontend:** `config/app_version.dart` (1.32→1.37), `models/{produto,fiscal_configuracao}.dart`, `services/{fiscal_configuracao_service,documento_fiscal_service}.dart`, `pages/{produto_page,produto_detail_page,configuracoes_page,nfe_gestao_page}.dart`.

## 24. Testes executados (353 verdes, `mvnw clean test`)
`OrigemMercadoriaTest`, `NcmServiceTest`, `CfopServiceTest`, `CfopResolverServiceTest`, `ProdutoServiceImplCadastroFiscalTest`, `NfeNumeroServiceTest`, `MotorTributarioSimplesNacionalTest` (10 cenários), `TotalizadorFiscalTest`, `NfeImpostoXmlTest` (marshalling), `DocumentoFiscalCancelamentoTest` + suíte pré-existente. `flutter analyze`: sem novas ocorrências.

## 25. Testes SEFAZ realizados
**Nenhum.** Não há certificado A1 / CSC / acesso de rede à SEFAZ neste ambiente. Toda a integração de eventos usa a API `java-nfe` conforme documentada; a validação real depende da Fase H.

## 26. Pendências
1. **Homologação SEFAZ (Fase H):** emitir NF-e e NFC-e, consultar, cancelar, CC-e e inutilizar em homologação real; corrigir rejeições. Requer certificado A1 + CSC + UF (o usuário informou que tem — falta fornecer).
2. Validação do XML completo contra XSD **com assinatura** (parte da Fase H).
3. ICMS-ST real (MVA/base), FCP interno e DIFAL calculado: dependem de definição da contabilidade — hoje bloqueiam a emissão desses casos com mensagem clara.
4. Migração completa de `ddl-auto=update` para Flyway `validate` (fora do escopo desta entrega).
5. Estorno interno de documento fiscal (sem regra de negócio definida).

---

## DEPLOY — NÃO EXECUTADO (ver resposta ao usuário)
Motivos: (a) mudança fiscal significativa **sem validação em homologação real** (Etapas 39–40 do próprio prompt exigem isso antes de produção); (b) o roteiro do README expõe a senha SSH em texto — `AGENTS.md` proíbe registrar senha de deploy em log/arquivo/commit; (c) este ambiente não tem acesso SSH ao servidor.
Mitigação: a trava `producaoLiberada=false` garante que, mesmo publicado, **nenhuma NF-e/NFC-e é emitida em produção** até liberação explícita após homologação. Artefatos prontos: `BackEnd/target/erp-api-0.0.1-SNAPSHOT.jar` e `FrontEnd/build/web`.

---

### Status por etapa

| Etapa | Descrição | Status |
|---|---|---|
| 1 | Auditoria | ✅ |
| 2 | Regime = Simples Nacional | ✅ |
| 3 | Dados fiscais da empresa (CRT) | ✅ A3 |
| 4 | Cadastro fiscal do produto | ✅ A2 |
| 5 | NCM (tabela + validação) | ✅ A1 |
| 6 | CEST (opcional + formato) | ✅ A2 |
| 7 | Origem da mercadoria | ✅ A1+A2 |
| 8 | CFOP (tabela + resolver) | ✅ A1 (tabela+resolver) / 🔜 C (plugar no XML) |
| 9–16 | Motor tributário, snapshot, totais, builder XML | ⏳ Fase B/C |
| 17 | Produção | ⏳ Fase F |
| 18 | NFC-e | ⏳ Fase E |
| 19–25 | Cancelamento, CC-e, inutilização, consulta, idempotência, rejeições | ⏳ Fase D |
| 26–28 | DANFE/XML, Gestão Fiscal, filtros | ⏳ Fase G |
| 29 | Config fiscal por empresa | 🔜 A3 (parcial) |
| 30 | Número/série concorrência | 🔜 A3 |
| 31 | Reforma tributária (só infra) | ⏳ Fase B (armazenamento) |
| 33 | Validações no cadastro de produto | 🔜 A2 |
| 34 | Diagnóstico pré-emissão | ⏳ Fase F |
| 35–36 | Migrations seguras / documentos históricos | ✅ estratégia definida |
| 37–39 | Testes | ⏳ por fase + Fase H |
| 40–41 | Produção / segurança certificado | ⏳ Fase F |
