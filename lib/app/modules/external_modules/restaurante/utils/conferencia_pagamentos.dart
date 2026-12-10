/// Trava da conferência de pagamentos no PagTesouro (`refreshPayments` do
/// SCTM), compartilhada pelas telas Pagar, Recarga e Saldo e extrato.
///
/// A conferência faz o SCTM consultar o PagTesouro e creditar as recargas já
/// pagas; a leitura do saldo sozinha só mostra o que o SCTM já tem. Para não
/// sobrecarregar o SCTM, ela roda no máximo uma vez a cada [intervalo] por
/// aparelho, somando as três telas.
class ConferenciaPagamentos {
  ConferenciaPagamentos._();

  static const Duration intervalo = Duration(seconds: 30);

  static DateTime? _ultima;

  /// Regra pura: pode conferir se nunca conferiu ou se já passou [intervalo].
  static bool podeConferirEm(DateTime? ultima, DateTime agora) =>
      ultima == null || agora.difference(ultima) >= intervalo;

  static bool podeConferir([DateTime? agora]) =>
      podeConferirEm(_ultima, agora ?? DateTime.now());

  /// Chame só quando a conferência foi de fato disparada.
  static void registrar([DateTime? agora]) =>
      _ultima = agora ?? DateTime.now();
}
