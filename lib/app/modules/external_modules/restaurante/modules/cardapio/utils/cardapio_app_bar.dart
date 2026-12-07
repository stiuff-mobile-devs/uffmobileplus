import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';

import '../ui/pages/cardapio_info_page.dart';

/// AppBar padrão das telas do cardápio (mesma ideia da `catracaAppBar`):
/// título, ações da tela e o botão "?" que abre as informações do cardápio
/// (conta Google, permissão de nutricionista, situação do cardápio, manual).
PreferredSizeWidget cardapioAppBar({
  String? title,
  Widget? titleWidget,
  List<Widget> acoes = const [],
  bool mostrarInfo = true,
}) {
  return AppBars.build(
    title: title,
    titleWidget: titleWidget,
    actions: [
      ...acoes,
      if (mostrarInfo)
        IconButton(
          tooltip: 'cardapio_info_titulo'.tr,
          icon: const Icon(Icons.help_outline_rounded),
          onPressed: () => Get.to(() => const CardapioInfoPage(),
              transition: Transition.rightToLeft),
        ),
    ],
  );
}
