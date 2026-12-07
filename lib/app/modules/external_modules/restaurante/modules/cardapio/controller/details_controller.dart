import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uffmobileplus/app/data/services/app_analytics.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/utils/ui_components/app_popups.dart';

import '../data/models/campus_model.dart';
import '../data/models/cardapio_documento.dart';
import '../data/models/meal_model.dart';
import '../ui/widgets/cardapio_ui.dart';

/// Gera a arte do cardápio (papel de `assets/restaurant/menu_template.png`
/// com os textos por cima) e compartilha.
class DetailsController extends GetxController {
  /// Tamanho lógico do papel (o PNG final é [_escala] vezes maior).
  static const double _largura = 282.5;
  static const double _altura = 498;
  static const double _escala = 4;

  static const String _prefixo = 'cardapio_';

  /// Arquivos com mais que isso são apagados ao sair da tela.
  static const Duration _guardarArquivos = Duration(days: 7);

  final Map<String, Future<File>> _gerando = {};

  @override
  void onClose() {
    unawaited(_apagarArquivosAntigos());
    super.onClose();
  }

  /// Arquivo PNG da arte. O nome depende do RU, da data/turno e do conteúdo:
  /// se a refeição for editada, a arte é gerada de novo.
  Future<File> arteDaRefeicao(MealModel meal) {
    final nome = _nomeArquivo(meal);
    final emAndamento = _gerando[nome];
    if (emAndamento != null) return emAndamento;
    final futuro = _gerarArquivo(nome, meal);
    _gerando[nome] = futuro;
    // Se falhar, a próxima tentativa gera de novo.
    futuro.then((_) {}, onError: (Object _) => _gerando.remove(nome));
    return futuro;
  }

  Future<File> _gerarArquivo(String nome, MealModel meal) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$nome');
    if (await file.exists()) return file;
    final bytes = await _gerarPng(meal);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Compartilha a arte. [origem] é a área do botão (obrigatória no iPad).
  Future<void> compartilhar(MealModel meal, {Rect? origem}) async {
    try {
      final file = await arteDaRefeicao(meal);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: 'compartilhar_cardapio_texto'.tr,
        sharePositionOrigin: origem,
      ));
      unawaited(AppAnalytics.logEvent('cardapio_compartilhar',
          parameters: {'ru': meal.campus ?? ''}));
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'compartilhar arte do cardápio');
      debugPrint('Erro ao compartilhar o cardápio: $e');
      AppPopups.error('msg_tente_mais_tarde'.tr,
          title: 'nao_foi_possivel_compartilhar'.tr);
    }
  }

  // ------------------------------------------------------------- arquivos

  static String _nomeArquivo(MealModel meal) {
    final conteudo = [
      meal.main, meal.mainIngr, meal.garnish, meal.garnishIngr, meal.side,
      meal.sideIngr, meal.salad1, meal.salad2, meal.dessert, meal.observ,
      Get.locale?.toString(),
    ].map((t) => t ?? '').join('|');
    return '$_prefixo${meal.campus ?? 'ru'}_'
        '${CardapioChave.daRefeicao(meal)}_${_fnv1a(conteudo)}.png';
  }

  /// Hash estável entre execuções (o `hashCode` de String não garante isso).
  static String _fnv1a(String texto) {
    var hash = 0x811c9dc5;
    for (final unidade in texto.codeUnits) {
      hash ^= unidade;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }

  /// Apaga só as artes do cardápio (antes, todos os PNGs da pasta temporária
  /// do app eram apagados).
  Future<void> _apagarArquivosAntigos() async {
    try {
      final dir = await getTemporaryDirectory();
      final limite = DateTime.now().subtract(_guardarArquivos);
      await for (final entidade in dir.list()) {
        if (entidade is! File) continue;
        final nome = entidade.uri.pathSegments.last;
        final nosso = nome.startsWith(_prefixo) || nome.startsWith('SharedMenu_');
        if (nosso && (await entidade.lastModified()).isBefore(limite)) {
          await entidade.delete();
        }
      }
    } catch (e) {
      debugPrint('Erro ao limpar artes antigas do cardápio: $e');
    }
  }

  // ----------------------------------------------------------------- arte

  Future<Uint8List> _gerarPng(MealModel meal) async {
    final template =
        (await rootBundle.load('assets/restaurant/menu_template.png'))
            .buffer
            .asUint8List();
    final cor = Campus.getColor(meal.campus ?? '');
    final fundo = await compute(
      _prepararFundo,
      (
        bytes: template,
        r: (cor.r * 255).round(),
        g: (cor.g * 255).round(),
        b: (cor.b * 255).round(),
        largura: (_largura * _escala).round(),
        altura: (_altura * _escala).round(),
      ),
    );
    final fundoUi = await decodeImageFromList(fundo);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(fundoUi, Offset.zero, Paint());
    _ArteCardapio(canvas, meal).desenhar();
    final picture = recorder.endRecording();
    final imagem = await picture.toImage(
        (_largura * _escala).round(), (_altura * _escala).round());
    final png = await imagem.toByteData(format: ui.ImageByteFormat.png);
    return png!.buffer.asUint8List();
  }
}

