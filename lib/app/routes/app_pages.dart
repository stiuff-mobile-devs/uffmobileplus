import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/leitor_qr_code.dart';
import 'package:uffmobileplus/app/modules/external_modules/carteirinha_validador/bindings/carteirinha_validador_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/carteirinha_validador/ui/carteirinha_validador_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/carteirinha_validador/ui/pages/resultado_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/connections/bindings/connections_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/connections/ui/connections_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/ead/bindings/ead_binding.dart';
import 'package:uffmobileplus/app/modules/external_modules/ead/ui/ead_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/bibliotecas/binding/bibliotecas_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/bibliotecas/web_page/binding/web_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/bibliotecas/web_page/ui/web_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/bibliotecas/ui/bibliotecas_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/busuff/binding/busuff_binding.dart';
import 'package:uffmobileplus/app/modules/external_modules/busuff/ui/busuff_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/cdc/bindings/cdc_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/cdc/bindings/cdc_info_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/cdc/ui/cdc_info_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/cdc/ui/cdc_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/banco_de_ideias/binding/banco_de_ideias_binding.dart';
import 'package:uffmobileplus/app/modules/external_modules/banco_de_ideias/ui/banco_de_ideias_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/carteirinha_digital/binding/carteirinha_digital_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/carteirinha_digital/ui/carteirinha_digital_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/carteirinha_digital/binding/carteirinha_info_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/carteirinha_digital/ui/carteirinha_info_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/repositorio_institucional/bindings/repositorio_institucional_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/repositorio_institucional/ui/repositorio_institucional_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/internacional/bindings/internacional_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/internacional/ui/internacional_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/central_de_atendimento/bindings/central_de_atendimento_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/central_de_atendimento/ui/central_de_atendimento_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/bindings/restaurante_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/papers/bindings/papers_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/papers/ui/papers_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/balance_statement/bindings/balance_statement_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/balance_statement/ui/balance_statement_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/bindings/cardapio_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/pay_restaurant/bindings/pay_restaurant_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/pay_restaurant/ui/pages/pay_help_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/pay_restaurant/ui/pages/pay_ticket_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/pay_restaurant/ui/pay_restaurant_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/recharge_card/bindings/recharge_card_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/recharge_card/ui/pages/recharge_card_pay.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/recharge_card/ui/recharge_card_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/transcript/binding/transcript_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/transcript/ui/transcript_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/radio/bindings/radio_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/radio/ui/radio_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/bindings/catraca_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/ui/catraca_online_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/ui/pages/catraca_info_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/ui/pages/resultado_detalhado_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/ui/pages/resultado_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/ui/pages/validar_manualmente_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/ui/pages/validar_pagamento_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/catraca/utils/leitor_qr_code.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/ui/restaurant_modules_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/bindings/uniteve_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/bindings/uniteve_info_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/ui/uniteve_info_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/ui/uniteve_contato_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/ui/uniteve_historia_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/ui/uniteve_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/bindings/choose_profile_bindings.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/ui/choose_profile_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/dashboard/bindings/dashboard_binding.dart';
import 'package:uffmobileplus/app/modules/internal_modules/dashboard/bindings/settings_binding.dart';
import 'package:uffmobileplus/app/modules/internal_modules/dashboard/ui/pages/settings/about_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/dashboard/ui/pages/settings/settings_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/study_plan/binding/study_plan_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/study_plan/ui/study_plan_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/lock_develop_mode/bindings/lock_develop_mode_binding.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/binding/login_bindings.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/modules/google/bindings/auth_google_bindings.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/modules/iduff/bindings/auth_iduff_bindings.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/modules/iduff/ui/auth_iduff_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/splash/bindings/splash_bindings.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/bindings/user_data_bindings.dart';
import 'package:uffmobileplus/app/modules/internal_modules/web_view/bindings/webview_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/monitora_uff/bindings/monitora_uff_bindings.dart';
import 'package:uffmobileplus/app/modules/external_modules/monitora_uff/ui/monitora_uff_page.dart';
import 'package:uffmobileplus/app/routes/app_routes.dart';
import 'package:uffmobileplus/app/modules/internal_modules/dashboard/ui/dashboard.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/ui/login_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/splash/ui/splash_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/lock_develop_mode/ui/lock_develop_mode_page.dart';
import 'package:uffmobileplus/app/modules/internal_modules/web_view/ui/webview_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/sos/ui/sos_page.dart';
import 'package:uffmobileplus/app/modules/external_modules/sos/bindings/sos_binding.dart';
import '../modules/external_modules/restaurante/modules/cardapio/ui/pages/restaurants_page.dart';
import '../modules/external_modules/restaurante/modules/cardapio/ui/pages/menu_page.dart';
import '../modules/external_modules/restaurante/modules/cardapio/data/models/campus_model.dart';

