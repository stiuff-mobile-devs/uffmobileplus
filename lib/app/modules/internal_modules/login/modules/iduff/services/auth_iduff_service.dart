import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:uffmobileplus/app/config/secrets.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/modules/iduff/utils/auth_client.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/repository/user_data_repository.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';

enum KeycloakEnvironment { homologacao, production }

class OAuth2Info {
  String appId;
  String authUrl;
  String tokenUrl;
  AuthorizationServiceConfiguration authServiceConfig;

  OAuth2Info({
    required this.appId,
    required this.tokenUrl,
    required this.authUrl,
    required this.authServiceConfig,
  });
}

class AuthIduffService {
  final FlutterAppAuth appAuth;

  final UserDataRepository _userDataRepository;

  /// Cliente HTTP "cru", usado pelo [client] autenticado e pelo logout.
  final http.Client _httpClient;

  /// Limite da troca do código de autorização por tokens.
  final Duration _tokenTimeout;

  /// Cliente com `Authorization: Bearer <token>` usado nas APIs da UFF (ex.:
  /// SACI). É um só: a cada token novo só o cabeçalho muda, assim nenhum
  /// cliente fica aberto à toa e nenhuma requisição em andamento é cortada.
  AuthenticatedClient? client;

  late KeycloakEnvironment keycloakEnv;
  Map<KeycloakEnvironment, OAuth2Info> keycloakInfo = {
    KeycloakEnvironment.homologacao: OAuth2Info(
      appId: Secrets.homologacaoClientId,
      authUrl: Secrets.homologacaoAuthUrl,
      tokenUrl: Secrets.homologacaoTokenUrl,
      authServiceConfig: const AuthorizationServiceConfiguration(
        authorizationEndpoint: Secrets.homologacaoAuthUrl,
        tokenEndpoint: Secrets.homologacaoTokenUrl,
        endSessionEndpoint: Secrets.homologacaoLogoutUrl,
      ),
    ),
    KeycloakEnvironment.production: OAuth2Info(
      appId: Secrets.productionClientId,
      authUrl: Secrets.productionAuthUrl,
      tokenUrl: Secrets.productionTokenUrl,
      authServiceConfig: const AuthorizationServiceConfiguration(
        authorizationEndpoint: Secrets.productionAuthUrl,
        tokenEndpoint: Secrets.productionTokenUrl,
        endSessionEndpoint: Secrets.productionLogoutUrl,
      ),
    ),
  };

  /// Os parâmetros opcionais existem para os testes; no app ficam os reais.
  AuthIduffService({
    FlutterAppAuth? appAuth,
    UserDataRepository? userDataRepository,
    http.Client? httpClient,
    Duration tokenTimeout = const Duration(seconds: 30),
  }) : appAuth = appAuth ?? const FlutterAppAuth(),
       _userDataRepository = userDataRepository ?? UserDataRepository(),
       _httpClient = httpClient ?? http.Client(),
       _tokenTimeout = tokenTimeout {
    if (kReleaseMode) {
      keycloakEnv = KeycloakEnvironment.production;
    } else {
      keycloakEnv = KeycloakEnvironment.production;
    }
  }

  Future<AuthResult> authenticate() => authorize();

  Future<AuthResult> authorize() async {
    TokenResponse? tokenResponse;
    AuthorizationResponse? authorizationResponse;
    // A sessão salva só é apagada numa falha quando ela já estava morta
    // (refresh token recusado como expirado). Rede, tempo esgotado ou erro
    // no perfil mantêm a sessão para tentar de novo.
    bool sessionExpired = false;
    debugPrint("calling authorize");

    try {
      String? refreshToken = await _userDataRepository.getRefreshToken();

      //Troca o refresh token por um novo access token quando o atual expira, sem precisar fazer login completo novamente.

      if (refreshToken != null) {
        tokenResponse = await _getNewAccessToken(
          refreshToken,
          networkThrows: true,
        );
        sessionExpired = tokenResponse == null;
      }

      //Se nao tiver refresh token, ou se o refresh token ja tiver expirado, faz o login de novo
      if (tokenResponse == null) {
        debugPrint("Primeiro Acesso!");

        authorizationResponse = await _getAuthorization();

        bool accessTokenTimeOut = false;

        tokenResponse = await _getAccessToken(authorizationResponse).timeout(
          _tokenTimeout,
          onTimeout: () {
            accessTokenTimeOut = true;
            return null;
          },
        );
        if (tokenResponse == null) {
          return AuthResult.failed(
            accessTokenTimeOut
                ? IduffLoginFailure.timeout
                : IduffLoginFailure.tokenFailed,
            clearSession: sessionExpired,
          );
        }

        debugPrint("Passou pelo novo acesso");
      }
    } on FlutterAppAuthUserCancelledException catch (_) {
      // Usuário fechou a página do IdUFF: uso normal, sem relato.
      return AuthResult.failed(
        IduffLoginFailure.cancelled,
        clearSession: sessionExpired,
      );
    } on _AuthorizationOpenFailed catch (e) {
      CrashReporter.recordError(
        e.error,
        e.stack,
        reason: 'abrir tela de login iduff',
      );
      return AuthResult.failed(
        IduffLoginFailure.openFailed,
        clearSession: sessionExpired,
      );
    } catch (e, s) {
      if (isNetworkError(e)) {
        debugPrint("Login IdUFF sem internet: $e");
        return AuthResult.failed(
          IduffLoginFailure.network,
          clearSession: sessionExpired,
        );
      }
      CrashReporter.recordError(e, s, reason: 'autorizar login iduff');
      debugPrint("error on authorize: $e");
      return AuthResult.failed(
        IduffLoginFailure.unexpected,
        clearSession: sessionExpired,
      );
    }

    _setBearer(tokenResponse.accessToken);

    return _setInfo(tokenResponse, authorizationResponse);
  }

