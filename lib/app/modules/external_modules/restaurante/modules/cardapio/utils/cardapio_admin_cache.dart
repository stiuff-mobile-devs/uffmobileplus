/// Resultado salvo da verificação de nutricionista (custom claim
/// `cardapio_admin`). Guarda só sim/não, o e-mail e a data: nunca a lista de
/// membros do grupo.
class CardapioAdminCache {
  /// Por quanto tempo o resultado vale para mostrar os botões de admin.
  static const Duration validade = Duration(days: 90);

  final String email;
  final bool nutricionista;
  final DateTime verificadoEm;

  const CardapioAdminCache({
    required this.email,
    required this.nutricionista,
    required this.verificadoEm,
  });

  static String normalizar(String email) => email.trim().toLowerCase();

  Map<String, dynamic> toMap() => {
        'email': email,
        'nutricionista': nutricionista,
        'verificado_em': verificadoEm.toIso8601String(),
      };

  static CardapioAdminCache? fromMap(Map<String, dynamic>? map) {
    final email = map?['email'];
    final verificadoEm =
        DateTime.tryParse(map?['verificado_em']?.toString() ?? '');
    if (email is! String || verificadoEm == null) return null;
    return CardapioAdminCache(
      email: email,
      nutricionista: map?['nutricionista'] == true,
      verificadoEm: verificadoEm,
    );
  }

  /// O resultado salvo ainda vale para [email]:
  /// - é da mesma conta;
  /// - tem menos de [validade];
  /// - a pessoa não entrou de novo com o Google depois da verificação
  ///   ([ultimoLogin]). Sair e entrar de novo força uma nova verificação
  ///   (ex.: nutricionista recém-adicionada ao grupo).
  bool valePara({
    required String email,
    required DateTime agora,
    DateTime? ultimoLogin,
  }) {
    if (normalizar(this.email) != normalizar(email)) return false;
    if (verificadoEm.isAfter(agora)) return false; // relógio voltou
    if (agora.difference(verificadoEm) >= validade) return false;
    if (ultimoLogin != null && ultimoLogin.isAfter(verificadoEm)) return false;
    return true;
  }
}
