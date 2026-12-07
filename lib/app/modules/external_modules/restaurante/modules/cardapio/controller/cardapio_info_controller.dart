import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/data/services/external_modules_services.dart';
import 'package:uffmobileplus/app/data/services/um_infos_service.dart';

import '../services/cardapio_claims_service.dart';
import '../services/cardapio_service.dart';
import 'google_groups_controller.dart';

/// Tela de informações do cardápio (botão "?"): conta Google, permissão de
/// nutricionista, situação do cardápio no aparelho, manual e versão. Não lê
/// o cardápio no servidor.
class CardapioInfoController extends GetxController {
  final ExternalModulesServices _externos = Get.find<ExternalModulesServices>();
  final CardapioService _cardapio = Get.find<CardapioService>();
  final CardapioClaimsService _claims = Get.find<CardapioClaimsService>();
  final CardapioGoogleGroupsController _admin =
      Get.find<CardapioGoogleGroupsController>();

  final RxBool carregando = true.obs;
  final RxBool googleAtivo = false.obs;
  final RxnString googleEmail = RxnString();

  /// Data da última verificação de nutricionista salva no aparelho.
  final Rxn<DateTime> verificadoEm = Rxn<DateTime>();
  final RxBool verificandoNutricionista = false.obs;

  /// `true` só para nutricionistas (a seção só aparece para elas).
  Rx<bool?> get nutricionista => _admin.isAdmin;

  DateTime? get cardapioBuscadoEm => _cardapio.buscadoEm;

  String get versaoApp => Get.isRegistered<UmInfosService>()
      ? Get.find<UmInfosService>().version.value
      : '';

  Future<void> atualizarTudo() async {
    // Chamado no initState da tela: espera o quadro atual antes de mexer em
    // Rx (evita "setState() called during build").
    await Future<void>.delayed(Duration.zero);
    carregando.value = true;
    try {
      await _cardapio.lerCacheLocal();
      googleAtivo.value = await _externos.hasActiveGoogleBond();
      final email = _externos.getUserEmailGoogle();
      googleEmail.value = (email == null || email.isEmpty) ? null : email;
      verificadoEm.value = (await _claims.ultimoResultado())?.verificadoEm;
    } catch (e, s) {
      CrashReporter.recordError(e, s,
          reason: 'carregar informações do cardápio');
    } finally {
      carregando.value = false;
    }
  }

  /// Toque na conta Google: conecta ou desconecta (mesma ação da catraca) e
  /// refaz a verificação de nutricionista.
  Future<void> alternarGoogle() async {
    final mudou = await _externos.toggleGoogleBond(
      logoutNote: 'cardapio_info_nota_sem_google'.tr,
    );
    if (!mudou) return;
    await _admin.confirmarParaPublicar();
    await atualizarTudo();
  }

  /// "Verificar de novo": consulta o grupo no servidor.
  Future<void> verificarNutricionista() async {
    verificandoNutricionista.value = true;
    try {
      await _admin.confirmarParaPublicar();
      verificadoEm.value = (await _claims.ultimoResultado())?.verificadoEm;
    } finally {
      verificandoNutricionista.value = false;
    }
  }
}
