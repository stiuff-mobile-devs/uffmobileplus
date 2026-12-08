import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';

import '../../data/models/cardapio_documento.dart';

/// Peças visuais das telas do cardápio, no mesmo molde dos cards da Home
/// (o módulo não importa a dashboard; o visual é copiado aqui).
class CardapioUi {
  CardapioUi._();

  static const double raio = 16;

  static BoxDecoration decoracao({bool selecionado = false}) => BoxDecoration(
        borderRadius: BorderRadius.circular(raio),
        gradient: LinearGradient(
          colors: selecionado
              ? [
                  Colors.amber.withValues(alpha: 0.28),
                  Colors.amber.withValues(alpha: 0.14),
                ]
              : [
                  Colors.white.withValues(alpha: 0.12),
                  Colors.white.withValues(alpha: 0.06),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: selecionado
              ? Colors.amber
              : Colors.white.withValues(alpha: 0.08),
          width: selecionado ? 1.5 : 1,
        ),
      );

  static TextStyle get secundario =>
      TextStyle(color: Colors.white.withValues(alpha: 0.70), fontSize: 13);

  static const TextStyle titulo = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );

  static const _diasDaSemana = [
    'segunda_feira',
    'terca_feira',
    'quarta_feira',
    'quinta_feira',
    'sexta_feira',
    'sabado',
    'domingo',
  ];

  static String diaDaSemana(DateTime d) => _diasDaSemana[d.weekday - 1].tr;

  static String diaMes(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  /// "Hoje", "Amanhã" ou "Segunda-feira", seguido de dia/mês.
  static String tituloDoDia(DateTime d, {DateTime? agora}) {
    final hoje = agora ?? DateTime.now();
    final dia = DateTime(d.year, d.month, d.day);
    final diferenca =
        dia.difference(DateTime(hoje.year, hoje.month, hoje.day)).inDays;
    final nome = switch (diferenca) {
      0 => 'hoje'.tr,
      1 => 'amanha'.tr,
      _ => diaDaSemana(d),
    };
    return '$nome · ${diaMes(d)}';
  }

  static String turno(DateTime d) =>
      (TurnoRefeicao.daHora(d) == TurnoRefeicao.almoco ? 'almoco' : 'jantar')
          .tr;

  static IconData iconeDoTurno(DateTime d) =>
      TurnoRefeicao.daHora(d) == TurnoRefeicao.almoco
          ? Icons.wb_sunny_outlined
          : Icons.nightlight_outlined;
}

/// Card padrão do cardápio. [cor] desenha uma faixa à esquerda (cor do RU).
class CardapioCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selecionado;
  final Color? cor;
  final EdgeInsetsGeometry padding;

  const CardapioCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.selecionado = false,
    this.cor,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    Widget conteudo = Padding(padding: padding, child: child);
    if (cor != null) {
      conteudo = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              margin: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: cor,
                borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(4)),
              ),
            ),
            Expanded(child: conteudo),
          ],
        ),
      );
    }
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: CardapioUi.decoracao(selecionado: selecionado),
        child: InkWell(
          borderRadius: BorderRadius.circular(CardapioUi.raio),
          onTap: onTap,
          onLongPress: onLongPress,
          child: conteudo,
        ),
      ),
    );
  }
}

/// Selo "Aberto" (verde) / "Fechado" (vermelho).
class CardapioStatusChip extends StatelessWidget {
  final bool aberto;

  /// Complemento no próprio selo (ex.: "abre às 11:15").
  final String? detalhe;

  const CardapioStatusChip({super.key, required this.aberto, this.detalhe});

  @override
  Widget build(BuildContext context) {
    final cor = aberto ? Colors.greenAccent.shade400 : Colors.red.shade300;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              detalhe == null
                  ? (aberto ? 'aberto' : 'fechado').tr
                  : '${(aberto ? 'aberto' : 'fechado').tr} · $detalhe',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selo cinza "Encerrado" para refeição de hoje cujo turno já acabou.
class CardapioEncerradoChip extends StatelessWidget {
  const CardapioEncerradoChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Text(
        'encerrado'.tr,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.8),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Estado vazio / erro centralizado das telas do cardápio.
class CardapioMensagem extends StatelessWidget {
  final IconData icone;
  final String texto;

  const CardapioMensagem({super.key, required this.icone, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        children: [
          Icon(icone, color: AppColors.lightBlue(), size: 40),
          const SizedBox(height: 12),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
        ],
      ),
    );
  }
}
