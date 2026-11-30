import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/modules/internal_modules/login/modules/iduff/services/auth_iduff_service.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_umm_model.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/repository/user_data_repository.dart';
import 'package:uffmobileplus/app/utils/uff_bond_ids.dart';

class UserDataController extends GetxController {
  UserDataController();

  final UserDataRepository _userDataRepository = UserDataRepository();
  final AuthIduffService _auth = Get.find<AuthIduffService>();

  /// Tempo máximo de espera pelo SACI durante o login.
  static const Duration _saciLoginTimeout = Duration(seconds: 5);

  Future<String> saveUserData(
    UserUmmModel userUmm,
    String targetMatricula,
    ProfileTypes profileType,
  ) async {
    try {
      UserData? existingUserData = await _userDataRepository.getUserData();

      final outer = userUmm.activeBond?.objects?.outerObject;
      final umUser = (outer != null && outer.isNotEmpty) ? outer[0].usuario : null;

      String? iduff = await _userDataRepository.getIduff() ?? umUser?.iduff;

      // QR code e validade vêm do SACI. Se ele falhar ou demorar, o login
      // segue sem esses dados (a carteirinha tenta de novo ao abrir).
      List<dynamic> saciData = const [];
      try {
        saciData = await _userDataRepository.getSaciData(
          await _auth.getAccessToken(),
          await _userDataRepository.getIduff(),
          _auth,
          timeout: _saciLoginTimeout,
        );
      } catch (e, s) {
        CrashReporter.recordError(e, s, reason: 'buscar dados do saci no login');
        debugPrint('Erro ao buscar dados do SACI no login: $e');
      }

      final hasSaciData = saciData.length >= 2;
      // Sem SACI, mantém o que já estava salvo para a mesma pessoa.
      final sameUser =
          iduff != null && existingUserData?.iduff == iduff;
      String? textoQrCode = hasSaciData
          ? saciData[0]?.toString()
          : (sameUser ? existingUserData?.textoQrCodeCarteirinha : null);
      String? dataValidadeMatricula = hasSaciData
          ? saciData[1]?.toString()
          : (sameUser ? existingUserData?.dataValidadeMatricula : null);

      int? gradIndex = 0;
      int? posIndex = 0;
      String? name;
      String? curso;
      String? bond;
      String? bondId;
      String? matricula = targetMatricula;
      String? status;

      String? fotoUrl = await _userDataRepository.getPhotoUrl();

      int? bondIndex = _findActiveBond(userUmm, targetMatricula);

      if (profileType == ProfileTypes.grad) {
        gradIndex = _findActiveGrad(userUmm, targetMatricula);

        if (gradIndex != null) {
          name =
              userUmm.grad?.matriculas?[gradIndex].identificacao?.nomesocial ??
              userUmm.grad?.matriculas?[gradIndex].identificacao?.nome;

          curso = userUmm.grad?.matriculas?[gradIndex].nomeCurso;
          status = userUmm.grad?.matriculas?[gradIndex].statusMatricula;
        }
      } else if (profileType == ProfileTypes.pos) {
        posIndex = _findActivePos(userUmm, targetMatricula);

        if (posIndex != null) {
          name = userUmm.pos?.alunos?[posIndex].nome;
          curso = userUmm.pos?.alunos?[posIndex].cursoNome;
          status = userUmm.pos?.alunos?[posIndex].situacao;
        }
      }
      // Graduação sem dados na UMM pode vir com a lista vazia: o [0] quebrava.
      final gradList = userUmm.grad?.matriculas;
      final gradPos = gradIndex ?? 0;
      String? nomeSocial = (gradList != null && gradPos < gradList.length)
          ? gradList[gradPos].identificacao?.nomesocial
          : null;

      name ??= umUser?.nome;
      // Sem a UMM (ex.: vínculo desconhecido), usa o nome que veio do IdUFF.
      if (name == null || name.isEmpty) {
        final idName = (await _userDataRepository.getUserIduffModel())?.fullName;
        if (idName != null && idName.isNotEmpty && idName != '-') name = idName;
      }

      if (bondIndex != null && outer != null && outer.length > 1) {
        final vinculacao = outer[1].innerObjects?[bondIndex].vinculacao;
        bond = vinculacao?.vinculo;
        bondId = vinculacao?.id;
      }

      // Grupos GDI (permissões). Se a busca falhar (ex.: sem internet), o
      // salvamento segue com os grupos já salvos da mesma pessoa.
      List<GdiGroups>? gdiGroups;
      try {
        gdiGroups = await getPersonalGdiGroups(iduff ?? "-");
      } catch (e, s) {
        CrashReporter.recordError(e, s, reason: 'buscar grupos gdi ao salvar perfil');
        debugPrint('Erro ao buscar grupos GDI: $e');
        gdiGroups = sameUser ? existingUserData?.gdiGroups : const [];
      }
      String accessToken = await _auth.getAccessToken() ?? "";

      final userData = UserData(
        name: name,
        nomesocial: nomeSocial,
        matricula: matricula,
        iduff: iduff,
        curso: curso,
        fotoUrl: fotoUrl,
        dataValidadeMatricula: dataValidadeMatricula,
        textoQrCodeCarteirinha: textoQrCode,
        bond: bond,
        bondId: bondId,
        gdiGroups: gdiGroups,
        accessToken: accessToken,
        profileType: profileType,
        shortcutRoutes: existingUserData?.shortcutRoutes,
        gdiGroupsGoogle: existingUserData?.gdiGroupsGoogle,
        lastRegisteredTokenCdcUpdate: existingUserData?.lastRegisteredTokenCdcUpdate,
        lastRegisteredTokenCdcMethod: existingUserData?.lastRegisteredTokenCdcMethod,
        userGoogleModel: existingUserData?.userGoogleModel,
        userIduffModel: existingUserData?.userIduffModel,
        statusMatricula: status,
        // Vínculo desconhecido não veio da UMM: sem data de atualização.
        vinculoAtualizadoEm:
            profileType == ProfileTypes.unknown_bond ? null : DateTime.now(),
      );
      return await _userDataRepository.saveUserData(userData);
    } catch (e) {
      throw Exception("Erro ao salvar dados do usuário: $e");
    }
  }

