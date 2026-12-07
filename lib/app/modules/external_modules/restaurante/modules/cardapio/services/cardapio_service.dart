import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uffmobileplus/app/data/services/app_analytics.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';

import '../data/models/campus_model.dart';
import '../data/models/cardapio_documento.dart';
import '../data/models/meal_model.dart';
import '../data/models/sugestoes_cardapio.dart';
import '../data/provider/cardapio_cache_provider.dart';
import '../data/repository/restaurant_repository.dart';
import '../utils/cardapio_janela.dart';
import '../utils/cardapio_transicao.dart';

/// Resultado de uma carga do cardápio.
enum CardapioCarga {
  /// Usou o que já estava no aparelho (sem leitura no Firestore).
  cache,

  /// Buscou no servidor.
  atualizado,

  /// O botão Atualizar ainda está na trava de 1 minuto.
  travado,

  /// Falhou, mas há cardápio salvo no aparelho.
  falhaComCache,

  /// Falhou e não há nada salvo.
  falhaSemDados,
}

/// Fonte única do cardápio para a Home e para o módulo.
///
/// Lê o documento `cardapio/refeicoes` no máximo uma vez por janela (ver
/// [RegraBuscaCardapio]) e guarda no Hive; o resto do tempo, tudo vem do
/// aparelho. Também guarda o histórico local (7 dias) e faz as gravações das
/// nutricionistas.
class CardapioService extends GetxService {
  CardapioService(this._repository);

  final RestaurantRepository _repository;

  /// Quantos dias o histórico local guarda.
  static const int diasDeHistorico = 7;

  /// Tempo máximo de uma gravação. Sem internet, o Firestore guarda a
  /// gravação e envia depois, mas a tela não pode ficar presa esperando.
  static const Duration limiteGravacao = Duration(seconds: 15);

  /// `SharedPreferences` do RU favorito (nome, ex.: "Gragoatá").
  static const String chaveRuFavorito = 'default_restaurant';

  /// Cardápio de hoje e do futuro de todos os RUs.
  final Rx<CardapioDocumento> documento = CardapioDocumento.vazio().obs;

  /// Último toque no botão Atualizar (para a trava de 1 minuto).
  final Rxn<DateTime> ultimaAtualizacaoManual = Rxn<DateTime>();

  final RxBool carregando = false.obs;

  /// Quando o cardápio foi buscado no servidor pela última vez (tela "?").
  DateTime? get buscadoEm => _buscadoEm;

  /// Sugestões do formulário são relidas do servidor no máximo a cada 12 h
  /// (só nutricionistas leem; entre uma e outra, as publicações do próprio
  /// aparelho já entram no cache local).
  static const Duration validadeSugestoes = Duration(hours: 12);

  CardapioDocumento _historico = CardapioDocumento.vazio();
  SugestoesCardapio? _sugestoes;
  DateTime? _sugestoesBuscadasEm;
  String? _janela;
  DateTime? _buscadoEm;
  bool _legado = false;

  Future<void>? _leituraLocal;
  Future<CardapioCarga>? _buscaEmAndamento;

  /// Lê o cardápio salvo no aparelho (sem ir ao servidor), para a tela
  /// mostrar algo antes da busca.
  Future<void> lerCacheLocal() => _garantirCacheLocal();

  /// Carrega o cache e o histórico do Hive (uma vez só).
  Future<void> _garantirCacheLocal() => _leituraLocal ??= _lerCacheLocal();

  Future<void> _lerCacheLocal() async {
    try {
      final cache = await _repository.lerCache();
      if (cache != null) {
        documento.value = cache.documento;
        _janela = cache.janela;
        _buscadoEm = cache.buscadoEm;
        _legado = cache.legado;
        // TRANSIÇÃO (sai com CardapioTransicao): o cache veio do documento
        // novo, mas a chave manda ler da `meals`. Força uma busca agora.
        if (CardapioTransicao.lerColecaoAntiga && !cache.legado) {
          _janela = null;
        }
      }
      _historico = await _repository.lerHistorico();
    } catch (e, s) {
      // Cache corrompido: segue sem ele (a próxima busca regrava).
      CrashReporter.recordError(e, s, reason: 'ler cache do cardápio');
    }
  }

  /// Nome do RU favorito (ex.: "Gragoatá"), ou `null`. A Home escuta para
  /// atualizar o card quando ele muda (sem a tela de RUs conhecer a Home).
  final RxnString ruFavorito = RxnString();

  /// Lê o RU favorito salvo e atualiza [ruFavorito].
  Future<String?> nomeFavorito() async {
    final prefs = await SharedPreferences.getInstance();
    final nome = prefs.getString(chaveRuFavorito);
    ruFavorito.value = (nome == null || nome.isEmpty) ? null : nome;
    return ruFavorito.value;
  }

