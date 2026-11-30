import 'package:hive/hive.dart';

part 'uff_bond_ids.g.dart';

class UffBondIds {
  static const String undergraduate_student = '1';
  static const String undergraduate_student_ead = '8';
  static const String post_doc_researcher_student = '12';
  static const String post_grad_student = '7';
  static const String teacher = '2';
  static const String outsourced = '5';
  static const String employee = '4';
}

@HiveType(typeId: 32)
enum ProfileTypes {
  @HiveField(0)
  anonymous,
  @HiveField(1)
  grad,
  @HiveField(2)
  pos,
  @HiveField(3)
  teacher,
  @HiveField(4)
  employee,
  @HiveField(5)
  outsourced,
  @HiveField(6)
  post_doc_researcher_student,

  /// Entrou pelo IdUFF, mas o vínculo não foi carregado (UMM fora do ar) ou
  /// é de um tipo que o app não trata. Vê os módulos públicos, a carteirinha
  /// e o restaurante (sem a catraca). Salvo sem matrícula: o app tenta a UMM
  /// de novo na próxima abertura.
  @HiveField(7)
  unknown_bond,
}

List<ProfileTypes> everyoneLogged = [
  ProfileTypes.grad,
  ProfileTypes.pos,
  ProfileTypes.teacher,
  ProfileTypes.employee,
  ProfileTypes.outsourced,
  ProfileTypes.post_doc_researcher_student,
];
List<ProfileTypes> everyone = [
  ProfileTypes.grad,
  ProfileTypes.pos,
  ProfileTypes.teacher,
  ProfileTypes.employee,
  ProfileTypes.outsourced,
  ProfileTypes.post_doc_researcher_student,
  ProfileTypes.anonymous,
  ProfileTypes.unknown_bond,
];

/// Perfis logados mais o "vínculo desconhecido" (carteirinha e serviços do
/// restaurante, exceto a catraca).
List<ProfileTypes> loggedOrUnknownBond = [
  ...everyoneLogged,
  ProfileTypes.unknown_bond,
];
