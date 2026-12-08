import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/ui/widgets/responsive_uff_logo.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';

import '../../controller/menu_controller.dart' as menu;
import '../../data/models/campus_model.dart';
import '../../data/models/meal_model.dart';
import '../../utils/cardapio_app_bar.dart';
import '../../utils/cardapio_janela.dart';
import '../widgets/cardapio_refresh_button.dart';
import '../widgets/cardapio_escolher_ru.dart';
import '../widgets/cardapio_ru_carrossel.dart';
import '../widgets/cardapio_ui.dart';
import '../widgets/ru_situacao_sheet.dart';
import 'cardapio_historico_page.dart';
import 'details_page.dart';
import 'meal_form_page.dart';

/// Cardápio de um RU: cabeçalho com foto, situação e horários, e as
/// refeições de hoje em diante agrupadas por dia.
class MenuPage extends StatefulWidget {
  final Campus location;
  const MenuPage({super.key, required this.location});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final menu.MenuController menuController = Get.find<menu.MenuController>();
  final GlobalKey<CardapioRuCarrosselState> _carrossel = GlobalKey();

  /// RU na tela agora (muda pelas setas, pelo arrasto ou pela lista).
  late Campus _campus = widget.location;

  @override
  void initState() {
    menuController.abrir(widget.location);
    super.initState();
  }

  /// Troca de RU: o cardápio de todos já está no aparelho; `abrir` só busca
  /// no servidor se a regra das janelas mandar.
  void _trocarPara(Campus campus) {
    if (campus.name == _campus.name) return;
    setState(() => _campus = campus);
    menuController.abrir(campus);
  }

  Future<void> _escolherNaLista() async {
    final campus = await escolherRu(
      titulo: 'escolher_restaurante'.tr,
      selecionado: _campus.name,
    );
    if (campus == null) return;
    // O carrossel anima até o RU e avisa pelo onMudou.
    _carrossel.currentState?.irPara(campus);
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<menu.MenuController>(
      builder: (controller) {
        final visiveis = controller.refeicoesVisiveis;
        return Scaffold(
          backgroundColor: AppColors.darkBlue(),
          appBar: cardapioAppBar(
            titleWidget: InkWell(
              onTap: _escolherNaLista,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _campus.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down_rounded,
                        color: Colors.white),
                  ],
                ),
              ),
            ),
            acoes: [
              // Só nutricionistas: abrir/fechar o RU fora do horário.
              if (controller.isAdmin)
                IconButton(
                  tooltip: 'ru_situacao_acao'.tr,
                  onPressed: () => alterarSituacaoRu(context, _campus),
                  icon: const Icon(Icons.storefront_outlined),
                ),
              IconButton(
                tooltip: 'historico_cardapio'.tr,
                onPressed: () => Get.to(
                  () => CardapioHistoricoPage(location: _campus),
                  transition: Transition.rightToLeft,
                ),
                icon: const Icon(Icons.history),
              ),
              CardapioRefreshButton(onPressed: controller.atualizar),
            ],
          ),
          floatingActionButton: Obx(() {
            final admin = controller.restaurantController
                    .googleGroupsController.isAdmin.value ??
                false;
            if (!admin || controller.mealsPressedOnto.isNotEmpty) {
              return const SizedBox.shrink();
            }
            return FloatingActionButton.extended(
              backgroundColor: AppColors.mediumBlue(),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: Text('nova_refeicao'.tr),
              onPressed: () => Get.to(() => const MealFormPage(),
                  transition: Transition.rightToLeft),
            );
          }),
          bottomNavigationBar: Obx(() => controller.mealsPressedOnto.isEmpty
              ? const SizedBox.shrink()
              : _BarraSelecao(controller: controller)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              CardapioRuCarrossel(
                key: _carrossel,
                rus: Campus.todos,
                paginaInicial: Campus.todos
                    .indexWhere((c) => c.name == widget.location.name)
                    .clamp(0, Campus.todos.length - 1),
                onMudou: _trocarPara,
              ),
              const SizedBox(height: 12),
              _InfoRu(campus: _campus),
              if (controller.isAdmin) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.touch_app_outlined,
                        size: 16, color: AppColors.lightBlue()),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('dica_admin_cardapio'.tr,
                          style: CardapioUi.secundario),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              if (controller.carregando && visiveis.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: Center(child: ResponsiveUffLogo(height: 40)),
                )
              else if (visiveis.isEmpty)
                CardapioMensagem(
                  icone: Icons.restaurant_menu_rounded,
                  texto: 'nenhuma_refeicao_disponivel_refeitorio'.tr,
                )
              else
                ..._porDia(controller, visiveis),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _porDia(menu.MenuController c, List<MealModel> meals) {
    final widgets = <Widget>[];
    String? diaAtual;
    for (final meal in meals) {
      final d = meal.dataHora;
      final dia = '${d.year}-${d.month}-${d.day}';
      if (dia != diaAtual) {
        diaAtual = dia;
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 10),
          child: Text(
            CardapioUi.tituloDoDia(d),
            style: TextStyle(
              color: AppColors.lightBlue(),
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ));
      }
      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _RefeicaoCard(controller: c, meal: meal),
      ));
    }
    return widgets;
  }
}