  Future<List<GdiGroups>> getPersonalGdiGroups(String iduff) async {
    String token = await _auth.getAccessToken() ?? "";
    List<GdiGroups> groups = await _userDataRepository.getGdiGroups(
      iduff,
      token,
    );
    return groups;
  }

  /// Busca no SACI o QR code e a validade da carteirinha e salva no aparelho.
  /// Lança [Exception] se o SACI não devolver os dados ou se não der para
  /// salvar; nesse caso os dados salvos antes continuam valendo.
  Future<void> updateCarteirinhaData() async {
    String? token = await _auth.getAccessToken();
    String? iduffUsuario = await _userDataRepository.getIduff();

    final saciData = await _userDataRepository.getSaciData(
      token,
      iduffUsuario,
      _auth,
    );
    // getSaciData devolve lista vazia quando o SACI falha (antes isso virava
    // RangeError aqui).
    final textoQrCode = saciData.isNotEmpty ? saciData[0]?.toString() : null;
    if (textoQrCode == null || textoQrCode.isEmpty || textoQrCode == 'null') {
      throw Exception('SACI não devolveu o QR code da carteirinha');
    }
    final dataValidade = saciData.length >= 2 ? saciData[1]?.toString() : null;

    final saved = await _userDataRepository.updateCarteirinhaData(
      textoQrCode,
      dataValidade,
    );
    if (!saved) {
      throw Exception('Não foi possível salvar os dados da carteirinha');
    }
  }

  //Se ele não achar tem que colocar um -
  int? _findActiveBond(UserUmmModel userUmm, String targetMatricula) {
    // Sem matrícula (vínculo desconhecido) não há vínculo a procurar.
    if (targetMatricula.isEmpty) return null;
    final outer = userUmm.activeBond?.objects?.outerObject;
    if (outer == null || outer.length < 2) return null;
    final bondsList = outer[1].innerObjects;
    if (bondsList == null || bondsList.isEmpty) return null;

    final idx = bondsList.indexWhere((io) {
      final foundMatricula = io.vinculacao?.matricula ?? "";
      return foundMatricula == targetMatricula;
    });

    if (idx == -1) return null;

    return idx;
  }

  int? _findActiveGrad(UserUmmModel userUmm, String targetMatricula) {
    final gradList = userUmm.grad?.matriculas;
    if (gradList == null || gradList.isEmpty) return null;

    final idx = gradList.indexWhere((matricula) {
      final foundMatricula = matricula.matricula ?? "";
      return foundMatricula == targetMatricula;
    });

    if (idx == -1) return null;

    return idx;
  }

  int? _findActivePos(UserUmmModel userUmm, String targetMatricula) {
    final posList = userUmm.pos?.alunos;
    if (posList == null || posList.isEmpty) return null;

    final idx = posList.indexWhere((aluno) {
      final foundMatricula = aluno.matricula ?? "";
      return foundMatricula == targetMatricula;
    });

    if (idx == -1) return null;

    return idx;
  }
}
