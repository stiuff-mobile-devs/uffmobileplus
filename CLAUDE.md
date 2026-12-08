# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

UFF Mobile Plus — a Flutter app for Universidade Federal Fluminense students/staff (student ID, restaurant/meal payments, library, bus tracking, transcripts, etc.). Dart SDK `^3.9.0`. Uses GetX for routing, state management, and dependency injection; Firebase (Auth, Firestore, Messaging, Remote Config) and Hive for storage.

## Commands

- `flutter pub get` — install dependencies
- `flutter run` — run the app
- `flutter analyze` — static analysis (uses `package:flutter_lints/flutter.yaml`, see `analysis_options.yaml`)
- `flutter test` — run all tests; `flutter test test/google_groups_unique_names_test.dart` for the single existing test
- `dart run build_runner build --delete-conflicting-outputs` — regenerate Hive `*.g.dart` adapters after changing any `@HiveType` model (hive_generator/build_runner are declared under `dependencies` in pubspec.yaml, not `dev_dependencies` — unusual placement, but the codegen works the same way)
- `dart run flutter_launcher_icons` — regenerate app icons (config lives in the `flutter_icons:` section of `pubspec.yaml`)

No CI is configured (no `.github/workflows`, no Codemagic/Bitrise/fastlane config) — `flutter analyze` and `flutter test` are the only automated checks available locally.

## Ferramental do agente
Ferramental do agente é tudo que estende o que o agente consegue fazer: skills, servidores MCP, subagentes e comandos, venham de plugins, da conta ou do próprio harness. O projeto habilita os plugins `dart-flutter` e `google-cloud-developer` (`.claude/settings.json`). **Priorize o ferramental disponível sempre que ele cobrir a tarefa**, em vez de improvisar com Bash ou responder de memória.

| Tarefa | Use primeiro |
|---|---|
| Análise estática | MCP `analyze_files` ou skill `dart-run-static-analysis` |
| Dependências | MCP `pub`/`pub_dev_search`; conflitos: skill `dart-resolve-package-conflicts` |
| Entender um pacote | MCP `read_package_uris`/`rip_grep_packages` (lê o código do pacote em vez de supor a API) |
| Testes | skills `dart-add-unit-test` e `flutter-add-widget-test` |
| Erros em execução e layout | skills `dart-fix-runtime-errors` e `flutter-fix-layout-issues`; MCP `get_runtime_errors`, `widget_inspector`, `hot_reload` (precisam de app rodando, conectado via `dtd`) |
| Documentação Google (Flutter, Dart, Firebase, Google Cloud) | skill `retrieving-developer-knowledge` / MCP `developer-knowledge`, antes de responder de memória |
| Comandos `gcloud` | skill `gcloud` |

**Precedência: as convenções deste arquivo e as boas práticas do GetX vêm antes das sugestões do ferramental.** Use uma skill pelo fluxo (como investigar, testar, validar), não pela arquitetura que ela propõe. Conflitos conhecidos:
- `flutter-setup-localization` (`.arb`/`gen-l10n`/`intl`) → não use; o app tem i18n próprio com GetX (ver "Internationalization").
- `flutter-setup-declarative-routing` (`go_router`) → não use; rotas são `GetPage` em `app_pages.dart` + `Get.toNamed`.
- `flutter-apply-architecture-best-practices` → a camada é Provider → Repository → Service → Controller (`GetxController`) com DI só por bindings do GetX; nada de `ChangeNotifier`, Riverpod, Bloc ou `GetIt`.
- `flutter-use-http-package` → vale para as chamadas HTTP, mas elas ficam no Provider do módulo ou em `lib/app/data/connections/`, nunca no controller ou na tela.
- Qualquer skill que gere UI → use `AppBars`/`AppPopups`, cores de `AppColors` e textos `.tr` nos 6 JSONs.
- `dart fix --apply` e outras correções automáticas → só nos arquivos da tarefa; nunca em lote no app inteiro (a catraca não entra em mudanças em lote).

## Architecture

