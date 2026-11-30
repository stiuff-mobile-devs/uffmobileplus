import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/utils/profile_options.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/modules/iduff/services/auth_iduff_service.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/utils/bond_actions.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/controller/user_data_controller.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_umm_model.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/repository/user_data_repository.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/repository/user_umm_repository.dart';
import 'package:uffmobileplus/app/routes/app_routes.dart';
import 'package:uffmobileplus/app/utils/gdi_groups.dart';
import 'package:uffmobileplus/app/utils/uff_bond_ids.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';

/// O que a tela de Escolha de Perfil mostra.
enum ChooseProfileStatus {
  loading,

  /// Lista de perfis para escolher.
  list,

  /// A busca dos vínculos na UMM falhou (ex.: sem internet).
  loadError,

  /// A UMM respondeu, mas sem vínculo ativo ou só com tipos que o app não
  /// trata (ex.: EAD).
  bondNotFound,
}

class ChooseProfileController extends GetxController {
  ChooseProfileController();

  final UserUmmRepository userUmmRepository = UserUmmRepository();
  final UserDataRepository _userDataRepository = UserDataRepository();

  late final UserDataController _userDataController;
  late final AuthIduffService _auth;

  UserData _user = UserData();
  UserUmmModel userUmm = UserUmmModel();
  String? iduff;

  /// Veio do "Trocar matrícula": sempre mostra a lista, mesmo com um perfil,
  /// e nunca troca o perfil atual sozinho.
  bool askSelection = false;

  final Rx<ChooseProfileStatus> status = ChooseProfileStatus.loading.obs;
  final Rx<ProfileOptions> options = const ProfileOptions().obs;
  final RxBool hasControlPermission = false.obs;

  /// Buscando na UMM. O que já está na tela (lista ou aviso) continua por
  /// baixo do carregamento.
  final RxBool isFetching = true.obs;

  /// Salvando o perfil escolhido (mostra o carregamento por cima da lista).
  final RxBool isSaving = false.obs;

  bool get isBusy => isFetching.value || isSaving.value;

  @override
  void onInit() {
    super.onInit();
    _userDataController = Get.find<UserDataController>();
    _auth = Get.find<AuthIduffService>();
    final args = Get.arguments;
    // `true` vem das Configurações; `'true'` vem do deep link (query).
    askSelection = args is Map &&
        (args['ask_selection'] == true || args['ask_selection'] == 'true');
    _start();
  }