  /// Atualiza o token do [client] (cria o cliente na primeira vez).
  void _setBearer(String? accessToken) {
    final current = client;
    if (current == null) {
      client = AuthenticatedClient(
        {"Authorization": "Bearer $accessToken"},
        inner: _httpClient,
      );
    } else {
      current.headers["Authorization"] = "Bearer $accessToken";
    }
  }

  //Esta função é responsável por iniciar o processo de autenticação OAuth2 com o servidor Keycloak da UFF
  //Abre a tela de login e retorna a resposta de autorização.
  // Cancelamento e falta de rede sobem para o authorize() classificar; o
  // resto vira _AuthorizationOpenFailed (código 001).
  Future<AuthorizationResponse> _getAuthorization() async {
    try {
      return await appAuth.authorize(
        AuthorizationRequest(
          keycloakInfo[keycloakEnv]!.appId,
          Secrets.redirectUri,
          promptValues: ['login'],
          serviceConfiguration: keycloakInfo[keycloakEnv]!.authServiceConfig,
          scopes: Secrets.authScopes,
        ),
      );
    } on FlutterAppAuthUserCancelledException {
      rethrow;
    } catch (e, s) {
      if (isNetworkError(e)) rethrow;
      debugPrint("Erro no getAuthorization: $e");
      throw _AuthorizationOpenFailed(e, s);
    }
  }

  // Esta função é responsável por trocar o código de autorização recebido na etapa anterior por tokens de acesso e atualização
  Future<TokenResponse?> _getAccessToken(
    AuthorizationResponse authorizationResponse,
  ) async {
    TokenResponse? tokenResponse;
    try {
      tokenResponse = await appAuth.token(
        TokenRequest(
          keycloakInfo[keycloakEnv]!.appId,
          Secrets.redirectUri,
          authorizationCode: authorizationResponse.authorizationCode,
          codeVerifier: authorizationResponse.codeVerifier,
          nonce: authorizationResponse.nonce,
          serviceConfiguration: keycloakInfo[keycloakEnv]!.authServiceConfig,
          scopes: Secrets.authScopes,
        ),
      );

      return tokenResponse;
    } catch (e, s) {
      if (isNetworkError(e)) rethrow;
      CrashReporter.recordError(e, s, reason: 'trocar código por token iduff');
      debugPrint("Erro no getAccess: $e");
      return null;
    }
  }

  // Esta função tenta renovar o token de acesso usando o token de atualização armazenado
  //Renova automaticamente o access token usando o refresh token salvo, mantendo o usuário logado.
  Future<bool> refreshToken() async {
    TokenResponse? tokenResponse;
    String? refreshToken = await _userDataRepository.getRefreshToken();

    if (refreshToken == null) return false;

    tokenResponse = await _getNewAccessToken(refreshToken);

    if (tokenResponse == null) return false;

    // Essas linhas configuram o sistema para que todas as futuras chamadas às APIs da UFF sejam automaticamente autenticadas
    _setBearer(tokenResponse.accessToken);

    AuthResult authResult = await _setInfo(tokenResponse, null);
    return authResult.success;
  }

