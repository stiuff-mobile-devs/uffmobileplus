# Relatório: módulo Escolha de Perfil (`choose_profile`)

**Local:** `lib/app/modules/internal_modules/choose_profile/` (bindings, controller, `ui/` e `utils/profile_options.dart`)
**Rota:** `Routes.CHOOSE_PROFILE` → `ChooseProfilePage` (bindings: `AuthIduffBindings`, `ChooseProfileBindings` e `UserDataBindings`)
**Quem abre:**
- login IdUFF, depois do sucesso;
- "Trocar matrícula" nas Configurações (`ask_selection: true`);
- deep link `profile` (agora também com `ask_selection`).

**Testes:** `test/choose_profile/profile_options_test.dart`

> **Atualização:** os problemas abaixo foram corrigidos depois deste relatório. Cada item da seção 3 diz o que aconteceu com ele.

---

## 1. O que ele faz

Depois do login IdUFF, descobre **quais vínculos o usuário tem na UFF** e deixa escolher com qual perfil usar o app. O perfil escolhido define a matrícula, o curso e os módulos que aparecem na Home.

1. **Atalho:** se já existe matrícula salva e ninguém pediu para escolher de novo, vai direto para a Home.
2. **Busca na UMM:** `UserUmmRepository.getUserData`, com limite de 20 s.
3. **Opções:** `ProfileOptions.fromUmm` (função pura) monta os perfis por tipo:
   - graduação, inclusive a "sem dados do curso";
   - pós;
   - técnico, docente, terceirizado e pós-doc.
4. **Um perfil só:** escolhe sozinho, para qualquer tipo, exceto quando veio do "Trocar matrícula", que sempre mostra a lista.
5. **Vários perfis:** lista sanfonada por tipo.
6. **A UMM falhou:** aviso na tela com **Recarregar** e **Entrar mesmo assim**.
7. **Nenhum vínculo reconhecido** (sem vínculo ativo, ou só tipos que o app não trata, como EAD): aviso **Vínculo não encontrado**, com **Reconectar**, o e-mail do atendimento para copiar e **Continuar**.
8. **Entrar mesmo assim / Continuar:** entra com o perfil **vínculo desconhecido** (`ProfileTypes.unknown_bond`), sem matrícula, e o app tenta a UMM de novo na próxima abertura. Vindo do "Trocar matrícula" com perfil já salvo, volta para a Home sem mudar o perfil.
9. **Erro ao gravar o perfil:** aviso com **Tentar de novo** e **Sair** (`BondActions.logoutIduff`).

**Perfil vínculo desconhecido:** vê os módulos públicos (o que o anônimo vê), a **Carteirinha** e o **Restaurante** (cardápio, pagar, recarregar, saldo/extrato), **sem a catraca** e sem preço de refeição exibido.

---

## 2. Casos de uso

| # | Situação | O que acontece |
|---|---|---|
| 1 | Primeiro login com um perfil só (qualquer tipo) | Escolhe sozinho e vai para a Home |
| 2 | Primeiro login com vários perfis | Lista por tipo |
| 3 | "Trocar matrícula" ou deep link `profile` | Lista, mesmo com um perfil só |
| 4 | Já tem matrícula salva | Vai direto para a Home |
| 5 | UMM fora do ar ou sem internet | Aviso com Recarregar e Entrar mesmo assim (sem logout) |
| 6 | Vínculo EAD, de tipo novo ou nenhum vínculo ativo | Aviso "Vínculo não encontrado" com Reconectar, e-mail do atendimento e Continuar |
| 7 | Entrou com vínculo desconhecido e abre o app de novo | Volta à Escolha de Perfil e tenta a UMM |
| 8 | Erro ao gravar o perfil | Tentar de novo ou Sair |

---

## 3. Erros e falhas encontrados

1. ✅ **"Atualizar" ou "Trocar matrícula" sem internet deslogavam.** Agora nenhuma falha da UMM desloga: aparece o aviso com Recarregar e Entrar mesmo assim.
2. ✅ **A graduação sem dados sumia quando havia outro perfil.** Agora aparece na lista com a matrícula do vínculo.
3. ✅ **A tela abria vazia com vínculo não reconhecido**, e o caso "nenhum vínculo ativo" deslogava. Os dois agora mostram o aviso "Vínculo não encontrado".
4. ✅ **A escolha automática de servidores estava comentada.** Foi reativada. No "Trocar matrícula", a lista aparece sempre.
5. ✅ **O logout deste módulo era diferente dos outros.** Saiu; o "Sair" usa `BondActions.logoutIduff()`, que encerra a sessão no servidor e limpa o perfil.
6. ✅ **O deep link `profile` não abria a escolha.** Agora passa `ask_selection`.
7. ✅ **Traduções duplicadas na binding.** Foram removidas. As chaves sem uso (`erro_carregar_dados_usuario*`, `nenhum_perfil_encontrado*`, `erro_salvar_dados_usuario_msg`) saíram dos JSONs.
8. ✅ **Pontos que quebravam com dados inesperados:**
   - o `onInit` não é mais `async`;
   - a tela não usa mais `!` com índice;
   - o acesso a `outerObject[1]` ficou seguro;
   - o salvamento não quebra mais com a lista de graduação vazia (`RangeError` em `matriculas[0]`).
9. ✅ **Uma falha ao gravar o perfil deslogava.** Agora pergunta: Tentar de novo ou Sair.
10. ⏳ **Futuro.** O token renova a cada chamada (ver `internal_modules/login/modules/iduff/relatorio_login_iduff.md`, item 1).
11. **Detalhes menores:**
    - ✅ `AuthIduffBindings` na rota;
    - ✅ as seções da lista viraram um construtor só;
    - ✅ o estado é reativo (`status`, `options`);
    - ⏳ os textos de status ("Ativo", "Cursando"…) continuam vindo crus da UMM.

**Achados no caminho (corrigidos):**
- **Grupos GDI apagados sem aviso.** Quando a busca dos grupos falhava (por exemplo, sem internet), `UmmService.getGdiGroups` devolvia uma lista vazia e o perfil era salvo **sem permissões**: um operador perdia a catraca. Agora a busca lança o erro e o salvamento mantém os grupos já salvos da mesma pessoa.
- **A busca da UMM não tinha limite de tempo.** Agora tem 20 s.

**Achado no caminho (corrigido com aprovação):**
- A lista `everyone` (módulos públicos) **não incluía o pós-doc** (`post_doc_researcher_student`), então ele não via os módulos públicos que o anônimo vê. Agora o pós-doc está em `everyone` e em `everyoneLogged`.

---

## 4. Tarefas futuras
- Token renovado a cada chamada (login IdUFF).
- Traduzir os status crus da UMM.
- Testes de widget da tela (avisos e lista).

---

## 5. Resumo

A Escolha de Perfil não desloga mais por erro passageiro. Quem passou pelo IdUFF sempre consegue entrar: com o perfil escolhido ou, se a UMM falhar ou não reconhecer o vínculo, com o perfil **vínculo desconhecido**, que mantém carteirinha e restaurante. Perfis que sumiam voltaram, a regra de escolha virou uma função pura com testes e o logout segue o padrão do app.
