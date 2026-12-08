import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';

import '../../controller/restaurants_controller.dart';
import '../../data/models/campus_model.dart';
import '../../data/models/meal_model.dart';
import '../../services/cardapio_service.dart';
import '../../utils/cardapio_app_bar.dart';
import '../../utils/cardapio_janela.dart';
import '../widgets/cardapio_escolher_ru.dart';
import '../widgets/cardapio_situacao_chip.dart';
import '../widgets/cardapio_ru_carrossel.dart';
import '../widgets/cardapio_ui.dart';
import 'meal_form_page.dart';
import 'menu_page.dart';

/// Tela inicial do cardápio:
/// 1. o RU favorito, em faixa com borda dourada;
/// 2. um carrossel que passa sozinho por todos os RUs, cada slide com a foto
///    e o cardápio do dia daquele RU;
/// 3. os outros RUs, em faixas com foto.
///
/// Tudo vem do cardápio salvo no aparelho (sem leitura extra no servidor).
class RestaurantsPage extends StatefulWidget {
  const RestaurantsPage({super.key});

  @override
  State<RestaurantsPage> createState() => _RestaurantsPageState();
}

class _RestaurantsPageState extends State<RestaurantsPage> {
  final RestaurantsController restaurantsController =
      Get.find<RestaurantsController>();
  final CardapioService _service = Get.find<CardapioService>();

  static const Duration _intervaloCarrossel = Duration(seconds: 5);

  /// Ordem do carrossel, definida ao abrir (favorito primeiro), para marcar
  /// outro favorito não embaralhar as páginas.
  List<Campus>? _ordem;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  Future<void> _iniciar() async {
    final favorito = await _service.nomeFavorito();
    final lista = List<Campus>.from(restaurantsController.locations);
    if (favorito != null) {
      lista.sort((a, b) {
        if (a.name == favorito) return -1;
        if (b.name == favorito) return 1;
        return 0;
      });
    }
    if (!mounted) return;
    setState(() => _ordem = lista);
    if (favorito == null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _escolherFavorito(obrigatorio: true));
    }
    // Mostra o salvo e só busca no servidor se a regra das janelas mandar.
    await _service.lerCacheLocal();
    await _service.carregar();
  }

  Future<void> _escolherFavorito({bool obrigatorio = false}) async {
    final escolha = await escolherRu(
      titulo: 'restaurante_padrao'.tr,
      mensagem: 'restaurante_padrao_desc'.tr,
      selecionado: _service.ruFavorito.value,
      obrigatorio: obrigatorio,
    );
    if (escolha != null) await _service.definirFavorito(escolha.name);
  }

  void _abrir(Campus campus) => Get.to(() => MenuPage(location: campus),
      transition: Transition.rightToLeft);

  @override
  Widget build(BuildContext context) {
    final ordem = _ordem;
    // Altura do cardápio dentro de cada slide (cresce com a fonte do sistema).
    final alturaCardapio =
        MediaQuery.textScalerOf(context).scale(178).clamp(178.0, 280.0);

    return Scaffold(
      backgroundColor: AppColors.darkBlue(),
      appBar: cardapioAppBar(
        title: 'restaurantes'.tr,
        acoes: [
          IconButton(
            icon: const Icon(Icons.star_outline_rounded),
            onPressed: _escolherFavorito,
            tooltip: 'trocar_restaurante_padrao'.tr,
          ),
        ],
      ),
      floatingActionButton: Obx(() {
        final admin =
            restaurantsController.googleGroupsController.isAdmin.value ?? false;
        if (!admin) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          backgroundColor: AppColors.mediumBlue(),
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: Text('nova_refeicao'.tr),
          onPressed: () => Get.to(() => const MealFormPage(),
              transition: Transition.rightToLeft),
        );
      }),
      body: ordem == null
          ? const SizedBox.shrink()
          : Obx(() {
              final nomeFavorito = _service.ruFavorito.value;
              // Lido aqui para o Obx redesenhar quando o cardápio mudar.
              final doc = _service.documento.value;
              final carregando = _service.carregando.value;
              final agora = DateTime.now();
              List<MealModel> proximas(Campus c) => CardapioExibicao
                  .doProximoDia(doc.doRu(Campus.getSigla(c.name)), agora);

              final favorito =
                  ordem.firstWhereOrNull((c) => c.name == nomeFavorito);
              final outros =
                  ordem.where((c) => c.name != nomeFavorito).toList();

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  if (favorito != null) ...[
                    _Titulo('seu_restaurante'.tr,
                        icone: Icons.star_rounded, cor: Colors.amber.shade400),
                    _FaixaRu(
                      campus: favorito,
                      proximas: proximas(favorito),
                      destaque: true,
                      onTap: () => _abrir(favorito),
                    ),
                    const SizedBox(height: 24),
                  ],
                  _Titulo('cardapio_de_hoje'.tr,
                      icone: Icons.restaurant_menu_rounded),
                  CardapioRuCarrossel(
                    rus: ordem,
                    onMudou: (_) {},
                    onToque: _abrir,
                    autoPassar: _intervaloCarrossel,
                    alturaRodape: alturaCardapio,
                    rodape: (c) => _CardapioDoSlide(
                      refeicoes: proximas(c),
                      carregando: carregando,
                    ),
                    acaoNaFoto: (c) => _BotaoFavorito(
                      favorito: c.name == nomeFavorito,
                      onTap: () => _service.definirFavorito(c.name),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _Titulo(
                    favorito == null
                        ? 'todos_os_restaurantes'.tr
                        : 'outros_restaurantes'.tr,
                    icone: Icons.storefront_outlined,
                  ),
                  for (final c in outros) ...[
                    _FaixaRu(
                      campus: c,
                      proximas: proximas(c),
                      onTap: () => _abrir(c),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            }),
    );
  }
}

class _Titulo extends StatelessWidget {
  final String texto;
  final IconData icone;
  final Color? cor;

  const _Titulo(this.texto, {required this.icone, this.cor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icone, size: 18, color: cor ?? AppColors.lightBlue()),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: CardapioUi.titulo)),
        ],
      ),
    );
  }
}

