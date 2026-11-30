import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/um_infos_service.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/repository/uniteve_repository.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/utils/uniteve_version.dart';

/// Tela de informações da Unitevê (botão "?"): História, Contato, última
/// atualização dos vídeos, manual e versões.
class UniteveInfoController extends GetxController {
  final UniteveRepository _repository = Get.find<UniteveRepository>();

  // Começa em true para a tela abrir em "…", não em "nunca atualizado".
  final RxBool isLoading = true.obs;

  /// Quando os vídeos salvos foram buscados no YouTube (null = nunca).
  final Rxn<DateTime> lastUpdate = Rxn<DateTime>();

  final String moduleVersion = UniteveVersion.current;

  String get appVersion => Get.isRegistered<UmInfosService>()
      ? Get.find<UmInfosService>().version.value
      : '';

  // O controller nasce durante o build da tela; a carga fica no onReady.
  @override
  void onReady() {
    super.onReady();
    refreshAll();
  }

  /// Lê só o que está salvo no aparelho (não gasta cota do YouTube).
  Future<void> refreshAll() async {
    isLoading.value = true;
    try {
      lastUpdate.value = (await _repository.readCached()).updatedAt;
    } finally {
      isLoading.value = false;
    }
  }

  /// "30/11/2026 às 14:32", ou null se nunca foi atualizado.
  String? get lastUpdateText {
    final d = lastUpdate.value?.toLocal();
    if (d == null) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return 'utv_info_atualizado_em'.trParams({
      'data': '${two(d.day)}/${two(d.month)}/${d.year}',
      'hora': '${two(d.hour)}:${two(d.minute)}',
    });
  }
}
