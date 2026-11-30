import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uffmobileplus/app/config/secrets.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';

class UmmService {
  Future<bool> getStatus() async {
    try {
      var uri = Uri.https(Secrets.getStatusUMMHost, Secrets.getStatusUMMPath);

      http.Response response = await http
          .get(uri)
          .timeout(const Duration(seconds: 5));
      debugPrint("Resposta do UMM: ${response.statusCode}");

      return response.statusCode == 200;
    } on TimeoutException catch (_) {
      // Erro específico de demora na resposta
      debugPrint("Erro: O sistema UMM demorou demais para responder.");
      return false;
    } on SocketException catch (_) {
      // Erro específico de rede (sem internet ou DNS falhou)
      debugPrint("Erro: Sem conexão de rede para alcançar o UMM.");
      return false;
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'checar status do umm');
      // Qualquer outro erro inesperado
      debugPrint("Erro desconhecido ao checar status: $e");
      return false;
    }
  }

  /// Grupos GDI (permissões) do usuário. Lança se a busca falhar, para quem
  /// chama poder manter os grupos já salvos em vez de apagá-los (uma lista
  /// vazia aqui tiraria, por exemplo, o acesso do operador à catraca).
  Future<List<GdiGroups>> getGdiGroups(String iduff, String token) async {
    final path = '${Secrets.gdiGroupsPath}/$iduff${Secrets.gdiGroupsQuery}';
    var uri = Uri.https(Secrets.gdiGroupsHost, path);
    final response = await http
        .get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw HttpException('Grupos GDI responderam ${response.statusCode}');
    }
    final jsonResponse = jsonDecode(response.body);
    if (jsonResponse is! List) {
      throw const FormatException('Grupos GDI em formato inesperado');
    }
    return jsonResponse
        .whereType<Map<String, dynamic>>()
        .map(GdiGroups.fromJson)
        .toList();
  }
}
