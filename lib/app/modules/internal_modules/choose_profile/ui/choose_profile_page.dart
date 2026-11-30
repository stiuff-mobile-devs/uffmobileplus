import 'package:accordion/accordion.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/controller/choose_profile_controller.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/utils/profile_options.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/support_contacts.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';
import 'package:uffmobileplus/app/utils/ui_components/copy_email_chip.dart';
import 'package:uffmobileplus/app/utils/ui_components/custom_progress_display.dart';

class ChooseProfilePage extends GetView<ChooseProfileController> {
  const ChooseProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final status = controller.status.value;
      // Só a primeira carga esconde o topo; ao recarregar, a tela fica.
      final firstLoad = status == ChooseProfileStatus.loading;
      return Scaffold(
        backgroundColor: AppColors.darkBlue(),
        appBar: firstLoad
            ? null
            : AppBars.build(
                title: 'escolha_perfil'.tr,
                actions: [
                  IconButton(
                    onPressed: controller.goToCarteirinhaPage,
                    icon: const Icon(Icons.qr_code_2_rounded),
                    tooltip: 'carteirinha_digital'.tr,
                  ),
                  if (controller.hasControlPermission.value)
                    IconButton(
                      onPressed: controller.goToCatracaOnlinePage,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      tooltip: 'catraca'.tr,
                    ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'atualizar'.tr,
                    onPressed: controller.isBusy ? null : controller.fetchData,
                  ),
                ],
              ),
        body: Stack(
          children: [
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: AppColors.darkBlueToBlackGradient(),
              ),
              child: switch (status) {
                ChooseProfileStatus.loading => const SizedBox.shrink(),
                ChooseProfileStatus.list => _list(controller.options.value),
                ChooseProfileStatus.loadError => _Notice(
                  icon: Icons.cloud_off_rounded,
                  title: 'perfil_erro_carregar_titulo'.tr,
                  message: 'perfil_erro_carregar_msg'.tr,
                  primaryLabel: 'perfil_recarregar'.tr,
                  primaryIcon: Icons.refresh_rounded,
                  onPrimary: controller.fetchData,
                  secondaryLabel: 'perfil_entrar_mesmo_assim'.tr,
                  onSecondary: controller.enterWithUnknownBond,
                ),
                ChooseProfileStatus.bondNotFound => _Notice(
                  icon: Icons.person_search_rounded,
                  title: 'perfil_vinculo_nao_encontrado_titulo'.tr,
                  message: 'perfil_vinculo_nao_encontrado_msg'.tr,
                  support: true,
                  primaryLabel: 'perfil_reconectar'.tr,
                  primaryIcon: Icons.refresh_rounded,
                  onPrimary: controller.fetchData,
                  secondaryLabel: 'continuar'.tr,
                  onSecondary: controller.enterWithUnknownBond,
                ),
              },
            ),
            if (controller.isBusy)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.35),
                  child: const Center(child: CustomProgressDisplay()),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _list(ProfileOptions options) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Accordion(
          children: [
            if (options.grad.isNotEmpty) _section('graduacao'.tr, options.grad),
            if (options.pos.isNotEmpty)
              _section('pos_graduacao'.tr, options.pos),
            if (options.employee.isNotEmpty)
              _section('tecnico_administrativo'.tr, options.employee),
            if (options.teacher.isNotEmpty)
              _section('docente'.tr, options.teacher),
            if (options.outsourced.isNotEmpty)
              _section('terceirizado'.tr, options.outsourced),
            if (options.postDoc.isNotEmpty)
              _section('perfil_pos_doutorado'.tr, options.postDoc),
          ],
        ),
      ],
    );
  }

  /// Uma seção da lista (graduação, pós, técnico...), com um item por perfil.
  AccordionSection _section(String title, List<ProfileOption> items) {
    return AccordionSection(
      header: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 22,
          color: Colors.white,
        ),
      ),
      leftIcon: const Icon(Icons.account_box, color: Colors.white),
      content: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: items.length,
        separatorBuilder: (context, index) =>
            Divider(thickness: 1.5, color: AppColors.darkBlue()),
        itemBuilder: (context, index) {
          final option = items[index];
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => controller.choose(option),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (option.title.isNotEmpty)
                            Text(
                              option.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          for (final d in option.details)
                            Text(
                              d.labelKey == null
                                  ? d.value
                                  : '${d.labelKey!.tr}: ${d.value}',
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_circle_right_outlined, size: 22),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      headerBackgroundColor: AppColors.darkBlue(),
      contentBorderColor: AppColors.darkBlue(),
    );
  }
}

/// Aviso na própria tela (falha ao carregar ou vínculo não encontrado), com
/// uma ação principal (recarregar) e uma secundária (entrar mesmo assim).
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    this.support = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final IconData primaryIcon;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;

  /// Mostra o aviso para falar com o atendimento e o e-mail para copiar.
  final bool support;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: AppColors.lightBlue()),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 15,
                height: 1.4,
              ),
            ),
            if (support) ...[
              const SizedBox(height: 16),
              Text(
                'perfil_avise_atendimento'.tr,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 8),
              const CopyEmailChip(email: SupportContacts.iduffEmail),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.mediumBlue(),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: Icon(primaryIcon),
                label: Text(primaryLabel),
                onPressed: onPrimary,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onSecondary,
                child: Text(secondaryLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
