import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/restaurants_controller.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';
import '../data/models/campus_model.dart';
import '../data/models/cardapio_documento.dart';
import '../data/models/meal_model.dart';
import '../data/models/sugestoes_cardapio.dart';
import '../services/cardapio_service.dart';
import '../utils/cardapio_publicacao.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'menu_controller.dart' as menu;

class MealFormController extends GetxController {
  final RestaurantsController restaurantsController =
      Get.find<RestaurantsController>();
  late menu.MenuController menuController;

  MealFormController() {
    menuController = Get.find<menu.MenuController>();
  }

  final CardapioService cardapioService = Get.find<CardapioService>();

  /// Turnos e RUs (siglas) escolhidos para uma refeição nova.
  final RxList<TurnoRefeicao> turnos = <TurnoRefeicao>[].obs;
  final RxList<String> rus = <String>[].obs;

  /// Dias escolhidos (sem hora). Padrão: hoje.
  final RxList<DateTime> dias = <DateTime>[_hoje()].obs;

  final Rx<SugestoesCardapio> sugestoes = SugestoesCardapio().obs;

  RxBool canCreate = true.obs;

  static DateTime _hoje() {
    final agora = DateTime.now();
    return DateTime(agora.year, agora.month, agora.day);
  }

  @override
  void onInit() {
    super.onInit();
    _carregarSugestoes();
  }

  Future<void> _carregarSugestoes() async {
    sugestoes.value = await cardapioService.sugestoes();
  }

  Future<void> selecionarDias(BuildContext context) async {
    final escolhidos = await showCalendarDatePicker2Dialog(
      context: context,
      value: dias.toList(),
      config: CalendarDatePicker2WithActionButtonsConfig(
        firstDate: _hoje(),
        lastDate: DateTime(2100),
        controlsTextStyle: const TextStyle(fontSize: 16),
        dayTextStyle: const TextStyle(fontSize: 16),
        weekdayLabelTextStyle: const TextStyle(fontSize: 16),
        calendarType: CalendarDatePicker2Type.multi,
        daySplashColor: Colors.transparent,
      ),
      dialogSize: const Size(320, 360),
    );
    if (escolhidos == null) return;
    final validos = escolhidos
        .whereType<DateTime>()
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort();
    dias.assignAll(validos.isEmpty ? [_hoje()] : validos);
  }

  /// O que será gravado com o [conteudo] e as escolhas atuais.
  List<MealModel> refeicoesParaPublicar(MealModel conteudo) =>
      CardapioPublicacao.expandir(
        conteudo,
        siglas: rus.toList(),
        dias: dias.toList(),
        turnos: turnos.toList(),
      );

  /// Publica as refeições já expandidas. `true` se gravou.
  Future<bool> publicar(List<MealModel> novas) async {
    if (novas.isEmpty) return false;
    final ok = await _enviar(
      () => cardapioService.publicar(novas),
      onSucesso: () => AppPopups.success(
        novas.length > 1
            ? 'refeicoes_adicionadas_sucesso'.tr
            : 'refeicao_adicionada_sucesso'.tr,
        title: {for (final m in novas) Campus.getName(m.campus ?? '')}
            .join(', '),
      ),
      onErro: () => AppPopups.error('msg_tente_mais_tarde'.tr,
          title: 'nao_foi_possivel_criar_refeicao'.tr),
      motivo: 'publicar refeição do cardápio',
    );
    if (ok) {
      await cardapioService.apagarRascunho();
      menuController.clear();
    }
    return ok;
  }

  /// Troca o conteúdo das [selecionadas] por [conteudo], numa gravação só:
  /// ou todas mudam, ou nenhuma. `true` se gravou.
  Future<bool> editar(
      MealModel conteudo, List<MealModel> selecionadas) async {
    if (selecionadas.isEmpty) return false;
    final ultima = selecionadas.last;
    final ok = await _enviar(
      () => cardapioService.editar(selecionadas, conteudo),
      onSucesso: () => AppPopups.success(
        selecionadas.length > 1
            ? 'refeicoes_alteradas_sucesso'.tr
            : 'refeicao_alterada_sucesso'.tr,
        title: Campus.getName(ultima.campus ?? ''),
      ),
      onErro: () => AppPopups.error(
        '${'msg_tente_mais_tarde'.tr}\n${_contexto(ultima)}',
        title: 'nao_foi_possivel_editar_refeicao'.tr,
      ),
      motivo: 'editar refeição do cardápio',
    );
    if (ok) menuController.clear();
    return ok;
  }

  /// Data · turno · RU, para o aviso dizer qual refeição falhou.
  String _contexto(MealModel meal) {
    final d = meal.dataHora;
    return 'erro_campus_data_turno'.trParams({
      'campus': Campus.getName(meal.campus ?? ''),
      'date': '${d.day}/${d.month}/${d.year}',
      'shift': Campus.getShift(d),
    });
  }

  /// Mostra o carregando, grava e avisa. Tempo esgotado: o Firestore ainda
  /// pode enviar depois, então pede para conferir o cardápio.
  Future<bool> _enviar(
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
      return true;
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
    return false;
  }

  Future<List<MealModel>> refeicoesParaCopiar() =>
      cardapioService.refeicoesParaCopiar();

  Future<Map<String, dynamic>?> lerRascunho() => cardapioService.lerRascunho();

  Future<void> salvarRascunho(Map<String, dynamic> rascunho) =>
      cardapioService.salvarRascunho(rascunho);

  Future<void> apagarRascunho() => cardapioService.apagarRascunho();
}
