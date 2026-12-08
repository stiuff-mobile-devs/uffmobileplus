import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/cardapio_documento.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/meal_model.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/sugestoes_cardapio.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/utils/cardapio_publicacao.dart';

void main() {
  group('SugestoesCardapio', () {
    test('normalizar tira acento, maiúscula e espaço extra', () {
      expect(SugestoesCardapio.normalizar('  Feijão   PRETO '), 'feijao preto');
      expect(SugestoesCardapio.normalizar('Purê de Maçã'), 'pure de maca');
    });

    test('deRefeicoes junta pratos e guarda os ingredientes mais recentes', () {
      final s = SugestoesCardapio.deRefeicoes([
        MealModel(
          main: 'Frango assado',
          mainIngr: 'Frango, alho',
          salad1: 'Alface',
          salad2: 'Tomate',
          dessert: 'Fruta',
          createdAt: '2026-12-01',
        ),
        MealModel(
          main: 'Frango Assado',
          mainIngr: 'Frango, alho, limão',
          salad1: '-',
          createdAt: '2026-12-02',
        ),
      ]);

      expect(s.pratos['salad'], {'Alface', 'Tomate'}); // "-" é ignorado
      expect(s.ingredientesDe(CampoPrato.principal, 'frango ASSADO'),
          'Frango, alho, limão');
      expect(s.ingredientesDe(CampoPrato.salada, 'Alface'), isNull);
    });

    test('filtrar: sem acento, começo primeiro, sem repetir e sem o próprio texto',
        () {
      final s = SugestoesCardapio(pratos: {
        'main': {
          'Strogonoff de frango',
          'Frango assado',
          'Frango Assado',
          'Feijoada',
          'Frango',
        },
      });
      expect(s.filtrar(CampoPrato.principal, 'frango'),
          ['Frango assado', 'Strogonoff de frango']);
      expect(s.filtrar(CampoPrato.sobremesa, 'fr'), isEmpty);
    });

    test('campo vazio: todos os pratos, sem repetir, em ordem alfabética', () {
      final s = SugestoesCardapio(pratos: {
        'main': {'Strogonoff', 'Feijoada', 'frango', 'Frango', 'Arroz'},
      });
      expect(s.filtrar(CampoPrato.principal, ''),
          ['Arroz', 'Feijoada', anyOf('frango', 'Frango'), 'Strogonoff']);
      expect(s.filtrar(CampoPrato.principal, '', limiteVazio: 2),
          ['Arroz', 'Feijoada']);
      expect(s.filtrar(CampoPrato.sobremesa, ''), isEmpty);
    });

    test('toMap → fromMap', () {
      final s = SugestoesCardapio.deRefeicoes([
        MealModel(main: 'Peixe', mainIngr: 'Tilápia', dessert: 'Pudim'),
      ]);
      final copia = SugestoesCardapio.fromMap(s.toMap());
      expect(copia.pratos['main'], {'Peixe'});
      expect(copia.pratos['dessert'], {'Pudim'});
      expect(copia.ingredientesDe(CampoPrato.principal, 'peixe'), 'Tilápia');
    });

    test('contribuicao ignora campos vazios', () {
      final c = SugestoesCardapio.contribuicao(
          MealModel(main: ' ', garnish: 'Farofa', garnishIngr: ''));
      expect(c.pratos, {'garnish': ['Farofa']});
      expect(c.ingredientes, isEmpty);
    });
  });

  group('CardapioPublicacao', () {
    test('horário: almoço 11h15 no Gragoatá, 12h nos outros; jantar 17h', () {
      final dia = DateTime(2026, 12, 8);
      expect(CardapioPublicacao.horario(dia, TurnoRefeicao.almoco, 'gr'),
          DateTime(2026, 12, 8, 11, 15));
      expect(CardapioPublicacao.horario(dia, TurnoRefeicao.almoco, 'pv'),
          DateTime(2026, 12, 8, 12));
      expect(CardapioPublicacao.horario(dia, TurnoRefeicao.jantar, 'pv'),
          DateTime(2026, 12, 8, 17));
    });

    test('expandir: RU × dia × turno, pulando jantar onde não há', () {
      final refeicoes = CardapioPublicacao.expandir(
        MealModel(main: 'Frango'),
        siglas: ['gr', 're'],
        dias: [DateTime(2026, 12, 9), DateTime(2026, 12, 8)],
        turnos: [TurnoRefeicao.jantar, TurnoRefeicao.almoco],
      );
      expect(
        refeicoes.map((m) => '${m.campus} ${CardapioChave.daRefeicao(m)}'),
        [
          'gr 2026-12-08_almoco',
          're 2026-12-08_almoco',
          'gr 2026-12-08_jantar',
          'gr 2026-12-09_almoco',
          're 2026-12-09_almoco',
          'gr 2026-12-09_jantar',
        ],
      );
      expect(refeicoes.every((m) => m.main == 'Frango' && m.id == null),
          isTrue);
    });
  });
}
