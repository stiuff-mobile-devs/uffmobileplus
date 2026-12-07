import 'dart:async';
import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:hive/hive.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';

import '../utils/cardapio_admin_cache.dart';

/// Diz se o usuário é nutricionista (pode escrever o cardápio).
///
/// A fonte é o custom claim `cardapio_admin` do Firebase Auth do cardapioru,
/// gravado pela Cloud Function `syncCardapioClaims` a partir do grupo Google
/// das nutricionistas (ver `firebase/cardapio/README.md`). As regras do
/// Firestore usam o mesmo claim, então este serviço só decide o que mostrar:
/// quem não tem o claim não consegue gravar, mesmo fora do app.
///
/// O resultado fica no Hive por 90 dias ([CardapioAdminCache]). Ao abrir o
/// formulário de publicar, a verificação é sempre refeita.
class CardapioClaimsService {
  static const String _box = 'cardapio_admin';
  static const String _chave = 'cache';
  static const String _claim = 'cardapio_admin';
  static const Duration _limite = Duration(seconds: 20);

  fb.FirebaseAuth get _cardapioAuth =>
      fb.FirebaseAuth.instanceFor(app: Firebase.app('cardapio'));

  fb.FirebaseAuth get _uffMobileAuth =>
      fb.FirebaseAuth.instanceFor(app: Firebase.app('uffmobileplus'));

  FirebaseFunctions get _functions => FirebaseFunctions.instanceFor(
        app: Firebase.app('cardapio'),
        region: 'us-central1',
      );

  /// `true` se é nutricionista. Sem login Google, `false` sem chamar nada.
  ///
  /// Com [forcar], ignora o cache (usado ao abrir o formulário). Se a
  /// verificação falhar (sem internet, função fora do ar), vale o último
  /// resultado salvo da mesma conta; sem ele, `false`.
  Future<bool> ehNutricionista({bool forcar = false}) async {
    final usuario = _cardapioAuth.currentUser;
    final email = usuario?.email;
    if (usuario == null || email == null || email.trim().isEmpty) {
      return false;
    }

    final cache = await _lerCache();
    final agora = DateTime.now();
    if (!forcar &&
        cache != null &&
        cache.valePara(
          email: email,
          agora: agora,
          ultimoLogin: usuario.metadata.lastSignInTime,
        )) {
      return cache.nutricionista;
    }

    try {
      final resultado = await _sincronizar(usuario).timeout(_limite);
      await _salvarCache(CardapioAdminCache(
        email: CardapioAdminCache.normalizar(email),
        nutricionista: resultado,
        verificadoEm: DateTime.now(),
      ));
      return resultado;
    } catch (e, s) {
      CrashReporter.recordError(e, s,
          reason: 'verificar nutricionista do cardápio');
      final mesmaConta = cache != null &&
          CardapioAdminCache.normalizar(cache.email) ==
              CardapioAdminCache.normalizar(email);
      return mesmaConta && cache.nutricionista;
    }
  }

  /// Chama a função e lê o claim do token renovado.
  Future<bool> _sincronizar(fb.User usuarioCardapio) async {
    final usuarioUff = _uffMobileAuth.currentUser;
    if (usuarioUff == null) {
      throw StateError('sem login no Firebase uffmobileplus');
    }
    final idToken = await usuarioUff.getIdToken();
    if (idToken == null) throw StateError('token do uffmobileplus nulo');

    await _functions
        .httpsCallable('syncCardapioClaims')
        .call<Map<String, dynamic>>({'idToken': idToken});

    // Renova o token do cardapio para ele passar a ter o claim novo (é esse
    // token que o Firestore envia nas gravações).
    final resultado = await usuarioCardapio.getIdTokenResult(true);
    return resultado.claims?[_claim] == true;
  }

  /// Última verificação salva (tela "?"), ou `null`.
  Future<CardapioAdminCache?> ultimoResultado() => _lerCache();

  Future<CardapioAdminCache?> _lerCache() async {
    try {
      final box = await Hive.openBox(_box);
      final raw = box.get(_chave);
      if (raw is! String) return null;
      return CardapioAdminCache.fromMap(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (e, s) {
      CrashReporter.recordError(e, s,
          reason: 'ler cache de nutricionista do cardápio');
      return null;
    }
  }

  Future<void> _salvarCache(CardapioAdminCache cache) async {
    try {
      final box = await Hive.openBox(_box);
      await box.put(_chave, jsonEncode(cache.toMap()));
    } catch (e, s) {
      CrashReporter.recordError(e, s,
          reason: 'salvar cache de nutricionista do cardápio');
    }
  }
}
