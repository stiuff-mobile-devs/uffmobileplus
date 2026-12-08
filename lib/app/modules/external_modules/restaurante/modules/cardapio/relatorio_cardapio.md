# Relatório: módulo Cardápio (`restaurante/modules/cardapio`)

**Local:** `lib/app/modules/external_modules/restaurante/modules/cardapio/` (este arquivo fica na pasta do módulo)
**Rotas:** `Routes.BANDEJAPP` (`/cardapio`, lista de RUs) e `Routes.CARDAPIO_RU` (cardápio de um RU, argumento `Campus`), ambas com `CardapioBindings`. A Home usa só `CardapioServiceBindings`.
**Firebase:** app nomeado `cardapio` (projeto `cardapioru-ddc0d`). Coleção `meals` e documentos `cardapio/refeicoes` e `cardapio/sugestoes`; Remote Config `ru_situacao`; Cloud Functions em `firebase/cardapio/`.
**Versão do módulo:** `CardapioVersion.current` (`utils/cardapio_version.dart`), hoje **1.0.0**.
**Testes:** `test/cardapio/`.

> As seções 1 a 5 são o **diagnóstico de antes** da refatoração e as decisões tomadas. O estado atual está na seção 9 e as pendências, na seção 10.

---

## 1. O que ele faz

**Aluno**
1. `RestaurantsPage`: lista os 5 RUs (Gragoatá, Praia Vermelha, Reitoria, Veterinária, HUAP), com o RU padrão (`SharedPreferences` `default_restaurant`) no topo. Na primeira vez, obriga a escolher o padrão.
2. `MenuPage`: banner do RU, aberto/fechado, horários e lista de cartões das refeições de hoje e futuras.
3. `DetailsPage`: gera uma imagem PNG num canvas a partir de `assets/restaurant/menu_template.png` (papel amassado), com zoom e compartilhar.

**Nutricionista (admin)**
- `CardapioGoogleGroupsController` baixa a lista de membros do grupo Google `administradores-cardapio.proaes@id.uff.br` (`GoogleService.getGroupEntities`, com o token do app `uffmobileplus`) e procura o e-mail do usuário.
- Se for membro: botão "+" (novo cardápio), toque longo para selecionar cartões, editar, excluir e arrastar para o lado para excluir.
- O formulário (`MealFormPage`/`MealFormWidget`) publica uma refeição para vários RUs × turnos × datas.

**Camadas**
`MealResource` (Firestore) → `RestaurantProvider` → `RestaurantRepository` → controllers (`RestaurantsController`, `MenuController`, `MenuListController`, `MealFormController`, `DetailsController`, `CardapioGoogleGroupsController`). Não há Service. `RestaurantAPI` e `UserMealResource` ainda chamam o backend antigo `app.uff.br/bandejapp`.

**Dados no Firestore**
- Coleção `meals`, **1 documento por refeição** (RU + data/turno): `date` (string), `campus` (sigla), `main`, `main_ingr`, `garnish`, `garnish_ingr`, `side`, `side_ingr`, `salad1`, `salad2`, `dessert`, `observ`, `open`, `created_at`, `created_by`, `updated_by`.
- **Excluir** grava `open = 0`: o documento nunca sai.
- **Editar** grava `open = 0` no antigo e cria um novo.
- `created_by` (e-mail do login Google) sobe na criação; `updated_by` sobe na edição/exclusão. Porém `MealModel.toJson()` grava `created_at = DateTime.now()` também no update, então a data de criação se perde.
- A coleção é, na prática, o histórico completo dos cardápios.

---

## 2. Por que gasta tantas leituras

Cada documento lido conta 1 leitura. A cota grátis do Firestore é de 50 mil leituras e 20 mil escritas por dia.

1. **A Home lê o cardápio em toda abertura.** A rota `HOME` registra `CardapioBindings` (`app_pages.dart`) e `HomePageController.onInit` chama `_loadCampusMeals()` → `getMealsByCampus(sigla)`.
2. **A consulta não tem filtro.** `_getMealsByCampusOnFirestore` faz `where('campus', isEqualTo: x).get()`: lê **todo o histórico do RU**, inclusive as refeições excluídas e as versões antigas das editadas. O custo por abertura cresce todo dia. O filtro de "hoje e futuro" só acontece depois, no aparelho.
3. **Sem cache.** A `MenuPage` relê tudo no `initState` e no botão atualizar.
4. **Repetições.** `fetchWithRetries` tenta até 5 vezes quando o resultado é `null` (erro).
5. **Chamada inútil.** `fetchAcceptedMeals()` chama `bandejapp/user_meals/self` e, antes, `getAccessToken()` do IdUFF (renova token + `userinfo`), a cada abertura, para a confirmação de presença, que está comentada.
6. **Admin verificado na Home de todos.** `RestaurantsController` cria `CardapioGoogleGroupsController`, que faz `getIdToken(true)` e baixa a lista inteira do grupo a cada abertura da Home.

