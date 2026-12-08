import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';
import 'package:uffmobileplus/app/utils/ui_components/uri_launcher_helper.dart';

import '../../../../utils/restaurante_help.dart';
import '../../controller/cardapio_info_controller.dart';
import '../../utils/cardapio_app_bar.dart';
import '../../utils/cardapio_version.dart';
import 'cardapio_situacao_page.dart';

/// Informações do cardápio (botão "?"), no mesmo molde da tela de
/// informações da catraca.
class CardapioInfoPage extends StatefulWidget {
  const CardapioInfoPage({super.key});

  @override
  State<CardapioInfoPage> createState() => _CardapioInfoPageState();
}

class _CardapioInfoPageState extends State<CardapioInfoPage> {
  final CardapioInfoController controller = Get.find<CardapioInfoController>();

  @override
  void initState() {
    super.initState();
    controller.atualizarTudo();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: cardapioAppBar(
        title: 'cardapio_info_titulo'.tr,
        mostrarInfo: false,
      ),
      body: Container(
        decoration: BoxDecoration(gradient: AppColors.darkBlueToBlackGradient()),
        child: RefreshIndicator(
          onRefresh: controller.atualizarTudo,
          child: Obx(() {
            final nutricionista = controller.nutricionista.value == true;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _contaGoogle(controller),
                if (nutricionista) ...[
                  const SizedBox(height: 16),
                  _nutricionista(controller),
                ],
                const SizedBox(height: 16),
                _situacao(controller),
                const SizedBox(height: 16),
                _ajuda(),
                const SizedBox(height: 16),
                _versao(controller),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _contaGoogle(CardapioInfoController c) {
    final carregando = c.carregando.value;
    final ativo = c.googleAtivo.value;
    final email = c.googleEmail.value;
    return _Secao(
      icone: Icons.account_circle_outlined,
      titulo: 'cardapio_info_conta_google'.tr,
      child: InkWell(
        onTap: carregando ? null : c.alternarGoogle,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Google',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        _Selo(
                          status: carregando ? null : ativo,
                          ok: 'ativo'.tr,
                          ruim: 'inativo'.tr,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email ?? 'cardapio_info_sem_email'.tr,
                      style: TextStyle(
                        color: email == null
                            ? Colors.white54
                            : AppColors.lightBlue(),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'cardapio_info_google_uso'.tr,
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    if (!carregando) ...[
                      const SizedBox(height: 4),
                      Text(
                        ativo
                            ? 'cardapio_info_toque_desconectar'.tr
                            : 'cardapio_info_toque_conectar'.tr,
                        style: TextStyle(
                          color: AppColors.lightBlue(),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: Colors.white38),
            ],
          ),
        ),
      ),
    );
  }

  Widget _nutricionista(CardapioInfoController c) {
    final verificado = c.verificadoEm.value;
    return _Secao(
      icone: Icons.verified_user_outlined,
      titulo: 'cardapio_info_nutricionista'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'cardapio_info_permissao_publicar'.tr,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
              _Selo(status: true, ok: 'ativo'.tr, ruim: 'inativo'.tr),
            ],
          ),
          if (verificado != null) ...[
            const SizedBox(height: 4),
            Text(
              'cardapio_info_verificado_em'.trParams({
                'data': DateFormat('dd/MM/yyyy HH:mm').format(verificado),
              }),
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            'cardapio_info_atualizar_pelo_menu'.tr,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 14),
          // Abrir ou fechar RUs fora do horário (um ou vários).
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Get.to(() => const CardapioSituacaoPage(),
                  transition: Transition.rightToLeft),
              icon: const Icon(Icons.storefront_outlined),
              label: Text('ru_situacao_pagina_titulo'.tr),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mediumBlue(),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _situacao(CardapioInfoController c) {
    final buscado = c.cardapioBuscadoEm;
    return _Secao(
      icone: Icons.restaurant_menu_rounded,
      titulo: 'cardapio_info_situacao'.tr,
      child: _Linha(
        rotulo: 'cardapio_info_atualizado_em'.tr,
        valor: buscado == null
            ? 'cardapio_info_nunca'.tr
            : DateFormat('dd/MM HH:mm').format(buscado),
      ),
    );
  }

  Widget _ajuda() {
    return _Secao(
      icone: Icons.help_outline_rounded,
      titulo: 'ajuda'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'cardapio_info_ajuda_desc'.tr,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mediumBlue(),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.menu_book_rounded),
              label: Text('cardapio_info_abrir_manual'.tr),
              onPressed: () {
                const url = RestauranteHelp.cardapio;
                if (url == null || url.trim().isEmpty) {
                  AppPopups.info('manual_guias_em_construcao'.tr);
                } else {
                  openUrl(url);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _versao(CardapioInfoController c) {
    return _Secao(
      icone: Icons.info_outline_rounded,
      titulo: 'versao'.tr,
      child: Column(
        children: [
          _Linha(
            rotulo: 'cardapio_info_versao_app'.tr,
            valor: c.versaoApp.isEmpty ? '-' : c.versaoApp,
          ),
          const SizedBox(height: 8),
          _Linha(
            rotulo: 'cardapio_info_versao_cardapio'.tr,
            valor: CardapioVersion.current,
          ),
        ],
      ),
    );
  }
}

class _Secao extends StatelessWidget {
  const _Secao({required this.icone, required this.titulo, required this.child});

  final IconData icone;
  final String titulo;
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
              Icon(icone, color: AppColors.lightBlue(), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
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

/// `status == null` mostra "verificando".
class _Selo extends StatelessWidget {
  const _Selo({required this.status, required this.ok, required this.ruim});

  final bool? status;
  final String ok;
  final String ruim;

  @override
  Widget build(BuildContext context) {
    final Color cor;
    final String texto;
    if (status == null) {
      cor = Colors.white54;
      texto = 'cardapio_info_verificando'.tr;
    } else if (status!) {
      cor = Colors.greenAccent;
      texto = ok;
    } else {
      cor = Colors.orangeAccent;
      texto = ruim;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withValues(alpha: 0.7)),
      ),
      child: Text(
        texto,
        style: TextStyle(color: cor, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha({required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(rotulo,
              style: const TextStyle(color: Colors.white70, fontSize: 15)),
        ),
        const SizedBox(width: 12),
        Text(
          valor,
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
