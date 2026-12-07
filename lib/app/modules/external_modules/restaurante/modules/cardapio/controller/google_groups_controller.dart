import 'package:get/get.dart';

import '../services/cardapio_claims_service.dart';

/// Estado de "é nutricionista?" para as telas do cardápio (botão "+",
/// seleção, editar e excluir).
///
/// O nome vem de quando o app baixava a lista do grupo Google. Hoje a decisão
/// é o custom claim `cardapio_admin` (ver [CardapioClaimsService]); o grupo
/// continua sendo a lista de nutricionistas, consultado pela Cloud Function.
class CardapioGoogleGroupsController extends GetxController {
  final CardapioClaimsService _claims = Get.isRegistered<CardapioClaimsService>()
      ? Get.find<CardapioClaimsService>()
      : CardapioClaimsService();

  /// `null` enquanto verifica.
  final Rx<bool?> isAdmin = Rx<bool?>(null);

  final RxBool isLoading = RxBool(true);

  @override
  void onInit() {
    super.onInit();
    _carregar();
  }

  /// Ao abrir o cardápio: usa o resultado salvo (até 90 dias).
  Future<void> _carregar() async {
    isLoading.value = true;
    isAdmin.value = await _claims.ehNutricionista();
    isLoading.value = false;
  }

  /// Ao abrir o formulário: verifica de novo no servidor. Quem saiu do grupo
  /// perde o acesso aqui.
  Future<bool> confirmarParaPublicar() async {
    final ok = await _claims.ehNutricionista(forcar: true);
    isAdmin.value = ok;
    return ok;
  }
}