  Future<void> definirFavorito(String nome) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chaveRuFavorito, nome);
    ruFavorito.value = nome;
  }

  /// Sigla do RU favorito, ou `null` se não foi escolhido.
  Future<String?> siglaFavorita() async {
    final nome = await nomeFavorito();
    if (nome == null) return null;
    final sigla = Campus.getSigla(nome);
    return sigla.isEmpty ? null : sigla;
  }

  /// Carga automática (Home e abertura do cardápio): só vai ao servidor se a
  /// regra das janelas mandar.
  Future<CardapioCarga> carregar() async {
    await _garantirCacheLocal();
    final agora = DateTime.now();
    final favorito = await siglaFavorita();
    final buscar = RegraBuscaCardapio.deveBuscar(
      agora: agora,
      janelaDoCache: _janela,
      buscadoEm: _buscadoEm,
      faltaRefeicaoDoFavorito: RegraBuscaCardapio.faltaRefeicaoDoTurno(
        doc: documento.value,
        sigla: favorito,
        agora: agora,
      ),
    );
    if (!buscar) return CardapioCarga.cache;
    return _buscar();
  }

  /// Quanto falta para o botão Atualizar liberar.
  Duration restanteDaTrava() => RegraBuscaCardapio.restanteDaTrava(
      ultimaAtualizacaoManual.value, DateTime.now());

  /// Botão Atualizar: sempre busca, exceto dentro da trava de 1 minuto.
  Future<CardapioCarga> atualizar({String? sigla}) async {
    if (restanteDaTrava() > Duration.zero) return CardapioCarga.travado;
    ultimaAtualizacaoManual.value = DateTime.now();
    unawaited(AppAnalytics.logEvent(
      'cardapio_atualizar',
      parameters: {if (sigla != null && sigla.isNotEmpty) 'ru': sigla},
    ));
    await _garantirCacheLocal();
    return _buscar();
  }

  /// Junta chamadas simultâneas (Home e cardápio abrindo juntos) numa busca só.
  Future<CardapioCarga> _buscar() {
    return _buscaEmAndamento ??=
        _buscarNoServidor().whenComplete(() => _buscaEmAndamento = null);
  }

  Future<CardapioCarga> _buscarNoServidor() async {
    carregando.value = true;
    try {
      final resultado = await _repository.buscarNoServidor();
      final agora = DateTime.now();
      documento.value = resultado.documento;
      _legado = resultado.legado;
      _janela = JanelaCardapio.de(agora).id;
      _buscadoEm = agora;
      await _salvarLocal(resultado.documento, agora);
      return CardapioCarga.atualizado;
    } catch (e, s) {
      // Sem internet não vira issue (filtro do CrashReporter).
      CrashReporter.recordError(e, s, reason: 'buscar cardápio no servidor');
      debugPrint('Erro ao buscar o cardápio: $e');
      return documento.value.isEmpty
          ? CardapioCarga.falhaSemDados
          : CardapioCarga.falhaComCache;
    } finally {
      carregando.value = false;
    }
  }

  Future<void> _salvarLocal(CardapioDocumento doc, DateTime agora) async {
    try {
      await _repository.salvarCache(CardapioCache(
        documento: doc,
        janela: _janela!,
        buscadoEm: agora,
        legado: _legado,
      ));
      _historico
        ..mesclar(doc)
        ..removerAntesDe(_inicioDoHistorico(agora));
      await _repository.salvarHistorico(_historico);
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'salvar cache do cardápio');
    }
  }

  static DateTime _inicioDoHistorico(DateTime agora) =>
      DateTime(agora.year, agora.month, agora.day - diasDeHistorico);

  /// Refeições de hoje e do futuro do RU, em ordem de data.
  List<MealModel> refeicoesDoRu(String sigla) => documento.value.doRu(sigla);

  /// Refeições dos últimos [diasDeHistorico] dias (antes de hoje) que este
  /// aparelho já recebeu, da mais recente para a mais antiga.
  Future<List<MealModel>> historicoDoRu(String sigla) async {
    await _garantirCacheLocal();
    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);
    final inicio = _inicioDoHistorico(agora);
    return _historico
        .doRu(sigla)
        .where((m) =>
            m.dataHora.isBefore(hoje) && !m.dataHora.isBefore(inicio))
        .toList()
        .reversed
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Formulário das nutricionistas: sugestões, copiar e rascunho.
  // ---------------------------------------------------------------------------

  /// Sugestões de pratos e ingredientes. Usa o cache local por até
  /// [validadeSugestoes]; se o servidor falhar, fica com o que tiver (ou
  /// vazio). Nunca lança.
  Future<SugestoesCardapio> sugestoes({bool forcar = false}) async {
    if (_sugestoes == null) {
      try {
        final local = await _repository.lerSugestoesLocais();
        _sugestoes = local?.sugestoes;
        _sugestoesBuscadasEm = local?.buscadoEm;
      } catch (e, s) {
        CrashReporter.recordError(e, s, reason: 'ler sugestões do cardápio');
      }
    }
    final agora = DateTime.now();
    final buscadoEm = _sugestoesBuscadasEm;
    final valido = buscadoEm != null &&
        !buscadoEm.isAfter(agora) &&
        agora.difference(buscadoEm) < validadeSugestoes;
    if (!forcar && valido && _sugestoes != null) return _sugestoes!;

    try {
      final remotas = await _repository
          .buscarSugestoesNoServidor()
          .timeout(limiteGravacao);
      _sugestoes = remotas;
      _sugestoesBuscadasEm = agora;
      await _repository.salvarSugestoesLocais(remotas, agora);
    } catch (e, s) {
      CrashReporter.recordError(e, s,
          reason: 'buscar sugestões do cardápio no servidor');
    }
    return _sugestoes ?? SugestoesCardapio();
  }

  Future<void> _acrescentarSugestoes(List<MealModel> publicadas) async {
    final atual = _sugestoes;
    if (atual == null || publicadas.isEmpty) return;
    publicadas.forEach(atual.adicionarRefeicao);
    try {
      await _repository.salvarSugestoesLocais(
          atual, _sugestoesBuscadasEm ?? DateTime.now());
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'salvar sugestões do cardápio');
    }
  }

  /// Refeições que dá para copiar no formulário: as publicadas (hoje e
  /// futuro) e o histórico local, de todos os RUs, sem repetir o mesmo
  /// cardápio. Da mais recente para a mais antiga. Não lê o servidor.
  Future<List<MealModel>> refeicoesParaCopiar({int limite = 30}) async {
    await _garantirCacheLocal();
    final todas = <MealModel>[
      for (final sigla in {
        ...documento.value.refeicoes.keys,
        ..._historico.refeicoes.keys,
      }) ...[
        ...documento.value.doRu(sigla),
        ..._historico.doRu(sigla),
      ],
    ]..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    final vistos = <String>{};
    final resultado = <MealModel>[];
    for (final meal in todas) {
      final assinatura = [
        meal.main,
        meal.garnish,
        meal.side,
        meal.salad1,
        meal.salad2,
        meal.dessert,
      ].map((t) => SugestoesCardapio.normalizar(t ?? '')).join('|');
      if (vistos.add(assinatura)) resultado.add(meal);
      if (resultado.length >= limite) break;
    }
    return resultado;
  }

  Future<Map<String, dynamic>?> lerRascunho() async {
    try {
      return await _repository.lerRascunho();
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'ler rascunho do cardápio');
      return null;
    }
  }

  Future<void> salvarRascunho(Map<String, dynamic> rascunho) async {
    try {
      await _repository.salvarRascunho(rascunho);
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'salvar rascunho do cardápio');
    }
  }

  Future<void> apagarRascunho() async {
    try {
      await _repository.apagarRascunho();
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'apagar rascunho do cardápio');
    }
  }

  // ---------------------------------------------------------------------------
  // Gravações das nutricionistas. Lançam em caso de erro ou de tempo esgotado
  // (TimeoutException); quem chama mostra o aviso.
  // ---------------------------------------------------------------------------

  /// Publica refeições novas. Se já existir refeição no mesmo RU e turno, ela
  /// é substituída (a antiga é fechada em `meals`).
  Future<void> publicar(List<MealModel> novas) async {
    await _garantirCacheLocal();
    final fechar = <MealModel>[];
    for (final meal in novas) {
      final existente = documento.value
          .entrada(meal.campus ?? '', CardapioChave.daRefeicao(meal));
      final id = existente?['meals_id']?.toString();
      if (id != null) fechar.add(MealModel(id: id));
    }
    await _gravar(criar: novas, fechar: fechar);
  }

  /// Troca o conteúdo das [selecionadas] por [conteudo], mantendo RU, data e
  /// autor de cada uma. Tudo numa gravação só: se falhar, nada muda.
  Future<void> editar(List<MealModel> selecionadas, MealModel conteudo) async {
    await _garantirCacheLocal();
    final novas = [
      for (final antiga in selecionadas)
        conteudo.copiarConteudo(
          date: antiga.date,
          campus: antiga.campus,
          createdBy: antiga.createdBy,
        ),
    ];
    final remover = [
      for (final antiga in selecionadas)
        if (antiga.campus != null)
          (sigla: antiga.campus!, chave: CardapioChave.daRefeicao(antiga)),
    ];
    await _gravar(criar: novas, fechar: selecionadas, remover: remover);
  }

  Future<void> excluir(List<MealModel> refeicoes) async {
    await _garantirCacheLocal();
    final remover = [
      for (final meal in refeicoes)
        if (meal.campus != null)
          (sigla: meal.campus!, chave: CardapioChave.daRefeicao(meal)),
    ];
    await _gravar(fechar: refeicoes, remover: remover);
  }

  Future<void> _gravar({
    List<MealModel> criar = const [],
    List<MealModel> fechar = const [],
    List<({String sigla, String chave})> remover = const [],
  }) async {
    // Garante que o documento de sugestões já foi criado a partir da `meals`
    // antes da primeira publicação (senão a publicação o criaria só com os
    // pratos dela).
    if (criar.isNotEmpty) await sugestoes();
    await _repository
        .gravar(
          criar: criar,
          fechar: fechar,
          remover: remover,
          atual: documento.value,
          legado: _legado,
        )
        .timeout(limiteGravacao);
    await _acrescentarSugestoes(criar);
    // Relê para a nutricionista ver o resultado (só admins gravam: custo
    // desprezível). Não conta para a trava do botão Atualizar.
    await _buscar();
  }
}