Ordem de grandeza: com cerca de 2 refeições por dia por RU, o Gragoatá passa de 500 documentos por ano. 5 mil aberturas de Home por dia × 500 documentos = 2,5 milhões de leituras por dia.

---

## 3. Problemas encontrados

### Compartilhar
- `createMealMenuVisualizer` salva `SharedMenu_<data>_${meal.id}.png`, mas `shareImage` procura `SharedMenu_<data>_${(meal.id as int) + 918323}.png`. O `id` é String (ID do Firestore): `as int` lança `TypeError` e o botão não faz nada. Mesmo sem o cast, o caminho seria outro.
- Usa `Share.shareXFiles` (API antiga do `share_plus` 12) e não passa `sharePositionOrigin` (obrigatório no iPad).

### Arte do cardápio (canvas)
- Posições Y fixas (`_TextFieldData(..., 147.5 * scale)`): texto que quebra linha **sobrepõe** o campo seguinte.
- O ajuste de `-20` só considera ingrediente vazio; `observ` tem posição fixa e pode cobrir a sobremesa.
- Textos fixos em português ("CARDÁPIO do:", "PRATO PRINCIPAL:" etc.), sem `.tr`.
- Turno deduzido por `hour == 12 || (hour == 11 && minute == 15)`.

### Textos quebrados nas telas
- `menu_widget.dart`:
  - cartão com tamanho fixo (`width: 400`, `height: 300`) e cabeçalho com `padding left: 100`, que estouram em telas estreitas;
  - `TextStyle(height: -0.05)`;
  - `getShortField(..., maxLength: 8)` corta a salada 2 e a sobremesa em 8 letras;
  - "Almoço"/"Jantar" fixos, sem tradução.
- `restaurants_page.dart`: `OverflowBox` + `SizedBox(width: 350)` com fonte Jockey One 24; o botão "Ver refeições" tem `onPressed: null` (parece desabilitado).

### Formulário
- `CustomFormField` é `StatelessWidget` e **regrava o texto no construtor**. Ao editar, qualquer `setState` (ex.: marcar "detalhar campos") **apaga o que foi digitado** e volta ao valor original.
- A edição marca a refeição antiga como excluída **antes** de criar a nova: se a criação falhar, a refeição some.
- Turno comparado por texto em português (`shift == 'Almoço'`).
- Até 5 tentativas de gravação por refeição; o aviso de cada RU só mostra o resultado da última.
- `chosenDates.value = <DateTime?>[...].obs` (Rx dentro de Rx).

### Segurança
- As regras do Firestore não exigiam que quem escreve fosse nutricionista: o admin era só uma checagem de tela. As regras novas estão em `firebase/cardapio/firestore.rules` e ainda serão publicadas (ver `firebase/cardapio/README.md`).
- Cada aparelho baixa a lista inteira de e-mails do grupo, e `GoogleService.getGroupEntities` faz `debugPrint(response.body)`, que também sai em release.

### Outros
- `Get.put` fora de bindings (`RestaurantsController`, `MenuWidget`, `MealFormWidget`).
- Código morto: confirmação de presença, estatísticas, analytics, `LegacyMeal`.
- `withOpacity` em vários arquivos.

---

## 4. Arquitetura frente ao resto do app

- Cadeia Provider → Repository → Controller **sem Service**, com restos do backend antigo (`RestaurantAPI`, `UserMealResource`).
- DI fora do padrão (já listada no CLAUDE.md): `Get.put` na binding e dentro de controllers e widgets.
- Dependência circular com a Home: `restaurants_page.dart` importa `HomePageController`; a Home importa controllers e modelos do cardápio e registra a binding inteira.
- Visual próprio: cores no controller (`evenDarkerBlue`, `mediumDarkBlue`) em vez de `AppColors`, fontes Jockey One/Jost e barra inferior em polígono (`CustomPolygon`), que só existem aqui.
- Ajuda: URL do citsmart repetida com `IconButton` próprio em `menu_page` e `meal_form_page`, em vez de `AppBars.helpAction` + `restaurante/utils/restaurante_help.dart`.
- Já seguem o padrão: `AppBars` e `AppPopups`, `CrashReporter` nos `catch`.

