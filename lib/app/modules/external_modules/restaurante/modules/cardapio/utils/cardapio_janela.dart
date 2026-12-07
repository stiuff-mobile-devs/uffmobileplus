import '../data/models/campus_model.dart';
import '../data/models/cardapio_documento.dart';

/// Janela de busca automática do cardápio. O dia tem duas:
/// - **Almoço**: 00h00 às 14h59;
/// - **Jantar**: 15h00 às 23h59.
///
/// O app lê o documento `cardapio/refeicoes` no máximo uma vez por janela
/// (fora o botão Atualizar e a nova tentativa de [RegraBuscaCardapio]).
class JanelaCardapio {
  final DateTime dia;
  final TurnoRefeicao turno;

  const JanelaCardapio(this.dia, this.turno);

  factory JanelaCardapio.de(DateTime agora) => JanelaCardapio(
        DateTime(agora.year, agora.month, agora.day),
        TurnoRefeicao.daHora(agora),
      );

  /// Ex.: `2026-12-08_almoco`. É a mesma chave da refeição daquele turno.
  String get id => CardapioChave.de(dia, turno);
}

/// Decide quando buscar o cardápio no servidor. Tudo aqui é puro (recebe o
/// horário), para ser testado sem Firebase.
class RegraBuscaCardapio {
  RegraBuscaCardapio._();

  /// Intervalo mínimo entre novas tentativas automáticas, quando a refeição do
  /// turno do RU favorito ainda não foi publicada.
  static const Duration intervaloNovaTentativa = Duration(minutes: 30);

  /// Intervalo mínimo entre dois toques no botão Atualizar.
  static const Duration travaAtualizar = Duration(minutes: 1);

  /// Busca automática:
  /// - sem cache, ou cache de outra janela → busca;
  /// - mesma janela → só busca de novo se [faltaRefeicaoDoFavorito] e já
  ///   passou [intervaloNovaTentativa] desde a última busca.
  static bool deveBuscar({
    required DateTime agora,
    required String? janelaDoCache,
    required DateTime? buscadoEm,
    required bool faltaRefeicaoDoFavorito,
  }) {
    if (janelaDoCache == null || buscadoEm == null) return true;
    if (janelaDoCache != JanelaCardapio.de(agora).id) return true;
    // Relógio do aparelho voltou para antes da última busca: busca de novo
    // (a busca regrava `buscadoEm` com o horário atual).
    if (buscadoEm.isAfter(agora)) return true;
    return faltaRefeicaoDoFavorito &&
        agora.difference(buscadoEm) >= intervaloNovaTentativa;
  }

  /// O RU [sigla] serve o turno atual, o turno ainda não acabou e a refeição
  /// dele não está em [doc]. Sem RU favorito ([sigla] nulo), nunca falta.
  static bool faltaRefeicaoDoTurno({
    required CardapioDocumento doc,
    required String? sigla,
    required DateTime agora,
  }) {
    if (sigla == null || sigla.isEmpty) return false;
    final janela = JanelaCardapio.de(agora);
    final fim = Campus.fimDoTurno(sigla,
        almoco: janela.turno == TurnoRefeicao.almoco);
    if (fim == null) return false;
    final fimHoje =
        DateTime(agora.year, agora.month, agora.day, fim.hora, fim.minuto);
    if (!agora.isBefore(fimHoje)) return false;
    return !doc.contem(sigla, janela.id);
  }

  /// Quanto falta para o botão Atualizar liberar (zero se já liberou).
  static Duration restanteDaTrava(DateTime? ultimaAtualizacao, DateTime agora) {
    if (ultimaAtualizacao == null) return Duration.zero;
    final restante =
        ultimaAtualizacao.add(travaAtualizar).difference(agora);
    if (restante.isNegative || restante > travaAtualizar) return Duration.zero;
    return restante;
  }
}
