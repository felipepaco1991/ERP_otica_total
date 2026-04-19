# Validacao do Projeto ERP - 2026-04-08

## Escopo validado
- BackEnd: projeto Maven/Spring Boot em `BackEnd`
- FrontEnd: projeto Flutter em `FrontEnd`
- Ambiente local usado na validacao:
  - Java 17.0.12
  - Flutter 3.35.7
  - Dart 3.9.2

## Comandos executados
- BackEnd:
  - `.\mvnw.cmd test`
  - `.\mvnw.cmd "-Djava.version=17" test`
- FrontEnd:
  - `flutter analyze`
  - `flutter test`
  - `flutter build web`

## Resultado executivo
- FrontEnd: build web concluido com sucesso, com integracao real ao backend publicado no Render, mas ainda com divida tecnica relevante, ausencia de testes e alguns modulos placeholders/mock.
- BackEnd local: o codigo compila com `release 17`, mas esta descontinuado como alvo operacional desta analise. O backend oficial para desenvolvimento/validacao funcional e o servico publicado no Render.
- Documentacao: ha divergencia forte entre a documentacao e o codigo real, especialmente sobre arquitetura, rotas expostas e maturidade do backend.

## Backend oficial
- Backend oficial adotado para o projeto: `https://erp-api-tji7.onrender.com`
- Observacao importante:
  - a raiz `/` pode responder `404`
  - isso nao significa indisponibilidade
  - os endpoints reais usados pelo frontend estao sem prefixo `/api` ou `/api/v1`
  - exemplos confirmados:
    - `/produtos`
    - `/produtos/precos`
    - `/lojas`
    - `/fornecedores`
    - `/clientes`

## Achados principais

### Criticos
1. O backend local nao compila no modo padrao do projeto.
   - Evidencia: `BackEnd/pom.xml` define Spring Boot 4.0.0 e `java.version` 25.
   - Arquivo: `BackEnd/pom.xml`
   - Impacto: `.\mvnw.cmd test` falha com `release version 25 not supported` no ambiente atual.

2. O unico teste do backend local depende de um PostgreSQL externo e falha sem infraestrutura local.
   - Evidencia: `BackEnd/src/main/resources/application.yml` aponta para `jdbc:postgresql://localhost:5433/loja`.
   - Impacto: `contextLoads` falha por `Connection refused`, impedindo validacao automatica confiavel.

3. A documentacao descreve um sistema backend muito diferente do que o frontend realmente consome hoje no Render.
   - Evidencia: `FrontEnd/documentacao.md` fala em Clean Architecture, JWT, Flyway, MySQL, endpoints amplos e modulos inexistentes no backend atual.
   - Impacto: qualquer continuidade baseada nesse documento tende a produzir decisoes erradas.

### Altos
4. O codigo do backend local esta incompleto para servir o ERP descrito, mas isso nao bloqueia a validacao funcional imediata do sistema porque o frontend usa o Render.
- Estado do backend local: ha apenas 4 entidades JPA, 4 repositories, a classe principal e 1 teste de contexto.
- Estado do backend oficial em producao homologada pelo frontend: ha endpoints funcionais para produtos, lojas, fornecedores, clientes e relacionamentos aninhados.

5. O mapeamento JPA do backend tem inconsistencias de modelagem e nomenclatura.
   - `BackEnd/src/main/java/loja/erp_api/entity/Loja.java`
     - campo `emails` foi declarado como `List<Telefone>`
     - coluna `nome_fanstasia` tem typo
   - `BackEnd/src/main/java/loja/erp_api/entity/Endereco.java`
     - `@JoinColumn(name = "fk_endereco")`
   - `BackEnd/src/main/java/loja/erp_api/entity/Email.java`
     - `@JoinColumn(name = "fk_email")`
   - `BackEnd/src/main/java/loja/erp_api/entity/Telefone.java`
     - `@JoinColumn(name = "fk_telefone")`
   - Impacto: schema e relacionamento ficam pouco claros e mais sujeitos a erro de integracao.

6. O frontend nao possui suite de testes.
   - Evidencia: `flutter test` falha com `Test directory "test" not found`.
   - Impacto: nao ha cobertura automatizada para regressao de regra de negocio ou UI.

### Medios
7. O frontend tem 92 findings no `flutter analyze`.
   - Principais grupos:
     - `use_build_context_synchronously`
     - `control_flow_in_finally`
     - `avoid_print`
     - `unused_field`, `unused_element`, `unused_import`

