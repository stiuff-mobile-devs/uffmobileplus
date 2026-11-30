import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/controller/uniteve_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/repository/uniteve_repository.dart';

class UniteveBindings implements Bindings {
  @override
  void dependencies() {
    Get.lazyPut<UniteveRepository>(() => UniteveRepository());
    Get.lazyPut<UniteveController>(() => UniteveController());
  }
}
