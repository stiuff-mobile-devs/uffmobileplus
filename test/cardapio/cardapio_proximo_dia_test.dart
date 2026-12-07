import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/meal_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/utils/cardapio_janela.dart';

MealModel _meal(String campus, DateTime date) =>
    MealModel(campus: campus, date: date.toString(), main: 'x');

void main() {
  group('CardapioExibicao.aindaVale', () {
    test('refeição de hoje aparece o dia todo, mesmo depois do turno', () {
      final almoco = DateTime(2026, 12, 8, 12);
      expect(CardapioExibicao.aindaVale(
          almoco, 'pv', DateTime(2026, 12, 8, 9)), isTrue);
      expect(CardapioExibicao.aindaVale(
          almoco, 'pv', DateTime(2026, 12, 8, 23, 59)), isTrue);
    });

    test('dia anterior não aparece; futuro aparece', () {
      final agora = DateTime(2026, 12, 8, 10);
      expect(CardapioExibicao.aindaVale(
          DateTime(2026, 12, 7, 17), 'pv', agora), isFalse);
      expect(CardapioExibicao.aindaVale(
          DateTime(2026, 12, 9, 12), 'pv', agora), isTrue);
    });
  });

  group('CardapioExibicao.encerrada', () {
    test('almoço do Gragoatá encerra às 14h30 (fim do turno do RU)', () {
      final almoco = DateTime(2026, 12, 8, 11, 15);
      expect(CardapioExibicao.encerrada(
          almoco, 'gr', DateTime(2026, 12, 8, 14, 29)), isFalse);
      expect(CardapioExibicao.encerrada(
          almoco, 'gr', DateTime(2026, 12, 8, 14, 31)), isTrue);
    });

    test('jantar encerra às 19h', () {
      final jantar = DateTime(2026, 12, 8, 17);
      expect(CardapioExibicao.encerrada(
          jantar, 'pv', DateTime(2026, 12, 8, 18, 59)), isFalse);
      expect(CardapioExibicao.encerrada(
          jantar, 'pv', DateTime(2026, 12, 8, 19, 1)), isTrue);
    });

    test('refeição de amanhã não está encerrada', () {
      expect(CardapioExibicao.encerrada(
          DateTime(2026, 12, 9, 12), 'pv', DateTime(2026, 12, 8, 22)), isFalse);
    });
  });

  group('CardapioExibicao.doProximoDia', () {
    final refeicoes = [
      _meal('pv', DateTime(2026, 12, 9, 12)),
      _meal('pv', DateTime(2026, 12, 8, 17)),
      _meal('pv', DateTime(2026, 12, 8, 12)),
      _meal('pv', DateTime(2026, 12, 7, 12)),
    ];

    test('durante o dia: almoço e jantar de hoje, em ordem', () {
      final r = CardapioExibicao.doProximoDia(
          refeicoes, DateTime(2026, 12, 8, 9));
      expect(r.map((m) => m.dataHora.hour), [12, 17]);
    });

    test('à noite, depois do jantar: continuam as de hoje', () {
      final r = CardapioExibicao.doProximoDia(
          refeicoes, DateTime(2026, 12, 8, 22));
      expect(r.map((m) => m.dataHora.hour), [12, 17]);
    });

    test('sem refeição hoje: o próximo dia com cardápio', () {
      final r = CardapioExibicao.doProximoDia(
          refeicoes.where((m) => m.dataHora.day != 8).toList(),
          DateTime(2026, 12, 8, 10));
      expect(r.single.dataHora, DateTime(2026, 12, 9, 12));
    });

    test('sem nada pela frente: vazio', () {
      expect(
          CardapioExibicao.doProximoDia(refeicoes, DateTime(2026, 12, 10)),
          isEmpty);
    });
  });
}
