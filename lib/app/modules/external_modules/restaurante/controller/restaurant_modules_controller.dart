import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/repository/user_data_repository.dart';
import 'package:uffmobileplus/app/routes/app_routes.dart';
import 'package:uffmobileplus/app/utils/gdi_groups.dart';
import 'package:uffmobileplus/app/utils/uff_bond_ids.dart';

class RestaurantModulesController extends GetxController {
  RestaurantModulesController();

  UserData _usermodel = UserData();

  final UserDataRepository _userDataRepository = UserDataRepository();

  @override
  Future<void> onInit() async {
    super.onInit();
    await reload();
  }

  /// Relê o usuário salvo e refiltra os módulos (ex.: após um novo login).
  Future<void> reload() async {
    _usermodel = (await _userDataRepository.getUserData()) ?? UserData();

    await filterButtonList(
      _usermodel.profileType ?? ProfileTypes.anonymous,
      _usermodel.gdiGroups ?? <GdiGroups>[],
      _usermodel.gdiGroupsGoogle?.gdiGroups ?? <GdiGroups>[],
    );
  }

  /// Catálogo completo. A lista exibida é sempre filtrada a partir dele
  /// (filtrar a própria lista removia serviços para sempre e um novo login
  /// não conseguia trazê-los de volta).
  final List<RestaurantModules> _allModules = [
    RestaurantModules(
      iconSrc: 'assets/icons/cardapio.svg',
      subtitle: 'menu',
      page: Routes.BANDEJAPP,
      url: '',
      interrogation: false,
      availableFor: everyone,
      gdiGroups: null,
    ),

    RestaurantModules(
      iconSrc: 'assets/restaurant/icons/qr-code.svg',
      subtitle: 'pagar_restaurante',
      page: Routes.PAY_RESTAURANT,
      url: '',
      interrogation: false,
      availableFor: loggedOrUnknownBond,
      gdiGroups: null,
    ),

    RestaurantModules(
      iconSrc: 'assets/restaurant/icons/recarga.svg',
      subtitle: 'recarregar_cartao',
      page: Routes.RECHARGE_CARD,
      url: '',
      interrogation: false,
      availableFor: loggedOrUnknownBond,
      gdiGroups: null,
    ),

    RestaurantModules(
      iconSrc: 'assets/restaurant/icons/saldo-extrato.svg',
      subtitle: 'saldo_e_extrato',
      page: Routes.BALANCE_STATEMENT,
      url: '',
      interrogation: false,
      availableFor: loggedOrUnknownBond,
      gdiGroups: null,
    ),

    RestaurantModules(
      iconSrc: 'assets/icons/validator_qr_code.svg',
      subtitle: 'catraca',
      page: Routes.CATRACA_ONLINE,
      url: '',
      interrogation: false,
      // Vínculo desconhecido vê o restaurante, mas não a catraca.
      availableFor: everyone
          .where((p) => p != ProfileTypes.unknown_bond)
          .toList(),
      gdiGroups: [
        GdiGroups(
          GdiGroupsEnum.controladoresDeAcesso.id,
          'Controladores de Acesso',
          null,
          null,
          null,
        ),
      ],
    ),
  ];

  // Começa com o catálogo completo, como antes, para os atalhos salvos não
  // serem descartados enquanto o filtro do perfil ainda não rodou.
  late final RxList<RestaurantModules> restaurantModulesList = RxList<RestaurantModules>.of(_allModules);

  void navigateTo(
    String route, {
    String webViewUrl = '',
    String appBarTitle = '',
    bool interrogation = false,
  }) {
    Get.toNamed(
      route,
      arguments: {
        'url': webViewUrl,
        'title': appBarTitle,
        'interrogation': interrogation,
      },
    );
  }

  Future<void> filterButtonList(
    ProfileTypes currentProfile,
    List<GdiGroups> currentGdiGroups,
    List<GdiGroups> currentGdiGroupsGoogle,
  ) async {
    restaurantModulesList.assignAll(_allModules.where((button) => !_isHidden(
      button,
      currentProfile,
      currentGdiGroups,
      currentGdiGroupsGoogle,
    )));
  }

  bool _isHidden(
    RestaurantModules button,
    ProfileTypes currentProfile,
    List<GdiGroups> currentGdiGroups,
    List<GdiGroups> currentGdiGroupsGoogle,
  ) {
    bool hasProfile = button.availableFor.contains(currentProfile);
    if (!hasProfile) return true;

    if (button.gdiGroups == null) return false;

    // Catraca: regra única de operador (grupo pelo IdUFF ou pelo Google).
    if (button.gdiGroups!.any(
      (btnGroup) => btnGroup.gid == GdiGroupsEnum.controladoresDeAcesso.id,
    )) {
      return !isCatracaOperator(
        iduffGids: currentGdiGroups.map((g) => g.gid),
        googleGids: currentGdiGroupsGoogle.map((g) => g.gid),
        googleEmails: currentGdiGroupsGoogle.map((g) => g.email),
      );
    }
    bool hasGroupMatch = button.gdiGroups!.any(
      (btnGroup) =>
          currentGdiGroups.any(
            (userGroup) => userGroup.gid == btnGroup.gid,
          ) ||
          currentGdiGroupsGoogle.any(
            (userGroup) => userGroup.gid == btnGroup.gid,
          ),
    );

    return !hasGroupMatch;
  }
}

class RestaurantModules {
  final List<ProfileTypes> availableFor;
  final String iconSrc;
  /// Translation KEY, not display text.
  ///
  /// These lists are field initialisers, evaluated once when the controller is
  /// constructed, so resolving `.tr` here would freeze the label in whatever
  /// language was active at startup. Call `.tr` at the render site instead, so
  /// the label follows `Get.updateLocale`.
  final String subtitle;
  final String page;
  final String? url;
  final bool? interrogation;
  final List<GdiGroups>? gdiGroups;

  const RestaurantModules({
    required this.availableFor,
    required this.iconSrc,
    required this.subtitle,
    required this.page,
    this.url,
    this.interrogation,
    required this.gdiGroups,
  });
}
