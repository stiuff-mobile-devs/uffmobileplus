import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/external_modules_services.dart';

import '../models/cardapio_documento.dart';
import '../models/meal_model.dart';
import '../models/sugestoes_cardapio.dart';
import '../../utils/cardapio_transicao.dart';

/// Acesso ao Firestore do cardápio (app `cardapio`, projeto cardapioru).
///
/// - `cardapio/refeicoes`: documento único com hoje e o futuro de todos os
///   RUs. É o que o app lê (1 leitura).
/// - `meals`: 1 documento por refeição. Continua recebendo toda publicação
///   (escrita dupla): é o histórico/auditoria e o que as versões antigas do
///   app leem.
class MealResource {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instanceFor(app: Firebase.app("cardapio"));
  final fb.FirebaseAuth _cardapioAuth =
      fb.FirebaseAuth.instanceFor(app: Firebase.app("cardapio"));

  DocumentReference<Map<String, dynamic>> get _documento =>
      _firestore.collection('cardapio').doc('refeicoes');

  CollectionReference<Map<String, dynamic>> get _meals =>
      _firestore.collection('meals');

  DocumentReference<Map<String, dynamic>> get _sugestoes =>
      _firestore.collection('cardapio').doc('sugestoes');

  String? _emailGoogle() {
    final cardapioEmail = _cardapioAuth.currentUser?.email?.trim();
    if (cardapioEmail != null && cardapioEmail.isNotEmpty) {
      return cardapioEmail;
    }
    if (Get.isRegistered<ExternalModulesServices>()) {
      final serviceEmail =
          Get.find<ExternalModulesServices>().getUserEmailGoogle()?.trim();
      if (serviceEmail != null && serviceEmail.isNotEmpty) return serviceEmail;
    }
    return null;
  }

  /// Busca o cardápio no **servidor** (nunca no cache do Firestore: sem
  /// internet, lança e o app continua com o cache próprio, tentando de novo
  /// na próxima abertura).
  ///
  /// Lê de `meals` só as refeições de hoje em diante (`legado: true`) quando
  /// [CardapioTransicao.lerColecaoAntiga] está ligada ou quando
  /// `cardapio/refeicoes` ainda não existe. O campo `date` é texto
  /// (`2026-12-08 11:15:00.000`), então a comparação por texto funciona.
  Future<({CardapioDocumento documento, bool legado})> buscar() async {
    const servidor = GetOptions(source: Source.server);
    // TRANSIÇÃO: sai junto com a lógica antiga (ver CardapioTransicao).
    if (!CardapioTransicao.lerColecaoAntiga) {
      final snapshot = await _documento.get(servidor);
      if (snapshot.exists) {
        return (
          documento: CardapioDocumento.fromMap(snapshot.data()),
          legado: false,
        );
      }
    }

    final hoje = CardapioChave.dia(DateTime.now());
    // `date` é texto: o limite '3' deixa de fora valores que não são datas
    // (ex.: "null"), que pela ordem de texto viriam depois de "2026-...".
    final query = await _meals
        .where('date', isGreaterThanOrEqualTo: hoje)
        .where('date', isLessThan: '3')
        .get(servidor);
    final meals =
        query.docs.map((doc) => MealModel.fromJson(doc.data(), doc.id)).toList();
    return (documento: CardapioDocumento.fromMeals(meals), legado: true);
  }

  /// Máximo de refeições lidas da `meals` para montar as sugestões na
  /// primeira vez (= máximo de leituras dessa montagem).
  static const int limiteMontagemSugestoes = 1000;

  /// Sugestões do formulário (só nutricionistas leem). Na primeira vez, se o
  /// documento ainda não existe, monta a partir das
  /// [limiteMontagemSugestoes] refeições mais recentes da `meals` (no máximo
  /// essa quantidade de leituras, uma vez só) e grava.
  Future<SugestoesCardapio> buscarSugestoes() async {
    const servidor = GetOptions(source: Source.server);
    final snapshot = await _sugestoes.get(servidor);
    if (snapshot.exists) return SugestoesCardapio.fromMap(snapshot.data());

    // `date` é texto `yyyy-MM-dd HH:mm...`: a ordem do texto é a da data.
    final todas = await _meals
        .orderBy('date', descending: true)
        .limit(limiteMontagemSugestoes)
        .get(servidor);
    final sugestoes = SugestoesCardapio.deRefeicoes(
        todas.docs.map((doc) => MealModel.fromJson(doc.data(), doc.id)));
    await _sugestoes.set(sugestoes.toMap(), SetOptions(merge: true));
    return sugestoes;
  }