---

## 5. Decisões para a refatoração

| Tema | Decisão |
|---|---|
| Novo formato | Coleção `cardapio`, documento `refeicoes`: `{ atualizadoEm, refeicoes: { gr: { "2026-12-08_almoco": {...} }, pv: {...}, ... } }`, só com hoje e o futuro (as passadas são removidas a cada publicação). Documento `sugestoes` ao lado, lido só por admins. |
| Transição | Escrita dupla: cada publicação grava em `cardapio/refeicoes` e em `meals`. A `meals` continua como histórico e auditoria, e as versões antigas do app seguem funcionando. Depois, forçar atualização (`UpdateVersionService`). |
| Busca automática | Duas janelas por dia: **Almoço 00h00–14h59** e **Jantar 15h00–23h59**. Na 1ª abertura de cada janela, 1 leitura. Se o RU favorito ainda não tiver a refeição do turno, tenta de novo nas próximas aberturas, no máximo a cada 30 min. O resto vem do Hive. |
| Atualizar | Sempre lê, com trava visual de 1 minuto (o ícone fica apagado e um anel vai enchendo). |
| Métrica | `firebase_analytics` com o evento `cardapio_atualizar`. O Crashlytics não conta eventos. |
| Histórico do aluno | No Hive, 7 dias, só local. |
| Sugestões | `cardapio/sugestoes` + cache no Hive, gravadas no mesmo `batch` da publicação. |
| Formulário | Autocompletar pratos (preenche os ingredientes), copiar de um dia anterior, prévia antes de publicar, rascunho automático. |
| Visual | Estilo dos cards da Home; a cor do RU fica só como detalhe. Arte: mantém o papel, corrige o layout e o compartilhar. |
| Admin | Custom claims (como o Harpia, `HarpiaClaimsService`), com o grupo Google como única lista. Cache de 90 dias no app para mostrar os botões; sincroniza de novo ao abrir o formulário. |

### Custom claims
O Firebase Auth emite para cada usuário um token assinado. As regras do Firestore leem esse token (`request.auth.token`). Um *custom claim* é um campo extra nele, como `cardapio_admin: true`, que **só um servidor** com o Admin SDK pode gravar.

1. A nutricionista entra com o Google (o app já faz login nos apps Firebase `uffmobileplus` e `cardapio`).
2. O app chama a Cloud Function `syncCardapioClaims` (projeto `cardapioru`, plano Blaze) com o token do `uffmobileplus`.
3. A função valida esse token, confere se o e-mail é o de quem chamou, consulta a API de grupos da UFF e grava `cardapio_admin` com `setCustomUserClaims`.
4. O app renova o token e passa a ter o claim.
5. As regras liberam a escrita só para `request.auth.token.cardapio_admin == true`.

As regras só serão publicadas **depois** que a versão do app com a sincronização estiver nas lojas: versões antigas gravam sem o claim e seriam bloqueadas.

---

## 6. Plano

Uma fase por vez, cada uma em commit próprio; regra de negócio separada do visual. A catraca não é tocada.

| Fase | Conteúdo | Situação |
|---|---|---|
| 0 | Este relatório e a seção no CLAUDE.md | feito |
| A | Documento único, escrita dupla, cache por turno no Hive, Home sem binding inteira, fim do `bandejapp`, Atualizar com trava, Analytics, histórico de 7 dias | feito |
| B | Custom claims: `firebase/cardapio/` (regras + função), `CardapioClaimsService`, cache de 90 dias | feito no código; deploy da função com o usuário |
| C | Formulário e sugestões | feito |
| D | Visual, arte e compartilhar | feito |
| Depois de D | Tela inicial nova, troca de RU, "?", situação aberto/fechado pelas nutricionistas | feito (seção 9) |
| Implantação | Deploy das funções, lançar a versão, publicar as regras, desligar a transição | pendente (seção 10) |

---

## 7. O que mudou

