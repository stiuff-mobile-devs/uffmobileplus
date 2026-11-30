import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_playlist.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_video.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/repository/uniteve_repository.dart';
import 'package:uffmobileplus/app/routes/app_routes.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';
import 'package:url_launcher/url_launcher.dart';

class UniteveController extends GetxController {
  final UniteveRepository _repository = Get.find<UniteveRepository>();

  final playlists = <UnitevePlaylist>[].obs;

  /// Buscando no YouTube (a lista salva, se houver, continua na tela).
  final RxBool isLoading = false.obs;

  /// A última busca falhou e não havia nada salvo para mostrar.
  final RxBool loadFailed = false.obs;

  @override
  void onInit() {
    super.onInit();
    _start();
  }

  /// Mostra na hora o que está salvo e só busca no YouTube se o salvo
  /// tiver passado da validade (ou se não houver nada salvo).
  Future<void> _start() async {
    final cached = await _repository.readCached();
    if (!cached.isEmpty) playlists.assignAll(cached.playlists);
    if (_repository.isFresh(cached)) return;
    await _load(force: false, silent: true);
  }

  /// Botão de atualizar e "Tentar novamente": sempre busca no YouTube.
  Future<void> refreshVideos() => _load(force: true, silent: false);

  Future<void> _load({required bool force, required bool silent}) async {
    if (isLoading.value) return;
    isLoading.value = true;
    loadFailed.value = false;
    try {
      final catalog = await _repository.load(force: force);
      playlists.assignAll(catalog.playlists);
      // Sem resposta do YouTube, ficam os vídeos salvos; o aviso só aparece
      // quando o usuário pediu para atualizar.
      if (catalog.failed && !silent) {
        AppPopups.warning(
          'utv_erro_carregar_msg'.tr,
          title: 'utv_mostrando_salvos'.tr,
        );
      }
    } catch (e) {
      // O repositório já relatou o erro; aqui não havia nada salvo.
      debugPrint('UniTV sem vídeos para mostrar: $e');
      if (playlists.isEmpty) {
        loadFailed.value = true;
      } else if (!silent) {
        AppPopups.warning(
          'utv_erro_carregar_msg'.tr,
          title: 'utv_mostrando_salvos'.tr,
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> openVideo(UniteveVideo video, UnitevePlaylist playlist) async {
    final uri = Uri.https('www.youtube.com', '/watch', {
      'v': video.videoId,
      'list': playlist.id,
    });
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Erro ao abrir vídeo da UniTV: $e');
      AppPopups.error('tente_novamente_mais_tarde'.tr);
    }
  }

  void showDescription(UnitevePlaylist playlist) {
    AppPopups.alert(
      title: playlist.title,
      message: playlist.description,
      icon: Icons.info_outline_rounded,
      confirmText: 'ok'.tr,
    );
  }

  Future<void> showMoreOptions() async {
    final route = await AppPopups.choose<String>(
      title: 'uniteve'.tr,
      options: [
        PopupOption(
          value: Routes.UNITEVE_HISTORIA,
          label: 'historia'.tr,
          icon: Icons.history_edu_rounded,
        ),
        PopupOption(
          value: Routes.UNITEVE_CONTATO,
          label: 'contato'.tr,
          icon: Icons.contact_mail_outlined,
        ),
      ],
    );
    if (route != null) Get.toNamed(route);
  }
}
