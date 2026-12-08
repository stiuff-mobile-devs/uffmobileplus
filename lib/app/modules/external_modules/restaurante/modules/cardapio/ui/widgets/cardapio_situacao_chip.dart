import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/cardapio_situacao_service.dart';
import 'cardapio_ui.dart';

/// Selo aberto/fechado do RU [sigla], já considerando as exceções das
/// nutricionistas (Remote Config) e atualizado em tempo real. Com
/// [mostrarMotivo], mostra o motivo da exceção abaixo do selo.
class CardapioSituacaoChip extends StatelessWidget {
  final String sigla;
  final bool mostrarMotivo;
  final int linhasMotivo;
  final bool centralizado;

  const CardapioSituacaoChip({
    super.key,
    required this.sigla,
    this.mostrarMotivo = true,
    this.linhasMotivo = 1,
    this.centralizado = false,
  });

  @override
  Widget build(BuildContext context) {
    final service = Get.find<CardapioSituacaoService>();
    return Obx(() {
      // Lido aqui para o Obx redesenhar quando a situação mudar.
      service.excecoes.value;
      final situacao = service.situacao(sigla);
      final motivo = situacao.motivo;
      if (!mostrarMotivo || motivo == null) {
        return CardapioStatusChip(aberto: situacao.aberto);
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centralizado
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          CardapioStatusChip(aberto: situacao.aberto),
          const SizedBox(height: 4),
          Text(
            motivo,
            maxLines: linhasMotivo,
            textAlign: centralizado ? TextAlign.center : TextAlign.start,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: situacao.aberto
                  ? Colors.greenAccent.shade100
                  : Colors.red.shade100,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    });
  }
}