  Future<AuthResult> _setInfo(
    TokenResponse tokenResponse,
    AuthorizationResponse? authorizationResponse,
  ) async {
    try {
      Map<String, dynamic> userInfo = await getUserInfo(
        tokenResponse.accessToken,
      );

      final iduff = userInfo["preferred_username"]?.toString() ?? '';
      if (iduff.isEmpty) {
        throw const FormatException('userinfo sem preferred_username');
      }

      // Criar AuthIduffModel
      AuthIduffModel authInfo = AuthIduffModel(
        accessToken: tokenResponse.accessToken,
        refreshToken: tokenResponse.refreshToken,
        // Sem a data no retorno do servidor, salva sem ela (nada lê o campo).
        accessTokenExpiration: tokenResponse
            .accessTokenExpirationDateTime
            ?.millisecondsSinceEpoch,
        codeVerifier: authorizationResponse?.codeVerifier,
        authorizationCode: authorizationResponse?.authorizationCode,
        isLogged: true,
      );

      String photoUrl = _assemblePhotoUrlWithIduff(iduff);

      // Criar e salvar UserIduffModel
      UserIduffModel userAuth = UserIduffModel(
        iduff: iduff,
        fullName: userInfo["name"] ?? '-',
        email: userInfo["email"],
        photoUrl: photoUrl,
        registration: userInfo["registration"] ?? '-',
        vinculacao: userInfo["vinculacao"] ?? '-',
        authData: authInfo,
      );

      await _userDataRepository.saveUserIduffModel(userAuth);

      return const AuthResult.ok();
    } catch (e, s) {
      if (isNetworkError(e)) {
        debugPrint("Dados do login IdUFF sem internet: $e");
        return AuthResult.failed(IduffLoginFailure.network);
      }
      CrashReporter.recordError(e, s, reason: 'salvar dados do login iduff');
      debugPrint("Erro em Authorize: $e");
      return AuthResult.failed(IduffLoginFailure.profile);
    }
  }

  // Novo método para montar a URL da foto usando o iduff correto
  String _assemblePhotoUrlWithIduff(String iduff) {
    return "${Secrets.userPhotoBaseUrl}/$iduff";
  }

  // Esta função tenta renovar o token de acesso usando o token de atualização armazenado.
  // O plugin usa o código "token_failed" para qualquer falha de token,
  // inclusive falta de internet, e aqui isso vira null ("expirado"). Com
  // [networkThrows] (só no login manual), a falta de internet sobe como erro
  // para não ser confundida com sessão expirada e apagar a sessão salva.
  // getAccessToken()/tryLogin() continuam com o comportamento antigo.
  Future<TokenResponse?> _getNewAccessToken(
    String refreshToken, {
    bool networkThrows = false,
  }) async {
    TokenResponse? tokenResponse;
    try {
      tokenResponse = await appAuth.token(
        TokenRequest(
          keycloakInfo[keycloakEnv]!.appId,
          Secrets.redirectUri,
          grantType: 'refresh_token',
          refreshToken: refreshToken,
          authorizationCode: await _userDataRepository.getAuthorizationCode(),
          codeVerifier: await _userDataRepository.getCodeVerifier(),
          serviceConfiguration: keycloakInfo[keycloakEnv]!.authServiceConfig,
          scopes: Secrets.authScopes,
        ),
      );
    } on PlatformException catch (e) {
      if (networkThrows && isNetworkError(e)) rethrow;
      if (e.message ==
              "Failed to get token: [error: invalid_grant, description: Refresh token expired]" ||
          e.code == "token_failed") {
        return null;
      } else {
        rethrow;
      }
    }
    return tokenResponse;
  }

