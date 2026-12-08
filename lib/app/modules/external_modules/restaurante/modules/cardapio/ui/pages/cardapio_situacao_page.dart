import 'dart:async';

import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';

import '../../data/models/campus_model.dart';
import '../../services/cardapio_situacao_service.dart';
import '../../utils/cardapio_app_bar.dart';
import '../widgets/cardapio_campo_prato.dart';
import '../widgets/cardapio_situacao_chip.dart';
import '../widgets/cardapio_ui.dart';

/// Tela das nutricionistas para abrir ou fechar um ou mais RUs fora do
/// horário. Tudo numa tela só (sem janelas encadeadas): RUs, situação,
/// motivo e validade. A exceção vale até a data escolhida; depois o RU volta
/// ao horário.
class CardapioSituacaoPage extends StatefulWidget {
  const CardapioSituacaoPage({super.key});

  @override
  State<CardapioSituacaoPage> createState() => _CardapioSituacaoPageState();
}

enum _Validade { hoje, amanha, data }

class _CardapioSituacaoPageState extends State<CardapioSituacaoPage> {
  final CardapioSituacaoService _service = Get.find<CardapioSituacaoService>();
  final TextEditingController _motivo = TextEditingController();

  final Set<String> _selecionados = {};
  String _situacao = 'fechado';
  _Validade _validade = _Validade.hoje;
  DateTime? _dataEscolhida;
  bool _salvando = false;

  static const int _maxDias = 30;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  bool get _automatico => _situacao == 'automatico';

  DateTime _fimDo(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59);

  DateTime? get _ate {
    final agora = DateTime.now();
    return switch (_validade) {
      _Validade.hoje => _fimDo(agora),
      _Validade.amanha => _fimDo(agora.add(const Duration(days: 1))),
      _Validade.data => _dataEscolhida == null ? null : _fimDo(_dataEscolhida!),
    };
  }

  Future<void> _escolherData() async {
    final agora = DateTime.now();
    final datas = await showCalendarDatePicker2Dialog(
      context: context,
      value: [_dataEscolhida ?? agora],
      config: CalendarDatePicker2WithActionButtonsConfig(
        firstDate: DateTime(agora.year, agora.month, agora.day),
        lastDate: agora.add(const Duration(days: _maxDias)),
        calendarType: CalendarDatePicker2Type.single,
      ),
      dialogSize: const Size(320, 360),
    );
    final data = datas?.whereType<DateTime>().firstOrNull;
    if (data == null || !mounted) return;
    setState(() {
      _dataEscolhida = data;
      _validade = _Validade.data;
    });
  }

  Future<void> _salvar() async {
    FocusScope.of(context).unfocus();
    if (_selecionados.isEmpty) {
      AppPopups.warning('ru_situacao_selecione_ru'.tr);
      return;
    }
    final motivo = _motivo.text.trim();
    if (_situacao == 'fechado' && motivo.isEmpty) {
      AppPopups.warning('ru_situacao_motivo_obrigatorio'.tr);
      return;
    }
    final ate = _automatico ? null : _ate;
    if (!_automatico && ate == null) {
      AppPopups.warning('ru_situacao_escolha_data'.tr);
      return;
    }

    setState(() => _salvando = true);
    try {
      await _service.definir(
        siglas: _selecionados.toList(),
        situacao: _situacao,
        motivo: _automatico || motivo.isEmpty ? null : motivo,
        ate: ate,
      );
      if (!mounted) return;
      AppPopups.success('ru_situacao_salva_msg'.tr,
          title: 'ru_situacao_salva_titulo'.tr);
      setState(_selecionados.clear);
    } on TimeoutException {
      AppPopups.error('msg_verifique_internet'.tr,
          title: 'ru_situacao_erro'.tr);
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'alterar situação do RU');
      debugPrint('Erro ao alterar a situação do RU: $e');
      AppPopups.error('msg_tente_mais_tarde'.tr, title: 'ru_situacao_erro'.tr);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  // ------------------------------------------------------------------ telas

  Widget _titulo(String texto) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(texto, style: CardapioUi.titulo),
      );

