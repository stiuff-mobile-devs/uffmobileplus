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

/// Tela de um RU: refeições, seleção (nutricionistas), editar e excluir.
class MenuController extends GetxController {
  MenuController();

  RestaurantsController restaurantController =
      Get.find<RestaurantsController>();
  final CardapioService cardapioService = Get.find<CardapioService>();

  /// Primeira carga da tela ainda em andamento (mostra o carregando).
  bool carregando = true;

  Worker? _documentoWorker;

  RxBool canDelete = false.obs;
  RxBool canEdit = false.obs;

  Campus selectedLocation = Campus.todos.first;

  final RxList<MealModel> _meals = <MealModel>[].obs;

  /// Refeições selecionadas (toque longo) pela nutricionista.
  final RxList<MealModel> mealsPressedOnto = <MealModel>[].obs;

  String get _sigla => Campus.getSigla(selectedLocation.name);

  bool get isAdmin => restaurantController.isAdminModeEnabled() ?? false;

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

  RxList<MealModel> getMeals() => _meals;

  /// Refeições que ainda interessam: futuras e as de hoje até um pouco depois
  /// do início (3 h no almoço do Gragoatá, 2 h nas demais).
  List<MealModel> get refeicoesVisiveis => _meals
      .where((m) => m.dataHoraOuNull != null && checkDate(m.dataHora, m.campus))
      .toList();

  bool checkDate(DateTime mealDate, String? campus, {DateTime? agora}) {
    final now = agora ?? DateTime.now();
    if (mealDate.isAfter(now)) return true;
    if (mealDate.year == now.year &&
        mealDate.month == now.month &&
        mealDate.day == now.day) {
      if (campus == "gr" && mealDate.hour == 11) {
        return mealDate.hour + 3 > now.hour ||
            (mealDate.hour + 3 == now.hour &&
                mealDate.minute + 15 > now.minute);
      }
      return mealDate.hour + 2 > now.hour ||
          (mealDate.hour + 2 == now.hour && mealDate.minute > now.minute);
    }
    return false;
  }

  bool estaSelecionada(MealModel meal) =>
      mealsPressedOnto.any((m) => m.id == meal.id && m.date == meal.date);

  /// Toque longo (só nutricionistas): marca ou desmarca a refeição.
  void alternarSelecao(MealModel meal) {
    if (!isAdmin) return;
    final existente =
        mealsPressedOnto.firstWhereOrNull((m) => m.id == meal.id && m.date == meal.date);
    existente == null
        ? mealsPressedOnto.add(meal)
        : mealsPressedOnto.remove(existente);
    canDelete.value = mealsPressedOnto.isNotEmpty;
    updateCanEdit();
  }

  void clear() {
    mealsPressedOnto.clear();
    canDelete.value = false;
    canEdit.value = false;
  }

  void handleEditAction(RxList<MealModel> mealsPressed) {
    // Captura o item antes: a lista pode mudar até a rota ser construída.
    final meal = mealsPressed.first;
    Get.to(
      () => MealFormPage(predefinition: meal),
      transition: Transition.rightToLeft,
    );
  }

  Future<void> handleDeleteAction(RxList<MealModel> mealsPressed) async {
    final selecionadas = mealsPressed.toList();
    final confirmou = await confirmarExclusao(isMultiple: selecionadas.length > 1);
    if (confirmou) {
      await removeMeals(selecionadas);
      clear();
    }
  }

  Future<bool> confirmarExclusao({bool isMultiple = false}) => AppPopups.confirm(
        title: isMultiple
            ? 'excluir_refeicoes_titulo'.tr
            : 'excluir_refeicao_titulo'.tr,
        message: isMultiple
            ? 'confirmar_exclusao_refeicoes_multi'.tr
            : 'confirmar_exclusao_refeicao'.tr,
        icon: Icons.delete_outline_rounded,
        confirmText: 'excluir'.tr,
        cancelText: 'cancelar'.tr,
        destructive: true,
        dismissible: false,
      );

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

  /// Só dá para editar várias de uma vez se todas têm o mesmo conteúdo.
  bool areEqual(List<MealModel> mealsPressed) {
    if (mealsPressed.isEmpty) return true;
    final first = mealsPressed.first;
    return mealsPressed.every((item) =>
        item.campus == first.campus &&
        item.dessert == first.dessert &&
        item.garnish == first.garnish &&
        item.garnishIngr == first.garnishIngr &&
        item.main == first.main &&
        item.mainIngr == first.mainIngr &&
        item.observ == first.observ &&
        item.salad1 == first.salad1 &&
        item.salad2 == first.salad2 &&
        item.side == first.side &&
        item.open == first.open &&
        item.sideIngr == first.sideIngr);
  }

  void updateCanEdit() {
    canEdit.value = mealsPressedOnto.isNotEmpty && areEqual(mealsPressedOnto);
  }

  @override
  void onInit() {
    super.onInit();
    // Gravação das nutricionistas ou busca disparada pela Home: a lista da
    // tela acompanha o documento do serviço.
    _documentoWorker =
        ever(cardapioService.documento, (_) => _aplicarDocumento());
    // A verificação de nutricionista termina depois: redesenha a tela.
    _adminWorker = ever(
        restaurantController.googleGroupsController.isAdmin, (_) => update());
  }

  Worker? _adminWorker;

  @override
  void onClose() {
    _documentoWorker?.dispose();
    _adminWorker?.dispose();
    super.onClose();
  }
}