/// Endereço e horários do RU da tela (abaixo do carrossel).
class _InfoRu extends StatelessWidget {
  final Campus campus;
  const _InfoRu({required this.campus});

  @override
  Widget build(BuildContext context) {
    final sigla = Campus.getSigla(campus.name);
    final schedule = Campus.getSchedule(sigla);
    String? faixa(int inicio, int fim) =>
        schedule[inicio] == 'null' || schedule[fim] == 'null'
            ? null
            : '${schedule[inicio].substring(11, 16)} ${'as'.tr} '
                '${schedule[fim].substring(11, 16)}';
    final almoco = faixa(0, 1);
    final jantar = faixa(2, 3);

    return CardapioCard(
      cor: campus.colorId.color,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.place_outlined,
                  size: 18, color: AppColors.lightBlue()),
              const SizedBox(width: 6),
              Expanded(
                child: Text(campus.address, style: CardapioUi.secundario),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              if (almoco != null)
                _Horario(
                    icone: Icons.wb_sunny_outlined,
                    titulo: 'almoco'.tr,
                    faixa: almoco),
              if (jantar != null)
                _Horario(
                    icone: Icons.nightlight_outlined,
                    titulo: 'jantar'.tr,
                    faixa: jantar),
            ],
          ),
        ],
      ),
    );
  }
}

