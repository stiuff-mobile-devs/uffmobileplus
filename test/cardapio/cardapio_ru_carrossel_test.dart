import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/services/cardapio_situacao_service.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/campus_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/ui/widgets/cardapio_ru_carrossel.dart';

Future<List<String>> _montar(WidgetTester tester, {int inicial = 0}) async {
  final mudancas = <String>[];
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 360,
        child: CardapioRuCarrossel(
          rus: Campus.todos,
          paginaInicial: inicial,
          onMudou: (c) => mudancas.add(c.name),
          autoPassar: const Duration(seconds: 5),
        ),
      ),
    ),
  ));
  return mudancas;
}

void main() {
  // O selo de situação lê este serviço; no teste, sem Firebase.
  setUp(() => Get.put(CardapioSituacaoService(conectar: false)));
  tearDown(Get.reset);

  testWidgets('passa sozinho para o próximo RU a cada 5 segundos',
      (tester) async {
    final mudancas = await _montar(tester);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(mudancas, isEmpty);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(mudancas, ['Praia Vermelha']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('do último RU volta para o primeiro', (tester) async {
    final mudancas =
        await _montar(tester, inicial: Campus.todos.length - 1);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(mudancas, ['Gragoatá']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tocar na seta pausa o passar sozinho', (tester) async {
    final mudancas = await _montar(tester);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(mudancas, ['Praia Vermelha']);

    // Dentro da pausa de 8 s depois do toque: não passa sozinho.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(mudancas, ['Praia Vermelha']);

    // Passada a pausa, volta a passar.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(mudancas, ['Praia Vermelha', 'Reitoria']);

    await tester.pumpWidget(const SizedBox());
  });
}
