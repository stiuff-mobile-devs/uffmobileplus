import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/cardapio_documento.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/meal_model.dart';

MealModel _meal(String campus, DateTime date,
        {String main = 'Frango', dynamic open = 1, String? id, dynamic createdAt}) =>
    MealModel(
      campus: campus,
      date: date,
      main: main,
      open: open,
      id: id,
      createdAt: createdAt,
    );

void main() {
  group('CardapioChave', () {
    test('almoço antes das 15h e jantar a partir das 15h', () {
      expect(CardapioChave.de(DateTime(2026, 12, 8, 11, 15)),
          '2026-12-08_almoco');
      expect(CardapioChave.de(DateTime(2026, 12, 8, 17, 0)),
          '2026-12-08_jantar');
    });
  });

  group('CardapioDocumento', () {
    test('fromMap ignora o que não é mapa e lê as refeições por RU', () {
      final doc = CardapioDocumento.fromMap({
        'atualizado_em': 'qualquer coisa',
        'refeicoes': {
          'gr': {
            '2026-12-08_jantar': {
              'date': '2026-12-08 17:00:00.000',
              'main': 'Peixe',
              'meals_id': 'b',
            },
            '2026-12-08_almoco': {
              'date': '2026-12-08 11:15:00.000',
              'main': 'Frango',
              'meals_id': 'a',
            },
            'quebrado': 'texto',
          },
          'pv': 'texto',
        },
      });

      final gr = doc.doRu('gr');
      expect(gr.map((m) => m.main), ['Frango', 'Peixe']); // ordem de data
      expect(gr.first.id, 'a');
      expect(gr.first.campus, 'gr');
      expect(gr.first.estaAberta, isTrue);
      expect(doc.doRu('pv'), isEmpty);
    });

    test('fromMeals ignora excluídas e, no mesmo turno, fica a mais nova', () {
      final dia = DateTime(2026, 12, 8, 11, 15);
      final doc = CardapioDocumento.fromMeals([
        _meal('gr', dia, main: 'Antiga', id: '1', createdAt: '2026-12-01'),
        _meal('gr', dia, main: 'Nova', id: '2', createdAt: '2026-12-02'),
        _meal('pv', DateTime(2026, 12, 8, 12), main: 'Excluída', open: 0),
      ]);

      expect(doc.doRu('gr').single.main, 'Nova');
      expect(doc.doRu('gr').single.id, '2');
      expect(doc.doRu('pv'), isEmpty);
    });

    test('fromMeals ignora refeição com data inválida sem derrubar as outras',
        () {
      final doc = CardapioDocumento.fromMeals([
        MealModel(campus: 'gr', date: 'null', main: 'Quebrada', open: 1),
        _meal('gr', DateTime(2026, 12, 8, 11, 15), main: 'Boa', id: 'ok'),
      ]);
      expect(doc.doRu('gr').single.main, 'Boa');
    });

    test('toMap → fromMap mantém as refeições (cache local)', () {
      final original = CardapioDocumento.fromMeals([
        _meal('hu', DateTime(2026, 12, 8, 12), main: 'Lasanha', id: 'x'),
      ]);
      final copia = CardapioDocumento.fromMap(original.toMap());
      expect(copia.doRu('hu').single.main, 'Lasanha');
      expect(copia.doRu('hu').single.id, 'x');
    });

    test('chavesAntesDe lista só os dias anteriores', () {
      final doc = CardapioDocumento.fromMeals([
        _meal('gr', DateTime(2026, 12, 7, 17)),
        _meal('gr', DateTime(2026, 12, 8, 11, 15)),
        _meal('pv', DateTime(2026, 12, 6, 12)),
      ]);
      final passadas = doc.chavesAntesDe(DateTime(2026, 12, 8, 9));
      expect(
        passadas.map((p) => '${p.sigla}/${p.chave}').toSet(),
        {'gr/2026-12-07_jantar', 'pv/2026-12-06_almoco'},
      );
    });

    test('histórico: mesclar e remover o que passou de 7 dias', () {
      final historico = CardapioDocumento.fromMeals([
        _meal('gr', DateTime(2026, 11, 30, 12)), // mais de 7 dias
        _meal('gr', DateTime(2026, 12, 3, 12)),
      ]);
      historico.mesclar(CardapioDocumento.fromMeals([
        _meal('gr', DateTime(2026, 12, 8, 11, 15)),
      ]));
      historico.removerAntesDe(DateTime(2026, 12, 1));

      expect(
        historico.doRu('gr').map((m) => CardapioChave.daRefeicao(m)),
        ['2026-12-03_almoco', '2026-12-08_almoco'],
      );
    });
  });

  group('MealModel', () {
    test('toEntrada não leva Timestamp e guarda o id da meals', () {
      final meal = _meal('gr', DateTime(2026, 12, 8, 11, 15),
          createdAt: DateTime(2026, 12, 1, 9));
      final entrada = meal.toEntrada(
          mealsId: 'abc', atualizadoEm: DateTime(2026, 12, 2, 10));
      expect(entrada['meals_id'], 'abc');
      expect(entrada['created_at'], '2026-12-01T09:00:00.000');
      expect(entrada['atualizado_em'], '2026-12-02T10:00:00.000');
      expect(entrada.containsKey('open'), isFalse);
    });

    test('copiarConteudo troca RU e data e não leva o id', () {
      final original = MealModel(
        id: 'old',
        campus: 'gr',
        date: DateTime(2026, 12, 8, 11, 15),
        main: 'Frango',
        dessert: 'Fruta',
      );
      final copia = original.copiarConteudo(
          date: DateTime(2026, 12, 9, 12), campus: 'pv', createdBy: 'a@b');
      expect(copia.id, isNull);
      expect(copia.campus, 'pv');
      expect(copia.main, 'Frango');
      expect(copia.dessert, 'Fruta');
      expect(copia.createdBy, 'a@b');
    });
  });
}
