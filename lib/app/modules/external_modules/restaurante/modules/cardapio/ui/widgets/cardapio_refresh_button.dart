import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/cardapio_service.dart';
import '../../utils/cardapio_janela.dart';

/// Botão Atualizar do cardápio com a trava de 1 minuto visível: depois do
/// toque, o ícone fica apagado e um anel vai se completando, como um relógio,
/// até o botão liberar de novo.
///
/// A trava fica no [CardapioService], então vale também ao sair e voltar para
/// a tela.
class CardapioRefreshButton extends StatefulWidget {
  final Future<void> Function() onPressed;

  const CardapioRefreshButton({super.key, required this.onPressed});

  @override
  State<CardapioRefreshButton> createState() => _CardapioRefreshButtonState();
}

class _CardapioRefreshButtonState extends State<CardapioRefreshButton>
    with SingleTickerProviderStateMixin {
  final CardapioService _service = Get.find<CardapioService>();
  late final AnimationController _anel = AnimationController(
    vsync: this,
    duration: RegraBuscaCardapio.travaAtualizar,
  );
  bool _buscando = false;

  @override
  void initState() {
    super.initState();
    _iniciarAnel();
  }

  /// Retoma o anel de onde parou (a trava pode ter começado em outra tela).
  void _iniciarAnel() {
    final restante = _service.restanteDaTrava();
    if (restante <= Duration.zero) {
      _anel.value = 1;
      return;
    }
    final total = RegraBuscaCardapio.travaAtualizar.inMilliseconds;
    _anel.value = 1 - restante.inMilliseconds / total;
    _anel.forward();
  }

  Future<void> _tocar() async {
    if (_buscando || _anel.isAnimating) return;
    setState(() => _buscando = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) {
        setState(() => _buscando = false);
        _anel.value = 0;
        _iniciarAnel();
      }
    }
  }

  @override
  void dispose() {
    _anel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anel,
      builder: (context, _) {
        final travado = _anel.isAnimating || _buscando;
        return IconButton(
          tooltip: travado ? 'aguarde_para_atualizar'.tr : 'atualizar'.tr,
          onPressed: travado ? null : _tocar,
          icon: SizedBox(
            width: 28,
            height: 28,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (travado)
                  CircularProgressIndicator(
                    // Buscando: anel girando; depois, enchendo até liberar.
                    value: _buscando ? null : _anel.value,
                    strokeWidth: 2.5,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                  ),
                Icon(
                  Icons.refresh,
                  size: travado ? 18 : 24,
                  color: travado
                      ? Colors.white.withValues(alpha: 0.4)
                      : Colors.white,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
