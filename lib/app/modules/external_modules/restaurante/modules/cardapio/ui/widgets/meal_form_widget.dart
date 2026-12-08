import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';

import '../../controller/meal_form_controller.dart';
import '../../data/models/campus_model.dart';
import '../../data/models/cardapio_documento.dart';
import '../../data/models/meal_model.dart';
import '../../data/models/sugestoes_cardapio.dart';
import 'cardapio_campo_prato.dart';
import 'cardapio_previa.dart';

/// Formulário de nova refeição ou de edição ([predefinition] = refeição
/// tocada; as selecionadas vêm do `MenuController`).
///
/// - Autocompletar com pratos já usados (e os ingredientes deles).
/// - "Copiar de uma refeição" já publicada ou do histórico do aparelho.
/// - Rascunho salvo sozinho no aparelho (só em refeição nova).
/// - Revisão antes de gravar.
class MealFormWidget extends StatefulWidget {
  final MealModel? predefinition;
  const MealFormWidget({super.key, this.predefinition});

  @override
  State<MealFormWidget> createState() => _MealFormWidgetState();
}

class _MealFormWidgetState extends State<MealFormWidget> {
  final MealFormController controller = Get.put(MealFormController());
  final _form = GlobalKey<FormState>();

  final principal = TextEditingController();
  final principalIngr = TextEditingController();
  final guarnicao = TextEditingController();
  final guarnicaoIngr = TextEditingController();
  final acompanhamento = TextEditingController();
  final acompanhamentoIngr = TextEditingController();
  final salada1 = TextEditingController();
  final salada2 = TextEditingController();
  final sobremesa = TextEditingController();
  final observ = TextEditingController();

  bool observacoesAtivas = false;
  bool permitirVazios = false;

  Timer? _rascunhoTimer;
  bool _encerrado = false;

  bool get _editando => widget.predefinition != null;

  Map<String, TextEditingController> get _campos => {
        'main': principal,
        'main_ingr': principalIngr,
        'garnish': guarnicao,
        'garnish_ingr': guarnicaoIngr,
        'side': acompanhamento,
        'side_ingr': acompanhamentoIngr,
        'salad1': salada1,
        'salad2': salada2,
        'dessert': sobremesa,
        'observ': observ,
      };

  @override
  void initState() {
    super.initState();
    if (_editando) {
      _preencher(widget.predefinition!);
    } else {
      _recuperarRascunho();
      for (final c in _campos.values) {
        c.addListener(_agendarRascunho);
      }
    }
  }

  @override
  void dispose() {
    _rascunhoTimer?.cancel();
    if (!_editando && !_encerrado) unawaited(_salvarRascunhoAgora());
    for (final c in _campos.values) {
      c.dispose();
    }
    Get.delete<MealFormController>();
    super.dispose();
  }

  // ------------------------------------------------------------------ dados

  void _preencher(MealModel meal) {
    principal.text = meal.main ?? '';
    principalIngr.text = meal.mainIngr ?? '';
    guarnicao.text = meal.garnish ?? '';
    guarnicaoIngr.text = meal.garnishIngr ?? '';
    acompanhamento.text = meal.side ?? '';
    acompanhamentoIngr.text = meal.sideIngr ?? '';
    salada1.text = meal.salad1 ?? '';
    salada2.text = meal.salad2 ?? '';
    sobremesa.text = meal.dessert ?? '';
    observ.text = meal.observ ?? '';
    setState(() => observacoesAtivas = observ.text.trim().isNotEmpty);
  }

  MealModel _conteudo() => MealModel(
        main: principal.text.trim(),
        mainIngr: principalIngr.text.trim(),
        garnish: guarnicao.text.trim(),
        garnishIngr: guarnicaoIngr.text.trim(),
        side: acompanhamento.text.trim(),
        sideIngr: acompanhamentoIngr.text.trim(),
        salad1: salada1.text.trim(),
        salad2: salada2.text.trim(),
        dessert: sobremesa.text.trim(),
        observ: observacoesAtivas ? observ.text.trim() : '',
        open: 1,
      );

