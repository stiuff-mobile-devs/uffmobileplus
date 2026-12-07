import 'meal_model.dart';

/// Turno de uma refeição. Almoço é qualquer horário antes das 15h.
enum TurnoRefeicao {
  almoco,
  jantar;

  static TurnoRefeicao daHora(DateTime data) =>
      data.hour < 15 ? TurnoRefeicao.almoco : TurnoRefeicao.jantar;
}

/// Chave de uma refeição dentro de um RU no documento `cardapio/refeicoes`:
/// `yyyy-MM-dd_almoco` ou `yyyy-MM-dd_jantar`.
class CardapioChave {
  CardapioChave._();

  static String dia(DateTime data) =>
      '${data.year.toString().padLeft(4, '0')}-'
      '${data.month.toString().padLeft(2, '0')}-'
      '${data.day.toString().padLeft(2, '0')}';

  static String de(DateTime data, [TurnoRefeicao? turno]) =>
      '${dia(data)}_${(turno ?? TurnoRefeicao.daHora(data)).name}';

  /// Dia (`yyyy-MM-dd`) de uma chave.
  static String diaDaChave(String chave) => chave.split('_').first;

  static String daRefeicao(MealModel meal) => de(meal.dataHora);
}

/// Conteúdo do documento único `cardapio/refeicoes` (e do cache local):
///
/// ```
/// { refeicoes: { gr: { "2026-12-08_almoco": {...campos da refeição} }, pv: {...} } }
/// ```
///
/// Cada refeição guarda os mesmos campos da coleção `meals` (snake_case), mais
/// `meals_id` (o documento correspondente em `meals`, usado na escrita dupla) e
/// `atualizado_em`. Refeição excluída não fica no documento: a chave some.
class CardapioDocumento {
  /// sigla do RU → chave → campos.
  final Map<String, Map<String, Map<String, dynamic>>> refeicoes;

  CardapioDocumento(this.refeicoes);

  CardapioDocumento.vazio() : refeicoes = {};

  /// Lê o mapa vindo do Firestore ou do cache. Campos que não forem mapa são
  /// ignorados, para um documento malformado não derrubar a tela.
  factory CardapioDocumento.fromMap(Map<String, dynamic>? data) {
    final result = <String, Map<String, Map<String, dynamic>>>{};
    final raw = data?['refeicoes'];
    if (raw is Map) {
      raw.forEach((sigla, porChave) {
        if (porChave is! Map) return;
        final ru = <String, Map<String, dynamic>>{};
        porChave.forEach((chave, campos) {
          if (campos is Map) {
            ru[chave.toString()] = Map<String, dynamic>.from(campos);
          }
        });
        if (ru.isNotEmpty) result[sigla.toString()] = ru;
      });
    }
    return CardapioDocumento(result);
  }

  /// Monta o documento a partir de refeições da coleção antiga `meals`
  /// (usado enquanto `cardapio/refeicoes` ainda não existe). Refeições
  /// excluídas (`open == 0`) ficam de fora; se houver duas no mesmo RU e
  /// turno, fica a criada por último.
  factory CardapioDocumento.fromMeals(List<MealModel> meals) {
    final doc = CardapioDocumento.vazio();
    // Data inválida (ex.: "null") é ignorada: antes derrubava a busca inteira.
    final ordenadas = meals
        .where((m) =>
            m.estaAberta && m.campus != null && m.dataHoraOuNull != null)
        .toList()
      ..sort((a, b) => _criadoEm(a).compareTo(_criadoEm(b)));
    for (final meal in ordenadas) {
      doc.refeicoes.putIfAbsent(meal.campus!, () => {})[
              CardapioChave.daRefeicao(meal)] =
          meal.toEntrada(mealsId: meal.id);
    }
    return doc;
  }

  Map<String, dynamic> toMap() => {'refeicoes': refeicoes};

  bool get isEmpty => refeicoes.values.every((ru) => ru.isEmpty);

  Map<String, dynamic>? entrada(String sigla, String chave) =>
      refeicoes[sigla]?[chave];

  bool contem(String sigla, String chave) => entrada(sigla, chave) != null;

  /// Refeições de um RU, em ordem de data.
  List<MealModel> doRu(String sigla) {
    final ru = refeicoes[sigla];
    if (ru == null) return [];
    final list = ru.entries
        .map((e) => MealModel.fromEntrada(e.value, sigla))
        .where((m) => m.dataHoraOuNull != null)
        .toList()
      ..sort((a, b) => a.dataHora.compareTo(b.dataHora));
    return list;
  }

  /// Chaves de dias anteriores a [hoje], por RU. São apagadas do documento a
  /// cada publicação, para ele só ter hoje e o futuro.
  List<({String sigla, String chave})> chavesAntesDe(DateTime hoje) {
    final limite = CardapioChave.dia(hoje);
    return [
      for (final ru in refeicoes.entries)
        for (final chave in ru.value.keys)
          if (CardapioChave.diaDaChave(chave).compareTo(limite) < 0)
            (sigla: ru.key, chave: chave),
    ];
  }

  /// Junta [outro] neste documento (o de [outro] prevalece). Usado no
  /// histórico local.
  void mesclar(CardapioDocumento outro) {
    outro.refeicoes.forEach((sigla, ru) {
      refeicoes.putIfAbsent(sigla, () => {}).addAll(ru);
    });
  }

  void removerAntesDe(DateTime desde) {
    for (final item in chavesAntesDe(desde)) {
      refeicoes[item.sigla]?.remove(item.chave);
    }
    refeicoes.removeWhere((_, ru) => ru.isEmpty);
  }

  static String _criadoEm(MealModel m) => m.createdAt?.toString() ?? '';
}
