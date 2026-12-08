import 'dart:convert';

/// Exceção de situação de um RU, definida por uma nutricionista: vale até
/// [ate] e, depois disso, o RU volta a seguir o horário.
class ExcecaoRu {
  final bool aberto;
  final String? motivo;
  final DateTime ate;

  const ExcecaoRu({required this.aberto, required this.ate, this.motivo});
}

/// Situação que a tela mostra.
typedef SituacaoRu = ({bool aberto, String? motivo, bool excecao});

/// Regras puras da situação aberto/fechado dos RUs.
///
/// O parâmetro `ru_situacao` do Remote Config (projeto cardapioru) é um JSON:
/// `{ "gr": { "situacao": "fechado", "motivo": "...", "ate": "2026-12-10T23:59:00-03:00" } }`.
/// RU sem entrada (ou com a exceção vencida) segue o horário.
class RuSituacaoRegras {
  RuSituacaoRegras._();

  static const List<String> siglas = ['gr', 'pv', 're', 've', 'hu'];

  /// Lê o JSON. Entradas inválidas são ignoradas; JSON quebrado = nenhuma
  /// exceção (todos os RUs no horário).
  static Map<String, ExcecaoRu> lerJson(String? texto) {
    if (texto == null || texto.trim().isEmpty) return const {};
    try {
      final dados = jsonDecode(texto);
      if (dados is! Map) return const {};
      final resultado = <String, ExcecaoRu>{};
      dados.forEach((sigla, valor) {
        if (valor is! Map || !siglas.contains(sigla)) return;
        final situacao = valor['situacao'];
        final ate = DateTime.tryParse(valor['ate']?.toString() ?? '');
        if (ate == null || (situacao != 'aberto' && situacao != 'fechado')) {
          return;
        }
        final motivo = valor['motivo']?.toString().trim();
        resultado[sigla.toString()] = ExcecaoRu(
          aberto: situacao == 'aberto',
          ate: ate,
          motivo: (motivo == null || motivo.isEmpty) ? null : motivo,
        );
      });
      return resultado;
    } catch (_) {
      return const {};
    }
  }

  /// Situação efetiva: exceção válida (com [ExcecaoRu.ate] no futuro) vence;
  /// sem ela, [pelHorario] (o `Campus.isActive` de quem chama).
  static SituacaoRu efetiva({
    required String sigla,
    required DateTime agora,
    required Map<String, ExcecaoRu> excecoes,
    required bool pelHorario,
  }) {
    final excecao = excecoes[sigla];
    if (excecao != null && agora.isBefore(excecao.ate)) {
      return (aberto: excecao.aberto, motivo: excecao.motivo, excecao: true);
    }
    return (aberto: pelHorario, motivo: null, excecao: false);
  }
}
