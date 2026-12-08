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
      final selo = CardapioStatusChip(
        aberto: situacao.aberto,
        detalhe: textoAbertura(situacao.abreEm, DateTime.now()),
      );
      if (!mostrarMotivo || motivo == null) return selo;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centralizado
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          selo,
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

/// "abre às 11:15", "abre amanhã às 12:00" ou "abre segunda às 11:15".
/// `null` quando não há próxima abertura a mostrar.
String? textoAbertura(DateTime? abreEm, DateTime agora) {
  if (abreEm == null) return null;
  final hora = '${abreEm.hour.toString().padLeft(2, '0')}:'
      '${abreEm.minute.toString().padLeft(2, '0')}';
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final dias =
      DateTime(abreEm.year, abreEm.month, abreEm.day).difference(hoje).inDays;
  if (dias <= 0) return 'abre_as'.trParams({'hora': hora});
  if (dias == 1) return 'abre_amanha_as'.trParams({'hora': hora});
  // No meio da frase o dia vai em minúscula, menos em alemão (Montag).
  final dia = CardapioUi.diaDaSemana(abreEm);
  final alemao = Get.locale?.languageCode == 'de';
  return 'abre_dia_as'.trParams({
    'dia': alemao ? dia : dia.toLowerCase(),
    'hora': hora,
  });
}
