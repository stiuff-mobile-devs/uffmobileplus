# Relatório: módulo Carteirinha Digital

**Local:** `lib/app/modules/external_modules/carteirinha_digital/` (9 arquivos, ~920 linhas)
**Versão do módulo:** 1.0.0 (`utils/carteirinha_version.dart`)
**Rotas:** `Routes.CARTEIRINHA_DIGITAL` (também abre pelo deep link `carteirinha`) e `Routes.CARTEIRINHA_INFO`

---

## 1. O que ele faz

Mostra a carteirinha de estudante ou servidor da UFF no celular: foto, nome, IdUFF, vínculo, matrícula, validade, curso e um **QR code** que é lido pelo validador (`carteirinha_validador`) e pela catraca do RU.

Como funciona:

1. Ao abrir, protege a tela contra print/gravação (`ScreenProtectorService`) e põe o brilho no máximo.
2. Mostra na hora o **QR code e a validade que estão salvos** no aparelho (Hive, via `UserData`).
3. Em segundo plano, pede ao **SACI** um QR code e uma validade novos. Se o SACI responder, salva e atualiza a tela. Se não responder, continua valendo o último salvo, **sem mostrar aviso**.
4. Ao sair, devolve o brilho e desliga a proteção de tela.

**Tela de informações ("?")**: estado da conta IdUFF (ativa/inativa, com toque para conectar ou desconectar), data e hora da última atualização do QR code, botão do manual e versões do app e do módulo.

**Camadas:** o módulo tem só Controller e UI, sem Provider, Repository ou Service próprios. Os dados vêm de `ExternalModulesServices` (camada compartilhada), que chama `UserDataController.updateCarteirinhaData()` → `saci_service.getSaciData()`.

---

## 2. Casos de uso

| # | Situação | O que acontece |
|---|---|---|
| 1 | Usuário logado com IdUFF e com internet | Mostra o QR salvo, atualiza pelo SACI com uma barra de progresso, salva a data da atualização |
| 2 | Usuário logado e sem internet | Mostra o último QR salvo, sem aviso (uso normal no RU) |
| 3 | Atualização manual (botão ⟳) | Busca de novo no SACI. Se falhar, mostra o pop-up "verifique sua internet" |
| 4 | Logado, mas nunca recebeu QR do SACI | No lugar do QR aparece "QR code indisponível" e o botão "Tentar novamente" |
| 5 | Sem login IdUFF (ex.: login só com Google ou abriu por link) | Tela "sem login" com o botão "Entrar com IdUFF" |
| 6 | Conferir a conta e a última atualização | Botão "?" abre a tela de informações |
| 7 | Conectar ou desconectar o IdUFF | Toque na conta, na tela de informações |
| 8 | Leitura por terceiros | O QR é lido pelo `carteirinha_validador` ou pela catraca |

---

## 3. Erros e falhas encontrados

> Os itens marcados com ⚠️ são **regra de negócio** (QR code, validade, vínculo). Pelo `CLAUDE.md`, eles estão só listados aqui e não foram corrigidos.

1. ⚠️ **A validade não é conferida.** A data que vem do SACI aparece como texto e nada avisa quando ela já passou. Uma carteirinha vencida tem a mesma aparência de uma válida.
2. ⚠️ **A validade vem sempre do primeiro vínculo.** `getSaciData` usa `vinculacoes.first['data_validade']`. Quem tem mais de um vínculo (ex.: graduação e pós, ou aluno e servidor) pode ver a validade de outro vínculo, diferente do que aparece no cartão (`getUserBond()`).
3. ⚠️ **O QR salvo não expira e a tela principal não mostra a idade dele.** Sem internet, um QR antigo aparece para sempre. A data da última atualização só aparece na tela de informações.
4. **A "última atualização" fica vazia depois do login.** O login já busca o QR no SACI, mas só a tela da carteirinha grava `CarteirinhaLastUpdate`. Logo depois de entrar, a tela de informações mostra "—", mesmo havendo QR salvo.
5. **Algumas falhas do SACI não chegam ao Crashlytics.** Quando o SACI responde com status diferente de 200 (401, 500…) ou sem `content`, `getSaciData` devolve `[]` sem relatar. O `catch` do controller também não relata, porque supõe que o relato já foi feito no `getSaciData` (comentário sobre a issue #39). Assim, erros de autenticação ou de servidor do SACI não aparecem no console.
6. **`initialize()` roda duas vezes.** O construtor de `ExternalModulesServices` chama `initialize()` sem `await`, e o controller chama de novo. A cada abertura da carteirinha, o usuário do Crashlytics e a caixa de notificações são sincronizados outra vez.
7. **O botão ⟳ não dá retorno em dois casos.** Sem IdUFF, ou com uma atualização já em andamento, ele não faz nada e não mostra nada.
8. **`getSaciData` faz `json.decode` antes de olhar o status e decodifica o corpo duas vezes.** Uma página de erro em HTML vira `FormatException`. Isso é relatado, mas com um `reason` genérico.

---

## 4. Melhorias sugeridas

**Regra de negócio (precisa de aprovação antes, em commit separado):**
- Avisar quando a validade já passou (selo "Vencida" ou cor diferente no cartão).
- Escolher a validade do vínculo que aparece no cartão, e não do primeiro da lista.
- Mostrar "Atualizado em …" embaixo do QR e decidir se um QR muito antigo deve ganhar algum aviso.

**Técnicas e visuais (sem mudar regra):**
- Gravar a data da última atualização também quando o QR chega pelo login, por meio de um ponto na camada compartilhada, para não quebrar a independência dos módulos.
- Relatar no Crashlytics, com `reason` fixo, as respostas do SACI com status diferente de 200, e atualizar a nota da issue #39 no `CLAUDE.md`.
- Tirar a chamada a `initialize()` do construtor de `ExternalModulesServices`, ou evitar que ela rode duas vezes.
- Fazer o ⟳ dar retorno quando não houver IdUFF (ex.: `AppPopups.info`).
- Ligar o manual: `CarteirinhaHelp.url` ainda é `null` e o botão mostra "em construção".
- **Testes:** o módulo não tem nenhum. Bons candidatos: o controller (QR salvo enquanto o SACI falha, `silent`, sem usuário), `CarteirinhaLastUpdate` e widget tests dos estados "sem login", "QR indisponível" e "cartão completo".
- Injetar `ScreenProtectorService` por binding em vez de criar com `new` no controller.

---

## 5. Resumo

O módulo está organizado e já usa `AppBars` e `AppPopups`, traduções, Crashlytics e cache offline do QR. Ele funciona bem sem internet. Os pontos que mais pedem atenção são de **regra de negócio**: a validade não é conferida, vem sempre do primeiro vínculo e o QR salvo não tem idade visível. Também faltam **testes** e há uma lacuna nos relatos de erro do SACI.
