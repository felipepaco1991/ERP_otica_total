# TSO — padronização estrutural da altura do cabeçalho (app 1.49)

Status: **implementado e validado no front (app 1.49), build web OK, pendente
de deploy em homologação.** Frontend-only. Sem backend, sem migration.
Continuação de `tso-redesign-completo-progress.md` (1.48).

## Problema

No cabeçalho do TSO (`Nº TSO | Cliente | Vendedor | Referência | Data emissão`)
os cinco controles renderizavam com **alturas diferentes** (de ~40 px a ~56 px)
e não ficavam alinhados topo/base. Correções "campo a campo" não resolvem —
precisava de base compartilhada.

### Causa raiz (por que ficavam diferentes)

Cada campo era um **widget diferente com `InputDecoration` própria**:

| Campo | Widget | Por que destoava |
|---|---|---|
| Nº TSO | `TextFormField` + `_denseDecoration` (v:10) | referência (~40 px), mas **borda do estado `disabled` caía no default do Material (raio 4)** porque o `inputDecorationTheme` não define `disabledBorder` |
| Cliente | **`ClienteLookupField`** (widget próprio) | `InputDecoration` sem `isDense`, **sem `contentPadding`** (default ~v:16) e `suffixIcon` = `SizedBox`+`Row` de `IconButton` (48×48) → caixa ~56 px |
| Vendedor | `TextFormField` + `_denseDecoration` | `suffixIcon: IconButton` **sem `suffixIconConstraints`** → o botão de 48×48 esticava a caixa para ~48 px |
| Referência | `TextFormField` + `_denseDecoration` + `counterText:''` | ~igual ao Nº TSO |
| Data emissão | `InkWell` > **`InputDecorator`** (não é TextField) + `helperText` condicional | métricas de `Text` ≠ `EditableText`; `helperText` "Data do caixa ativo" dentro da decoração; label flutuante sempre visível (`isEmpty:false`) enquanto os outros tinham label grande centralizado quando vazios → estratégia de label divergente |

Resumo: **4 configurações de widget distintas + `InputDecoration` não
centralizada + `suffixIcon` sem constraints + `InputDecorator` para a Data +
estratégias de label diferentes + `disabledBorder`/`errorBorder` faltando no
tema.**

## Solução (estrutural, base compartilhada)

### `lib/theme/app_theme.dart`
Adicionados `disabledBorder`, `errorBorder`, `focusedErrorBorder` ao
`inputDecorationTheme` — **todos com raio 12** (antes campos desabilitados /
em erro caíam no `OutlineInputBorder` default de raio 4, em toda a aplicação).
Melhoria global de consistência; suíte inteira segue verde.

### `lib/pages/tso_page.dart`

- **Constantes** (topo do arquivo): `_tsoHeaderFieldHeight = 40`,
  `_tsoActionButtonHeight = 40`, `_tsoHeaderFieldRadius = 12`.
- **`_tsoHeaderDecoration({suffixIcon})`** — decoração ÚNICA dos 5 campos:
  `isDense`, `contentPadding: h12 / v0`, **sem `labelText`** +
  `floatingLabelBehavior.never`, as 4 bordas com raio 12,
  `errorStyle` colapsado (altura/fonte 0 — a borda fica vermelha, a
  mensagem some de dentro da caixa), `counterText: ''`,
  `suffixIconConstraints` fixo em 40×40.
- **`_TsoHeaderField(label, child, [helperText])`** — estrutura ÚNICA:
  `Column(start, min)` → label externo (`labelMedium`) → gap 4 →
  `SizedBox(height: 40, key: tsoCabecalhoInputKey(label), child: input)` →
  helper externo opcional. Label + gap têm a mesma altura em todos → num
  `Row(crossAxisAlignment: start)` as caixas de input coincidem topo/base.
  O helper (só a Data usa: "Data do caixa ativo") fica **abaixo** e não
  desloca o input nem os vizinhos.
- **`_tsoHeaderIconeSuffix`** — `IconButton` compacto (`padding` zero,
  `iconSize` 18, `constraints` 40, `visualDensity.compact`) para lupa/limpar
  não esticarem a caixa.
- **Cliente** deixou de usar `ClienteLookupField`: agora é um `TextFormField`
  `readOnly` inline (`onTap` → `_abrirBuscaCliente` → `showClienteSearchDialog`)
  com a mesma decoração; suffix = lupa (+ "limpar" quando preenchido).
  `ClienteLookupField` continua existindo para as outras 6 telas.
- **Data emissão** continua `InputDecorator` (sem novo controller), mas dentro
  do mesmo `SizedBox(40)` + mesma decoração + `textAlignVertical.center` →
  geometria idêntica aos TextFields; label externo como os demais; o texto
  auxiliar virou helper externo.
- **Barra de ações** (`_buildAcoesBar`): todos os 9 botões usam
  `_tsoAcaoButtonStyle` (padding/tap-target) e são embrulhados por
  `_tsoAcaoBotao` = `SizedBox(height: 40)` → altura idêntica entre si,
  inclusive no estado spinner.
- **`_salvar`**: quando `validate()` falha, além do foco na Referência agora
  mostra um `SnackBar` ("Preencha os campos obrigatórios destacados em
  vermelho") — compensa o texto de erro inline que foi retirado de dentro da
  caixa. A borda vermelha por campo continua.
- `lib/config/app_version.dart`: **1.48 → 1.49**.

### Larguras (inalteradas — item 13)
Flex semântico no desktop: Nº 13 / Cliente 34 / Vendedor 22 / Referência 20 /
Data 16. `Wrap` abaixo de 900 px. Só a largura muda; a altura é sempre 40.

## Testes

- **Novo** `test/pages/tso_page_cabecalho_altura_test.dart` (6 casos):
  mede `getRect` da caixa de cada um dos 5 campos e exige
  `height == 40 ± 0.01` **e** topo/base coincidentes, em: TSO novo
  (desabilitado), TSO carregado somente-leitura, TSO em edição (lupa +
  "limpar" ativos), larguras 1920/1600/1440/1366, tela estreita (Wrap, 40 px
  cada) e estado de erro de validação (não estoura o `SizedBox`).
- Suíte completa: **116 verdes** (110 + 6).
- `flutter analyze`: `tso_page.dart` e o teste **sem avisos**; resto do projeto
  só com avisos pré-existentes (`controle_caixa_diario`, `entrada_mercadoria`).
- `flutter build web --release`: OK, `1.49` no `main.dart.js`.
- `dart format` global **não** rodado (projeto no estilo antigo do formatter).

## Verificação visual (real)

Pendente: abrir o TSO em homologação após o deploy (login executivo + caixa
aberto) e conferir que as bordas superior/inferior de Nº TSO, Cliente,
Vendedor, Referência e Data coincidem, em TSO novo, carregado, em edição e com
campos vazios/preenchidos.

## Revisão do restante do TSO (item 24)

LM/Aro/Ponte (`_buildComplementoField`), os 6 campos de grau (`_CampoMedida`) e
os 5 campos de Custos já compartilham, **cada grupo**, um único componente e
uma única `InputDecoration` → equivalentes já consistentes entre si. Nada
alterado ali (a reorganização de 1.47/1.48 permanece).

## Deploy

Homologação, conforme `README.md` + `deploy-procedure-hml`. **Sem migration,
sem backend.** Só frontend: `flutter build web` → `/opt/erp/frontend/html/`.
Validar `1.49` no `main.dart.js` e abrir um TSO.