  Future<void> _start() async {
    try {
      iduff = await _userDataRepository.getIduff();
      _user = (await _userDataRepository.getUserData()) ?? UserData();
      _checkControlPermission();
      // Não pula mais direto para a Home com os dados salvos: os vínculos
      // são buscados em toda abertura, para status, curso e perfis ficarem
      // em dia. Se a busca falhar, dá para continuar com os dados salvos.
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'abrir escolha de perfil');
      debugPrint('Erro ao abrir a escolha de perfil: $e');
    }
    await fetchData();
  }

  /// Perfil escolhido antes e salvo no aparelho (aluno ou servidor; não
  /// conta anônimo nem vínculo desconhecido).
  bool get hasSavedProfile =>
      (_user.matricula ?? '').isNotEmpty &&
      everyoneLogged.contains(_user.profileType);

  /// Dados do último vínculo salvo, para o cartão do aviso de erro.
  UserData get savedUser => _user;

  void _checkControlPermission() {
    try {
      // Regra única da catraca: grupo pelo IdUFF ou pelo Google.
      final google = _user.gdiGroupsGoogle?.gdiGroups ?? [];
      hasControlPermission.value = isCatracaOperator(
        iduffGids: (_user.gdiGroups ?? []).map((g) => g.gid),
        googleGids: google.map((g) => g.gid),
        googleEmails: google.map((g) => g.email),
      );
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'verificar permissão de controle de acesso');
      debugPrint("Error checking control permission: $e");
      hasControlPermission.value = false;
    }
  }

  /// Busca os vínculos na UMM. Nenhuma falha aqui desloga: o usuário
  /// pode recarregar ou entrar mesmo assim.
  Future<void> fetchData() async {
    if (isFetching.value && status.value != ChooseProfileStatus.loading) {
      return;
    }
    isFetching.value = true;
    try {
      await _fetch();
    } finally {
      isFetching.value = false;
    }
  }

  Future<void> _fetch() async {
    try {
      userUmm = await userUmmRepository.getUserData(
        iduff,
        await _auth.getAccessToken() ?? "",
      );
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'buscar dados do usuário na umm');
      debugPrint("Error fetching user data: $e");
      userUmm = UserUmmModel();
      options.value = const ProfileOptions();
      status.value = ChooseProfileStatus.loadError;
      return;
    }

    final result = ProfileOptions.fromUmm(userUmm);
    options.value = result;

    if (result.total == 0) {
      debugPrint(
        "Nenhum perfil tratado pelo app (vínculo ativo: ${result.hasActiveBond})",
      );
      status.value = ChooseProfileStatus.bondNotFound;
      return;
    }

    // Abertura normal: o perfil salvo ainda existe na UMM → atualiza os
    // dados dele (status, curso, grupos) e segue para a Home, sem perguntar.
    if (!askSelection && hasSavedProfile) {
      final saved = result.all.where(
        (o) => o.type == _user.profileType && o.matricula == _user.matricula,
      );
      if (saved.isNotEmpty) {
        await choose(saved.first);
        return;
      }
    }

    final single = result.single;
    if (single != null && !askSelection) {
      await choose(single);
      return;
    }

    status.value = ChooseProfileStatus.list;
  }

  /// Toque num perfil da lista (ou escolha automática do único perfil).
  Future<void> choose(ProfileOption option) =>
      _save(option.type, option.matricula);

  /// "Entrar mesmo assim" / "Continuar": entra com o perfil de vínculo
  /// desconhecido (carteirinha e restaurante sem catraca), sem matrícula,
  /// para o app tentar a UMM de novo na próxima abertura. Vindo do "Trocar
  /// matrícula" com um perfil já salvo, volta para a Home sem mudar nada.
  Future<void> enterWithUnknownBond() async {
    if (askSelection && hasSavedProfile) {
      Get.offAllNamed(Routes.HOME);
      return;
    }
    await _save(ProfileTypes.unknown_bond, '');
  }

  /// "Continuar com estes dados" (a UMM falhou e há um perfil salvo): entra
  /// com os dados do último vínculo, sem alterar nada.
  void continueWithSavedProfile() => Get.offAllNamed(Routes.HOME);

  Future<void> _save(ProfileTypes profileType, String matricula) async {
    isSaving.value = true;
    try {
      await _userDataController.saveUserData(userUmm, matricula, profileType);
      Get.offAllNamed(Routes.HOME);
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'salvar dados do perfil escolhido');
      debugPrint("Erro ao salvar dados do perfil ($profileType): $e");
      isSaving.value = false;
      // Se o perfil foi escolhido sozinho, a lista aparece por trás do aviso.
      if (status.value == ChooseProfileStatus.loading) {
        status.value = ChooseProfileStatus.list;
      }
      final retry = await AppPopups.alert(
        title: 'erro_salvar_dados_usuario'.tr,
        message: 'perfil_erro_salvar_msg'.tr,
        type: PopupType.error,
        dismissible: false,
        confirmText: 'tentar_novamente'.tr,
        cancelText: 'sair'.tr,
      );
      if (retry) {
        await _save(profileType, matricula);
      } else {
        await BondActions.logoutIduff();
      }
    } finally {
      isSaving.value = false;
    }
  }

  void goToCarteirinhaPage() {
    Get.toNamed(Routes.CARTEIRINHA_DIGITAL);
  }

  void goToCatracaOnlinePage() {
    Get.toNamed(Routes.CATRACA_ONLINE);
  }
}
