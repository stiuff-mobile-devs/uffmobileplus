import '../models/cardapio_documento.dart';
import '../models/meal_model.dart';
import '../models/sugestoes_cardapio.dart';
import '../provider/cardapio_cache_provider.dart';
import '../provider/meal_resource.dart';

/// Junta o Firestore ([MealResource]) e o cache local
/// ([CardapioCacheProvider]). Os erros sobem para o `CardapioService`, que
/// decide o que mostrar.
class RestaurantRepository {
  final MealResource _remoto;
  final CardapioCacheProvider _local;

  RestaurantRepository({MealResource? remoto, CardapioCacheProvider? local})
      : _remoto = remoto ?? MealResource(),
        _local = local ?? CardapioCacheProvider();

  Future<({CardapioDocumento documento, bool legado})> buscarNoServidor() =>
      _remoto.buscar();

  Future<void> gravar({
    List<MealModel> criar = const [],
    List<MealModel> fechar = const [],
    List<({String sigla, String chave})> remover = const [],
    required CardapioDocumento atual,
    required bool legado,
  }) =>
      _remoto.gravar(
        criar: criar,
        fechar: fechar,
        remover: remover,
        atual: atual,
        legado: legado,
      );

  Future<SugestoesCardapio> buscarSugestoesNoServidor() =>
      _remoto.buscarSugestoes();

  Future<({SugestoesCardapio sugestoes, DateTime buscadoEm})?>
      lerSugestoesLocais() => _local.lerSugestoes();

  Future<void> salvarSugestoesLocais(
          SugestoesCardapio sugestoes, DateTime buscadoEm) =>
      _local.salvarSugestoes(sugestoes, buscadoEm);

  Future<Map<String, dynamic>?> lerRascunho() => _local.lerRascunho();

  Future<void> salvarRascunho(Map<String, dynamic> rascunho) =>
      _local.salvarRascunho(rascunho);

  Future<void> apagarRascunho() => _local.apagarRascunho();

  Future<CardapioCache?> lerCache() => _local.lerCache();

  Future<void> salvarCache(CardapioCache cache) => _local.salvarCache(cache);

  Future<CardapioDocumento> lerHistorico() => _local.lerHistorico();

  Future<void> salvarHistorico(CardapioDocumento historico) =>
      _local.salvarHistorico(historico);
}
