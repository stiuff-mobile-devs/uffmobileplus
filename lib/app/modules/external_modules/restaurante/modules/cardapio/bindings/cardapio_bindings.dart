import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/external_modules_services.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/details_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/meal_form_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/restaurants_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/menu_controller.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/controller/user_data_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/google_groups_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/cardapio_info_controller.dart';

import '../data/repository/restaurant_repository.dart';
import '../services/cardapio_claims_service.dart';
import '../services/cardapio_service.dart';
import '../services/cardapio_situacao_service.dart';

/// Só a camada de dados do cardápio (repositório + [CardapioService]). É o que
/// a Home usa para o card do RU favorito: sem controllers de tela e sem a
/// verificação de admin.
class CardapioServiceBindings implements Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<RestaurantRepository>()) {
      Get.lazyPut<RestaurantRepository>(() => RestaurantRepository(),
          fenix: true);
    }
    if (!Get.isRegistered<CardapioService>()) {
      Get.lazyPut<CardapioService>(() => CardapioService(Get.find()),
          fenix: true);
    }
    // Situação aberto/fechado dos RUs (Remote Config do cardapioru).
    if (!Get.isRegistered<CardapioSituacaoService>()) {
      Get.lazyPut<CardapioSituacaoService>(() => CardapioSituacaoService(),
          fenix: true);
    }
  }
}

class CardapioBindings implements Bindings {
  @override
  void dependencies() {
    // Permite abertura direta via deep link sem depender do fluxo da Home.
    if (!Get.isRegistered<UserDataController>()) {
      Get.put<UserDataController>(UserDataController(), permanent: true);
    }
    if (!Get.isRegistered<ExternalModulesServices>()) {
      Get.put<ExternalModulesServices>(ExternalModulesServices(), permanent: true);
    }

    CardapioServiceBindings().dependencies();
    if (!Get.isRegistered<CardapioClaimsService>()) {
      Get.lazyPut<CardapioClaimsService>(() => CardapioClaimsService(),
          fenix: true);
    }

    Get.put<RestaurantsController>(RestaurantsController());
    Get.put<MenuController>(MenuController());
    Get.put<MealFormController>(MealFormController());
    Get.put<DetailsController>(DetailsController());

    Get.lazyPut(() => CardapioGoogleGroupsController());
    Get.lazyPut(() => CardapioInfoController(), fenix: true);
  }
}
