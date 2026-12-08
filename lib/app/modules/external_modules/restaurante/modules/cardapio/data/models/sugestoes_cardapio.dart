import 'meal_model.dart';

/// Campos do formulário que recebem sugestão. As duas saladas compartilham a
/// mesma lista.
enum CampoPrato {
  principal('main', temIngredientes: true),
  guarnicao('garnish', temIngredientes: true),
  acompanhamento('side', temIngredientes: true),
  salada('salad'),
  sobremesa('dessert');

  /// Chave no documento `cardapio/sugestoes`.
  final String chave;
  final bool temIngredientes;

  const CampoPrato(this.chave, {this.temIngredientes = false});
}

/// Conteúdo do documento `cardapio/sugestoes` (e do cache local):
///
/// ```
/// { pratos: { main: ["Frango assado", ...], salad: [...], ... },
///   ingredientes: { main: { "frango assado": "Frango, alho, ..." }, ... } }
/// ```
///
/// `pratos` cresce com `arrayUnion` a cada publicação; `ingredientes` guarda os
/// últimos ingredientes usados com cada prato (chave = nome normalizado).
class SugestoesCardapio {
  final Map<String, Set<String>> pratos;
  final Map<String, Map<String, String>> ingredientes;

  SugestoesCardapio({
    Map<String, Set<String>>? pratos,
    Map<String, Map<String, String>>? ingredientes,
  })  : pratos = pratos ?? {},
        ingredientes = ingredientes ?? {};

  factory SugestoesCardapio.fromMap(Map<String, dynamic>? data) {
    final s = SugestoesCardapio();
    final rawPratos = data?['pratos'];
    if (rawPratos is Map) {
      rawPratos.forEach((campo, lista) {
        if (lista is List) {
          s.pratos[campo.toString()] = lista
              .whereType<String>()
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toSet();
        }
      });
    }
    final rawIngr = data?['ingredientes'];
    if (rawIngr is Map) {
      rawIngr.forEach((campo, mapa) {
        if (mapa is Map) {
          s.ingredientes[campo.toString()] = {
            for (final e in mapa.entries)
              if (e.value is String) e.key.toString(): e.value as String,
          };
        }
      });
    }
    return s;
  }

  /// Monta as sugestões a partir de refeições já publicadas (usado uma vez,
  /// para criar o documento a partir da coleção `meals`).
  factory SugestoesCardapio.deRefeicoes(Iterable<MealModel> refeicoes) {
    final s = SugestoesCardapio();
    // Em ordem de criação, para os ingredientes mais recentes prevalecerem.
    final ordenadas = refeicoes.toList()
      ..sort((a, b) => (a.createdAt?.toString() ?? '')
          .compareTo(b.createdAt?.toString() ?? ''));
    ordenadas.forEach(s.adicionarRefeicao);
    return s;
  }

  Map<String, dynamic> toMap() => {
        'pratos': {
          for (final e in pratos.entries) e.key: e.value.toList()..sort(),
        },
        'ingredientes': ingredientes,
      };

  bool get isEmpty => pratos.values.every((p) => p.isEmpty);

  /// Inclui os pratos (e ingredientes) de uma refeição.
  void adicionarRefeicao(MealModel meal) {
    final c = contribuicao(meal);
    c.pratos.forEach((campo, lista) {
      pratos.putIfAbsent(campo, () => {}).addAll(lista);
    });
    c.ingredientes.forEach((campo, mapa) {
      ingredientes.putIfAbsent(campo, () => {}).addAll(mapa);
    });
  }

  /// Até [limite] pratos do [campo] que contêm [texto] (sem diferenciar
  /// maiúsculas nem acentos). Os que começam com o texto vêm primeiro. Não
  /// sugere o próprio texto já digitado.
  ///
  /// Campo vazio (acabou de tocar): todos os pratos já usados, em ordem
  /// alfabética, até [limiteVazio].
  List<String> filtrar(CampoPrato campo, String texto,
      {int limite = 8, int limiteVazio = 30}) {
    final busca = normalizar(texto);
    if (busca.isEmpty) {
      final vistos = <String>{};
      final todos = [
        for (final prato in pratos[campo.chave] ?? const <String>{})
          if (vistos.add(normalizar(prato))) prato,
      ]..sort((a, b) => normalizar(a).compareTo(normalizar(b)));
      return todos.take(limiteVazio).toList();
    }
    final vistos = <String>{};
    final comeca = <String>[];
    final contem = <String>[];
    for (final prato in pratos[campo.chave] ?? const <String>{}) {
      final n = normalizar(prato);
      if (n == busca || !vistos.add(n)) continue;
      if (n.startsWith(busca)) {
        comeca.add(prato);
      } else if (n.contains(busca)) {
        contem.add(prato);
      }
    }
    int ordem(String a, String b) => normalizar(a).compareTo(normalizar(b));
    comeca.sort(ordem);
    contem.sort(ordem);
    return [...comeca, ...contem].take(limite).toList();
  }

  /// Ingredientes usados da última vez com [prato], ou `null`.
  String? ingredientesDe(CampoPrato campo, String prato) {
    if (!campo.temIngredientes) return null;
    final texto = ingredientes[campo.chave]?[normalizar(prato)];
    return (texto == null || texto.trim().isEmpty) ? null : texto;
  }

  /// O que uma refeição acrescenta às sugestões (usado também para montar a
  /// gravação no Firestore).
  static ({
    Map<String, List<String>> pratos,
    Map<String, Map<String, String>> ingredientes,
  }) contribuicao(MealModel meal) {
    final pratos = <String, List<String>>{};
    final ingredientes = <String, Map<String, String>>{};

    void add(CampoPrato campo, String? nome, [String? ingr]) {
      final prato = nome?.trim() ?? '';
      if (prato.isEmpty || prato == '-') return;
      pratos.putIfAbsent(campo.chave, () => []).add(prato);
      final textoIngr = ingr?.trim() ?? '';
      final chave = normalizar(prato);
      if (campo.temIngredientes && textoIngr.isNotEmpty && chave.isNotEmpty) {
        ingredientes.putIfAbsent(campo.chave, () => {})[chave] = textoIngr;
      }
    }

    add(CampoPrato.principal, meal.main, meal.mainIngr);
    add(CampoPrato.guarnicao, meal.garnish, meal.garnishIngr);
    add(CampoPrato.acompanhamento, meal.side, meal.sideIngr);
    add(CampoPrato.salada, meal.salad1);
    add(CampoPrato.salada, meal.salad2);
    add(CampoPrato.sobremesa, meal.dessert);
    return (pratos: pratos, ingredientes: ingredientes);
  }

  static const _acentos = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };

  /// Minúsculas, sem acento e com espaços simples.
  static String normalizar(String texto) {
    final buffer = StringBuffer();
    for (final ch in texto.toLowerCase().trim().split('')) {
      buffer.write(_acentos[ch] ?? ch);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
  }
}