class _Horario extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String faixa;

  const _Horario(
      {required this.icone, required this.titulo, required this.faixa});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 18, color: AppColors.lightBlue()),
        const SizedBox(width: 6),
        Text('$titulo ', style: CardapioUi.secundario),
        Text(faixa,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _RefeicaoCard extends StatelessWidget {
  final menu.MenuController controller;
  final MealModel meal;

  const _RefeicaoCard({required this.controller, required this.meal});

  void _abrirDetalhes() => Get.to(() => DetailsPage(meal: meal),
      transition: Transition.rightToLeft);

  @override
  Widget build(BuildContext context) {
    final d = meal.dataHora;
    final hora =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    // Refeição de hoje cujo turno já acabou: continua na tela, mais apagada.
    final encerrada =
        CardapioExibicao.encerrada(d, meal.campus, DateTime.now());

    final card = Obx(() {
      final selecionado = controller.estaSelecionada(meal);
      final modoSelecao = controller.mealsPressedOnto.isNotEmpty;
      return CardapioCard(
        cor: Campus.getColor(meal.campus ?? ''),
        selecionado: selecionado,
        onTap: modoSelecao
            ? () => controller.alternarSelecao(meal)
            : _abrirDetalhes,
        onLongPress: () => controller.alternarSelecao(meal),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(CardapioUi.iconeDoTurno(d),
                    color: AppColors.lightBlue(), size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('${CardapioUi.turno(d)} · $hora',
                      style: CardapioUi.titulo),
                ),
                if (encerrada) ...[
                  const SizedBox(width: 8),
                  const CardapioEncerradoChip(),
                ],
                const Spacer(),
                if (selecionado)
                  const Icon(Icons.check_circle_rounded, color: Colors.amber)
                else
                  TextButton.icon(
                    onPressed: _abrirDetalhes,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text('ver_cartaz'.tr),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.lightBlue(),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _Item('prato_principal'.tr, meal.main, meal.mainIngr),
            _Item('guarnicao'.tr, meal.garnish, meal.garnishIngr),
            _Item('acompanhamento'.tr, meal.side, meal.sideIngr),
            _Item('salada_1'.tr, meal.salad1),
            _Item('salada_2'.tr, meal.salad2),
            _Item('sobremesa'.tr, meal.dessert),
            if ((meal.observ ?? '').trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline,
                        size: 16, color: Colors.amber.shade300),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        meal.observ!.trim(),
                        style: TextStyle(
                            color: Colors.amber.shade100, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    });

    final Widget visivel =
        encerrada ? Opacity(opacity: 0.6, child: card) : card;

    if (!controller.isAdmin) return visivel;

    // Nutricionista: deslizar para a esquerda exclui (com confirmação). O
    // cartão some quando o cardápio for relido, não antes.
    return Dismissible(
      key: ValueKey('${meal.campus}-${meal.date}-${meal.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: Colors.red.shade700,
          borderRadius: BorderRadius.circular(CardapioUi.raio),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        if (await controller.confirmarExclusao()) {
          await controller.removeMeals([meal]);
          controller.clear();
        }
        return false;
      },
      child: visivel,
    );
  }
}

class _Item extends StatelessWidget {
  final String rotulo;
  final String? prato;
  final String? ingredientes;

  const _Item(this.rotulo, this.prato, [this.ingredientes]);

  @override
  Widget build(BuildContext context) {
    final texto = (prato ?? '').trim();
    if (texto.isEmpty || texto == '-') return const SizedBox.shrink();
    final ingr = (ingredientes ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo.toUpperCase(),
            style: TextStyle(
              color: AppColors.lightBlue().withValues(alpha: 0.8),
              fontSize: 11,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            texto,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (ingr.isNotEmpty && ingr != '-')
            Text(ingr, style: CardapioUi.secundario),
        ],
      ),
    );
  }
}

class _BarraSelecao extends StatelessWidget {
  final menu.MenuController controller;
  const _BarraSelecao({required this.controller});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        decoration: BoxDecoration(
          color: AppColors.darkBlue(),
          border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: 'limpar_selecao'.tr,
              onPressed: controller.clear,
              icon: const Icon(Icons.close, color: Colors.white),
            ),
            Expanded(
              child: Text(
                'refeicoes_selecionadas'.trParams(
                    {'count': '${controller.mealsPressedOnto.length}'}),
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            Obx(() => TextButton.icon(
                  onPressed: controller.canEdit.value
                      ? () => controller
                          .handleEditAction(controller.mealsPressedOnto)
                      : null,
                  icon: const Icon(Icons.edit_outlined),
                  label: Text('editar'.tr),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.amber.shade300,
                    disabledForegroundColor:
                        Colors.white.withValues(alpha: 0.3),
                  ),
                )),
            TextButton.icon(
              onPressed: () =>
                  controller.handleDeleteAction(controller.mealsPressedOnto),
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text('excluir'.tr),
              style:
                  TextButton.styleFrom(foregroundColor: Colors.red.shade300),
            ),
          ],
        ),
      ),
    );
  }
}
