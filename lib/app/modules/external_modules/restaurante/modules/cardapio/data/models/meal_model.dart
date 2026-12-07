class MealModel {
  dynamic date;
  String? campus;
  String? main;
  String? mainIngr;
  String? garnish;
  String? garnishIngr;
  String? side;
  String? sideIngr;
  String? salad1;
  String? salad2;
  String? dessert;
  String? observ;
  dynamic createdAt;
  String? createdBy;
  String? updatedBy;
  dynamic open;

  /// ID do documento na coleção `meals`.
  String? id;

  MealModel(
      {this.date,
      this.campus,
      this.main,
      this.mainIngr,
      this.garnish,
      this.garnishIngr,
      this.side,
      this.sideIngr,
      this.salad1,
      this.salad2,
      this.dessert,
      this.observ,
      this.createdAt,
      this.createdBy,
      this.updatedBy,
      this.open,
      this.id});

  /// Documento da coleção `meals`.
  MealModel.fromJson(Map<String, dynamic> json, String newId) {
    id = newId;
    _lerCampos(json);
    campus = json["campus"];
    open = json["open"];
    createdAt = (json["created_at"] ?? DateTime.now());
  }

  /// Refeição do documento único `cardapio/refeicoes` (ou do cache local).
  /// Quem está no documento está publicada (`open = 1`).
  MealModel.fromEntrada(Map<String, dynamic> json, String sigla) {
    id = json["meals_id"]?.toString();
    _lerCampos(json);
    campus = sigla;
    open = 1;
    createdAt = json["created_at"];
  }

  void _lerCampos(Map<String, dynamic> json) {
    date = json["date"];
    main = json["main"];
    mainIngr = json["main_ingr"];
    garnish = json["garnish"];
    garnishIngr = json["garnish_ingr"];
    side = json["side"];
    sideIngr = json["side_ingr"];
    salad1 = json["salad1"];
    salad2 = json["salad2"];
    dessert = json["dessert"];
    observ = json["observ"];
    createdBy = json["created_by"];
    updatedBy = json["updated_by"];
  }

  /// Cópia só do conteúdo (pratos e observação) para outro RU, data ou turno.
  /// Sem `id`: vira uma refeição nova.
  MealModel copiarConteudo({
    required dynamic date,
    required String? campus,
    String? createdBy,
  }) =>
      MealModel(
        date: date,
        campus: campus,
        main: main,
        mainIngr: mainIngr,
        garnish: garnish,
        garnishIngr: garnishIngr,
        side: side,
        sideIngr: sideIngr,
        salad1: salad1,
        salad2: salad2,
        dessert: dessert,
        observ: observ,
        createdBy: createdBy,
        open: 1,
      );

  /// Data e hora da refeição. Lança se `date` for inválido.
  DateTime get dataHora => DateTime.parse(date.toString());

  DateTime? get dataHoraOuNull =>
      date == null ? null : DateTime.tryParse(date.toString());

  /// Excluída na coleção `meals` é `open == 0`.
  bool get estaAberta => open != 0 && open != false;

  Map<String, dynamic> _campos() => {
        "date": date.toString(),
        "main": main,
        "main_ingr": mainIngr,
        "garnish": garnish,
        "garnish_ingr": garnishIngr,
        "side": side,
        "side_ingr": sideIngr,
        "salad1": salad1,
        "salad2": salad2,
        "dessert": dessert,
        "observ": observ,
      };

  /// Documento novo na coleção `meals`. `created_at` só é gravado aqui, na
  /// criação (antes era sobrescrito em toda atualização).
  Map<String, dynamic> toMealsJson({required DateTime criadoEm}) => {
        ..._campos(),
        "campus": campus,
        "open": 1,
        "created_at": criadoEm,
        if (createdBy != null) "created_by": createdBy,
        if (updatedBy != null) "updated_by": updatedBy,
      };

  /// Entrada do documento `cardapio/refeicoes`. Só tem texto (sem Timestamp),
  /// para poder ir direto para o cache local em JSON.
  Map<String, dynamic> toEntrada({
    required String? mealsId,
    DateTime? atualizadoEm,
  }) =>
      {
        ..._campos(),
        "meals_id": mealsId,
        "created_by": createdBy,
        "updated_by": updatedBy,
        if (createdAt != null) "created_at": _textoData(createdAt),
        if (atualizadoEm != null)
          "atualizado_em": atualizadoEm.toIso8601String(),
      };

  /// `created_at` pode vir como `DateTime`, `Timestamp` do Firestore ou texto.
  static String _textoData(dynamic valor) {
    if (valor is DateTime) return valor.toIso8601String();
    try {
      final DateTime convertido = (valor as dynamic).toDate();
      return convertido.toIso8601String();
    } catch (_) {
      return valor.toString();
    }
  }
}
