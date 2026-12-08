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
    });
  });
}