### Fase A: leituras
- **`CardapioService`** (`services/cardapio_service.dart`, `GetxService`): fonte única do cardápio para a Home e o módulo. Cache no Hive (`cardapio_cache`), regra das janelas, trava do Atualizar, histórico local e gravações.
- **Regra das janelas** em `utils/cardapio_janela.dart` (funções puras, testadas em `test/cardapio/`).
- **Leitura**: `MealResource.buscar()` lê `cardapio/refeicoes` sempre do servidor (`Source.server`). Enquanto o documento não existir, lê de `meals` só as refeições de hoje em diante (`where('date' >= hoje)`), e não mais o histórico inteiro do RU.
- **Gravação**: `MealResource.gravar()` faz tudo num `WriteBatch` só:
  - documento novo em `meals` + entrada em `cardapio/refeicoes` (escrita dupla);
  - excluir = `open = 0` em `meals` + remoção da entrada;
  - editar = fecha a antiga e cria a nova na mesma gravação (não some mais se falhar);
  - apaga do documento os dias passados;
  - na primeira gravação, copia para o documento novo as refeições futuras que vieram de `meals`.
  - `created_at` não é mais sobrescrito; `updated_at` novo em `meals` ao fechar.
- **Home**: registra só `CardapioServiceBindings` (sem controllers de tela nem verificação de admin) e mostra o card do cache na hora. O card abre a rota nova `Routes.CARDAPIO_RU` (argumento: `Campus`), que tem a `CardapioBindings` completa.
- **Removidos**: `RestaurantProvider`, `RestaurantAPI`, `UserMealResource`, `UserMealModel` (backend `bandejapp`), `fetchWithRetries`, `LegacyMeal`. A lista de RUs foi para `Campus.todos`.
- **Atualizar**: `CardapioRefreshButton`, com anel de 1 minuto; evento `cardapio_atualizar` (parâmetro `ru`) no Firebase Analytics (`AppAnalytics`, `lib/app/data/services/app_analytics.dart`). Abrir o cardápio registra `cardapio_abrir`.
- **Histórico**: `CardapioHistoricoPage` (ícone de relógio na tela do RU), com as refeições dos últimos 7 dias que o aparelho já recebeu. Vem só do Hive.

**Atenção na transição:** as nutricionistas precisam publicar pela versão nova. Se uma delas usar uma versão antiga depois que o documento novo existir, a refeição dela só vai para `meals` e não aparece para quem está na versão nova.

### Fase B: nutricionistas por custom claims
- **Servidor** (`firebase/cardapio/`, com passo a passo no `README.md`):
  - `functions/index.js`: Cloud Function `syncCardapioClaims`. Valida o token do `uffmobileplus`, confere o e-mail, consulta o grupo e grava `cardapio_admin`. Se a API de grupos falhar, o claim não muda.
  - `firestore.rules`: leitura pública de `meals` e `cardapio/refeicoes`; escrita só com `cardapio_admin == true`; `cardapio/sugestoes` só para nutricionistas; `meals` não pode ser apagada; o resto fica bloqueado.
  - A configuração da função (host e caminho da API de grupos) fica em `functions/.env`, fora do git (modelo em `.env.example`).
- **App**:
  - `CardapioClaimsService` decide "é nutricionista?" pelo claim. Guarda no Hive só sim/não + e-mail + data, por 90 dias (`utils/cardapio_admin_cache.dart`). Entrar de novo com o Google força nova verificação.
  - Sem login Google, não chama nada (a maioria dos usuários).
  - Ao abrir o formulário de publicar, a verificação é sempre refeita no servidor; quem saiu do grupo é barrado ali.
  - O app não baixa mais a lista de e-mails do grupo, e `GoogleService.getGroupEntities` não imprime mais o corpo da resposta.

**Ordem de implantação:**
1. Deploy da função (antes de lançar a versão do app).
2. Lançar a versão do app.
3. Com as nutricionistas atualizadas, publicar as regras.

### Fase C: formulário e sugestões
- **Sugestões** (`data/models/sugestoes_cardapio.dart`, documento `cardapio/sugestoes`):
  - pratos já usados por campo (as duas saladas compartilham a lista) e os últimos ingredientes de cada prato;
  - lidas só pelas nutricionistas, no máximo a cada 12 h (cache no Hive);
  - a cada publicação, entram no mesmo lote de gravação (`arrayUnion`, 1 escrita a mais).
  - **Na primeira vez**, se o documento não existe, ele é montado a partir das **1.000 refeições mais recentes** da `meals` (ordem por `date`): no máximo 1.000 leituras, uma vez só (`MealResource.limiteMontagemSugestoes`).
