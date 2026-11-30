import 'package:accordion/accordion.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/controller/choose_profile_controller.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/utils/profile_options.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:uffmobileplus/app/utils/uff_bond_ids.dart';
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
                ChooseProfileStatus.loadError when controller.hasSavedProfile =>
                  _Notice(
                    icon: Icons.cloud_off_rounded,
                    title: 'perfil_erro_atualizar_titulo'.tr,
                    message: 'perfil_erro_atualizar_msg'.tr,
                    extra: _SavedProfileCard(user: controller.savedUser),
                    primaryLabel: 'perfil_recarregar'.tr,
                    primaryIcon: Icons.refresh_rounded,
                    onPrimary: controller.fetchData,
                    secondaryLabel: 'perfil_continuar_dados_salvos'.tr,
                    onSecondary: controller.continueWithSavedProfile,
                  ),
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
    this.extra,
  });

  /// Conteúdo extra entre a mensagem e os botões (ex.: último vínculo).
  final Widget? extra;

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
            if (extra != null) ...[
              const SizedBox(height: 20),
              extra!,
            ],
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

/// Cartão do último vínculo salvo no aparelho, mostrado quando a UMM falhou
/// e dá para continuar com esses dados.
class _SavedProfileCard extends StatelessWidget {
  const _SavedProfileCard({required this.user});

  final UserData user;

  static String? _profileKey(ProfileTypes? type) => switch (type) {
    ProfileTypes.grad => 'graduacao',
    ProfileTypes.pos => 'pos_graduacao',
    ProfileTypes.teacher => 'docente',
    ProfileTypes.employee => 'tecnico_administrativo',
    ProfileTypes.outsourced => 'terceirizado',
    ProfileTypes.post_doc_researcher_student => 'perfil_pos_doutorado',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final name = (user.nomesocial?.isNotEmpty ?? false)
        ? user.nomesocial!
        : (user.name ?? '');
    final profileKey = _profileKey(user.profileType);
    final course = user.curso ?? '';
    final firstLine = [
      if (profileKey != null) profileKey.tr,
      if (course.isNotEmpty) course,
    ].join(' · ');
    final status = user.statusMatricula ?? '';
    final secondLine = [
      'matricula_label'.trParams({'matricula': user.matricula ?? ''}),
      if (status.isNotEmpty) '${'status'.tr}: $status',
    ].join(' · ');
    final updated = user.vinculoAtualizadoEm?.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'perfil_ultimo_vinculo'.tr,
            style: TextStyle(
              color: AppColors.lightBlue(),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (name.isNotEmpty)
            Text(
              name.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          if (firstLine.isNotEmpty)
            Text(
              firstLine,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          Text(
            secondLine,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          if (updated != null) ...[
            const SizedBox(height: 4),
            Text(
              'perfil_atualizado_em'.trParams({
                'data': '${two(updated.day)}/${two(updated.month)}/${updated.year}',
              }),
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