/// Tinge o papel com a cor do RU e redimensiona. Roda em outro isolate
/// (`compute`): percorrer os pixels na thread da tela travava a interface.
Uint8List _prepararFundo(
    ({Uint8List bytes, int r, int g, int b, int largura, int altura}) args) {
  final original = img.decodeImage(args.bytes);
  if (original == null) {
    throw StateError('Não foi possível decodificar o modelo do cardápio.');
  }
  final inR = args.r / 255, inG = args.g / 255, inB = args.b / 255;
  for (final pixel in original) {
    final r = pixel.r.toDouble(), g = pixel.g.toDouble(), b = pixel.b.toDouble();
    if (r <= 100 && g <= 100 && b <= 100) {
      // Traços escuros do modelo (faixa, moldura) ficam pretos.
      pixel
        ..r = 0
        ..g = 0
        ..b = 0;
    } else {
      pixel
        ..r = (r * inR + 50).clamp(0, 255)
        ..g = (g * inG + 50).clamp(0, 255)
        ..b = (b * inB + 50).clamp(0, 255);
    }
  }
  final redimensionada =
      img.copyResize(original, width: args.largura, height: args.altura);
  return Uint8List.fromList(img.encodePng(redimensionada));
}

/// Textos da arte. As posições do cabeçalho seguem o desenho do modelo (caixa
/// da data e faixa do nome do RU); o corpo é empilhado medindo a altura real
/// de cada texto, para nada se sobrepor. Se não couber, a letra diminui.
class _ArteCardapio {
  _ArteCardapio(this.canvas, this.meal);

  final Canvas canvas;
  final MealModel meal;

  static const double s = DetailsController._escala;
  static const double largura = DetailsController._largura * s;

  /// Área do corpo (entre o "Cardápio do almoço" e o rodapé).
  static const double topoCorpo = 128 * s;
  static const double fimCorpo = 458 * s;
  static const double rodape = 471.5 * s;

  /// Largura útil do texto (margem do papel).
  static const double larguraTexto = largura / 1.15;

