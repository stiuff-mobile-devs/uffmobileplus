# Firebase do cardápio (`cardapioru-ddc0d`)

Regras do Firestore e Cloud Function que controlam **quem pode escrever o cardápio**: as nutricionistas do grupo Google `administradores-cardapio.proaes@id.uff.br`.

| Arquivo | O que é |
|---|---|
| `firestore.rules` | Regras: todos leem, só quem tem o claim `cardapio_admin` escreve. |
| `functions/index.js` | Função `syncCardapioClaims`: consulta o grupo e grava o claim. |
| `functions/.env.example` | Modelo das configurações da função (o `.env` de verdade não vai para o git). |
| `firebase.json`, `.firebaserc` | Configuração de deploy (projeto `cardapioru-ddc0d`). |

## Como funciona

1. A nutricionista entra no app com o Google. O app já faz login nos Firebase `uffmobileplus` e `cardapio`.
2. Ao abrir o cardápio (no máximo a cada 90 dias) e sempre ao abrir o formulário de publicar, o app chama `syncCardapioClaims` mandando o token do `uffmobileplus`.
3. A função:
   - valida esse token;
   - confere se o e-mail é o mesmo de quem chamou;
   - pergunta à API de grupos da UFF se a pessoa está no grupo;
   - grava `cardapio_admin: true` ou `false` no usuário (Firebase Auth do cardapioru).
4. O app renova o token. A partir daí, toda gravação no Firestore leva o claim, e as regras conferem.

Um custom claim é um campo dentro do token de login. **Só um servidor pode gravá-lo**, então um celular não consegue se declarar nutricionista. Se a API de grupos falhar, o claim fica como estava.

Para tirar o acesso de alguém: remova a pessoa do grupo Google. Ela perde a permissão na próxima vez que abrir o formulário (ou na próxima sincronização).

## Pré-requisitos (uma vez)

1. O projeto `cardapioru-ddc0d` precisa estar no **plano Blaze** (Cloud Functions exigem; o uso do cardápio cabe na faixa gratuita).
2. Node.js 22 e Firebase CLI: `npm install -g firebase-tools`, depois `firebase login` com uma conta que tenha acesso ao projeto.
3. Em `functions/`, copie `.env.example` para `.env` e preencha com os valores de `lib/app/config/secrets.dart` (veja os comentários no arquivo).

## Publicar a função

```bash
cd firebase/cardapio/functions
npm install
cd ..
firebase deploy --only functions
```

Publique a função **antes** de lançar a versão do app que a usa. Sem ela, ninguém aparece como nutricionista no app.

Para ver os logs: `firebase functions:log`.

## Publicar as regras (só depois)

Publique as regras **apenas quando** a versão do app com a sincronização estiver nas lojas e as nutricionistas tiverem atualizado. Hoje as regras do projeto estão abertas (`allow read, write: if true`).

1. No console do Firebase → Firestore → **Dados**, confira se existem outras coleções além de `meals` e `cardapio`. Se existirem, elas precisam de regras próprias antes, senão serão bloqueadas.
2. No console → Firestore → Regras → **Rules Playground**, teste:
   - leitura de `cardapio/refeicoes` **sem** autenticação → permitido;
   - escrita em `cardapio/refeicoes` autenticado **sem** claim → negado;
   - escrita autenticado com o token contendo `{"cardapio_admin": true}` → permitido;
   - exclusão em `meals/qualquer` → negado.
3. Publique: `firebase deploy --only firestore:rules` (de dentro de `firebase/cardapio/`) ou cole o conteúdo de `firestore.rules` no console.

## Situação dos RUs (aberto/fechado fora do horário)

O selo aberto/fechado segue o horário fixo do app. Uma nutricionista pode abrir ou fechar um ou vários RUs até uma data (feriado, manutenção, evento) em **"?" → Nutricionista → Abrir ou fechar restaurantes**.

- **Onde fica:** parâmetro `ru_situacao` (JSON) do **Remote Config deste projeto (cardapioru)**. O app lê de graça, sem limite, e recebe as mudanças em tempo real.
- **Quem grava:** a função `definirSituacaoRu`, que exige o claim `cardapio_admin`. O app não consegue gravar no Remote Config sozinho.
- **Validade:** toda exceção tem `ate`. Vencida, o RU volta ao horário, e a função apaga as vencidas a cada gravação.
- **Auditoria:** quem mudou, o quê e quando fica na coleção `situacao_ru_historico` do Firestore, que só a função grava e só o console lê. O e-mail **não** vai para o Remote Config, porque todos os aparelhos baixam esse valor.
- **Não edite `ru_situacao` à mão** no console. Se precisar, use o formato `{"gr": {"situacao": "fechado", "motivo": "...", "ate": "2026-12-10T23:59:00-03:00"}}`.

**Configuração (uma vez, antes do deploy):**
1. No console do Google Cloud do projeto `cardapioru-ddc0d`, ative a **Firebase Remote Config API** e a **Firebase Remote Config Realtime API**.
2. Em IAM, dê à conta de serviço das funções (`<número-do-projeto>-compute@developer.gserviceaccount.com`) o papel **Firebase Remote Config Admin**.
3. `firebase deploy --only functions` (publica as duas funções).

**Depois de mudar a função, publique de novo** (`firebase deploy --only functions`): a versão atual recebe uma lista de RUs (`siglas`).

**Teste:** feche o Gragoatá pelo app como nutricionista. No console, veja `ru_situacao` mudar em Remote Config e o registro novo em `situacao_ru_historico`. Em outro aparelho com o app aberto, o selo deve virar "Fechado" com o motivo em segundos.
