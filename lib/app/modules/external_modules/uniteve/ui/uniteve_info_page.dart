import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/controller/uniteve_info_controller.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/utils/uniteve_help.dart';
import 'package:uffmobileplus/app/routes/app_routes.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';
import 'package:uffmobileplus/app/utils/ui_components/uri_launcher_helper.dart';

/// Informações da Unitevê: História, Contato, última atualização dos
/// vídeos, manual e versões.
class UniteveInfoPage extends GetView<UniteveInfoController> {
  const UniteveInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: AppBars.build(
        title: 'utv_info_titulo'.tr,
        actions: [
          IconButton(
            tooltip: 'atualizar'.tr,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: controller.refreshAll,
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.darkBlueToBlackGradient(),
        ),
        child: RefreshIndicator(
          onRefresh: controller.refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _aboutSection(),
              const SizedBox(height: 16),
              _videosSection(),
              const SizedBox(height: 16),
              _helpSection(),
              const SizedBox(height: 16),
              _versionSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _aboutSection() {
    return _Section(
      icon: Icons.live_tv_rounded,
      title: 'utv_info_sobre'.tr,
      child: Column(
        children: [
          _LinkRow(
            icon: Icons.history_edu_rounded,
            label: 'historia'.tr,
            onTap: () => Get.toNamed(Routes.UNITEVE_HISTORIA),
          ),
          const Divider(color: Colors.white12, height: 8),
          _LinkRow(
            icon: Icons.contact_mail_outlined,
            label: 'contato'.tr,
            onTap: () => Get.toNamed(Routes.UNITEVE_CONTATO),
          ),
        ],
      ),
    );
  }

  Widget _videosSection() {
    return _Section(
      icon: Icons.video_library_outlined,
      title: 'utv_info_videos'.tr,
      child: Obx(() {
        final loading = controller.isLoading.value;
        final text = controller.lastUpdateText;
        return _InfoRow(
          label: 'utv_info_atualizado'.tr,
          value: loading ? '…' : (text ?? '—'),
        );
      }),
    );
  }

  Widget _helpSection() {
    return _Section(
      icon: Icons.help_outline_rounded,
      title: 'ajuda'.tr,
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.mediumBlue(),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.menu_book_rounded),
          label: Text('utv_info_abrir_manual'.tr),
          onPressed: () {
            const url = UniteveHelp.url;
            if (url == null || url.trim().isEmpty) {
              AppPopups.info('manual_guias_em_construcao'.tr);
            } else {
              openUrl(url);
            }
          },
        ),
      ),
    );
  }

  Widget _versionSection() {
    return _Section(
      icon: Icons.info_outline_rounded,
      title: 'versao'.tr,
      child: Column(
        children: [
          _InfoRow(
            label: 'utv_versao_app'.tr,
            value: controller.appVersion.isEmpty ? '-' : controller.appVersion,
          ),
          const SizedBox(height: 8),
          _InfoRow(
            label: 'utv_versao_modulo'.tr,
            value: controller.moduleVersion,
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.alternativeDarkBlue(),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.lightBlue(), size: 22),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Linha que abre outra tela (História, Contato).
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