### Module layout
Code lives under `lib/app/modules/{internal_modules,external_modules}/<module_name>/`. Internal modules: `login`, `user`, `dashboard`, `choose_profile`, `splash`, `web_view`, `bibliotecas_web_view`, `lock_develop_mode`. External modules (one per app feature, e.g. `restaurante`, `busuff`, `carteirinha_digital`, `study_plan`, `transcript`, `sos`, `cdc`, `monitora_uff`, `radio`, `ead`, `international`, `repositorio_institucional`, `banco_de_ideias`, `central_de_atendimento`, `papers`, `uniteve`). Larger modules nest sub-modules, e.g. `restaurante/` contains `cardapio`, `catraca`, `pay_restaurant`, `balance_statement`, `recharge_card`.

The intended per-module layering (documented in README.md) is:
`Provider` (raw I/O: HTTP/Firebase/Hive) → `Repository` (wraps Providers, returns models) → `Service` (business rules) → `Controller` (GetxController, orchestrates for UI) → `ui/` (Page/widgets), wired together by a `<module>_binding.dart` using `Get.lazyPut` in that same bottom-up order.

**This is only partially real** — treat it as a target, not a guarantee, when reading or extending a module:
- `user` module implements the full chain, but its controller (`user_data_controller.dart`) calls its Repository directly, skipping Service.
- `carteirinha_digital` has no Provider/Repository/Service of its own at all; its controller calls the shared cross-module `ExternalModulesServices` (`lib/app/data/services/external_modules_services.dart`) and `ScreenProtectorService` directly.
- `login` mixes patterns across its `modules/google` and `modules/iduff` sub-modules — each has its own bindings/controller/services but no Provider/Repository, calling APIs straight from the service.

When adding to an existing module, match that module's existing pattern rather than the README's idealized one; when creating a new module, follow the full Provider→Repository→Service→Controller chain.

### Shared/general layer (`lib/app/data/`)
- `connections/` — external API clients: `google_service.dart`, `saci_service.dart`, `sctm_service.dart`, `umm_service.dart`
- `data_bases/` — `firebase_service.dart`, `hive_service.dart` (both initialized in `lib/main.dart`)
- `services/` — cross-module services: `external_modules_services.dart` (shared user/session data), `device_service.dart`, `deep_link_service.dart`, `foreground_service.dart`, `screen_protector_service.dart`, `update_version_service.dart`, `app_availability_service.dart`, `responsive_layout_service.dart`, `um_infos_service.dart`, `leitor_qr_code.dart`

`lib/app/utils/` holds general-purpose utilities shared app-wide. Convention (per README): a module's own `utils/` may reference anything in its module, but `lib/app/utils/` may only import other general utils or external packages — keep it free of module-specific imports.

### Independência dos módulos
Os `external_modules` são independentes: não conversam com os `internal_modules` nem entre si.

| De → Para | Permitido? |
|---|---|
| módulo externo → `lib/app/utils` (kit de UI `AppBars`/`AppPopups`, cores, traduções, helpers) | ✅ |
| módulo externo → `lib/app/data` (serviços compartilhados, ex.: `ExternalModulesServices`, `sctm_service`) | ✅ |
| módulo externo → `internal_modules/...` | ❌ |
| módulo externo → outro `external_modules/...` | ❌ |
| `lib/app/utils` e `lib/app/data` → qualquer módulo | ❌ (a camada compartilhada nunca conhece módulos) |
| `internal_modules/dashboard` → módulos externos | ⚠️ exceção: a dashboard é a vitrine (cards da Home) e pode ler dos externos; nunca o contrário. Prefira navegar por rota (`Get.toNamed`) a importar páginas |

- Usar `AppBars`/`AppPopups` **não** quebra a independência: a dependência é só módulo → kit. Mantenha o kit livre de qualquer import de `modules/` e de modelos de módulos; textos chegam já traduzidos por quem chama.
- A URL de ajuda de telas de um módulo externo fica **dentro do módulo** (ex.: `restaurante/utils/restaurante_help.dart`) e é passada a `AppBars.helpAction(url)`; `HelpGuides` é só para telas internas.
- Dentro de um módulo com submódulos (ex.: `restaurante/modules/*`), compartilhar código é permitido, mas prefira colocar o que é comum no nível do módulo pai.

