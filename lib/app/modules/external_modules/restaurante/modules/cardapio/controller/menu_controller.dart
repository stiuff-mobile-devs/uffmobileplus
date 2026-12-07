import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:uffmobileplus/app/data/services/app_analytics.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/restaurants_controller.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';
import '../data/models/campus_model.dart';
import '../data/models/meal_model.dart';
import '../services/cardapio_service.dart';
import '../ui/pages/meal_form_page.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';

class MenuController extends GetxController {
  MenuController();

  RestaurantsController restaurantController =
      Get.find<RestaurantsController>();
  final CardapioService cardapioService = Get.find<CardapioService>();

  /// Primeira carga da tela ainda em andamento (mostra o carregando).
  bool carregando = true;

  Worker? _documentoWorker;

  RxBool isBlurred = false.obs;

  RxBool canDelete = false.obs;
  RxBool canEdit = false.obs;

  Campus selectedLocation = Campus(
      name: 'Gragoatá',
      address: 'R. Prof. Marcos Waldemar de Freitas Reis',
      colorId: LocationColor.orange,
      iconImgPath: 'assets/modules/restaurant/img/gr.png',
      panelImgPath: 'assets/modules/restaurant/img/gr-banner.png');

  final RxList<MealModel> _meals = <MealModel>[].obs;

  String get _sigla => Campus.getSigla(selectedLocation.name);

  void toggleBlur() {
    isBlurred.value = !isBlurred.value;
  }

  /// Abre o cardápio de um RU: mostra o que está no aparelho e só busca no
  /// servidor se a regra das janelas mandar (ver `RegraBuscaCardapio`).
  Future<void> abrir(Campus location) async {
    // Parte síncrona (chamada no initState): só prepara o estado, sem
    // notificar; os avisos vêm depois do primeiro quadro.
    selectedLocation = location;
    mealsPressedOnto.clear();
    _meals.assignAll(cardapioService.refeicoesDoRu(_sigla));
    carregando = _meals.isEmpty;
    await cardapioService.lerCacheLocal();
    _aplicarDocumento();
    carregando = _meals.isEmpty;
    update();
    unawaited(AppAnalytics.logEvent('cardapio_abrir',
        parameters: {'ru': _sigla}));
    final carga = await cardapioService.carregar();
    _aplicarDocumento();
    carregando = false;
    update();
    if (carga == CardapioCarga.falhaSemDados) _avisarFalha();
  }

  /// Botão Atualizar (com a trava de 1 minuto do serviço).
  Future<void> atualizar() async {
    final carga = await cardapioService.atualizar(sigla: _sigla);
    if (carga == CardapioCarga.falhaSemDados ||
        carga == CardapioCarga.falhaComCache) {
      _avisarFalha();
    }
  }

  void _avisarFalha() {
    AppPopups.error(
      'msg_verifique_internet'.tr,
      title: 'nao_foi_possivel_carregar_refeicoes'.tr,
    );
  }

  /// Copia do serviço as refeições do RU aberto (já em ordem de data).
  void _aplicarDocumento() {
    _meals.assignAll(cardapioService.refeicoesDoRu(_sigla));
    update();
  }

  RxList<MealModel> getMeals() {
    return _meals;
  }

  void clear() {
    mealsPressedOnto.clear();
    canDelete.value = false;
    canEdit.value = false;
  }

  RxList<MealModel> mealsPressedOnto = <MealModel>[].obs;

  void handleEditAction(RxList<MealModel> mealsPressed) {
    // Captura o item antes: a lista pode mudar até a rota ser construída.
    final meal = mealsPressed.first;
    Get.to(
      () => MealFormPage(
        predefinition: meal,
      ),
      transition: Transition.rightToLeft,
    );
  }

  Future<void> handleDeleteAction(RxList<MealModel> mealsPressed) async {
    final selecionadas = mealsPressed.toList();
    final resposta = await showDeletionDialog(Get.context!,
        isMultiple: selecionadas.length > 1);
    if (resposta == 200) {
      await removeMeals(selecionadas);
      clear();
    }
  }

  Future<int> showDeletionDialog(BuildContext context,
      {isMultiple = false}) async {
    // Mantém o contrato antigo: 200 confirma, -1 cancela.
    final confirmed = await AppPopups.confirm(
      title: (isMultiple)
          ? 'excluir_refeicoes_titulo'.tr
          : 'excluir_refeicao_titulo'.tr,
      message: (isMultiple)
          ? 'confirmar_exclusao_refeicoes_multi'.tr
          : 'confirmar_exclusao_refeicao'.tr,
      icon: Icons.delete_outline_rounded,
      confirmText: 'excluir'.tr,
      cancelText: 'cancelar'.tr,
      destructive: true,
      dismissible: false,
    );
    return confirmed ? 200 : -1;
  }

