import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/utils/ru_situacao.dart';

void main() {
  const json = '{"gr": {"situacao": "fechado", "motivo": "Manutenção", '
      '"ate": "2026-12-10T23:59:00-03:00"}, '
      '"pv": {"situacao": "aberto", "ate": "2026-12-12T15:00:00-03:00"}}';

  group('RuSituacaoRegras.lerJson', () {
    test('lê as exceções válidas', () {
      final e = RuSituacaoRegras.lerJson(json);
      expect(e.keys.toSet(), {'gr', 'pv'});
      expect(e['gr']!.aberto, isFalse);
      expect(e['gr']!.motivo, 'Manutenção');
      expect(e['pv']!.aberto, isTrue);
      expect(e['pv']!.motivo, isNull);
    });

    test('JSON quebrado ou vazio: nenhuma exceção', () {
      expect(RuSituacaoRegras.lerJson('{quebrado'), isEmpty);
      expect(RuSituacaoRegras.lerJson(''), isEmpty);
      expect(RuSituacaoRegras.lerJson(null), isEmpty);
      expect(RuSituacaoRegras.lerJson('[]'), isEmpty);
    });

    test('ignora RU desconhecido, situação inválida e data ausente', () {
      final e = RuSituacaoRegras.lerJson(
          '{"xx": {"situacao": "fechado", "ate": "2026-12-10T10:00:00Z"}, '
          '"re": {"situacao": "talvez", "ate": "2026-12-10T10:00:00Z"}, '
          '"ve": {"situacao": "fechado"}}');
      expect(e, isEmpty);
    });
  });

  group('RuSituacaoRegras.proximaAbertura', () {
    test('as datas usadas caem nos dias certos', () {
      expect(DateTime(2026, 12, 8).weekday, DateTime.tuesday);
      expect(DateTime(2026, 12, 11).weekday, DateTime.friday);
    });

    test('antes do almoço: hoje no almoço (Gragoatá 11h15)', () {
      expect(RuSituacaoRegras.proximaAbertura('gr', DateTime(2026, 12, 8, 9)),
          DateTime(2026, 12, 8, 11, 15));
    });

    test('entre almoço e jantar: hoje às 17h', () {
      expect(
          RuSituacaoRegras.proximaAbertura('gr', DateTime(2026, 12, 8, 15, 30)),
          DateTime(2026, 12, 8, 17));
    });

    test('RU sem jantar, à tarde: amanhã no almoço', () {
      expect(RuSituacaoRegras.proximaAbertura('re', DateTime(2026, 12, 8, 15)),
          DateTime(2026, 12, 9, 12));
    });

    test('sexta à noite: segunda no almoço', () {
      expect(RuSituacaoRegras.proximaAbertura('pv', DateTime(2026, 12, 11, 20)),
          DateTime(2026, 12, 14, 12));
    });

    test('RU desconhecido: sem horário', () {
      expect(RuSituacaoRegras.proximaAbertura('xx', DateTime(2026, 12, 8, 9)),
          isNull);
    });
  });

  group('RuSituacaoRegras.efetiva', () {
    final excecoes = RuSituacaoRegras.lerJson(json);

    test('exceção válida vence o horário', () {
      final s = RuSituacaoRegras.efetiva(
        sigla: 'gr',
        agora: DateTime.parse('2026-12-09T12:00:00-03:00'),
        excecoes: excecoes,
        pelHorario: true,
      );
      expect(s.aberto, isFalse);
      expect(s.excecao, isTrue);
      expect(s.motivo, 'Manutenção');
      // Fechado por exceção mostra o motivo, não o "abre às".
      expect(s.abreEm, isNull);
    });

    test('exceção "aberto" abre fora do horário', () {
      final s = RuSituacaoRegras.efetiva(
        sigla: 'pv',
        agora: DateTime.parse('2026-12-12T10:00:00-03:00'),
        excecoes: excecoes,
        pelHorario: false,
      );
      expect(s.aberto, isTrue);
      expect(s.excecao, isTrue);
    });

    test('exceção vencida: volta ao horário', () {
      final s = RuSituacaoRegras.efetiva(
        sigla: 'gr',
        agora: DateTime.parse('2026-12-11T00:00:00-03:00'),
        excecoes: excecoes,
        pelHorario: true,
      );
      expect(s.aberto, isTrue);
      expect(s.excecao, isFalse);
      expect(s.motivo, isNull);
    });

    test('RU sem exceção segue o horário', () {
      final s = RuSituacaoRegras.efetiva(
        sigla: 'hu',
        agora: DateTime.parse('2026-12-09T12:00:00-03:00'),
        excecoes: excecoes,
        pelHorario: false,
      );
      expect(s.aberto, isFalse);
      expect(s.excecao, isFalse);
      // Fechado pelo horário traz a próxima abertura (HUAP almoço 12h).
      expect(s.abreEm, DateTime.parse('2026-12-10T12:00:00'));
    });
  });
}