  TextPainter _texto(String texto, double tamanho,
      {bool negrito = false, double maxLargura = larguraTexto}) {
    return TextPainter(
      text: TextSpan(
        text: texto,
        style: TextStyle(
          color: Colors.black,
          fontSize: tamanho * s,
          fontWeight: negrito ? FontWeight.bold : FontWeight.normal,
          fontFamily: 'Jost',
          height: 1.15,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxLargura);
  }

  void _pintar(TextPainter tp, double y, {double centroX = largura / 2}) =>
      tp.paint(canvas, Offset(centroX - tp.width / 2, y));

  /// Diminui a letra até o texto caber numa linha de [maxLargura].
  TextPainter _umaLinha(String texto, double tamanho, double maxLargura,
      {bool negrito = false}) {
    var t = tamanho;
    var tp = _texto(texto, t, negrito: negrito, maxLargura: double.infinity);
    while (tp.width > maxLargura && t > 8) {
      t -= 0.5;
      tp = _texto(texto, t, negrito: negrito, maxLargura: double.infinity);
    }
    return tp;
  }

  static bool _vazio(String? t) {
    final v = (t ?? '').trim();
    return v.isEmpty || v == '-';
  }

  void desenhar() {
    final data = meal.dataHora;
    final almoco = TurnoRefeicao.daHora(data) == TurnoRefeicao.almoco;

    // Cabeçalho, nas posições do desenho do modelo.
    _pintar(
        _umaLinha(
            '${CardapioUi.diaDaSemana(data)} | '
            '${data.day.toString().padLeft(2, '0')}/'
            '${data.month.toString().padLeft(2, '0')}/${data.year}',
            10,
            largura * 0.44),
        13 * s);
    _pintar(
        _umaLinha(Campus.getName(meal.campus ?? '').toUpperCase(), 19,
            largura * 0.62,
            negrito: true),
        42.5 * s);
    _pintar(_texto('cardapio_do'.tr.toUpperCase(), 16), 82.5 * s);
    _pintar(
        _texto((almoco ? 'almoco' : 'jantar').tr.toUpperCase(), 16,
            negrito: true),
        102.5 * s);

    // Corpo: tenta no tamanho normal e vai diminuindo até caber.
    var fator = 1.0;
    while (fator > 0.6 && _alturaCorpo(fator) > fimCorpo - topoCorpo) {
      fator -= 0.05;
    }
    _desenharCorpo(fator);

    _pintar(_texto('cardapio_sujeito_alteracoes'.tr, 9), rodape);
  }

  List<({String rotulo, String? prato, String? ingr})> get _secoes => [
        (rotulo: 'prato_principal', prato: meal.main, ingr: meal.mainIngr),
        (rotulo: 'guarnicao', prato: meal.garnish, ingr: meal.garnishIngr),
        (rotulo: 'acompanhamento', prato: meal.side, ingr: meal.sideIngr),
      ].where((e) => !_vazio(e.prato)).toList();

  /// Pinta (se [pintar]) e devolve a altura usada por um bloco
  /// rótulo + prato + ingredientes.
  double _bloco(String rotulo, String prato, String? ingr, double f, double y,
      {required bool pintar,
      double centroX = largura / 2,
      double maxLargura = larguraTexto}) {
    final tpRotulo =
        _texto('${rotulo.tr.toUpperCase()}:', 10 * f, maxLargura: maxLargura);
    final tpPrato = _texto(prato.trim().toUpperCase(), 10 * f,
        negrito: true, maxLargura: maxLargura);
    final tpIngr = _vazio(ingr)
        ? null
        : _texto(ingr!.trim(), 9 * f, maxLargura: maxLargura);
    if (pintar) {
      _pintar(tpRotulo, y, centroX: centroX);
      _pintar(tpPrato, y + tpRotulo.height, centroX: centroX);
      if (tpIngr != null) {
        _pintar(tpIngr, y + tpRotulo.height + tpPrato.height,
            centroX: centroX);
      }
    }
    return tpRotulo.height + tpPrato.height + (tpIngr?.height ?? 0);
  }

  double _alturaCorpo(double f) => _corpo(f, pintar: false);

  void _desenharCorpo(double f) => _corpo(f, pintar: true);

  double _corpo(double f, {required bool pintar}) {
    final espaco = 9 * s * f;
    var y = topoCorpo;

    for (final secao in _secoes) {
      y += _bloco(secao.rotulo, secao.prato!, secao.ingr, f, y,
              pintar: pintar) +
          espaco;
    }

    // Saladas lado a lado (ou centralizada, se só houver uma).
    final saladas = [
      (rotulo: 'salada_1', prato: meal.salad1),
      (rotulo: 'salada_2', prato: meal.salad2),
    ].where((e) => !_vazio(e.prato)).toList();
    if (saladas.length == 2) {
      const meia = larguraTexto / 2;
      final a = _bloco(saladas[0].rotulo, saladas[0].prato!, null, f, y,
          pintar: pintar, centroX: largura / 4 + 8 * s, maxLargura: meia);
      final b = _bloco(saladas[1].rotulo, saladas[1].prato!, null, f, y,
          pintar: pintar, centroX: largura * 3 / 4 - 8 * s, maxLargura: meia);
      y += (a > b ? a : b) + espaco;
    } else if (saladas.length == 1) {
      y += _bloco(saladas[0].rotulo, saladas[0].prato!, null, f, y,
              pintar: pintar) +
          espaco;
    }

    if (!_vazio(meal.dessert)) {
      y += _bloco('sobremesa', meal.dessert!, null, f, y, pintar: pintar) +
          espaco;
    }

    if (!_vazio(meal.observ)) {
      final tp = _texto(meal.observ!.trim().toUpperCase(), 9 * f,
          negrito: true);
      if (pintar) _pintar(tp, y);
      y += tp.height;
    }
    return y - topoCorpo;
  }
}
