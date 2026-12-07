import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/google_groups_controller.dart';
import '../data/models/campus_model.dart';

class RestaurantsController extends GetxController {
  RestaurantsController();

  CardapioGoogleGroupsController googleGroupsController = Get.put(CardapioGoogleGroupsController());

  final evenDarkerBlue = const Color.fromRGBO(13, 19, 33, 1);
  final darkBlue = const Color.fromRGBO(26, 38, 64, 1.0);
  final mediumDarkBlue = const Color.fromARGB(255, 53, 69, 106);
  final rareDarkBlue = const Color.fromARGB(255, 38, 54, 90);

  bool isLoading = true;
  List<Campus> get locations => Campus.todos;

  /// 0 - Common Access
  /// 1 - Admin
  int debugMode = 0;
  bool isDebugActive = false;

  bool? isAdminModeEnabled() {
    final bool? isAdmin = googleGroupsController.isAdmin.value;
    if (isAdmin == null) return null;

    return isAdmin && !isDebugActive || (isDebugActive && debugMode == 1);
  }

  @override
  void onInit() {
    Future.delayed(const Duration(seconds: 1), () {
      isLoading = false;
      update();
    });
    super.onInit();
  }
}
