import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Ponto único do Firebase Analytics (app `[DEFAULT]`, projeto uff-mobile-plus).
///
/// Serve para contar uso (ex.: quantas vezes um botão é tocado), o que o
/// Crashlytics não faz. Os eventos aparecem no console em Analytics → Eventos
/// (com atraso de algumas horas) e na hora em Analytics → DebugView.
///
/// Regras:
/// - Nome do evento em `snake_case`, até 40 caracteres, sem dados pessoais.
/// - Parâmetros só com valores fixos ou de poucas opções (ex.: sigla do RU),
///   nunca ids, e-mails, matrículas ou textos livres.
/// - Uma falha aqui nunca pode atrapalhar a tela: os erros são engolidos.
class AppAnalytics {
  AppAnalytics._();

  static Future<void> logEvent(
    String name, {
    Map<String, Object>? parameters,
  }) async {
    try {
      await FirebaseAnalytics.instance
          .logEvent(name: name, parameters: parameters);
    } catch (e) {
      // Métrica é acessória: não relata ao Crashlytics nem avisa o usuário.
      debugPrint('AppAnalytics: falha ao registrar "$name": $e');
    }
  }
}