**Violações conhecidas (dívida, corrigir quando mexer na regra):**
- Restaurante importa `internal_modules/login` (`AuthGoogleService`, instanciado com `new` em pagar/recarga/extrato/catraca) e `internal_modules/user` (`UserData`, `UserDataController` registrado em `cardapio_bindings`).
- `lib/app/data/connections/sctm_service.dart` e `lib/app/data/data_bases/hive_service.dart` importam modelos de `restaurante` (camada compartilhada conhecendo o módulo).
- DI fora do padrão no Restaurante: `cardapio_bindings` usa `Get.put` (não `lazyPut`); `meal_form_widget` e `RestaurantsController` fazem `Get.put` fora de bindings; `RestaurantModulesPage` usa `GetBuilder(init: ...)` duplicando a binding.

### Módulos críticos: Restaurante e Carteirinha Digital
São os módulos mais usados do app. **Antes de alterar qualquer regra de negócio** neles — valores/preço, pagamento, saldo, extrato, recarga, catraca/validação de acesso (online/offline), QR code e validade da carteirinha, permissões por vínculo/grupo GDI — **pare, explique a mudança e espere aprovação explícita**.
- Mudanças só visuais (layout, AppBar, pop-ups, textos) seguem normalmente.
- Mudança de regra de negócio vai em **commit separado** da parte visual, para facilitar a revisão.
- Problemas de regra encontrados no caminho são **listados para o usuário**, não corrigidos por conta própria.

**Catraca (`restaurante/modules/catraca`) é ainda mais sensível:** controla a entrada no RU (validação online/offline, débito, transações salvas no Hive/Firebase). Ela **nunca entra em mudanças em lote** do Restaurante ou do app (migração de AppBar/pop-ups, troca de textos, refatorações, renomear chaves de tradução que ela usa). Só é alterada numa tarefa **dedicada e individual**, pedida explicitamente, com o plano explicado antes e aprovação do usuário — inclusive para mudanças só visuais. Em commit próprio, sem misturar com outros arquivos.
- **Versão da catraca**: `catraca/utils/catraca_version.dart` (`CatracaVersion.current`, aparece na tela de informações). **Não suba por conta própria**: quem muda é o mantenedor, manualmente, junto com uma versão nova do UFF Mobile Plus.
- **Termos da catraca** (textos ao operador): a refeição é **Debitada** (validada no SCTM, verde), **Pendente** (salva no aparelho por fora do SCTM, laranja) ou **Registrada** (enviada ao Firebase, azul). O selo do topo é **SCTM ativo** / **Contingência**. Não use "offline" para a refeição.
- Todas as telas da catraca usam `catracaAppBar(title:, onRefresh:)` (`catraca/utils/catraca_app_bar.dart`): `AppBars` + botão de atualizar + "?" que abre a tela de informações (`Routes.CATRACA_INFO`). O estado online/offline aparece no `CatracaStatusBadge`, no corpo da tela.