  /// Exclui as refeições numa gravação só (ou todas, ou nenhuma) e avisa o
  /// resultado. A lista da tela se atualiza sozinha pelo serviço.
  Future<bool> removeMeals(List<MealModel> meals) async {
    if (meals.isEmpty) return false;
    final multiplas = meals.length > 1;
    AppPopups.showLoading('enviando'.tr);
    try {
      await cardapioService.excluir(meals);
      AppPopups.hideLoading();
      AppPopups.success(
        multiplas
            ? 'refeicoes_removidas_sucesso'.tr
            : 'refeicao_removida_sucesso'.tr,
        title: Campus.getName(meals.first.campus ?? ''),
      );
      return true;
    } on TimeoutException {
      AppPopups.hideLoading();
      AppPopups.error('msg_confira_cardapio'.tr,
          title: 'tempo_esgotado_titulo'.tr);
    } catch (e, s) {
      AppPopups.hideLoading();
      CrashReporter.recordError(e, s, reason: 'remover refeição do cardápio');
      debugPrint('Erro ao remover refeição: $e');
      AppPopups.error(
        'msg_verifique_internet'.tr,
        title: multiplas
            ? 'nao_foi_possivel_remover_ao_menos_uma'.tr
            : 'nao_foi_possivel_remover_refeicao'.tr,
      );
    }
    return false;
  }

  bool areEqual(RxList<MealModel> mealsPressed) {
    if (mealsPressed.isEmpty) return true;
    MealModel firstElement = mealsPressed.first;
    return mealsPressed.every((item) {
      return item.campus == firstElement.campus &&
          item.dessert == firstElement.dessert &&
          item.garnish == firstElement.garnish &&
          item.garnishIngr == firstElement.garnishIngr &&
          item.main == firstElement.main &&
          item.mainIngr == firstElement.mainIngr &&
          item.observ == firstElement.observ &&
          item.salad1 == firstElement.salad1 &&
          item.salad2 == firstElement.salad2 &&
          item.side == firstElement.side &&
          item.open == firstElement.open &&
          item.sideIngr == firstElement.sideIngr;
    });
  }

  void updateCanEdit() {
    if (mealsPressedOnto.isEmpty) {
      canEdit.value = false;
      return;
    }
    if (areEqual(mealsPressedOnto)) {
      canEdit.value = true;
      return;
    }
    canEdit.value = false;
  }

  @override
  void onInit() {
    super.onInit();
    // Gravação das nutricionistas ou busca disparada pela Home: a lista da
    // tela acompanha o documento do serviço.
    _documentoWorker =
        ever(cardapioService.documento, (_) => _aplicarDocumento());
  }

  @override
  void onClose() {
    _documentoWorker?.dispose();
    super.onClose();
  }
}

class MenuListController extends GetxController {
  late final ScrollController scrollController = ScrollController();
  bool isScrolling = false;

  MenuController MMController = Get.find<MenuController>();
  RestaurantsController restaurantsController =
      Get.find<RestaurantsController>();

  String getShortField(String txt, {int maxLength = 30}) {
    return txt.length <= maxLength ? txt : '${txt.substring(0, maxLength)}...';
  }

  String getDayOfWeek(int day) {
    List<String> diasDaSemana = [
      'segunda_feira'.tr,
      'terca_feira'.tr,
      'quarta_feira'.tr,
      'quinta_feira'.tr,
      'sexta_feira'.tr,
      'sabado'.tr,
      'domingo'.tr,
    ];
    return diasDaSemana[day - 1];
  }

  bool checkDate(DateTime mealDate, String? campus) {
    DateTime now = DateTime.now();
    if (mealDate.isAfter(now)) {
      return true;
    } else if (mealDate.year == now.year &&
        mealDate.month == now.month &&
        mealDate.day == now.day) {
      if (campus == "gr" && mealDate.hour == 11) {
        return mealDate.hour + 3 > now.hour ||
            (mealDate.hour + 3 == now.hour &&
                mealDate.minute + 15 > now.minute);
      } else {
        return mealDate.hour + 2 > now.hour ||
            (mealDate.hour + 2 == now.hour && mealDate.minute > now.minute);
      }
    }
    return false;
  }

  // Update Opacity & Drag
  var containerOpacityValues = <double>[].obs;
  var containerLeftValues = <double>[].obs;

  @override
  void onInit() {
    super.onInit();
    containerOpacityValues.addAll([1.0]);
    containerLeftValues.addAll([0.0]);
  }

  @override
  dispose() {
    scrollController.dispose();
    super.dispose();
  }

  /// Posição horizontal do cartão [i] (0.0 se ainda não foi arrastado).
  double leftValueAt(int i) =>
      i >= 0 && i < containerLeftValues.length ? containerLeftValues[i] : 0.0;

  /// Opacidade do cartão [i] (1.0 se ainda não foi arrastado).
  double opacityValueAt(int i) => i >= 0 && i < containerOpacityValues.length
      ? containerOpacityValues[i]
      : 1.0;

  /// Garante espaço nas listas até o índice [i]. Chamado só em gestos (fora
  /// do build), pois alterar as RxList notifica os Obx dos cartões.
  void _ensureLength(int i) {
    if (i < 0) return;
    while (containerLeftValues.length <= i) {
      containerLeftValues.add(0.0);
    }
    while (containerOpacityValues.length <= i) {
      containerOpacityValues.add(1.0);
    }
  }

