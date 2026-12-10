import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/utils/conferencia_pagamentos.dart';

void main() {
  final base = DateTime(2026, 12, 10, 12);

  group('ConferenciaPagamentos.podeConferirEm', () {
    test('libera quando nunca conferiu', () {
      expect(ConferenciaPagamentos.podeConferirEm(null, base), isTrue);
    });

    test('bloqueia antes de 30 segundos', () {
      expect(
        ConferenciaPagamentos.podeConferirEm(
          base,
          base.add(const Duration(seconds: 29)),
        ),
        isFalse,
      );
    });

    test('libera a partir de 30 segundos', () {
      expect(
        ConferenciaPagamentos.podeConferirEm(
          base,
          base.add(const Duration(seconds: 30)),
        ),
        isTrue,
      );
    });
  });

  test('registrar ativa a trava compartilhada', () {
    ConferenciaPagamentos.registrar(base);
    expect(
      ConferenciaPagamentos.podeConferir(base.add(const Duration(seconds: 5))),
      isFalse,
    );
    expect(
      ConferenciaPagamentos.podeConferir(base.add(const Duration(seconds: 31))),
      isTrue,
    );
  });
}
