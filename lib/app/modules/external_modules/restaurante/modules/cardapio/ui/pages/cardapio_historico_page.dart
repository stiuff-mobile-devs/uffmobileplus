import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';

import '../../data/models/campus_model.dart';
import '../../data/models/cardapio_documento.dart';
import '../../data/models/meal_model.dart';
import '../../services/cardapio_service.dart';

/// Refeições dos últimos dias que este aparelho já recebeu. Vem só do Hive:
/// abrir esta tela não lê nada do servidor.
class CardapioHistoricoPage extends StatelessWidget {
  final Campus location;

  const CardapioHistoricoPage({super.key, required this.location});

  @override
  Widget build(BuildContext context) {
    final service = Get.find<CardapioService>();
    final sigla = Campus.getSigla(location.name);

    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: AppBars.build(title: 'historico_cardapio'.tr),
      body: FutureBuilder<List<MealModel>>(
        future: service.historicoDoRu(sigla),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.white));
          }
          final meals = snapshot.data ?? const <MealModel>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Text(
                'historico_cardapio_desc'.trParams({
                  'ru': location.name,
                  'days': '${CardapioService.diasDeHistorico}',
                }),
                style: TextStyle(color: AppColors.lightBlue(), fontSize: 14),
              ),
              const SizedBox(height: 16),
              if (meals.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: Text(
                    'historico_cardapio_vazio'.tr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              for (final meal in meals) _HistoricoCard(meal: meal),
            ],
          );
        },
      ),
    );
  }
}

class _HistoricoCard extends StatelessWidget {
  final MealModel meal;

  const _HistoricoCard({required this.meal});

  static const _diasDaSemana = [
    'segunda_feira',
    'terca_feira',
    'quarta_feira',
    'quinta_feira',
    'sexta_feira',
    'sabado',
    'domingo',
  ];

  @override
  Widget build(BuildContext context) {
    final data = meal.dataHora;
    final almoco = TurnoRefeicao.daHora(data) == TurnoRefeicao.almoco;
    final itens = [
      meal.main,
      meal.garnish,
      meal.side,
      meal.salad1,
      meal.salad2,
      meal.dessert,
    ].whereType<String>().where((t) => t.trim().isNotEmpty);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: Campus.getColor(meal.campus ?? ''), width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                almoco ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
                color: AppColors.lightBlue(),
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_diasDaSemana[data.weekday - 1].tr}, '
                  '${data.day.toString().padLeft(2, '0')}/'
                  '${data.month.toString().padLeft(2, '0')} · '
                  '${(almoco ? 'almoco' : 'jantar').tr}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in itens)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '• $item',
                style: TextStyle(color: AppColors.lightBlue(), fontSize: 14),
              ),
            ),
        ],
      ),
    );
  }
}