### Cardápio (`restaurante/modules/cardapio`)
Relatório em `cardapio/relatorio_cardapio.md` (diagnóstico, fases, estado atual na seção 9 e pendências na seção 10). Pontos que valem para qualquer mudança:
- **Leituras do Firestore são o custo principal** (~50 mil usuários; cota grátis de 50 mil leituras e 20 mil escritas por dia). Nunca leia a coleção `meals` inteira nem sem cache; não adicione leituras na Home.
- **Código**: tudo passa pelo `CardapioService` (`cardapio/services/cardapio_service.dart`), com cache no Hive e regra das janelas em `cardapio/utils/cardapio_janela.dart`. A Home usa só `CardapioServiceBindings`; para abrir o cardápio de um RU, use `Get.toNamed(Routes.CARDAPIO_RU, arguments: campus)`. Métricas de uso vão para `AppAnalytics` (Firebase Analytics), não para o Crashlytics. Visual: `cardapio/ui/widgets/cardapio_ui.dart` (`CardapioCard`, `CardapioStatusChip`, `CardapioUi`) copia o molde dos cards da Home; use-o nas telas do cardápio. O RU favorito muda por `CardapioService.definirFavorito` (a Home escuta `ruFavorito`). Toda tela do cardápio usa `cardapioAppBar(...)` (`cardapio/utils/cardapio_app_bar.dart`), com o "?" que abre a `CardapioInfoPage` (conta Google, nutricionista, situação do cardápio, manual); a seção de nutricionista só aparece para quem é. Regras puras ficam em `cardapio/utils/` e `data/models/` (`cardapio_janela`, `cardapio_publicacao`, `sugestoes_cardapio`, `cardapio_documento`), com testes em `test/cardapio/`.
- **Formato novo (em implantação):** documento único `cardapio/refeicoes` (todos os RUs, hoje e futuro) + `cardapio/sugestoes` (só admins). Durante a transição, toda publicação grava também em `meals` (histórico/auditoria, com `created_by`/`updated_by`), que as versões antigas do app ainda leem. A leitura é decidida por `CardapioTransicao.lerColecaoAntiga` (`cardapio/utils/cardapio_transicao.dart`, hoje `true` = lê da `meals`); ao remover a lógica antiga, remova também essa chave e os trechos marcados `TRANSIÇÃO`.
- **Busca automática por janela:** Almoço 00h00–14h59 e Jantar 15h00–23h59, 1 leitura na 1ª abertura de cada janela; nova tentativa a cada 30 min só enquanto faltar a refeição do turno no RU favorito; o resto vem do Hive. O botão Atualizar sempre lê, com trava de 1 min.
- **Admin (nutricionistas):** grupo Google `administradores-cardapio.proaes@id.uff.br` → custom claim `cardapio_admin`, gravado pela Cloud Function `syncCardapioClaims` e exigido nas regras. Código do servidor e passo a passo em `firebase/cardapio/` (README); no app, `CardapioClaimsService` (cache de 90 dias, verificação refeita ao abrir o formulário). Nunca baixe nem registre em log a lista de membros do grupo. **As regras novas (`firebase/cardapio/firestore.rules`) ainda não foram publicadas**: publique só depois que a função estiver no ar e a versão com a sincronização estiver nas lojas. Não descreva nos documentos públicos (o repositório é aberto) o que as regras em vigor permitem.
- **Aberto/fechado:** o padrão é o horário (`Campus.isActive`); por cima, exceções com validade no parâmetro `ru_situacao` do Remote Config **do cardapioru** (não o do `uff-mobile-plus`), gravadas pela Cloud Function `definirSituacaoRu` (só nutricionistas) e lidas em tempo real pelo `CardapioSituacaoService`. Nas telas, use `CardapioSituacaoChip(sigla: ...)`, nunca `Campus.isActive` direto. A mudança fica em "?" → Nutricionista → `CardapioSituacaoPage` (um ou vários RUs numa tela só; não encadeie folhas com campo de texto, isso dava o erro `_dependents.isEmpty`). Refazer a verificação de nutricionista é pelo item "Atualizar seus dados Google" do menu (`SettingsController.updateGoogleData`). Versão do módulo: `cardapio/utils/cardapio_version.dart` (não suba por conta própria). Regra pura em `cardapio/utils/ru_situacao.dart`. Não grave e-mail no Remote Config (todos os aparelhos baixam): a auditoria fica em `situacao_ru_historico`.
- Alterar leitura, gravação, permissão ou o formato dos dados é regra de negócio do Restaurante: explique e espere aprovação.

