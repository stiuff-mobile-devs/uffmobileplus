import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/ui/widgets/responsive_uff_logo.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_bars.dart';

import '../../controller/details_controller.dart';
import '../../data/models/campus_model.dart';
import '../../data/models/meal_model.dart';
import '../widgets/cardapio_ui.dart';

/// Arte do cardápio de uma refeição (com zoom de pinça) e compartilhar.
class DetailsPage extends StatefulWidget {
  final MealModel meal;
  const DetailsPage({super.key, required this.meal});

  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  final DetailsController controller = Get.find<DetailsController>();
  late Future<File> _arte;
  bool _compartilhando = false;

  @override
  void initState() {
    super.initState();
    _arte = controller.arteDaRefeicao(widget.meal);
  }

  Future<void> _compartilhar(BuildContext botao) async {
    final caixa = botao.findRenderObject() as RenderBox?;
    final origem = caixa == null
        ? null
        : caixa.localToGlobal(Offset.zero) & caixa.size;
    setState(() => _compartilhando = true);
    await controller.compartilhar(widget.meal, origem: origem);
    if (mounted) setState(() => _compartilhando = false);
  }

  @override
  Widget build(BuildContext context) {
    final meal = widget.meal;
    final d = meal.dataHora;
    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: AppBars.build(title: 'detalhes_refeicao'.tr),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Campus.getColor(meal.campus ?? ''),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${Campus.getName(meal.campus ?? '')} · '
                      '${CardapioUi.tituloDoDia(d)} · ${CardapioUi.turno(d)}',
                      style: CardapioUi.titulo,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<File>(
                future: _arte,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: ResponsiveUffLogo(height: 48));
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return CardapioMensagem(
                      icone: Icons.broken_image_outlined,
                      texto: 'nao_foi_possivel_gerar_cartaz'.tr,
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 282.5 / 498,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(CardapioUi.raio),
                          child: InteractiveViewer(
                            minScale: 1,
                            maxScale: 4,
                            child: Image.file(snapshot.data!,
                                fit: BoxFit.contain),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('dica_zoom_cartaz'.tr,
                  textAlign: TextAlign.center, style: CardapioUi.secundario),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Builder(
                builder: (botao) => FilledButton.icon(
                  onPressed:
                      _compartilhando ? null : () => _compartilhar(botao),
                  icon: _compartilhando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.share_rounded),
                  label: Text('compartilhar'.tr),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mediumBlue(),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                    textStyle: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