8. Existem placeholders e modulos nao finalizados no frontend.
   - `FrontEnd/lib/pages/dashboard_page.dart`
     - `_carregarDados() async { ... }`
     - `TODO: carregar dados do dashboard`
     - campos `_carregandoTotais`, `_totalPagar`, `_totalReceber` sem uso
   - `FrontEnd/lib/pages/login_page.dart`
     - integracao de autenticacao comentada
   - Impacto: a navegacao existe, mas algumas telas nao entregam comportamento final.

9. Parte do frontend ainda opera em modo local/mock, mesmo com o Render funcional.
   - `FrontEnd/lib/services/tso_service.dart`
     - usa lista em memoria; nao consome API remota
   - `FrontEnd/lib/services/estoque_service.dart`
     - consulta saldo via `/produtos/{id}`, mas `ajustes` e `saidas` toleram `404` e simulam sucesso
   - `FrontEnd/lib/pages/login_page.dart`
     - bypass de autenticacao; entra direto no dashboard
   - Impacto: nem toda tela que "funciona" esta persistindo ou validando no backend oficial.

10. Ha volume alto de `print` em codigo de producao.
   - Exemplos:
     - `FrontEnd/lib/state/empresa_form_notifier.dart`
     - `FrontEnd/lib/services/base_entity_service.dart`
     - `FrontEnd/lib/pages/empresa_tab_page.dart`
     - `FrontEnd/lib/services/estoque_service.dart`
   - Impacto: ruido de log, vazamento de payloads e diagnostico improvisado.

11. Ha strings corrompidas/mojibake em partes do frontend, da documentacao e tambem em payloads vindos do backend oficial.
   - Exemplos visiveis em `FrontEnd/lib/pages/tso_page.dart`, `FrontEnd/lib/pages/tso_tab_page.dart`, `FrontEnd/lib/services/tso_service.dart` e `FrontEnd/documentacao.md`.
   - Impacto: UX ruim, risco de dados exibidos com encoding incorreto e manutencao mais dificil.

### Baixos / observacoes
12. `flutter build web` concluiu, mas trouxe alerta de WASM por dependencia `flutter_secure_storage_web`.
   - Impacto: nao bloqueia build web atual, mas bloqueia compatibilidade limpa com wasm no futuro.

13. O warning de fontes no build web sugere revisar assets e icon fonts.
   - Impacto: nao bloqueou o build, mas vale sanear o `pubspec.yaml` e os pacotes de icones.

## Linhas de referencia uteis
- `BackEnd/pom.xml:8`
- `BackEnd/pom.xml:30`
- `BackEnd/src/main/resources/application.yml:5`
- `BackEnd/src/main/java/loja/erp_api/entity/Loja.java:37`
- `BackEnd/src/main/java/loja/erp_api/entity/Loja.java:58`
- `BackEnd/src/main/java/loja/erp_api/entity/Endereco.java:30`
- `BackEnd/src/main/java/loja/erp_api/entity/Email.java:20`
- `BackEnd/src/main/java/loja/erp_api/entity/Telefone.java:20`
- `FrontEnd/lib/pages/dashboard_page.dart:29`
- `FrontEnd/lib/pages/dashboard_page.dart:42`
- `FrontEnd/lib/pages/dashboard_page.dart:83`
- `FrontEnd/lib/pages/login_page.dart:21`
- `FrontEnd/lib/pages/login_page.dart:52`
- `FrontEnd/lib/pages/controle_estoque_page.dart:347`
- `FrontEnd/lib/state/empresa_form_notifier.dart:92`
- `FrontEnd/lib/services/base_entity_service.dart:24`

## Diagnostico consolidado
- O frontend esta adiantado em termos de volume funcional e navegacao.
- O backend oficial em uso e o Render, nao o codigo Java local.
- O maior risco de continuidade e evoluir funcionalidades novas sem alinhar:
  - contrato real entre frontend e Render
  - o que ainda esta mockado no frontend
  - documentacao refletindo a topologia correta
  - saneamento minimo do frontend

## Ordem recomendada de continuidade
1. Assumir formalmente o Render como backend oficial no fluxo atual e documentar isso.

2. Mapear e congelar o contrato real de endpoints do Render usados pelo frontend.

3. Alinhar documentacao com o codigo real e com as rotas reais do Render.

4. Fechar as lacunas onde o frontend ainda esta mockado:
   - autenticacao
   - TSO
   - operacoes de estoque
   - dashboard

5. Reduzir divida tecnica do frontend:
   - corrigir lints mais perigosos
   - remover `print`
   - corrigir encoding
   - adicionar testes minimos

## Conclusao
- O projeto pode continuar com o Render como backend oficial.
- O foco correto agora nao e "fazer o backend local subir", e sim alinhar contrato, documentacao e comportamento do frontend ao backend real que ja esta em uso.