- **Formulário** (`meal_form_widget.dart`, `cardapio_campo_prato.dart`, `cardapio_previa.dart`):
  - autocompletar sem diferenciar acento e maiúscula; escolher um prato sugerido preenche os ingredientes;
  - ingredientes sempre visíveis e opcionais (saiu o "detalhar campos");
  - "Copiar de uma refeição": publicadas e histórico do aparelho, de todos os RUs, sem ler o servidor;
  - rascunho salvo sozinho no Hive (só em refeição nova), recuperado ao voltar e apagado ao publicar; botão de vassoura para limpar;
  - turnos, RUs e datas em chips; o turno é um enum e o RU é a sigla (não mais o texto "Almoço");
  - combinações que o RU não serve (jantar na Reitoria, na Veterinária e no HUAP) são puladas;
  - revisão antes de gravar, com o cardápio e a lista de RU · dia · turno;
  - a tela só fecha quando a gravação deu certo (antes fechava sempre).
  - Corrigido: editar e mexer em qualquer opção apagava o que tinha sido digitado.
- Removidos `custom_form_field.dart` e `custom_multi_select_dropdown.dart`.

### Fase D: visual, arte e compartilhar
- **Telas no molde dos cards da Home** (`ui/widgets/cardapio_ui.dart`, sem importar a dashboard):
  - **Lista de RUs** (depois substituída pela tela da seção 9): card com foto, endereço, situação e estrela do favorito. O favorito fica no topo e é trocado pelo botão de estrela. Sumiram o carregando falso de 1 s e a barra de polígono. As nutricionistas ganham o botão "Nova refeição".
  - **RU:** cabeçalho com foto, situação e horários sempre visíveis; refeições agrupadas por dia ("Hoje", "Amanhã"…); pratos e ingredientes com o texto inteiro (sem cortes nem posições fixas).
  - **Nutricionistas, na tela do RU:** toque longo seleciona e aparece uma barra com editar e excluir. Deslizar para a esquerda exclui, com confirmação (substitui o arrastar manual).
  - **Detalhes:** arte com zoom de pinça e botão Compartilhar.
  - Ajuda por `AppBars.helpAction(RestauranteHelp.cardapio)` (depois trocada pelo "?" da seção 9).
  - Saíram as fontes Jockey One e as cores próprias.
- **Arte** (`DetailsController`):
  - o papel foi mantido;
  - o cabeçalho segue o desenho do modelo, e o nome do RU e a data diminuem para caber;
  - o corpo é empilhado medindo a altura de cada texto, e a letra diminui se não couber;
  - textos traduzidos e turno pelo horário;
  - o filtro de cor roda em `compute`, sem travar a tela.
- **Compartilhar:**
  - o nome do arquivo era diferente na hora de gerar e na hora de compartilhar, e `meal.id as int` lançava erro: corrigido. O nome agora depende de RU, dia, turno e conteúdo;
  - usa `SharePlus.instance.share(ShareParams(...))` com `sharePositionOrigin` (iPad);
  - evento `cardapio_compartilhar` no Analytics.
- **Limpeza:** apaga só as artes do cardápio com mais de 7 dias. Antes, apagava todos os PNGs da pasta temporária do app.
- **Arquitetura:**
  - fim da dependência circular com a Home: o RU favorito muda por `CardapioService.definirFavorito` e a Home escuta `ruFavorito`;
  - `MenuListController`, `menu_widget.dart` e `custom_polygon.dart` foram removidos.

## 8. Transição (coleção antiga `meals` → documento único)

- A chave `CardapioTransicao.lerColecaoAntiga` (`utils/cardapio_transicao.dart`) está **ligada** (`true`): o app lê da `meals` as refeições de hoje em diante, mesmo que `cardapio/refeicoes` exista. Assim aparecem as refeições publicadas pela versão antiga do app. As gravações continuam indo para os dois lugares.
- A consulta à `meals` ignora `date` que não seja data (ex.: `"null"`), que antes fazia a busca inteira falhar.
- Quando todas as nutricionistas estiverem na versão nova: mudar para `false`, e o app passa a ler só o documento (1 leitura por busca).
- **Ao remover a lógica antiga** (fim da escrita dupla e da leitura da `meals`), remover também esta chave e os trechos marcados com `TRANSIÇÃO` (`MealResource.buscar` e `CardapioService._lerCacheLocal`).