  /// Grava tudo numa operação só (`WriteBatch`): ou tudo é salvo, ou nada.
  ///
  /// - [criar]: refeições novas (com `campus` e `date`). Cada uma vira um
  ///   documento novo em `meals` e uma entrada em `cardapio/refeicoes`. Sem
  ///   `createdBy`, recebe o e-mail de quem grava; com `createdBy` (edição),
  ///   recebe o e-mail em `updatedBy`.
  /// - [fechar]: documentos de `meals` (pelo `id`) marcados como excluídos
  ///   (`open = 0`).
  /// - [remover]: entradas apagadas de `cardapio/refeicoes`.
  /// - [atual]: documento atual (para apagar os dias passados).
  /// - [legado]: o documento novo ainda não existe; [atual] veio de `meals` e
  ///   é copiado inteiro para criá-lo.
  Future<void> gravar({
    List<MealModel> criar = const [],
    List<MealModel> fechar = const [],
    List<({String sigla, String chave})> remover = const [],
    required CardapioDocumento atual,
    required bool legado,
  }) async {
    final email = _emailGoogle();
    final agora = DateTime.now();
    final batch = _firestore.batch();
    final refeicoes = <String, Map<String, dynamic>>{};

    if (legado) {
      atual.refeicoes.forEach((sigla, ru) {
        refeicoes.putIfAbsent(sigla, () => {}).addAll(ru);
      });
    }

    for (final item in [...atual.chavesAntesDe(agora), ...remover]) {
      refeicoes.putIfAbsent(item.sigla, () => {})[item.chave] =
          FieldValue.delete();
    }

    for (final meal in fechar) {
      final id = meal.id;
      if (id == null || id.isEmpty) continue;
      batch.update(_meals.doc(id), {
        'open': 0,
        'updated_by': ?email,
        'updated_at': agora,
      });
    }

    for (final meal in criar) {
      final sigla = meal.campus;
      if (sigla == null || sigla.isEmpty) continue;
      if (meal.createdBy == null) {
        meal.createdBy = email;
      } else {
        meal.updatedBy = email;
      }
      meal.createdAt = agora;
      final ref = _meals.doc();
      batch.set(ref, meal.toMealsJson(criadoEm: agora));
      refeicoes.putIfAbsent(sigla, () => {})[CardapioChave.daRefeicao(meal)] =
          meal.toEntrada(mealsId: ref.id, atualizadoEm: agora);
    }

    _sugestoesDaGravacao(batch, criar);

    batch.set(
      _documento,
      {
        'atualizado_em': FieldValue.serverTimestamp(),
        'atualizado_por': ?email,
        'refeicoes': refeicoes,
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  /// Acrescenta às sugestões os pratos e ingredientes de [criar], na mesma
  /// gravação (1 escrita a mais por publicação).
  void _sugestoesDaGravacao(WriteBatch batch, List<MealModel> criar) {
    final pratos = <String, Set<String>>{};
    final ingredientes = <String, Map<String, String>>{};
    for (final meal in criar) {
      final c = SugestoesCardapio.contribuicao(meal);
      c.pratos.forEach((campo, lista) {
        pratos.putIfAbsent(campo, () => {}).addAll(lista);
      });
      c.ingredientes.forEach((campo, mapa) {
        ingredientes.putIfAbsent(campo, () => {}).addAll(mapa);
      });
    }
    if (pratos.isEmpty) return;
    batch.set(
      _sugestoes,
      {
        'pratos': {
          for (final e in pratos.entries)
            e.key: FieldValue.arrayUnion(e.value.toList()),
        },
        if (ingredientes.isNotEmpty) 'ingredientes': ingredientes,
      },
      SetOptions(merge: true),
    );
  }
}
