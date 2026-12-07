import '../data/models/campus_model.dart';
import '../data/models/cardapio_documento.dart';
import '../data/models/meal_model.dart';

/// Regras puras da publicação de refeições pelo formulário.
class CardapioPublicacao {
  CardapioPublicacao._();

  /// Horário gravado em cada refeição (é por ele que o app sabe o turno):
  /// almoço 11h15 no Gragoatá e 12h00 nos outros; jantar 17h00.
  static DateTime horario(DateTime dia, TurnoRefeicao turno, String sigla) {
    if (turno == TurnoRefeicao.almoco) {
      return sigla == 'gr'
          ? DateTime(dia.year, dia.month, dia.day, 11, 15)
          : DateTime(dia.year, dia.month, dia.day, 12, 0);
    }
    return DateTime(dia.year, dia.month, dia.day, 17, 0);
  }

  /// O RU serve o turno (ex.: Reitoria, Veterinária e HUAP não têm jantar).
  static bool ruServe(String sigla, TurnoRefeicao turno) =>
      Campus.fimDoTurno(sigla, almoco: turno == TurnoRefeicao.almoco) != null;

  /// Uma refeição por RU × dia × turno, com o [conteudo] informado. Pula as
  /// combinações que o RU não serve. Ordem: dia, turno, RU.
  static List<MealModel> expandir(
    MealModel conteudo, {
    required List<String> siglas,
    required List<DateTime> dias,
    required List<TurnoRefeicao> turnos,
  }) {
    final diasOrdenados = [...dias]..sort();
    final turnosOrdenados = [...turnos]..sort((a, b) => a.index - b.index);
    return [
      for (final dia in diasOrdenados)
        for (final turno in turnosOrdenados)
          for (final sigla in siglas)
            if (ruServe(sigla, turno))
              conteudo.copiarConteudo(
                date: horario(dia, turno, sigla),
                campus: sigla,
              ),
    ];
  }
}
