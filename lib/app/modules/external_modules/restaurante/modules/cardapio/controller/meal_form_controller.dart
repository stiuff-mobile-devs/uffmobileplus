import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/restaurants_controller.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';
import '../data/models/campus_model.dart';
import '../data/models/meal_model.dart';
import '../services/cardapio_service.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'menu_controller.dart' as menu;

class MealFormController extends GetxController {
  final RestaurantsController restaurantsController =
      Get.find<RestaurantsController>();
  late menu.MenuController menuController;

  MealFormController() {
    menuController = Get.find<menu.MenuController>();
  }

  RxList<String> selectedShifts = <String>[].obs;
  RxList<String> selectedCampus = <String>[].obs;
  RxBool canCreate = true.obs;

  final CardapioService cardapioService = Get.find<CardapioService>();

  RxList<DateTime?> chosenDates = <DateTime?>[DateTime.now()].obs;
  RxString chosenDatesInString =
      '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}'
          .obs;
  RxList<DateTime?> pickedDates = <DateTime?>[].obs;

  @override
  void onClose() {
    // Limpa as datas selecionadas quando o controlador é fechado
    pickedDates.clear();
    chosenDates.value = <DateTime?>[DateTime.now()];
    chosenDatesInString.value =
        '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}';
    super.onClose();
  }

  Future<void> selectDates(BuildContext context) async {
    final List<DateTime?>? pickDates = await showCalendarDatePicker2Dialog(
      context: context,
      value: pickedDates,
      config: CalendarDatePicker2WithActionButtonsConfig(
        firstDate: DateTime.now(),
        lastDate: DateTime(2100),
        controlsTextStyle: const TextStyle(fontSize: 16),
        dayTextStyle: const TextStyle(fontSize: 16),
        weekdayLabelTextStyle: const TextStyle(fontSize: 16),
        calendarType: CalendarDatePicker2Type.multi,
        daySplashColor: Colors.transparent,
      ),
      dialogSize: const Size(300, 300),
    );

    if (pickDates != null) {
      final newDates = pickDates.where((date) => date != null).toList();
      // Adicionar ou remover datas da lista
      pickedDates.assignAll(newDates);
      // Atualiza a lista de datas escolhidas
      chosenDates.value = pickedDates.where((date) => date != null).toList();
      // Atualiza a string com as datas escolhidas
      if (pickedDates.length <= 3 && pickedDates.isNotEmpty) {
        chosenDatesInString.value = pickedDates
            .map((date) =>
                date != null ? "${date.day}/${date.month}/${date.year}" : '')
            .join(', ');
      } else if (pickedDates.isEmpty) {
        chosenDates.value = <DateTime?>[DateTime.now()].obs;
        chosenDatesInString.value =
            '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}';
      } else {
        chosenDatesInString.value =
            '${pickedDates.take(3).map((date) => date != null ? "${date.day}/${date.month}/${date.year}" : '').join(', ')}...';
      }
    }
  }

  /// Altera as refeições selecionadas para o conteúdo de [meal], numa
  /// gravação só: ou todas mudam, ou nenhuma (antes a antiga era apagada
  /// antes de criar a nova, e podia sumir).
  Future<void> sendEditRequisition(BuildContext context, MealModel meal,
      RxList<MealModel> mealsPressed, menu.MenuController mC) async {
    final selecionadas = mealsPressed.toList();
    if (selecionadas.isEmpty) return;
    final many = selecionadas.length > 1;
    final ultima = selecionadas.last;

    await _enviar(
      () => cardapioService.editar(selecionadas, meal),
      onSucesso: () => AppPopups.success(
        many ? 'refeicoes_alteradas_sucesso'.tr : 'refeicao_alterada_sucesso'.tr,
        title: Campus.getName(ultima.campus ?? 'gr'),
      ),
      onErro: () => _showMealError(
        'nao_foi_possivel_editar_refeicao',
        'msg_tente_mais_tarde',
        _mealContext(ultima.dataHora, Campus.getShift(ultima.dataHora),
            Campus.getName(ultima.campus ?? 'gr')),
      ),
      motivo: 'editar refeição do cardápio',
    );
    mC.clear();
  }

  /// Publica [meal] em todos os RUs × datas × turnos escolhidos, numa
  /// gravação só.
  Future<void> sendRequisition(
      BuildContext context, MealModel meal, menu.MenuController mC) async {
    final novas = <MealModel>[];
    for (final nome in selectedCampus) {
      final campus = Campus.getSigla(nome);
      for (final d in chosenDates) {
        if (d == null) continue;
        for (final s in selectedShifts) {
          novas.add(meal.copiarConteudo(
            date: _getMealDate(d, s, campus),
            campus: campus,
          ));
        }
      }
    }
    if (novas.isEmpty) return;

    await _enviar(
      () => cardapioService.publicar(novas),
      onSucesso: () => AppPopups.success(
        novas.length > 1
            ? 'refeicoes_adicionadas_sucesso'.tr
            : 'refeicao_adicionada_sucesso'.tr,
        title: selectedCampus.join(', '),
      ),
      onErro: () => AppPopups.error('msg_tente_mais_tarde'.tr,
          title: 'nao_foi_possivel_criar_refeicao'.tr),
      motivo: 'publicar refeição do cardápio',
    );
    mC.clear();
  }

  /// Mostra o carregando, grava e avisa. Tempo esgotado: o Firestore ainda
  /// pode enviar depois, então pede para conferir o cardápio.
  Future<void> _enviar(
    Future<void> Function() gravar, {
    required VoidCallback onSucesso,
    required VoidCallback onErro,
    required String motivo,
  }) async {
    canCreate.value = false;
    AppPopups.showLoading('enviando'.tr);
    try {
      await gravar();
      AppPopups.hideLoading();
      onSucesso();
    } on TimeoutException {
      AppPopups.hideLoading();
      AppPopups.error('msg_confira_cardapio'.tr,
          title: 'tempo_esgotado_titulo'.tr);
    } catch (e, s) {
      AppPopups.hideLoading();
      CrashReporter.recordError(e, s, reason: motivo);
      debugPrint('Erro ao gravar o cardápio: $e');
      onErro();
    } finally {
      canCreate.value = true;
    }
  }

  DateTime _getMealDate(DateTime date, String shift, String campus) {
    if (shift == 'Almoço') {
      if (campus == "gr") {}
      return DateTime(date.year, date.month, date.day, campus == 'gr' ? 11 : 12,
          campus == 'gr' ? 15 : 0);
    } else {
      return DateTime(date.year, date.month, date.day, 17, 0);
    }
  }

  /// Data · turno · campus da refeição, para o usuário saber qual falhou.
  String _mealContext(DateTime? lastDate, String? lastShift, String campus) {
    final date =
        "${lastDate?.day ?? 0}/${lastDate?.month ?? 0}/${lastDate?.year ?? 0}";
    return 'erro_campus_data_turno'.trParams({
      'campus': campus,
      'date': date,
      'shift': lastShift ?? '',
    });
  }

  /// Título = o que aconteceu; mensagem = motivo/o que fazer + qual refeição.
  void _showMealError(String titleKey, String reasonKey, String mealContext) {
    AppPopups.error('${reasonKey.tr}\n$mealContext', title: titleKey.tr);
  }

}
