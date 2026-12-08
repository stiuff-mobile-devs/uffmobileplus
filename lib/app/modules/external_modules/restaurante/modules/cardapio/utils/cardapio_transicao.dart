/// Chave da transição da coleção antiga `meals` para o documento único
/// `cardapio/refeicoes`.
///
/// - `true`: o app **lê da `meals`** as refeições de hoje em diante, mesmo
///   que o documento novo exista. Assim aparecem também as refeições que as
///   nutricionistas publicam pela versão antiga do app (que só grava na
///   `meals`). As gravações continuam indo para os dois lugares.
/// - `false`: o app lê só o documento `cardapio/refeicoes` (1 leitura). Use
///   quando todas as nutricionistas estiverem na versão nova.
///
/// ATENÇÃO: quando a lógica antiga for removida (fim da escrita dupla e da
/// leitura da `meals`), esta chave e todos os lugares que a usam também
/// devem sair. Ver `cardapio/relatorio_cardapio.md`, seção "Transição".
class CardapioTransicao {
  CardapioTransicao._();

  static const bool lerColecaoAntiga = true;
}
