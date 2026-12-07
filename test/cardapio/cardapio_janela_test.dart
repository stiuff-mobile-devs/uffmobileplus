import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/data/models/cardapio_documento.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/utils/cardapio_janela.dart';

void main() {
  group('JanelaCardapio', () {
    test('00h00 até 14h59 é a janela do almoço', () {
      expect(JanelaCardapio.de(DateTime(2026, 12, 8, 0, 0)).id,
          '2026-12-08_almoco');
      expect(JanelaCardapio.de(DateTime(2026, 12, 8, 14, 59)).id,
          '2026-12-08_almoco');
    });

    test('15h00 até 23h59 é a janela do jantar', () {
      expect(JanelaCardapio.de(DateTime(2026, 12, 8, 15, 0)).id,
          '2026-12-08_jantar');
      expect(JanelaCardapio.de(DateTime(2026, 12, 8, 23, 59)).id,
          '2026-12-08_jantar');
    });
  });

  group('RegraBuscaCardapio.deveBuscar', () {
    final agora = DateTime(2026, 12, 8, 10, 0);

    test('sem cache, busca', () {
      expect(
        RegraBuscaCardapio.deveBuscar(
          agora: agora,
          janelaDoCache: null,
          buscadoEm: null,
          faltaRefeicaoDoFavorito: false,
        ),
        isTrue,
      );
    });

    test('cache da mesma janela e refeição presente: não busca', () {
      expect(
        RegraBuscaCardapio.deveBuscar(
          agora: agora,
          janelaDoCache: '2026-12-08_almoco',
          buscadoEm: DateTime(2026, 12, 8, 7, 0),
          faltaRefeicaoDoFavorito: false,
        ),
        isFalse,
      );
    });

    test('virou a janela (almoço → jantar): busca', () {
      expect(
        RegraBuscaCardapio.deveBuscar(
          agora: DateTime(2026, 12, 8, 15, 0),
          janelaDoCache: '2026-12-08_almoco',
          buscadoEm: DateTime(2026, 12, 8, 14, 50),
          faltaRefeicaoDoFavorito: false,
        ),
        isTrue,
      );
    });

    test('virou o dia: busca', () {
      expect(
        RegraBuscaCardapio.deveBuscar(
          agora: DateTime(2026, 12, 9, 0, 5),
          janelaDoCache: '2026-12-08_jantar',
          buscadoEm: DateTime(2026, 12, 8, 23, 0),
          faltaRefeicaoDoFavorito: false,
        ),
        isTrue,
      );
    });

    test('falta a refeição do favorito: tenta de novo só após 30 min', () {
      bool deve(DateTime buscadoEm) => RegraBuscaCardapio.deveBuscar(
            agora: agora,
            janelaDoCache: '2026-12-08_almoco',
            buscadoEm: buscadoEm,
            faltaRefeicaoDoFavorito: true,
          );
      expect(deve(DateTime(2026, 12, 8, 9, 31)), isFalse);
      expect(deve(DateTime(2026, 12, 8, 9, 30)), isTrue);
    });

    test('relógio voltou para antes da última busca: busca', () {
      expect(
        RegraBuscaCardapio.deveBuscar(
          agora: agora,
          janelaDoCache: '2026-12-08_almoco',
          buscadoEm: DateTime(2026, 12, 8, 11, 0),
          faltaRefeicaoDoFavorito: false,
        ),
        isTrue,
      );
    });
  });

  group('RegraBuscaCardapio.faltaRefeicaoDoTurno', () {
    final comAlmocoGr = CardapioDocumento.fromMap({
      'refeicoes': {
        'gr': {
          '2026-12-08_almoco': {'date': '2026-12-08 11:15:00.000'},
        },
      },
    });

    test('refeição do turno publicada: não falta', () {
      expect(
        RegraBuscaCardapio.faltaRefeicaoDoTurno(
          doc: comAlmocoGr,
          sigla: 'gr',
          agora: DateTime(2026, 12, 8, 10, 0),
        ),
        isFalse,
      );
    });

    test('sem a refeição e o turno ainda não acabou: falta', () {
      expect(
        RegraBuscaCardapio.faltaRefeicaoDoTurno(
          doc: comAlmocoGr,
          sigla: 'pv',
          agora: DateTime(2026, 12, 8, 10, 0),
        ),
        isTrue,
      );
    });

    test('turno já acabou (GR almoço termina 14h30): não falta', () {
      expect(
        RegraBuscaCardapio.faltaRefeicaoDoTurno(
          doc: CardapioDocumento.vazio(),
          sigla: 'gr',
          agora: DateTime(2026, 12, 8, 14, 40),
        ),
        isFalse,
      );
    });

    test('RU sem jantar (Reitoria): não falta à noite', () {
      expect(
        RegraBuscaCardapio.faltaRefeicaoDoTurno(
          doc: CardapioDocumento.vazio(),
          sigla: 're',
          agora: DateTime(2026, 12, 8, 17, 30),
        ),
        isFalse,
      );
    });

    test('sem RU favorito: nunca falta', () {
      expect(
        RegraBuscaCardapio.faltaRefeicaoDoTurno(
          doc: CardapioDocumento.vazio(),
          sigla: null,
          agora: DateTime(2026, 12, 8, 10, 0),
        ),
        isFalse,
      );
    });
  });

  group('RegraBuscaCardapio.restanteDaTrava', () {
    final agora = DateTime(2026, 12, 8, 10, 0, 0);

    test('nunca atualizou: liberado', () {
      expect(RegraBuscaCardapio.restanteDaTrava(null, agora), Duration.zero);
    });

    test('atualizou há 20 s: faltam 40 s', () {
      expect(
        RegraBuscaCardapio.restanteDaTrava(
            agora.subtract(const Duration(seconds: 20)), agora),
        const Duration(seconds: 40),
      );
    });

    test('atualizou há mais de 1 min: liberado', () {
      expect(
        RegraBuscaCardapio.restanteDaTrava(
            agora.subtract(const Duration(seconds: 61)), agora),
        Duration.zero,
      );
    });
  });
}