### Escolha de Perfil e perfil "vínculo desconhecido"
Relatório em `choose_profile/relatorio_choose_profile.md`; regra das opções em `choose_profile/utils/profile_options.dart` (função pura, testada em `test/choose_profile/`).
- **Toda abertura** (splash → login automático → Escolha de Perfil) busca os vínculos na UMM; não há mais atalho direto para a Home pelo Hive. Se o perfil salvo (tipo + matrícula) ainda existe, ele é regravado em silêncio (status, curso e grupos atualizados) e segue para a Home. Se a UMM falhar e houver perfil salvo, o aviso mostra o cartão do último vínculo (nome, perfil, curso, matrícula, status, `vinculoAtualizadoEm`) com "Recarregar" / "Continuar com estes dados".
- `UserData.statusMatricula` (`@HiveField(19)`, graduação: `statusMatricula`; pós: `situacao`) aparece no menu lateral; `vinculoAtualizadoEm` (`@HiveField(20)`) é a data da última atualização pela UMM.
- A Escolha de Perfil **não desloga** por erro: falha da UMM mostra "Recarregar / Entrar mesmo assim"; vínculo ausente ou não tratado (ex.: EAD `8`) mostra "Vínculo não encontrado" (Reconectar, e-mail do atendimento, Continuar). Só o botão "Sair" (erro ao gravar) desloga, via `BondActions.logoutIduff()`.
- `ProfileTypes.unknown_bond` (`@HiveField(7)`): quem entrou pelo IdUFF sem vínculo reconhecido. Está em `everyone` (módulos públicos) e em `loggedOrUnknownBond` (Carteirinha; pagar/recarregar/extrato do Restaurante); a catraca do menu do Restaurante o exclui; `MealPrices` devolve `null`. É salvo **sem matrícula**, então a próxima abertura volta à escolha e tenta a UMM. Ao criar um módulo, decida se ele entra para esse perfil.
- `UmmService.getGdiGroups` **lança** na falha; `saveUserData` mantém os grupos já salvos da mesma pessoa (uma lista vazia tiraria permissões, ex.: catraca).
- Ao mudar `uff_bond_ids.dart`, regenere com build_runner e **restaure os outros `.g.dart`** se ele reescrevê-los (inclusive o da catraca).

### Login IdUFF (`internal_modules/login/modules/iduff`)
Relatório completo em `login/modules/iduff/relatorio_login_iduff.md`; testes em `test/login/auth_iduff_service_test.dart`.
- `authorize()` devolve `AuthResult` com o motivo (`IduffLoginFailure`) e `clearSession`; o texto traduzido fica no controller. **Códigos mostrados ao usuário (mantenha o significado, o suporte usa):** 001 página do IdUFF não abriu, 002 troca do código falhou, 003 inesperado, 004 `userinfo`/perfil, 005 tempo esgotado. Cancelar não mostra aviso; sem internet mostra aviso sem código.
- A sessão salva só é apagada numa falha quando o *refresh token* foi recusado (sessão morta); falha passageira mantém a sessão.
- Logout ("Desconectar IdUFF" e "Sair"): `BondActions.endIduffServerSession()` com `await` **antes** de apagar os dados locais (lê o token; o POST ao Keycloak segue em segundo plano).
- Nunca imprima a resposta do `userinfo` nem tokens (`debugPrint` também sai em release).

**Tarefas futuras (não fazer sem pedido explícito):**
- `getAccessToken()` renova o token e busca o `userinfo` a **cada** chamada, sem limite de tempo; sem internet devolve o token salvo, que pode estar vencido (o plugin usa `token_failed` também para falta de rede). Corrigir = usar o token salvo enquanto vale e renovar só perto de vencer. ⚠️ **Afeta catraca (cada QR lido) e pagamento/recarga/extrato do Restaurante**: só com aprovação explícita e teste no RU (SCTM ativo e Contingência).
- Detectar sessão expirada por `platformErrorDetails.error == 'invalid_grant'`, não pela frase nem pelo `token_failed` (hoje só o login manual separa a falta de rede, via `networkThrows`).
- Homologação do Keycloak está morta (o `if` escolhe produção nos dois ramos): escolher por `--dart-define`.
- iOS envia ao CDC o token APNs (Android envia FCM): confirmar com quem cuida do CDC antes de trocar.
- `AuthIduffBindings` usa `Get.put(permanent: true)`; trocar por `lazyPut` só sem mudar a ordem de inicialização do splash. HTTP do `userinfo` ainda está no Service (sem Provider).

### Routing
`lib/app/routes/app_pages.dart` defines `AppPages.pages`, a `GetPage` list pairing each route with its page widget and binding(s). `lib/app/routes/app_routes.dart` defines route name constants (`abstract class Routes`). Standard GetX navigation (`Get.toNamed`, etc.) throughout.

### Dependency injection
GetX bindings (`Get.lazyPut` in each `<module>_binding.dart`, resolved via `Get.find()`) are the **sole** DI mechanism, used consistently across all modules. `get_it` is listed in `pubspec.yaml` but is unused anywhere in `lib/` — don't introduce `GetIt` for new code, stick to GetX bindings for consistency.

