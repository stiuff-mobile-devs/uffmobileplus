import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/models/campus_model.dart';
import 'cardapio_situacao_chip.dart';
import 'cardapio_ui.dart';

/// Fotos dos RUs em carrossel: arrastar para o lado ou tocar nas setas troca
/// de RU. Mostra o nome, a situação (aberto/fechado) e pontinhos de posição.
///
/// - Com [autoPassar], troca sozinho nesse intervalo e gira sem fim (do
///   último volta ao primeiro). Tocar ou arrastar pausa por
///   [pausaAposToque]; ele também não passa com outra tela por cima.
/// - Com [rodape], cada slide tem um painel abaixo da foto (ex.: o cardápio
///   do dia daquele RU), com altura [alturaRodape].
///
/// Para pular direto para um RU (ex.: escolhido numa lista), use
/// `GlobalKey<CardapioRuCarrosselState>` e [CardapioRuCarrosselState.irPara].
class CardapioRuCarrossel extends StatefulWidget {
  final List<Campus> rus;
  final int paginaInicial;
  final ValueChanged<Campus> onMudou;

  /// Ação no canto da foto (ex.: estrela de favorito), por RU.
  final Widget Function(Campus campus)? acaoNaFoto;

  /// Toque no slide (ex.: abrir o cardápio do RU).
  final ValueChanged<Campus>? onToque;

  final Duration? autoPassar;
  final Widget Function(Campus campus)? rodape;
  final double alturaRodape;

  static const Duration pausaAposToque = Duration(seconds: 8);

  const CardapioRuCarrossel({
    super.key,
    required this.rus,
    required this.onMudou,
    this.paginaInicial = 0,
    this.acaoNaFoto,
    this.onToque,
    this.autoPassar,
    this.rodape,
    this.alturaRodape = 0,
  });

  @override
  State<CardapioRuCarrossel> createState() => CardapioRuCarrosselState();
}

class CardapioRuCarrosselState extends State<CardapioRuCarrossel> {
  static const Duration _animacao = Duration(milliseconds: 420);

  /// Voltas "para trás" disponíveis no modo sem fim.
  static const int _voltas = 1000;

  bool get _infinito => widget.autoPassar != null;
  int get _total => widget.rus.length;

  late int _pagina = _infinito
      ? _total * _voltas + widget.paginaInicial
      : widget.paginaInicial;
  late final PageController _paginas = PageController(initialPage: _pagina);
  int get _atual => _pagina % _total;

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _iniciarPeriodico();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _paginas.dispose();
    super.dispose();
  }

  void _iniciarPeriodico() {
    final intervalo = widget.autoPassar;
    if (intervalo == null) return;
    _timer?.cancel();
    _timer = Timer.periodic(intervalo, (_) => _passarSozinho());
  }

  void _passarSozinho() {
    if (!mounted || !_paginas.hasClients) return;
    // Não passa com outra tela por cima (ex.: cardápio aberto).
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _paginas.nextPage(duration: _animacao, curve: Curves.easeInOutCubic);
  }

  /// Toque ou arrasto: para de passar sozinho, espera [pausaAposToque],
  /// passa uma vez e volta ao ritmo normal.
  void _marcarToque() {
    if (widget.autoPassar == null) return;
    _timer?.cancel();
    _timer = Timer(CardapioRuCarrossel.pausaAposToque, () {
      _passarSozinho();
      _iniciarPeriodico();
    });
  }

  /// Leva o carrossel até [campus] (com animação).
  void irPara(Campus campus) {
    final indice = widget.rus.indexWhere((c) => c.name == campus.name);
    if (indice < 0 || indice == _atual) return;
    _marcarToque();
    _paginas.animateToPage(_pagina - _atual + indice,
        duration: _animacao, curve: Curves.easeOutCubic);
  }

  void _seta(int delta) {
    _marcarToque();
    final destino = _pagina + delta;
    if (!_infinito && (destino < 0 || destino >= _total)) return;
    _paginas.animateToPage(destino,
        duration: _animacao, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final alturaFoto = constraints.maxWidth * 9 / 16;
      final temRodape = widget.rodape != null && widget.alturaRodape > 0;
      final alturaTotal = alturaFoto + (temRodape ? widget.alturaRodape : 0);
      final mostraEsquerda = _infinito || _atual > 0;
      final mostraDireita = _infinito || _atual < _total - 1;

      return Container(
        height: alturaTotal,
        decoration: temRodape ? CardapioUi.decoracao() : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(CardapioUi.raio),
          child: Stack(
            children: [
              NotificationListener<ScrollStartNotification>(
                onNotification: (n) {
                  if (n.dragDetails != null) _marcarToque();
                  return false;
                },
                child: PageView.builder(
                  controller: _paginas,
                  itemCount: _infinito ? null : _total,
                  onPageChanged: (i) {
                    setState(() => _pagina = i);
                    widget.onMudou(widget.rus[i % _total]);
                  },
                  itemBuilder: (context, i) {
                    final campus = widget.rus[i % _total];
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onToque == null
                          ? null
                          : () => widget.onToque!(campus),
                      child: Column(
                        children: [
                          SizedBox(
                            height: alturaFoto,
                            child: _Foto(
                              campus: campus,
                              acao: widget.acaoNaFoto?.call(campus),
                            ),
                          ),
                          // Ocupa o que sobrar (a borda do card tira
                          // alguns pixels da altura total).
                          if (temRodape)
                            Expanded(child: widget.rodape!(campus)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (mostraEsquerda)
                Positioned(
                  left: 6,
                  top: 0,
                  height: alturaFoto,
                  child: Center(
                    child: _BotaoSeta(
                      icone: Icons.chevron_left_rounded,
                      onTap: () => _seta(-1),
                    ),
                  ),
                ),
              if (mostraDireita)
                Positioned(
                  right: 6,
                  top: 0,
                  height: alturaFoto,
                  child: Center(
                    child: _BotaoSeta(
                      icone: Icons.chevron_right_rounded,
                      onTap: () => _seta(1),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: alturaFoto - 17,
                child: IgnorePointer(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _total; i++)
                        AnimatedContainer(
                          duration: _animacao,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _atual ? 18 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _atual
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _Foto extends StatelessWidget {
  final Campus campus;
  final Widget? acao;

  const _Foto({required this.campus, this.acao});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          campus.panelImgPath ?? '',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              Container(color: campus.colorId.color.withValues(alpha: 0.35)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.35, 1],
              colors: [
                Colors.transparent,
                Colors.black.withValues(alpha: 0.75),
              ],
            ),
          ),
        ),
        Positioned(
          left: 52,
          right: 52,
          bottom: 26,
          child: Column(
            children: [
              Text(
                campus.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                ),
              ),
              const SizedBox(height: 6),
              CardapioSituacaoChip(
                sigla: Campus.getSigla(campus.name),
                centralizado: true,
              ),
            ],
          ),
        ),
        Positioned(
          top: 8,
          left: 8,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: campus.colorId.color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
        if (acao != null) Positioned(top: 4, right: 4, child: acao!),
      ],
    );
  }
}

class _BotaoSeta extends StatelessWidget {
  final IconData icone;
  final VoidCallback onTap;

  const _BotaoSeta({required this.icone, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icone, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}
