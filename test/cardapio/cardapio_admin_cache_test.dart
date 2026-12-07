import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/modules/cardapio/utils/cardapio_admin_cache.dart';

void main() {
  final verificadoEm = DateTime(2026, 12, 1, 10);
  final cache = CardapioAdminCache(
    email: 'nutri@id.uff.br',
    nutricionista: true,
    verificadoEm: verificadoEm,
  );

  group('CardapioAdminCache.valePara', () {
    test('mesma conta dentro de 90 dias: vale', () {
      expect(
        cache.valePara(
            email: 'nutri@id.uff.br', agora: DateTime(2027, 2, 28, 10)),
        isTrue,
      );
    });

    test('e-mail com maiúsculas e espaços é a mesma conta', () {
      expect(
        cache.valePara(
            email: ' Nutri@ID.uff.br ', agora: DateTime(2026, 12, 2)),
        isTrue,
      );
    });

    test('90 dias ou mais: não vale', () {
      expect(
        cache.valePara(
            email: 'nutri@id.uff.br',
            agora: verificadoEm.add(CardapioAdminCache.validade)),
        isFalse,
      );
    });

    test('outra conta: não vale', () {
      expect(
        cache.valePara(email: 'outra@id.uff.br', agora: DateTime(2026, 12, 2)),
        isFalse,
      );
    });

    test('entrou de novo com o Google depois da verificação: não vale', () {
      expect(
        cache.valePara(
          email: 'nutri@id.uff.br',
          agora: DateTime(2026, 12, 5),
          ultimoLogin: DateTime(2026, 12, 3),
        ),
        isFalse,
      );
    });

    test('login antes da verificação: vale', () {
      expect(
        cache.valePara(
          email: 'nutri@id.uff.br',
          agora: DateTime(2026, 12, 5),
          ultimoLogin: DateTime(2026, 11, 20),
        ),
        isTrue,
      );
    });

    test('relógio voltou para antes da verificação: não vale', () {
      expect(
        cache.valePara(email: 'nutri@id.uff.br', agora: DateTime(2026, 11, 1)),
        isFalse,
      );
    });
  });

  test('toMap → fromMap', () {
    final copia = CardapioAdminCache.fromMap(cache.toMap())!;
    expect(copia.email, cache.email);
    expect(copia.nutricionista, isTrue);
    expect(copia.verificadoEm, verificadoEm);
    expect(CardapioAdminCache.fromMap({'email': 'x'}), isNull);
  });
}
