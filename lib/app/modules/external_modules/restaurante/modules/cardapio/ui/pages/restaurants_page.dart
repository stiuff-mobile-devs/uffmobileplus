import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';

import '../../../../utils/restaurante_help.dart';
import '../../controller/restaurants_controller.dart';
import '../../data/models/campus_model.dart';
import '../../services/cardapio_service.dart';
import '../widgets/cardapio_ui.dart';
import 'meal_form_page.dart';
import 'menu_page.dart';

/// Lista dos RUs. O favorito fica no topo e é o que aparece na Home.
class RestaurantsPage extends StatefulWidget {
  const RestaurantsPage({super.key});

  @override
  State<RestaurantsPage> createState() => _RestaurantsPageState();
}

class _RestaurantsPageState extends State<RestaurantsPage> {
  final RestaurantsController restaurantsController =
      Get.find<RestaurantsController>();
  final CardapioService _service = Get.find<CardapioService>();

  @override
  void initState() {
    super.initState();
    _verificarFavorito();
  }

  Future<void> _verificarFavorito() async {
    final nome = await _service.nomeFavorito();
    if (nome == null && mounted) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _escolherFavorito(obrigatorio: true));
    }
  }

  Future<void> _escolherFavorito({bool obrigatorio = false}) async {
    final atual = _service.ruFavorito.value;
    final escolha = await AppPopups.choose<String>(
      title: 'restaurante_padrao'.tr,
      message: 'restaurante_padrao_desc'.tr,
      icon: Icons.restaurant_rounded,
      selected: atual,
      // Na primeira vez a escolha é obrigatória.
      dismissible: !obrigatorio,
      options: [
        for (final loc in restaurantsController.locations)
          PopupOption(
            value: loc.name,
            label: loc.name,
            icon: Icons.storefront_outlined,
            color: loc.colorId.color,
          ),
      ],
    );
    if (escolha != null) await _service.definirFavorito(escolha);
  }

  List<Campus> _ordenados(String? favorito) {
    final lista = List<Campus>.from(restaurantsController.locations);
    if (favorito != null) {
      lista.sort((a, b) {
        if (a.name == favorito) return -1;
        if (b.name == favorito) return 1;
        return 0;
      });
    }
    return lista;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: AppBars.build(
        title: 'restaurantes'.tr,
        actions: [
          IconButton(
            icon: const Icon(Icons.star_outline_rounded),
            onPressed: _escolherFavorito,
            tooltip: 'trocar_restaurante_padrao'.tr,
          ),
          AppBars.helpAction(RestauranteHelp.cardapio),
        ],
      ),
      floatingActionButton: Obx(() {
        final admin =
            restaurantsController.googleGroupsController.isAdmin.value ?? false;
        if (!admin) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          backgroundColor: AppColors.mediumBlue(),
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: Text('nova_refeicao'.tr),
          onPressed: () => Get.to(() => const MealFormPage(),
              transition: Transition.rightToLeft),
        );
      }),
      body: Obx(() {
        final favorito = _service.ruFavorito.value;
        final lista = _ordenados(favorito);
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          itemCount: lista.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) => _RuCard(
            campus: lista[i],
            favorito: lista[i].name == favorito,
            onTap: () => Get.to(() => MenuPage(location: lista[i]),
                transition: Transition.rightToLeft),
          ),
        );
      }),
    );
  }
}

class _RuCard extends StatelessWidget {
  final Campus campus;
  final bool favorito;
  final VoidCallback onTap;

  const _RuCard({
    required this.campus,
    required this.favorito,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final aberto = Campus.isActive(Campus.getSigla(campus.name));
    return CardapioCard(
      cor: campus.colorId.color,
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              campus.iconImgPath ?? '',
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 56,
                height: 56,
                color: campus.colorId.color.withValues(alpha: 0.3),
                child: const Icon(Icons.restaurant, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        campus.name,
                        style: CardapioUi.titulo,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (favorito) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.star_rounded,
                          color: Colors.amber.shade400, size: 18),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  campus.address,
                  style: CardapioUi.secundario,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                CardapioStatusChip(aberto: aberto),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded,
              color: Colors.white.withValues(alpha: 0.6)),
        ],
      ),
    );
  }
}
