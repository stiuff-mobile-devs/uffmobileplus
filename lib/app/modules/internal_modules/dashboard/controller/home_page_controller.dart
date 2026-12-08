import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uffmobileplus/app/data/services/app_availability_service.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/data/services/external_modules_services.dart';
import 'package:uffmobileplus/app/data/services/deep_link_service.dart';
import 'package:uffmobileplus/app/data/services/responsive_layout_service.dart';
import 'package:uffmobileplus/app/routes/app_routes.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/controller/restaurant_modules_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/campus_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/meal_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/services/cardapio_service.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/services/cardapio_situacao_service.dart';
import 'package:uffmobileplus/app/modules/external_modules/study_plan/data/models/discipline_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/study_plan/data/models/weekday_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/study_plan/data/repository/study_plan_repository.dart';
import 'package:uffmobileplus/app/modules/external_modules/transcript/data/models/transcript_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/transcript/data/repository/transcript_repository.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_playlist.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_video.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/repository/uniteve_repository.dart';
import 'package:uffmobileplus/app/modules/internal_modules/dashboard/controller/external_modules_controller.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/controller/login_controller.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/repository/user_data_repository.dart';
import 'package:uffmobileplus/app/ui/widgets/app_recommendation_dialog.dart';
import 'package:uffmobileplus/app/utils/uff_bond_ids.dart';
import 'package:url_launcher/url_launcher.dart';

class HomePageController extends GetxController {
  final UserDataRepository _userDataRepository = UserDataRepository();
  final StudyPlanRepository _studyPlanRepository = StudyPlanRepository();
  final TranscriptRepository _transcriptRepository = TranscriptRepository();

  late ExternalModulesServices _externalModulesServices;
  late ResponsiveLayoutService _layoutService;

  late ExternalModulesController _externalModulesController;
  late RestaurantModulesController _restaurantModulesController;
  late CardapioService _cardapioService;
  late CardapioSituacaoService _situacaoService;
  Worker? _situacaoWorker;
  Worker? _cardapioWorker;
  Worker? _favoritoWorker;

  RxBool isLoading = false.obs;

  final userName = '--'.obs;
  final userMatricula = ''.obs;
  final userEmail = ''.obs;
  final userCourse = ''.obs;
  final userStatus = ''.obs;
  final userPhotoUrl = ''.obs;

  final shortcutRoutes = <String>[].obs;
  final savedShortcuts = <DashboardShortcut>[].obs;
  final availableToAdd = <DashboardShortcut>[].obs;

  /// Graduação ou pós: só eles têm Plano de estudos e Histórico (mesma regra
  /// dos atalhos em ExternalModulesController).
  final RxBool isStudent = false.obs;

  final RxBool isLoadingTodayClasses = true.obs;
  final RxList<Discipline> todayClasses = <Discipline>[].obs;

  final RxBool isLoadingTranscript = true.obs;
  final Rx<Transcript?> transcriptStats = Rx<Transcript?>(null);

  final RxBool isLoadingCampusMeals = true.obs;
  final RxList<TodayCampusMeal> campusMeals = <TodayCampusMeal>[].obs;

  final RxBool isLoadingNews = true.obs;
  final RxList<HomeNewsItem> news = <HomeNewsItem>[].obs;

  late Worker _servicesWorker;

  ResponsiveLayoutService get layoutService => _layoutService;

  @override
  Future<void> onInit() async {
    super.onInit();
    isLoading.value = true;
    await _loadSectionPrefs();
    // Notícias vêm da rede (YouTube da UniTV): carregam em paralelo, sem
    // segurar a abertura da Home. A seção tem o próprio carregamento.
    unawaited(_loadNews());

    _externalModulesController = Get.find<ExternalModulesController>();
    _restaurantModulesController = Get.find<RestaurantModulesController>();
    _cardapioService = Get.find<CardapioService>();
    _situacaoService = Get.find<CardapioSituacaoService>();
    _layoutService = Get.find<ResponsiveLayoutService>();
    _externalModulesServices = Get.find<ExternalModulesServices>();
    await _externalModulesServices.initialize();

    await _loadProfileData().then((_) async {
      await _loadTodayClasses();
      await _loadTranscriptStats();
    });
    await _bindServicesCatalog();
    await _loadSavedShortcuts();
    await _loadCampusMeals();
    isLoading.value = false;
  }