  // --------------------------------------------------------------- rascunho

  Future<void> _recuperarRascunho() async {
    final rascunho = await controller.lerRascunho();
    if (!mounted || rascunho == null) return;
    final campos = (rascunho['campos'] as Map?)?.cast<String, dynamic>() ?? {};
    final temTexto =
        campos.values.any((v) => v is String && v.trim().isNotEmpty);
    if (!temTexto) return;

    campos.forEach((chave, valor) {
      if (valor is String) _campos[chave]?.text = valor;
    });
    controller.turnos.assignAll([
      for (final nome in (rascunho['turnos'] as List?) ?? const [])
        ...TurnoRefeicao.values.where((t) => t.name == nome),
    ]);
    controller.rus.assignAll([
      for (final sigla in (rascunho['rus'] as List?) ?? const [])
        if (sigla is String && Campus.getName(sigla).isNotEmpty) sigla,
    ]);
    setState(() {
      observacoesAtivas = rascunho['observacoes'] == true;
      permitirVazios = rascunho['vazios'] == true;
    });
    AppPopups.info('rascunho_recuperado_msg'.tr,
        title: 'rascunho_recuperado'.tr);
  }

  void _agendarRascunho() {
    if (_editando || _encerrado) return;
    _rascunhoTimer?.cancel();
    _rascunhoTimer =
        Timer(const Duration(milliseconds: 700), _salvarRascunhoAgora);
  }

  Future<void> _salvarRascunhoAgora() async {
    if (_editando || _encerrado) return;
    await controller.salvarRascunho({
      'campos': {for (final e in _campos.entries) e.key: e.value.text},
      'turnos': [for (final t in controller.turnos) t.name],
      'rus': controller.rus.toList(),
      'observacoes': observacoesAtivas,
      'vazios': permitirVazios,
    });
  }

  Future<void> _limparFormulario() async {
    final ok = await AppPopups.confirm(
      title: 'limpar_formulario'.tr,
      message: 'limpar_formulario_msg'.tr,
      icon: Icons.cleaning_services_outlined,
      confirmText: 'limpar'.tr,
      cancelText: 'cancelar'.tr,
      destructive: true,
    );
    if (!ok) return;
    _rascunhoTimer?.cancel();
    for (final c in _campos.values) {
      c.clear();
    }
    controller.turnos.clear();
    controller.rus.clear();
    setState(() {
      observacoesAtivas = false;
      permitirVazios = false;
    });
    await controller.apagarRascunho();
  }

  // ----------------------------------------------------------------- copiar

  Future<void> _copiar() async {
    final opcoes = await controller.refeicoesParaCopiar();
    if (!mounted) return;
    if (opcoes.isEmpty) {
      AppPopups.info('nenhuma_refeicao_para_copiar'.tr);
      return;
    }
    final escolhida = await AppPopups.choose<MealModel>(
      title: 'copiar_refeicao'.tr,
      message: 'copiar_refeicao_desc'.tr,
      icon: Icons.content_copy_rounded,
      options: [
        for (final meal in opcoes)
          PopupOption(
            value: meal,
            label: (meal.main ?? '').trim().isEmpty ? '—' : meal.main!.trim(),
            description: CardapioPrevia.descreverDestino(meal),
          ),
      ],
    );
    if (escolhida == null || !mounted) return;
    _preencher(escolhida);
    _agendarRascunho();
  }

  // ---------------------------------------------------------------- enviar

  Future<void> _revisarEEnviar() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;

    final conteudo = _conteudo();
    final destinos = _editando
        ? controller.menuController.mealsPressedOnto.toList()
        : controller.refeicoesParaPublicar(conteudo);

    if (!_editando &&
        (controller.turnos.isEmpty || controller.rus.isEmpty)) {
      AppPopups.warning('selecione_turno_e_ru_msg'.tr,
          title: 'selecione_turno_e_ru'.tr);
      return;
    }
    if (destinos.isEmpty) {
      AppPopups.warning('nenhuma_combinacao_valida_msg'.tr,
          title: 'nenhuma_combinacao_valida'.tr);
      return;
    }

