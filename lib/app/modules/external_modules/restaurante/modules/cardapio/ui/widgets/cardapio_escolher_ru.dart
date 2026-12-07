import 'package:flutter/material.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';

import '../../data/models/campus_model.dart';
import 'cardapio_ui.dart';

/// Folha para escolher um RU, com a foto de cada um. Devolve o RU escolhido
/// ou `null` (fechou sem escolher). Com [obrigatorio], não fecha sem escolha.
Future<Campus?> escolherRu({
  required String titulo,
  String? mensagem,
  String? selecionado,
  bool obrigatorio = false,
}) {
  return AppPopups.sheet<Campus>(
    title: titulo,
    message: mensagem,
    icon: Icons.storefront_outlined,
    dismissible: !obrigatorio,
    child: Builder(
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final campus in Campus.todos)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _OpcaoRu(
                campus: campus,
                selecionado: campus.name == selecionado,
                onTap: () => Navigator.of(ctx).pop(campus),
              ),
            ),
        ],
      ),
    ),
  );
}

class _OpcaoRu extends StatelessWidget {
  final Campus campus;
  final bool selecionado;
  final VoidCallback onTap;

  const _OpcaoRu({
    required this.campus,
    required this.selecionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dourado = Colors.amber.shade400;
    final altura =
        MediaQuery.textScalerOf(context).scale(76).clamp(76.0, 120.0);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selecionado ? dourado : Colors.white.withValues(alpha: 0.12),
          width: selecionado ? 2.5 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(selecionado ? 12 : 13),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: altura,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    campus.panelImgPath ?? '',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                        color: campus.colorId.color.withValues(alpha: 0.35)),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.black.withValues(alpha: 0.85),
                          Colors.black.withValues(alpha: 0.2),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                campus.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              CardapioStatusChip(
                                aberto: Campus.isActive(
                                    Campus.getSigla(campus.name)),
                              ),
                            ],
                          ),
                        ),
                        if (selecionado)
                          Icon(Icons.star_rounded, color: dourado, size: 28),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
