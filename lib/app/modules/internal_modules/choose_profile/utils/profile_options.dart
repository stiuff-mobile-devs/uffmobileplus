import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_umm_model.dart';
import 'package:uffmobileplus/app/utils/uff_bond_ids.dart';

/// Uma linha de detalhe do perfil: `labelKey` é chave de tradução (ex.:
/// `'status'`), ou null para mostrar só o valor.
typedef ProfileDetail = ({String? labelKey, String value});

/// Um perfil que o usuário pode escolher.
class ProfileOption {
  final ProfileTypes type;
  final String matricula;
  final String title;
  final List<ProfileDetail> details;

  const ProfileOption({
    required this.type,
    required this.matricula,
    required this.title,
    this.details = const [],
  });
}

/// Perfis que a resposta da UMM permite escolher, por tipo.
///
/// Função pura (sem rede nem GetX) para dar para testar a regra.
class ProfileOptions {
  final List<ProfileOption> grad;
  final List<ProfileOption> pos;
  final List<ProfileOption> employee;
  final List<ProfileOption> teacher;
  final List<ProfileOption> outsourced;
  final List<ProfileOption> postDoc;

  /// A UMM listou pelo menos um vínculo ativo (de qualquer tipo, inclusive
  /// os que o app não trata, como EAD).
  final bool hasActiveBond;

  const ProfileOptions({
    this.grad = const [],
    this.pos = const [],
    this.employee = const [],
    this.teacher = const [],
    this.outsourced = const [],
    this.postDoc = const [],
    this.hasActiveBond = false,
  });

  List<ProfileOption> get all => [
    ...grad,
    ...pos,
    ...employee,
    ...teacher,
    ...outsourced,
    ...postDoc,
  ];

  int get total => all.length;

  /// A única opção, quando há exatamente uma.
  ProfileOption? get single => total == 1 ? all.first : null;

  /// Vínculos ativos. A UMM manda o usuário em `object[0]` e os vínculos em
  /// `object[1]`; sem essa estrutura, devolve vazio em vez de quebrar.
  static List<InnerObject> activeBonds(UserUmmModel umm) {
    final outer = umm.activeBond?.objects?.outerObject;
    if (outer == null || outer.length < 2) return const [];
    return outer[1].innerObjects ?? const [];
  }

  static ProfileOptions fromUmm(UserUmmModel umm) {
    final bonds = activeBonds(umm);

    String text(Object? v) => v?.toString().trim() ?? '';
    List<ProfileDetail> details(List<(String?, Object?)> pairs) => [
      for (final (label, value) in pairs)
        if (text(value).isNotEmpty) (labelKey: label, value: text(value)),
    ];

    final grad = <ProfileOption>[
      for (final m in umm.grad?.matriculas ?? const <Matriculas>[])
        if (text(m.matricula).isNotEmpty)
          ProfileOption(
            type: ProfileTypes.grad,
            matricula: text(m.matricula),
            title: text(m.nomeCurso),
            details: details([
              ('status', m.statusMatricula),
              ('matricula', m.matricula),
            ]),
          ),
    ];

    // Vínculo de graduação sem os dados do curso na UMM: aparece com a
    // matrícula do vínculo (antes só entrava quando era o único perfil).
    if (grad.isEmpty) {
      final seen = <String>{};
      for (final bond in bonds) {
        final v = bond.vinculacao;
        if (v?.vinculoId != UffBondIds.undergraduate_student) continue;
        final matricula = text(v?.matricula);
        if (!seen.add(matricula)) continue;
        grad.add(
          ProfileOption(
            type: ProfileTypes.grad,
            matricula: matricula,
            title: text(v?.vinculo),
            details: details([('matricula', matricula)]),
          ),
        );
      }
    }

    final pos = <ProfileOption>[
      for (final a in umm.pos?.alunos ?? const <Alunos>[])
        if (text(a.matricula).isNotEmpty)
          ProfileOption(
            type: ProfileTypes.pos,
            matricula: text(a.matricula),
            title: text(a.cursoNome),
            details: details([
              (null, a.descricao),
              ('status', a.situacao),
              ('matricula', a.matricula),
            ]),
          ),
    ];

    List<ProfileOption> ofBond(
      String vinculoId,
      ProfileTypes type, {
      bool showMatricula = true,
    }) => [
      for (final bond in bonds)
        if (bond.vinculacao?.vinculoId == vinculoId)
          ProfileOption(
            type: type,
            matricula: text(bond.vinculacao?.matricula),
            title: text(bond.vinculacao?.vinculo),
            details: showMatricula
                ? details([('matricula', bond.vinculacao?.matricula)])
                : const [],
          ),
    ];

    return ProfileOptions(
      grad: grad,
      pos: pos,
      employee: ofBond(UffBondIds.employee, ProfileTypes.employee),
      teacher: ofBond(UffBondIds.teacher, ProfileTypes.teacher),
      outsourced: ofBond(
        UffBondIds.outsourced,
        ProfileTypes.outsourced,
        showMatricula: false,
      ),
      postDoc: ofBond(
        UffBondIds.post_doc_researcher_student,
        ProfileTypes.post_doc_researcher_student,
        showMatricula: false,
      ),
      hasActiveBond: bonds.isNotEmpty,
    );
  }
}
