import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/controller/uniteve_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_playlist.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_video.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';
import 'package:uffmobileplus/app/utils/ui_components/custom_progress_display.dart';
import 'package:url_launcher/link.dart';

class UnitevePage extends GetView<UniteveController> {
  const UnitevePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: AppBars.build(
        title: 'uniteve'.tr,
        actions: [
          Obx(
            () => IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'atualizar'.tr,
              onPressed: controller.isLoading.value
                  ? null
                  : controller.refreshVideos,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.help_outline_rounded),
            tooltip: 'utv_info_titulo'.tr,
            onPressed: controller.openInfo,
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: AppColors.darkBlueToBlackGradient(),
        ),
        child: RefreshIndicator(
          onRefresh: controller.refreshVideos,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 8, bottom: 16),
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: SvgPicture.asset(
                    'assets/images/logo_uniteve.svg',
                    width: 80,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Obx(() => _content()),
              const SizedBox(height: 16),
              const FooterWidget(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content() {
    final playlists = controller.playlists;
    if (playlists.isNotEmpty) {
      return Column(
        children: [
          for (final p in playlists)
            PlaylistCard(playlist: p, controller: controller),
        ],
      );
    }
    if (controller.isLoading.value) {
      return _Message(
        icon: null,
        title: 'utv_loading'.tr,
        child: const Padding(
          padding: EdgeInsets.only(top: 16),
          child: CustomProgressDisplay(),
        ),
      );
    }
    if (controller.loadFailed.value) {
      return _Message(
        icon: Icons.error_outline_rounded,
        title: 'utv_erro_carregar_titulo'.tr,
        message: 'utv_erro_carregar_msg'.tr,
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mediumBlue(),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: Text('tentar_novamente'.tr),
            onPressed: controller.refreshVideos,
          ),
        ),
      );
    }
    return _Message(
      icon: Icons.video_library_outlined,
      title: 'utv_sem_videos'.tr,
    );
  }
}

/// Aviso centralizado (carregando, erro ou lista vazia).
class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.message,
    this.child,
  });

  final IconData? icon;
  final String title;
  final String? message;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      child: Column(
        children: [
          if (icon != null)
            Icon(icon, size: 64, color: AppColors.lightBlue()),
          if (icon != null) const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ],
          ?child,
        ],
      ),
    );
  }
}

class PlaylistCard extends StatelessWidget {
  final UnitevePlaylist playlist;
  final UniteveController controller;

  const PlaylistCard({
    super.key,
    required this.playlist,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasDescription = playlist.description.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(width: 32),
              Expanded(
                child: Text(
                  playlist.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: hasDescription
                    ? () => controller.showDescription(playlist)
                    : null,
                icon: Icon(
                  Icons.info_outline,
                  color: hasDescription ? Colors.white : Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          CarouselSlider(
            options: CarouselOptions(
              enlargeCenterPage: true,
              autoPlay: false,
              enableInfiniteScroll: playlist.videos.length > 1,
              clipBehavior: Clip.antiAlias,
            ),
            items: [
              for (final video in playlist.videos)
                VideoCard(
                  video: video,
                  onTap: () => controller.openVideo(video, playlist),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class VideoCard extends StatelessWidget {
  final UniteveVideo video;
  final VoidCallback onTap;

  const VideoCard({super.key, required this.video, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.darkBlue(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              video.thumbnailUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            Center(
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.grey[200],
                size: 64,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FooterWidget extends StatelessWidget {
  const FooterWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Link(
          uri: Uri.parse('https://pt-br.facebook.com/uniteveuff/'),
          builder: (_, link) => IconButton(
            onPressed: link,
            icon: SvgPicture.asset('assets/icons/circle_facebook.svg'),
          ),
        ),
        Link(
          uri: Uri.parse('https://www.instagram.com/uniteveuff/'),
          builder: (_, link) => IconButton(
            onPressed: link,
            icon: SvgPicture.asset('assets/icons/circle_instagram.svg'),
          ),
        ),
        Link(
          uri: Uri.parse('https://www.youtube.com/user/uniteveuff'),
          builder: (_, link) => IconButton(
            onPressed: link,
            icon: SvgPicture.asset('assets/icons/circle_youtube.svg'),
          ),
        ),
      ],
    );
  }
}