    final confirmou = await AppPopups.sheet<bool>(
      title: _editando ? 'revisar_alteracoes'.tr : 'revisar_cardapio'.tr,
      icon: Icons.fact_check_outlined,
      child: CardapioPrevia(conteudo: conteudo, destinos: destinos),
      actions: (ctx) => [
        AppSheetButton.primary(
          label: _editando ? 'salvar_alteracoes'.tr : 'publicar'.tr,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
        AppSheetButton.secondary(
          label: 'voltar_e_editar'.tr,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
      ],
    );
    if (confirmou != true || !mounted) return;

    _rascunhoTimer?.cancel();
    final ok = _editando
        ? await controller.editar(conteudo, destinos)
        : await controller.publicar(destinos);
    if (ok && mounted) {
      _encerrado = true;
      Navigator.of(context).pop();
    }
  }

  // ------------------------------------------------------------------ telas

  Widget _secao(String titulo, {Widget? acao}) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                titulo,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ?acao,
          ],
        ),
      );

  /// Chip próprio do formulário. Os chips do Material pegam as cores do tema
  /// claro do app (fundo branco com texto branco); este fica sempre legível
  /// no fundo escuro.
  Widget _chip({
    required String label,
    required bool selecionado,
    required VoidCallback onTap,
    Color? cor,
    IconData? icone,
    bool destaque = false,
  }) {
    final corSelecionado = cor ?? AppColors.mediumBlue();
    final Color fundo = selecionado
        ? corSelecionado.withValues(alpha: 0.9)
        : Colors.white.withValues(alpha: destaque ? 0.0 : 0.10);
    final Color borda = selecionado
        ? corSelecionado
        : (destaque
            ? AppColors.lightBlue()
            : Colors.white.withValues(alpha: 0.35));
    final Color texto = destaque && !selecionado
        ? AppColors.lightBlue()
        : Colors.white;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: fundo,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borda, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selecionado || icone != null) ...[
                Icon(selecionado ? Icons.check_rounded : icone,
                    size: 18, color: texto),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: texto,
                  fontSize: 14,
                  fontWeight: selecionado ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _alternar<T>(RxList<T> lista, T valor) {
    lista.contains(valor) ? lista.remove(valor) : lista.add(valor);
    _agendarRascunho();
  }

  Widget _switch(String titulo, bool valor, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(titulo, style: const TextStyle(color: Colors.white)),
        value: valor,
        activeThumbColor: Colors.white,
        activeTrackColor: AppColors.mediumBlue(),
        onChanged: onChanged,
      );

  Widget _ondeEQuando() {
    return Obx(() {
      final turnos = controller.turnos.toList();
      final rus = controller.rus.toList();
      final dias = controller.dias.toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _secao('onde_e_quando'.tr),
          Text('selecione_os_turnos'.tr,
              style: TextStyle(color: AppColors.lightBlue())),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final turno in TurnoRefeicao.values)
              _chip(
                label: turno.name.tr,
                selecionado: turnos.contains(turno),
                onTap: () => _alternar(controller.turnos, turno),
              ),
          ]),
          const SizedBox(height: 16),
          Text('selecione_os_campus'.tr,
              style: TextStyle(color: AppColors.lightBlue())),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final campus in Campus.todos)
              _chip(
                label: campus.name,
                cor: campus.colorId.color,
                selecionado:
                    rus.contains(Campus.getSigla(campus.name)),
                onTap: () => _alternar(
                    controller.rus, Campus.getSigla(campus.name)),
              ),
          ]),
          const SizedBox(height: 16),
          Text('datas'.tr, style: TextStyle(color: AppColors.lightBlue())),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            // As datas escolhidas aparecem marcadas; tocar abre o calendário.
            for (final d in dias)
              _chip(
                label: '${d.day.toString().padLeft(2, '0')}/'
                    '${d.month.toString().padLeft(2, '0')}',
                selecionado: true,
                onTap: () => controller.selecionarDias(context),
              ),
            _chip(
              label: 'escolher_datas'.tr,
              selecionado: false,
              destaque: true,
              icone: Icons.edit_calendar_outlined,
              onTap: () => controller.selecionarDias(context),
            ),
          ]),
        ],
      );
    });
  }

  Widget _refeicoesEmEdicao() {
    final selecionadas = controller.menuController.mealsPressedOnto.toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'alterando_refeicoes'.trParams({'count': '${selecionadas.length}'}),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final meal in selecionadas)
            Text('• ${CardapioPrevia.descreverDestino(meal)}',
                style: TextStyle(color: AppColors.lightBlue())),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Obx(() {
        final sugestoes = controller.sugestoes.value;
        final obrigatorio = !permitirVazios;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (_editando) _refeicoesEmEdicao(),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _copiar,
                    icon: const Icon(Icons.content_copy_rounded),
                    label: Text('copiar_refeicao'.tr),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.35)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                if (!_editando) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'limpar_formulario'.tr,
                    onPressed: _limparFormulario,
                    icon: const Icon(Icons.cleaning_services_outlined,
                        color: Colors.white),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            _secao('pratos'.tr),
            CardapioCampoPrato(
              campo: CampoPrato.principal,
              label: 'prato_principal'.tr,
              prato: principal,
              ingredientes: principalIngr,
              sugestoes: sugestoes,
              obrigatorio: obrigatorio,
            ),
            CardapioCampoPrato(
              campo: CampoPrato.guarnicao,
              label: 'guarnicao'.tr,
              prato: guarnicao,
              ingredientes: guarnicaoIngr,
              sugestoes: sugestoes,
              obrigatorio: obrigatorio,
            ),
            CardapioCampoPrato(
              campo: CampoPrato.acompanhamento,
              label: 'acompanhamento'.tr,
              prato: acompanhamento,
              ingredientes: acompanhamentoIngr,
              sugestoes: sugestoes,
              obrigatorio: obrigatorio,
            ),
            CardapioCampoPrato(
              campo: CampoPrato.salada,
              label: 'salada_1'.tr,
              prato: salada1,
              sugestoes: sugestoes,
              obrigatorio: obrigatorio,
            ),
            CardapioCampoPrato(
              campo: CampoPrato.salada,
              label: 'salada_2'.tr,
              prato: salada2,
              sugestoes: sugestoes,
              obrigatorio: obrigatorio,
            ),
            CardapioCampoPrato(
              campo: CampoPrato.sobremesa,
              label: 'sobremesa'.tr,
              prato: sobremesa,
              sugestoes: sugestoes,
              obrigatorio: obrigatorio,
            ),
            _switch('permitir_campos_nulos'.tr, permitirVazios, (v) {
              setState(() => permitirVazios = v);
              _agendarRascunho();
            }),
            _switch('adicionar_observacoes'.tr, observacoesAtivas, (v) {
              setState(() {
                observacoesAtivas = v;
                if (v && observ.text.trim().isEmpty) {
                  observ.text = 'aviso_gluten_lactose'.tr;
                }
              });
              _agendarRascunho();
            }),
            if (observacoesAtivas)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: TextFormField(
                  controller: observ,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 144,
                  style: cardapioInputTextStyle,
                  cursorColor: AppColors.lightBlue(),
                  decoration:
                      cardapioInputDecoration(label: 'observacoes'.tr),
                ),
              ),
            if (!_editando) ...[
              const SizedBox(height: 8),
              _ondeEQuando(),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed:
                  controller.canCreate.value ? _revisarEEnviar : null,
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(
                _editando ? 'revisar_alteracoes'.tr : 'revisar_e_publicar'.tr,
              ),
              style: FilledButton.styleFrom(
                backgroundColor:
                    _editando ? Colors.amber.shade700 : AppColors.mediumBlue(),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                textStyle: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        );
      }),
    );
  }
}