### Internationalization
Custom GetX-native i18n (`lib/app/utils/translations/`), **not** Flutter's `.arb`/`gen-l10n` tooling:
- Translations are flat key→value JSON files, one per locale: `assets/translations/{pt_BR,en_US,es_ES,fr_FR,it_IT,de_DE}.json`
- `app_translations.dart` — `AppTranslation extends Translations`; `AppTranslation.load()` reads every JSON into memory and must be awaited before `runApp`
- `language_service.dart` — `LanguageService`/`AppLanguage`: persists the chosen locale via `shared_preferences`, resolves the initial locale, and calls `Get.updateLocale()` on change
- Wired in `lib/main.dart` via `GetMaterialApp(translations: AppTranslation(), locale: <initial>, fallbackLocale: pt_BR)`
- Usage: `'chave'.tr` / `'chave'.trParams({...})` (placeholders as `@nome`)

To add a new translated string, add the key to **all 6** JSON files, not just one. `test/translations/translation_integrity_test.dart` checks that every locale has the same keys as `pt_BR`, no empty values, no duplicate keys, and that every `.tr` key used in `lib/` exists in `pt_BR.json`. Before checking for a new key, grep `pt_BR.json` — many texts already have a key.

### AppBars (`AppBars`)
Ponto único: `lib/app/utils/ui_components/app_bars.dart`. **Obrigatório nos `internal_modules`** (exceto a tela especial `lock_develop_mode`) e no `restaurante` (já migrado, inclusive a catraca, via `catracaAppBar`); os demais `external_modules` ainda usam `customAppBar`/blocos próprios — migre-os quando for mexer neles.
- Nunca use `AppBar(...)`/`SliverAppBar(...)` direto nas telas: `appBar: AppBars.build(title: ..., actions: [...])`.
- Visual único: degradê vertical `AppColors.mediumBlue()` → `AppColors.darkBlue()`, raio inferior 16, título centralizado, texto/ícones brancos, status bar clara.
- A seta de voltar e o ícone do menu (quando há drawer) são automáticos; passe `leading` só para comportamentos especiais (ex.: WebView volta no histórico). Filtros/abas vão em `bottom`.
- Dê ao `Scaffold` `backgroundColor: AppColors.darkBlue()`, senão os cantos arredondados da AppBar mostram o fundo branco padrão.
- Botão de ajuda: `AppBars.helpAction(url)`. Telas internas usam `HelpGuides.<tela>` (`lib/app/utils/help_guides.dart`); módulos externos guardam a URL no próprio módulo (ver "Independência dos módulos"). Enquanto for `null`, o botão avisa que o manual está em construção.
- Título reativo: `AppBars.build(titleWidget: Obx(() => Text(...)))`.

### Pop-ups e snackbars (`AppPopups`)
Ponto único: `lib/app/utils/ui_components/app_popups.dart`. **Obrigatório nos `internal_modules`** e no `restaurante` (já migrado, **exceto a catraca**, que ainda usa `ScaffoldMessenger`/`Get.snackbar` em `validar_manualmente_page.dart`); os demais `external_modules` ainda usam o padrão antigo (`Get.snackbar`, `customAlertDialog`/AwesomeDialog etc.) — migre-os para `AppPopups` quando for mexer neles.
- Nunca use `showDialog`, `Get.dialog`, `Get.defaultDialog`, `Get.snackbar`, `Get.bottomSheet`, `showModalBottomSheet`, `ScaffoldMessenger` ou `customAlertDialog` direto nas telas/controllers.
- Mensagem rápida: `AppPopups.success/error/warning/info(texto, title: opcional)` (snackbar flutuante via `ScaffoldMessenger`, não quebra o `Get.back()`).
- Confirmação: `await AppPopups.confirm(...)` → `bool` (bottom sheet; `destructive: true` para desconectar/excluir; `type:` para mudar a cor do ícone).
- Texto: `AppPopups.input(...)`; lista de opções: `AppPopups.choose<T>(...)`; conteúdo livre: `AppPopups.sheet(...)` ou `AppPopups.custom(widget)` com `AppSheet`/`AppSheetButton.primary/secondary` por dentro.
- Aviso centralizado: `AppPopups.alert(...)`; carregamento bloqueante: `AppPopups.showLoading()`/`hideLoading()`.
- Dentro das folhas, feche com `Navigator.of(ctx).pop(valor)` usando o `ctx` da folha, nunca `Get.back()`.
- Visual: sempre o azul-escuro da marca (`AppPopups.theme`), independente do `ThemeData` global (o app não define um).
- Mensagens ao usuário são amigáveis e traduzidas; o detalhe técnico (`$e`) vai só para `debugPrint`, nunca para o pop-up.
- Escrita: **título = o que aconteceu** (ex.: "Não foi possível carregar o cardápio"); **mensagem = o que fazer** (ex.: "Verifique sua internet e tente de novo."). Frases curtas, sem jargão, sem código HTTP.
- Use `withValues(alpha: x)` (não `withOpacity`) e `PopScope` (não `WillPopScope`) em código novo.