/// RU em faixa larga: foto de fundo escurecida, nome, situação e a próxima
/// refeição. [destaque] = favorito (borda dourada e mais alto).
class _FaixaRu extends StatelessWidget {
  final Campus campus;
  final List<MealModel> proximas;
  final bool destaque;
  final VoidCallback onTap;

  const _FaixaRu({
    required this.campus,
    required this.proximas,
    required this.onTap,
    this.destaque = false,
  });

  @override
  Widget build(BuildContext context) {
    // A próxima que ainda não acabou; se todas de hoje acabaram, a última do
    // dia (marcada como encerrada).
    final agora = DateTime.now();
    bool acabou(MealModel m) =>
        CardapioExibicao.encerrada(m.dataHora, m.campus, agora);
    final proxima = proximas.firstWhereOrNull((m) => !acabou(m)) ??
        (proximas.isEmpty ? null : proximas.last);
    final proximaAcabou = proxima != null && acabou(proxima);
    final escala = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final altura = (destaque ? 150.0 : 116.0) * escala;
    final dourado = Colors.amber.shade400;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CardapioUi.raio),
        border: destaque ? Border.all(color: dourado, width: 2.5) : null,
        boxShadow: destaque
            ? [
                BoxShadow(
                  color: dourado.withValues(alpha: 0.35),
                  blurRadius: 14,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius:
            BorderRadius.circular(CardapioUi.raio - (destaque ? 2 : 0)),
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
                          Colors.black.withValues(alpha: 0.35),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            color: campus.colorId.color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  if (destaque) ...[
                                    Icon(Icons.star_rounded,
                                        color: dourado, size: 20),
                                    const SizedBox(width: 4),
                                  ],
                                  Flexible(
                                    child: Text(
                                      campus.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: destaque ? 22 : 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              CardapioSituacaoChip(
                                  sigla: Campus.getSigla(campus.name)),
                              const SizedBox(height: 8),
                              Text(
                                proxima == null
                                    ? 'sem_proxima_refeicao'.tr
                                    : proximaAcabou
                                        ? '${_resumo(proxima)} · ${'encerrado'.tr}'
                                        : _resumo(proxima),
                                maxLines: destaque ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded,
                            color: Colors.white.withValues(alpha: 0.8)),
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

  static String _resumo(MealModel meal) {
    final d = meal.dataHora;
    final hora =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final hoje = DateTime.now();
    final ehHoje =
        d.year == hoje.year && d.month == hoje.month && d.day == hoje.day;
    final quando = ehHoje
        ? '${CardapioUi.turno(d)} $hora'
        : '${CardapioUi.tituloDoDia(d)} · ${CardapioUi.turno(d)}';
    final prato = (meal.main ?? '').trim();
    return prato.isEmpty ? quando : '$quando · $prato';
  }
}

/// Cardápio do dia dentro do slide do carrossel.
class _CardapioDoSlide extends StatelessWidget {
  final List<MealModel> refeicoes;
  final bool carregando;

  const _CardapioDoSlide({required this.refeicoes, required this.carregando});

  @override
  Widget build(BuildContext context) {
    if (refeicoes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            carregando
                ? 'carregando_cardapio'.tr
                : 'nenhuma_refeicao_disponivel_refeitorio'.tr,
            textAlign: TextAlign.center,
            style: CardapioUi.secundario,
          ),
        ),
      );
    }
    return ClipRect(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              CardapioUi.tituloDoDia(refeicoes.first.dataHora),
              style: TextStyle(
                color: AppColors.lightBlue(),
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            for (final meal in refeicoes.take(2))
              Flexible(child: _LinhaRefeicao(meal: meal)),
          ],
        ),
      ),
    );
  }
}

class _LinhaRefeicao extends StatelessWidget {
  final MealModel meal;
  const _LinhaRefeicao({required this.meal});

  @override
  Widget build(BuildContext context) {
    final d = meal.dataHora;
    final hora =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final principal = (meal.main ?? '').trim();
    final resto = [meal.garnish, meal.side, meal.dessert]
        .whereType<String>()
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty && t != '-')
        .join(' · ');
    final encerrada =
        CardapioExibicao.encerrada(d, meal.campus, DateTime.now());
    final linha = Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.lightBlue().withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(CardapioUi.iconeDoTurno(d),
                color: AppColors.lightBlue(), size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  principal.isEmpty
                      ? '${CardapioUi.turno(d)} · $hora'
                      : '${CardapioUi.turno(d)} $hora · $principal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (resto.isNotEmpty)
                  Text(
                    resto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CardapioUi.secundario,
                  ),
              ],
            ),
          ),
          if (encerrada) ...[
            const SizedBox(width: 8),
            const CardapioEncerradoChip(),
          ],
        ],
      ),
    );
    return encerrada ? Opacity(opacity: 0.6, child: linha) : linha;
  }
}

class _BotaoFavorito extends StatelessWidget {
  final bool favorito;
  final VoidCallback onTap;

  const _BotaoFavorito({required this.favorito, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: favorito
            ? 'restaurante_padrao'.tr
            : 'definir_restaurante_padrao'.tr,
        onPressed: onTap,
        icon: Icon(
          favorito ? Icons.star_rounded : Icons.star_outline_rounded,
          color: favorito ? Colors.amber.shade400 : Colors.white,
        ),
      ),
    );
  }
}
