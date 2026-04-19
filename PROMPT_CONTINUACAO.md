Voce esta continuando o desenvolvimento do sistema ERP localizado em `c:\Projetos\ERP`.

Contexto atual do workspace:
- Existem dois projetos separados:
  - `BackEnd`: Spring Boot/Maven
  - `FrontEnd`: Flutter
- O frontend principal continua apontando por padrao para o backend publicado no Render:
  - `https://erp-api-tji7.onrender.com`
- Porem, foi introduzido um modulo novo de `vendedores` que hoje depende do backend local:
  - endpoint local: `http://localhost:8080/vendedores`
  - frontend usa `VENDEDOR_API_BASE_URL`, com default local em `http://localhost:8080`
- Nao assuma que a documentacao antiga reflete o estado atual do codigo. Use o codigo-fonte como verdade principal.

Leitura inicial obrigatoria:
- `c:\Projetos\ERP\VALIDACAO_PROJETO_2026-04-08.md`
- `c:\Projetos\ERP\MAPA_RENDER_2026-04-08.md`

Estado validado nesta continuidade:
- Frontend:
  - a app roda via `flutter run -d chrome`
  - a tela de TSO recebeu:
    - correcao do botao `Novo TSO` com fallback local quando `/tso/proximo-numero` falha
    - lupa para selecionar `Cliente` por modal filtravel
    - lupa para selecionar `Vendedor` por modal filtravel
  - foi criado o cadastro de vendedores:
    - `lib/models/vendedor.dart`
    - `lib/services/vendedor_service.dart`
    - `lib/pages/vendedor_page.dart`
    - `lib/pages/vendedor_tab_page.dart`
  - foram adicionados:
    - rota `/vendedores`
    - item no menu lateral
    - atalho no dashboard
- Backend local:
  - foi criado CRUD de vendedores com:
    - `entity/Vendedor.java`
    - `repository/VendedorRepository.java`
    - `service/VendedorService.java`
    - `controller/VendedorController.java`
  - o backend local foi ajustado para subir com H2 por padrao, sem depender de PostgreSQL local
  - foi corrigido `TsoSequenciaRepository` para Spring Data JPA 4
  - foi adicionado `JacksonConfig` para expor `ObjectMapper`
  - endpoint validado:
    - `GET http://localhost:8080/vendedores`
    - `POST http://localhost:8080/vendedores`

Observacoes importantes:
- `Vendedor` e `Usuario` sao conceitos diferentes.
- O cadastro de vendedores nao reutiliza o modulo de usuarios.
- O backend local ainda nao e o backend principal do ERP inteiro; neste momento ele foi usado para sustentar o cadastro novo de vendedores.
- Isso significa que o frontend hoje esta em modo misto:
  - maior parte do sistema consome Render
  - vendedores consome backend local

Como reabrir a sessao em outra janela:
1. Abrir backend local em PowerShell:
   - `cd c:\Projetos\ERP\BackEnd`
   - `.\mvnw.cmd spring-boot:run`
2. Abrir frontend em PowerShell:
   - `cd c:\Projetos\ERP\FrontEnd`
   - `flutter run -d chrome`
3. Se a janela do Flutter ja estiver aberta:
   - usar `r` para hot reload
   - usar `R` para hot restart

Portas esperadas:
- backend local vendedores: `http://localhost:8080`
- frontend flutter web/chrome: porta dinamica do `flutter run`

Arquivos-chave desta fase:
- `c:\Projetos\ERP\BackEnd\src\main\java\loja\erp_api\entity\Vendedor.java`
- `c:\Projetos\ERP\BackEnd\src\main\java\loja\erp_api\controller\VendedorController.java`
- `c:\Projetos\ERP\BackEnd\src\main\resources\application.yml`
- `c:\Projetos\ERP\BackEnd\src\main\java\loja\erp_api\repository\TsoSequenciaRepository.java`
- `c:\Projetos\ERP\BackEnd\src\main\java\loja\erp_api\config\JacksonConfig.java`
- `c:\Projetos\ERP\FrontEnd\lib\models\vendedor.dart`
- `c:\Projetos\ERP\FrontEnd\lib\services\vendedor_service.dart`
- `c:\Projetos\ERP\FrontEnd\lib\pages\vendedor_page.dart`
- `c:\Projetos\ERP\FrontEnd\lib\pages\vendedor_tab_page.dart`
- `c:\Projetos\ERP\FrontEnd\lib\pages\tso_page.dart`
- `c:\Projetos\ERP\FrontEnd\lib\main.dart`
- `c:\Projetos\ERP\FrontEnd\lib\widgets\app_drawer.dart`
- `c:\Projetos\ERP\FrontEnd\lib\pages\dashboard_page.dart`

Prioridade recomendada da proxima sessao:
1. Decidir se `vendedores` permanece no backend local ou se sera migrado para o backend oficial.
2. Se permanecer local, consolidar estrategia de ambiente misto e documentar isso.
3. Se nao permanecer local, migrar o CRUD de vendedores para o backend oficial/Render.
4. Continuar saneando o TSO:
   - remover mojibake restante
   - revisar contratos
   - revisar integracoes auxiliares

Entregavel esperado da proxima sessao:
- manter backend local e frontend abrindo em janelas externas
- continuar evolucao do modulo TSO com o cadastro de vendedores funcional
- reduzir dependencias improvisadas entre backend local e Render