### App bootstrap (`lib/main.dart`)
Order matters: `WidgetsFlutterBinding.ensureInitialized()` → `AppTranslation.load()` → `FirebaseService.init()` → `CrashReporter.init()` → `HiveService.init()` → lock portrait orientation → `DeepLinkService().init()` → `LanguageService.getInitialLocale()` → `runApp(GetMaterialApp(initialRoute: Routes.SPLASH, getPages: AppPages.pages, routingCallback: CrashReporter.onRouting, ...))`.

### Relato de erros (`CrashReporter` / Firebase Crashlytics)
Ponto único: `lib/app/data/services/crash_reporter.dart` (estático, funciona antes do `runApp` e em isolates). Usa o app Firebase `[DEFAULT]` (projeto `uff-mobile-plus`), criado pelo lado nativo.
- **Automático**: crashes nativos, `FlutterError.onError`, `PlatformDispatcher.onError` e erros do isolate. Isolates de segundo plano (`foreground_service.dart` → `onStart`) chamam `CrashReporter.init()` por conta própria, depois de inicializar o Firebase.
- **Debug**: a coleta fica desligada e os erros só vão para o console. Para testar o envio: `flutter run --dart-define=CRASHLYTICS_DEBUG=true`.
- **Erro tratado em código novo**: no `catch` que indica um problema real, use `catch (e, s)` e `CrashReporter.recordError(e, s, reason: 'o que se tentava fazer')`, mantendo o tratamento que já existia. Não relate quando o catch faz `rethrow`/`throw` (quem tratar adiante relata) nem em fluxo esperado (parse com fallback, cancelamento). Num `catch` que relança só em um caso (ex.: o "Null check" do cardápio), relate depois do `rethrow`, no ramo que engole o erro.
- **Filtros do `recordError`** (`isExpected` e `shouldReport`): não viram issue a falta de internet (inclusive Firebase `unavailable`/`network-request-failed`/`deadline-exceeded` e erro de rede relançado como `Exception('...: $e')`) nem o login cancelado. O mesmo erro (mesmo `reason` e tipo) só é enviado uma vez a cada 5 minutos por aparelho (`CrashReporter.repeatWindow`): no console, guie-se pelo número de **usuários afetados**, não pelo de eventos.
- **`reason` e `CrashReporter.log`**: só texto fixo. Nunca ids, e-mails, tokens, URLs com query ou corpo de resposta: valores únicos quebram o agrupamento de issues e vazam dados pessoais. Não redirecione `debugPrint` para o Crashlytics.
- **Usuário**: `syncCrashReporterUser()` (`internal_modules/user/utils/crash_reporter_user.dart`) envia o SHA-256 de `'uffmobileplus:' + iduff` (ou do uid Google, sem iduff) e as chaves `login`, `perfil`, `vinculo_id`, `vinculo`, `curso`. Nome, e-mail, matrícula e CPF não são enviados. Para achar os erros de um usuário no console, calcule o mesmo hash a partir do iduff dele e busque pelo "User ID". Chamado ao abrir a Home (`ExternalModulesServices.initialize()`), após login e no logout (`CrashReporter.clearUser()`).
- **Telas**: cada troca de rota vira uma linha no log (`rota: /a -> /b`) e a chave `rota_atual`.
- **Testar se chega**: `adb shell setprop log.tag.FirebaseCrashlytics DEBUG` e acompanhe o logcat (`Sending report through Google DataTransport` / `successfully enqueued`). `Settings request failed` (HTTP 404) significa que o app ainda não foi ativado no Crashlytics: os primeiros relatórios de um app novo no console se perdem até a ativação, que acontece sozinha com o primeiro evento.
- **Cobertura dos `catch`**: instrumentados em todo o app (`lib/app/data`, `internal_modules` e `external_modules`, inclusive Restaurante e catraca). Código novo segue o mesmo padrão. Lacunas conhecidas, de propósito:
  - `sos_background_service.dart`: o isolate do SOS não inicializa Firebase nem `CrashReporter` (issue #40);
  - `updateQrCodeData` da carteirinha: a falha do SACI vira `RangeError` e geraria relato duplicado (issue #39);
  - `carteirinha_validador`: o `catch` recebe "carteirinha inválida", que é uso normal;
  - módulos sem nenhum `catch` (bibliotecas, central_de_atendimento, connections, ead, internacional, papers, repositorio_institucional, uniteve): os erros deles chegam pela captura global.
- **Android**: plugins `com.google.gms.google-services` 4.4.2 e `com.google.firebase.crashlytics` 3.0.8 em `android/settings.gradle.kts`; o mapping do R8 é enviado sozinho no build de release. Se um dia o build usar `--obfuscate --split-debug-info=<dir>`, envie os símbolos Dart com `firebase crashlytics:symbols:upload --app=<Firebase App ID Android> <dir>`.
- **iOS (pendente, precisa de um Mac)**: no Xcode, adicionar ao target Runner, como última build phase, um Run Script que envia os dSYMs (script e Input Files em https://firebase.google.com/docs/crashlytics/flutter/get-deobfuscated-reports). O app usa Swift Package Manager, então o caminho do `upload-symbols` não é o de `$PODS_ROOT`; confira na doc. Sem isso, crashes nativos do iOS chegam ilegíveis ("Missing dSYM").

### Platform/environment notes
- Single build flavor on both Android (`br.uff.uffmobileplus`) and iOS — no dev/prod flavor split. The Dart side initializes five **named** Firebase apps in `FirebaseService.init()` (`uffmobileplus`, `harpia`, `catraca`, `cardapio`, `banco_de_ideias`, one `lib/firebase_options_*.dart` each); the `[DEFAULT]` app (project `uff-mobile-plus`) comes from the native config and is what `FirebaseMessaging.instance`, `FirebaseRemoteConfig.instance` and `FirebaseCrashlytics.instance` use.
- Hive models use `@HiveType(typeId: ...)` + `part '<name>.g.dart'` (e.g. under `user`, `study_plan`, `transcript`, `restaurante/catraca`) — regenerate with the build_runner command above after editing any of these.

### Naming convention
Folders and files use `snake_case` throughout (per README.md).

### Convenção de commits
Mensagem em português, curta, minúscula, no formato `tipo: descrição` (seguindo o histórico do repositório):
- `feat:` funcionalidade nova ou melhoria visível — ex.: `feat: padroniza pop-ups e snackbars dos módulos internos com AppPopups`
- `fix:` correção de bug — ex.: `fix: login google somente ao continuar no banco de ideias`
- `beta: x.y.z` para marcar versões beta — ex.: `beta: 7.0.2`

Um commit por mudança coesa; não inclua arquivos gerados em `linux/flutter/ephemeral/` ou `macos/Flutter/ephemeral/`.

### Fluxo de trabalho por tarefa (branches, commits e PRs)
- **Uma branch por tarefa**, criada a partir da `origin/testing` **atualizada** (rode `git fetch origin` antes e crie a partir de `origin/testing`, não de uma `testing` local desatualizada).
- **Commit só após aprovação humana**: mostre o que mudou e espere o OK explícito antes de rodar `git commit`.
- **PR só após aprovação humana**: não abra o pull request sem o OK explícito do usuário.
- **Merge na `origin/testing` somente via PR**; nunca faça push direto nela (nem `git push origin testing`).
- Cada aprovação vale só para aquela ação: o OK para commitar não autoriza abrir o PR.