  @override
  void onReady() {
    super.onReady();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      DeepLinkService().consumePendingNavigation();
    });

    _showAppRecommendationDialog();
  }

  /// Recarrega tudo que depende do usuário logado. Chamado depois de um login
  /// feito com a Home já aberta: o controller não é recriado nesse caso, então
  /// sem isto a dashboard só mostrava os dados novos ao reabrir o app.
  Future<void> reloadSession() async {
    await _externalModulesServices.initialize();
    await _loadProfileData();

    isLoadingTodayClasses.value = true;
    isLoadingTranscript.value = true;
    await Future.wait([_loadTodayClasses(), _loadTranscriptStats()]);

    // Os workers de _bindServicesCatalog ressincronizam os atalhos quando
    // estas listas mudam.
    await Future.wait([
      _externalModulesController.reload(),
      _restaurantModulesController.reload(),
    ]);
    await _loadSavedShortcuts();

    if (Get.isRegistered<LoginController>()) {
      await Get.find<LoginController>().reloadUserData();
    }
  }

  Future<void> _loadProfileData() async {
    try {
      String email = '';

      userName.value =
          _externalModulesServices.getUserName() ??
          _externalModulesServices.getUserNameGoogle() ??
          "";
      isStudent.value = const {
        ProfileTypes.grad,
        ProfileTypes.pos,
      }.contains(_externalModulesServices.getUserProfileType());
      userMatricula.value = _externalModulesServices.getUserMatricula();
      userCourse.value = _externalModulesServices.getUserCourse();
      userStatus.value = _externalModulesServices.getUserStatus();
      userPhotoUrl.value =
          _externalModulesServices.getUserPhotoUrl() ??
          _externalModulesServices.getUserPhotoUrlGoogle() ??
          "";
      try {
        email = await _externalModulesServices.getEmail();
      } catch (e) {}
      userEmail.value = email.isNotEmpty
          ? email
          : _externalModulesServices.getUserEmailGoogle() ?? "";

      debugPrint('''
        👤 --- DADOS DO PERFIL ---
        📛 Nome:      ${userName.value}
        🎓 Matrícula: ${userMatricula.value}
        📚 Curso:     ${userCourse.value}
        ✉️ Email:     ${userEmail.value}
        🖼️ Foto URL:  ${userPhotoUrl.value}
        ---------------------------
        ''');
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'carregar dados do perfil na home');
      isStudent.value = false;
      userName.value = '-';
      userMatricula.value = '-';
      userEmail.value = '-';
      userCourse.value = '-';
      userStatus.value = '';
      userPhotoUrl.value = '';
    }
  }

  Future<void> _loadTodayClasses() async {
    if (!isStudent.value) {
      todayClasses.clear();
      isLoadingTodayClasses.value = false;
      return;
    }
    try {
      final plan = await _studyPlanRepository.getStudyPlan(false);
      final weekday = _weekDayForToday();
      List<Discipline>? disciplines;
      if (weekday != null) {
        disciplines = plan?.plan?[weekday];
        disciplines?.sort((a, b) {
          if (a.startTime == null && b.startTime == null) return 0;
          if (a.startTime == null) return 1;
          if (b.startTime == null) return -1;
          return a.startTime!.compareTo(b.startTime!);
        });
      }
      todayClasses.assignAll(disciplines ?? const <Discipline>[]);
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'carregar aulas do dia na home');
    } finally {
      isLoadingTodayClasses.value = false;
    }
  }

  Future<void> _loadTranscriptStats() async {
    if (!isStudent.value) {
      transcriptStats.value = null;
      isLoadingTranscript.value = false;
      return;
    }
    try {
      final transcriptModel = await _transcriptRepository.getTranscript(false);
      transcriptStats.value = transcriptModel?.transcript;
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'carregar histórico na home');
    } finally {
      isLoadingTranscript.value = false;
    }
  }

  static const int _newsLimit = 6;

  final UniteveRepository _uniteveRepository = UniteveRepository();

  /// Vídeos mais recentes das playlists do canal da UniTV (mesma fonte e
  /// mesmo cache do módulo Unitevê), sem repetidos. O YouTube só é
  /// consultado quando o salvo passou de 6 h; se falhar, vale o salvo.
  Future<void> _loadNews() async {
    isLoadingNews.value = true;
    try {
      // Mostra na hora o que está salvo; a busca abaixo só troca se vier algo.
      final cached = await _uniteveRepository.readCached();
      if (!cached.isEmpty) {
        news.assignAll(_newsFrom(cached.playlists));
        isLoadingNews.value = false;
      }

      final catalog = await _uniteveRepository.load();
      news.assignAll(_newsFrom(catalog.playlists));
    } catch (e) {
      // O repositório já relatou o erro; não havia nada salvo.
      debugPrint('Erro ao carregar notícias da UniTV: $e');
      news.clear();
    } finally {
      isLoadingNews.value = false;
    }
  }

  List<HomeNewsItem> _newsFrom(List<UnitevePlaylist> playlists) {
    final seen = <String>{};
    final all = [
      for (final p in playlists)
        for (final v in p.videos) HomeNewsItem.from(v, p.id),
    ].where((item) => seen.add(item.videoId)).toList()
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return all.take(_newsLimit).toList();
  }

  /// Abre o vídeo no app do YouTube, como o módulo Unitevê.
  Future<void> openNews(HomeNewsItem item) async {
    final uri = Uri.https('www.youtube.com', '/watch', {
      'v': item.videoId,
      'list': item.playlistId,
    });
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Erro ao abrir vídeo da UniTV: $e');
    }
  }

  WeekDay? _weekDayForToday() {
    switch (DateTime.now().weekday) {
      case DateTime.monday:
        return WeekDay.monday;
      case DateTime.tuesday:
        return WeekDay.tuesday;
      case DateTime.wednesday:
        return WeekDay.wednesday;
      case DateTime.thursday:
        return WeekDay.thursday;
      case DateTime.friday:
        return WeekDay.friday;
      case DateTime.saturday:
        return WeekDay.saturday;
      default:
        return null; // Domingo: sem aulas no plano de estudos.
    }
  }

  final RxBool hasDefaultRestaurant = false.obs;

  Future<void> reloadCampusMeals() async {
    isLoadingCampusMeals.value = true;
    await _loadCampusMeals();
  }

  /// Card do RU favorito. Usa o cardápio do aparelho e só vai ao servidor
  /// quando a regra das janelas do [CardapioService] mandar (no máximo uma
  /// leitura por turno). Trocar de favorito não lê de novo: o documento já
  /// tem todos os RUs.
  Future<void> _loadCampusMeals() async {
    _cardapioWorker ??= ever(
      _cardapioService.documento,
      (_) => _atualizarCardDoRestaurante(),
    );
    // Troca de RU favorito na tela do cardápio: o documento já tem todos os
    // RUs, então só redesenha o card (sem leitura).
    _favoritoWorker ??= ever(
      _cardapioService.ruFavorito,
      (_) => _atualizarCardDoRestaurante(),
    );
    // Nutricionista abriu/fechou um RU: chega em tempo real, sem leitura.
    _situacaoWorker ??= ever(
      _situacaoService.excecoes,
      (_) => _atualizarCardDoRestaurante(),
    );
    try {
      await _cardapioService.lerCacheLocal();
      await _atualizarCardDoRestaurante();
      // Já há cardápio salvo: mostra na hora, sem esperar o servidor.
      if (campusMeals.isNotEmpty && campusMeals.first.meal != null) {
        isLoadingCampusMeals.value = false;
      }
      if (hasDefaultRestaurant.value) {
        await _cardapioService.carregar();
        await _atualizarCardDoRestaurante();
      }
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'carregar restaurante padrão na home');
    } finally {
      isLoadingCampusMeals.value = false;
    }
  }

  Future<void> _atualizarCardDoRestaurante() async {
    final prefs = await SharedPreferences.getInstance();
    final defaultRes = prefs.getString(CardapioService.chaveRuFavorito);

    if (defaultRes != null && defaultRes.isNotEmpty) {
      hasDefaultRestaurant.value = true;
      final campus = Campus.todos.firstWhere(
        (c) => c.name == defaultRes,
        orElse: () => Campus.todos.first,
      );
      campusMeals.assignAll([_campusMealFromCache(campus)]);
    } else {
      hasDefaultRestaurant.value = false;
      campusMeals.clear();
    }
  }

  TodayCampusMeal _campusMealFromCache(Campus campus) {
    final sigla = Campus.getSigla(campus.name);
    final now = DateTime.now();

    MealModel? todaysMeal;
    String? mealShift;

    final todayMeals = _cardapioService.refeicoesDoRu(sigla).where((meal) {
      final mealDate = meal.dataHoraOuNull;
      if (mealDate == null) return false;
      return mealDate.year == now.year &&
          mealDate.month == now.month &&
          mealDate.day == now.day;
    }).toList();

    if (todayMeals.isNotEmpty) {
      final schedule = Campus.getSchedule(sigla);

      for (final m in todayMeals) {
        final d = m.dataHora;
        DateTime endTime;

        if (d.hour < 15) {
          // Almoço
          endTime = schedule.length >= 2 && schedule[1] != 'null'
              ? DateTime.parse(schedule[1])
              : DateTime(now.year, now.month, now.day, 15, 0);
        } else {
          // Jantar
          endTime = schedule.length >= 4 && schedule[3] != 'null'
              ? DateTime.parse(schedule[3])
              : DateTime(now.year, now.month, now.day, 20, 0);
        }

        if (now.isBefore(endTime)) {
          todaysMeal = m;
          break;
        }
      }

      final baseDate = todaysMeal?.dataHora ?? now;
      mealShift = Campus.getShift(baseDate);
      if (mealShift == 'undefined') {
        mealShift = (baseDate.hour < 15) ? 'almoco'.tr : 'jantar'.tr;
      }
    }

    // Situação efetiva: horário ou exceção definida pelas nutricionistas.
    final situacao = _situacaoService.situacao(sigla);
    return TodayCampusMeal(
      campus: campus,
      shiftLabel:
          situacao.aberto ? (mealShift ?? 'aberto'.tr) : null,
      meal: todaysMeal,
      motivoSituacao: situacao.motivo,
    );
  }

  Future<void> _bindServicesCatalog() async {
    _syncShortcutsWithServices();
    // O worker é reativo à lista de serviços externos, garantindo que os atalhos sejam atualizados sempre que a lista de serviços mudar
    _servicesWorker = everAll([
      _externalModulesController.externalModulesList,
      _restaurantModulesController.restaurantModulesList,
    ], (_) => _syncShortcutsWithServices());
  }

  // Sincroniza as rotas dos atalhos com os serviços disponíveis
  void _syncShortcutsWithServices() {
    final allRoutes = allShortcutRoutes;
    shortcutRoutes.retainWhere(allRoutes.contains);
    _rebuildShortcutCaches();
  }

  Future<void> _loadSavedShortcuts() async {
    try {
      final userData = await _userDataRepository.getUserData();
      final saved = userData?.shortcutRoutes ?? <String>[];
      final validRoutes = allShortcutRoutes;
      final filteredSaved = saved.where(validRoutes.contains).toList();

      const defaultShortcuts = <String>[
        Routes.CARTEIRINHA_DIGITAL,
        Routes.PAY_RESTAURANT,
        Routes.RESTAURANT_MODULES,
        Routes.BUSUFF,
      ];

      // Corrige contas que ficaram com todos os serviços marcados como atalho
      // por um bug anterior que pré-selecionava tudo por padrão.
      final looksAutoSeeded =
          validRoutes.isNotEmpty && filteredSaved.length == validRoutes.length;

      if (looksAutoSeeded || filteredSaved.isEmpty) {
        shortcutRoutes.assignAll(defaultShortcuts);
        await _persistShortcuts();
      } else {
        shortcutRoutes.assignAll(filteredSaved);
      }

      _rebuildShortcutCaches();
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'carregar atalhos salvos');
    }
  }

  Future<void> _persistShortcuts() async {
    try {
      await _userDataRepository.updateShortcutRoutes(shortcutRoutes.toList());
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'salvar atalhos');
    }
  }

  void addShortcut(DashboardShortcut service) {
    if (shortcutRoutes.contains(service.page)) {
      return;
    }
    shortcutRoutes.add(service.page);
    _rebuildShortcutCaches();
    _persistShortcuts();
  }

  void removeShortcut(DashboardShortcut service) {
    shortcutRoutes.remove(service.page);
    _rebuildShortcutCaches();
    _persistShortcuts();
  }

  /// Move o atalho de [oldIndex] para [newIndex] (posição final, já
  /// ajustada; é o que o `onReorderItem` do ReorderableListView entrega).
  void reorderShortcut(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= shortcutRoutes.length) return;
    final route = shortcutRoutes.removeAt(oldIndex);
    shortcutRoutes.insert(newIndex.clamp(0, shortcutRoutes.length), route);
    _rebuildShortcutCaches();
    _persistShortcuts();
  }

  // ---------------- SEÇÕES DA HOME ----------------
  // Ordem e visibilidade ficam no aparelho (SharedPreferences), como o
  // restaurante padrão: continuam valendo depois de sair da conta.

  static const String _sectionsOrderKey = 'home_sections_order';
  static const String _sectionsHiddenKey = 'home_sections_hidden';

  /// Versão do layout salvo. Ao subir, [_migrateSectionOrder] ajusta uma vez
  /// a ordem de quem já tinha personalizado a Home.
  static const String _sectionsVersionKey = 'home_sections_version';
  static const int _sectionsVersion = 2;

  static const List<HomeSection> defaultSectionOrder = [
    HomeSection.studyPlan,
    HomeSection.restaurant,
    HomeSection.shortcuts,
    HomeSection.news,
    HomeSection.radio,
    HomeSection.transcript,
  ];

  final sectionOrder = <HomeSection>[...defaultSectionOrder].obs;
  final hiddenSections = <HomeSection>{}.obs;

  /// Seções que existem para o perfil atual. Plano de estudos e Histórico
  /// somem para quem não é aluno, sem mexer na ordem salva no aparelho.
  bool isSectionAvailable(HomeSection section) =>
      isStudent.value ||
      (section != HomeSection.studyPlan && section != HomeSection.transcript);

  List<HomeSection> get visibleSections => sectionOrder
      .where((s) => isSectionAvailable(s) && !hiddenSections.contains(s))
      .toList();

  /// Seções ocultas pelo usuário que ele pode mostrar de novo.
  List<HomeSection> get hiddenAvailableSections => sectionOrder
      .where((s) => isSectionAvailable(s) && hiddenSections.contains(s))
      .toList();

  Future<void> _loadSectionPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final byName = {for (final s in HomeSection.values) s.name: s};

      // Ignora nomes desconhecidos. Seções novas que ainda não estavam
      // salvas (atualizações do app) entram antes da próxima seção que vem
      // depois delas na ordem padrão, e não no fim da tela.
      final order = (prefs.getStringList(_sectionsOrderKey) ?? const [])
          .map((n) => byName[n])
          .whereType<HomeSection>()
          .toSet()
          .toList();
      if (order.isNotEmpty) {
        for (int i = 0; i < defaultSectionOrder.length; i++) {
          final section = defaultSectionOrder[i];
          if (order.contains(section)) continue;
          final later = defaultSectionOrder.skip(i + 1).where(order.contains);
          if (later.isEmpty) {
            order.add(section);
          } else {
            order.insert(order.indexOf(later.first), section);
          }
        }
        final migrated = _migrateSectionOrder(
          order,
          prefs.getInt(_sectionsVersionKey) ?? 1,
        );
        sectionOrder.assignAll(order);
        if (migrated) await _persistSectionPrefs();
      }
      await prefs.setInt(_sectionsVersionKey, _sectionsVersion);

      hiddenSections.assignAll(
        (prefs.getStringList(_sectionsHiddenKey) ?? const [])
            .map((n) => byName[n])
            .whereType<HomeSection>(),
      );
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'carregar seções da home');
      debugPrint('Erro ao carregar seções da Home: $e');
    }
  }

  /// Ajustes únicos de ordem entre versões. Retorna se mudou algo.
  ///
  /// v2: o Unitevê (notícias) fica logo acima da Rádio.
  bool _migrateSectionOrder(List<HomeSection> order, int savedVersion) {
    var changed = false;
    if (savedVersion < 2) {
      final radio = order.indexOf(HomeSection.radio);
      final news = order.indexOf(HomeSection.news);
      if (radio >= 0 && news >= 0 && news != radio - 1) {
        order.remove(HomeSection.news);
        order.insert(order.indexOf(HomeSection.radio), HomeSection.news);
        changed = true;
      }
    }
    return changed;
  }

  Future<void> _persistSectionPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _sectionsOrderKey,
        sectionOrder.map((s) => s.name).toList(),
      );
      await prefs.setStringList(
        _sectionsHiddenKey,
        hiddenSections.map((s) => s.name).toList(),
      );
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'salvar seções da home');
      debugPrint('Erro ao salvar seções da Home: $e');
    }
  }

  /// Move a seção [delta] posições entre as seções visíveis (-1 sobe, 1 desce).
  void moveSection(HomeSection section, int delta) {
    final visible = visibleSections;
    final from = visible.indexOf(section);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= visible.length) return;

    // Troca de lugar com a vizinha visível, mantendo as ocultas onde estão.
    final neighbor = visible[to];
    final i = sectionOrder.indexOf(section);
    final j = sectionOrder.indexOf(neighbor);
    sectionOrder[i] = neighbor;
    sectionOrder[j] = section;
    _persistSectionPrefs();
  }

  /// Reordena pelo arrasto na Home. Índices da lista **visível**, com
  /// [newIndex] já ajustado (o que o `onReorderItem` entrega). As seções
  /// ocultas continuam nas posições em que estavam.
  void reorderVisibleSection(int oldIndex, int newIndex) {
    final visible = visibleSections;
    if (oldIndex < 0 || oldIndex >= visible.length) return;
    final wasVisible = visible.toSet();
    final moved = visible.removeAt(oldIndex);
    visible.insert(newIndex.clamp(0, visible.length), moved);

    // Preenche as posições que eram das visíveis com a nova sequência. As
    // ocultas e as indisponíveis para o perfil ficam onde estavam.
    var next = 0;
    final order = [
      for (final s in sectionOrder)
        wasVisible.contains(s) ? visible[next++] : s,
    ];
    sectionOrder.assignAll(order);
    _persistSectionPrefs();
  }

  void hideSection(HomeSection section) {
    hiddenSections.add(section);
    _persistSectionPrefs();
  }

  void showSection(HomeSection section) {
    hiddenSections.remove(section);
    _persistSectionPrefs();
  }

  void resetSections() {
    sectionOrder.assignAll(defaultSectionOrder);
    hiddenSections.clear();
    _persistSectionPrefs();
  }

  void openShortcut(DashboardShortcut service) {
    Get.toNamed(
      service.page,
      arguments: {
        'url': service.url ?? '',
        'title': service.subtitle.tr,
        'interrogation': service.interrogation ?? false,
      },
    );
  }

  Future<void> _showAppRecommendationDialog() async {
    final result = await AppAvailabilityService.checkBoth();

    try {
      if (!result.allInstalled) {
        await AppRecommendationDialog.show(result);
      }
    } catch (_) {}
  }

  void _rebuildShortcutCaches() {
    final byRoute = shortcutsByRoute;
    final saved = <DashboardShortcut>[];

    for (final route in shortcutRoutes) {
      final item = byRoute[route];
      if (item != null) {
        saved.add(item);
      }
    }

    savedShortcuts.assignAll(saved);

    final available = allShortcutItems
        .where((service) => !shortcutRoutes.contains(service.page))
        .toList(growable: false);
    availableToAdd.assignAll(available);
  }

  List<DashboardShortcut> get allShortcutItems {
    final byRoute = <String, DashboardShortcut>{};

    for (final service in allServices) {
      byRoute[service.page] = DashboardShortcut(
        iconSrc: service.iconSrc,
        subtitle: service.subtitle,
        page: service.page,
        url: service.url,
        interrogation: service.interrogation,
      );
    }

    for (final module in restaurantModules) {
      byRoute[module.page] = DashboardShortcut(
        iconSrc: module.iconSrc,
        subtitle: module.subtitle,
        page: module.page,
        url: module.url,
        interrogation: module.interrogation,
      );
    }

    return byRoute.values.toList(growable: false);
  }

  Set<String> get allShortcutRoutes =>
      allShortcutItems.map((shortcut) => shortcut.page).toSet();

  Map<String, DashboardShortcut> get shortcutsByRoute => {
    for (final item in allShortcutItems) item.page: item,
  };

  List<ExternalModules> get allServices => List<ExternalModules>.from(
    _externalModulesController.externalModulesList,
  );

  List<RestaurantModules> get restaurantModules => List<RestaurantModules>.from(
    _restaurantModulesController.restaurantModulesList,
  );

  @override
  void onClose() {
    _servicesWorker.dispose();
    _cardapioWorker?.dispose();
    _favoritoWorker?.dispose();
    _situacaoWorker?.dispose();
    super.onClose();
  }
}

