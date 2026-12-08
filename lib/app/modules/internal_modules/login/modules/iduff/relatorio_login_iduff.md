# Relatório: módulo Login IdUFF

**Local:** `lib/app/modules/internal_modules/login/modules/iduff/` (5 arquivos)
**Peças ligadas a ele:** `login/controller/login_controller.dart` (botão "Entrar com IdUFF"), `login/utils/bond_actions.dart` (conectar e desconectar), `splash/controller/splash_controller.dart` (login automático) e `user/controller/user_data_controller.dart` (monta o usuário depois do login)
**Rota:** `Routes.AUTH` → `AuthIduffPage`
**Testes:** `test/login/auth_iduff_service_test.dart`

> **Atualização:** parte dos problemas abaixo foi corrigida depois deste relatório. Cada item da seção 3 diz o que aconteceu com ele; a seção 4 lista o que foi feito e o que ficou para depois.

---

## 1. O que ele faz

Faz o login com a conta **IdUFF**, que usa o Keycloak da UFF por OAuth2/OpenID Connect com PKCE (`flutter_appauth`), e mantém a sessão aberta.

Como funciona:

1. **Login manual:** `LoginController.loginIDUFF()` abre `Routes.AUTH` com `arguments: true`. O `AuthIduffController` chama `AuthIduffService.authorize()`:
   - Se há um *refresh token* salvo, tenta renovar o acesso sem pedir a senha.
   - Se não há ou se ele expirou, abre o navegador do Keycloak (`promptValues: ['login']`) e troca o código recebido por tokens, com limite de 30 s.
2. **Dados do usuário:** com o *access token*, chama o `userinfo` e salva o `UserIduffModel` no Hive. Esse modelo guarda iduff, nome, e-mail, matrícula, vínculo, URL da foto e tokens. O serviço mantém um único `AuthenticatedClient` (HTTP com `Bearer`), usado pelo SACI e por outras APIs.
3. **Depois do login:** registra o token de push no CDC (no máximo uma vez a cada 90 dias), sincroniza o usuário no Crashlytics, vai para `CHOOSE_PROFILE` e mostra "Login feito com <e-mail>".
4. **Login automático (splash):** `tryLogin()` renova o token pelo *refresh token*, com limite de 5 s. Se der certo, segue para a escolha de perfil; se não, vai para a tela de login.
5. **Falha:** `authorize()` devolve o motivo (`IduffLoginFailure`) e o controller mostra o aviso traduzido correspondente (ver tabela na seção 4). A sessão salva só é apagada quando já estava morta.
6. **Logout** (`BondActions.logoutIduff` e "Sair" nas Configurações): avisa o Keycloak, em segundo plano, para encerrar a sessão. Depois limpa os dados do IdUFF, do perfil e da UMM no aparelho, limpa o usuário do Crashlytics e das notificações e volta para o login.

**Camadas:** Bindings, Controller, Service e uma UI mínima (só o carregamento). Não tem Provider nem Repository próprios: o Service usa direto o `UserDataRepository` do módulo `user` e faz o HTTP do `userinfo` ele mesmo.

---

## 2. Casos de uso

| # | Situação | O que acontece |
|---|---|---|
| 1 | Primeiro login | Abre o Keycloak, o usuário digita a senha, os tokens são salvos e o app vai para a escolha de perfil |
| 2 | Login de novo com sessão salva | Renova pelo *refresh token* sem abrir o navegador |
| 3 | Abrir o app já logado | O splash faz `tryLogin()` e segue direto |
| 4 | *Refresh token* expirado | O login automático falha e o app vai para a tela de login. No manual, abre o Keycloak de novo |
| 5 | Usuário fecha o navegador do Keycloak | Volta ao login, sem aviso de erro |
| 6 | Sem internet ao entrar | Aviso "Sem conexão com a internet"; a sessão salva é mantida |
| 7 | Keycloak lento na troca de código (mais de 30 s) | Aviso com o código 005 |
| 8 | Falha no `userinfo` | Aviso com o código 004; a sessão salva é mantida |
| 9 | Conectar ou desconectar o IdUFF por outras telas (Configurações, Carteirinha) | `BondActions.confirmIduffLogin` / `confirmIduffLogout` |
| 10 | Outros módulos precisam de um token | `getAccessToken()` (usado por SACI, CDC, carteirinha, restaurante, catraca etc.) |

---

## 3. Erros e falhas encontrados