  Widget _opcao({
    required String valor,
    required String titulo,
    required String descricao,
    required IconData icone,
    required Color cor,
  }) {
    final marcado = _situacao == valor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _situacao = valor),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: marcado
                  ? cor.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: marcado ? cor : Colors.white.withValues(alpha: 0.15),
                width: marcado ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(icone, color: cor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15)),
                      Text(descricao, style: CardapioUi.secundario),
                    ],
                  ),
                ),
                Icon(
                  marcado
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: marcado ? cor : Colors.white54,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linhaRu(Campus campus) {
    final sigla = Campus.getSigla(campus.name);
    final marcado = _selecionados.contains(sigla);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() =>
            marcado ? _selecionados.remove(sigla) : _selecionados.add(sigla)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                marcado
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                color: marcado ? AppColors.lightBlue() : Colors.white54,
              ),
              const SizedBox(width: 10),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: campus.colorId.color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(campus.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              ),
              // Situação atual, com o motivo se houver exceção.
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: CardapioSituacaoChip(sigla: sigla),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipValidade(_Validade valor, String rotulo, {VoidCallback? onTap}) {
    final marcado = _validade == valor;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap ?? () => setState(() => _validade = valor),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: marcado
                ? AppColors.mediumBlue().withValues(alpha: 0.9)
                : Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: marcado
                  ? AppColors.mediumBlue()
                  : Colors.white.withValues(alpha: 0.35),
            ),
          ),
          child: Text(
            rotulo,
            style: TextStyle(
              color: Colors.white,
              fontWeight: marcado ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final todos = _selecionados.length == Campus.todos.length;
    final data = _dataEscolhida;
    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: cardapioAppBar(
        title: 'ru_situacao_pagina_titulo'.tr,
        mostrarInfo: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text('ru_situacao_desc'.tr, style: CardapioUi.secundario),

          // 1. Restaurantes (um ou vários).
          Row(
            children: [
              Expanded(child: _titulo('restaurantes'.tr)),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextButton(
                  onPressed: () => setState(() => todos
                      ? _selecionados.clear()
                      : _selecionados.addAll(RuSiglas.todas)),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.lightBlue()),
                  child: Text(todos
                      ? 'ru_situacao_limpar_selecao'.tr
                      : 'ru_situacao_selecionar_todos'.tr),
                ),
              ),
            ],
          ),
          CardapioCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < Campus.todos.length; i++) ...[
                  if (i > 0)
                    Divider(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.08)),
                  _linhaRu(Campus.todos[i]),
                ],
              ],
            ),
          ),

          // 2. Situação.
          _titulo('ru_situacao_nova'.tr),
          _opcao(
            valor: 'fechado',
            titulo: 'fechado'.tr,
            descricao: 'ru_situacao_fechado_desc'.tr,
            icone: Icons.lock_outline_rounded,
            cor: Colors.red.shade300,
          ),
          _opcao(
            valor: 'aberto',
            titulo: 'aberto'.tr,
            descricao: 'ru_situacao_aberto_desc'.tr,
            icone: Icons.lock_open_rounded,
            cor: Colors.greenAccent.shade400,
          ),
          _opcao(
            valor: 'automatico',
            titulo: 'ru_situacao_automatico'.tr,
            descricao: 'ru_situacao_automatico_desc'.tr,
            icone: Icons.schedule_rounded,
            cor: AppColors.lightBlue(),
          ),

          // 3. Motivo e validade (não se aplicam ao automático).
          if (!_automatico) ...[
            _titulo('ru_situacao_motivo_titulo'.tr),
            TextField(
              controller: _motivo,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              style: cardapioInputTextStyle,
              cursorColor: AppColors.lightBlue(),
              decoration: cardapioInputDecoration(
                label: _situacao == 'fechado'
                    ? 'ru_situacao_motivo_obrigatorio'.tr
                    : 'ru_situacao_motivo_opcional'.tr,
                hint: 'ru_situacao_motivo_exemplo'.tr,
              ),
            ),
            _titulo('ru_situacao_validade_titulo'.tr),
            Text('ru_situacao_validade_desc'.tr, style: CardapioUi.secundario),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chipValidade(_Validade.hoje, 'ru_situacao_ate_hoje'.tr),
                _chipValidade(_Validade.amanha, 'ru_situacao_ate_amanha'.tr),
                _chipValidade(
                  _Validade.data,
                  data == null
                      ? 'ru_situacao_ate_data'.tr
                      : '${data.day.toString().padLeft(2, '0')}/'
                          '${data.month.toString().padLeft(2, '0')}',
                  onTap: _escolherData,
                ),
              ],
            ),
          ],

          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: _salvando ? null : _salvar,
            icon: _salvando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.save_outlined),
            label: Text('salvar'.tr),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mediumBlue(),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              textStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Siglas de todos os RUs (para "Selecionar todos").
class RuSiglas {
  RuSiglas._();

  static Iterable<String> get todas =>
      Campus.todos.map((c) => Campus.getSigla(c.name));
}
