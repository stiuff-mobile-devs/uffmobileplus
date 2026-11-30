import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/modules/iduff/services/auth_iduff_service.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/repository/user_data_repository.dart';

/// Repositório falso: só o que o AuthIduffService usa.
class _FakeRepo implements UserDataRepository {
  _FakeRepo({this.refreshToken});

  String? refreshToken;
  UserIduffModel? saved;

  @override
  Future<String?> getRefreshToken() async => refreshToken;

  @override
  Future<String?> getAuthorizationCode() async => null;

  @override
  Future<String?> getCodeVerifier() async => null;

  @override
  Future<void> saveUserIduffModel(UserIduffModel userAuth) async {
    saved = userAuth;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// FlutterAppAuth falso: cada teste diz o que authorize/token fazem.
class _FakeAppAuth implements FlutterAppAuth {
  _FakeAppAuth({this.onAuthorize, this.onRefresh, this.onExchange});

  Future<AuthorizationResponse> Function()? onAuthorize;
  Future<TokenResponse> Function()? onRefresh;
  Future<TokenResponse> Function()? onExchange;

  int authorizeCalls = 0;

  @override
  Future<AuthorizationResponse> authorize(AuthorizationRequest request) {
    authorizeCalls++;
    return onAuthorize!();
  }

  @override
  Future<TokenResponse> token(TokenRequest request) {
    return request.grantType == 'refresh_token' ? onRefresh!() : onExchange!();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TokenResponse _token({DateTime? expiration}) => TokenResponse(
  'access',
  'refresh-novo',
  expiration ?? DateTime(2030),
  null,
  'Bearer',
  null,
  null,
);

const _authorization = AuthorizationResponse(
  authorizationCode: 'code',
  codeVerifier: 'verifier',
);

FlutterAppAuthPlatformException _appAuthError({
  required String type,
  required String code,
}) => FlutterAppAuthPlatformException(
  code: 'token_failed',
  message: 'falha',
  platformErrorDetails: FlutterAppAuthPlatformErrorDetails(
    type: type,
    code: code,
  ),
);

/// Erro de rede como o Android manda (tipo 0, código 3).
final _androidNetworkError = _appAuthError(type: '0', code: '3');

/// Token recusado pelo servidor (refresh expirado).
final _expiredError = PlatformException(code: 'token_failed', message: 'x');

http.Client _userInfoOk([Map<String, dynamic>? body]) => MockClient(
  (_) async => http.Response(
    jsonEncode(
      body ??
          {
            'preferred_username': 'fulano',
            'name': 'Fulano',
            'email': 'fulano@id.uff.br',
          },
    ),
    200,
  ),
);

void main() {
  group('isNetworkError', () {
    test('reconhece erros de rede', () {
      expect(isNetworkError(const SocketException('x')), isTrue);
      expect(isNetworkError(TimeoutException('x')), isTrue);
      expect(isNetworkError(http.ClientException('x')), isTrue);
      expect(isNetworkError(_androidNetworkError), isTrue);
      expect(
        isNetworkError(
          _appAuthError(type: 'org.openid.appauth.general', code: '-5'),
        ),
        isTrue,
      );
    });

    test('não confunde outros erros com rede', () {
      expect(isNetworkError(_expiredError), isFalse);
      expect(isNetworkError(_appAuthError(type: '2', code: '2002')), isFalse);
      expect(isNetworkError(Exception('x')), isFalse);
    });
  });

  group('authorize', () {
    test('login completo com sucesso salva os dados', () async {
      final repo = _FakeRepo();
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(
          onAuthorize: () async => _authorization,
          onExchange: () async => _token(),
        ),
        userDataRepository: repo,
        httpClient: _userInfoOk(),
      );

      final result = await service.authorize();

      expect(result.success, isTrue);
      expect(repo.saved?.iduff, 'fulano');
      expect(service.client?.headers['Authorization'], 'Bearer access');
    });

    test('usuário fecha a página do IdUFF: cancelado', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(
          onAuthorize: () async => throw FlutterAppAuthUserCancelledException(
            code: 'authorize_failed',
            platformErrorDetails: FlutterAppAuthPlatformErrorDetails(),
          ),
        ),
        userDataRepository: _FakeRepo(),
        httpClient: _userInfoOk(),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.cancelled);
      expect(result.clearSession, isFalse);
    });

    test('sem internet ao renovar: mantém a sessão e não abre o navegador',
        () async {
      final appAuth = _FakeAppAuth(
        onRefresh: () async => throw _androidNetworkError,
      );
      final service = AuthIduffService(
        appAuth: appAuth,
        userDataRepository: _FakeRepo(refreshToken: 'refresh-salvo'),
        httpClient: _userInfoOk(),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.network);
      expect(result.clearSession, isFalse);
      expect(appAuth.authorizeCalls, 0);
    });

    test('sessão expirada e depois cancelado: apaga a sessão morta', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(
          onRefresh: () async => throw _expiredError,
          onAuthorize: () async => throw FlutterAppAuthUserCancelledException(
            code: 'authorize_failed',
            platformErrorDetails: FlutterAppAuthPlatformErrorDetails(),
          ),
        ),
        userDataRepository: _FakeRepo(refreshToken: 'refresh-salvo'),
        httpClient: _userInfoOk(),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.cancelled);
      expect(result.clearSession, isTrue);
    });

    test('página do IdUFF não abre: código 001', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(
          onAuthorize: () async => throw _appAuthError(type: '1', code: '9'),
        ),
        userDataRepository: _FakeRepo(),
        httpClient: _userInfoOk(),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.openFailed);
      expect(result.failure?.code, '001');
    });

    test('troca do código falha: código 002', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(
          onAuthorize: () async => _authorization,
          onExchange: () async => throw _appAuthError(type: '2', code: '2002'),
        ),
        userDataRepository: _FakeRepo(),
        httpClient: _userInfoOk(),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.tokenFailed);
      expect(result.failure?.code, '002');
    });

    test('IdUFF demora na troca do código: código 005', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(
          onAuthorize: () async => _authorization,
          onExchange: () => Completer<TokenResponse>().future,
        ),
        userDataRepository: _FakeRepo(),
        httpClient: _userInfoOk(),
        tokenTimeout: const Duration(milliseconds: 10),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.timeout);
      expect(result.failure?.code, '005');
    });

    test('userinfo com erro: código 004 e mantém a sessão', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(onRefresh: () async => _token()),
        userDataRepository: _FakeRepo(refreshToken: 'refresh-salvo'),
        httpClient: MockClient((_) async => http.Response('erro', 500)),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.profile);
      expect(result.failure?.code, '004');
      expect(result.clearSession, isFalse);
    });

    test('userinfo sem preferred_username: código 004', () async {
      final repo = _FakeRepo(refreshToken: 'refresh-salvo');
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(onRefresh: () async => _token()),
        userDataRepository: repo,
        httpClient: _userInfoOk({'name': 'Sem login'}),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.profile);
      expect(repo.saved, isNull);
    });

    test('userinfo sem internet: aviso de rede', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(onRefresh: () async => _token()),
        userDataRepository: _FakeRepo(refreshToken: 'refresh-salvo'),
        httpClient: MockClient(
          (_) async => throw http.ClientException('sem rede'),
        ),
      );

      final result = await service.authorize();

      expect(result.failure, IduffLoginFailure.network);
      expect(result.clearSession, isFalse);
    });

    test('token sem data de expiração não quebra o login', () async {
      final repo = _FakeRepo(refreshToken: 'refresh-salvo');
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(
          onRefresh: () async => TokenResponse(
            'access',
            'refresh-novo',
            null,
            null,
            'Bearer',
            null,
            null,
          ),
        ),
        userDataRepository: repo,
        httpClient: _userInfoOk(),
      );

      final result = await service.authorize();

      expect(result.success, isTrue);
      expect(repo.saved?.authData?.accessTokenExpiration, isNull);
    });

    test('um só cliente HTTP: novo token só troca o cabeçalho', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(onRefresh: () async => _token()),
        userDataRepository: _FakeRepo(refreshToken: 'refresh-salvo'),
        httpClient: _userInfoOk(),
      );

      await service.authorize();
      final first = service.client;
      await service.authorize();

      expect(identical(service.client, first), isTrue);
    });
  });

  group('logout no servidor', () {
    test('envia client_id e refresh_token ao endpoint de logout', () async {
      http.Request? sent;
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(),
        userDataRepository: _FakeRepo(),
        httpClient: MockClient((request) async {
          sent = request;
          return http.Response('', 204);
        }),
      );

      await service.revokeRefreshToken('refresh-salvo');

      expect(sent?.method, 'POST');
      expect(
        sent?.url.toString(),
        service
            .keycloakInfo[service.keycloakEnv]!
            .authServiceConfig
            .endSessionEndpoint,
      );
      expect(sent?.bodyFields['refresh_token'], 'refresh-salvo');
      expect(
        sent?.bodyFields['client_id'],
        service.keycloakInfo[service.keycloakEnv]!.appId,
      );
    });

    test('sem internet não lança', () async {
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(),
        userDataRepository: _FakeRepo(),
        httpClient: MockClient(
          (_) async => throw http.ClientException('sem rede'),
        ),
      );

      await expectLater(service.revokeRefreshToken('refresh-salvo'), completes);
    });

    test('sem token salvo não chama o servidor', () async {
      var calls = 0;
      final service = AuthIduffService(
        appAuth: _FakeAppAuth(),
        userDataRepository: _FakeRepo(),
        httpClient: MockClient((_) async {
          calls++;
          return http.Response('', 204);
        }),
      );

      await service.endServerSession();
      await service.revokeRefreshToken(null);

      expect(calls, 0);
    });
  });
}
