import 'package:http/http.dart';

/// Cliente HTTP que acrescenta [headers] (ex.: `Authorization`) a toda
/// requisição. [headers] pode ser alterado para trocar o token sem criar
/// outro cliente.
class AuthenticatedClient extends BaseClient {
  Map<String, String> headers;
  final Client client;

  AuthenticatedClient(this.headers, {Client? inner})
    : client = inner ?? Client();

  @override
  Future<StreamedResponse> send(BaseRequest request) {
    return client.send(request..headers.addAll(headers));
  }
}
