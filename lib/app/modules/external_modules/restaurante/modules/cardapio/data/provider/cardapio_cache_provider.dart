import 'dart:convert';

import 'package:hive/hive.dart';

import '../models/cardapio_documento.dart';
import '../models/sugestoes_cardapio.dart';

/// Cópia local do documento `cardapio/refeicoes` e de quando ele foi buscado.
class CardapioCache {
  final CardapioDocumento documento;

  /// Janela (`JanelaCardapio.id`) em que foi buscado.
  final String janela;
  final DateTime buscadoEm;

  /// Veio da coleção antiga `meals` (o documento novo ainda não existia).
  final bool legado;

  CardapioCache({
    required this.documento,
    required this.janela,
    required this.buscadoEm,
    required this.legado,
  });
}

/// Guarda no Hive o cardápio buscado e o histórico local do aluno. Tudo em
/// JSON, sem adapter, para não precisar de build_runner.
class CardapioCacheProvider {
  static const String _box = 'cardapio_cache';
  static const String _chaveCache = 'cache';
  static const String _chaveHistorico = 'historico';
  static const String _chaveSugestoes = 'sugestoes';
  static const String _chaveRascunho = 'rascunho';

  Future<Box> _abrir() => Hive.openBox(_box);

  Future<CardapioCache?> lerCache() async {
    final box = await _abrir();
    final raw = box.get(_chaveCache);
    if (raw is! String) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final janela = data['janela'] as String?;
    final buscadoEm = DateTime.tryParse(data['buscado_em']?.toString() ?? '');
    if (janela == null || buscadoEm == null) return null;
    return CardapioCache(
      documento: CardapioDocumento.fromMap(
          (data['documento'] as Map?)?.cast<String, dynamic>()),
      janela: janela,
      buscadoEm: buscadoEm,
      legado: data['legado'] == true,
    );
  }

  Future<void> salvarCache(CardapioCache cache) async {
    final box = await _abrir();
    await box.put(
      _chaveCache,
      _codificar({
        'documento': cache.documento.toMap(),
        'janela': cache.janela,
        'buscado_em': cache.buscadoEm.toIso8601String(),
        'legado': cache.legado,
      }),
    );
  }

  Future<CardapioDocumento> lerHistorico() async {
    final box = await _abrir();
    final raw = box.get(_chaveHistorico);
    if (raw is! String) return CardapioDocumento.vazio();
    return CardapioDocumento.fromMap(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> salvarHistorico(CardapioDocumento historico) async {
    final box = await _abrir();
    await box.put(_chaveHistorico, _codificar(historico.toMap()));
  }

  /// Sugestões salvas e quando foram buscadas no servidor.
  Future<({SugestoesCardapio sugestoes, DateTime buscadoEm})?>
      lerSugestoes() async {
    final box = await _abrir();
    final raw = box.get(_chaveSugestoes);
    if (raw is! String) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final buscadoEm = DateTime.tryParse(data['buscado_em']?.toString() ?? '');
    if (buscadoEm == null) return null;
    return (
      sugestoes: SugestoesCardapio.fromMap(
          (data['sugestoes'] as Map?)?.cast<String, dynamic>()),
      buscadoEm: buscadoEm,
    );
  }

  Future<void> salvarSugestoes(
      SugestoesCardapio sugestoes, DateTime buscadoEm) async {
    final box = await _abrir();
    await box.put(
      _chaveSugestoes,
      _codificar({
        'sugestoes': sugestoes.toMap(),
        'buscado_em': buscadoEm.toIso8601String(),
      }),
    );
  }

  /// Rascunho do formulário de nova refeição (campos digitados).
  Future<Map<String, dynamic>?> lerRascunho() async {
    final box = await _abrir();
    final raw = box.get(_chaveRascunho);
    if (raw is! String) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> salvarRascunho(Map<String, dynamic> rascunho) async {
    final box = await _abrir();
    await box.put(_chaveRascunho, _codificar(rascunho));
  }

  Future<void> apagarRascunho() async {
    final box = await _abrir();
    await box.delete(_chaveRascunho);
  }

  /// Valor que o JSON não conhece (ex.: Timestamp) vira texto em vez de
  /// derrubar o cache inteiro.
  static String _codificar(Object valor) =>
      jsonEncode(valor, toEncodable: (o) => o.toString());
}
