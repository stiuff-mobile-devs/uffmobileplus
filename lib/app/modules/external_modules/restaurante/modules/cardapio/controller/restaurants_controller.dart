import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/controller/google_groups_controller.dart';
import '../data/models/campus_model.dart';

class RestaurantsController extends GetxController {
  RestaurantsController();

  CardapioGoogleGroupsController googleGroupsController = Get.put(CardapioGoogleGroupsController());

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
}