1. ⏳ **Futuro.** **Cada chamada a `getAccessToken()` faz duas requisições ao Keycloak.** O método sempre chama `refreshToken()`, que renova o token **e** consulta o `userinfo` de novo, sem olhar se o token atual ainda vale (`accessTokenExpiration` é salvo, mas não é usado). A chamada é feita em 15 arquivos, inclusive a cada QR lido na catraca (`catraca_controller.dart`, `validatePayment`) e em pagar, recarregar e extrato. Com sinal fraco, isso atrasa a entrada no RU, e não há limite de tempo.
2. ⏳ **Futuro (texto corrigido).** **Sem internet, `getAccessToken()` devolve o token salvo, que pode estar vencido.** O plugin usa o código `token_failed` para qualquer falha de token, inclusive falta de rede, e `_getNewAccessToken` trata esse código como "expirado" (devolve `null`). Por isso o `refreshToken()` falha em silêncio e o `getAccessToken()` devolve o *access token* salvo, mesmo que já tenha vencido. A versão anterior deste relatório dizia que ele lançava erro; isso só acontece com falhas que não vêm como `token_failed`.
3. ➖ **Mantido de propósito.** **Sem internet ou com o Keycloak lento, o login automático falha** e manda o usuário para a tela de login, de onde a carteirinha abre com os dados salvos. O *timeout* de 5 s também não cancela a tarefa: ela pode terminar e salvar dados depois que o app já foi para o login.
4. ✅ **Corrigido.** **Uma falha passageira apagava a sessão.** Agora a sessão só é apagada quando o *refresh token* salvo foi recusado (sessão morta). Rede, tempo esgotado, perfil e erro inesperado mantêm a sessão.
5. ✅ **Corrigido.** **Dados pessoais iam para o log** (`debugPrint(response.body)` no `userinfo`). A impressão foi removida.
6. ✅ **Corrigido.** **O logout não encerrava a sessão no Keycloak.** Agora `AuthIduffService.endServerSession()` faz um `POST` no endpoint de logout com `client_id` e `refresh_token`, em segundo plano, sem travar o logout local.
7. ✅ **Corrigido.** **Mensagens de erro sem tradução.** Agora são chaves `.tr` nos 6 JSONs, com texto amigável e o código discreto. `errors_mensages.dart` e `erro_desconhecido_login_msg` foram removidos.
8. ⏳ **Futuro.** **A detecção de token expirado é frágil:** compara a frase inteira do erro ou o código genérico `token_failed`. O certo seria `platformErrorDetails.error == 'invalid_grant'`. Só o login manual passou a separar a falta de rede (necessário para o item 4); `getAccessToken()` e `tryLogin()` continuam iguais.
9. ✅ **Corrigido.** **Pontos que quebravam com dados inesperados:**
   - expiração do token ausente: agora salva sem a data;
   - `preferred_username` vazio: agora dá o erro 004, sem `TypeError`;
   - argumento da rota de outro tipo: agora `isLogin = Get.arguments == true`.
10. ⏳ **Futuro.** **O ambiente de homologação não é usado.** O construtor escolhe `production` nos dois ramos.
11. ⏳ **Futuro (confirmar).** **No iOS, o token enviado ao CDC é o APNs, não o FCM.** `_getTokenDevice` usa `getAPNSToken()` no iOS e `getToken()` (FCM) no Android. É preciso confirmar com quem cuida do CDC qual formato o backend espera.
12. **Detalhes menores:**
    - ✅ `AuthenticatedClient` criava um `http.Client` a cada token. Agora é um só, e só o cabeçalho muda (fechar o antigo poderia cortar requisições em andamento).
    - ✅ O `context` sem uso em `authenticate()` e o `grant_type` desnecessário foram removidos.
    - ⏳ A binding usa `Get.put(permanent: true)` em vez de `lazyPut`.

---

## 4. Correções feitas e tarefas futuras

### Mensagens do login (códigos)

| Motivo (`IduffLoginFailure`) | Código | Título |
|---|---|---|
| `cancelled`: fechou a página do IdUFF | — | sem aviso, volta ao login |
| `network`: sem internet | — | "Sem conexão com a internet" (sem código e sem o chip do suporte) |
| `openFailed`: página do IdUFF não abriu | 001 | "Não foi possível abrir o IdUFF" |
| `tokenFailed`: troca do código falhou | 002 | "Não foi possível concluir o login" |
| `unexpected`: erro não previsto | 003 | "Algo deu errado no login" |
| `profile`: `userinfo` falhou ou veio incompleto | 004 | "Não foi possível carregar seus dados" |
| `timeout`: IdUFF demorou mais de 30 s | 005 | "O IdUFF demorou para responder" |

Os códigos 001–004 mantêm o significado antigo. O 005 era a mensagem de erro de dados, que não era usada; agora é o "tempo esgotado".

### Testes
`test/login/auth_iduff_service_test.dart` (17 testes) cobre:
- identificação de erro de rede (Android e iOS);
- sucesso;
- cancelamento;
- rede na renovação (mantém a sessão e não abre o navegador);
- sessão expirada (apaga a sessão);
- códigos 001, 002, 004 e 005;
- `userinfo` sem internet;
- token sem data de expiração;
- cliente HTTP único;
- logout no servidor (campos enviados, sem internet e sem token).

O `AuthIduffService` aceita `FlutterAppAuth`, `UserDataRepository`, `http.Client` e o *timeout* como parâmetros opcionais, só para os testes.

### Tarefas futuras
- **Token (itens 1 e 2):** usar o token salvo enquanto ele valer, renovar só perto de vencer, sem `userinfo` e com limite de tempo. ⚠️ **Afeta a catraca e o pagamento do Restaurante.** Precisa de aprovação explícita e de teste no RU (SCTM ativo e Contingência).
- **Token expirado (item 8):** usar `invalid_grant`, e não a frase ou o `token_failed`.
- **Homologação (item 10):** escolher o ambiente por `--dart-define`.
- **Push do iOS (item 11):** confirmar com quem cuida do CDC.
- **Binding** com `lazyPut`, sem mudar a ordem de inicialização do splash.
- **Camadas:** mover o HTTP do `userinfo` para um Provider.

---

## 5. Resumo

O fluxo principal funciona: PKCE, renovação silenciosa pelo *refresh token* e Crashlytics em todos os `catch`. Com as correções:
- a sessão não se perde em falhas passageiras;
- o logout encerra a sessão no servidor;
- os dados pessoais não vão mais para o log;
- as mensagens estão traduzidas e com código;
- o serviço tem testes.

A principal pendência é o `getAccessToken()`, que renova o token em toda chamada. A correção dele afeta catraca e pagamento, por isso ficou para uma tarefa dedicada, com teste no RU.