  void updateOpacity(int index, double dragPercentage) {
    _ensureLength(index);
    if (index >= 0 && index < containerOpacityValues.length) {
      containerOpacityValues[index] = (1.0 - dragPercentage).clamp(0.0, 1.0);
    }
  }

  RxList<MealModel> getPressedOnto() {
    return MMController.mealsPressedOnto;
  }

  void setPressedOnto(RxList<MealModel> newList) {
    MMController.mealsPressedOnto = newList;
  }

  void handlePress(int index, MealModel meal) {
    if (restaurantsController.isAdminModeEnabled() ?? false) {
      var L = getPressedOnto();
      if (L.contains(meal)) {
        L.remove(meal);
      } else {
        L.add(meal);
      }
      if (L.isNotEmpty) {
        MMController.canDelete.value = true;
      } else {
        MMController.canDelete.value = false;
      }
      MMController.updateCanEdit();
      setPressedOnto(L);
    }
  }

  void handleDragUpdate(int index, double deltaDx, double screenWidth) {
    if (restaurantsController.isAdminModeEnabled() ?? false) {
      _ensureLength(index);
      if (index >= 0 && index < containerLeftValues.length) {
        containerLeftValues[index] += deltaDx * 2;
        containerLeftValues[index] =
            containerLeftValues[index].clamp(0.0, double.infinity);

        double dragPercentage = containerLeftValues[index] / screenWidth;
        updateOpacity(index, dragPercentage);
      }
    }
  }

  void resetContainerStates() {
    containerLeftValues
        .assignAll(List.generate(containerLeftValues.length, (index) => 0.0));
    containerOpacityValues.assignAll(
        List.generate(containerOpacityValues.length, (index) => 1.0));
  }

  void resetContainerState(int index) {
    if (index >= 0 && index < containerLeftValues.length) {
      containerLeftValues[index] = 0.0;
      containerOpacityValues[index] = 1.0;
    }
  }

  bool? shouldTap;
  // Future<bool> showTapWarning(bool toConfirm) async {
  //   await customAlertDialog(
  //     Get.context!,
  //     title: toConfirm ? "Confirmar Presença" : "Desconfirmar Presença",
  //     desc: toConfirm
  //         ? "Você tem certeza de que deseja confirmar sua presença nesta refeição?\nA coleta dessa informação ajudará a equipe de nutricionistas a estimar a demanda no Restaurante Universitário."
  //         : "Você tem certeza de que deseja remover sua confirmação de presença nesta refeição?",
  //     onConfirm: () {
  //       shouldTap = true;
  //     },
  //     onCancel: () {
  //       shouldTap = false;
  //     },
  //     btnConfirmColor: Colors.green,
  //     btnConfirmText: "Sim",
  //     btnCancelText: "Não",
  //     dismissOnTouchOutside: true,
  //     dismissOnBackKeyPress: true,
  //   ).show();
  //   return shouldTap ?? false;
  // }

  RxInt indexIsLoading = RxInt(-1);
  Future<void> handleTap(int index, MealModel meal) async {
    // if (userRepository.getIsLogged()) {
    //   if (indexIsLoading.value != index) {
    //     if (await showTapWarning(!MMController.checkAccepted(meal))) {
    //       indexIsLoading.value = index;
    //       if (MMController.checkAccepted(meal)) {
    //         await restaurantProvider.unconfirm(meal);
    //         MMController.fetchAcceptedMeals();
    //       } else {
    //         if (await restaurantProvider.confirm(meal) != 204) {
    //           MMController.fetchAcceptedMeal(meal);
    //         } else {
    //           Get.snackbar(
    //             'Erro',
    //             'Não é possível confirmar a sua presença em duas refeições com data e turno equivalentes.',
    //             snackPosition: SnackPosition.BOTTOM,
    //             colorText: Colors.white,
    //           );
    //         }
    //       }
    //     }
    //     Future.delayed(const Duration(milliseconds: 500), () {
    //       indexIsLoading.value = -1;
    //     });
    //   }
    // }
  }

  Future<void> handleDragEnd(int index, MealModel meal) async {
    if (restaurantsController.isAdminModeEnabled() ?? false) {
      if (opacityValueAt(index) == 0) {
        int resposta = await MMController.showDeletionDialog(Get.context!);
        Future.delayed(const Duration(milliseconds: 1000), () async {
          if (resposta == 200) {
            await MMController.removeMeals([meal]);
            MMController.clear();
            await Future.delayed(const Duration(milliseconds: 500), () {
              resetContainerStates();
            });
          } else if (resposta == -1) {
            resetContainerState(index);
          } else {
            AppPopups.error(
              'msg_tente_mais_tarde'.tr,
              title: 'nao_foi_possivel_remover_refeicao'.tr,
            );
          }
        });
      } else {
        resetContainerState(index);
      }
    }
  }
}