abstract class AppPages {
  static final pages = [
    GetPage(
      name: Routes.SPLASH,
      page: () => SplashPage(),
      bindings: [
        SplashBindings(),
        LockDevelopModeBinding(),
        AuthIduffBindings(),
        UserDataBindings(),
      ],
    ),

    GetPage(
      name: Routes.YOU_SHALL_NOT_PASS,
      page: () => LockDevelopModePage(),
      binding: LockDevelopModeBinding(),
    ),

    GetPage(
      name: Routes.LOGIN,
      page: () => LoginPage(),
      bindings: [LoginBindings(), AuthGoogleBindings()],
    ),

    GetPage(
      name: Routes.AUTH,
      page: () => AuthIduffPage(),
      bindings: [AuthIduffBindings()],
    ),

    GetPage(
      name: Routes.WEB_VIEW,
      page: () => WebViewPage(),
      binding: WebViewBindings(),
    ),

    GetPage(
      name: Routes.HOME,
      page: () => Dashboard(),
      bindings: [
        DashboardBinding(),
        LoginBindings(),
        AuthGoogleBindings(),
        UserDataBindings(),
        RestauranteBindings(),
        // Só o serviço do cardápio (card do RU favorito), sem as telas
        // nem a verificação de admin.
        CardapioServiceBindings(),
      ],
    ),

    //Restaurante
    GetPage(
      name: Routes.RESTAURANT_MODULES,
      page: () => RestaurantModulesPage(),
      bindings: [RestauranteBindings()],
    ),

    GetPage(
      name: Routes.CATRACA_ONLINE,
      page: () => CatracaOnlinePage(),
      bindings: [CatracaOnlineBindings(),]
    ),

    GetPage(
      name: Routes.VALIDAR_PAGAMENTO,
      page: () => ValidarPagamentoPage(),
      binding: CatracaOnlineBindings(),
    ),

    GetPage(
      name: Routes.RESULTADO_PAGE,
      page: () => ResultadoPage(),
      binding: CatracaOnlineBindings(),
    ),

    GetPage(
      name: Routes.LEITOR_QRCODE,
      page: () => LeitorQrCodePage(),
      binding: CatracaOnlineBindings(),
    ),

    GetPage(
      name: Routes.RESULTADO_DETALHADO_PAGE,
      page: () => ResultadoDetalhadoPage(),
      binding: CatracaOnlineBindings(),
    ),

    GetPage(
      name: Routes.VALIDAR_MANUALMENTE,
      page: () => ValidarManualmentePage(),
      binding: CatracaOnlineBindings(),
    ),

    GetPage(
      name: Routes.CATRACA_INFO,
      page: () => const CatracaInfoPage(),
      binding: CatracaOnlineBindings(),
    ),

    GetPage(
      name: Routes.BANDEJAPP,
      page: () => RestaurantsPage(),
      bindings: [CardapioBindings()],
    ),

    GetPage(
      name: Routes.CARDAPIO_RU,
      page: () => MenuPage(
        location: Get.arguments is Campus
            ? Get.arguments as Campus
            : Campus.todos.first,
      ),
      bindings: [CardapioBindings()],
      transition: Transition.rightToLeft,
    ),

    // Pay Restaurant
    GetPage(
      name: Routes.PAY_RESTAURANT,
      page: () => PayRestaurantPage(),
      bindings: [
        UserDataBindings(),
        AuthIduffBindings(),
        PayRestaurantBindings(),
      ],
    ),

    GetPage(
      name: Routes.PAY_RESTAURANT_HELP,
      page: () => PayHelpPage(),
      binding: PayRestaurantBindings(),
    ),

    GetPage(
      name: Routes.PAY_RESTAURANT_TICKET,
      page: () => PayTicketPage(),
      binding: PayRestaurantBindings(),
    ),

    GetPage(
      name: Routes.RECHARGE_CARD,
      page: () => RechargeCardPage(),
      bindings: [
        UserDataBindings(),
        AuthIduffBindings(),
        RechargeCardBindings(),
      ],
    ),

    GetPage(
      name: Routes.RECHARGE_CARD_PAY,
      page: () => RechargeCardPay(),
      bindings: [RechargeCardBindings()],
    ),

    GetPage(
      name: Routes.REPOSITORIO_INSTITUCIONAL,
      page: () => RepositorioInstitucionalPage(),
      bindings: [RepositorioInstitucionalBindings()],
    ),

    GetPage(
      name: Routes.BALANCE_STATEMENT,
      page: () => BalanceStatementPage(),
      bindings: [
        UserDataBindings(),
        AuthIduffBindings(),
        BalanceStatementBindings(),
      ],
    ),

    GetPage(name: Routes.CDC, page: () => CdcPage(), binding: CdcBindings()),
    GetPage(
      name: Routes.CDC_INFO,
      page: () => const CdcInfoPage(),
      binding: CdcInfoBindings(),
    ),

    GetPage(
      name: Routes.BANCO_DE_IDEIAS,
      page: () => const BancoDeIdeiasPage(),
      binding: BancoDeIdeiasBinding(),
    ),

    GetPage(
      name: Routes.SETTINGS,
      page: () => SettingsPage(),
      bindings: [
        SettingsBinding(),
        AuthGoogleBindings(),
        UserDataBindings(),
        LoginBindings(),
      ],
    ),

    GetPage(name: Routes.ABOUT, page: () => AboutPage()),

    //Carteirinha Digital - Externa
    GetPage(
      name: Routes.CARTEIRINHA_DIGITAL,
      page: () => CarteirinhaDigitalPage(),
      bindings: [
        AuthIduffBindings(),
        CarteirinhaDigitalBindings(),
        UserDataBindings(),
      ],
    ),
    GetPage(
      name: Routes.CARTEIRINHA_INFO,
      page: () => const CarteirinhaInfoPage(),
      binding: CarteirinhaInfoBindings(),
    ),
    // Plano de Estudos - Externo
    GetPage(
      name: Routes.STUDY_PLAN,
      page: () => StudyPlanPage(),
      bindings: [StudyPlanBindings()],
    ),
    GetPage(name: Routes.SOS, page: () => SosPage(), binding: SosBinding()),
    // Radio
    GetPage(
      name: Routes.RADIO,
      page: () => Radio(), 
      bindings: [RadioBindings()],
    ),

    GetPage(
      name: Routes.HISTORICO,
      page: () => TranscriptPage(),
      bindings: [TranscriptBindings()],
    ),

    GetPage(
      name: Routes.CHOOSE_PROFILE,
      page: () => ChooseProfilePage(),
      bindings: [
        AuthIduffBindings(),
        ChooseProfileBindings(),
        UserDataBindings(),
      ],
    ),

    GetPage(
      name: Routes.UNITEVE,
      page: () => UnitevePage(),
      bindings: [UniteveBindings()],
    ),
    GetPage(
      name: Routes.UNITEVE_HISTORIA,
      page: () => UniteveHistoriaPage(),
      bindings: [UniteveBindings()],
    ),
    GetPage(
      name: Routes.UNITEVE_CONTATO,
      page: () => UniteveContatoPage(),
      bindings: [UniteveBindings()],
    ),
    GetPage(
      name: Routes.UNITEVE_INFO,
      page: () => const UniteveInfoPage(),
      binding: UniteveInfoBindings(),
    ),

    GetPage(
      name: Routes.PAPERS,
      page: () => PapersPage(),
      bindings: [PeriodicosBindings()],
    ),

    GetPage(
      name: Routes.MONITORA_UFF,
      page: () => MonitoraUFFPage(),
      bindings: [MonitoraUffBindings(), UserDataBindings()],
    ),

    GetPage(name: Routes.EAD, page: () => EadPage(), binding: EadBinding()),

    GetPage(
      name: Routes.INTERNACIONAL,
      page: () => InternacionalPage(),
      bindings: [InternacionalBindings()],
    ),
    GetPage(
      name: Routes.CENTRAL_DE_ATENDIMENTO,
      page: () => CentralDeAtendimentoPage(),
      bindings: [CentralDeAtendimentoBindings()],
    ),

    //BusUff
    GetPage(
      name: Routes.BUSUFF,
      page: () => BusuffPage(),
      binding: BusuffBinding(),
    ),

    // Bibliotecas
    GetPage(
      name: Routes.BIBLIOTECAS,
      page: () => BibliotecasPage(),
      binding: BibliotecasBindings(),
    ),

    GetPage(
      name: Routes.BIBLIOTECAS_WEB_VIEW,
      page: () => BibliotecasWebPage(),
      binding: BibliotecasWebBindings(),
    ),

    GetPage(
      name: Routes.CONNECTIONS,
      page: () => ConnectionsPage(),
      binding: ConnectionsBindings(),
    ),
    GetPage(
      name: Routes.CARTEIRINHA_VALIDADOR,
      page: () => CarteirinhaValidadorPage(),
      binding: CarteirinhaValidadorBinding(),
    ),

    GetPage(
      name: Routes.CARTEIRINHA_VALIDADOR_RESULTADO,
      page: () => CarteirinhaValidadorResultPage(),
      binding: CarteirinhaValidadorBinding(),
    ),

    GetPage(
      name: Routes.LEITOR_QR_CODE,
      page: () => LeitorQrCode(),
      binding: LeitorQrCodeBinding(),
    ),
  ];
}
