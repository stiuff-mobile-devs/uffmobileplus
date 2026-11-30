import 'package:flutter_test/flutter_test.dart';
import 'package:uffmobileplus/app/modules/external_modules/restaurante/utils/meal_prices.dart';
import 'package:uffmobileplus/app/modules/internal_modules/choose_profile/utils/profile_options.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_umm_model.dart';
import 'package:uffmobileplus/app/utils/uff_bond_ids.dart';

InnerObject _bond(String vinculoId, String matricula, [String? nome]) =>
    InnerObject(
      vinculacao: Vinculacao(
        vinculoId: vinculoId,
        matricula: matricula,
        vinculo: nome ?? 'Vínculo $vinculoId',
      ),
    );

/// UMM com os vínculos em `object[1]`, como a API manda.
UserUmmModel _umm({
  List<InnerObject> bonds = const [],
  List<Matriculas>? grad,
  List<Alunos>? pos,
}) => UserUmmModel(
  grad: grad == null ? null : Grad(matriculas: grad),
  pos: pos == null ? null : Pos(alunos: pos),
  activeBond: ActiveBond(
    objects: Objects(
      outerObject: [
        OuterObject(usuario: Usuario()),
        OuterObject(innerObjects: bonds),
      ],
    ),
  ),
);

void main() {
  group('ProfileOptions.fromUmm', () {
    test('conta os perfis por tipo', () {
      final options = ProfileOptions.fromUmm(
        _umm(
          bonds: [
            _bond(UffBondIds.undergraduate_student, '111'),
            _bond(UffBondIds.teacher, 'D1'),
            _bond(UffBondIds.employee, 'T1'),
            _bond(UffBondIds.employee, 'T2'),
            _bond(UffBondIds.outsourced, ''),
            _bond(UffBondIds.post_doc_researcher_student, 'P1'),
          ],
          grad: [Matriculas(matricula: '111', nomeCurso: 'Computação')],
          pos: [Alunos(matricula: '222', cursoNome: 'Mestrado')],
        ),
      );

      expect(options.grad, hasLength(1));
      expect(options.pos, hasLength(1));
      expect(options.teacher, hasLength(1));
      expect(options.employee.map((o) => o.matricula), ['T1', 'T2']);
      expect(options.outsourced, hasLength(1));
      expect(options.postDoc, hasLength(1));
      expect(options.total, 7);
      expect(options.single, isNull);
    });

    test('graduação sem dados sozinha vira a opção única', () {
      final options = ProfileOptions.fromUmm(
        _umm(
          bonds: [_bond(UffBondIds.undergraduate_student, '333', 'Aluno')],
          grad: [],
        ),
      );

      expect(options.single?.type, ProfileTypes.grad);
      expect(options.single?.matricula, '333');
    });

    test('graduação sem dados aparece junto de outro perfil', () {
      final options = ProfileOptions.fromUmm(
        _umm(
          bonds: [
            _bond(UffBondIds.undergraduate_student, '333'),
            _bond(UffBondIds.employee, 'T1'),
          ],
        ),
      );

      expect(options.grad.map((o) => o.matricula), ['333']);
      expect(options.employee, hasLength(1));
      expect(options.total, 2);
    });

    test('vínculo de tipo que o app não trata (EAD): nenhuma opção', () {
      final options = ProfileOptions.fromUmm(
        _umm(bonds: [_bond(UffBondIds.undergraduate_student_ead, '444')]),
      );

      expect(options.total, 0);
      expect(options.hasActiveBond, isTrue);
    });

    test('sem vínculo ativo', () {
      final options = ProfileOptions.fromUmm(_umm());
      expect(options.total, 0);
      expect(options.hasActiveBond, isFalse);
    });

    test('UMM sem a lista de vínculos não quebra', () {
      final options = ProfileOptions.fromUmm(
        UserUmmModel(
          activeBond: ActiveBond(
            objects: Objects(outerObject: [OuterObject(usuario: Usuario())]),
          ),
        ),
      );
      expect(options.total, 0);
      expect(ProfileOptions.fromUmm(UserUmmModel()).total, 0);
    });

    test('docente com um vínculo só é a opção única', () {
      final options = ProfileOptions.fromUmm(
        _umm(bonds: [_bond(UffBondIds.teacher, 'D1')]),
      );
      expect(options.single?.type, ProfileTypes.teacher);
      expect(options.single?.matricula, 'D1');
    });

    test('item de graduação sem matrícula é ignorado (antes quebrava)', () {
      final options = ProfileOptions.fromUmm(
        _umm(
          bonds: [_bond(UffBondIds.undergraduate_student, '111')],
          grad: [Matriculas(nomeCurso: 'Sem matrícula')],
        ),
      );
      // Sem matrícula válida no curso, usa a do vínculo.
      expect(options.grad.map((o) => o.matricula), ['111']);
    });
  });

  group('perfil vínculo desconhecido', () {
    test('vê os módulos públicos e os do restaurante, não os de logado', () {
      expect(everyone, contains(ProfileTypes.unknown_bond));
      expect(loggedOrUnknownBond, contains(ProfileTypes.unknown_bond));
      expect(everyoneLogged, isNot(contains(ProfileTypes.unknown_bond)));
    });

    test('pós-doc vê os módulos públicos e os de logado', () {
      expect(everyone, contains(ProfileTypes.post_doc_researcher_student));
      expect(
        everyoneLogged,
        contains(ProfileTypes.post_doc_researcher_student),
      );
    });

    test('sem preço de refeição exibido', () {
      expect(MealPrices.priceFor(ProfileTypes.unknown_bond), isNull);
      expect(MealPrices.profileLabelKey(ProfileTypes.unknown_bond), isNull);
    });
  });
}