---

## 9. Estado atual (dezembro/2026)

### Telas
- **Tela inicial** (`restaurants_page.dart`):
  - **Seu restaurante:** o RU favorito em faixa com foto e borda dourada;
  - **Cardápio do dia:** carrossel (`ui/widgets/cardapio_ru_carrossel.dart`) que passa sozinho a cada 5 s e gira sem fim, com a foto e as refeições do dia de cada RU. Tocar ou arrastar pausa por 8 s;
  - **Outros restaurantes:** faixas com foto.
  - O favorito é escolhido numa folha com a foto de cada RU (`cardapio_escolher_ru.dart`).
- **Tela do RU** (`menu_page.dart`): o topo é o mesmo carrossel. Setas, arrasto e o título com ▾ trocam de RU sem sair da tela. Refeições por dia, histórico de 7 dias e Atualizar com trava de 1 min.
- **Exibição das refeições** (`CardapioExibicao` em `utils/cardapio_janela.dart`): a refeição de hoje fica até a meia-noite. Depois do fim do turno do RU, aparece apagada com o selo "Encerrado".
- **"?"** (`cardapioAppBar` → `CardapioInfoPage`), no padrão da catraca:
  - conta Google (conectar e desconectar);
  - seção **Nutricionista**, só para quem é: permissão, data da última verificação e o botão "Abrir ou fechar restaurantes";
  - data da última atualização do cardápio;
  - manual e versões (app e cardápio).
  - A verificação de nutricionista é refeita pelo item "Atualizar seus dados Google" do menu.
- **Card do restaurante na Home:** o nome com o selo de situação e, embaixo, a próxima refeição publicada (mesma regra do carrossel), ou "Cardápio ainda não publicado". Sem cardápio não parece mais "fechado".

### Situação aberto/fechado
- **Padrão:** o horário fixo (`Campus.isActive`/`getSchedule`), fechado no fim de semana.
- **Exceções das nutricionistas:** abrir ou fechar um ou vários RUs, com motivo e validade de no máximo 30 dias, em "?" → Nutricionista → **Abrir ou fechar restaurantes** (`CardapioSituacaoPage`). Vencida, a exceção some sozinha.
- **Leitura:** parâmetro `ru_situacao` do Remote Config do **cardapioru**, grátis e em tempo real (`CardapioSituacaoService`).
- **Escrita:** Cloud Function `definirSituacaoRu` (claim `cardapio_admin`). Recebe `siglas`, tenta de novo se houver conflito de versão e grava a auditoria em `situacao_ru_historico` (o e-mail **não** vai para o Remote Config, que todos os aparelhos baixam).
- **Selo** (`CardapioSituacaoChip`), igual em todo o cardápio e na Home:
  - "Aberto";
  - "Fechado · abre às 11:15" (ou "abre amanhã às…", "abre segunda-feira às…") quando fechado pelo horário;
  - "Fechado" com o motivo quando é exceção.
- **Regras puras** em `utils/ru_situacao.dart` (`efetiva`, `proximaAbertura`), com testes.

### Custo
- **Firestore:** cerca de 1 leitura por aparelho por janela (almoço/jantar). Durante a transição, a leitura da `meals` traz só as refeições de hoje em diante.
- **Grátis e fora da cota do Firestore:** Remote Config, Analytics e o carrossel e o histórico (que vêm do Hive).

---

## 10. Pendências

1. **Deploy das Cloud Functions** (`syncCardapioClaims` e `definirSituacaoRu`), com APIs e IAM, antes de lançar a versão. Passo a passo em `firebase/cardapio/README.md`.
2. **Lançar a versão do app** e pedir que as nutricionistas atualizem.
3. **Publicar as regras** (`firebase/cardapio/firestore.rules`) depois que as nutricionistas estiverem na versão nova.
4. **Desligar a transição** (`lerColecaoAntiga = false`) quando não houver mais nutricionista na versão antiga; depois, remover a escrita dupla e os trechos `TRANSIÇÃO`.
5. **Forçar a atualização** das versões antigas (`UpdateVersionService`), que ainda leem a `meals` sem filtro de data.