  Future<Map<String, dynamic>> getUserInfo(token) async {
    _setBearer(token);
    String baseUrl = Secrets.homologacaoBaseUrl;

    if (keycloakEnv == KeycloakEnvironment.production) {
      baseUrl = Secrets.productionBaseUrl;
    }

    try {
      Uri uri = Uri.https(baseUrl, Secrets.userInfoPath);
      http.Response response = await client!.get(uri);

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Failed to get UserInfo');
      }
    } catch (e) {
      debugPrint("Erro ao buscar user info: $e");
      // Mantém o tipo do erro de rede para quem chamou não relatar como bug.
      if (isNetworkError(e)) rethrow;
      throw Exception('Failed to get UserInfo');
    }
  }

  Future<bool> tryLogin() async {
    TokenResponse? tokenResponse;
    try {
      String? refreshToken = await _userDataRepository.getRefreshToken();

      if (refreshToken == null) return false;

      tokenResponse = await _getNewAccessToken(refreshToken);
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'renovar token iduff no login automático');
      return false;
    }

    if (tokenResponse == null) return false;

    AuthResult authResult = await _setInfo(tokenResponse, null);

    return authResult.success;
  }

  Future<String?> getAccessToken() async {
    // Tenta renovar o token, se possível
    await refreshToken();
    // Busca o access token salvo no UserIduffController
    return await _userDataRepository.getAccessToken();
  }

  /// Encerra a sessão no servidor do IdUFF (Keycloak), invalidando o refresh
  /// token salvo. Chame com `await` **antes** de apagar os dados locais: a
  /// espera é só a leitura do token no aparelho; o envio ao servidor segue
  /// em segundo plano. Nunca lança.
  Future<void> endServerSession() async {
    String? refreshToken;
    try {
      refreshToken = await _userDataRepository.getRefreshToken();
    } catch (e, s) {
      CrashReporter.recordError(
        e,
        s,
        reason: 'ler token para encerrar sessão iduff',
      );
      return;
    }
    unawaited(revokeRefreshToken(refreshToken));
  }

  /// Pede ao Keycloak para encerrar a sessão do [refreshToken]. Nunca lança:
  /// sem internet ou com o servidor fora, só registra no log.
  Future<void> revokeRefreshToken(String? refreshToken) async {
    try {
      final logoutUrl =
          keycloakInfo[keycloakEnv]!.authServiceConfig.endSessionEndpoint;
      if (refreshToken == null || refreshToken.isEmpty || logoutUrl == null) {
        return;
      }
      final response = await _httpClient
          .post(
            Uri.parse(logoutUrl),
            body: {
              'client_id': keycloakInfo[keycloakEnv]!.appId,
              'refresh_token': refreshToken,
            },
          )
          .timeout(const Duration(seconds: 5));
      // 400 costuma ser sessão que já tinha expirado: nada a encerrar.
      if (response.statusCode >= 300 && response.statusCode != 400) {
        throw HttpException(
          'Logout iduff respondeu ${response.statusCode}',
        );
      }
    } catch (e, s) {
      if (isNetworkError(e)) {
        debugPrint("Logout IdUFF no servidor sem internet: $e");
        return;
      }
      CrashReporter.recordError(
        e,
        s,
        reason: 'encerrar sessão iduff no servidor',
      );
      debugPrint("Erro ao encerrar sessão IdUFF no servidor: $e");
    }
  }
}

/// Falha de rede (sem internet, servidor inalcançável ou lento), inclusive as
/// que o `flutter_appauth` devolve como `FlutterAppAuthPlatformException`.
@visibleForTesting
bool isNetworkError(Object e) {
  if (e is SocketException ||
      e is TimeoutException ||
      e is HandshakeException ||
      e is http.ClientException) {
    return true;
  }
  if (e is FlutterAppAuthPlatformException) {
    final d = e.platformErrorDetails;
    // Android: AuthorizationException.GeneralErrors.NETWORK_ERROR (tipo 0,
    // código 3). iOS: OIDErrorCodeNetworkError (-5) no domínio geral, que o
    // plugin manda no campo `type`.
    if (d.type == '0' && d.code == '3') return true;
    if (d.type == 'org.openid.appauth.general' && d.code == '-5') return true;
  }
  return false;
}

/// Falha ao abrir a página de login do IdUFF (não é cancelamento nem rede).
class _AuthorizationOpenFailed implements Exception {
  final Object error;
  final StackTrace stack;
  _AuthorizationOpenFailed(this.error, this.stack);
}

/// Por que o login IdUFF não concluiu. O código (quando há) aparece para o
/// usuário e ajuda o suporte; mantenha o significado de cada número.
enum IduffLoginFailure {
  /// Usuário fechou a página do IdUFF.
  cancelled(null),

  /// Sem internet ou IdUFF inalcançável.
  network(null),

  /// A página de login do IdUFF não abriu.
  openFailed('001'),

  /// O IdUFF não trocou o código de autorização pelos tokens.
  tokenFailed('002'),

  /// Erro não previsto.
  unexpected('003'),

  /// Os dados do perfil (userinfo) não vieram ou não foram salvos.
  profile('004'),

  /// O IdUFF demorou demais na troca do código pelos tokens.
  timeout('005');

  const IduffLoginFailure(this.code);

  final String? code;
}

class AuthResult {
  final bool success;
  final IduffLoginFailure? failure;

  /// A sessão salva já estava morta: apagar os dados do IdUFF na falha.
  final bool clearSession;

  const AuthResult.ok() : success = true, failure = null, clearSession = false;

  const AuthResult.failed(this.failure, {this.clearSession = false})
    : success = false;
}
