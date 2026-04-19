# Mapa do Backend Oficial no Render - 2026-04-08

## Base oficial
- URL base: `https://erp-api-tji7.onrender.com`
- Observacao:
  - a raiz `/` pode responder `404`
  - isso nao invalida a API
  - o frontend usa rotas sem prefixo `/api`

## Endpoints confirmados com resposta `200`

| Path | Count | Observacao |
|---|---:|---|
| `/produtos` | 7 | Lista de produtos funcional |
| `/produtos/precos` | 7 | Lista de precos funcional |
| `/lojas` | 11 | Lista de empresas/lojas funcional |
| `/lojas/emails` | 5 | Relacionamento aninhado funcional |
| `/lojas/telefones` | 5 | Relacionamento aninhado funcional |
| `/lojas/enderecos` | 10 | Relacionamento aninhado funcional |
| `/fornecedores` | 5 | Lista funcional |
| `/fornecedores/emails` | 2 | Relacionamento aninhado funcional |
| `/fornecedores/telefones` | 3 | Relacionamento aninhado funcional |
| `/fornecedores/enderecos` | 4 | Relacionamento aninhado funcional |
| `/clientes` | 1 | Lista funcional |
| `/clientes/emails` | 0 | Endpoint existe, sem dados no snapshot |
| `/clientes/telefones` | 0 | Endpoint existe, sem dados no snapshot |
| `/clientes/enderecos` | 0 | Endpoint existe, sem dados no snapshot |

## Exemplos de payload observados

### `/produtos`
```json
{
  "id": 4,
  "fornecedorId": 1,
  "produtoPrecoId": 1,
  "nomeProduto": "Oculos 2",
  "nomeNota": "Oculos 2",
  "codigoBarras": "7890000000001",
  "referencia": "St123",
  "ncm": "22021000",
  "unidadeMedida": "Unidade",
  "icms": "Tributada pelo Simples Nacional sem permissao de credito - nÃ£o mapeado",
  "pis": "Outras Operacoes de Saida",
  "ipi": "Outras Operacoes",
  "cofins": "Outras Operacoes de Saida",
  "estoqueAtual": 25.00,
  "ativo": true
}
```

### `/produtos/precos`
```json
{
  "id": 1,
  "produtoIds": [4],
  "precoCusto": 2.00,
  "precoVenda": 2.00,
  "vigenciaInicia": "2026-02-01"
}
```

### `/lojas`
```json
{
  "id": 4,
  "cnpj": "55.555.555/5555-54",
  "cnae": "005555555",
  "ie": "555552",
  "razaoSocial": "jean",
  "nomeFantasia": "aa",
  "codIbge": "5555555",
  "regime": "Simples Nacional",
  "usuarioIds": [21, 22, 23, 24],
  "emailIds": [],
  "telefoneIds": [],
  "enderecoIds": [1],
  "fornecedorIds": [4, 5, 7]
}
```

### `/fornecedores`
```json
{
  "id": 1,
  "razaoSocial": "string",
  "nomeFantasia": "string",
  "emailIds": [],
  "telefoneIds": [],
  "enderecoIds": [],
  "lojaIds": [7],
  "produtoIds": [4, 5, 6]
}
```

### `/clientes`
```json
{
  "id": 21,
  "cpfCnpj": null,
  "rg": "",
  "ie": null,
  "nomeCompleto": "jean",
  "emailIds": [],
  "telefoneIds": [],
  "enderecoIds": []
}
```

## Mapa entre frontend e Render

### Modulos do frontend que usam Render de verdade
- Produtos
  - service: `FrontEnd/lib/services/produto_service.dart`
  - base path: `/produtos`
- Precos de produto
  - service: `FrontEnd/lib/services/produto_preco_service.dart`
  - base path: `/produtos/precos`
- Empresas/Lojas
  - service: `FrontEnd/lib/services/empresa_service.dart`
  - base path: `/lojas`
- Fornecedores
  - service: `FrontEnd/lib/services/fornecedor_service.dart`
  - base path: `/fornecedores`
- Clientes
  - service: `FrontEnd/lib/services/cliente_service.dart`
  - base path: `/clientes`
- Relacionamentos aninhados
  - `/lojas/emails`
  - `/lojas/telefones`
  - `/lojas/enderecos`
  - `/fornecedores/emails`
  - `/fornecedores/telefones`
  - `/fornecedores/enderecos`
  - `/clientes/emails`
  - `/clientes/telefones`
  - `/clientes/enderecos`

### Modulos que ainda nao usam Render de forma real
- Login
  - a tela navega direto sem autenticar
- TSO
  - `FrontEnd/lib/services/tso_service.dart`
  - dados em memoria
- Estoque
  - `FrontEnd/lib/services/estoque_service.dart`
  - saldo consulta produto real
  - `POST /estoque/ajustes` e `POST /estoque/saidas` toleram `404` e simulam sucesso
- Dashboard
  - ainda tem placeholder/TODO

## Conclusao operacional
- O backend oficial para desenvolvimento funcional do sistema e o Render.
- O frontend ja consome o Render em varios modulos principais.
- O principal trabalho agora e eliminar mocks e alinhar a UX com o contrato real dessa API.
