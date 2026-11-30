import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/controller/uniteve_info_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/repository/uniteve_repository.dart';

class UniteveInfoBindings implements Bindings {
  @override
  void dependencies() {
    // Normalmente já registrado pela tela da UniTV; aqui para o caso de a
    // tela de informações ser aberta direto.
    Get.lazyPut<UniteveRepository>(() => UniteveRepository());
    Get.lazyPut<UniteveInfoController>(() => UniteveInfoController());
  }
}
