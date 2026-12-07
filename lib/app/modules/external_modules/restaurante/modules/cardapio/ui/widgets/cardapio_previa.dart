import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/models/campus_model.dart';
import '../../data/models/cardapio_documento.dart';
import '../../data/models/meal_model.dart';

/// Prévia do que será gravado: o cardápio (pratos e ingredientes) e a lista
/// de RU · dia · turno em que ele vai aparecer. Usada dentro da folha de
/// revisão (tema do `AppPopups`).
class CardapioPrevia extends StatelessWidget {
  final MealModel conteudo;
  final List<MealModel> destinos;

  const CardapioPrevia({
    super.key,
    required this.conteudo,
    required this.destinos,
  });

  static const _diasDaSemana = [
    'segunda_feira',
    'terca_feira',
    'quarta_feira',
    'quinta_feira',
    'sexta_feira',
    'sabado',
    'domingo',
  ];

  static String descreverDestino(MealModel meal) {
    final d = meal.dataHora;
    final turno = TurnoRefeicao.daHora(d) == TurnoRefeicao.almoco
        ? 'almoco'.tr
        : 'jantar'.tr;
    return '${Campus.getName(meal.campus ?? '')} · '
        '${_diasDaSemana[d.weekday - 1].tr}, '
        '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')} · $turno';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final secundario = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);

    Widget item(String rotulo, String? prato, [String? ingredientes]) {
      final texto = (prato ?? '').trim();
      final ingr = (ingredientes ?? '').trim();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo.toUpperCase(),
                style: secundario.copyWith(
                    fontSize: 11, letterSpacing: 0.6)),
            const SizedBox(height: 2),
            Text(
              texto.isEmpty ? '—' : texto,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (ingr.isNotEmpty) Text(ingr, style: secundario),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              item('prato_principal'.tr, conteudo.main, conteudo.mainIngr),
              item('guarnicao'.tr, conteudo.garnish, conteudo.garnishIngr),
              item('acompanhamento'.tr, conteudo.side, conteudo.sideIngr),
              item('salada_1'.tr, conteudo.salad1),
              item('salada_2'.tr, conteudo.salad2),
              item('sobremesa'.tr, conteudo.dessert),
              if ((conteudo.observ ?? '').trim().isNotEmpty)
                item('observacoes'.tr, conteudo.observ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'sera_publicado_em'.trParams({'count': '${destinos.length}'}),
          style: TextStyle(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        for (final destino in destinos)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Campus.getColor(destino.campus ?? ''),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(descreverDestino(destino),
                      style: TextStyle(color: scheme.onSurface)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
