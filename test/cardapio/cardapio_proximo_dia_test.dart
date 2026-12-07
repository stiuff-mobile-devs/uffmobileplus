import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/meal_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/utils/cardapio_janela.dart';

MealModel _meal(String campus, DateTime date) =>
    MealModel(campus: campus, date: date.toString(), main: 'x');

void main() {
  group('CardapioExibicao.aindaVale', () {
    test('almoço do Gragoatá (11h15) vale até 14h14', () {
      final almoco = DateTime(2026, 12, 8, 11, 15);
      expect(CardapioExibicao.aindaVale(
          almoco, 'gr', DateTime(2026, 12, 8, 14, 14)), isTrue);
      expect(CardapioExibicao.aindaVale(
          almoco, 'gr', DateTime(2026, 12, 8, 14, 30)), isFalse);
    });

    test('nos outros RUs vale até 2 h depois do início', () {
      final almoco = DateTime(2026, 12, 8, 12);
      expect(CardapioExibicao.aindaVale(
          almoco, 'pv', DateTime(2026, 12, 8, 13, 59)), isTrue);
      expect(CardapioExibicao.aindaVale(
          almoco, 'pv', DateTime(2026, 12, 8, 14, 0)), isFalse);
    });

    test('dia anterior não vale; futuro vale', () {
      final agora = DateTime(2026, 12, 8, 10);
      expect(CardapioExibicao.aindaVale(
          DateTime(2026, 12, 7, 17), 'pv', agora), isFalse);
      expect(CardapioExibicao.aindaVale(
          DateTime(2026, 12, 9, 12), 'pv', agora), isTrue);
    });
  });

  group('CardapioExibicao.doProximoDia', () {
    final refeicoes = [
      _meal('pv', DateTime(2026, 12, 9, 12)),
      _meal('pv', DateTime(2026, 12, 8, 17)),
      _meal('pv', DateTime(2026, 12, 8, 12)),
      _meal('pv', DateTime(2026, 12, 7, 12)),
    ];

    test('de manhã: almoço e jantar de hoje, em ordem', () {
      final r = CardapioExibicao.doProximoDia(
          refeicoes, DateTime(2026, 12, 8, 9));
      expect(r.map((m) => m.dataHora.hour), [12, 17]);
    });

    test('depois do almoço: só o jantar de hoje', () {
      final r = CardapioExibicao.doProximoDia(
          refeicoes, DateTime(2026, 12, 8, 15));
      expect(r.map((m) => m.dataHora.hour), [17]);
    });

    test('à noite, depois do jantar: o próximo dia', () {
      final r = CardapioExibicao.doProximoDia(
          refeicoes, DateTime(2026, 12, 8, 21));
      expect(r.single.dataHora, DateTime(2026, 12, 9, 12));
    });

    test('sem nada pela frente: vazio', () {
      expect(
          CardapioExibicao.doProximoDia(refeicoes, DateTime(2026, 12, 10)),
          isEmpty);
    });
  });
}