/// Seções da Home que o usuário pode reordenar e ocultar. O `name` é salvo
/// nas preferências, então não renomeie os valores.
enum HomeSection { studyPlan, restaurant, shortcuts, radio, transcript, news }

/// Notícia da Home: um vídeo do canal da UniTV.
class HomeNewsItem {
  final String title;
  final String thumbnailUrl;
  final String videoId;
  final String playlistId;
  final DateTime publishedAt;

  const HomeNewsItem({
    required this.title,
    required this.thumbnailUrl,
    required this.videoId,
    required this.playlistId,
    required this.publishedAt,
  });

  /// Converte um vídeo da UniTV (já sem privados e com capa).
  factory HomeNewsItem.from(UniteveVideo video, String playlistId) {
    return HomeNewsItem(
      title: video.title,
      thumbnailUrl: video.thumbnailUrl,
      videoId: video.videoId,
      playlistId: playlistId,
      publishedAt: video.publishedAt,
    );
  }
}

class TodayCampusMeal {
  final Campus campus;
  final String? shiftLabel;
  final MealModel? meal;

  /// Motivo de uma exceção de situação (ex.: "Fechado para manutenção").
  final String? motivoSituacao;

  const TodayCampusMeal({
    required this.campus,
    required this.shiftLabel,
    required this.meal,
    this.motivoSituacao,
  });
}

class DashboardShortcut {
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

  const DashboardShortcut({
    required this.iconSrc,
    required this.subtitle,
    required this.page,
    this.url,
    this.interrogation,
  });
}
