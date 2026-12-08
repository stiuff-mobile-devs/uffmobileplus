import 'dart:async';

import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';

import '../../data/models/campus_model.dart';
import '../../services/cardapio_situacao_service.dart';

/// Fluxo da nutricionista para abrir ou fechar um RU fora do horário:
/// situação → motivo → validade → grava (Cloud Function `definirSituacaoRu`).
/// A exceção vale até a data escolhida; depois o RU volta ao horário.
Future<void> alterarSituacaoRu(BuildContext context, Campus campus) async {
  final service = Get.find<CardapioSituacaoService>();
  final sigla = Campus.getSigla(campus.name);
  final atual = service.situacao(sigla);

  final escolha = await AppPopups.choose<String>(
    title: 'ru_situacao_titulo'.trParams({'ru': campus.name}),
    message: 'ru_situacao_desc'.tr,
    icon: Icons.storefront_outlined,
    selected: !atual.excecao
        ? 'automatico'
        : (atual.aberto ? 'aberto' : 'fechado'),
    options: [
      PopupOption(
        value: 'automatico',
        label: 'ru_situacao_automatico'.tr,
        description: 'ru_situacao_automatico_desc'.tr,
        icon: Icons.schedule_rounded,
      ),
      PopupOption(
        value: 'aberto',
        label: 'aberto'.tr,
        description: 'ru_situacao_aberto_desc'.tr,
        icon: Icons.lock_open_rounded,
        color: Colors.greenAccent.shade400,
      ),
      PopupOption(
        value: 'fechado',
        label: 'fechado'.tr,
        description: 'ru_situacao_fechado_desc'.tr,
        icon: Icons.lock_outline_rounded,
        color: Colors.red.shade300,
      ),
    ],
  );
  if (escolha == null) return;

  String? motivo;
  DateTime? ate;
  if (escolha != 'automatico') {
    motivo = (await AppPopups.input(
      title: 'ru_situacao_motivo_titulo'.tr,
      message: escolha == 'fechado'
          ? 'ru_situacao_motivo_obrigatorio'.tr
          : 'ru_situacao_motivo_opcional'.tr,
      hint: 'ru_situacao_motivo_exemplo'.tr,
      initialValue: atual.motivo,
    ))
        ?.trim();
    if (motivo == null) return; // cancelou
    if (motivo.length > 120) motivo = motivo.substring(0, 120);
    if (escolha == 'fechado' && motivo.isEmpty) {
      AppPopups.warning('ru_situacao_motivo_obrigatorio'.tr);
      return;
    }
    if (motivo.isEmpty) motivo = null;
    if (!context.mounted) return;
    ate = await _escolherValidade(context);
    if (ate == null) return;
  }

  AppPopups.showLoading('enviando'.tr);
  try {
    await service.definir(
      sigla: sigla,
      situacao: escolha,
      motivo: motivo,
      ate: ate,
    );
    AppPopups.hideLoading();
    AppPopups.success('ru_situacao_salva_msg'.tr,
        title: 'ru_situacao_salva'.trParams({'ru': campus.name}));
  } on TimeoutException {
    AppPopups.hideLoading();
    AppPopups.error('msg_verifique_internet'.tr,
        title: 'ru_situacao_erro'.tr);
  } catch (e, s) {
    AppPopups.hideLoading();
    CrashReporter.recordError(e, s, reason: 'alterar situação do RU');
    debugPrint('Erro ao alterar a situação do RU: $e');
    AppPopups.error('msg_tente_mais_tarde'.tr, title: 'ru_situacao_erro'.tr);
  }
}

/// Até quando a exceção vale: fim de hoje, fim de amanhã ou uma data (no
/// máximo 30 dias). Sempre às 23h59 do dia escolhido.
Future<DateTime?> _escolherValidade(BuildContext context) async {
  final agora = DateTime.now();
  DateTime fimDo(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59);

  final opcao = await AppPopups.choose<String>(
    title: 'ru_situacao_validade_titulo'.tr,
    message: 'ru_situacao_validade_desc'.tr,
    icon: Icons.event_available_outlined,
    options: [
      PopupOption(
        value: 'hoje',
        label: 'ru_situacao_ate_hoje'.tr,
        icon: Icons.today_outlined,
      ),
      PopupOption(
        value: 'amanha',
        label: 'ru_situacao_ate_amanha'.tr,
        icon: Icons.event_outlined,
      ),
      PopupOption(
        value: 'data',
        label: 'ru_situacao_ate_data'.tr,
        icon: Icons.edit_calendar_outlined,
      ),
    ],
  );
  switch (opcao) {
    case 'hoje':
      return fimDo(agora);
    case 'amanha':
      return fimDo(agora.add(const Duration(days: 1)));
    case 'data':
      if (!context.mounted) return null;
      final datas = await showCalendarDatePicker2Dialog(
        context: context,
        value: [agora],
        config: CalendarDatePicker2WithActionButtonsConfig(
          firstDate: DateTime(agora.year, agora.month, agora.day),
          lastDate: agora.add(const Duration(days: 30)),
          calendarType: CalendarDatePicker2Type.single,
        ),
        dialogSize: const Size(320, 360),
      );
      final data = datas?.whereType<DateTime>().firstOrNull;
      return data == null ? null : fimDo(data);
  }
  return null;
}
