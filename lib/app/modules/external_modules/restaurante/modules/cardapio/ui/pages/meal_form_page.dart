import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../../../../routes/app_routes.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';
import '../../controller/google_groups_controller.dart';
import '../../controller/restaurants_controller.dart';
import '../../data/models/meal_model.dart';
import '../widgets/meal_form_widget.dart';

class MealFormPage extends StatefulWidget {
  final MealModel? predefinition;
  const MealFormPage({super.key, this.predefinition});

  @override
  State<MealFormPage> createState() => _MealFormPageState();
}

class _MealFormPageState extends State<MealFormPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _confirmarPermissao());
  }

  /// Toda abertura do formulário refaz a verificação de nutricionista no
  /// servidor: quem saiu do grupo Google perde o acesso aqui.
  Future<void> _confirmarPermissao() async {
    AppPopups.showLoading('verificando_permissao'.tr);
    final ok =
        await Get.find<CardapioGoogleGroupsController>().confirmarParaPublicar();
    AppPopups.hideLoading();
    if (!ok && mounted) {
      Get.back();
      AppPopups.error(
        'msg_sem_permissao_cardapio'.tr,
        title: 'sem_permissao_cardapio_titulo'.tr,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder(
      builder: (RestaurantsController restaurantsController) {
        return Scaffold(
          backgroundColor: AppColors.darkBlue(),
          appBar: AppBars.build(
            title: 'formulario_refeicao'.tr,
            actions: [
              IconButton(
                  onPressed: () {
                    Get.toNamed(Routes.WEB_VIEW, arguments: {
                      'url':
                          'https://citsmart.uff.br/citsmart/pages/knowledgeBasePortal/knowledgeBasePortal.load#/knowledge/4060',
                      'title': 'restaurant'.tr
                    });
                  },
                  icon: const Icon(Icons.question_mark)),
            ],
          ),
          body: (widget.predefinition != null)
              ? MealFormWidget(predefinition: widget.predefinition)
              : const MealFormWidget(),
        );
      },
    );
  }
}
